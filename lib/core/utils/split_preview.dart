import 'money.dart';

class SplitPreview {
  final Map<String, double> friends;
  final double yourShare;
  final String? error;
  const SplitPreview(this.friends, this.yourShare, this.error);

  static SplitPreview calculate(
    String totalText,
    List<String> friendIds, {
    required bool equal,
    Map<String, String> customAmounts = const {},
  }) {
    final total = Money.parseMinor(totalText);
    if (total == null || total <= 0) {
      return const SplitPreview(
        {},
        0,
        'Enter a valid total with up to 2 decimals',
      );
    }
    if (friendIds.isEmpty) {
      return const SplitPreview({}, 0, 'Select at least one friend');
    }
    if (equal) {
      final shares = Money.split(total / 100, friendIds.length + 1);
      return SplitPreview(
        {
          for (var i = 0; i < friendIds.length; i++)
            friendIds[i]: shares[i + 1],
        },
        shares.first,
        null,
      );
    }
    final amounts = <String, double>{};
    var assigned = 0;
    for (final id in friendIds) {
      final amount = Money.parseMinor(customAmounts[id] ?? '');
      if (amount == null || amount < 0) {
        return const SplitPreview({}, 0, 'Enter a valid share for each friend');
      }
      assigned += amount;
      amounts[id] = amount / 100;
    }
    if (assigned > total) {
      return const SplitPreview({}, 0, 'Friends’ shares exceed the total');
    }
    return SplitPreview(amounts, (total - assigned) / 100, null);
  }
}
