import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:expense_tracker/data/models/savings_goal_model.dart';
import 'package:expense_tracker/data/models/savings_transfer_model.dart';
import 'package:expense_tracker/data/repositories/savings_goal_repository.dart';
import 'package:expense_tracker/presentation/widgets/savings_history.dart';

void main() {
  test(
    'transfers atomically update savings and history without changing income or expenses',
    () async {
      final db = FakeFirebaseFirestore();
      final repo = SavingsGoalRepository(firestore: db);
      final user = db.doc('expense_tracker/users/users/u');
      await user.set({'monthlyIncome': 50000, 'spendingLimit': 30000});
      await repo.addGoal(
        SavingsGoalModel(
          id: 'g',
          userId: 'u',
          name: 'Trip',
          targetAmount: 100,
          category: 'Vacation',
          createdDate: DateTime.now(),
        ),
      );
      await repo.addDeposit('u', 'g', 100.25, transferId: 'deposit');
      await repo.addDeposit('u', 'g', 100.25, transferId: 'deposit');
      var goal = (await user.collection('savings_goals').doc('g').get())
          .data()!;
      expect(goal['currentAmount'], 100.25);
      expect(goal['isCompleted'], isTrue);
      await repo.withdrawFromGoal('u', 'g', 20.05, transferId: 'withdrawal');
      await repo.withdrawFromGoal('u', 'g', 20.05, transferId: 'withdrawal');
      goal = (await user.collection('savings_goals').doc('g').get()).data()!;
      expect(goal['currentAmount'], 80.20);
      expect(goal['isCompleted'], isFalse);
      expect(goal['completedDate'], isNull);
      await expectLater(repo.withdrawFromGoal('u', 'g', 81), throwsStateError);
      for (final invalid in [0.0, -1.0, double.nan, double.infinity, 1.001]) {
        await expectLater(
          repo.addDeposit('u', 'g', invalid),
          throwsArgumentError,
        );
      }
      final history = await repo.getTransfersStream('u').first;
      expect(history, hasLength(2));
      expect(history.map((t) => t.amountMinor), containsAll([10025, 2005]));
      expect(
        history.every((t) => t.goalName == 'Trip' && t.goalId == 'g'),
        isTrue,
      );
      expect((await user.get()).data(), {
        'monthlyIncome': 50000,
        'spendingLimit': 30000,
      });
      expect((await user.collection('expenses').get()).docs, isEmpty);
      expect(await repo.getTransfersStream('other').first, isEmpty);
      await repo.deleteGoal('u', 'g');
      expect(await repo.getTransfersStream('u').first, hasLength(2));
      await expectLater(repo.addDeposit('u', 'missing', 10), throwsStateError);
    },
  );

  test(
    'monthly balance uses only current transfers and never deducts a spending limit',
    () {
      SavingsTransferModel transfer(
        String id,
        int minor,
        bool withdrawal,
        DateTime date,
      ) => SavingsTransferModel(
        id: id,
        goalId: 'g',
        goalName: 'Trip',
        amountMinor: minor,
        isWithdrawal: withdrawal,
        date: date,
      );
      final month = DateTime(2026, 10);
      final history = [
        transfer('d', 500000, false, month),
        transfer('w', 100000, true, month),
        transfer('old', 900000, false, DateTime(2026, 9)),
      ];
      expect(
        SavingsTransferModel.availableBalance(50000, 20000, history, month),
        26000,
      );
      // A 30,000 expense limit still has 10,000 remaining; savings do not change that figure.
      expect(30000 - 20000, 10000);
      expect(
        SavingsTransferModel.availableBalance(0, 20000, history, month),
        -24000,
      );
      expect(
        SavingsTransferModel.fromMap(history.first.toMap()).netDepositMinor,
        500000,
      );
    },
  );

  testWidgets('history shows dated deposits and withdrawals with paise', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SavingsHistory(
            loaded: true,
            transfers: [
              SavingsTransferModel(
                id: 'd',
                goalId: 'g',
                goalName: 'Trip',
                amountMinor: 10025,
                isWithdrawal: false,
                date: DateTime(2026, 10, 25, 12),
              ),
              SavingsTransferModel(
                id: 'w',
                goalId: 'g',
                goalName: 'Trip',
                amountMinor: 2005,
                isWithdrawal: true,
                date: DateTime(2026, 10, 25, 13),
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Deposit · Trip'), findsOneWidget);
    expect(find.text('Withdrawal · Trip'), findsOneWidget);
    expect(find.text('₹100.25'), findsOneWidget);
    expect(find.text('₹20.05'), findsOneWidget);
    expect(find.textContaining('25 Oct 2026'), findsNWidgets(2));
  });
}
