import 'package:flutter/foundation.dart';
import 'session_notifier.dart';
import '../data/models/expense_model.dart';
import '../data/repositories/expense_repository.dart';
import '../core/utils/money.dart';

class ExpenseProvider extends SessionNotifier {
  final ExpenseRepository _expenseRepository;

  ExpenseProvider({ExpenseRepository? repository})
    : _expenseRepository = repository ?? ExpenseRepository();

  Map<DateTime, double> _monthlyTrend = {};
  bool _trendLoading = false;
  String? _trendError;
  int _trendRevision = 0;

  Map<DateTime, double> get monthlyTrend => _monthlyTrend;
  bool get trendLoading => _trendLoading;
  String? get trendError => _trendError;

  void loadMonthlyTrend(String userId, DateTime endMonth) {
    final revision = ++_trendRevision;
    _monthlyTrend = {};
    _trendLoading = true;
    _trendError = null;
    watch(
      'trend',
      _expenseRepository
          .getExpenseTrendStream(userId, endMonth)
          .listen(
            (expenses) {
              if (revision != _trendRevision) return;
              final totals = <DateTime, int>{
                for (var offset = 5; offset >= 0; offset--)
                  DateTime(endMonth.year, endMonth.month - offset): 0,
              };
              for (final expense in expenses) {
                if (expense.isIncome) continue;
                final month = DateTime(expense.date.year, expense.date.month);
                if (totals.containsKey(month)) {
                  totals[month] = totals[month]! + Money.minor(expense.amount);
                }
              }
              _monthlyTrend = totals.map(
                (month, amount) => MapEntry(month, amount / 100),
              );
              _trendLoading = false;
              _trendError = null;
              notifyListeners();
            },
            onError: (Object error) {
              if (revision != _trendRevision) return;
              _trendLoading = false;
              _trendError =
                  'Could not load spending history. Please try again.';
              notifyListeners();
            },
          ),
    );
  }

  @override
  void dispose() {
    _trendRevision++;
    super.dispose();
  }

  static const recentLimit = 10;
  static const historyPageSize = 50;

  // Each screen retains the months it shows, so one screen changing month
  // never replaces another screen's data.
  final Map<String, MonthlyExpenseSummary> _months = {};
  final Map<String, int> _monthRefs = {};
  List<ExpenseModel> _recentExpenses = [];
  List<ExpenseModel> _history = [];
  int _historyLimit = 0;
  bool _historyLoading = false;
  bool _isLoading = false;
  String? _errorMessage;

  /// The latest [recentLimit] transactions, for the dashboard.
  List<ExpenseModel> get recentExpenses => _recentExpenses;

  /// Paged transaction history, newest first. See [loadMoreHistory].
  List<ExpenseModel> get history => _history;
  bool get historyLoading => _historyLoading;
  bool get hasMoreHistory =>
      _historyLimit > 0 && _history.length >= _historyLimit;

  bool get isLoading => _isLoading;

  static String _monthKey(DateTime month) => '${month.year}-${month.month}';

  /// Totals for [month], or [MonthlyExpenseSummary.empty] until it loads.
  MonthlyExpenseSummary monthSummary(DateTime month) =>
      _months[_monthKey(month)] ?? MonthlyExpenseSummary.empty;

  /// Spending for [month], or null when that month is not being watched.
  double? monthlyTotalFor(DateTime month) => _months[_monthKey(month)]?.total;
  String? get errorMessage => _errorMessage;

  // Add expense
  Future<void> addExpense(ExpenseModel expense) async {
    try {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      await _expenseRepository.addExpense(expense);

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  // Update expense
  Future<void> updateExpense(ExpenseModel expense) async {
    try {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      await _expenseRepository.updateExpense(expense);

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  // Delete expense
  Future<void> deleteExpense(String userId, String expenseId) async {
    try {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      await _expenseRepository.deleteExpense(userId, expenseId);

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  bool _recentFailed = false;
  bool _historyFailed = false;

  /// The recent-transactions stream failed; Home shows Retry, not "empty".
  bool get recentLoadFailed => _recentFailed;

  /// The history stream failed; All Transactions shows Retry, not "empty".
  bool get historyLoadFailed => _historyFailed;

  /// Streams the latest [recentLimit] transactions.
  void loadRecentExpenses(String userId) {
    watch(
      'recent',
      _expenseRepository
          .getRecentExpensesStream(userId, limit: recentLimit)
          .listen(
            (expenses) {
              _recentExpenses = expenses;
              _recentFailed = false;
              notifyListeners();
            },
            onError: (error) {
              debugPrint('Recent transactions failed to load: $error');
              _recentFailed = true;
              _errorMessage = error.toString();
              notifyListeners();
            },
          ),
    );
  }

  /// Extends the history window by [historyPageSize] transactions.
  void loadMoreHistory(String userId) {
    if (_historyLoading) return;
    _historyLimit += historyPageSize;
    _historyLoading = true;
    notifyListeners();
    watch(
      'history',
      _expenseRepository
          .getRecentExpensesStream(userId, limit: _historyLimit)
          .listen(
            (expenses) {
              _history = expenses;
              _historyLoading = false;
              _historyFailed = false;
              notifyListeners();
            },
            onError: (error) {
              debugPrint('Transaction history failed to load: $error');
              _historyLoading = false;
              _historyFailed = true;
              _errorMessage = error.toString();
              notifyListeners();
            },
          ),
    );
  }

  /// Stops the history stream and frees its data.
  void closeHistory() {
    unwatch('history');
    _history = [];
    _historyLimit = 0;
    _historyLoading = false;
    _historyFailed = false;
  }

  /// Starts (or shares) a live subscription to [month]. Every call must be
  /// balanced by [releaseMonth] when the caller stops showing that month.
  void retainMonth(String userId, DateTime month) {
    final key = _monthKey(month);
    final refs = (_monthRefs[key] ?? 0) + 1;
    _monthRefs[key] = refs;
    if (refs > 1) return;
    watch(
      'month:$key',
      _expenseRepository
          .getMonthlyExpensesStream(userId, month)
          .listen(
            (expenses) {
              if (!_monthRefs.containsKey(key)) return;
              _months[key] = MonthlyExpenseSummary.fromExpenses(expenses);
              notifyListeners();
            },
            onError: (error) {
              _errorMessage = error.toString();
              notifyListeners();
            },
          ),
    );
  }

  void releaseMonth(DateTime month) {
    final key = _monthKey(month);
    final refs = (_monthRefs[key] ?? 0) - 1;
    if (refs > 0) {
      _monthRefs[key] = refs;
      return;
    }
    _monthRefs.remove(key);
    _months.remove(key);
    unwatch('month:$key');
  }

  // Clear error message
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}

/// One month's transactions with spending totals summed in paise, so many
/// small amounts never accumulate floating-point drift.
class MonthlyExpenseSummary {
  final List<ExpenseModel> expenses;
  final Map<String, double> categoryTotals;
  final double total;

  const MonthlyExpenseSummary({
    required this.expenses,
    required this.categoryTotals,
    required this.total,
  });

  static const empty = MonthlyExpenseSummary(
    expenses: [],
    categoryTotals: {},
    total: 0,
  );

  factory MonthlyExpenseSummary.fromExpenses(List<ExpenseModel> expenses) {
    final categoryMinor = <String, int>{};
    var totalMinor = 0;
    for (final expense in expenses) {
      if (expense.isIncome) continue;
      final minor = Money.minor(expense.amount);
      categoryMinor[expense.category] =
          (categoryMinor[expense.category] ?? 0) + minor;
      totalMinor += minor;
    }
    return MonthlyExpenseSummary(
      expenses: List.unmodifiable(expenses),
      categoryTotals: Map.unmodifiable(
        categoryMinor.map((category, minor) => MapEntry(category, minor / 100)),
      ),
      total: totalMinor / 100,
    );
  }
}
