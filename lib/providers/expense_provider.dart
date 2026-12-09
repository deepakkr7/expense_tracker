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

  List<ExpenseModel> _expenses = []; // Stores monthly expenses
  List<ExpenseModel> _allExpenses = []; // Stores all time expenses
  Map<String, double> _categoryTotals = {};
  double _monthlyTotal = 0.0;
  bool _isLoading = false;
  String? _errorMessage;

  List<ExpenseModel> get expenses => _expenses;
  List<ExpenseModel> get allExpenses => _allExpenses;
  Map<String, double> get categoryTotals => _categoryTotals;
  double get monthlyTotal => _monthlyTotal;
  bool get isLoading => _isLoading;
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

  // Load user expenses (subscribe to stream)
  void loadUserExpenses(String userId) {
    watch(
      'stream0',
      _expenseRepository
          .getUserExpensesStream(userId)
          .listen(
            (expenses) {
              _allExpenses = expenses;
              notifyListeners();
            },
            onError: (error) {
              _errorMessage = error.toString();
              notifyListeners();
            },
          ),
    );
  }

  // Load monthly expenses
  void loadMonthlyExpenses(String userId, DateTime month) {
    watch(
      'stream1',
      _expenseRepository
          .getMonthlyExpensesStream(userId, month)
          .listen(
            (expenses) {
              _expenses = expenses;

              // Calculate category totals
              _categoryTotals = {};
              for (var expense in expenses) {
                if (expense.isIncome) continue; // Skip income
                _categoryTotals[expense.category] =
                    (_categoryTotals[expense.category] ?? 0) + expense.amount;
              }

              // Calculate monthly total
              _monthlyTotal = expenses.fold(
                0.0,
                (sum, expense) => expense.isIncome ? sum : sum + expense.amount,
              );

              notifyListeners();
            },
            onError: (error) {
              _errorMessage = error.toString();
              notifyListeners();
            },
          ),
    );
  }

  // Clear error message
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
