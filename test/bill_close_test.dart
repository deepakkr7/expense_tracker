import 'package:expense_tracker/data/models/bill_reminder_model.dart';
import 'package:expense_tracker/data/models/user_model.dart';
import 'package:expense_tracker/data/repositories/bill_reminder_repository.dart';
import 'package:expense_tracker/presentation/screens/bill_reminders/bill_reminders_screen.dart';
import 'package:expense_tracker/providers/auth_provider.dart';
import 'package:expense_tracker/providers/bill_reminder_provider.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

class BillAuth extends ChangeNotifier implements AuthProvider {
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

DateTime daysFromToday(int days) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + days);
}

BillReminderModel bill(
  String id,
  DateTime due, {
  RecurrenceType recurrence = RecurrenceType.none,
}) => BillReminderModel(
  id: id,
  userId: 'u',
  billName: 'Bill $id',
  amount: 499,
  category: 'Recharge & Bills',
  dueDate: due,
  recurrenceType: recurrence,
);

/// Tab labels also appear in the summary card, so target the TabBar.
Future<void> openTab(WidgetTester tester, String label) async {
  final tab = find.descendant(
    of: find.byType(TabBar),
    matching: find.text(label),
  );
  await tester.ensureVisible(tab);
  await tester.pumpAndSettle();
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

const billsPath = 'expense_tracker/users/users/u/bill_reminders';
const expensesPath = 'expense_tracker/users/users/u/expenses';

Future<void> save(FakeFirebaseFirestore db, BillReminderModel b) =>
    db.doc('$billsPath/${b.id}').set(b.toMap());

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  group('model', () {
    test('a closed bill is neither active, overdue nor reminded', () {
      final closed = bill(
        'a',
        daysFromToday(-5),
      ).copyWith(isClosed: true, closedDate: DateTime(2026, 1, 2));
      expect(closed.isActive, isFalse);
      expect(closed.isOverdue, isFalse);
      expect(closed.shouldRemind, isFalse);
    });

    test('closed state round-trips and older documents default to open', () {
      final closed = bill(
        'a',
        DateTime(2026, 1, 1),
      ).copyWith(isClosed: true, closedDate: DateTime(2026, 1, 2));
      expect(BillReminderModel.fromMap(closed.toMap()), closed);

      final legacy = bill('b', DateTime(2026, 1, 1)).toMap()
        ..remove('isClosed')
        ..remove('closedDate');
      expect(BillReminderModel.fromMap(legacy).isClosed, isFalse);

      final reopened = closed.copyWith(isClosed: false);
      expect(reopened.closedDate, isNull);
      expect(reopened.isActive, isTrue);
    });
  });

  group('repository', () {
    test('closing records no payment, expense or next occurrence', () async {
      final db = FakeFirebaseFirestore();
      final repo = BillReminderRepository(firestore: db);
      await save(
        db,
        bill('a', daysFromToday(-3), recurrence: RecurrenceType.monthly),
      );

      expect(await repo.closeBill('u', 'a'), isTrue);
      expect(await repo.closeBill('u', 'a'), isFalse);
      // Paying a closed bill is refused as well.
      expect(await repo.payBill('u', 'a'), isNull);

      final stored = BillReminderModel.fromMap(
        (await db.doc('$billsPath/a').get()).data()!,
      );
      expect(stored.isClosed, isTrue);
      expect(stored.isPaid, isFalse);
      expect(stored.closedDate, isNotNull);
      expect((await db.collection(expensesPath).get()).docs, isEmpty);
      expect((await db.doc('$billsPath/bill_next_a').get()).exists, isFalse);

      await repo.reopenBill('u', 'a');
      final reopened = BillReminderModel.fromMap(
        (await db.doc('$billsPath/a').get()).data()!,
      );
      expect(reopened.isActive, isTrue);
      expect(reopened.closedDate, isNull);
    });

    test('a paid bill cannot be closed', () async {
      final db = FakeFirebaseFirestore();
      final repo = BillReminderRepository(firestore: db);
      await save(db, bill('a', daysFromToday(-3)));
      await repo.payBill('u', 'a');
      expect(await repo.closeBill('u', 'a'), isFalse);
    });
  });

  group('screen', () {
    Future<FakeFirebaseFirestore> pumpScreen(
      WidgetTester tester,
      List<BillReminderModel> bills,
    ) async {
      // Phone width, to catch overflowing tabs or action buttons.
      tester.view.physicalSize = const Size(375 * 3, 812 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final db = FakeFirebaseFirestore();
      for (final b in bills) {
        await save(db, b);
      }
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>(create: (_) => BillAuth()),
            ChangeNotifierProvider(
              create: (_) => BillReminderProvider(
                repository: BillReminderRepository(firestore: db),
              ),
            ),
          ],
          child: const MaterialApp(home: BillRemindersScreen()),
        ),
      );
      await tester.pumpAndSettle();
      return db;
    }

    testWidgets('paying an overdue bill clears the overdue count', (
      tester,
    ) async {
      await pumpScreen(tester, [bill('late', daysFromToday(-5))]);

      // The Due tab badge and the summary both show 1, and the bill is
      // listed first under Overdue without switching tabs.
      expect(find.text('1'), findsNWidgets(2));
      expect(find.text('OVERDUE · 1'), findsOneWidget);
      expect(find.text('Bill late'), findsOneWidget);

      await tester.tap(find.text('Mark As Paid'));
      await tester.pumpAndSettle();

      expect(find.text('1'), findsNothing);
      expect(find.text('No bills due'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('due bills list overdue first, then this week, then later', (
      tester,
    ) async {
      await pumpScreen(tester, [
        bill('later', daysFromToday(20)),
        bill('soon', daysFromToday(2)),
        bill('late', daysFromToday(-3)),
      ]);
      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(top('OVERDUE · 1'), lessThan(top('Bill late')));
      expect(top('Bill late'), lessThan(top('DUE THIS WEEK · 1')));
      expect(top('DUE THIS WEEK · 1'), lessThan(top('Bill soon')));
      expect(top('Bill soon'), lessThan(top('LATER · 1')));
      expect(top('LATER · 1'), lessThan(top('Bill later')));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a bill can be closed and reopened', (tester) async {
      final db = await pumpScreen(tester, [bill('sub', daysFromToday(3))]);
      expect(find.text('Bill sub'), findsOneWidget);

      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Close Bill sub?'), findsOneWidget);
      await tester.tap(find.text('Close bill'));
      await tester.pumpAndSettle();

      expect(find.text('No bills due'), findsOneWidget);
      expect(find.text('1'), findsNothing);
      expect((await db.collection(expensesPath).get()).docs, isEmpty);

      await openTab(tester, 'History');
      expect(find.text('CLOSED · 1'), findsOneWidget);
      expect(find.text('Bill sub'), findsOneWidget);

      await tester.tap(find.text('Reopen'));
      await tester.pumpAndSettle();
      expect(find.text('No paid or closed bills yet'), findsOneWidget);
      // Back in the Due list: the summary counts it again.
      expect(find.text('1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
