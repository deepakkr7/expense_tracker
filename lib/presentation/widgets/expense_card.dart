import 'package:flutter/material.dart';
import '../../data/models/expense_model.dart';
import '../../core/theme/app_theme.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/money.dart';
import '../screens/expense/edit_expense_screen.dart';
import 'package:intl/intl.dart';

class ExpenseCard extends StatelessWidget {
  final ExpenseModel expense;

  const ExpenseCard({super.key, required this.expense});

  @override
  Widget build(BuildContext context) {
    final categoryColor =
        AppConstants.categoryColors[expense.category] ?? Color(0xFF9E9E9E);
    final amountColor = AppTheme.readableColor(
      context,
      expense.isIncome ? AppTheme.successColor : AppTheme.errorColor,
    );
    // At large text sizes a trailing amount squeezes the description to a
    // few letters per line, so it moves under the description instead.
    final stacked = MediaQuery.textScalerOf(context).scale(10) > 13;
    final amount = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          expense.isIncome ? Icons.arrow_upward : Icons.arrow_downward,
          color: amountColor,
          size: 16,
        ),
        SizedBox(width: 4),
        Flexible(
          child: Text(
            Money.format(expense.amount),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              color: amountColor,
            ),
          ),
        ),
      ],
    );
    final split = expense.isSplit
        ? Container(
            padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: AppTheme.secondaryColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Split',
              style: TextStyle(
                fontSize: 10,
                color: AppTheme.readableColor(context, AppTheme.secondaryColor),
                fontWeight: FontWeight.w600,
              ),
            ),
          )
        : null;
    final details = Text(
      '${expense.category} • ${DateFormat('MMM dd, yyyy').format(expense.date)}',
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        fontSize: 12,
      ),
    );

    return Card(
      margin: EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => EditExpenseScreen(expense: expense),
            ),
          );
        },
        borderRadius: BorderRadius.circular(12),
        child: ListTile(
          leading: Container(
            padding: EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: categoryColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              AppConstants.categoryIcons[expense.category] ?? Icons.category,
              color: categoryColor,
              size: 24,
            ),
          ),
          title: Text(
            expense.description,
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: stacked
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    details,
                    SizedBox(height: 4),
                    amount,
                    if (split != null) ...[SizedBox(height: 4), split],
                  ],
                )
              : details,
          trailing: stacked
              ? null
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [amount, ?split],
                ),
        ),
      ),
    );
  }
}
