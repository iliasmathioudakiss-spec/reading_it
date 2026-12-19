import 'package:flutter/material.dart';

import '../models/book_tag.dart';

/// Διακριτική οριζόντια μπάρα φίλτρων για την Κύρια Οθόνη.
///
/// Επιτρέπει στον χρήστη να περιορίσει προαιρετικά την επιλογή
/// σε συγκεκριμένα είδη και κατηγορίες.
class TagFilterBar extends StatelessWidget {
  const TagFilterBar({
    super.key,
    required this.selectedTags,
    required this.onToggleTag,
    required this.onClear,
    required this.bookCountForTag,
  });

  final Set<BookTag> selectedTags;
  final ValueChanged<BookTag> onToggleTag;
  final VoidCallback onClear;
  final int Function(BookTag tag) bookCountForTag;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          if (selectedTags.isNotEmpty) ...[
            ActionChip(
              label: const Text('Clear'),
              avatar: const Icon(Icons.close, size: 16),
              onPressed: onClear,
            ),
            const SizedBox(width: 8),
          ],
          for (final tag in BookTag.values.where(
            (tag) => bookCountForTag(tag) >= 2,
          )) ...[
            FilterChip(
              label: Text('${tag.label} (${bookCountForTag(tag)})'),
              selected: selectedTags.contains(tag),
              onSelected: (_) => onToggleTag(tag),
              visualDensity: VisualDensity.compact,
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}
