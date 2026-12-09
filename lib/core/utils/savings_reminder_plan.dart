import 'package:timezone/timezone.dart' as tz;
import '../../data/models/savings_goal_model.dart';
import '../../data/models/savings_transfer_model.dart';

class SavingsReminderPlan {
  final SavingsGoalModel goal;
  final tz.TZDateTime date;
  const SavingsReminderPlan(this.goal, this.date);

  static List<SavingsReminderPlan> build(
    List<SavingsGoalModel> goals,
    List<SavingsTransferModel> transfers,
    tz.TZDateTime now,
  ) {
    final deposited = transfers
        .where((t) => !t.isWithdrawal && t.amountMinor > 0)
        .map((t) => '${t.goalId}:${t.date.year}-${t.date.month}')
        .toSet();
    final result = <SavingsReminderPlan>[];
    for (final goal in goals) {
      if (!goal.reminderEnabled ||
          goal.isCompleted ||
          goal.currentAmount >= goal.targetAmount) {
        continue;
      }
      for (var offset = 0; offset < 12; offset++) {
        final month = tz.TZDateTime(now.location, now.year, now.month + offset);
        final last = DateTime(month.year, month.month + 1, 0).day;
        final date = tz.TZDateTime(
          now.location,
          month.year,
          month.month,
          goal.reminderDay.clamp(1, last),
          goal.reminderHour,
          goal.reminderMinute,
        );
        if (date.isAfter(now) &&
            !deposited.contains('${goal.id}:${date.year}-${date.month}')) {
          result.add(SavingsReminderPlan(goal, date));
        }
      }
    }
    result.sort((a, b) => a.date.compareTo(b.date));
    return result;
  }
}
