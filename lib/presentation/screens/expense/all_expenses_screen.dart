import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/expense_provider.dart';
import '../../widgets/expense_card.dart';
import '../../widgets/load_error_view.dart';

class AllExpensesScreen extends StatefulWidget {
  const AllExpensesScreen({super.key});

  @override
  State<AllExpensesScreen> createState() => _AllExpensesScreenState();
}

class _AllExpensesScreenState extends State<AllExpensesScreen> {
  String _searchQuery = '';
  ExpenseProvider? _expenseProvider;

  @override
  void initState() {
    super.initState();
    // Loading notifies listeners, which must not happen mid-build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final userId = context.read<AuthProvider>().currentUser?.id;
      if (userId == null) return;
      _expenseProvider = context.read<ExpenseProvider>()
        ..loadMoreHistory(userId);
    });
  }

  @override
  void dispose() {
    _expenseProvider?.closeHistory();
    super.dispose();
  }

  void _loadMore() {
    final userId = context.read<AuthProvider>().currentUser?.id;
    if (userId != null) context.read<ExpenseProvider>().loadMoreHistory(userId);
  }

  void _retry() {
    final userId = context.read<AuthProvider>().currentUser?.id;
    if (userId == null) return;
    context.read<ExpenseProvider>()
      ..closeHistory()
      ..loadMoreHistory(userId);
  }

  @override
  Widget build(BuildContext context) {
    final expenseProvider = context.watch<ExpenseProvider>();
    final allExpenses = expenseProvider.history;
    final hasMore = expenseProvider.hasMoreHistory;
    final loading = expenseProvider.historyLoading;

    // Apply filters
    var filteredExpenses = allExpenses.where((expense) {
      if (_searchQuery.isNotEmpty) {
        if (!expense.category.toLowerCase().contains(
              _searchQuery.toLowerCase(),
            ) &&
            !expense.description.toLowerCase().contains(
              _searchQuery.toLowerCase(),
            )) {
          return false;
        }
      }
      return true;
    }).toList();

    // Sort by date descending
    filteredExpenses.sort((a, b) => b.date.compareTo(a.date));

    return Scaffold(
      appBar: AppBar(title: Text('All Transactions'), elevation: 0),
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.all(16.0),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search transactions...',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding: EdgeInsets.symmetric(vertical: 0),
              ),
              onChanged: (value) {
                setState(() {
                  _searchQuery = value;
                });
              },
            ),
          ),
          Expanded(
            child: allExpenses.isEmpty && loading
                ? const Center(child: CircularProgressIndicator())
                : allExpenses.isEmpty && expenseProvider.historyLoadFailed
                ? LoadErrorView(what: 'transactions', onRetry: _retry)
                : filteredExpenses.isEmpty && !hasMore
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.receipt_long_outlined,
                          size: 64,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        SizedBox(height: 16),
                        Text(
                          'No transactions found',
                          style: Theme.of(context).textTheme.bodyLarge
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    itemCount: filteredExpenses.length + (hasMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == filteredExpenses.length) {
                        // Search only covers loaded transactions, so offer
                        // more even when nothing loaded matches yet.
                        return Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Center(
                            child: loading
                                ? const CircularProgressIndicator()
                                : OutlinedButton(
                                    onPressed: _loadMore,
                                    child: const Text('Load more'),
                                  ),
                          ),
                        );
                      }
                      final expense = filteredExpenses[index];
                      return Padding(
                        padding: EdgeInsets.only(bottom: 8),
                        child: ExpenseCard(expense: expense),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
