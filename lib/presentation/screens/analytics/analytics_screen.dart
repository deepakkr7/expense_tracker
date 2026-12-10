import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/expense_provider.dart';
import '../../../providers/budget_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../widgets/charts/category_pie_chart.dart';
import '../../widgets/charts/spending_line_chart.dart';
import '../../widgets/charts/budget_comparison_chart.dart';
import '../../../core/utils/money.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  ExpenseProvider? _expenseProvider;
  DateTime? _retainedMonth;

  @override
  void initState() {
    super.initState();
    // Loading notifies listeners, which must not happen while the first
    // frame is still being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadData();
    });
  }

  @override
  void dispose() {
    final month = _retainedMonth;
    if (month != null) _expenseProvider?.releaseMonth(month);
    super.dispose();
  }

  void _loadData() {
    final authProvider = context.read<AuthProvider>();
    final userId = authProvider.currentUser?.id;

    if (userId != null) {
      final expenseProvider = context.read<ExpenseProvider>();
      expenseProvider.retainMonth(userId, _selectedMonth);
      final previous = _retainedMonth;
      if (previous != null) expenseProvider.releaseMonth(previous);
      _retainedMonth = _selectedMonth;
      _expenseProvider = expenseProvider;
      context.read<BudgetProvider>().loadBudget(userId, _selectedMonth);
      context.read<ExpenseProvider>().loadMonthlyTrend(userId, _selectedMonth);
    }
  }

  void _changeMonth(int delta) {
    setState(() {
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + delta,
      );
    });
    _loadData();
  }

  @override
  Widget build(BuildContext context) {
    final expenseProvider = context.watch<ExpenseProvider>();
    final budgetProvider = context.watch<BudgetProvider>();

    // Get data for current month
    final summary = expenseProvider.monthSummary(_selectedMonth);
    final categoryTotals = summary.categoryTotals;
    final monthlyTotal = summary.total;

    // Get budget data
    final currentBudget = budgetProvider.currentBudget;

    // Prepare monthly trend data (last 6 months)
    final monthlyTrend = expenseProvider.monthlyTrend;

    return Scaffold(
      appBar: AppBar(
        // Shrinks rather than truncating when the month picker and a
        // large text size leave little room.
        title: FittedBox(fit: BoxFit.scaleDown, child: Text('Analytics')),
        actions: [
          IconButton(
            icon: Icon(Icons.chevron_left),
            onPressed: () => _changeMonth(-1),
            tooltip: 'Previous Month',
          ),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Center(
              child: Text(
                DateFormat('MMM yyyy').format(_selectedMonth),
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
          IconButton(
            icon: Icon(Icons.chevron_right),
            onPressed:
                _selectedMonth.month == DateTime.now().month &&
                    _selectedMonth.year == DateTime.now().year
                ? null
                : () => _changeMonth(1),
            tooltip: 'Next Month',
          ),
        ],
      ),
      body: expenseProvider.isLoading
          ? Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Total Spending Card
                  _buildTotalCard(monthlyTotal),
                  SizedBox(height: 24),

                  // Category Distribution
                  _buildSectionTitle('Spending by Category'),
                  SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Column(
                        children: [
                          CategoryPieChart(
                            categoryTotals: categoryTotals,
                            totalAmount: monthlyTotal,
                          ),
                          SizedBox(height: 16),
                          _buildLegend(categoryTotals),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: 24),

                  // Spending Trend
                  _buildSectionTitle('Spending Trend (6 Months)'),
                  Text(
                    'Through ${DateFormat('MMM yyyy').format(_selectedMonth)}',
                  ),
                  SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: expenseProvider.trendLoading
                          ? const Center(child: CircularProgressIndicator())
                          : expenseProvider.trendError != null
                          ? Column(
                              children: [
                                Text(expenseProvider.trendError!),
                                TextButton(
                                  onPressed: _loadData,
                                  child: const Text('Retry'),
                                ),
                              ],
                            )
                          : SpendingLineChart(monthlyData: monthlyTrend),
                    ),
                  ),
                  SizedBox(height: 24),

                  // Budget Comparison
                  if (currentBudget != null) ...[
                    _buildSectionTitle('Budget vs Actual'),
                    SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Column(
                          children: [
                            BudgetComparisonChart(
                              budgetAmounts: currentBudget.categoryBudgets,
                              actualAmounts: categoryTotals,
                            ),
                            SizedBox(height: 16),
                            _buildBudgetLegend(),
                          ],
                        ),
                      ),
                    ),
                  ],

                  // Top Categories
                  SizedBox(height: 24),
                  _buildSectionTitle('Top Categories'),
                  SizedBox(height: 16),
                  _buildTopCategories(categoryTotals),
                ],
              ),
            ),
    );
  }

  Widget _buildTotalCard(double total) {
    return Card(
      color: AppTheme.primaryColor,
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Total Spending',
                    style: TextStyle(color: Colors.white, fontSize: 14),
                  ),
                  SizedBox(height: 8),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      Money.format(total),
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.show_chart, color: Colors.white, size: 48),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: Theme.of(context).colorScheme.onSurface,
      ),
    );
  }

  Widget _buildLegend(Map<String, double> categoryTotals) {
    return Wrap(
      spacing: 16,
      runSpacing: 8,
      children: categoryTotals.entries.map((entry) {
        final color = AppConstants.categoryColors[entry.key] ?? Colors.grey;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            SizedBox(width: 6),
            Text(entry.key, style: TextStyle(fontSize: 12)),
          ],
        );
      }).toList(),
    );
  }

  Widget _buildBudgetLegend() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildLegendItem(
          'Budget',
          AppTheme.primaryColor.withValues(alpha: 0.3),
        ),
        SizedBox(width: 24),
        _buildLegendItem('Actual', AppTheme.primaryColor),
      ],
    );
  }

  Widget _buildLegendItem(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        SizedBox(width: 6),
        Text(label, style: TextStyle(fontSize: 12)),
      ],
    );
  }

  Widget _buildTopCategories(Map<String, double> categoryTotals) {
    final monthlyTotal = context
        .watch<ExpenseProvider>()
        .monthSummary(_selectedMonth)
        .total;
    final sortedCategories = categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final topThree = sortedCategories.take(3).toList();

    return Column(
      children: topThree.asMap().entries.map((entry) {
        final index = entry.key;
        final category = entry.value;
        final color = AppConstants.categoryColors[category.key] ?? Colors.grey;
        final icon = AppConstants.categoryIcons[category.key] ?? Icons.category;
        final percentage = (category.value / monthlyTotal) * 100;

        return Card(
          margin: EdgeInsets.only(bottom: 12),
          child: ListTile(
            leading: Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${index + 1}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppTheme.readableColor(context, color),
                    ),
                  ),
                  SizedBox(width: 8),
                  Icon(icon, color: color, size: 24),
                ],
              ),
            ),
            title: Text(
              category.key,
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              '${percentage.toStringAsFixed(1)}% of total',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
            trailing: Text(
              Money.format(category.value),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: AppTheme.readableColor(context, color),
                fontSize: 16,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
