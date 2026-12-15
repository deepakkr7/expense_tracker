import '../onboarding/monthly_income_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/expense_provider.dart';
import '../../../providers/budget_provider.dart';
import '../../../providers/savings_goal_provider.dart';
import '../../../core/theme/app_theme.dart';

import '../../widgets/expense_card.dart';
import '../../widgets/load_error_view.dart';
import '../../widgets/alert_banner.dart';
import '../../widgets/monthly_review_bottom_sheet.dart';
import '../expense/all_expenses_screen.dart';
import '../../../core/utils/money.dart';
import '../../../providers/bill_reminder_provider.dart';
import '../../../data/models/bill_reminder_model.dart';
import '../../../data/models/user_model.dart';

class HomeScreen extends StatefulWidget {
  /// Switches the main navigation to the Bills tab.
  final VoidCallback? onOpenBills;
  const HomeScreen({super.key, this.onOpenBills});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

/// Headline: how much of the monthly limit is left.
class _LeftToSpendCard extends StatelessWidget {
  final double spent;
  final double limit;
  const _LeftToSpendCard({required this.spent, required this.limit});

  @override
  Widget build(BuildContext context) {
    final hasLimit = limit > 0;
    final over = hasLimit && spent > limit;
    final white70 = Colors.white.withValues(alpha: 0.8);
    final label = !hasLimit
        ? 'SPENT THIS MONTH'
        : over
        ? 'OVER YOUR LIMIT'
        : 'LEFT TO SPEND THIS MONTH';
    final amount = !hasLimit
        ? spent
        : over
        ? spent - limit
        : limit - spent;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: over
              ? [const Color(0xFF9B1C1C), const Color(0xFFAD2020)]
              : [AppTheme.primaryColor, const Color(0xFF5146C9)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [AppTheme.cardShadow],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: white70,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              Money.format(amount),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 32,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          if (hasLimit) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (spent / limit).clamp(0.0, 1.0),
                minHeight: 6,
                backgroundColor: Colors.white.withValues(alpha: 0.3),
                valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${Money.format(spent)} spent of ${Money.format(limit)}',
              style: TextStyle(color: white70, fontSize: 13),
            ),
          ] else ...[
            const SizedBox(height: 4),
            Text(
              'Set a monthly limit in Profile to see what is left.',
              style: TextStyle(color: white70, fontSize: 13),
            ),
          ],
        ],
      ),
    );
  }
}

class _HomeScreenState extends State<HomeScreen> {
  final Set<String> _dismissedAlerts = {};
  ExpenseProvider? _expenseProvider;
  DateTime? _retainedMonth;

  @override
  void initState() {
    super.initState();
    _loadData();
    _checkMonthlyReview();
  }

  @override
  void dispose() {
    final month = _retainedMonth;
    if (month != null) _expenseProvider?.releaseMonth(month);
    super.dispose();
  }

  void _checkMonthlyReview() {
    final authProvider = context.read<AuthProvider>();
    final user = authProvider.currentUser;

    if (user == null) return;

    final now = DateTime.now();
    // Check if it's the last 5 days of the month
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final isEndOfMonth = now.day >= daysInMonth - 4;

    if (!isEndOfMonth) return;

    // Check if review was already done this month
    if (user.lastMonthReviewCompleted != null) {
      final lastReview = user.lastMonthReviewCompleted!;
      // If reviewed in current month, don't show again
      if (lastReview.year == now.year && lastReview.month == now.month) {
        return;
      }
    }

    // Show review bottom sheet after a short delay
    Future.delayed(Duration(seconds: 2), () {
      if (mounted) {
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (context) => MonthlyReviewBottomSheet(),
        );
      }
    });
  }

  Widget _buildStatsRow(
    UserModel? user,
    double spent,
    SavingsGoalProvider savingsProvider,
  ) {
    final colors = Theme.of(context).colorScheme;
    Widget stat(String label, Widget value, {Widget? trailing}) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 2),
          value,
        ],
      ),
    );
    Widget amount(double value, Color color) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        Money.format(value),
        style: TextStyle(
          color: color,
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    final Widget available;
    if (savingsProvider.historyError != null) {
      available = InkWell(
        onTap: () => savingsProvider.loadHistory(user!.id),
        child: Text(
          'Retry',
          style: TextStyle(
            color: colors.primary,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    } else if (!savingsProvider.historyLoaded) {
      available = const Padding(
        padding: EdgeInsets.only(top: 8, right: 12),
        child: LinearProgressIndicator(),
      );
    } else {
      available = amount(
        savingsProvider.availableBalance(
          user?.monthlyIncome ?? 0,
          spent,
          DateTime.now(),
        ),
        colors.onSurface,
      );
    }
    final info = SizedBox(
      width: 28,
      height: 20,
      child: IconButton(
        padding: EdgeInsets.zero,
        iconSize: 16,
        icon: const Icon(Icons.info_outline),
        tooltip: 'How available balance is calculated',
        onPressed: () => _showBalanceInfo(context),
      ),
    );
    final items = [
      (
        'Income',
        amount(
          user?.monthlyIncome ?? 0,
          AppTheme.readableColor(context, AppTheme.successColor),
        ),
        null,
      ),
      (
        'Spent',
        amount(spent, AppTheme.readableColor(context, AppTheme.errorColor)),
        null,
      ),
      ('Available', available, info),
    ];
    // Three columns get too narrow at large text sizes; stack them as rows.
    final stacked = MediaQuery.textScalerOf(context).scale(10) > 13;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: stacked
          ? Column(
              children: [
                for (final (label, value, trailing) in items)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Text(
                          label,
                          style: TextStyle(
                            color: colors.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                        ?trailing,
                        const SizedBox(width: 12),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: value,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ),
                  ),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (label, value, trailing) in items)
                  stat(label, value, trailing: trailing),
              ],
            ),
    );
  }

  /// The most urgent unpaid bill: the oldest overdue one, otherwise the
  /// next one due.
  BillReminderModel? _nextBill(BillReminderProvider bills) {
    final byStatus = bills.getBillsByStatus();
    final candidates = byStatus['overdue']!.isNotEmpty
        ? byStatus['overdue']!
        : byStatus['upcoming']!;
    if (candidates.isEmpty) return null;
    return candidates.reduce((a, b) => a.dueDate.isBefore(b.dueDate) ? a : b);
  }

  Widget _buildNextBill(BillReminderModel bill) {
    final colors = Theme.of(context).colorScheme;
    final today = DateTime.now();
    final days = DateTime(
      bill.dueDate.year,
      bill.dueDate.month,
      bill.dueDate.day,
    ).difference(DateTime(today.year, today.month, today.day)).inDays;
    final overdue = bill.isOverdue;
    final when = overdue
        ? '${-days} ${days == -1 ? 'day' : 'days'} overdue'
        : days == 0
        ? 'due today'
        : 'in $days ${days == 1 ? 'day' : 'days'}';
    final accent = overdue
        ? AppTheme.readableColor(context, AppTheme.errorColor)
        : colors.onSurfaceVariant;
    return Material(
      color: colors.surfaceContainer,
      borderRadius: BorderRadius.circular(14),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        onTap: widget.onOpenBills,
        leading: Icon(
          overdue ? Icons.error_outline : Icons.receipt_long,
          color: overdue ? accent : colors.primary,
        ),
        title: Text(
          '${overdue ? 'Overdue' : 'Next bill'}: ${bill.billName}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${Money.format(bill.amount)} · $when',
          style: TextStyle(color: accent),
        ),
        trailing: widget.onOpenBills == null
            ? null
            : const Icon(Icons.chevron_right),
      ),
    );
  }

  void _showBalanceInfo(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Available balance'),
        content: const Text(
          'Income − expenses − savings deposits + savings withdrawals, '
          'from what you recorded this month. It does not include any '
          'money already in your bank account.\n\n'
          'Your monthly limit only tracks expenses, so money moved to '
          'savings is not counted against it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  void _loadData() {
    final authProvider = context.read<AuthProvider>();
    final expenseProvider = context.read<ExpenseProvider>();
    final budgetProvider = context.read<BudgetProvider>();

    if (authProvider.currentUser != null) {
      final userId = authProvider.currentUser!.id;
      final now = DateTime.now();

      final month = DateTime(now.year, now.month);
      expenseProvider.loadRecentExpenses(userId);
      // Refreshing (or a new calendar month) swaps the retained month
      // instead of holding the same one twice.
      if (_retainedMonth != month) {
        expenseProvider.retainMonth(userId, month);
        final previous = _retainedMonth;
        if (previous != null) expenseProvider.releaseMonth(previous);
        _retainedMonth = month;
        _expenseProvider = expenseProvider;
      }
      context.read<SavingsGoalProvider>().loadHistory(userId);
      budgetProvider.subscribeToBudget(userId, now);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final expenseProvider = context.watch<ExpenseProvider>();
    final budgetProvider = context.watch<BudgetProvider>();
    final savingsProvider = context.watch<SavingsGoalProvider>();
    final billProvider = context.watch<BillReminderProvider>();

    final user = authProvider.currentUser;
    final now = DateTime.now();
    final summary = expenseProvider.monthSummary(
      _retainedMonth ?? DateTime(now.year, now.month),
    );
    final recentExpenses = expenseProvider.recentExpenses;
    final monthlyTotal = summary.total;
    final categoryTotals = summary.categoryTotals;
    final overBudgetCategories = budgetProvider.getOverBudgetCategories(
      categoryTotals,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Hi, ${user?.name ?? 'User'}!',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          GestureDetector(
            onTap: () {
              Navigator.pushNamed(context, '/profile');
            },
            child: Padding(
              padding: EdgeInsets.only(right: 16),
              child: CircleAvatar(
                radius: 18,
                backgroundImage:
                    user?.photoUrl != null && user!.photoUrl!.isNotEmpty
                    ? NetworkImage(user.photoUrl!)
                    : null,
                backgroundColor: AppTheme.primaryColor,
                child: user?.photoUrl == null || user!.photoUrl!.isEmpty
                    ? Text(
                        user?.name.isNotEmpty == true
                            ? user!.name[0].toUpperCase()
                            : 'U',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      )
                    : null,
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          _loadData();
        },
        child: SingleChildScrollView(
          physics: AlwaysScrollableScrollPhysics(),
          // Clears the docked + button that rises above the bottom bar.
          padding: EdgeInsets.fromLTRB(16, 16, 16, AppTheme.fabClearance),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (authProvider.currentUser != null &&
                  (authProvider.currentUser!.lastIncomeSetMonth?.month !=
                          DateTime.now().month ||
                      authProvider.currentUser!.lastIncomeSetMonth?.year !=
                          DateTime.now().year))
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Review this month’s income'),
                        const Text(
                          'Update your income to keep your budget useful.',
                        ),
                        Wrap(
                          spacing: 8,
                          children: [
                            TextButton(
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const MonthlyIncomeScreen(),
                                ),
                              ),
                              child: const Text('Update income'),
                            ),
                            if (authProvider.currentUser!.lastEnteredIncome > 0)
                              TextButton(
                                onPressed: () async {
                                  try {
                                    await authProvider.updateUser(
                                      authProvider.currentUser!.copyWith(
                                        monthlyIncome: authProvider
                                            .currentUser!
                                            .lastEnteredIncome,
                                        lastIncomeSetMonth: DateTime.now(),
                                        incomeSetupCompleted: true,
                                      ),
                                      updateIncome: true,
                                    );
                                  } catch (_) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Could not save. Please try again.',
                                          ),
                                        ),
                                      );
                                    }
                                  }
                                },
                                child: const Text('Use last month’s income'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              // Budget Alerts
              if (overBudgetCategories.isNotEmpty)
                ...overBudgetCategories.entries
                    .where((entry) => !_dismissedAlerts.contains(entry.key))
                    .map(
                      (entry) => Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: AlertBanner(
                          category: entry.key,
                          percentage: entry.value,
                          onDismiss: () {
                            setState(() {
                              _dismissedAlerts.add(entry.key);
                            });
                          },
                        ),
                      ),
                    ),

              // Headline, then the smaller numbers behind it.
              _LeftToSpendCard(
                spent: monthlyTotal,
                limit: user?.effectiveSpendingLimit ?? 0,
              ),
              const SizedBox(height: 12),
              _buildStatsRow(user, monthlyTotal, savingsProvider),
              if (_nextBill(billProvider) case final bill?) ...[
                const SizedBox(height: 12),
                _buildNextBill(bill),
              ],
              const SizedBox(height: 24),

              // Recent Expenses
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      'Recent Transactions',
                      style: Theme.of(context).textTheme.displaySmall,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => AllExpensesScreen()),
                      );
                    },
                    child: Text('See All'),
                  ),
                ],
              ),
              SizedBox(height: 12),

              // Expenses List
              if (expenseProvider.isLoading)
                Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (recentExpenses.isEmpty &&
                  expenseProvider.recentLoadFailed)
                LoadErrorView(what: 'transactions', onRetry: _loadData)
              else if (recentExpenses.isEmpty)
                Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Column(
                      children: [
                        Icon(
                          Icons.receipt_long_outlined,
                          size: 64,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        SizedBox(height: 16),
                        Text(
                          'No transactions yet',
                          style: Theme.of(context).textTheme.bodyLarge
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ...recentExpenses.map(
                  (expense) => ExpenseCard(expense: expense),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
