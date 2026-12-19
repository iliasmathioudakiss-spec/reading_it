import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/book.dart';
import '../models/book_tag.dart';
import '../models/picker_mode.dart';
import '../repositories/book_repository.dart';
import '../services/book_picker_service.dart';

/// Κεντρικό State Management (ChangeNotifier) που συνδέει το UI
/// με το [BookRepository] και το [BookPickerService].
///
/// Το UI δεν καλεί ποτέ απευθείας το storage ή τη λογική τυχαιότητας.
class BookProvider extends ChangeNotifier {
  BookProvider({
    required BookRepository repository,
    BookPickerService? pickerService,
  })  : _repository = repository,
        _pickerService = pickerService ?? BookPickerService();

  final BookRepository _repository;
  final BookPickerService _pickerService;
  final Uuid _uuid = const Uuid();

  List<Book> _books = [];
  final Set<BookTag> _selectedFilterTags = {};
  PickerMode _pickerMode = PickerMode.bookFlip;
  bool _hapticsEnabled = true;
  bool _soundEnabled = true;
  double _animationSpeed = 1.0;
  String? _lastPickedBookId;
  bool _isLoading = false;

  // --- Getters ---

  List<Book> get books => List.unmodifiable(_books);

  Set<BookTag> get selectedFilterTags => Set.unmodifiable(_selectedFilterTags);

  /// Τα βιβλία που είναι διαθέσιμα για επιλογή με βάση τα ενεργά φίλτρα.
  List<Book> get eligibleBooks => _pickerService.getEligibleBooks(
        _books,
        filterTags: _selectedFilterTags,
      );

  PickerMode get pickerMode => _pickerMode;

  bool get hapticsEnabled => _hapticsEnabled;

  bool get soundEnabled => _soundEnabled;

  double get animationSpeed => _animationSpeed;

  int countBooksWithTag(BookTag tag) =>
      _books
          .where((book) => !book.isPickedOrRead && book.tags.contains(tag))
          .length;

  bool get isLoading => _isLoading;

  bool get canUndoLastPick => _books.any(
        (book) => book.id == _lastPickedBookId && book.isPickedOrRead,
      );

  // --- Initialization ---

  /// Φορτώνει τα αποθηκευμένα βιβλία από το repository.
  Future<void> loadBooks() async {
    _isLoading = true;
    notifyListeners();

    try {
      _books = await _repository.loadBooks();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // --- CRUD Actions ---

  Future<void> addBook({
    required String title,
    String? author,
    List<BookTag> tags = const [],
  }) async {
    final trimmedAuthor = author?.trim();
    final newBook = Book(
      id: _uuid.v4(),
      title: title.trim(),
      author: (trimmedAuthor == null || trimmedAuthor.isEmpty)
          ? null
          : trimmedAuthor,
      tags: List.unmodifiable(tags),
    );

    _books = [..._books, newBook];
    notifyListeners();
    await _repository.saveBooks(_books);
  }

  Future<void> updateBook(Book updatedBook) async {
    _books = [
      for (final book in _books)
        if (book.id == updatedBook.id) updatedBook else book,
    ];
    notifyListeners();
    await _repository.saveBooks(_books);
  }

  Future<void> deleteBook(String id) async {
    _books = _books.where((book) => book.id != id).toList();
    notifyListeners();
    await _repository.saveBooks(_books);
  }

  /// Εναλλάσσει την κατάσταση `isPickedOrRead` ενός βιβλίου (άμεσο toggle από τη Συλλογή).
  Future<void> toggleReadStatus(String id) async {
    _books = [
      for (final book in _books)
        if (book.id == id)
          book.copyWith(isPickedOrRead: !book.isPickedOrRead)
        else
          book,
    ];
    notifyListeners();
    await _repository.saveBooks(_books);
  }

  /// Επαναφέρει όλα τα βιβλία σε κατάσταση "αδιάβαστα/διαθέσιμα".
  Future<void> resetAllReadStatus() async {
    _lastPickedBookId = null;
    _books = [
      for (final book in _books) book.copyWith(isPickedOrRead: false),
    ];
    notifyListeners();
    await _repository.saveBooks(_books);
  }

  // --- Filters ---

  void toggleFilterTag(BookTag tag) {
    if (_selectedFilterTags.contains(tag)) {
      _selectedFilterTags.remove(tag);
    } else {
      _selectedFilterTags.add(tag);
    }
    notifyListeners();
  }

  void clearFilters() {
    if (_selectedFilterTags.isEmpty) return;
    _selectedFilterTags.clear();
    notifyListeners();
  }

  // --- Picking ---

  /// Επιλέγει τυχαία ένα βιβλίο από τα επιλέξιμα, το μαρκάρει αυτόματα
  /// ως `isPickedOrRead = true`, αποθηκεύει και το επιστρέφει.
  Future<Book?> pickNextBook() async {
    final picked = _pickerService.pickRandomBook(
      _books,
      filterTags: _selectedFilterTags,
    );
    if (picked == null) return null;
    _lastPickedBookId = picked.id;

    _books = [
      for (final book in _books)
        if (book.id == picked.id) book.copyWith(isPickedOrRead: true) else book,
    ];
    notifyListeners();
    await _repository.saveBooks(_books);

    return picked.copyWith(isPickedOrRead: true);
  }

  /// Αναιρεί την τελευταία τυχαία επιλογή, αν το βιβλίο παραμένει στη συλλογή.
  Future<bool> undoLastPick() async {
    final id = _lastPickedBookId;
    if (id == null) return false;

    final index = _books.indexWhere((book) => book.id == id);
    if (index == -1 || !_books[index].isPickedOrRead) {
      _lastPickedBookId = null;
      return false;
    }

    _books = [
      for (final book in _books)
        if (book.id == id) book.copyWith(isPickedOrRead: false) else book,
    ];
    _lastPickedBookId = null;
    notifyListeners();
    await _repository.saveBooks(_books);
    return true;
  }

  // --- Settings ---

  void setPickerMode(PickerMode mode) {
    if (_pickerMode == mode) return;
    _pickerMode = mode;
    notifyListeners();
  }

  void setHapticsEnabled(bool enabled) {
    if (_hapticsEnabled == enabled) return;
    _hapticsEnabled = enabled;
    notifyListeners();
  }

  void setSoundEnabled(bool enabled) {
    if (_soundEnabled == enabled) return;
    _soundEnabled = enabled;
    notifyListeners();
  }

  void setAnimationSpeed(double speed) {
    if (_animationSpeed == speed) return;
    _animationSpeed = speed;
    notifyListeners();
  }
}
