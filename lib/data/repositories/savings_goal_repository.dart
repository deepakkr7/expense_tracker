import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/savings_goal_model.dart';
import '../models/savings_transfer_model.dart';
import '../../core/utils/money.dart';

class SavingsGoalRepository {
  final FirebaseFirestore _firestore;
  SavingsGoalRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _transfers(String userId) =>
      _firestore.collection(
        'expense_tracker/users/users/$userId/savings_transfers',
      );

  Stream<List<SavingsTransferModel>> getTransfersStream(String userId) =>
      _transfers(userId)
          .orderBy('date', descending: true)
          .snapshots()
          .map(
            (snapshot) => snapshot.docs
                .map((doc) => SavingsTransferModel.fromMap(doc.data()))
                .toList(),
          );

  Future<void> _transfer(
    String userId,
    String goalId,
    double amount,
    bool withdrawal, {
    String? transferId,
  }) async {
    if (!amount.isFinite ||
        amount <= 0 ||
        Money.minor(amount) / 100 != amount) {
      throw ArgumentError(
        'Enter a positive amount with up to 2 decimal places',
      );
    }
    final ref = _transfers(userId).doc(transferId);
    final goalRef = _getUserGoalsCollection(userId).doc(goalId);
    final date = DateTime.now();
    await _firestore.runTransaction((tx) async {
      final existing = await tx.get(ref);
      if (existing.exists) return;
      final snapshot = await tx.get(goalRef);
      if (!snapshot.exists) throw StateError('Goal not found');
      final goal = SavingsGoalModel.fromMap(
        Map<String, dynamic>.from(snapshot.data() as Map),
      );
      final current = Money.minor(goal.currentAmount);
      final minor = Money.minor(amount);
      if (withdrawal && minor > current) {
        throw StateError('Withdrawal exceeds saved amount');
      }
      final updated = current + (withdrawal ? -minor : minor);
      final completed = updated >= Money.minor(goal.targetAmount);
      tx.update(goalRef, {
        'currentAmount': updated / 100,
        'isCompleted': completed,
        'completedDate': completed
            ? goal.completedDate?.toIso8601String() ?? date.toIso8601String()
            : null,
      });
      tx.set(
        ref,
        SavingsTransferModel(
          id: ref.id,
          goalId: goalId,
          goalName: goal.name,
          amountMinor: minor,
          isWithdrawal: withdrawal,
          date: date,
        ).toMap(),
      );
    });
  }

  // Get user's savings goals collection
  CollectionReference _getUserGoalsCollection(String userId) {
    return _firestore
        .collection('expense_tracker')
        .doc('users')
        .collection('users')
        .doc(userId)
        .collection('savings_goals');
  }

  // Add savings goal
  Future<void> addGoal(SavingsGoalModel goal) async {
    try {
      await _getUserGoalsCollection(goal.userId).doc(goal.id).set(goal.toMap());
    } catch (e) {
      throw Exception('Failed to add savings goal: $e');
    }
  }

  // Update savings goal
  Future<void> setReminder(SavingsGoalModel goal) =>
      _getUserGoalsCollection(goal.userId).doc(goal.id).update({
        'reminderEnabled': goal.reminderEnabled,
        'reminderDay': goal.reminderDay,
        'reminderHour': goal.reminderHour,
        'reminderMinute': goal.reminderMinute,
      });

  // Update savings goal
  Future<void> updateGoal(SavingsGoalModel goal) async {
    try {
      await _getUserGoalsCollection(
        goal.userId,
      ).doc(goal.id).update(goal.toMap());
    } catch (e) {
      throw Exception('Failed to update savings goal: $e');
    }
  }

  // Delete savings goal
  Future<void> deleteGoal(String userId, String goalId) async {
    try {
      await _getUserGoalsCollection(userId).doc(goalId).delete();
    } catch (e) {
      throw Exception('Failed to delete savings goal: $e');
    }
  }

  // Get all savings goals stream
  Stream<List<SavingsGoalModel>> getGoalsStream(String userId) {
    return _getUserGoalsCollection(
      userId,
    ).orderBy('createdDate', descending: true).snapshots().map((snapshot) {
      return snapshot.docs
          .map(
            (doc) =>
                SavingsGoalModel.fromMap(doc.data() as Map<String, dynamic>),
          )
          .toList();
    });
  }

  Future<void> addDeposit(
    String userId,
    String goalId,
    double amount, {
    String? transferId,
  }) => _transfer(userId, goalId, amount, false, transferId: transferId);

  Future<void> withdrawFromGoal(
    String userId,
    String goalId,
    double amount, {
    String? transferId,
  }) => _transfer(userId, goalId, amount, true, transferId: transferId);
}
