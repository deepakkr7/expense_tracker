import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/savings_goal_provider.dart';
import '../../../data/models/savings_goal_model.dart';
import '../../../core/theme/app_theme.dart';
import 'add_savings_goal_screen.dart';
import 'savings_goal_detail_screen.dart';
import '../../widgets/load_error_view.dart';
import '../../widgets/savings_history.dart';
import '../../../core/utils/money.dart';

class SavingsGoalsScreen extends StatefulWidget {
  const SavingsGoalsScreen({super.key});

  @override
  State<SavingsGoalsScreen> createState() => _SavingsGoalsScreenState();
}

class _SavingsGoalsScreenState extends State<SavingsGoalsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadGoals();
    });
  }

  void _loadGoals() {
    final authProvider = context.read<AuthProvider>();
    final savingsProvider = context.read<SavingsGoalProvider>();

    if (authProvider.currentUser != null) {
      savingsProvider.loadGoals(authProvider.currentUser!.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final savingsProvider = context.watch<SavingsGoalProvider>();

    return Scaffold(
      appBar: AppBar(title: Text('Savings Goals')),
      body: savingsProvider.isLoading
          ? Center(child: CircularProgressIndicator())
          : savingsProvider.loadFailed
          ? LoadErrorView(what: 'savings goals', onRetry: _loadGoals)
          : savingsProvider.goals.isEmpty
          ? SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const Text('No savings goals'),
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AddSavingsGoalScreen(),
                      ),
                    ),
                    child: const Text('Create a goal'),
                  ),
                  SavingsHistory(
                    transfers: savingsProvider.transfers,
                    loaded: savingsProvider.historyLoaded,
                    error: savingsProvider.historyError,
                  ),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16, 16, 16, AppTheme.fabClearance),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Total Progress Card
                  _buildTotalProgressCard(savingsProvider),
                  SizedBox(height: 24),

                  // Active Goals
                  if (savingsProvider.activeGoals.isNotEmpty) ...[
                    Text(
                      'Active Goals',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 12),
                    ...savingsProvider.activeGoals.map(
                      (goal) => _buildGoalCard(goal),
                    ),
                    SizedBox(height: 24),
                  ],

                  // Completed Goals
                  if (savingsProvider.completedGoals.isNotEmpty) ...[
                    Row(
                      children: [
                        Text(
                          'Completed',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(width: 8),
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.green.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${savingsProvider.completedGoals.length}',
                            style: TextStyle(
                              color: AppTheme.readableColor(
                                context,
                                Colors.green,
                              ),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 12),
                    ...savingsProvider.completedGoals.map(
                      (goal) => _buildGoalCard(goal),
                    ),
                    SizedBox(height: 24),
                  ],

                  // History comes after the goals it belongs to.
                  SavingsHistory(
                    transfers: savingsProvider.transfers,
                    loaded: savingsProvider.historyLoaded,
                    error: savingsProvider.historyError,
                  ),
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => AddSavingsGoalScreen()),
          );
          _loadGoals();
        },
        icon: Icon(Icons.add),
        label: Text('New Goal'),
        backgroundColor: AppTheme.primaryColor,
      ),
    );
  }

  Widget _buildTotalProgressCard(SavingsGoalProvider provider) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.primaryColor, Color(0xFF5146C9)],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total Saved',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 14,
                      ),
                    ),
                    SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        Money.format(provider.totalSaved),
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Total Target',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 14,
                      ),
                    ),
                    SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        Money.format(provider.totalTarget),
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: provider.totalProgress,
              backgroundColor: Colors.white.withValues(alpha: 0.3),
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              minHeight: 8,
            ),
          ),
          SizedBox(height: 8),
          Text(
            '${(provider.totalProgress * 100).toStringAsFixed(1)}% Complete',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _buildGoalCard(SavingsGoalModel goal) {
    final progressColor = goal.progress >= 0.75
        ? Colors.green
        : goal.progress >= 0.25
        ? Colors.orange
        : Colors.red;

    return Card(
      margin: EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => SavingsGoalDetailScreen(goal: goal),
            ),
          );
          _loadGoals();
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  // Emoji/Icon
                  Container(
                    padding: EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: progressColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      goal.emoji ??
                          SavingsGoalCategories.emojis[goal.category] ??
                          '🎯',
                      style: TextStyle(fontSize: 24),
                    ),
                  ),
                  SizedBox(width: 12),
                  // Name & Category
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          goal.name,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          goal.category,
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Amount
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        Money.format(goal.currentAmount),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: progressColor,
                        ),
                      ),
                      Text(
                        'of ${Money.format(goal.targetAmount)}',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              SizedBox(height: 12),
              // Progress Bar
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: goal.progress,
                  backgroundColor: Theme.of(
                    context,
                  ).colorScheme.surfaceContainerHighest,
                  valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                  minHeight: 6,
                ),
              ),
              SizedBox(height: 8),
              // Progress Info: wraps at large text sizes.
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 12,
                children: [
                  Text(
                    '${(goal.progress * 100).toStringAsFixed(1)}% Complete',
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (goal.daysRemaining != null)
                    Text(
                      goal.daysRemaining! < 0
                          ? '${-goal.daysRemaining!} days overdue'
                          : '${goal.daysRemaining} days left',
                      style: TextStyle(
                        fontSize: 12,
                        color: goal.daysRemaining! < 0
                            ? Colors.red
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
