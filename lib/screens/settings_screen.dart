import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/book_provider.dart';

/// Οθόνη Ρυθμίσεων (Settings Screen).
///
/// Περιλαμβάνει επιλογή Picker Mode, toggle για ήχο/δόνηση (Haptics)
/// και κουμπί Reset για επαναφορά όλων των βιβλίων σε αδιάβαστα/διαθέσιμα.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _confirmReset(
    BuildContext context,
    BookProvider provider,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset all books?'),
        content: const Text(
          'All books will be marked as unread and available for picking again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await provider.resetAllReadStatus();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('All books reset to available.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BookProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          const _SectionHeader('Feedback'),
          SwitchListTile(
            title: const Text('Haptics'),
            subtitle: const Text('Vibrate as pages turn'),
            value: provider.hapticsEnabled,
            onChanged: provider.setHapticsEnabled,
          ),
          SwitchListTile(
            title: const Text('Page sound'),
            subtitle: const Text('Play a click as each page turns'),
            value: provider.soundEnabled,
            onChanged: provider.setSoundEnabled,
          ),
          const Divider(),
          const _SectionHeader('Animation'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: SegmentedButton<double>(
              segments: const [
                ButtonSegment(value: 0.75, label: Text('Slow')),
                ButtonSegment(value: 1.0, label: Text('Normal')),
                ButtonSegment(value: 1.35, label: Text('Fast')),
              ],
              selected: {provider.animationSpeed},
              onSelectionChanged: (selection) {
                provider.setAnimationSpeed(selection.first);
              },
            ),
          ),
          const Divider(),
          const _SectionHeader('Collection'),
          ListTile(
            leading: const Icon(Icons.refresh),
            title: const Text('Reset all books'),
            subtitle: const Text('Mark every book as unread / available'),
            onTap: provider.books.isEmpty
                ? null
                : () => _confirmReset(context, provider),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}
