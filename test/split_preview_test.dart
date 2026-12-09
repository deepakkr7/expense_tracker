import 'package:expense_tracker/core/utils/split_preview.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('equal shares allocate every paisa exactly once', () {
    final preview = SplitPreview.calculate('100.00', ['a', 'b'], equal: true);
    expect(preview.error, isNull);
    expect(preview.yourShare, 33.34);
    expect(preview.friends, {'a': 33.33, 'b': 33.33});
  });

  test('custom shares leave the remainder with the creator', () {
    final preview = SplitPreview.calculate(
      '100.01',
      ['a', 'b'],
      equal: false,
      customAmounts: {'a': '25.25', 'b': '30.30'},
    );
    expect(preview.yourShare, 44.46);
    expect(preview.friends, {'a': 25.25, 'b': 30.30});
    expect(
      SplitPreview.calculate(
        '10',
        ['a'],
        equal: false,
        customAmounts: {'a': '11'},
      ).error,
      isNotNull,
    );
    expect(
      SplitPreview.calculate(
        '10',
        ['a'],
        equal: false,
        customAmounts: {'a': '1.234'},
      ).error,
      isNotNull,
    );
  });
}
