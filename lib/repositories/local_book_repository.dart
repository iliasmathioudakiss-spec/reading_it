import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/book.dart';
import 'book_repository.dart';

/// Τοπική υλοποίηση του [BookRepository] με χρήση `SharedPreferences`.
///
/// Αποθηκεύει τα δεδομένα σε μορφή JSON μαζί με ένα `schemaVersion`,
/// ώστε μελλοντικές αλλαγές στη δομή των δεδομένων να μπορούν να
/// μεταναστεύουν (migrate) με ασφάλεια.
class LocalBookRepository implements BookRepository {
  LocalBookRepository({SharedPreferences? preferences})
      : _preferences = preferences;

  static const String _storageKey = 'reading_it_books_v1';
  static const int currentSchemaVersion = 1;

  SharedPreferences? _preferences;

  Future<SharedPreferences> get _prefs async {
    return _preferences ??= await SharedPreferences.getInstance();
  }

  @override
  Future<List<Book>> loadBooks() async {
    final prefs = await _prefs;
    final rawJson = prefs.getString(_storageKey);
    if (rawJson == null || rawJson.isEmpty) {
      return [];
    }

    final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
    final schemaVersion = decoded['schemaVersion'] as int? ?? 1;

    // Εδώ μπορούν να προστεθούν μελλοντικά migration steps ανάλογα με το schemaVersion.
    if (schemaVersion <= currentSchemaVersion) {
      final rawBooks = decoded['books'] as List<dynamic>? ?? const [];
      return rawBooks
          .whereType<Map<String, dynamic>>()
          .map(Book.fromJson)
          .toList();
    }

    return [];
  }

  @override
  Future<void> saveBooks(List<Book> books) async {
    final prefs = await _prefs;
    final payload = {
      'schemaVersion': currentSchemaVersion,
      'books': books.map((book) => book.toJson()).toList(),
    };
    await prefs.setString(_storageKey, jsonEncode(payload));
  }
}
