import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/expense_model.dart';
import 'income_ledger.dart';

class ExpenseRepository {
  final FirebaseFirestore _firestore;
  ExpenseRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  // Helper to get user's expenses subcollection
  CollectionReference _getUserExpensesCollection(String userId) {
    return _firestore
        .collection('expense_tracker')
        .doc('users')
        .collection('users')
        .doc(userId)
        .collection('expenses');
  }

  // Add expense
  Future<String> addExpense(ExpenseModel expense) async {
    try {
      final id = expense.id;
      final ref = _getUserExpensesCollection(expense.userId).doc(id);
      if (expense.isIncome) {
        await _firestore.runTransaction((tx) async {
          final existing = await tx.get(ref);
          if (existing.exists) return;
          final profileRef = ref.parent.parent!;
          final profile = await tx.get(profileRef);
          final ledger = await IncomeLedger.read(
            profileRef,
            Map<String, dynamic>.from(profile.data() as Map),
          );
          ledger.adjust(expense, 1);
          tx.set(ref, expense.toMap());
          tx.update(profileRef, ledger.toProfile());
        });
      } else {
        await ref.set(expense.toMap());
      }

      return id;
    } catch (e) {
      throw Exception('Failed to add expense: $e');
    }
  }

  // Update expense
  Future<void> updateExpense(ExpenseModel expense) async {
    try {
      final ref = _getUserExpensesCollection(expense.userId).doc(expense.id);
      await _firestore.runTransaction((tx) async {
        final snapshot = await tx.get(ref);
        if (!snapshot.exists) throw StateError('Transaction no longer exists');
        final old = ExpenseModel.fromMap(
          snapshot.data() as Map<String, dynamic>,
        );
        IncomeLedger? ledger;
        if (old.isIncome || expense.isIncome) {
          final profile = await tx.get(ref.parent.parent!);
          ledger = await IncomeLedger.read(
            ref.parent.parent!,
            Map<String, dynamic>.from(profile.data() as Map),
          );
          ledger.adjust(old, -1);
          ledger.adjust(expense, 1);
        }
        tx.update(ref, expense.toMap());
        if (ledger != null) tx.update(ref.parent.parent!, ledger.toProfile());
      });
    } catch (e) {
      throw Exception('Failed to update expense: $e');
    }
  }

  // Delete expense
  Future<void> deleteExpense(String userId, String expenseId) async {
    try {
      final ref = _getUserExpensesCollection(userId).doc(expenseId);
      await _firestore.runTransaction((tx) async {
        final snapshot = await tx.get(ref);
        if (!snapshot.exists) return;
        final old = ExpenseModel.fromMap(
          snapshot.data() as Map<String, dynamic>,
        );
        IncomeLedger? ledger;
        if (old.isIncome) {
          final profile = await tx.get(ref.parent.parent!);
          ledger = await IncomeLedger.read(
            ref.parent.parent!,
            Map<String, dynamic>.from(profile.data() as Map),
          );
          ledger.adjust(old, -1);
        }
        tx.delete(ref);
        if (ledger != null) tx.update(ref.parent.parent!, ledger.toProfile());
      });
    } catch (e) {
      throw Exception('Failed to delete expense: $e');
    }
  }

  // Get user's expenses stream
  Stream<List<ExpenseModel>> getUserExpensesStream(String userId) {
    return _getUserExpensesCollection(
      userId,
    ).orderBy('date', descending: true).snapshots().map((snapshot) {
      return snapshot.docs
          .map(
            (doc) => ExpenseModel.fromMap(doc.data() as Map<String, dynamic>),
          )
          .toList();
    });
  }

  // Six calendar months ending with the selected month, streamed live.
  Stream<List<ExpenseModel>> getExpenseTrendStream(
    String userId,
    DateTime endMonth,
  ) {
    final start = DateTime(endMonth.year, endMonth.month - 5);
    final end = DateTime(endMonth.year, endMonth.month + 1);
    return _getUserExpensesCollection(userId)
        .where('date', isGreaterThanOrEqualTo: start.toIso8601String())
        .where('date', isLessThan: end.toIso8601String())
        .orderBy('date')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(
                (doc) =>
                    ExpenseModel.fromMap(doc.data() as Map<String, dynamic>),
              )
              .toList(),
        );
  }

  // Get expenses for a specific month
  Stream<List<ExpenseModel>> getMonthlyExpensesStream(
    String userId,
    DateTime month,
  ) {
    final startOfMonth = DateTime(month.year, month.month, 1);
    final endOfMonth = DateTime(month.year, month.month + 1, 0, 23, 59, 59);

    return _getUserExpensesCollection(userId)
        .where('date', isGreaterThanOrEqualTo: startOfMonth.toIso8601String())
        .where('date', isLessThanOrEqualTo: endOfMonth.toIso8601String())
        .orderBy('date', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map(
                (doc) =>
                    ExpenseModel.fromMap(doc.data() as Map<String, dynamic>),
              )
              .toList();
        });
  }
}
