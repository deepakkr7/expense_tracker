import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/utils/money.dart';
import '../models/expense_model.dart';

/// Monthly opening balances and recorded income are deliberately separate.
class IncomeLedger {
  final Map<String, Map<String, int>> months;
  double? migratedOpening;
  IncomeLedger(this.months);

  static String monthKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}';

  static Future<IncomeLedger> read(
    DocumentReference profileRef,
    Map<String, dynamic> profile,
  ) async {
    final stored = profile['incomeMonths'] as Map?;
    if (stored != null) {
      return IncomeLedger(
        stored.map(
          (key, value) =>
              MapEntry(key.toString(), Map<String, int>.from(value as Map)),
        ),
      );
    }
    // Called after the transaction reads the profile. Every income mutation
    // also writes that profile, so a concurrent mutation forces a retry.
    final ledger = IncomeLedger({});
    final records = await profileRef
        .collection('expenses')
        .where('isIncome', isEqualTo: true)
        .get();
    for (final record in records.docs) {
      ledger.adjust(ExpenseModel.fromMap(record.data()), 1);
    }
    final period =
        DateTime.tryParse(profile['lastIncomeSetMonth'] as String? ?? '') ??
        DateTime.now();
    final month = ledger.entry(period);
    month['openingMinor'] =
        Money.minor((profile['monthlyIncome'] as num?) ?? 0) -
        month['recordedMinor']!;
    ledger.migratedOpening = month['openingMinor']! / 100;
    return ledger;
  }

  Map<String, int> entry(DateTime date) => months.putIfAbsent(
    monthKey(date),
    () => {'openingMinor': 0, 'recordedMinor': 0},
  );

  void adjust(ExpenseModel record, int sign) {
    if (!record.isIncome) return;
    final month = entry(record.date);
    month['recordedMinor'] =
        month['recordedMinor']! + sign * Money.minor(record.amount);
  }

  Map<String, dynamic> toProfile() {
    final current = entry(DateTime.now());
    return {
      'incomeLedgerVersion': 1,
      if (migratedOpening != null) 'lastEnteredIncome': migratedOpening,
      'incomeMonths': months,
      'monthlyIncome':
          (current['openingMinor']! + current['recordedMinor']!) / 100,
    };
  }
}
