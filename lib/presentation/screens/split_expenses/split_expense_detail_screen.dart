import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/split_expense_provider.dart';
import '../../../providers/friend_provider.dart';
import '../../../data/models/split_expense_model.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/user_message.dart';

class SplitExpenseDetailScreen extends StatefulWidget {
  final SplitExpenseModel expense;

  const SplitExpenseDetailScreen({super.key, required this.expense});

  @override
  State<SplitExpenseDetailScreen> createState() =>
      _SplitExpenseDetailScreenState();
}

class _SplitExpenseDetailScreenState extends State<SplitExpenseDetailScreen> {
  @override
  Widget build(BuildContext context) {
    final friendProvider = context.watch<FriendProvider>();

    final totalSettled = widget.expense.settled.values
        .where((isSettled) => isSettled)
        .length;
    final totalPeople = widget.expense.splits.length;
    final isFullySettled = totalSettled == totalPeople;

    return Scaffold(
      appBar: AppBar(
        title: Text('Expense Details'),
        actions: [
          IconButton(
            tooltip: 'Delete split expense',
            icon: Icon(Icons.delete),
            onPressed: _deleteExpense,
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Header Card
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isFullySettled
                      ? [
                          AppTheme.successColor,
                          AppTheme.successColor.withValues(alpha: 0.8),
                        ]
                      : [
                          AppTheme.primaryColor,
                          AppTheme.primaryColor.withValues(alpha: 0.8),
                        ],
                ),
              ),
              child: Column(
                children: [
                  Text(
                    widget.expense.description,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 8),
                  Text(
                    DateFormat('MMM dd, yyyy').format(widget.expense.date),
                    style: TextStyle(color: Colors.white),
                  ),
                  SizedBox(height: 16),
                  Text(
                    Money.format(widget.expense.totalAmount),
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 48,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 8),
                  if (isFullySettled)
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(
                          context,
                        ).colorScheme.surface.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.check_circle,
                            color: Colors.white,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'All Settled!',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Text(
                      'Split between ${totalPeople + 1} people',
                      style: TextStyle(color: Colors.white),
                    ),
                ],
              ),
            ),

            // Settlement Progress
            if (!isFullySettled)
              Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Settlement Progress',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                        Text(
                          '$totalSettled / $totalPeople',
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: totalPeople > 0 ? totalSettled / totalPeople : 0,
                      backgroundColor: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        AppTheme.successColor,
                      ),
                      minHeight: 8,
                    ),
                  ],
                ),
              ),

            // People List
            Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Who Owes',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 12),
                  ...widget.expense.splits.entries.map((entry) {
                    final friendId = entry.key;
                    final amount = entry.value;
                    final isSettled = widget.expense.settled[friendId] ?? false;

                    // Find friend
                    final matches = friendProvider.friends.where(
                      (friend) => friend.id == friendId,
                    );
                    final name =
                        matches.isEmpty || matches.first.name.trim().isEmpty
                        ? 'Former friend'
                        : matches.first.name;

                    return Card(
                      margin: EdgeInsets.only(bottom: 12),
                      color: isSettled
                          ? AppTheme.successColor.withValues(alpha: 0.1)
                          : null,
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: isSettled
                              ? AppTheme.successColor
                              : AppTheme.primaryColor,
                          child: Text(
                            name.substring(0, 1).toUpperCase(),
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                        title: Text(
                          name,
                          style: TextStyle(
                            decoration: isSettled
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        subtitle: Text(
                          isSettled ? 'Settled' : 'Pending',
                          style: TextStyle(
                            color: isSettled
                                ? AppTheme.successColor
                                : Colors.orange,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              Money.format(amount),
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: isSettled
                                    ? AppTheme.successColor
                                    : Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                            SizedBox(width: 12),
                            if (!isSettled)
                              ElevatedButton(
                                onPressed: () =>
                                    _settleAmount(friendId, name, amount),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.successColor,
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
                                ),
                                child: Text(
                                  'Settle',
                                  style: TextStyle(color: Colors.white),
                                ),
                              )
                            else
                              Icon(
                                Icons.check_circle,
                                color: AppTheme.successColor,
                              ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _settleAmount(
    String friendId,
    String friendName,
    double amount,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Confirm Settlement'),
        content: Text(
          'Mark ${Money.format(amount)} from $friendName as settled?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.successColor,
            ),
            child: Text('Settle', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      final authProvider = context.read<AuthProvider>();
      final splitProvider = context.read<SplitExpenseProvider>();

      try {
        await splitProvider.markAsSettled(
          authProvider.currentUser!.id,
          widget.expense.id,
          friendId,
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Marked as settled with $friendName'),
              backgroundColor: AppTheme.successColor,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                userMessage(
                  e,
                  "Couldn't mark this as settled. Check your connection and try again.",
                ),
              ),
            ),
          );
        }
      }
    }
  }

  Future<void> _deleteExpense() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete Expense?'),
        content: Text('This action cannot be undone'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      final authProvider = context.read<AuthProvider>();
      final splitProvider = context.read<SplitExpenseProvider>();

      try {
        await splitProvider.deleteSplitExpense(
          authProvider.currentUser!.id,
          widget.expense.id,
        );

        if (mounted) {
          Navigator.pop(context);
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Expense deleted')));
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                userMessage(
                  e,
                  "Couldn't delete the split. Check your connection and try again.",
                ),
              ),
            ),
          );
        }
      }
    }
  }
}
