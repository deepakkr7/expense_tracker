import 'dart:async';

import 'package:expense_tracker/core/constants/app_constants.dart';
import 'package:expense_tracker/core/services/deepseek_service.dart';
import 'package:expense_tracker/core/services/notification_service.dart';
import 'package:expense_tracker/data/models/bill_reminder_model.dart';
import 'package:expense_tracker/data/repositories/bill_reminder_repository.dart';
import 'package:expense_tracker/providers/bill_reminder_provider.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tz;

class StreamingBillRepository extends BillReminderRepository {
  StreamingBillRepository() : super(firestore: FakeFirebaseFirestore());
  final stream = StreamController<List<BillReminderModel>>();

  @override
  Stream<List<BillReminderModel>> getBillRemindersStream(String userId) =>
      stream.stream;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('AI debt allocation is accepted by the budget category list', () {
    final plan = DeepSeekService.parseBudgetResponse(
      '{"Debt Repayment": 2000, "Food & Dining": 1000}',
      AppConstants.budgetCategories,
    );
    expect(plan['Debt Repayment'], 2000);
    expect(
      () => DeepSeekService.parseBudgetResponse(
        '{"Unknown": 2000}',
        AppConstants.budgetCategories,
      ),
      throwsFormatException,
    );
  });

  for (final pauseAt in ['cancel', 'permission', 'zonedSchedule']) {
    test('closing bill session during $pauseAt leaves no reminders', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      tz.initializeTimeZones();
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const notifications = MethodChannel(
        'dexterous.com/flutter/local_notifications',
      );
      const permissions = MethodChannel(
        'flutter.baseflow.com/permissions/methods',
      );
      final reached = Completer<void>();
      final resume = Completer<void>();
      final pending = <int>{};
      var schedules = 0;
      Future<void> pause(String operation) async {
        if (operation == pauseAt && !reached.isCompleted) {
          reached.complete();
          await resume.future;
        }
      }

      messenger.setMockMethodCallHandler(permissions, (call) async {
        await pause('permission');
        return 1;
      });
      messenger.setMockMethodCallHandler(notifications, (call) async {
        if (call.method == 'cancelAll') {
          pending.clear();
        } else if (call.method == 'cancel') {
          await pause('cancel');
          pending.remove(call.arguments['id']);
        } else if (call.method == 'zonedSchedule') {
          schedules++;
          await pause('zonedSchedule');
          pending.add(call.arguments['id'] as int);
        }
        return null;
      });
      final repository = StreamingBillRepository();
      final provider = BillReminderProvider(repository: repository);
      addTearDown(() async {
        if (!resume.isCompleted) resume.complete();
        await repository.stream.close();
        messenger.setMockMethodCallHandler(notifications, null);
        messenger.setMockMethodCallHandler(permissions, null);
        debugDefaultTargetPlatformOverride = null;
      });
      provider.loadBills('u');
      repository.stream.add([
        for (final id in ['first', 'second'])
          BillReminderModel(
            id: id,
            userId: 'u',
            billName: id,
            amount: 100,
            category: 'Rent/EMI',
            dueDate: DateTime.now().add(const Duration(days: 10)),
          ),
      ]);
      await reached.future.timeout(const Duration(seconds: 5));
      provider.dispose();
      await NotificationService().cancelAll();
      resume.complete();
      // Drain plugin continuations from the stream-triggered refresh.
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(pending, isEmpty);
      expect(schedules, pauseAt == 'zonedSchedule' ? 1 : 0);
      await provider.refreshReminders();
      expect(pending, isEmpty);
    });
  }
}
