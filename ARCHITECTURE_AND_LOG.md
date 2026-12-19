# Reading It — Αρχιτεκτονική & Ημερολόγιο Ανάπτυξης

Αυτό το έγγραφο καταγράφει αναλυτικά κάθε βήμα σχεδιασμού και υλοποίησης της εφαρμογής **Reading It** (Mobile Book Picker App σε Flutter & Dart).

---

## Βήμα 1: Σχεδιασμός Δομής & Αρχιτεκτονικής (Project Structure)

Πριν γράψουμε κώδικα για οθόνες ή λογική, ορίζουμε μια καθαρή δομή φακέλων μέσα στο `lib/`. Στόχος είναι ο **διαχωρισμός αρμοδιοτήτων (Separation of Concerns)** ώστε:
- Η λογική επιλογής βιβλίου να μην εξαρτάται από το UI.
- Η αποθήκευση (local storage) να μπορεί να αλλάξει στο μέλλον (π.χ. από `SharedPreferences` σε `SQLite`/`Hive`) χωρίς να πειραχθούν οι οθόνες.
- Τα animations επιλογής (Picker Modes) να είναι αρθρωτά (Strategy Pattern), ώστε να προστίθενται εύκολα νέα.

### Υλοποιημένη Δομή Φακέλων (`lib/`)

```text
lib/
├── main.dart                  # Σημείο εισόδου (entry point), ρύθμιση Providers & Theme
├── models/                    # Μοντέλα δεδομένων & Enums
│   ├── book.dart              # Κλάση Book (id, title, author, tags, isPickedOrRead, κ.λπ.)
│   ├── book_tag.dart          # Προκαθορισμένα tags/κατηγορίες/vibes (enum)
│   └── picker_mode.dart       # Τύπος animation (προς το παρόν Book Flip)
├── repositories/              # Αφαίρεση αποθήκευσης δεδομένων (Data Persistence)
│   ├── book_repository.dart   # Abstract interface (συμβόλαιο) για CRUD & reset
│   └── local_book_repository.dart # Υλοποίηση με SharedPreferences + schemaVersion
├── services/                  # Καθαρή επιχειρηματική λογική (Business Logic)
│   └── book_picker_service.dart # Uniform random επιλογή από φιλτραρισμένη λίστα
├── state/                     # Διαχείριση κατάστασης (State Management με Provider)
│   └── book_provider.dart     # ChangeNotifier που συνδέει UI <-> Repository & Service
├── screens/                   # Κύριες οθόνες της εφαρμογής
│   ├── main_shell.dart        # Κέλυφος με Settings και πλοήγηση Home/Collection
│   ├── home_screen.dart       # Κύρια οθόνη ("What are we reading today?")
│   ├── collection_screen.dart # Συλλογή βιβλίων, προσθήκη, toggle διαβασμένου
│   └── settings_screen.dart   # Ρυθμίσεις (Picker Mode, Reset, Haptics)
└── widgets/                   # Επαναχρησιμοποιήσιμα UI components
    ├── pickers/               # Strategy Pattern widgets για το animation επιλογής
    │   ├── picker_stage.dart  # Επιλογή animation με βάση το PickerMode
    │   └── book_flip_picker_stage.dart # 3D ξεφύλλισμα και αποκάλυψη spread
    ├── add_book_dialog.dart   # Φόρμα προσθήκης/επεξεργασίας βιβλίου
    └── tag_filter_bar.dart    # Διακριτική μπάρα φίλτρων στην Home Screen
```

Τα παρακάτω βήματα καταγράφουν την ιστορική σειρά υλοποίησης. Η πλήρης σημερινή διαδρομή της εφαρμογής και τα τρέχοντα αρχεία περιγράφονται στην ενότητα «Πλήρης διαδρομή εφαρμογής» στο τέλος.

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
   - Η τρέχουσα τιμή είναι `bookFlip`. Δεν υπάρχει επιλογή animation στις Ρυθμίσεις, επειδή αυτός είναι ο μόνος διαθέσιμος τρόπος.

2. **`lib/state/book_provider.dart` (`BookProvider`):**
   - Κληρονομεί από `ChangeNotifier` και δέχεται `BookRepository` και `BookPickerService` (Dependency Injection).
   - **Διαχείριση συλλογής:** `loadBooks()`, `addBook()`, `updateBook()`, `deleteBook()`, `toggleReadStatus()`, `resetAllReadStatus()`.
   - **Φίλτρα:** `toggleFilterTag()`, `clearFilters()` και getter `eligibleBooks`.
   - **Επιλογή βιβλίου (`pickNextBook()`):** Καλεί το `BookPickerService.pickRandomBook(...)`, μαρκάρει αυτόματα το επιλεγμένο βιβλίο ως `isPickedOrRead = true`, αποθηκεύει στο repository και επιστρέφει τον νικητή.
   - **Ρυθμίσεις:** `pickerMode` (`setPickerMode`) και `hapticsEnabled` (`setHapticsEnabled`).

Η αρχική περιγραφή του Βήματος 5 παρακάτω είναι ιστορική· το απλό `ShufflePickerStage` αντικαταστάθηκε στο Βήμα 8.

---

## Βήμα 5: Picker Animations (Strategy Pattern)

Δημιουργήσαμε το αρθρωτό σύστημα animations στον φάκελο `lib/widgets/pickers/`:

1. **`lib/widgets/pickers/picker_stage.dart` (`PickerStage`):**
   - Λειτουργεί ως κοινή είσοδος (dispatcher) για όλα τα `PickerMode`.
   - Δέχεται το `mode`, τον `winner` (που έχει ήδη επιλεγεί από το `BookPickerService`), τα `candidateBooks` και το `hapticsEnabled`.
   - Η `HomeScreen` δεν γνωρίζει λεπτομέρειες για το animation — απλώς εμφανίζει το `PickerStage`.

2. **Αρχικό `ShufflePickerStage` (αντικαταστάθηκε):**
   - Η πρώτη έκδοση εναλλάσσει τίτλους και αποκαλύπτει τον νικητή. Η τρέχουσα υλοποίηση είναι το `BookFlipPickerStage`, που τεκμηριώνεται στο Βήμα 8.

Το UI και η σύνδεση στο `main.dart` υλοποιήθηκαν στο Βήμα 6.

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
- **3D Ξεφύλλισμα με επιβράδυνση:** Χρησιμοποιεί χρονοδιάγραμμα ανά σελίδα. Με λιγότερα από 15 επιλέξιμα βιβλία, ανακυκλώνει τίτλους μέχρι 14 γυρίσματα και διαρκεί 4,2s· από 15 και πάνω εμφανίζει έως οκτώ διαφορετικούς τίτλους σε 2,8s. Σε μικρό pool περιλαμβάνει και τον νικητή, ώστε να εναλλάσσονται όλοι οι τίτλοι. Οι διάρκειες προσαρμόζονται από την ταχύτητα στις Ρυθμίσεις. Το `_CurvedBookPainter` λυγίζει σελίδες ως πλέγμα λωρίδων με προοπτική και αποκαλύπτει το spread του νικητή.
- **Haptics:** Διακριτικό `selectionClick()` σε κάθε γύρισμα σελίδας και `mediumImpact()` στην τελική αποκάλυψη.
- **Απλοποίηση Ρυθμίσεων:** Αφαιρέθηκε η επιλογή Picker Mode από το `SettingsScreen`, αφού το `Book Flip` είναι πλέον ο μοναδικός τρόπος επιλογής.

## Πλήρης διαδρομή εφαρμογής

Η ενότητα αυτή περιγράφει την τρέχουσα υλοποίηση από την εκκίνηση μέχρι την ολοκλήρωση μιας επιλογής βιβλίου. Το βίντεο που δόθηκε λειτουργεί ως οπτική αναφορά, όχι ως πηγή απαιτήσεων για τον κώδικα.

### 1. Εκκίνηση και φόρτωση

1. Το `main()` στο `lib/main.dart` αρχικοποιεί το Flutter και εμφανίζει το `ReadingItApp`.
2. Το `ReadingItApp` δημιουργεί `BookProvider` με `LocalBookRepository` και καλεί `loadBooks()`.
3. Το repository διαβάζει από το `SharedPreferences` το JSON στο κλειδί `reading_it_books_v1`. Η μορφή έχει `schemaVersion` και λίστα `books`.
4. Το `Book.fromJson` ξαναφτιάχνει τα μοντέλα. Άγνωστα tags παραλείπονται, ενώ βιβλίο χωρίς `isPickedOrRead` θεωρείται διαθέσιμο.
5. Το `MainShell` προβάλλει την Αρχική και προσφέρει μετάβαση στη Συλλογή και στις Ρυθμίσεις.

### 2. Αναζήτηση και διαχείριση συλλογής

1. Η Συλλογή χωρίζει τα βιβλία σε καρτέλες `Unread` και `Read`, με πλήθος ανά κατάσταση.
2. Η αναζήτηση ελέγχει τίτλο και συγγραφέα και περιορίζει την τρέχουσα καρτέλα.
3. Το κουμπί `+` ανοίγει το `AddBookDialog`.
4. Ο τίτλος είναι υποχρεωτικός· συγγραφέας και tags είναι προαιρετικά. Η επεξεργασία χρησιμοποιεί το ίδιο dialog.
5. Το `BookProvider` δημιουργεί UUID, καθαρίζει τα κείμενα, ενημερώνει την κατάσταση και αποθηκεύει ολόκληρη τη λίστα μέσω του repository.
6. Από κάθε βιβλίο μπορείς να αλλάξεις τη διαθεσιμότητα, να το επεξεργαστείς ή να το διαγράψεις. Η αλλαγή αποθηκεύεται τοπικά.

### 3. Φίλτρα και επιλογή βιβλίου

1. Η `TagFilterBar` στην Αρχική δείχνει δίπλα σε κάθε υπάρχον tag το πλήθος αδιάβαστων/διαθέσιμων βιβλίων της συλλογής που το έχουν. Τα βιβλία με `isPickedOrRead = true` δεν προσμετρώνται. Πολλά επιλεγμένα tags λειτουργούν ως «οποιοδήποτε από αυτά»· το `Clear` αφαιρεί όλα τα φίλτρα.
2. Το `BookPickerService` αποκλείει βιβλία που είναι ήδη επιλεγμένα/διαβασμένα και εφαρμόζει τα ενεργά tags.
3. Αν δεν υπάρχει κανένα βιβλίο, το κουμπί είναι απενεργοποιημένο ως `I am empty`. Αν δεν υπάρχουν διαθέσιμα βιβλία με τα τρέχοντα φίλτρα, εμφανίζεται `All read`. Διαφορετικά, εμφανίζεται `Find out`.
4. Με το πάτημα του κουμπιού, η `HomeScreen` κρατά στιγμιότυπο των υποψηφίων και ζητά από το `BookProvider` τυχαίο νικητή. Η επιλογή είναι ομοιόμορφη ανάμεσα στα επιλέξιμα βιβλία.
5. Ο provider σημειώνει αμέσως τον νικητή ως `isPickedOrRead = true`, αποθηκεύει τη συλλογή και επιστρέφει το βιβλίο στην οθόνη.
6. Το `Undo last pick` επαναφέρει τον τελευταίο νικητή στα αδιάβαστα και αποθηκεύει την αλλαγή. Είναι διαθέσιμο όσο διατηρείται το αποτέλεσμα στην τρέχουσα οθόνη/εκτέλεση.

### 4. Animation Book Flip

1. Το `PickerStage` προωθεί το αποτέλεσμα στο `BookFlipPickerStage`.
2. Στην αρχή του stage δημιουργούνται οι εικόνες των σελίδων σε ανάλυση 420×540. Με λιγότερα από 15 επιλέξιμα βιβλία η ακολουθία έχει 14 γυρίσματα και επαναλαμβάνει τυχαία όλους τους τίτλους, μαζί με τον νικητή, χωρίς διαδοχικά διπλότυπα όταν υπάρχουν τουλάχιστον δύο βιβλία· με 15 και πάνω δείχνει μέχρι οκτώ διαφορετικούς τίτλους, χωρίς τον νικητή.
3. Το `AnimationController` τρέχει 4,2 δευτερόλεπτα για μικρό pool και 2,8 δευτερόλεπτα από 15 επιλέξιμα βιβλία και πάνω, πριν από τον συντελεστή ταχύτητας. Τα αρχικά γυρίσματα ξεκινούν γρήγορα με μικρά διαστήματα· τα διαστήματα και η διάρκεια κάθε γυρίσματος μεγαλώνουν σταδιακά, ώστε ο ρυθμός να καταλήγει αργά στην τελευταία σελίδα.
4. Ο `_CurvedBookPainter` σχεδιάζει εξώφυλλο, στοίβες, σκιές και σελίδες ως πλέγμα 26×4 λωρίδων με προοπτική και διαφορετική εμπρός/πίσω όψη. Το τελικό spread εμφανίζει τίτλο, συγγραφέα και έως τρία tags του νικητή.
5. Όσο το animation εκτελείται, η κίνηση του βιβλίου δεν αλλάζει το αποτέλεσμα της τυχαίας επιλογής. Η δόνηση και ο ήχος σελίδας έχουν διακόπτες ξεχωριστούς στις Ρυθμίσεις.
6. Η ταχύτητα επιλέγεται ως `Slow`, `Normal` ή `Fast`. Η προτίμηση επηρεάζει τη διάρκεια του επόμενου animation.
7. Το `Undo last pick` αποσύρει το stage με fade/scale και ομαλή προσαρμογή ύψους (280/320ms), ώστε να μη φεύγει απότομα το ενεργό ξεφύλλισμα.
8. Κατά το `dispose`, απελευθερώνεται ο controller και όλες οι εικόνες που δημιούργησε το stage.
9. Μετά το callback ολοκλήρωσης, η `HomeScreen` περιμένει 1,5s και εμφανίζει διακριτικά τον τίτλο του νικητή ανάμεσα στην επικεφαλίδα και το βιβλίο. Έπειτα αρχίζει χρονομέτρηση αδράνειας 5s, η οποία μηδενίζεται όταν χρησιμοποιούνται τα φίλτρα ή ξεκινά νέα επιλογή.
10. Αν περάσουν 5s χωρίς ενέργεια, αποτέλεσμα, τίτλος και βιβλίο αποσύρονται με ομαλή μετάβαση. Η κατάσταση του βιβλίου παραμένει επιλεγμένο/διαβασμένο· η επιστροφή στην αρχική όψη δεν κάνει αναίρεση.

### 5. Επαναφορά και αποθήκευση

- Οι Ρυθμίσεις έχουν ανεξάρτητους διακόπτες δόνησης και ήχου, επιλογή ταχύτητας animation και επαναφορά όλων των βιβλίων σε διαθέσιμα. Η επαναφορά χρειάζεται επιβεβαίωση.
- Βιβλία και κατάσταση επιλεγμένου/διαβασμένου διατηρούνται στο `SharedPreferences`. Τα φίλτρα, οι ρυθμίσεις ανάδρασης/ταχύτητας και η αναίρεση της τελευταίας επιλογής παραμένουν μόνο στη μνήμη της τρέχουσας εκτέλεσης.

### Αρχεία ανά ευθύνη

| Αρχείο | Ρόλος στη διαδρομή |
| --- | --- |
| `lib/main.dart` | Εκκίνηση, provider, theme και αρχική φόρτωση |
| `lib/screens/main_shell.dart` | Κεντρική πλοήγηση |
| `lib/screens/home_screen.dart` | Κατάσταση κουμπιού, φίλτρα, εμφάνιση νικητή και αναίρεση |
| `lib/screens/collection_screen.dart` | Αναζήτηση, καρτέλες, προσθήκη, επεξεργασία, διαγραφή και διαθεσιμότητα |
| `lib/screens/settings_screen.dart` | Δόνηση, ήχος, ταχύτητα animation και επαναφορά |
| `lib/widgets/add_book_dialog.dart` | Φόρμα βιβλίου |
| `lib/widgets/tag_filter_bar.dart` | Φίλτρα tags με πλήθος βιβλίων ανά tag |
| `lib/widgets/pickers/picker_stage.dart` | Επιλογή animation |
| `lib/widgets/pickers/book_flip_picker_stage.dart` | Σχεδίαση και χρονισμός ξεφυλλίσματος |
| `lib/state/book_provider.dart` | Κατάσταση, CRUD, φιλτράρισμα και επιλογή |
| `lib/services/book_picker_service.dart` | Επιλέξιμα βιβλία και ομοιόμορφη τυχαιότητα |
| `lib/repositories/local_book_repository.dart` | Τοπική αποθήκευση JSON |
| `lib/models/book.dart`, `lib/models/book_tag.dart` | Δομή και σειριοποίηση δεδομένων |

### Έλεγχος και σημεία βελτίωσης

- Η τελική επιλογή γίνεται πριν από το animation και δεν επηρεάζεται από τις σελίδες που εμφανίζονται κατά τη διάρκειά του.
- Σε μικρό pool όλοι οι τίτλοι, μαζί με τον νικητή, επαναλαμβάνονται τυχαία. Με δύο ή περισσότερα βιβλία αποφεύγονται διαδοχικά διπλότυπα.
- Η απόδοση των σελίδων γίνεται σε σταθερή ανάλυση 420×540. Σε συσκευές χαμηλότερης ισχύος ή με μεγάλη κλίμακα κειμένου αξίζει έλεγχος του χρόνου προετοιμασίας και της αναγνωσιμότητας.
- Ο ήχος σελίδας χρησιμοποιεί το system click του Flutter· η χροιά εξαρτάται από την πλατφόρμα.
- Οι ρυθμίσεις δόνησης, ήχου και ταχύτητας δεν αποθηκεύονται μετά το κλείσιμο της εφαρμογής.
- Το `test/widget_test.dart` παραμένει το αρχικό smoke test του Flutter και δεν καλύπτει ακόμη τη ροή βιβλίων ή το animation.
