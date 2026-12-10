import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/savings_goal_provider.dart';
import '../../../data/models/savings_goal_model.dart';
import '../../../core/theme/app_theme.dart';
import 'dart:math' as math;
import 'savings_goal_chat_sheet.dart';
import '../../../core/utils/money.dart';
import '../../widgets/savings_history.dart';
import 'package:uuid/uuid.dart';
import '../../widgets/savings_reminder_fields.dart';
import '../../../core/utils/user_message.dart';

class SavingsGoalDetailScreen extends StatefulWidget {
  final SavingsGoalModel goal;

  const SavingsGoalDetailScreen({super.key, required this.goal});

  @override
  State<SavingsGoalDetailScreen> createState() =>
      _SavingsGoalDetailScreenState();
}

class _SavingsGoalDetailScreenState extends State<SavingsGoalDetailScreen> {
  final _depositController = TextEditingController();
  bool _savingTransfer = false;
  String? _transferId;
  int? _pendingAmount;

  Future<void> _editReminder(SavingsGoalModel goal) async {
    var enabled = goal.reminderEnabled;
    var day = goal.reminderDay;
    var time = TimeOfDay(hour: goal.reminderHour, minute: goal.reminderMinute);
    var busy = false;
    final provider = context.read<SavingsGoalProvider>();
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, update) => PopScope(
          canPop: !busy,
          child: AlertDialog(
            title: const Text('Savings reminder'),
            content: SingleChildScrollView(
              child: IgnorePointer(
                ignoring: busy,
                child: SavingsReminderFields(
                  enabled: enabled,
                  day: day,
                  time: time,
                  onEnabled: (value) => update(() => enabled = value),
                  onDay: (value) => update(() => day = value),
                  onTime: (value) => update(() => time = value),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: busy
                    ? null
                    : () async {
                        update(() => busy = true);
                        try {
                          final saved = await provider.setReminder(
                            goal.copyWith(
                              reminderEnabled: enabled,
                              reminderDay: day,
                              reminderHour: time.hour,
                              reminderMinute: time.minute,
                            ),
                          );
                          if (!dialogContext.mounted) return;
                          if (saved) {
                            Navigator.pop(dialogContext);
                          } else {
                            update(() => busy = false);
                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Allow notifications in device settings to enable reminders.',
                                ),
                              ),
                            );
                          }
                        } catch (_) {
                          if (dialogContext.mounted) {
                            update(() => busy = false);
                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Could not save reminder. Please try again.',
                                ),
                              ),
                            );
                          }
                        }
                      },
                child: Text(busy ? 'Saving…' : 'Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _depositController.dispose();
    super.dispose();
  }

  Future<void> _addDeposit({bool withdrawal = false}) async {
    if (_savingTransfer) return;
    if (_depositController.text.isEmpty) return;

    final minor = Money.parseMinor(_depositController.text);
    if (minor == null || minor <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Enter a positive amount with up to 2 decimal places'),
        ),
      );
      return;
    }

    final amount = minor / 100;
    if (_pendingAmount != minor) _transferId = const Uuid().v4();
    _pendingAmount = minor;
    _savingTransfer = true;
    try {
      final authProvider = context.read<AuthProvider>();
      final savingsProvider = context.read<SavingsGoalProvider>();

      if (withdrawal) {
        await savingsProvider.withdrawFromGoal(
          authProvider.currentUser!.id,
          widget.goal.id,
          amount,
          transferId: _transferId,
        );
      } else {
        await savingsProvider.addDeposit(
          authProvider.currentUser!.id,
          widget.goal.id,
          amount,
          transferId: _transferId,
        );
      }

      if (mounted) {
        _depositController.clear();
        Navigator.pop(context); // Close bottom sheet
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              withdrawal
                  ? '${Money.format(amount)} withdrawn'
                  : '${Money.format(amount)} added to goal!',
            ),
            backgroundColor: AppTheme.successColor,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is StateError && e.message.contains('exceeds')
                  ? "You can't withdraw more than this goal has saved."
                  : e is ArgumentError
                  ? '${e.message}'
                  : userMessage(
                      e,
                      "Couldn't update the goal. Check your connection and try again.",
                    ),
            ),
          ),
        );
      }
    } finally {
      _savingTransfer = false;
    }
  }

  void _showAddDepositSheet({bool withdrawal = false}) {
    _depositController.clear();
    _transferId = const Uuid().v4();
    _pendingAmount = null;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (context) => PopScope(
        canPop: false,
        child: Container(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  withdrawal ? 'Withdraw savings' : 'Add Deposit',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 16),
                TextField(
                  controller: _depositController,
                  keyboardType: TextInputType.number,
                  autofocus: true,
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                  decoration: InputDecoration(
                    labelText: 'Amount',
                    prefixText: '₹ ',
                    prefixStyle: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                SizedBox(height: 24),
                TextButton(
                  onPressed: () {
                    if (!_savingTransfer) Navigator.pop(context);
                  },
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () => _addDeposit(withdrawal: withdrawal),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    padding: EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: Text(
                    withdrawal ? 'Withdraw' : 'Add Deposit',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _deleteGoal() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete Goal?'),
        content: Text(
          'Are you sure you want to delete this savings goal? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      try {
        final authProvider = context.read<AuthProvider>();
        final savingsProvider = context.read<SavingsGoalProvider>();

        await savingsProvider.deleteGoal(
          authProvider.currentUser!.id,
          widget.goal.id,
        );

        if (mounted) {
          Navigator.pop(context);
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Goal deleted')));
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                userMessage(
                  e,
                  "Couldn't delete the goal. Check your connection and try again.",
                ),
              ),
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final savingsProvider = context.watch<SavingsGoalProvider>();
    final goal = savingsProvider.getGoalById(widget.goal.id) ?? widget.goal;

    final progressColor = goal.progress >= 0.75
        ? Colors.green
        : goal.progress >= 0.25
        ? Colors.orange
        : Colors.red;

    return Scaffold(
      appBar: AppBar(
        title: Text('Goal Details'),
        actions: [
          IconButton(
            tooltip: 'Delete goal',
            icon: Icon(Icons.delete),
            onPressed: _deleteGoal,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Circular Progress
            ListTile(
              leading: const Icon(Icons.notifications_outlined),
              title: const Text('Monthly deposit reminder'),
              subtitle: Text(
                goal.reminderEnabled
                    ? 'Day ${goal.reminderDay} at ${TimeOfDay(hour: goal.reminderHour, minute: goal.reminderMinute).format(context)} · skipped after a deposit'
                    : 'Off',
              ),
              onTap: () => _editReminder(goal),
            ),
            if (goal.currentAmount > 0)
              OutlinedButton.icon(
                onPressed: () => _showAddDepositSheet(withdrawal: true),
                icon: const Icon(Icons.account_balance_wallet_outlined),
                label: const Text('Withdraw savings'),
              ),
            SavingsHistory(
              transfers: savingsProvider.transfers
                  .where((t) => t.goalId == goal.id)
                  .toList(),
              loaded: savingsProvider.historyLoaded,
              error: savingsProvider.historyError,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: 200,
              height: 200,
              child: CustomPaint(
                painter: _CircularProgressPainter(
                  progress: goal.progress,
                  color: progressColor,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        goal.emoji ??
                            SavingsGoalCategories.emojis[goal.category] ??
                            '🎯',
                        style: TextStyle(fontSize: 48),
                      ),
                      SizedBox(height: 8),
                      Text(
                        '${(goal.progress * 100).toStringAsFixed(1)}%',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: progressColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(height: 24),

            // Goal Name
            Text(
              goal.name,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 8),
            Text(
              goal.category,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 16,
              ),
            ),
            SizedBox(height: 24),

            // Amount Stats
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    'Saved',
                    Money.format(goal.currentAmount),
                    Colors.green,
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: _buildStatCard(
                    'Target',
                    Money.format(goal.targetAmount),
                    AppTheme.primaryColor,
                  ),
                ),
              ],
            ),
            SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    'Remaining',
                    Money.format(goal.remainingAmount),
                    Colors.orange,
                  ),
                ),
                if (goal.suggestedMonthlySaving != null) ...[
                  SizedBox(width: 12),
                  Expanded(
                    child: _buildStatCard(
                      'Monthly',
                      Money.format(goal.suggestedMonthlySaving!),
                      Colors.blue,
                    ),
                  ),
                ],
              ],
            ),
            SizedBox(height: 24),

            // Target Date Info
            if (goal.targetDate != null) ...[
              Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: goal.daysRemaining! < 0
                      ? Colors.red.withValues(alpha: 0.1)
                      : AppTheme.primaryColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.calendar_today,
                      color: goal.daysRemaining! < 0
                          ? Colors.red
                          : AppTheme.primaryColor,
                    ),
                    SizedBox(width: 8),
                    Text(
                      goal.daysRemaining! < 0
                          ? '${-goal.daysRemaining!} days overdue'
                          : '${goal.daysRemaining} days remaining',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: goal.daysRemaining! < 0
                            ? Colors.red
                            : AppTheme.primaryColor,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 24),
            ],

            // Description
            if (goal.description != null && goal.description!.isNotEmpty) ...[
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(goal.description!, style: TextStyle(fontSize: 14)),
              ),
              SizedBox(height: 24),
            ],

            // AI Coach Button
            if (!goal.isCompleted) ...[
              SizedBox(
                width: double.infinity,
                height: 56,
                child: OutlinedButton.icon(
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (context) => SavingsGoalChatSheet(goal: goal),
                    );
                  },
                  icon: Icon(Icons.psychology, color: AppTheme.primaryColor),
                  label: Text(
                    'AI Savings Coach',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.readableColor(
                        context,
                        AppTheme.primaryColor,
                      ),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: AppTheme.primaryColor, width: 2),
                  ),
                ),
              ),
              SizedBox(height: 12),

              // Add Deposit Button
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton.icon(
                  onPressed: () => _showAddDepositSheet(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                  ),
                  icon: Icon(Icons.add_circle, color: Colors.white),
                  label: Text(
                    'Add Deposit',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ] else ...[
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF146C43), Color(0xFF105C38)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Icon(Icons.check_circle, color: Colors.white, size: 48),
                    SizedBox(height: 8),
                    Text(
                      '🎉 Goal Achieved! 🎉',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(String label, String value, Color color) {
    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              color: AppTheme.readableColor(context, color),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: AppTheme.readableColor(context, color),
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

// Custom painter for circular progress
class _CircularProgressPainter extends CustomPainter {
  final double progress;
  final Color color;

  _CircularProgressPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;

    // Background circle
    final bgPaint = Paint()
      ..color = Colors.grey.shade200
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12;

    canvas.drawCircle(center, radius - 6, bgPaint);

    // Progress arc
    final progressPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round;

    const startAngle = -math.pi / 2;
    final sweepAngle = 2 * math.pi * progress;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius - 6),
      startAngle,
      sweepAngle,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
