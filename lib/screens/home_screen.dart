import 'dart:async';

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
  bool _showResultTitle = false;
  bool _isPicking = false;
  Timer? _resultTitleTimer;
  Timer? _idleTimer;

  @override
  void dispose() {
    _resultTitleTimer?.cancel();
    _idleTimer?.cancel();
    super.dispose();
  }

  Future<void> _onFindOut(BookProvider provider) async {
    if (_isPicking) return;
    _isPicking = true;
    _cancelResultTimers();
    setState(() => _showResultTitle = false);

    final candidates = List<Book>.from(provider.eligibleBooks);
    final winner = await provider.pickNextBook();
    if (!mounted) return;
    if (winner == null) {
      _isPicking = false;
      return;
    }

    setState(() {
      _isPicking = false;
      _lastWinner = winner;
      _lastCandidates = candidates;
      _pickSequence++;
    });
  }

  Future<void> _undoPick(BookProvider provider) async {
    _cancelResultTimers();
    final undone = await provider.undoLastPick();
    if (!undone || !mounted) return;
    setState(() {
      _showResultTitle = false;
      _lastWinner = null;
      _lastCandidates = const [];
    });
  }

  void _cancelResultTimers() {
    _resultTitleTimer?.cancel();
    _idleTimer?.cancel();
  }

  void _onPickerCompleted(int sequence) {
    if (!mounted || sequence != _pickSequence || _isPicking) return;
    _resultTitleTimer?.cancel();
    _resultTitleTimer = Timer(const Duration(milliseconds: 1500), () {
      if (!mounted || sequence != _pickSequence || _lastWinner == null) return;
      setState(() => _showResultTitle = true);
      _restartIdleTimer();
    });
  }

  void _restartIdleTimer() {
    _idleTimer?.cancel();
    if (!_showResultTitle || _lastWinner == null) return;
    _idleTimer = Timer(const Duration(seconds: 5), _dismissResult);
  }

  void _dismissResult() {
    if (!mounted || _lastWinner == null) return;
    _cancelResultTimers();
    setState(() {
      _showResultTitle = false;
      _lastWinner = null;
      _lastCandidates = const [];
    });
  }

  void _onUserActivity() {
    if (_showResultTitle) _restartIdleTimer();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BookProvider>();
    final theme = Theme.of(context);
    final pickerSequence = _pickSequence;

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
          onToggleTag: (tag) {
            _onUserActivity();
            provider.toggleFilterTag(tag);
          },
          onClear: () {
            _onUserActivity();
            provider.clearFilters();
          },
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
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 420),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.12),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                    child: _showResultTitle && _lastWinner != null
                        ? Column(
                            key: ValueKey('result-title-$_pickSequence'),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'YOUR NEXT READ',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: theme.colorScheme.secondary,
                                  letterSpacing: 2.0,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _lastWinner!.title,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: theme.colorScheme.primary,
                                  fontFamily: 'serif',
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          )
                        : const SizedBox(
                            key: ValueKey('no-result-title'),
                            width: 1,
                            height: 1,
                          ),
                  ),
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
                                  onCompleted: () =>
                                      _onPickerCompleted(pickerSequence),
                                ),
                                const SizedBox(height: 28),
                              ],
                            ),
                    ),
                  ),
                  FilledButton(
                    onPressed: isButtonEnabled
                        ? () {
                            _onUserActivity();
                            _onFindOut(provider);
                          }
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
