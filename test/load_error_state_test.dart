import 'dart:async';

import 'package:expense_tracker/data/models/bill_reminder_model.dart';
import 'package:expense_tracker/data/repositories/bill_reminder_repository.dart';
import 'package:expense_tracker/presentation/screens/bill_reminders/bill_reminders_screen.dart';
import 'package:expense_tracker/providers/auth_provider.dart';
import 'package:expense_tracker/providers/bill_reminder_provider.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import 'bill_close_test.dart' show BillAuth;

/// A bills stream the test controls, to make loading fail and then recover.
class ControlledBillRepository extends BillReminderRepository {
  ControlledBillRepository() : super(firestore: FakeFirebaseFirestore());
  final controller = StreamController<List<BillReminderModel>>.broadcast();
  var subscriptions = 0;

  @override
  Stream<List<BillReminderModel>> getBillRemindersStream(String userId) {
    subscriptions++;
    return controller.stream;
  }
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  test(
    'a failed load is reported apart from action errors and clears on data',
    () async {
      final repo = ControlledBillRepository();
      final provider = BillReminderProvider(repository: repo)..loadBills('u');
      expect(provider.loadFailed, isFalse);

      repo.controller.addError(Exception('permission-denied'));
      await Future<void>.delayed(Duration.zero);
      expect(provider.loadFailed, isTrue);

      repo.controller.add(const []);
      await Future<void>.delayed(Duration.zero);
      expect(provider.loadFailed, isFalse);
      provider.dispose();
    },
  );

  testWidgets(
    'bills screen shows Retry instead of "no bills" when loading fails',
    (tester) async {
      final repo = ControlledBillRepository();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>(create: (_) => BillAuth()),
            ChangeNotifierProvider(
              create: (_) => BillReminderProvider(repository: repo),
            ),
          ],
          child: const MaterialApp(home: BillRemindersScreen()),
        ),
      );
      await tester.pump();
      repo.controller.addError(Exception('unavailable'));
      // One frame delivers the error, the next rebuilds with it.
      await tester.pump();
      await tester.pump();

      expect(find.text("Couldn't load your bills"), findsOneWidget);
      expect(find.text('No upcoming bills'), findsNothing);

      final before = repo.subscriptions;
      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(repo.subscriptions, before + 1);

      repo.controller.add(const []);
      await tester.pump();
      await tester.pump();
      expect(find.text("Couldn't load your bills"), findsNothing);
      expect(find.text('No upcoming bills'), findsOneWidget);
    },
  );
}
