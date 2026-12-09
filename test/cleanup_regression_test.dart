import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:expense_tracker/data/models/bill_reminder_model.dart';
import 'package:expense_tracker/data/repositories/auth_repository.dart';
import 'package:expense_tracker/presentation/screens/bill_reminders/add_bill_reminder_screen.dart';
import 'package:expense_tracker/presentation/screens/bill_reminders/edit_bill_reminder_screen.dart';
import 'package:expense_tracker/presentation/widgets/bill_recurrence_fields.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  test('discovery preference patches only the selected account', () async {
    final firestore = FakeFirebaseFirestore();
    final repository = AuthRepository(firestore: firestore);
    final alice = firestore.doc('expense_tracker/users/users/alice');
    final bob = firestore.doc('expense_tracker/users/users/bob');
    await alice.set({'name': 'Alice', 'monthlyIncome': 1234.56});
    await bob.set({'name': 'Bob', 'discoverable': false});
    expect(await repository.getDiscoverable('alice'), isFalse);
    await repository.setDiscoverable('alice', true);
    expect(await repository.getDiscoverable('alice'), isTrue);
    expect((await alice.get()).data(), {
      'name': 'Alice',
      'monthlyIncome': 1234.56,
      'discoverable': true,
    });
    expect(await repository.getDiscoverable('bob'), isFalse);
    await repository.setDiscoverable('alice', false);
    expect(await repository.getDiscoverable('alice'), isFalse);
  });

  for (final editing in [false, true]) {
    testWidgets(
      '${editing ? 'Edit' : 'Add'} bill rejects invalid custom intervals',
      (tester) async {
        tester.view.physicalSize = const Size(1000, 1600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final bill = BillReminderModel(
          id: 'bill',
          userId: 'alice',
          billName: 'Rent',
          amount: 100,
          category: 'Rent/EMI',
          dueDate: DateTime(2027, 1, 1),
          recurrenceType: RecurrenceType.custom,
          customIntervalDays: 14,
        );
        await tester.pumpWidget(
          MaterialApp(
            home: editing
                ? EditBillReminderScreen(bill: bill)
                : const AddBillReminderScreen(),
          ),
        );
        if (!editing) {
          await tester.enterText(find.byType(TextFormField).at(0), 'Rent');
          await tester.enterText(find.byType(TextFormField).at(1), '100');
          final dropdown = find.byType(DropdownButtonFormField<RecurrenceType>);
          await tester.ensureVisible(dropdown);
          await tester.tap(dropdown);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Custom Interval').last);
          await tester.pumpAndSettle();
        }
        final interval = find.descendant(
          of: find.byType(BillRecurrenceFields),
          matching: find.byType(TextFormField),
        );
        if (editing) expect(find.text('14'), findsOneWidget);
        final form = tester.state<FormState>(find.byType(Form));
        for (final invalid in ['', '0', '-1', '1.5', 'abc']) {
          await tester.enterText(interval, invalid);
          expect(
            form.validate(),
            isFalse,
            reason: 'Accepted interval: $invalid',
          );
          await tester.pump();
          expect(find.text('Enter valid number of days'), findsOneWidget);
        }
        await tester.enterText(interval, '14');
        expect(form.validate(), isTrue);
        await tester.pump();
        expect(find.text('Enter valid number of days'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
