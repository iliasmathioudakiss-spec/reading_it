/// Διαθέσιμοι τρόποι αποκάλυψης του επιλεγμένου βιβλίου (Strategy Pattern).
///
/// Στην v1 υποστηρίζεται ο απλός τρόπος [shuffle]. Μελλοντικά μπορούν να
/// προστεθούν εύκολα νέοι τρόποι (π.χ. `wheel`, `slot`, `cards`) χωρίς
/// αλλαγές στη λογική επιλογής ([BookPickerService]).
enum PickerMode {
  shuffle('Shuffle Reveal', 'Γρήγορη εναλλαγή τίτλων και αποκάλυψη');

  const PickerMode(this.label, this.description);

  /// Όνομα που εμφανίζεται στις Ρυθμίσεις.
  final String label;

  /// Σύντομη περιγραφή του animation.
  final String description;
}
