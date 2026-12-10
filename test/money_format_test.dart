import 'package:expense_tracker/core/utils/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Money.format uses Indian grouping and shows paise only when present',
    () {
      expect(Money.format(0), '₹0');
      expect(Money.format(65000), '₹65,000');
      expect(Money.format(26695.25), '₹26,695.25');
      expect(Money.format(842.5), '₹842.50');
      expect(Money.format(100000.5), '₹1,00,000.50');
      expect(Money.format(1234567), '₹12,34,567');
      expect(Money.format(-500), '-₹500');
      // Float noise does not leak into the output.
      expect(Money.format(0.1 + 0.2), '₹0.30');
    },
  );
}
