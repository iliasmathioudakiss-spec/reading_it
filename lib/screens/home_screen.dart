import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/book.dart';
import '../state/book_provider.dart';
import '../widgets/pickers/picker_stage.dart';
import '../widgets/tag_filter_bar.dart';

/// Κύρια Οθόνη (Home / Picker).
///
/// Λιτή, κεντραρισμένη οθόνη με το κεντρικό μήνυμα "What are we reading today?",
/// δυναμικό κουμπί δράσης ("I am empty" / "All read" / "Find out") και
/// διακριτική μπάρα φίλτρων.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Book? _lastWinner;
  List<Book> _lastCandidates = const [];
  int _pickSequence = 0;

  Future<void> _onFindOut(BookProvider provider) async {
    final candidates = List<Book>.from(provider.eligibleBooks);
    final winner = await provider.pickNextBook();
    if (winner == null || !mounted) return;

    setState(() {
      _lastWinner = winner;
      _lastCandidates = candidates;
      _pickSequence++;
    });
  }

  Future<void> _undoPick(BookProvider provider) async {
    final undone = await provider.undoLastPick();
    if (!undone || !mounted) return;
    setState(() {
      _lastWinner = null;
      _lastCandidates = const [];
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BookProvider>();
    final theme = Theme.of(context);

    final totalBooks = provider.books.length;
    final eligibleCount = provider.eligibleBooks.length;

    final String buttonLabel;
    final bool isButtonEnabled;

    if (totalBooks == 0) {
      buttonLabel = 'I am empty';
      isButtonEnabled = false;
    } else if (eligibleCount == 0) {
      buttonLabel = 'All read';
      isButtonEnabled = false;
    } else {
      buttonLabel = 'Find out';
      isButtonEnabled = true;
    }

    return Column(
      children: [
        const SizedBox(height: 12),
        TagFilterBar(
          selectedTags: provider.selectedFilterTags,
          onToggleTag: provider.toggleFilterTag,
          onClear: provider.clearFilters,
          bookCountForTag: provider.countBooksWithTag,
        ),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'What are we reading today?',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 28),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeInOutCubic,
                    alignment: Alignment.topCenter,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 280),
                      reverseDuration: const Duration(milliseconds: 220),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: ScaleTransition(
                          scale: Tween<double>(begin: 0.96, end: 1).animate(
                            animation,
                          ),
                          child: child,
                        ),
                      ),
                      child: _lastWinner == null
                          ? const SizedBox(
                              key: ValueKey('no-picker-result'),
                              width: 1,
                              height: 1,
                            )
                          : Column(
                              key: ValueKey(_pickSequence),
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                PickerStage(
                                  mode: provider.pickerMode,
                                  winner: _lastWinner!,
                                  candidateBooks: _lastCandidates,
                                  hapticsEnabled: provider.hapticsEnabled,
                                  soundEnabled: provider.soundEnabled,
                                  animationSpeed: provider.animationSpeed,
                                ),
                                const SizedBox(height: 28),
                              ],
                            ),
                    ),
                  ),
                  FilledButton(
                    onPressed: isButtonEnabled
                        ? () => _onFindOut(provider)
                        : null,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 36,
                        vertical: 16,
                      ),
                      textStyle: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    child: Text(buttonLabel),
                  ),
                  if (_lastWinner != null && provider.canUndoLastPick) ...[
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: () => _undoPick(provider),
                      icon: const Icon(Icons.undo),
                      label: const Text('Undo last pick'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
