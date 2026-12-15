import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../data/models/savings_transfer_model.dart';
import '../../core/utils/money.dart';

class SavingsHistory extends StatelessWidget {
  final List<SavingsTransferModel> transfers;
  final bool loaded;
  final String? error;
  const SavingsHistory({
    super.key,
    required this.transfers,
    required this.loaded,
    this.error,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(
        'Savings history',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 4),
      Text(
        "Money moved into or out of your goals. It isn't counted as spending. "
        'Amounts saved before this history began are not listed.',
        style: TextStyle(
          fontSize: 12,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: 8),
      if (error != null)
        Text(error!)
      else if (!loaded)
        const LinearProgressIndicator()
      else if (transfers.isEmpty)
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text('No transfers recorded yet.'),
        )
      else
        ...transfers.map(
          (transfer) => ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              transfer.isWithdrawal
                  ? Icons.remove_circle_outline
                  : Icons.savings_outlined,
            ),
            title: Text(
              transfer.isWithdrawal
                  ? 'Withdrawal · ${transfer.goalName}'
                  : 'Deposit · ${transfer.goalName}',
            ),
            subtitle: Text(
              // "Dec 2 · 10:00 AM"; the year only when it isn't this year.
              DateFormat(
                transfer.date.year == DateTime.now().year
                    ? "MMM d '·' h:mm a"
                    : "MMM d, yyyy '·' h:mm a",
              ).format(transfer.date),
            ),
            trailing: Text(Money.format(transfer.amount)),
          ),
        ),
    ],
  );
}
