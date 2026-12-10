import 'package:flutter/material.dart';
import '../../data/models/bill_reminder_model.dart';

/// Shared recurrence inputs for creating and editing bill reminders.
class BillRecurrenceFields extends StatelessWidget {
  final RecurrenceType recurrenceType;
  final int? customIntervalDays;
  final ValueChanged<RecurrenceType> onRecurrenceChanged;
  final ValueChanged<int?> onIntervalChanged;

  const BillRecurrenceFields({
    super.key,
    required this.recurrenceType,
    required this.customIntervalDays,
    required this.onRecurrenceChanged,
    required this.onIntervalChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        DropdownButtonFormField<RecurrenceType>(
          isExpanded: true,
          initialValue: recurrenceType,
          decoration: const InputDecoration(
            labelText: 'Recurrence',
            prefixIcon: Icon(Icons.repeat),
          ),
          items: const [
            DropdownMenuItem(
              value: RecurrenceType.none,
              child: Text('One-time only'),
            ),
            DropdownMenuItem(
              value: RecurrenceType.weekly,
              child: Text('Weekly'),
            ),
            DropdownMenuItem(
              value: RecurrenceType.monthly,
              child: Text('Monthly'),
            ),
            DropdownMenuItem(
              value: RecurrenceType.quarterly,
              child: Text('Quarterly (Every 3 months)'),
            ),
            DropdownMenuItem(
              value: RecurrenceType.yearly,
              child: Text('Yearly'),
            ),
            DropdownMenuItem(
              value: RecurrenceType.custom,
              child: Text('Custom Interval'),
            ),
          ],
          onChanged: (value) {
            if (value != null) onRecurrenceChanged(value);
          },
        ),
        if (recurrenceType == RecurrenceType.custom) ...[
          const SizedBox(height: 16),
          TextFormField(
            initialValue: customIntervalDays?.toString(),
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Repeat every (days)',
              prefixIcon: Icon(Icons.event_repeat),
              hintText: 'e.g., 14 for bi-weekly',
            ),
            onChanged: (value) => onIntervalChanged(int.tryParse(value)),
            validator: (value) {
              final days = int.tryParse(value ?? '');
              return days == null || days <= 0
                  ? 'Enter valid number of days'
                  : null;
            },
          ),
        ],
      ],
    );
  }
}
