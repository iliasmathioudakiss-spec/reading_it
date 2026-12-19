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

---

## Βήμα 2: Μοντέλα Δεδομένων (`BookTag` & `Book`)

Δημιουργήσαμε τα βασικά μοντέλα στον φάκελο `lib/models/`:

1. **`lib/models/book_tag.dart` (`BookTag` enum):**
   - Ορίζει μια κλειδωμένη λίστα από κατηγορίες και vibes (π.χ. `fantasy`, `sciFi`, `cozy`, `pageTurner`, κ.λπ.) ώστε να μην υπάρχει ελεύθερο κείμενο και να αποφεύγονται διπλότυπα/ορθογραφικά.
   - Κάθε τιμή έχει ένα `label` για εμφάνιση στο UI.
   - Περιλαμβάνει `toJson()` και ασφαλές `fromJson(String)` (επιστρέφει `null` αν κάποιο tag δεν αναγνωρίζεται, ώστε να μην κρασάρει η εφαρμογή σε μελλοντικές αλλαγές).

2. **`lib/models/book.dart` (`Book` class):**
   - Immutable κλάση με τα πεδία: `id`, `title`, `author` (προαιρετικό), `tags` (`List<BookTag>`), και `isPickedOrRead` (`bool`, default `false`).
   - Περιλαμβάνει μέθοδο `copyWith(...)` για καθαρές ενημερώσεις χωρίς μετάλλαξη (mutation) του αντικειμένου.
   - Περιλαμβάνει `toJson()` και `Book.fromJson(...)` για ασφαλή αποθήκευση και εύκολη επέκταση με νέα πεδία στο μέλλον.

### Επόμενο Βήμα
- **Βήμα 3:** Υλοποίηση του `BookRepository` interface και του `LocalBookRepository` (με `SharedPreferences` και `schemaVersion`), καθώς και του `BookPickerService` (uniform random επιλογή).

---

## Βήμα 3: Repository & Picker Service (Data Persistence & Business Logic)

Ολοκληρώσαμε το Data & Business Logic layer (χωρίς καμία εξάρτηση από UI):

1. **`lib/repositories/book_repository.dart` (`BookRepository`):**
   - Abstract interface με δύο μεθόδους: `loadBooks()` και `saveBooks(List<Book>)`.
   - Επιτρέπει να αλλάξουμε στο μέλλον το local storage (π.χ. σε `SQLite` ή `Hive`) χωρίς να πειράξουμε το State Management ή τις οθόνες.

2. **`lib/repositories/local_book_repository.dart` (`LocalBookRepository`):**
   - Υλοποιεί το `BookRepository` χρησιμοποιώντας `SharedPreferences`.
   - Αποθηκεύει ένα JSON object με `schemaVersion: 1` και `books: [...]`, ώστε να υποστηρίζονται μελλοντικά data migrations με ασφάλεια.

3. **`lib/services/book_picker_service.dart` (`BookPickerService`):**
   - `getEligibleBooks(...)`: Φιλτράρει τα βιβλία κρατώντας μόνο όσα έχουν `isPickedOrRead == false` και (αν έχουν επιλεγεί `filterTags`) περιέχουν τουλάχιστον ένα από τα ζητούμενα tags.
   - `pickRandomBook(...)`: Κάνει αυστηρά **uniform random** επιλογή (`Random.nextInt(eligible.length)`) πάνω στα επιλέξιμα βιβλία, εξασφαλίζοντας ίσες πιθανότητες για όλα.

### Επόμενο Βήμα (όταν συνεχίσουμε)
- **Βήμα 4:** Δημιουργία του `PickerMode` enum και του `BookProvider` (`ChangeNotifier`) στο `lib/state/`, που θα συνδέει το UI με το `BookRepository` και το `BookPickerService`.

---

## Βήμα 4: State Management (`PickerMode` & `BookProvider`)

Συνδέσαμε το Data/Service layer με το State Management:

1. **`lib/models/picker_mode.dart` (`PickerMode` enum):**
   - Ορίζει τους διαθέσιμους τρόπους αποκάλυψης του επιλεγμένου βιβλίου (Strategy Pattern).
   - Στην v1 περιλαμβάνει το `shuffle` (`Shuffle Reveal`), με `label` και `description` για τις Ρυθμίσεις.

2. **`lib/state/book_provider.dart` (`BookProvider`):**
   - Κληρονομεί από `ChangeNotifier` και δέχεται `BookRepository` και `BookPickerService` (Dependency Injection).
   - **Διαχείριση συλλογής:** `loadBooks()`, `addBook()`, `updateBook()`, `deleteBook()`, `toggleReadStatus()`, `resetAllReadStatus()`.
   - **Φίλτρα:** `toggleFilterTag()`, `clearFilters()` και getter `eligibleBooks`.
   - **Επιλογή βιβλίου (`pickNextBook()`):** Καλεί το `BookPickerService.pickRandomBook(...)`, μαρκάρει αυτόματα το επιλεγμένο βιβλίο ως `isPickedOrRead = true`, αποθηκεύει στο repository και επιστρέφει τον νικητή.
   - **Ρυθμίσεις:** `pickerMode` (`setPickerMode`) και `hapticsEnabled` (`setHapticsEnabled`).

### Επόμενο Βήμα
- **Βήμα 5:** Υλοποίηση του Strategy Pattern για το animation επιλογής (`PickerStage` & `ShufflePickerStage`) στον φάκελο `lib/widgets/pickers/`.

---

## Βήμα 5: Picker Animations (Strategy Pattern)

Δημιουργήσαμε το αρθρωτό σύστημα animations στον φάκελο `lib/widgets/pickers/`:

1. **`lib/widgets/pickers/picker_stage.dart` (`PickerStage`):**
   - Λειτουργεί ως κοινή είσοδος (dispatcher) για όλα τα `PickerMode`.
   - Δέχεται το `mode`, τον `winner` (που έχει ήδη επιλεγεί από το `BookPickerService`), τα `candidateBooks` και το `hapticsEnabled`.
   - Η `HomeScreen` δεν γνωρίζει λεπτομέρειες για το animation — απλώς εμφανίζει το `PickerStage`.

2. **`lib/widgets/pickers/shuffle_picker_stage.dart` (`ShufflePickerStage`):**
   - Το απλό v1 animation: εναλλάσσει γρήγορα τίτλους από τα υποψήφια βιβλία για ~1.2 δευτερόλεπτα και αποκαλύπτει τον νικητή με `AnimatedScale`, δείχνοντας τίτλο, συγγραφέα και tags (με προαιρετικό `HapticFeedback`).

### Επόμενο Βήμα
- **Βήμα 6:** Υλοποίηση των οθονών (`MainShell`, `HomeScreen`, `CollectionScreen`, `SettingsScreen`, `AddBookDialog`, `TagFilterBar`) και σύνδεση στο `main.dart` ώστε να τρέξει η εφαρμογή.

---

## Βήμα 6: Οθόνες, UI Widgets & `main.dart` (v1 MVP)

Ολοκληρώσαμε το UI layer και συνδέσαμε όλη την εφαρμογή:

1. **`lib/widgets/tag_filter_bar.dart` (`TagFilterBar`):**
   - Οριζόντια μπάρα με `FilterChip`s για προαιρετικό φιλτράρισμα στην Home Screen (και κουμπί `Clear`).

2. **`lib/widgets/add_book_dialog.dart` (`AddBookDialog`):**
   - Φόρμα προσθήκης/επεξεργασίας βιβλίου με υποχρεωτικό Τίτλο, προαιρετικό Συγγραφέα και επιλογή `BookTag`s.

3. **`lib/screens/home_screen.dart` (`HomeScreen`):**
   - Κεντραρισμένο μήνυμα `"What are we reading today?"`.
   - Δυναμικό κουμπί: `"I am empty"` (disabled), `"All read"` (disabled), `"Find out"` (ενεργό).
   - Εμφάνιση του `PickerStage` με το αποτέλεσμα της επιλογής.

4. **`lib/screens/collection_screen.dart` (`CollectionScreen`):**
   - Λίστα όλων των βιβλίων, άμεσο toggle για `isPickedOrRead`, επεξεργασία/διαγραφή και FAB για προσθήκη.

5. **`lib/screens/settings_screen.dart` (`SettingsScreen`):**
   - Επιλογή `PickerMode`, toggle για `Haptics & Sound` και κουμπί `Reset all books` με επιβεβαίωση.

6. **`lib/screens/main_shell.dart` & `lib/main.dart`:**
   - `AppBar` με κουμπί Settings, `NavigationBar` (Home / Collection) και `ChangeNotifierProvider` για το `BookProvider`.

---

## Βήμα 7: Ενημέρωση Χρωματικής Παλέτας (Theme & Color Palette)

Ανανεώσαμε το `ThemeData` στο `lib/main.dart` ώστε η εφαρμογή να ακολουθεί τη ζεστή, minimal χρωματική παλέτα:
- **Background (`scaffoldBackgroundColor` / `surface`):** Ζεστό κρεμ (`#FAF4E8`).
- **Primary (`#61162B`):** Βαθύ μπορντό για το κεντρικό κουμπί `"Find out"`, τους τίτλους και το AppBar.
- **Secondary / Navigation Selected (`#C85A32`):** Ζεστό τερακότα για το ενεργό tab στο `NavigationBar` (με indicator `#EFE0D4` και background `#F4ECE0`).
- **Chips & Cards:** Απαλό περίγραμμα (`#D4B59E`) και ζεστό χρυσό/μπεζ (`#F2D8B3`) για επιλεγμένα φίλτρα.

---

## Βήμα 8: Book Flip Animation (Αντικατάσταση Shuffle Picker)

Αντικαταστήσαμε το παλιό `ShufflePickerStage` με το νέο, αποκλειστικό animation **`BookFlipPickerStage`** (`lib/widgets/pickers/book_flip_picker_stage.dart`):
- **Μινιμαλιστικό βιβλίο:** Εξώφυλλο στο primary μπορντό (`#61162B`) με ράχη και σελίδες στο κρεμ (`#FAF4E8`).
- **3D Ξεφύλλισμα με επιβράδυνση:** Χρησιμοποιεί `AnimationController` (2.8s) και `Curves.easeOutCubic`, ώστε οι σελίδες να γυρίζουν γρήγορα στην αρχή (με `Matrix4.rotationY`) και να επιβραδύνουν σταδιακά μέχρι να σταματήσουν στη σελίδα του νικητή.
- **Haptics:** Διακριτικό `selectionClick()` σε κάθε γύρισμα σελίδας και `mediumImpact()` στην τελική αποκάλυψη.
- **Απλοποίηση Ρυθμίσεων:** Αφαιρέθηκε η επιλογή Picker Mode από το `SettingsScreen`, αφού το `Book Flip` είναι πλέον ο μοναδικός τρόπος επιλογής.
