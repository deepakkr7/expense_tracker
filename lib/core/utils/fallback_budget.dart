import 'money.dart';

class FallbackBudget {
  final Map<String, double> allocations;
  final double shortfall;
  const FallbackBudget(this.allocations, this.shortfall);

  static FallbackBudget generate({
    required double limit,
    required double debt,
    required Map<String, double> bills,
    required String strategy,
  }) {
    final fraction = strategy == 'aggressive'
        ? 1.0
        : strategy == 'balanced'
        ? 0.5
        : 0.1;
    final repayment = Money.minor(debt > 0 ? debt * fraction : 0);
    final reserved = bills.map(
      (key, value) => MapEntry(key, Money.minor(value)),
    );
    final commitments = reserved.values.fold(
      repayment,
      (sum, value) => sum + value,
    );
    final remaining = Money.minor(limit) - commitments;
    final distributable = remaining > 0 ? remaining : 0;
    const weights = {
      'Food & Dining': 1925,
      'Rent/EMI': 2200,
      'Recharge & Bills': 825,
      'Healthcare': 550,
      'Travel & Transport': 1350,
      'Entertainment': 1125,
      'Shopping': 1350,
      'Education': 450,
      'Loans': 0,
      'Others': 225,
    };
    final allocated = weights.map(
      (key, weight) => MapEntry(key, distributable * weight ~/ 10000),
    );
    final distributed = allocated.values.fold(0, (sum, value) => sum + value);
    allocated['Others'] = allocated['Others']! + distributable - distributed;
    reserved.forEach(
      (key, value) => allocated[key] = (allocated[key] ?? 0) + value,
    );
    if (repayment > 0) {
      allocated['Debt Repayment'] =
          (allocated['Debt Repayment'] ?? 0) + repayment;
    }
    return FallbackBudget(
      allocated.map((key, value) => MapEntry(key, value / 100)),
      remaining < 0 ? -remaining / 100 : 0,
    );
  }
}
