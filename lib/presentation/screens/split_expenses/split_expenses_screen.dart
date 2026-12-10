import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/split_expense_provider.dart';
import '../../../providers/friend_provider.dart';
import '../../../core/theme/app_theme.dart';
import 'create_split_expense_screen.dart';
import 'split_expense_detail_screen.dart';
import '../../widgets/load_error_view.dart';
import '../../../core/utils/money.dart';

class SplitExpensesScreen extends StatefulWidget {
  const SplitExpensesScreen({super.key});

  @override
  State<SplitExpensesScreen> createState() => _SplitExpensesScreenState();
}

class _SplitExpensesScreenState extends State<SplitExpensesScreen> {
  @override
  void initState() {
    super.initState();
    // Schedule data loading after the first frame to avoid setState during build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadData();
    });
  }

  void _loadData() {
    final authProvider = context.read<AuthProvider>();
    final splitProvider = context.read<SplitExpenseProvider>();
    final friendProvider = context.read<FriendProvider>();

    if (authProvider.currentUser != null) {
      splitProvider.loadSplitExpenses(authProvider.currentUser!.id);
      friendProvider.loadFriends(authProvider.currentUser!.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final splitProvider = context.watch<SplitExpenseProvider>();
    final friendProvider = context.watch<FriendProvider>();
    final authProvider = context.read<AuthProvider>();

    final balances = splitProvider.calculateBalances(
      authProvider.currentUser?.id ?? '',
    );
    final totalOwed = splitProvider.getTotalOwed(
      authProvider.currentUser?.id ?? '',
    );

    return Scaffold(
      appBar: AppBar(title: Text('Split Expenses'), elevation: 0),
      body: splitProvider.isLoading
          ? Center(child: CircularProgressIndicator())
          : splitProvider.loadFailed
          ? LoadErrorView(what: 'split expenses', onRetry: _loadData)
          : SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: AppTheme.fabClearance),
              child: Column(
                children: [
                  // Summary Card
                  Container(
                    width: double.infinity,
                    margin: EdgeInsets.all(16),
                    padding: EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          AppTheme.primaryColor,
                          AppTheme.primaryColor.withValues(alpha: 0.8),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.primaryColor.withValues(alpha: 0.3),
                          blurRadius: 10,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Text(
                          'Total Balance',
                          style: TextStyle(color: Colors.white, fontSize: 14),
                        ),
                        SizedBox(height: 8),
                        Text(
                          Money.format(totalOwed),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 36,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          totalOwed > 0
                              ? 'Others owe you'
                              : totalOwed < 0
                              ? 'You owe others'
                              : 'All settled!',
                          style: TextStyle(color: Colors.white, fontSize: 14),
                        ),
                      ],
                    ),
                  ),

                  // Balances List
                  if (balances.isNotEmpty) ...[
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Balances',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${balances.length} ${balances.length == 1 ? 'person' : 'people'}',
                            style: TextStyle(
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 12),
                    ...balances.entries.map((entry) {
                      final friendId = entry.key;
                      final amount = entry.value;

                      // Find friend name - handle case where friend might not be in list
                      final matches = friendProvider.friends.where(
                        (friend) => friend.id == friendId,
                      );
                      final name =
                          matches.isEmpty || matches.first.name.trim().isEmpty
                          ? 'Former friend'
                          : matches.first.name;

                      return Card(
                        margin: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: amount > 0
                                ? AppTheme.successColor
                                : Colors.orange,
                            child: Text(
                              name.substring(0, 1).toUpperCase(),
                              style: TextStyle(color: Colors.white),
                            ),
                          ),
                          title: Text(name),
                          subtitle: Text(
                            amount > 0 ? 'Owes you' : 'You owe',
                            style: TextStyle(
                              color: amount > 0
                                  ? AppTheme.successColor
                                  : Colors.orange,
                            ),
                          ),
                          trailing: Text(
                            Money.format(amount.abs()),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: amount > 0
                                  ? AppTheme.successColor
                                  : Colors.orange,
                            ),
                          ),
                        ),
                      );
                    }),
                  ] else
                    Padding(
                      padding: EdgeInsets.all(40),
                      child: Column(
                        children: [
                          Icon(
                            Icons.account_balance_wallet_outlined,
                            size: 80,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                          SizedBox(height: 16),
                          Text(
                            'No Split Expenses',
                            style: TextStyle(
                              fontSize: 20,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Tap + to create your first split expense',
                            style: TextStyle(
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),

                  SizedBox(height: 20),

                  // Recent Expenses
                  if (splitProvider.pendingSplitExpenses.isNotEmpty) ...[
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Pending Expenses',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${splitProvider.pendingSplitExpenses.length}',
                            style: TextStyle(
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 12),
                    ...splitProvider.pendingSplitExpenses.map((expense) {
                      return Card(
                        margin: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: AppTheme.primaryColor.withValues(
                              alpha: 0.2,
                            ),
                            child: Icon(
                              Icons.receipt_long,
                              color: AppTheme.primaryColor,
                            ),
                          ),
                          title: Text(expense.description),
                          subtitle: Text(
                            DateFormat('MMM dd, yyyy').format(expense.date),
                          ),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                Money.format(expense.totalAmount),
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '${expense.splits.length} people',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    SplitExpenseDetailScreen(expense: expense),
                              ),
                            );
                          },
                        ),
                      );
                    }),
                  ],

                  SizedBox(height: 80),
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => CreateSplitExpenseScreen()),
          );
        },
        icon: Icon(Icons.add),
        label: Text('Split Expense'),
        backgroundColor: AppTheme.primaryColor,
      ),
    );
  }
}
