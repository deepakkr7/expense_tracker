import 'dart:async';

import 'package:expense_tracker/data/models/expense_model.dart';
import 'package:expense_tracker/data/repositories/expense_repository.dart';
import 'package:expense_tracker/providers/expense_provider.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

ExpenseModel expense(
  String id,
  DateTime date,
  double amount, {
  String category = 'Others',
  bool income = false,
}) => ExpenseModel(
  id: id,
  userId: 'u',
  amount: amount,
  category: category,
  description: id,
  date: date,
  isIncome: income,
);

Future<void> write(FakeFirebaseFirestore db, ExpenseModel e) => db
    .doc('expense_tracker/users/users/${e.userId}/expenses/${e.id}')
    .set(e.toMap());

/// Completes once [condition] holds, checking after every notification.
Future<void> waitFor(ExpenseProvider provider, bool Function() condition) {
  if (condition()) return Future.value();
  final done = Completer<void>();
  void listener() {
    if (condition() && !done.isCompleted) done.complete();
  }

  provider.addListener(listener);
  return done.future
      .timeout(const Duration(seconds: 5))
      .whenComplete(() => provider.removeListener(listener));
}

void main() {
  final feb = DateTime(2026, 2);
  final mar = DateTime(2026, 3);

  test('monthly stream includes the final millisecond of the month', () async {
    final db = FakeFirebaseFirestore();
    await write(db, expense('first', DateTime(2026, 2, 1), 1));
    await write(db, expense('last', DateTime(2026, 2, 28, 23, 59, 59, 999), 2));
    await write(db, expense('next', DateTime(2026, 3, 1), 4));
    await write(db, expense('prev', DateTime(2026, 1, 31, 23, 59, 59, 999), 8));

    final expenses = await ExpenseRepository(
      firestore: db,
    ).getMonthlyExpensesStream('u', feb).first;

    expect(expenses.map((e) => e.id).toSet(), {'first', 'last'});
  });

  test('summary totals are summed in paise and exclude income', () {
    final summary = MonthlyExpenseSummary.fromExpenses([
      expense('a', feb, 0.1),
      expense('b', feb, 0.1),
      expense('c', feb, 0.1),
      expense('d', feb, 0.2, category: 'Shopping'),
      expense('pay', feb, 5000, income: true),
    ]);

    // Adding doubles directly yields 0.30000000000000004 and 0.5000000000000001.
    expect(summary.categoryTotals, {'Others': 0.3, 'Shopping': 0.2});
    expect(summary.total, 0.5);
    expect(summary.expenses, hasLength(5));
  });

  test('months retained by different screens stay independent', () async {
    final db = FakeFirebaseFirestore();
    await write(db, expense('f', DateTime(2026, 2, 10), 100));
    await write(db, expense('m', DateTime(2026, 3, 10), 30));
    final provider = ExpenseProvider(
      repository: ExpenseRepository(firestore: db),
    );
    addTearDown(provider.dispose);

    // Home holds February; Analytics then pages to March.
    provider.retainMonth('u', feb);
    await waitFor(provider, () => provider.monthlyTotalFor(feb) == 100);
    provider.retainMonth('u', mar);
    await waitFor(provider, () => provider.monthlyTotalFor(mar) == 30);

    expect(provider.monthSummary(feb).total, 100);

    // Analytics leaves March; February keeps updating live.
    provider.releaseMonth(mar);
    expect(provider.monthlyTotalFor(mar), isNull);
    await write(db, expense('f2', DateTime(2026, 2, 11), 0.5));
    await waitFor(provider, () => provider.monthlyTotalFor(feb) == 100.5);
  });

  test('a month shared by two screens survives one release', () async {
    final db = FakeFirebaseFirestore();
    await write(db, expense('f', DateTime(2026, 2, 10), 10));
    final provider = ExpenseProvider(
      repository: ExpenseRepository(firestore: db),
    );
    addTearDown(provider.dispose);

    provider.retainMonth('u', feb);
    provider.retainMonth('u', feb);
    await waitFor(provider, () => provider.monthlyTotalFor(feb) == 10);

    provider.releaseMonth(feb);
    expect(provider.monthlyTotalFor(feb), 10);

    provider.releaseMonth(feb);
    expect(provider.monthlyTotalFor(feb), isNull);
    expect(provider.monthSummary(feb).total, 0);
  });

  test('dashboard streams only the latest transactions', () async {
    final db = FakeFirebaseFirestore();
    for (var day = 1; day <= 15; day++) {
      await write(db, expense('d$day', DateTime(2026, 2, day), 1));
    }
    final provider = ExpenseProvider(
      repository: ExpenseRepository(firestore: db),
    );
    addTearDown(provider.dispose);

    provider.loadRecentExpenses('u');
    await waitFor(provider, () => provider.recentExpenses.isNotEmpty);

    expect(provider.recentExpenses, hasLength(ExpenseProvider.recentLimit));
    expect(provider.recentExpenses.first.id, 'd15');
    expect(provider.recentExpenses.last.id, 'd6');
  });

  test('history loads in pages and is freed when closed', () async {
    final db = FakeFirebaseFirestore();
    const total = ExpenseProvider.historyPageSize + 5;
    for (var i = 0; i < total; i++) {
      await write(
        db,
        expense('e$i', DateTime(2026, 1, 1).add(Duration(hours: i)), 1),
      );
    }
    final provider = ExpenseProvider(
      repository: ExpenseRepository(firestore: db),
    );
    addTearDown(provider.dispose);

    provider.loadMoreHistory('u');
    await waitFor(provider, () => !provider.historyLoading);
    expect(provider.history, hasLength(ExpenseProvider.historyPageSize));
    expect(provider.hasMoreHistory, isTrue);

    provider.loadMoreHistory('u');
    await waitFor(provider, () => !provider.historyLoading);
    expect(provider.history, hasLength(total));
    expect(provider.hasMoreHistory, isFalse);

    provider.closeHistory();
    expect(provider.history, isEmpty);
    expect(provider.hasMoreHistory, isFalse);
  });
}
