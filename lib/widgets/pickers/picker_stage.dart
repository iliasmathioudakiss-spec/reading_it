import 'package:flutter/material.dart';

import '../../models/book.dart';
import '../../models/picker_mode.dart';
import 'book_flip_picker_stage.dart';

/// Κοινό widget-είσοδος για το animation επιλογής.
class PickerStage extends StatelessWidget {
  const PickerStage({
    super.key,
    required this.mode,
    required this.winner,
    required this.candidateBooks,
    this.hapticsEnabled = true,
    this.soundEnabled = true,
    this.animationSpeed = 1.0,
    this.onCompleted,
  });

  final PickerMode mode;
  final Book winner;
  final List<Book> candidateBooks;
  final bool hapticsEnabled;
  final bool soundEnabled;
  final double animationSpeed;
  final VoidCallback? onCompleted;

  @override
  Widget build(BuildContext context) {
    switch (mode) {
      case PickerMode.bookFlip:
        return BookFlipPickerStage(
          winner: winner,
          candidateBooks: candidateBooks,
          hapticsEnabled: hapticsEnabled,
          soundEnabled: soundEnabled,
          animationSpeed: animationSpeed,
          onCompleted: onCompleted,
        );
    }
  }
}
