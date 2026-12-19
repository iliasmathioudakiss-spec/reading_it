import 'dart:math';

import '../models/book.dart';
import '../models/book_tag.dart';

/// Υπηρεσία υπεύθυνη για το φιλτράρισμα και την τυχαία επιλογή βιβλίου.
///
/// Είναι πλήρως αποσυνδεδεμένη από το UI και τα animations:
/// όποιος τρόπος αποκάλυψης (Picker Mode) κι αν χρησιμοποιηθεί,
/// ο νικητής επιλέγεται πάντα από εδώ με αυστηρά ομοιόμορφη τυχαιότητα
/// (uniform random).
class BookPickerService {
  BookPickerService({Random? random}) : _random = random ?? Random();

  final Random _random;

  /// Επιστρέφει όλα τα επιλέξιμα βιβλία:
  /// 1. Να μην έχουν ήδη επιλεγεί/διαβαστεί (`!book.isPickedOrRead`).
  /// 2. Αν υπάρχουν ενεργά [filterTags], το βιβλίο πρέπει να περιέχει
  ///    τουλάχιστον ένα από αυτά. Αν [filterTags] είναι άδειο, περνούν όλα.
  List<Book> getEligibleBooks(
    List<Book> allBooks, {
    Set<BookTag> filterTags = const {},
  }) {
    return allBooks.where((book) {
      if (book.isPickedOrRead) return false;
      if (filterTags.isEmpty) return true;
      return book.tags.any(filterTags.contains);
    }).toList();
  }

  /// Επιλέγει τυχαία ένα βιβλίο από τα επιλέξιμα με αυστηρά ίσες πιθανότητες.
  ///
  /// Επιστρέφει `null` αν δεν υπάρχει κανένα επιλέξιμο βιβλίο.
  Book? pickRandomBook(
    List<Book> allBooks, {
    Set<BookTag> filterTags = const {},
  }) {
    final eligible = getEligibleBooks(allBooks, filterTags: filterTags);
    if (eligible.isEmpty) return null;

    final index = _random.nextInt(eligible.length);
    return eligible[index];
  }
}
