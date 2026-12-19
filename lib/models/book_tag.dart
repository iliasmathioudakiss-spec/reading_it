/// Προκαθορισμένα είδη και κατηγορίες βιβλίων.
///
/// Χρησιμοποιούμε enum αντί για ελεύθερο κείμενο ώστε να αποφεύγονται
/// διπλότυπα, ορθογραφικά λάθη και ασυνέπειες (π.χ. "fantasy" vs "φαντασία").
enum BookTag {
  fantasy('Fantasy'),
  sciFi('Sci-Fi'),
  adventure('Adventure'),
  crime('Crime'),
  mystery('Mystery'),
  thriller('Thriller'),
  romance('Romance'),
  nonFiction('Non-Fiction'),
  biography('Biography'),
  history('History'),
  historicalFiction('Historical Fiction'),
  literaryFiction('Literary Fiction'),
  selfHelp('Self-Help'),
  classics('Classics'),
  horror('Horror'),
  poetry('Poetry'),
  philosophy('Philosophy'),
  shortStories('Short Stories');

  const BookTag(this.label);

  /// Το αναγνώσιμο όνομα που εμφανίζεται στο UI.
  final String label;

  /// Μετατροπή σε string για αποθήκευση (JSON).
  String toJson() => name;

  /// Ασφαλής μετατροπή από string (JSON) σε [BookTag].
  /// Επιστρέφει `null` αν το tag δεν αναγνωρίζεται (π.χ. από παλαιότερη έκδοση),
  /// ώστε να μην σπάει η εφαρμογή.
  static BookTag? fromJson(String value) {
    for (final tag in BookTag.values) {
      if (tag.name == value) {
        return tag;
      }
    }
    return null;
  }
}
