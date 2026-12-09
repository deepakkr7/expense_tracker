import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:expense_tracker/core/utils/fallback_budget.dart';
import 'package:expense_tracker/core/utils/money.dart';
import 'package:expense_tracker/data/models/bill_reminder_model.dart';
import 'package:expense_tracker/data/models/expense_model.dart';
import 'package:expense_tracker/data/models/user_model.dart';
import 'package:expense_tracker/data/models/budget_model.dart';
import 'package:expense_tracker/data/repositories/auth_repository.dart';
import 'package:expense_tracker/data/repositories/expense_repository.dart';
import 'package:expense_tracker/data/repositories/income_ledger.dart';
import 'package:expense_tracker/providers/bill_reminder_provider.dart';
import 'package:expense_tracker/presentation/screens/bill_reminders/edit_bill_reminder_screen.dart';

class CapturingBillProvider extends ChangeNotifier
    implements BillReminderProvider {
  BillReminderModel? saved;
  @override
  Future<void> updateBillReminder(BillReminderModel bill) async {
    saved = bill;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  final now = DateTime.now();
  final current = DateTime(now.year, now.month, 10);
  final previous = DateTime(now.year, now.month - 1, 10);
  UserModel profile() => UserModel(
    id: 'u',
    email: 'u@example.com',
    name: 'U',
    createdAt: now,
    monthlyIncome: 1000,
    lastIncomeSetMonth: current,
  );
  ExpenseModel income(String id, DateTime date, double amount) => ExpenseModel(
    id: id,
    userId: 'u',
    amount: amount,
    category: 'Salary',
    description: 'Income',
    date: date,
    isIncome: true,
  );

  test(
    'historical income changes do not alter current income; moves update both months',
    () async {
      final db = FakeFirebaseFirestore();
      final ref = db.doc('expense_tracker/users/users/u');
      await ref.set(profile().toMap());
      final repo = ExpenseRepository(firestore: db);
      final old = income('old', previous, 100);
      await repo.addExpense(old);
      await repo.updateExpense(old.copyWith(amount: 120));
      expect((await ref.get()).data()!['monthlyIncome'], 1000);
      await repo.updateExpense(old.copyWith(date: current, amount: 120));
      var data = (await ref.get()).data()!;
      expect(data['monthlyIncome'], 1120);
      expect(
        data['incomeMonths'][IncomeLedger.monthKey(previous)]['recordedMinor'],
        0,
      );
      await repo.updateExpense(old.copyWith(amount: 120));
      expect((await ref.get()).data()!['monthlyIncome'], 1000);
      await repo.deleteExpense('u', 'old');
      expect((await ref.get()).data()!['monthlyIncome'], 1000);
    },
  );

  test(
    'legacy totals are split once and profile saves preserve logged income',
    () async {
      final db = FakeFirebaseFirestore();
      final ref = db.doc('expense_tracker/users/users/u');
      await ref.set(profile().copyWith(monthlyIncome: 1100).toMap());
      await ref
          .collection('expenses')
          .doc('existing')
          .set(income('existing', current, 100).toMap());
      final expenses = ExpenseRepository(firestore: db);
      final auth = AuthRepository(firestore: db);
      final preview = (await auth.getUserData('u'))!;
      expect(preview.baseMonthlyIncome, 1000);
      expect(preview.monthlyIncome, 1100);
      expect((await ref.get()).data()!.containsKey('incomeMonths'), isFalse);
      final confirmed = await auth.updateUserData(
        preview.copyWith(spendingLimit: 900),
      );
      expect(confirmed.baseMonthlyIncome, 1000);
      expect(confirmed.monthlyIncome, 1100);
      expect(confirmed.spendingLimit, 900);
      expect((await ref.get()).data()!.containsKey('incomeMonths'), isFalse);
      final saved = await auth.updateUserData(
        confirmed.copyWith(monthlyIncome: confirmed.baseMonthlyIncome),
        updateIncome: true,
      );
      expect(saved.monthlyIncome, 1100);
      await expenses.addExpense(income('new', current, 50));
      var data = (await ref.get()).data()!;
      expect(data['monthlyIncome'], 1150);
      expect(
        data['incomeMonths'][IncomeLedger.monthKey(current)]['openingMinor'],
        100000,
      );
      await auth.updateUserData(profile().copyWith(name: 'Changed'));
      expect((await ref.get()).data()!['monthlyIncome'], 1150);
      await auth.updateUserData(profile(), updateIncome: true);
      await auth.updateUserData(profile(), updateIncome: true);
      expect((await ref.get()).data()!['monthlyIncome'], 1150);
      await expenses.deleteExpense('u', 'existing');
      expect((await ref.get()).data()!['monthlyIncome'], 1050);
    },
  );

  test(
    'new month setup preserves old ledger and does not carry old income forward',
    () async {
      final db = FakeFirebaseFirestore();
      final ref = db.doc('expense_tracker/users/users/u');
      await ref.set(
        profile()
            .copyWith(monthlyIncome: 1100, lastIncomeSetMonth: previous)
            .toMap(),
      );
      await ref
          .collection('expenses')
          .doc('old')
          .set(income('old', previous, 100).toMap());
      await AuthRepository(firestore: db).updateUserData(
        profile().copyWith(monthlyIncome: 2000),
        updateIncome: true,
      );
      await ExpenseRepository(firestore: db).deleteExpense('u', 'old');
      final data = (await ref.get()).data()!;
      expect(data['monthlyIncome'], 2000);
      expect(
        data['incomeMonths'][IncomeLedger.monthKey(previous)]['openingMinor'],
        100000,
      );
      expect(data['lastEnteredIncome'], 2000);
    },
  );

  test(
    'ambiguous legacy savings values require explicit spending-limit confirmation',
    () {
      final legacy =
          profile().copyWith(monthlyIncome: 50000, savingsGoal: 10000).toMap()
            ..remove('financialSchemaVersion');
      final user = UserModel.fromMap(legacy);
      expect(user.savingsGoal, 10000);
      expect(user.needsLimitConfirmation, isTrue);
      expect(user.effectiveSpendingLimit, 0);
      final confirmed = UserModel.fromMap(
        user.copyWith(spendingLimit: 40000).toMap(),
      );
      expect(confirmed.savingsGoal, 10000);
      expect(confirmed.spendingLimit, 40000);
      expect(confirmed.financialSchemaVersion, 2);
      expect(confirmed.needsLimitConfirmation, isFalse);
      final budget = BudgetModel(
        id: 'b',
        userId: 'u',
        monthlyIncome: 50000,
        savingsGoal: 10000,
        spendingLimit: 35000,
        categoryBudgets: const {},
        month: current,
      );
      expect(BudgetModel.fromMap(budget.toMap()).totalBudget, 35000);
    },
  );

  for (final strategy in ['aggressive', 'balanced', 'light']) {
    test('fallback preserves funds and category bills for $strategy', () {
      final plan = FallbackBudget.generate(
        limit: 10000.01,
        debt: 2000,
        bills: {'Rent/EMI': 2000},
        strategy: strategy,
      );
      expect(
        plan.allocations.values.fold(
          0,
          (sum, value) => sum + Money.minor(value),
        ),
        1000001,
      );
      expect(plan.allocations['Rent/EMI'], greaterThan(2000));
      expect(
        plan.allocations['Debt Repayment'],
        strategy == 'aggressive'
            ? 2000
            : strategy == 'balanced'
            ? 1000
            : 200,
      );
      expect(plan.shortfall, 0);
    });
  }
  test('overcommitted fallback reports shortfall without discarding bills', () {
    final plan = FallbackBudget.generate(
      limit: 1000,
      debt: 1000,
      bills: {'Rent/EMI': 900},
      strategy: 'balanced',
    );
    expect(plan.shortfall, 400);
    expect(plan.allocations['Rent/EMI'], 900);
    expect(plan.allocations['Debt Repayment'], 500);
    expect(plan.allocations['Food & Dining'], 0);
  });

  testWidgets('editing a clamped bill preserves the original recurrence day', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final provider = CapturingBillProvider();
    final bill = BillReminderModel(
      id: 'b',
      userId: 'u',
      billName: 'Rent',
      amount: 100,
      category: 'Rent/EMI',
      dueDate: DateTime(2027, 2, 28),
      recurrenceType: RecurrenceType.monthly,
      recurrenceDay: 31,
    );
    await tester.pumpWidget(
      ChangeNotifierProvider<BillReminderProvider>.value(
        value: provider,
        child: MaterialApp(home: EditBillReminderScreen(bill: bill)),
      ),
    );
    await tester.enterText(find.byType(TextFormField).at(1), '125');
    final save = find.text('Update Bill Reminder');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(provider.saved!.amount, 125);
    expect(provider.saved!.recurrenceDay, 31);
    expect(provider.saved!.getNextDueDate(), DateTime(2027, 3, 31));
  });
}
