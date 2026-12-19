import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/book.dart';
import '../state/book_provider.dart';
import '../widgets/add_book_dialog.dart';

/// Βιβλιοθήκη με αναζήτηση και ξεχωριστές λίστες για διαθέσιμα και διαβασμένα.
class CollectionScreen extends StatefulWidget {
  const CollectionScreen({super.key});

  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> {
  String _query = '';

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

  List<Book> _booksForTab(List<Book> books, bool isRead) {
    final query = _query.trim().toLowerCase();
    return books.where((book) {
      if (book.isPickedOrRead != isRead) return false;
      if (query.isEmpty) return true;
      return book.title.toLowerCase().contains(query) ||
          (book.author?.toLowerCase().contains(query) ?? false);
    }).toList();
  }

  Widget _buildBookList(
    BuildContext context,
    BookProvider provider,
    List<Book> books,
    bool isRead,
  ) {
    final theme = Theme.of(context);
    if (books.isEmpty) {
      final message = provider.books.isEmpty
          ? 'Your collection is empty.\nTap + to add your first book.'
          : _query.trim().isNotEmpty
              ? 'No books match your search.'
              : isRead
                  ? 'No read books yet.'
                  : 'No unread books.';
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return ListView.separated(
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
                color: book.isPickedOrRead ? theme.colorScheme.primary : null,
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BookProvider>();
    final unreadBooks = _booksForTab(provider.books, false);
    final readBooks = _booksForTab(provider.books, true);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                decoration: const InputDecoration(
                  labelText: 'Search title or author',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
            ),
            TabBar(
              tabs: [
                Tab(
                  text:
                      'Unread (${provider.books.where((b) => !b.isPickedOrRead).length})',
                ),
                Tab(
                  text:
                      'Read (${provider.books.where((b) => b.isPickedOrRead).length})',
                ),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _buildBookList(context, provider, unreadBooks, false),
                  _buildBookList(context, provider, readBooks, true),
                ],
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: () => _openAddDialog(context, provider),
          tooltip: 'Add Book',
          child: const Icon(Icons.add),
        ),
      ),
    );
  }
}
