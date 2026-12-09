import 'dart:async';

import 'package:expense_tracker/data/models/budget_model.dart';
import 'package:expense_tracker/data/models/expense_model.dart';
import 'package:expense_tracker/data/models/user_model.dart';
import 'package:expense_tracker/data/repositories/expense_repository.dart';
import 'package:expense_tracker/presentation/screens/analytics/analytics_screen.dart';
import 'package:expense_tracker/presentation/widgets/charts/spending_line_chart.dart';
import 'package:expense_tracker/providers/auth_provider.dart';
import 'package:expense_tracker/providers/budget_provider.dart';
import 'package:expense_tracker/providers/expense_provider.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

class AnalyticsAuth extends ChangeNotifier implements AuthProvider {
  @override
  UserModel get currentUser => UserModel(
    id: 'u',
    email: 'u@example.com',
    name: 'U',
    createdAt: DateTime(2026),
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class AnalyticsBudget extends ChangeNotifier implements BudgetProvider {
  @override
  BudgetModel? get currentBudget => null;
  @override
  Future<void> loadBudget(String userId, DateTime month) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> writeExpense(
  FakeFirebaseFirestore db,
  String id,
  DateTime date,
  double amount, {
  String user = 'u',
  bool income = false,
}) => db
    .doc('expense_tracker/users/users/$user/expenses/$id')
    .set(
      ExpenseModel(
        id: id,
        userId: user,
        amount: amount,
        category: 'Others',
        description: id,
        date: date,
        isIncome: income,
      ).toMap(),
    );

Future<void> nextUpdate(
  ExpenseProvider provider,
  void Function() action,
) async {
  final ready = Completer<void>();
  void listener() {
    if (!ready.isCompleted) ready.complete();
  }

  provider.addListener(listener);
  try {
    action();
    await ready.future.timeout(const Duration(seconds: 5));
  } finally {
    provider.removeListener(listener);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  test(
    'six-month trend includes boundary expenses, excludes income and other accounts',
    () async {
      final db = FakeFirebaseFirestore();
      await writeExpense(db, 'start', DateTime(2025, 9), 10.10);
      await writeExpense(db, 'old', DateTime(2025, 8, 31), 900);
      await writeExpense(db, 'a', DateTime(2026, 1, 5), 0.10);
      await writeExpense(db, 'b', DateTime(2026, 1, 6), 0.20);
      await writeExpense(
        db,
        'end',
        DateTime(2026, 2, 28, 23, 59, 59, 999),
        20.25,
      );
      await writeExpense(db, 'future', DateTime(2026, 3), 900);
      await writeExpense(db, 'income', DateTime(2026, 2, 2), 900, income: true);
      await writeExpense(db, 'other', DateTime(2026, 2, 2), 900, user: 'other');
      await db
          .doc('expense_tracker/users/users/u/savings_transfers/deposit')
          .set({'amountMinor': 50000});
      final provider = ExpenseProvider(
        repository: ExpenseRepository(firestore: db),
      );
      addTearDown(provider.dispose);
      await nextUpdate(
        provider,
        () => provider.loadMonthlyTrend('u', DateTime(2026, 2)),
      );
      expect(provider.monthlyTrend, {
        DateTime(2025, 9): 10.10,
        DateTime(2025, 10): 0,
        DateTime(2025, 11): 0,
        DateTime(2025, 12): 0,
        DateTime(2026, 1): 0.30,
        DateTime(2026, 2): 20.25,
      });
      await nextUpdate(provider, () {
        unawaited(writeExpense(db, 'end', DateTime(2026, 2, 2), 30.50));
      });
      expect(provider.monthlyTrend[DateTime(2026, 2)], 30.50);
      await nextUpdate(provider, () {
        unawaited(
          db.doc('expense_tracker/users/users/u/expenses/end').delete(),
        );
      });
      expect(provider.monthlyTrend[DateTime(2026, 2)], 0);
      await nextUpdate(
        provider,
        () => provider.loadMonthlyTrend('other', DateTime(2026, 2)),
      );
      expect(
        provider.monthlyTrend.values.fold(0.0, (sum, value) => sum + value),
        900,
      );
    },
  );

  testWidgets(
    'analytics shows real history and shifts the window when navigating months',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 2200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = FakeFirebaseFirestore();
      final now = DateTime.now();
      final month = DateTime(now.year, now.month);
      final previous = DateTime(now.year, now.month - 1);
      final oldest = DateTime(now.year, now.month - 6);
      await writeExpense(db, 'current', month, 100);
      await writeExpense(db, 'previous', previous, 75.25);
      await writeExpense(db, 'oldest', oldest, 20);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>(
              create: (_) => AnalyticsAuth(),
            ),
            ChangeNotifierProvider<BudgetProvider>(
              create: (_) => AnalyticsBudget(),
            ),
            ChangeNotifierProvider(
              create: (_) =>
                  ExpenseProvider(repository: ExpenseRepository(firestore: db)),
            ),
          ],
          child: const MaterialApp(home: AnalyticsScreen()),
        ),
      );
      await tester.pumpAndSettle();
      var chart = tester.widget<SpendingLineChart>(
        find.byType(SpendingLineChart),
      );
      expect(chart.monthlyData[month], 100);
      expect(chart.monthlyData[previous], 75.25);
      expect(chart.monthlyData.containsKey(oldest), isFalse);
      await tester.tap(find.byTooltip('Previous Month'));
      await tester.pumpAndSettle();
      chart = tester.widget<SpendingLineChart>(find.byType(SpendingLineChart));
      expect(chart.monthlyData[oldest], 20);
      expect(chart.monthlyData[previous], 75.25);
      expect(chart.monthlyData.containsKey(month), isFalse);
      expect(tester.takeException(), isNull);
    },
  );
}
