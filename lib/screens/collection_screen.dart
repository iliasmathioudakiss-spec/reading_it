import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/book.dart';
import '../state/book_provider.dart';
import '../widgets/add_book_dialog.dart';

/// Οθόνη Συλλογής Βιβλίων (Library / Collection).
///
/// Εμφανίζει όλα τα βιβλία του χρήστη, επιτρέπει προσθήκη, επεξεργασία,
/// διαγραφή και άμεσο toggle της κατάστασης διαβασμένου/επιλεγμένου.
class CollectionScreen extends StatelessWidget {
  const CollectionScreen({super.key});

  Future<void> _openAddDialog(
    BuildContext context,
    BookProvider provider,
  ) async {
    final result = await showDialog<BookFormResult>(
      context: context,
      builder: (_) => const AddBookDialog(),
    );
    if (result == null) return;

    await provider.addBook(
      title: result.title,
      author: result.author,
      tags: result.tags,
    );
  }

  Future<void> _openEditDialog(
    BuildContext context,
    BookProvider provider,
    Book book,
  ) async {
    final result = await showDialog<BookFormResult>(
      context: context,
      builder: (_) => AddBookDialog(existingBook: book),
    );
    if (result == null) return;

    await provider.updateBook(
      book.copyWith(
        title: result.title,
        author: result.author,
        tags: result.tags,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BookProvider>();
    final books = provider.books;
    final theme = Theme.of(context);

    return Scaffold(
      body: books.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Your collection is empty.\nTap + to add your first book.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
              itemCount: books.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final book = books[index];
                return Card(
                  child: ListTile(
                    title: Text(
                      book.title,
                      style: TextStyle(
                        decoration: book.isPickedOrRead
                            ? TextDecoration.lineThrough
                            : null,
                        color: book.isPickedOrRead
                            ? theme.colorScheme.onSurfaceVariant
                            : null,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (book.author != null) Text(book.author!),
                        if (book.tags.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 4,
                            runSpacing: 4,
                            children: book.tags
                                .map(
                                  (tag) => Chip(
                                    label: Text(
                                      tag.label,
                                      style: theme.textTheme.labelSmall,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ],
                    ),
                    leading: IconButton(
                      tooltip: book.isPickedOrRead
                          ? 'Mark as unread/available'
                          : 'Mark as read/picked',
                      icon: Icon(
                        book.isPickedOrRead
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        color: book.isPickedOrRead
                            ? theme.colorScheme.primary
                            : null,
                      ),
                      onPressed: () => provider.toggleReadStatus(book.id),
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (value) {
                        if (value == 'edit') {
                          _openEditDialog(context, provider, book);
                        } else if (value == 'delete') {
                          provider.deleteBook(book.id);
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(value: 'delete', child: Text('Delete')),
                      ],
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openAddDialog(context, provider),
        tooltip: 'Add Book',
        child: const Icon(Icons.add),
      ),
    );
  }
}
