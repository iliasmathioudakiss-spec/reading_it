import '../models/book.dart';

/// Συμβόλαιο (Interface) για την αποθήκευση και ανάκτηση βιβλίων.
///
/// Αποσυνδέει την εφαρμογή από τον συγκεκριμένο μηχανισμό αποθήκευσης
/// (π.χ. SharedPreferences, SQLite, Hive), ώστε να μπορεί να αλλάξει
/// στο μέλλον χωρίς καμία αλλαγή στο UI ή στο State Management.
abstract class BookRepository {
  /// Φορτώνει τη λίστα όλων των αποθηκευμένων βιβλίων.
  Future<List<Book>> loadBooks();

  /// Αποθηκεύει ολόκληρη τη λίστα των βιβλίων.
  Future<void> saveBooks(List<Book> books);
}
