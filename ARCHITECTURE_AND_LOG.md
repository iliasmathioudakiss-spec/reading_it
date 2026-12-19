# Reading It — Αρχιτεκτονική & Ημερολόγιο Ανάπτυξης

Αυτό το έγγραφο καταγράφει αναλυτικά κάθε βήμα σχεδιασμού και υλοποίησης της εφαρμογής **Reading It** (Mobile Book Picker App σε Flutter & Dart).

---

## Βήμα 1: Σχεδιασμός Δομής & Αρχιτεκτονικής (Project Structure)

Πριν γράψουμε κώδικα για οθόνες ή λογική, ορίζουμε μια καθαρή δομή φακέλων μέσα στο `lib/`. Στόχος είναι ο **διαχωρισμός αρμοδιοτήτων (Separation of Concerns)** ώστε:
- Η λογική επιλογής βιβλίου να μην εξαρτάται από το UI.
- Η αποθήκευση (local storage) να μπορεί να αλλάξει στο μέλλον (π.χ. από `SharedPreferences` σε `SQLite`/`Hive`) χωρίς να πειραχθούν οι οθόνες.
- Τα animations επιλογής (Picker Modes) να είναι αρθρωτά (Strategy Pattern), ώστε να προστίθενται εύκολα νέα.

### Προτεινόμενη Δομή Φακέλων (`lib/`)

```text
lib/
├── main.dart                  # Σημείο εισόδου (entry point), ρύθμιση Providers & Theme
├── models/                    # Μοντέλα δεδομένων & Enums
│   ├── book.dart              # Κλάση Book (id, title, author, tags, isPickedOrRead, κ.λπ.)
│   ├── book_tag.dart          # Προκαθορισμένα tags/κατηγορίες/vibes (enum)
│   └── picker_mode.dart       # Διαθέσιμοι τρόποι αποκάλυψης βιβλίου (enum)
├── repositories/              # Αφαίρεση αποθήκευσης δεδομένων (Data Persistence)
│   ├── book_repository.dart   # Abstract interface (συμβόλαιο) για CRUD & reset
│   └── local_book_repository.dart # Υλοποίηση με SharedPreferences + schemaVersion
├── services/                  # Καθαρή επιχειρηματική λογική (Business Logic)
│   └── book_picker_service.dart # Uniform random επιλογή από φιλτραρισμένη λίστα
├── state/                     # Διαχείριση κατάστασης (State Management με Provider)
│   └── book_provider.dart     # ChangeNotifier που συνδέει UI <-> Repository & Service
├── screens/                   # Κύριες οθόνες της εφαρμογής
│   ├── main_shell.dart        # Scaffold με AppBar (Settings) & BottomNavigationBar
│   ├── home_screen.dart       # Κύρια οθόνη ("What are we reading today?")
│   ├── collection_screen.dart # Συλλογή βιβλίων, προσθήκη, toggle διαβασμένου
│   └── settings_screen.dart   # Ρυθμίσεις (Picker Mode, Reset, Haptics)
└── widgets/                   # Επαναχρησιμοποιήσιμα UI components
    ├── pickers/               # Strategy Pattern widgets για το animation επιλογής
    │   ├── picker_stage.dart  # Κοινό interface/factory για τα animations
    │   └── shuffle_picker_stage.dart # v1 απλό animation αποκάλυψης
    ├── add_book_dialog.dart   # Φόρμα προσθήκης/επεξεργασίας βιβλίου
    └── tag_filter_bar.dart    # Διακριτική μπάρα φίλτρων στην Home Screen
```

### Επόμενο Βήμα
- **Βήμα 2:** Υλοποίηση του Data Layer (`BookTag` enum και `Book` model με υποστήριξη JSON serialization για ασφαλή αποθήκευση και μελλοντική επέκταση).
