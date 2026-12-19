/// Διαθέσιμος τρόπος αποκάλυψης του επιλεγμένου βιβλίου.
enum PickerMode {
  bookFlip('Book Flip', 'Ξεφύλλισμα σελίδων βιβλίου');

  const PickerMode(this.label, this.description);

  final String label;
  final String description;
}
