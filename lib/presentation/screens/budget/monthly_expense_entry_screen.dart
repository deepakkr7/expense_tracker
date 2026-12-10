import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/expense_provider.dart';
import '../../../providers/budget_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/money.dart';

class MonthlyExpenseEntryScreen extends StatefulWidget {
  const MonthlyExpenseEntryScreen({super.key});

  @override
  State<MonthlyExpenseEntryScreen> createState() =>
      _MonthlyExpenseEntryScreenState();
}

class _MonthlyExpenseEntryScreenState extends State<MonthlyExpenseEntryScreen> {
  DateTime _selectedMonth = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    1,
  );

  ExpenseProvider? _expenseProvider;
  DateTime? _retainedMonth;

  @override
  void dispose() {
    final month = _retainedMonth;
    if (month != null) _expenseProvider?.releaseMonth(month);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // Defer loading until after build completes
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadMonthData();
    });
  }

  void _loadMonthData() {
    final authProvider = context.read<AuthProvider>();
    final expenseProvider = context.read<ExpenseProvider>();
    final budgetProvider = context.read<BudgetProvider>();

    if (authProvider.currentUser != null) {
      expenseProvider.retainMonth(authProvider.currentUser!.id, _selectedMonth);
      final previous = _retainedMonth;
      if (previous != null) expenseProvider.releaseMonth(previous);
      _retainedMonth = _selectedMonth;
      _expenseProvider = expenseProvider;
      budgetProvider.loadBudget(authProvider.currentUser!.id, _selectedMonth);
    }
  }

  void _previousMonth() {
    setState(() {
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month - 1,
        1,
      );
      _loadMonthData();
    });
  }

  void _nextMonth() {
    setState(() {
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + 1,
        1,
      );
      _loadMonthData();
    });
  }

  bool _isCurrentMonth() {
    final now = DateTime.now();
    return _selectedMonth.year == now.year && _selectedMonth.month == now.month;
  }

  @override
  Widget build(BuildContext context) {
    final expenseProvider = context.watch<ExpenseProvider>();
    final budgetProvider = context.watch<BudgetProvider>();
    final summary = expenseProvider.monthSummary(_selectedMonth);
    final categoryTotals = summary.categoryTotals;
    final monthlyTotal = summary.total;
    final budget = budgetProvider.currentBudget;
    final monthName = DateFormat('MMMM yyyy').format(_selectedMonth);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Monthly Overview', style: TextStyle(fontSize: 16)),
            Text(
              monthName,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.normal),
            ),
          ],
        ),
        elevation: 0,
        actions: [
          // Previous Month
          IconButton(
            icon: Icon(Icons.chevron_left),
            onPressed: _previousMonth,
            tooltip: 'Previous Month',
          ),
          // Current Month Indicator
          if (!_isCurrentMonth())
            TextButton(
              onPressed: () {
                setState(() {
                  _selectedMonth = DateTime(
                    DateTime.now().year,
                    DateTime.now().month,
                    1,
                  );
                  _loadMonthData();
                });
              },
              child: Text('Today', style: TextStyle(fontSize: 12)),
            ),
          // Next Month (disabled if current or future)
          IconButton(
            icon: Icon(Icons.chevron_right),
            onPressed: _isCurrentMonth() ? null : _nextMonth,
            tooltip: 'Next Month',
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Monthly Summary Card
            Container(
              padding: EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: AppTheme.primaryGradient,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [AppTheme.cardShadow],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Total Expenses',
                    style: TextStyle(color: Colors.white, fontSize: 14),
                  ),
                  SizedBox(height: 8),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      Money.format(monthlyTotal),
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 36,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (budget != null) ...[
                    SizedBox(height: 8),
                    Text(
                      'Budget: ${Money.format(budget.categoryBudgets.values.fold(0.0, (sum, val) => sum + val))}',
                      style: TextStyle(color: Colors.white, fontSize: 14),
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(height: 24),

            // Category Breakdown Header
            Text(
              'Category Breakdown',
              style: Theme.of(context).textTheme.displaySmall,
            ),
            SizedBox(height: 16),

            // Category Cards
            if (categoryTotals.isEmpty)
              Center(
                child: Padding(
                  padding: EdgeInsets.all(48),
                  child: Column(
                    children: [
                      Icon(
                        Icons.receipt_long_outlined,
                        size: 64,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      SizedBox(height: 16),
                      Text(
                        'No expenses this month',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 16,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Start adding expenses to see breakdown',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...AppConstants.expenseCategories.map((category) {
                final spent = categoryTotals[category] ?? 0.0;
                final budgetAmount = budget?.categoryBudgets[category] ?? 0.0;
                final percentage = budgetAmount > 0
                    ? (spent / budgetAmount)
                    : 0.0;
                final icon =
                    AppConstants.categoryIcons[category] ?? Icons.category;
                final color =
                    AppConstants.categoryColors[category] ?? Colors.grey;

                // Only show categories with expenses or budget
                if (spent == 0 && budgetAmount == 0) {
                  return SizedBox.shrink();
                }

                return Card(
                  margin: EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(icon, color: color, size: 24),
                            ),
                            SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    category,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 16,
                                    ),
                                  ),
                                  if (budgetAmount > 0)
                                    Text(
                                      'Budget: ${Money.format(budgetAmount)}',
                                      style: TextStyle(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onSurfaceVariant,
                                        fontSize: 12,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            // Shrinks rather than squeezing the category
                            // name at large text sizes.
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth:
                                    MediaQuery.sizeOf(context).width * 0.3,
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      Money.format(spent),
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: percentage > 1.0
                                            ? AppTheme.readableColor(
                                                context,
                                                AppTheme.errorColor,
                                              )
                                            : Theme.of(
                                                context,
                                              ).colorScheme.onSurface,
                                      ),
                                    ),
                                    if (budgetAmount > 0)
                                      Text(
                                        '${(percentage * 100).toStringAsFixed(0)}%',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: percentage > 0.8
                                              ? AppTheme.readableColor(
                                                  context,
                                                  percentage > 1.0
                                                      ? AppTheme.errorColor
                                                      : AppTheme.warningColor,
                                                )
                                              : Theme.of(
                                                  context,
                                                ).colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (budgetAmount > 0) ...[
                          SizedBox(height: 12),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: percentage > 1.0 ? 1.0 : percentage,
                              minHeight: 8,
                              backgroundColor: Theme.of(
                                context,
                              ).colorScheme.surfaceContainerHighest,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                percentage > 1.0
                                    ? AppTheme.errorColor
                                    : percentage > 0.8
                                    ? AppTheme.warningColor
                                    : AppTheme.successColor,
                              ),
                            ),
                          ),
                          SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                percentage > 1.0
                                    ? 'Over budget!'
                                    : percentage > 0.8
                                    ? 'Near limit'
                                    : 'On track',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.readableColor(
                                    context,
                                    percentage > 1.0
                                        ? AppTheme.errorColor
                                        : percentage > 0.8
                                        ? AppTheme.warningColor
                                        : AppTheme.successColor,
                                  ),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                'Remaining: ${Money.format((budgetAmount - spent))}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
