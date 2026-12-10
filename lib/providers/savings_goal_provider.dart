import 'dart:async';
import 'package:flutter/foundation.dart';
import 'session_notifier.dart';
import '../data/models/savings_goal_model.dart';
import '../data/models/savings_transfer_model.dart';
import '../data/repositories/savings_goal_repository.dart';
import '../core/services/notification_service.dart';
import '../core/utils/savings_reminder_plan.dart';
import 'package:timezone/timezone.dart' as tz;

class SavingsGoalProvider extends SessionNotifier {
  final SavingsGoalRepository _repository;
  SavingsGoalProvider({SavingsGoalRepository? repository})
    : _repository = repository ?? SavingsGoalRepository();

  List<SavingsGoalModel> _goals = [];
  List<SavingsGoalModel> _activeGoals = [];
  List<SavingsGoalModel> _completedGoals = [];

  bool _isLoading = false;
  String? _error;
  List<SavingsTransferModel> _transfers = [];
  bool _historyLoaded = false;
  String? _historyError;
  String? _historyUser;
  bool _goalsLoaded = false;
  bool _closed = false;
  int _reminderRevision = 0;
  Future<void> _reminderWork = Future.value();

  Future<void> refreshReminders() {
    final revision = ++_reminderRevision;
    _reminderWork = _reminderWork.catchError((Object _) {}).then((_) async {
      if (_closed ||
          revision != _reminderRevision ||
          !_goalsLoaded ||
          !_historyLoaded) {
        return;
      }
      try {
        await NotificationService().syncSavingsReminders(
          SavingsReminderPlan.build(
            _goals,
            _transfers,
            tz.TZDateTime.now(tz.local),
          ),
          () => !_closed && revision == _reminderRevision,
        );
      } catch (_) {
        // Financial tracking remains available if the OS rejects scheduling.
      }
    });
    return _reminderWork;
  }

  Future<bool> setReminder(SavingsGoalModel goal) async {
    if (goal.reminderEnabled &&
        !await NotificationService().requestSavingsPermission()) {
      return false;
    }
    await _repository.setReminder(goal);
    final index = _goals.indexWhere((item) => item.id == goal.id);
    if (index >= 0) {
      _goals[index] = _goals[index].copyWith(
        reminderEnabled: goal.reminderEnabled,
        reminderDay: goal.reminderDay,
        reminderHour: goal.reminderHour,
        reminderMinute: goal.reminderMinute,
      );
    }
    await refreshReminders();
    notifyListeners();
    return true;
  }

  List<SavingsTransferModel> get transfers => _transfers;
  bool get historyLoaded => _historyLoaded;
  String? get historyError => _historyError;

  void loadHistory(String userId) {
    if (_historyUser == userId && _historyError == null) return;
    _historyUser = userId;
    _historyLoaded = false;
    _historyError = null;
    watch(
      'savings-history',
      _repository
          .getTransfersStream(userId)
          .listen(
            (items) {
              _transfers = items;
              _historyLoaded = true;
              _historyError = null;
              unawaited(refreshReminders());
              notifyListeners();
            },
            onError: (Object error) {
              // e.g. permission-denied when the deployed Firestore rules
              // predate the savings_transfers collection.
              debugPrint('Savings history failed to load: $error');
              _historyError = 'Could not load savings history.';
              notifyListeners();
            },
          ),
    );
  }

  double availableBalance(double income, double expenses, DateTime month) =>
      SavingsTransferModel.availableBalance(
        income,
        expenses,
        _transfers,
        month,
      );

  StreamSubscription? _goalsSubscription;

  // Getters
  List<SavingsGoalModel> get goals => _goals;
  List<SavingsGoalModel> get activeGoals => _activeGoals;
  List<SavingsGoalModel> get completedGoals => _completedGoals;
  bool get isLoading => _isLoading;
  String? get error => _error;

  double get totalSaved {
    return _goals.fold(0.0, (sum, goal) => sum + goal.currentAmount);
  }

  double get totalTarget {
    return _activeGoals.fold(0.0, (sum, goal) => sum + goal.targetAmount);
  }

  double get totalProgress {
    if (totalTarget == 0) return 0.0;
    return (totalSaved / totalTarget).clamp(0.0, 1.0);
  }

  // Load all goals
  void loadGoals(String userId) {
    loadHistory(userId);
    _goalsSubscription?.cancel();
    _isLoading = true;
    _error = null;
    notifyListeners();

    _goalsSubscription = _repository
        .getGoalsStream(userId)
        .listen(
          (goals) {
            _goals = goals;
            _goalsLoaded = true;
            markLoaded();
            _activeGoals = goals.where((g) => !g.isCompleted).toList();
            _completedGoals = goals.where((g) => g.isCompleted).toList();
            _isLoading = false;
            _error = null;
            unawaited(refreshReminders());
            notifyListeners();
          },
          onError: (Object error) {
            markLoadFailed(error);
            _error = error.toString();
            _isLoading = false;
            notifyListeners();
          },
        );
  }

  // Add goal
  Future<void> addGoal(SavingsGoalModel goal) async {
    try {
      await _repository.addGoal(goal);
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  // Update goal
  Future<void> updateGoal(SavingsGoalModel goal) async {
    try {
      await _repository.updateGoal(goal);
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  // Delete goal
  Future<void> deleteGoal(String userId, String goalId) async {
    try {
      await _repository.deleteGoal(userId, goalId);
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  // Add deposit
  Future<void> addDeposit(
    String userId,
    String goalId,
    double amount, {
    String? transferId,
  }) async {
    try {
      await _repository.addDeposit(
        userId,
        goalId,
        amount,
        transferId: transferId,
      );
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  // Withdraw from goal
  Future<void> withdrawFromGoal(
    String userId,
    String goalId,
    double amount, {
    String? transferId,
  }) async {
    try {
      await _repository.withdrawFromGoal(
        userId,
        goalId,
        amount,
        transferId: transferId,
      );
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  // Get goal by ID
  SavingsGoalModel? getGoalById(String goalId) {
    try {
      return _goals.firstWhere((goal) => goal.id == goalId);
    } catch (e) {
      return null;
    }
  }

  @override
  void dispose() {
    _closed = true;
    _reminderRevision++;
    _goalsSubscription?.cancel();
    super.dispose();
  }
}
