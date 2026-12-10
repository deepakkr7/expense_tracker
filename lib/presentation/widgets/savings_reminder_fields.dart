import 'package:flutter/material.dart';

class SavingsReminderFields extends StatelessWidget {
  final bool enabled;
  final int day;
  final TimeOfDay time;
  final ValueChanged<bool> onEnabled;
  final ValueChanged<int> onDay;
  final ValueChanged<TimeOfDay> onTime;
  const SavingsReminderFields({
    super.key,
    required this.enabled,
    required this.day,
    required this.time,
    required this.onEnabled,
    required this.onDay,
    required this.onTime,
  });

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Monthly deposit reminder'),
        subtitle: const Text(
          'Skip months with a recorded deposit. Completed goals are skipped.',
        ),
        value: enabled,
        onChanged: onEnabled,
      ),
      if (enabled) ...[
        DropdownButtonFormField<int>(
          isExpanded: true,
          initialValue: day,
          decoration: const InputDecoration(labelText: 'Day of each month'),
          items: List.generate(
            31,
            (index) =>
                DropdownMenuItem(value: index + 1, child: Text('${index + 1}')),
          ),
          onChanged: (value) {
            if (value != null) onDay(value);
          },
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Reminder time'),
          trailing: Text(time.format(context)),
          onTap: () async {
            final selected = await showTimePicker(
              context: context,
              initialTime: time,
            );
            if (selected != null) onTime(selected);
          },
        ),
        const Text(
          'Short months use their last day. Notifications may be delayed by your device. Open the app periodically to refresh reminders and sync deposits from other devices.',
        ),
      ],
    ],
  );
}
