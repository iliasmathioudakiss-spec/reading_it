import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/book.dart';

/// Μινιμαλιστικό 3D ανοιχτό βιβλίο (V-shape, σαν να το κρατάς στα χέρια σου):
/// Οι σελίδες ξεφυλλίζονται από δεξιά προς αριστερά πάνω από τη ράχη,
/// γρήγορα στην αρχή και επιβραδύνοντας σταδιακά ([Curves.easeOutCubic]),
/// μέχρι να σταματήσουν στη σελίδα του νικητή.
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
          width: 310,
          height: 230,
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              // Ανοιχτό V-shape βιβλίο (βάση, εξώφυλλο, στοίβες σελίδων)
              CustomPaint(
                size: const Size(310, 230),
                painter: _OpenBookPainter(
                  coverColor: theme.colorScheme.primary,
                  pageColor: theme.colorScheme.surface,
                  edgeColor: theme.colorScheme.outline,
                ),
              ),
              // Αριστερή στατική σελίδα (διακοσμητική / προηγούμενη)
              Positioned(
                left: 24,
                bottom: 34,
                child: Transform(
                  alignment: Alignment.bottomRight,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.0015)
                    ..rotateY(0.32)
                    ..rotateZ(-0.08),
                  child: _MiniPageSurface(
                    width: 122,
                    height: 162,
                    color: const Color(0xFFF4ECE0),
                    borderColor: theme.colorScheme.outline,
                  ),
                ),
              ),
              // Δεξιά στατική σελίδα (δείχνει το επόμενο βιβλίο / νικητή)
              Positioned(
                right: 24,
                bottom: 34,
                child: Transform(
                  alignment: Alignment.bottomLeft,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.0015)
                    ..rotateY(-0.32)
                    ..rotateZ(0.08),
                  child: _BookPageContent(
                    width: 122,
                    height: 162,
                    book: _isRevealed ? widget.winner : nextBook,
                    isRevealed: _isRevealed || flipCount == 0,
                  ),
                ),
              ),
              // Κινούμενη σελίδα που ξεφυλλίζει από δεξιά προς αριστερά
              if (!_isRevealed && flipCount > 0)
                Positioned(
                  right: 24,
                  bottom: 34,
                  child: Transform(
                    alignment: Alignment.bottomLeft,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0015)
                      ..rotateY(-0.32 - (pi - 0.64) * localProgress)
                      ..rotateZ(0.08 - 0.16 * localProgress),
                    child: localProgress < 0.5
                        ? _BookPageContent(
                            width: 122,
                            height: 162,
                            book: currentBook,
                            isRevealed: false,
                          )
                        : _MiniPageSurface(
                            width: 122,
                            height: 162,
                            color: const Color(0xFFEFE6D8),
                            borderColor: theme.colorScheme.outline,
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

class _OpenBookPainter extends CustomPainter {
  const _OpenBookPainter({
    required this.coverColor,
    required this.pageColor,
    required this.edgeColor,
  });

  final Color coverColor;
  final Color pageColor;
  final Color edgeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final centerX = size.width / 2;
    final baseY = size.height - 14;

    final coverPaint = Paint()
      ..color = coverColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Εξωτερικό V-εξώφυλλο (αριστερά & δεξιά)
    final coverPath = Path()
      ..moveTo(12, baseY - 68)
      ..quadraticBezierTo(centerX - 40, baseY - 40, centerX - 10, baseY)
      ..lineTo(centerX + 10, baseY)
      ..quadraticBezierTo(centerX + 40, baseY - 40, size.width - 12, baseY - 68);
    canvas.drawPath(coverPath, coverPaint);

    // Λεπτές γραμμές σελίδων που ανοίγουν σαν βεντάλια
    final pageLinePaint = Paint()
      ..color = edgeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    for (final offset in [10.0, 20.0]) {
      final leftFan = Path()
        ..moveTo(18 + offset * 0.4, baseY - 76 - offset * 0.5)
        ..quadraticBezierTo(
          centerX - 36,
          baseY - 44 - offset * 0.3,
          centerX - 4,
          baseY - 12,
        );
      canvas.drawPath(leftFan, pageLinePaint);

      final rightFan = Path()
        ..moveTo(size.width - 18 - offset * 0.4, baseY - 76 - offset * 0.5)
        ..quadraticBezierTo(
          centerX + 36,
          baseY - 44 - offset * 0.3,
          centerX + 4,
          baseY - 12,
        );
      canvas.drawPath(rightFan, pageLinePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _OpenBookPainter oldDelegate) => false;
}

class _MiniPageSurface extends StatelessWidget {
  const _MiniPageSurface({
    required this.width,
    required this.height,
    required this.color,
    required this.borderColor,
  });

  final double width;
  final double height;
  final Color color;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor, width: 1.2),
      ),
    );
  }
}

class _BookPageContent extends StatelessWidget {
  const _BookPageContent({
    required this.width,
    required this.height,
    required this.book,
    required this.isRevealed,
  });

  final double width;
  final double height;
  final Book book;
  final bool isRevealed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.colorScheme.outline, width: 1.2),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            isRevealed ? 'NEXT READ' : 'FLIPPING',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.secondary,
              fontSize: 9,
              letterSpacing: 1.0,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            book.title,
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
              height: 1.15,
            ),
          ),
          if (isRevealed && book.author != null) ...[
            const SizedBox(height: 4),
            Text(
              book.author!,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 10,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          if (isRevealed && book.tags.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              book.tags.take(2).map((t) => t.label).join(' · '),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 9,
                color: theme.colorScheme.secondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
