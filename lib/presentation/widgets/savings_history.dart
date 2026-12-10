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
      Text('Savings history', style: Theme.of(context).textTheme.titleLarge),
      const Text(
        'Savings transfers are separate from expenses. History starts with transfers recorded in this version; earlier balances have no dated history.',
      ),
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
              DateFormat('dd MMM yyyy, h:mm a').format(transfer.date),
            ),
            trailing: Text(Money.format(transfer.amount)),
          ),
        ),
    ],
  );
}
