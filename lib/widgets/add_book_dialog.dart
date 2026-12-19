import 'package:flutter/material.dart';

import '../models/book.dart';
import '../models/book_tag.dart';

/// Αποτέλεσμα της φόρμας προσθήκης/επεξεργασίας βιβλίου.
class BookFormResult {
  const BookFormResult({
    required this.title,
    this.author,
    required this.tags,
  });

  final String title;
  final String? author;
  final List<BookTag> tags;
}

/// Dialog για προσθήκη νέου βιβλίου ή επεξεργασία υπάρχοντος.
class AddBookDialog extends StatefulWidget {
  const AddBookDialog({super.key, this.existingBook});

  final Book? existingBook;

  @override
  State<AddBookDialog> createState() => _AddBookDialogState();
}

class _AddBookDialogState extends State<AddBookDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _authorController;
  late final Set<BookTag> _selectedTags;

  @override
  void initState() {
    super.initState();
    _titleController =
        TextEditingController(text: widget.existingBook?.title ?? '');
    _authorController =
        TextEditingController(text: widget.existingBook?.author ?? '');
    _selectedTags = {...?widget.existingBook?.tags};
  }

  @override
  void dispose() {
    _titleController.dispose();
    _authorController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    Navigator.of(context).pop(
      BookFormResult(
        title: _titleController.text.trim(),
        author: _authorController.text.trim().isEmpty
            ? null
            : _authorController.text.trim(),
        tags: _selectedTags.toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existingBook != null;

    return AlertDialog(
      title: Text(isEditing ? 'Edit Book' : 'Add Book'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Title *',
                  border: OutlineInputBorder(),
                ),
                textCapitalization: TextCapitalization.sentences,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter a title';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _authorController,
                decoration: const InputDecoration(
                  labelText: 'Author (optional)',
                  border: OutlineInputBorder(),
                ),
                textCapitalization: TextCapitalization.words,
              ),
              const SizedBox(height: 16),
              Text(
                'Tags / Vibes',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: BookTag.values.map((tag) {
                  final isSelected = _selectedTags.contains(tag);
                  return FilterChip(
                    label: Text(tag.label),
                    selected: isSelected,
                    visualDensity: VisualDensity.compact,
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _selectedTags.add(tag);
                        } else {
                          _selectedTags.remove(tag);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(isEditing ? 'Save' : 'Add'),
        ),
      ],
    );
  }
}
