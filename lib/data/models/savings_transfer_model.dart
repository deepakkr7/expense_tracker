import '../../core/utils/money.dart';

class SavingsTransferModel {
  final String id;
  final String goalId;
  final String goalName;
  final int amountMinor;
  final bool isWithdrawal;
  final DateTime date;
  const SavingsTransferModel({
    required this.id,
    required this.goalId,
    required this.goalName,
    required this.amountMinor,
    required this.isWithdrawal,
    required this.date,
  });
  double get amount => amountMinor / 100;
  int get netDepositMinor => isWithdrawal ? -amountMinor : amountMinor;
  Map<String, dynamic> toMap() => {
    'id': id,
    'goalId': goalId,
    'goalName': goalName,
    'amountMinor': amountMinor,
    'isWithdrawal': isWithdrawal,
    'date': date.toIso8601String(),
  };
  factory SavingsTransferModel.fromMap(Map<String, dynamic> map) =>
      SavingsTransferModel(
        id: map['id'] as String,
        goalId: map['goalId'] as String,
        goalName: map['goalName'] as String,
        amountMinor: (map['amountMinor'] as num).toInt(),
        isWithdrawal: map['isWithdrawal'] == true,
        date: DateTime.parse(map['date'] as String),
      );

  static double availableBalance(
    double income,
    double expenses,
    Iterable<SavingsTransferModel> transfers,
    DateTime month,
  ) {
    final net = transfers
        .where((t) => t.date.year == month.year && t.date.month == month.month)
        .fold(0, (sum, t) => sum + t.netDepositMinor);
    return (Money.minor(income) - Money.minor(expenses) - net) / 100;
  }
}
