import 'package:flutter/material.dart';

/// Shown in place of a list whose data failed to load. Without it, a
/// failed load looks like an empty list ("no bills", "₹0 owed"), which
/// misstates the user's finances.
class LoadErrorView extends StatelessWidget {
  /// What failed to load, lower case: "bills", "savings goals".
  final String what;
  final VoidCallback onRetry;

  const LoadErrorView({super.key, required this.what, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_outlined, size: 64, color: muted),
            const SizedBox(height: 16),
            Text(
              "Couldn't load your $what",
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Check your connection and try again.',
              textAlign: TextAlign.center,
              style: TextStyle(color: muted),
            ),
            const SizedBox(height: 16),
            FilledButton.tonalIcon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
