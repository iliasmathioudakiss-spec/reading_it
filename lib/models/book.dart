import 'book_tag.dart';

/// Αναπαριστά ένα βιβλίο στη συλλογή του χρήστη.
///
/// Το μοντέλο είναι immutable και σχεδιασμένο ώστε να μπορούν να προστεθούν
/// μελλοντικά πεδία (π.χ. `pageCount`, `coverUrl`, `notes`) χωρίς να σπάσει
/// η υπάρχουσα αποθήκευση.
class Book {
  const Book({
    required this.id,
    required this.title,
    this.author,
    this.tags = const [],
    this.isPickedOrRead = false,
  });

  /// Μοναδικό αναγνωριστικό του βιβλίου (π.χ. UUID).
  final String id;

  /// Ο τίτλος του βιβλίου (υποχρεωτικό).
  final String title;

  /// Ο συγγραφέας του βιβλίου (προαιρετικό).
  final String? author;

  /// Λίστα από προκαθορισμένα είδη και κατηγορίες ([BookTag]).
  final List<BookTag> tags;

  /// Αν έχει ήδη επιλεγεί από την εφαρμογή ή μαρκαριστεί ως διαβασμένο.
  /// Όταν είναι `true`, εξαιρείται από τις επόμενες τυχαίες επιλογές.
  final bool isPickedOrRead;

  /// Δημιουργεί ένα νέο [Book] με ενημερωμένα μόνο τα πεδία που δίνονται.
  Book copyWith({
    String? id,
    String? title,
    String? author,
    List<BookTag>? tags,
    bool? isPickedOrRead,
  }) {
    return Book(
      id: id ?? this.id,
      title: title ?? this.title,
      author: author ?? this.author,
      tags: tags ?? this.tags,
      isPickedOrRead: isPickedOrRead ?? this.isPickedOrRead,
    );
  }

  /// Μετατρέπει το [Book] σε JSON map για τοπική αποθήκευση.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'author': author,
      'tags': tags.map((tag) => tag.toJson()).toList(),
      'isPickedOrRead': isPickedOrRead,
    };
  }

  /// Δημιουργεί ένα [Book] από JSON map.
  /// Αγνοεί με ασφάλεια τυχόν άγνωστα tags για συμβατότητα προς τα πίσω.
  factory Book.fromJson(Map<String, dynamic> json) {
    final rawTags = json['tags'] as List<dynamic>? ?? const [];
    final parsedTags = rawTags
        .whereType<String>()
        .map(BookTag.fromJson)
        .whereType<BookTag>()
        .toList();

    return Book(
      id: json['id'] as String,
      title: json['title'] as String,
      author: json['author'] as String?,
      tags: parsedTags,
      isPickedOrRead: json['isPickedOrRead'] as bool? ?? false,
    );
  }
}
