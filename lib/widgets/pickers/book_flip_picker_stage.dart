import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/book.dart';

/// Μινιμαλιστικό animation ξεφυλλίσματος βιβλίου:
/// Οι σελίδες γυρίζουν γρήγορα στην αρχή και επιβραδύνουν σταδιακά
/// (μέσω [Curves.easeOutCubic]), δείχνοντας υποψήφια βιβλία, μέχρι
/// να σταματήσουν στη σελίδα του τελικού νικητή.
class BookFlipPickerStage extends StatefulWidget {
  const BookFlipPickerStage({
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
  State<BookFlipPickerStage> createState() => _BookFlipPickerStageState();
}

class _BookFlipPickerStageState extends State<BookFlipPickerStage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _curvedProgress;
  late final List<Book> _pages;

  int _lastFlipIndex = -1;
  bool _isRevealed = false;

  static const int _totalFlips = 10;

  @override
  void initState() {
    super.initState();
    _pages = _buildPageSequence();

    final hasMultiple = _pages.length > 1;
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: hasMultiple ? 2800 : 450),
    );

    _curvedProgress = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );

    _controller.addListener(_onTick);
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        if (widget.hapticsEnabled) {
          HapticFeedback.mediumImpact();
        }
        setState(() => _isRevealed = true);
        widget.onCompleted?.call();
      }
    });

    _controller.forward();
  }

  /// Φτιάχνει τη λίστα σελίδων που θα ξεφυλλιστούν,
  /// με τελευταία σελίδα πάντα τον [widget.winner].
  List<Book> _buildPageSequence() {
    if (widget.candidateBooks.length <= 1) {
      return [widget.winner];
    }

    final random = Random();
    final others = widget.candidateBooks
        .where((b) => b.id != widget.winner.id)
        .toList();

    final sequence = <Book>[];
    for (int i = 0; i < _totalFlips; i++) {
      if (others.isNotEmpty) {
        sequence.add(others[random.nextInt(others.length)]);
      } else {
        sequence.add(widget.winner);
      }
    }
    sequence.add(widget.winner);
    return sequence;
  }

  void _onTick() {
    if (_pages.length <= 1) return;

    final flipCount = _pages.length - 1;
    final currentIndex =
        (_curvedProgress.value * flipCount).floor().clamp(0, flipCount - 1);

    if (currentIndex != _lastFlipIndex) {
      _lastFlipIndex = currentIndex;
      if (widget.hapticsEnabled) {
        HapticFeedback.selectionClick();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AnimatedBuilder(
      animation: _curvedProgress,
      builder: (context, _) {
        final flipCount = _pages.length - 1;
        final scaled = flipCount == 0 ? 0.0 : _curvedProgress.value * flipCount;
        final currentIndex =
            flipCount == 0 ? 0 : scaled.floor().clamp(0, flipCount - 1);
        final localProgress = flipCount == 0 ? 1.0 : (scaled - currentIndex);

        final currentBook = _pages[currentIndex];
        final nextBook =
            flipCount == 0 ? widget.winner : _pages[currentIndex + 1];

        return SizedBox(
          width: 280,
          height: 220,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Εξώφυλλο βιβλίου (μπορντό)
              Container(
                width: 276,
                height: 212,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: theme.colorScheme.primary.withValues(alpha: 0.22),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
              ),
              // Ράχη βιβλίου αριστερά
              Positioned(
                left: 6,
                top: 8,
                bottom: 8,
                child: Container(
                  width: 10,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.18),
                    borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(8),
                    ),
                  ),
                ),
              ),
              // Κάτω σελίδα (η επόμενη σελίδα / ο τελικός νικητής)
              Positioned(
                left: 16,
                right: 10,
                top: 10,
                bottom: 10,
                child: _BookPageCard(
                  book: _isRevealed ? widget.winner : nextBook,
                  isRevealed: _isRevealed || flipCount == 0,
                ),
              ),
              // Ενεργή σελίδα που γυρίζει (3D rotationY από 0 σε -pi)
              if (!_isRevealed && flipCount > 0)
                Positioned(
                  left: 16,
                  right: 10,
                  top: 10,
                  bottom: 10,
                  child: Transform(
                    alignment: Alignment.centerLeft,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0014)
                      ..rotateY(-pi * localProgress),
                    child: localProgress < 0.5
                        ? _BookPageCard(
                            book: currentBook,
                            isRevealed: false,
                          )
                        : Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFE6D8),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: theme.colorScheme.outline,
                              ),
                            ),
                          ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _BookPageCard extends StatelessWidget {
  const _BookPageCard({
    required this.book,
    required this.isRevealed,
  });

  final Book book;
  final bool isRevealed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            isRevealed ? 'YOUR NEXT READ' : 'FLIPPING...',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.secondary,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            book.title,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
            ),
          ),
          if (isRevealed && book.author != null) ...[
            const SizedBox(height: 4),
            Text(
              book.author!,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          if (isRevealed && book.tags.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              alignment: WrapAlignment.center,
              children: book.tags
                  .take(3)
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
    );
  }
}
