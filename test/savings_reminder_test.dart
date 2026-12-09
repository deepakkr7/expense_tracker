import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:expense_tracker/presentation/widgets/savings_reminder_fields.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:expense_tracker/core/utils/savings_reminder_plan.dart';
import 'package:expense_tracker/data/models/savings_goal_model.dart';
import 'package:expense_tracker/data/models/savings_transfer_model.dart';
import 'package:expense_tracker/data/repositories/savings_goal_repository.dart';

void main() {
  testWidgets('users can opt in and choose a separate day for a goal', (
    tester,
  ) async {
    var enabled = false;
    var day = 5;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, update) => SavingsReminderFields(
              enabled: enabled,
              day: day,
              time: const TimeOfDay(hour: 20, minute: 0),
              onEnabled: (value) => update(() => enabled = value),
              onDay: (value) => update(() => day = value),
              onTime: (_) {},
            ),
          ),
        ),
      ),
    );
    expect(find.byType(DropdownButtonFormField<int>), findsNothing);
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('10').last);
    await tester.pumpAndSettle();
    expect(day, 10);
    expect(enabled, isTrue);
    expect(find.text('Reminder time'), findsOneWidget);
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    expect(enabled, isFalse);
    expect(find.byType(DropdownButtonFormField<int>), findsNothing);
  });
  setUpAll(tzdata.initializeTimeZones);
  SavingsGoalModel goal(String id, int day) => SavingsGoalModel(
    id: id,
    userId: 'u',
    name: id,
    targetAmount: 1000,
    createdDate: DateTime(2026),
    category: 'Other',
    reminderEnabled: true,
    reminderDay: day,
    reminderHour: 20,
  );
  SavingsTransferModel transfer(
    String goalId,
    DateTime date, {
    bool withdrawal = false,
  }) => SavingsTransferModel(
    id: 't',
    goalId: goalId,
    goalName: goalId,
    amountMinor: 100,
    isWithdrawal: withdrawal,
    date: date,
  );

  test(
    'each goal uses its date; deposits skip only their own month and goal',
    () {
      final now = tz.TZDateTime(tz.getLocation('Asia/Kolkata'), 2026, 10, 1);
      final plan = SavingsReminderPlan.build(
        [goal('a', 5), goal('b', 10)],
        [
          transfer('a', DateTime(2026, 10, 2)),
          transfer('b', DateTime(2026, 9, 2)),
        ],
        now,
      );
      expect(
        plan.where((p) => p.goal.id == 'a' && p.date.month == 10),
        isEmpty,
      );
      expect(plan.first.goal.id, 'b');
      expect(plan.first.date.day, 10);
      expect(plan.first.date.hour, 20);
      expect(plan.first.date.minute, 0);
      expect(
        plan
            .where((p) => p.goal.id == 'a' && p.date.month == 11)
            .single
            .date
            .day,
        5,
      );
      final withdrawal = SavingsReminderPlan.build(
        [goal('a', 5)],
        [transfer('a', DateTime(2026, 10, 2), withdrawal: true)],
        now,
      );
      expect(withdrawal.first.date.month, 10);
    },
  );
  test(
    'month ends clamp, past dates do not fire, and inactive goals are skipped',
    () {
      final now = tz.TZDateTime(tz.getLocation('America/New_York'), 2027, 2, 1);
      final plan = SavingsReminderPlan.build([goal('a', 31)], [], now);
      expect(plan.first.date.day, 28);
      expect(plan[1].date.day, 31);
      expect(plan.first.date.hour, 20);
      expect(plan[1].date.hour, 20);
      expect(
        plan.first.date.timeZoneOffset,
        isNot(plan[1].date.timeZoneOffset),
      );
      expect(
        SavingsReminderPlan.build(
          [goal('a', 5)],
          [],
          tz.TZDateTime(now.location, 2027, 2, 6),
        ).first.date.month,
        3,
      );
      expect(
        SavingsReminderPlan.build(
          [
            goal('a', 5).copyWith(reminderEnabled: false),
            goal('b', 5).copyWith(isCompleted: true),
            goal('c', 5).copyWith(currentAmount: 1000),
          ],
          [],
          now,
        ),
        isEmpty,
      );
    },
  );
  test(
    'reminder settings round trip and patch without overwriting deposits',
    () async {
      final db = FakeFirebaseFirestore();
      final repo = SavingsGoalRepository(firestore: db);
      final original = goal('a', 31).copyWith(reminderMinute: 25);
      await repo.addGoal(original);
      await repo.addDeposit('u', 'a', 25);
      await repo.setReminder(
        original.copyWith(reminderDay: 7, reminderHour: 18),
      );
      final saved = (await repo.getGoalsStream('u').first).single;
      expect(saved.currentAmount, 25);
      expect(saved.reminderEnabled, isTrue);
      expect(saved.reminderDay, 7);
      expect(saved.reminderHour, 18);
      expect(saved.reminderMinute, 25);
      final legacy = original.toMap()
        ..remove('reminderEnabled')
        ..remove('reminderDay')
        ..remove('reminderHour')
        ..remove('reminderMinute');
      expect(SavingsGoalModel.fromMap(legacy).reminderEnabled, isFalse);
    },
  );
}
