import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/book.dart';

/// Απλό v1 animation αποκάλυψης:
/// Εναλλάσσει γρήγορα τίτλους από τα υποψήφια βιβλία και στη συνέχεια
/// αποκαλύπτει τον τελικό νικητή με ομαλό fade/scale.
class ShufflePickerStage extends StatefulWidget {
  const ShufflePickerStage({
    super.key,
    required this.winner,
    required this.candidateBooks,
    this.hapticsEnabled = true,
    this.onCompleted,
  });

  final Book winner;
  final List<Book> candidateBooks;
  final bool hapticsEnabled;
  final VoidCallback? onCompleted;

  @override
  State<ShufflePickerStage> createState() => _ShufflePickerStageState();
}

class _ShufflePickerStageState extends State<ShufflePickerStage> {
  final Random _random = Random();
  Timer? _timer;
  late String _displayedTitle;
  bool _isRevealed = false;
  int _ticks = 0;

  static const int _totalTicks = 14;

  @override
  void initState() {
    super.initState();
    _displayedTitle = widget.winner.title;
    _startShuffle();
  }

  void _startShuffle() {
    if (widget.candidateBooks.length <= 1) {
      _revealWinner();
      return;
    }

    _timer = Timer.periodic(const Duration(milliseconds: 85), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      _ticks++;
      if (_ticks >= _totalTicks) {
        timer.cancel();
        _revealWinner();
        return;
      }

      final randomBook =
          widget.candidateBooks[_random.nextInt(widget.candidateBooks.length)];
      setState(() {
        _displayedTitle = randomBook.title;
      });
    });
  }

  void _revealWinner() {
    if (widget.hapticsEnabled) {
      HapticFeedback.mediumImpact();
    }
    setState(() {
      _displayedTitle = widget.winner.title;
      _isRevealed = true;
    });
    widget.onCompleted?.call();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AnimatedScale(
      scale: _isRevealed ? 1.0 : 0.96,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutBack,
      child: Card(
        elevation: _isRevealed ? 4 : 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _isRevealed ? 'Your next read' : 'Picking...',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.primary,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _displayedTitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (_isRevealed && widget.winner.author != null) ...[
                const SizedBox(height: 6),
                Text(
                  widget.winner.author!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (_isRevealed && widget.winner.tags.isNotEmpty) ...[
                const SizedBox(height: 16),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: widget.winner.tags
                      .map(
                        (tag) => Chip(
                          label: Text(tag.label),
                          visualDensity: VisualDensity.compact,
                        ),
                      )
                      .toList(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
