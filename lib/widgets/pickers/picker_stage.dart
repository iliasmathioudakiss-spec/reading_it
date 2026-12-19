import 'package:flutter/material.dart';

import '../../models/book.dart';
import '../../models/picker_mode.dart';
import 'shuffle_picker_stage.dart';

/// Κοινό widget-είσοδος (Strategy Pattern) για όλα τα animations επιλογής.
///
/// Η Κύρια Οθόνη (HomeScreen) καλεί μόνο το [PickerStage] χωρίς να γνωρίζει
/// λεπτομέρειες υλοποίησης για το πώς λειτουργεί το κάθε animation.
class PickerStage extends StatelessWidget {
  const PickerStage({
    super.key,
    required this.mode,
    required this.winner,
    required this.candidateBooks,
    this.hapticsEnabled = true,
    this.onCompleted,
  });

  final PickerMode mode;
  final Book winner;
  final List<Book> candidateBooks;
  final bool hapticsEnabled;
  final VoidCallback? onCompleted;

  @override
  Widget build(BuildContext context) {
    switch (mode) {
      case PickerMode.shuffle:
        return ShufflePickerStage(
          winner: winner,
          candidateBooks: candidateBooks,
          hapticsEnabled: hapticsEnabled,
          onCompleted: onCompleted,
        );
    }
  }
}
