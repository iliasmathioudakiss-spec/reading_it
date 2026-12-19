import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/book.dart';

/// 3D ανοιχτό βιβλίο με ρεαλιστικό λύγισμα σελίδων (curved-strip mesh).
///
/// Κάθε σελίδα σχεδιάζεται ως πλέγμα κάθετων λωρίδων που κάμπτονται
/// δυναμικά σε 3D χώρο με προοπτική (όπως το CSS page-turn effect),
/// γυρίζοντας από **δεξιά προς αριστερά** πάνω από τη ράχη.
///
/// - Στην αρχή φεύγουν γρήγορα (2–3 σελίδες ταυτόχρονα στον αέρα).
/// - Σταδιακά επιβραδύνουν μέχρι η τελευταία σελίδα να «κάτσει» απαλά
///   αποκαλύπτοντας το τελικό spread του νικητή.
/// - Κάθε σελίδα προ-σχεδιάζεται σε `ui.Image` ώστε οι τίτλοι των βιβλίων
///   να λυγίζουν φυσικά μαζί με το χαρτί.
class BookFlipPickerStage extends StatefulWidget {
  const BookFlipPickerStage({
    super.key,
    required this.winner,
    required this.candidateBooks,
    this.hapticsEnabled = true,
    this.soundEnabled = true,
    this.animationSpeed = 1.0,
    this.onCompleted,
  });

  final Book winner;
  final List<Book> candidateBooks;
  final bool hapticsEnabled;
  final bool soundEnabled;
  final double animationSpeed;
  final VoidCallback? onCompleted;

  @override
  State<BookFlipPickerStage> createState() => _BookFlipPickerStageState();
}

class _BookFlipPickerStageState extends State<BookFlipPickerStage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<Book> _flipSequence;
  late final List<_SheetSchedule> _schedules;

  final List<ui.Image> _ownedImages = [];
  ui.Image? _leftEndpaperImage;
  ui.Image? _winnerLeftImage;
  ui.Image? _winnerRightImage;
  List<ui.Image> _sheetFrontImages = const [];
  List<ui.Image> _sheetBackImages = const [];

  bool _imagesReady = false;
  int _lastStartedSheet = -1;

  static const int _smallPoolThreshold = 15;
  static const int _targetFlipCount = 8;
  static const int _smallPoolFlipCount = 14;
  static const double _pageImgW = 420;
  static const double _pageImgH = 540;

  @override
  void initState() {
    super.initState();
    _flipSequence = _buildFlipSequence();
    _schedules = _buildSchedules(_flipSequence.length);

    final isSmallPool = widget.candidateBooks.length < _smallPoolThreshold;
    _controller = AnimationController(
      vsync: this,
      duration: Duration(
        milliseconds: ((isSmallPool ? 4200 : 2800) / widget.animationSpeed)
            .round(),
      ),
    );

    _controller.addListener(_onTick);
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        if (widget.hapticsEnabled) {
          HapticFeedback.mediumImpact();
        }
        widget.onCompleted?.call();
      }
    });

    _preparePageImages();
    _controller.forward();
  }

  /// Φτιάχνει την ακολουθία των βιβλίων που θα εμφανιστούν στις σελίδες
  /// καθώς γυρίζουν από δεξιά προς αριστερά.
  List<Book> _buildFlipSequence() {
    // Keep the selected book hidden until the final spread when alternatives
    // exist. Small pools cycle through candidates without adjacent duplicates;
    // if there is only one book, its title fills the repeated pages.
    final pool = widget.candidateBooks
        .where((book) => book.id != widget.winner.id)
        .toList()
      ..shuffle();
    if (pool.isEmpty) pool.add(widget.winner);

    final isSmallPool = widget.candidateBooks.length < _smallPoolThreshold;
    final targetCount = isSmallPool ? _smallPoolFlipCount : _targetFlipCount;
    final random = Random();
    final sequence = <Book>[];

    while (sequence.length < targetCount) {
      final previousId = sequence.isEmpty ? null : sequence.last.id;
      final nextPool = pool.where((book) => book.id != previousId).toList();
      final choices = nextPool.isEmpty ? pool : nextPool;
      sequence.add(choices[random.nextInt(choices.length)]);
    }

    return sequence;
  }

  /// Οι πρώτες σελίδες ξεκινούν με μικρά διαστήματα και γυρίζουν γρήγορα.
  /// Στη συνέχεια μεγαλώνουν τόσο τα διαστήματα όσο και ο χρόνος γυρίσματος,
  /// ώστε ο ρυθμός να επιβραδύνει σαν τροχός που καταλήγει σε μία επιλογή.
  List<_SheetSchedule> _buildSchedules(int count) {
    if (count <= 1) {
      return const [_SheetSchedule(start: 0.05, duration: 0.90)];
    }

    return List.generate(count, (i) {
      final frac = i / (count - 1);
      final start = 0.015 + 0.65 * pow(frac, 1.8).toDouble();
      final duration = 0.09 + 0.22 * frac;
      return _SheetSchedule(start: start, duration: duration);
    });
  }

  void _preparePageImages() {
    if (_imagesReady) return;

    final isSingle = widget.candidateBooks.length <= 1;

    _leftEndpaperImage = _trackImage(
      _BookPageImageRenderer.renderEndpaper(
        width: _pageImgW,
        height: _pageImgH,
      ),
    );
    _winnerLeftImage = _trackImage(
      _BookPageImageRenderer.renderWinnerLeft(
        book: widget.winner,
        width: _pageImgW,
        height: _pageImgH,
      ),
    );
    _winnerRightImage = _trackImage(
      _BookPageImageRenderer.renderWinnerRight(
        book: widget.winner,
        width: _pageImgW,
        height: _pageImgH,
      ),
    );

    final fronts = <ui.Image>[];
    final backs = <ui.Image>[];
    final lastIndex = _flipSequence.length - 1;

    for (int i = 0; i < _flipSequence.length; i++) {
      final book = _flipSequence[i];
      if (isSingle && i == 0) {
        fronts.add(
          _trackImage(
            _BookPageImageRenderer.renderCoverIntro(
              width: _pageImgW,
              height: _pageImgH,
            ),
          ),
        );
      } else {
        fronts.add(
          _trackImage(
            _BookPageImageRenderer.renderCandidateFront(
              book: book,
              pageNumber: (i + 1) * 2 - 1,
              width: _pageImgW,
              height: _pageImgH,
            ),
          ),
        );
      }

      if (i == lastIndex) {
        // Η πίσω όψη της τελευταίας σελίδας γίνεται η αριστερή σελίδα του νικητή.
        backs.add(_winnerLeftImage!);
      } else {
        backs.add(
          _trackImage(
            _BookPageImageRenderer.renderCandidateBack(
              book: book,
              pageNumber: (i + 1) * 2,
              width: _pageImgW,
              height: _pageImgH,
            ),
          ),
        );
      }
    }

    _sheetFrontImages = fronts;
    _sheetBackImages = backs;
    _imagesReady = true;
  }

  ui.Image _trackImage(ui.Image image) {
    _ownedImages.add(image);
    return image;
  }

  void _onTick() {
    final t = _controller.value;
    for (int i = 0; i < _schedules.length; i++) {
      if (t >= _schedules[i].start && i > _lastStartedSheet) {
        _lastStartedSheet = i;
        if (widget.hapticsEnabled) {
          HapticFeedback.selectionClick();
        }
        if (widget.soundEnabled) {
          unawaited(SystemSound.play(SystemSoundType.click));
        }
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    for (final img in _ownedImages) {
      img.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_imagesReady) {
      return const SizedBox(height: 250);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 340.0;
        final stageW = min(maxW, 380.0);
        final stageH = stageW * 0.78;

        return SizedBox(
          width: stageW,
          height: stageH,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = _controller.value;
              final progresses = _schedules
                  .map((s) => s.progressAt(t))
                  .toList(growable: false);

              return CustomPaint(
                size: Size(stageW, stageH),
                painter: _CurvedBookPainter(
                  leftEndpaper: _leftEndpaperImage!,
                  winnerRight: _winnerRightImage!,
                  sheetFronts: _sheetFrontImages,
                  sheetBacks: _sheetBackImages,
                  sheetProgresses: progresses,
                  pageImgW: _pageImgW,
                  pageImgH: _pageImgH,
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _SheetSchedule {
  const _SheetSchedule({required this.start, required this.duration});

  final double start;
  final double duration;

  double progressAt(double t) {
    if (t <= start) return 0.0;
    if (t >= start + duration) return 1.0;
    return (t - start) / duration;
  }
}

/// Υπολογίζει και σχεδιάζει σε 3D προοπτική το ανοιχτό βιβλίο, τις στοίβες
/// σελίδων, τις σκιές και τις καμπύλες σελίδες που λυγίζουν στον αέρα.
class _CurvedBookPainter extends CustomPainter {
  _CurvedBookPainter({
    required this.leftEndpaper,
    required this.winnerRight,
    required this.sheetFronts,
    required this.sheetBacks,
    required this.sheetProgresses,
    required this.pageImgW,
    required this.pageImgH,
  });

  final ui.Image leftEndpaper;
  final ui.Image winnerRight;
  final List<ui.Image> sheetFronts;
  final List<ui.Image> sheetBacks;
  final List<double> sheetProgresses;
  final double pageImgW;
  final double pageImgH;

  // Ανάλυση καμπύλης σελίδας: 26 λωρίδες οριζόντια × 4 κάθετες ζώνες
  // για λείο λύγισμα και προοπτική χωρίς ορατές γωνίες.
  static const int _cols = 26;
  static const int _rows = 4;

  // Χρώματα από την παλέτα της εφαρμογής
  static const Color _coverColor = Color(0xFF61162B);
  static const Color _coverDark = Color(0xFF420D1C);
  static const Color _stackLight = Color(0xFFF3E9DA);
  static const Color _stackMid = Color(0xFFE3D3BF);
  static const Color _stackEdge = Color(0xFFD4B59E);

  // Γωνία κλίσης βιβλίου & κάμερα (χαμηλή 3/4 όψη ~46° όπως στο βίντεο πρότυπο)
  static const double _cosTilt = 0.6967067093; // cos(0.80 rad)
  static const double _sinTilt = 0.7173560909; // sin(0.80 rad)

  @override
  void paint(Canvas canvas, Size size) {
    final pageW = size.width * 0.425;
    final pageH = pageW * (pageImgH / pageImgW) * 0.96;
    final cameraD = pageW * 3.15;
    final centerX = size.width * 0.5;
    final centerY = size.height * 0.60;

    final totalSheets = sheetProgresses.length;
    double landedCount = 0;
    for (final p in sheetProgresses) {
      landedCount += p;
    }
    final landedFraction = totalSheets == 0 ? 0.0 : landedCount / totalSheets;

    final maxStackH = pageW * 0.068;
    final leftStackH = maxStackH * (0.28 + 0.72 * landedFraction);
    final rightStackH = maxStackH * (0.28 + 0.72 * (1.0 - landedFraction));

    // Υπολογισμός των δύο στατικών βάσεων (αριστερής & δεξιάς) ώστε οι στοίβες
    // να κουμπώνουν ακριβώς κάτω από τις καμπύλες σελίδων χωρίς κενά.
    final leftMesh = _computeSheetMesh(
      progress: 1.0,
      pageW: pageW,
      pageH: pageH,
      baseLift: leftStackH,
      centerX: centerX,
      centerY: centerY,
      cameraD: cameraD,
    );
    final rightMesh = _computeSheetMesh(
      progress: 0.0,
      pageW: pageW,
      pageH: pageH,
      baseLift: rightStackH,
      centerX: centerX,
      centerY: centerY,
      cameraD: cameraD,
    );

    // 1. Απαλή σκιά κάτω από το βιβλίο
    _drawDropShadow(canvas, pageW, pageH, centerX, centerY, cameraD);

    // 2. Μπορντό σκληρό εξώφυλλο και ράχη
    _drawHardcoverBase(canvas, pageW, pageH, centerX, centerY, cameraD);

    // 3. Στοίβες σελίδων ευθυγραμμισμένες με τις καμπύλες βάσης
    _drawPageStacks(
      canvas,
      pageW,
      pageH,
      leftMesh,
      rightMesh,
      leftStackH,
      rightStackH,
      centerX,
      centerY,
      cameraD,
    );

    // 4. Εύρεση στατικών (resting) σελίδων και ενεργών (turning) σελίδων
    int topLandedIndex = -1;
    int topUnflippedIndex = -1;
    final activeIndices = <int>[];

    for (int i = 0; i < totalSheets; i++) {
      final p = sheetProgresses[i];
      if (p >= 1.0) {
        topLandedIndex = i;
      } else if (p <= 0.0) {
        if (topUnflippedIndex == -1) topUnflippedIndex = i;
      } else {
        activeIndices.add(i);
      }
    }

    // Αριστερή βάση (η πιο πρόσφατη σελίδα που έπεσε, ή το endpaper)
    final leftBaseImg = topLandedIndex >= 0
        ? sheetBacks[topLandedIndex]
        : leftEndpaper;
    _drawSheetHalf(
      canvas: canvas,
      mesh: leftMesh,
      frontImage: leftBaseImg,
      backImage: leftBaseImg,
      drawRightHalf: false,
      drawLeftHalf: true,
    );

    // Δεξιά βάση (η πάνω σελίδα που δεν έχει ξεκινήσει ακόμα, ή ο νικητής)
    final rightBaseImg = topUnflippedIndex >= 0
        ? sheetFronts[topUnflippedIndex]
        : winnerRight;
    _drawSheetHalf(
      canvas: canvas,
      mesh: rightMesh,
      frontImage: rightBaseImg,
      backImage: rightBaseImg,
      drawRightHalf: true,
      drawLeftHalf: false,
    );

    // 5. Σκιά από την πιο χαμηλή σελίδα που βρίσκεται στον αέρα πάνω στη δεξιά/αριστερή βάση
    if (activeIndices.isNotEmpty) {
      final leadProgress = sheetProgresses[activeIndices.last];
      _drawCastGutterShadow(
        canvas,
        pageW,
        pageH,
        leftStackH,
        rightStackH,
        leadProgress,
        centerX,
        centerY,
        cameraD,
      );
    }

    // 6. Ενεργές σελίδες που λυγίζουν στον αέρα (ακριβές Z-order ανά πλευρά ράχης!)
    final activeMeshes = <_IndexedMesh>[];
    for (final idx in activeIndices) {
      final p = sheetProgresses[idx];
      final lift = rightStackH * (1.0 - p) + leftStackH * p + 0.6;
      final mesh = _computeSheetMesh(
        progress: p,
        pageW: pageW,
        pageH: pageH,
        baseLift: lift,
        centerX: centerX,
        centerY: centerY,
        cameraD: cameraD,
      );
      activeMeshes.add(_IndexedMesh(index: idx, mesh: mesh));
    }

    // Δεξί μισό (x >= 0): σχεδιάζουμε από μεγαλύτερο index -> μικρότερο
    // ώστε η σελίδα που ήταν πιο πάνω να μένει πάντα μπροστά.
    for (int k = activeMeshes.length - 1; k >= 0; k--) {
      final item = activeMeshes[k];
      _drawSheetHalf(
        canvas: canvas,
        mesh: item.mesh,
        frontImage: sheetFronts[item.index],
        backImage: sheetBacks[item.index],
        drawRightHalf: true,
        drawLeftHalf: false,
      );
    }

    // Αριστερό μισό (x < 0): σχεδιάζουμε από μικρότερο index -> μεγαλύτερο
    // ώστε η νεότερη σελίδα που πέφτει να σκεπάζει την προηγούμενη.
    for (int k = 0; k < activeMeshes.length; k++) {
      final item = activeMeshes[k];
      _drawSheetHalf(
        canvas: canvas,
        mesh: item.mesh,
        frontImage: sheetFronts[item.index],
        backImage: sheetBacks[item.index],
        drawRightHalf: false,
        drawLeftHalf: true,
      );
    }

    // 7. Λεπτή γραμμή ράχης στο κέντρο του βιβλίου για καθαρό διαχωρισμό
    final spineTop = leftMesh.vertices[0][0];
    final spineBot = leftMesh.vertices[_rows][0];
    canvas.drawLine(
      spineTop,
      spineBot,
      Paint()
        ..color = _coverColor.withValues(alpha: 0.28)
        ..strokeWidth = 1.2,
    );
  }

  Offset _project(
    double bx,
    double by,
    double bz,
    double centerX,
    double centerY,
    double cameraD,
  ) {
    final syLocal = by * _cosTilt - bz * _sinTilt;
    final depth = by * _sinTilt + bz * _cosTilt;
    final denom = max(cameraD - depth, cameraD * 0.25);
    final scale = cameraD / denom;
    return Offset(centerX + bx * scale, centerY + syLocal * scale);
  }

  void _drawDropShadow(
    Canvas canvas,
    double pageW,
    double pageH,
    double centerX,
    double centerY,
    double cameraD,
  ) {
    final padX = pageW * 0.08;
    final padY = pageH * 0.06;
    final pTL = _project(-pageW - padX, -pageH * 0.5 - padY, -4, centerX, centerY + 12, cameraD);
    final pTR = _project(pageW + padX, -pageH * 0.5 - padY, -4, centerX, centerY + 12, cameraD);
    final pBR = _project(pageW + padX, pageH * 0.5 + padY, -4, centerX, centerY + 12, cameraD);
    final pBL = _project(-pageW - padX, pageH * 0.5 + padY, -4, centerX, centerY + 12, cameraD);

    final shadowPath = Path()
      ..moveTo(pTL.dx, pTL.dy)
      ..lineTo(pTR.dx, pTR.dy)
      ..lineTo(pBR.dx, pBR.dy)
      ..lineTo(pBL.dx, pBL.dy)
      ..close();

    canvas.drawPath(
      shadowPath,
      Paint()
        ..color = _coverColor.withValues(alpha: 0.16)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
  }

  void _drawHardcoverBase(
    Canvas canvas,
    double pageW,
    double pageH,
    double centerX,
    double centerY,
    double cameraD,
  ) {
    final coverW = pageW * 1.055;
    final coverHalfH = pageH * 0.535;
    final thick = pageW * 0.032;

    // Κάτω πάχος εξωφύλλου (3D χείλος)
    final bL = _project(-coverW, coverHalfH, 0, centerX, centerY, cameraD);
    final bR = _project(coverW, coverHalfH, 0, centerX, centerY, cameraD);
    final bBL = _project(-coverW, coverHalfH, -thick, centerX, centerY, cameraD);
    final bBR = _project(coverW, coverHalfH, -thick, centerX, centerY, cameraD);

    final edgePath = Path()
      ..moveTo(bL.dx, bL.dy)
      ..lineTo(bR.dx, bR.dy)
      ..lineTo(bBR.dx, bBR.dy)
      ..lineTo(bBL.dx, bBL.dy)
      ..close();
    canvas.drawPath(edgePath, Paint()..color = _coverDark);

    // Επάνω επιφάνεια σκληρού εξωφύλλου
    final tL = _project(-coverW, -coverHalfH, 0, centerX, centerY, cameraD);
    final tR = _project(coverW, -coverHalfH, 0, centerX, centerY, cameraD);
    final coverPath = Path()
      ..moveTo(tL.dx, tL.dy)
      ..lineTo(tR.dx, tR.dy)
      ..lineTo(bR.dx, bR.dy)
      ..lineTo(bL.dx, bL.dy)
      ..close();
    canvas.drawPath(coverPath, Paint()..color = _coverColor);

    // Μικρή σκοτεινή γραμμή ράχης στο κέντρο του κάτω χείλους
    final spTopL = _project(-pageW * 0.04, coverHalfH, 0, centerX, centerY, cameraD);
    final spTopR = _project(pageW * 0.04, coverHalfH, 0, centerX, centerY, cameraD);
    final spBotL = _project(-pageW * 0.04, coverHalfH, -thick, centerX, centerY, cameraD);
    final spBotR = _project(pageW * 0.04, coverHalfH, -thick, centerX, centerY, cameraD);
    final spinePath = Path()
      ..moveTo(spTopL.dx, spTopL.dy)
      ..lineTo(spTopR.dx, spTopR.dy)
      ..lineTo(spBotR.dx, spBotR.dy)
      ..lineTo(spBotL.dx, spBotL.dy)
      ..close();
    canvas.drawPath(spinePath, Paint()..color = const Color(0xFF330815));
  }

  void _drawPageStacks(
    Canvas canvas,
    double pageW,
    double pageH,
    _SheetMesh leftMesh,
    _SheetMesh rightMesh,
    double leftStackH,
    double rightStackH,
    double centerX,
    double centerY,
    double cameraD,
  ) {
    final halfH = pageH * 0.5;
    final linePaint = Paint()
      ..color = _stackEdge.withValues(alpha: 0.72)
      ..strokeWidth = 0.85;

    // Αριστερό μπροστινό πάχος στοίβας (ακολουθεί την καμπύλη της σελίδας!)
    final leftFrontPath = Path();
    final lSpineTop = leftMesh.vertices[_rows][0];
    leftFrontPath.moveTo(lSpineTop.dx, lSpineTop.dy);
    for (int c = 1; c <= _cols; c++) {
      final pt = leftMesh.vertices[_rows][c];
      leftFrontPath.lineTo(pt.dx, pt.dy);
    }
    final lBotOut = _project(-pageW, halfH, 0, centerX, centerY, cameraD);
    final lBotIn = _project(0, halfH, 0, centerX, centerY, cameraD);
    leftFrontPath
      ..lineTo(lBotOut.dx, lBotOut.dy)
      ..lineTo(lBotIn.dx, lBotIn.dy)
      ..close();
    canvas.drawPath(leftFrontPath, Paint()..color = _stackMid);

    // Αριστερή πλαϊνή όψη στοίβας
    final lBackTop = leftMesh.vertices[0][_cols];
    final lFrontTop = leftMesh.vertices[_rows][_cols];
    final lBackBot = _project(-pageW, -halfH, 0, centerX, centerY, cameraD);
    canvas.drawPath(
      Path()
        ..moveTo(lBackTop.dx, lBackTop.dy)
        ..lineTo(lFrontTop.dx, lFrontTop.dy)
        ..lineTo(lBotOut.dx, lBotOut.dy)
        ..lineTo(lBackBot.dx, lBackBot.dy)
        ..close(),
      Paint()..color = _stackLight,
    );

    // Δεξί μπροστινό πάχος στοίβας (ακολουθεί την καμπύλη της σελίδας!)
    final rightFrontPath = Path();
    final rSpineTop = rightMesh.vertices[_rows][0];
    rightFrontPath.moveTo(rSpineTop.dx, rSpineTop.dy);
    for (int c = 1; c <= _cols; c++) {
      final pt = rightMesh.vertices[_rows][c];
      rightFrontPath.lineTo(pt.dx, pt.dy);
    }
    final rBotOut = _project(pageW, halfH, 0, centerX, centerY, cameraD);
    final rBotIn = _project(0, halfH, 0, centerX, centerY, cameraD);
    rightFrontPath
      ..lineTo(rBotOut.dx, rBotOut.dy)
      ..lineTo(rBotIn.dx, rBotIn.dy)
      ..close();
    canvas.drawPath(rightFrontPath, Paint()..color = _stackMid);

    // Δεξιά πλαϊνή όψη στοίβας
    final rBackTop = rightMesh.vertices[0][_cols];
    final rFrontTop = rightMesh.vertices[_rows][_cols];
    final rBackBot = _project(pageW, -halfH, 0, centerX, centerY, cameraD);
    canvas.drawPath(
      Path()
        ..moveTo(rFrontTop.dx, rFrontTop.dy)
        ..lineTo(rBackTop.dx, rBackTop.dy)
        ..lineTo(rBackBot.dx, rBackBot.dy)
        ..lineTo(rBotOut.dx, rBotOut.dy)
        ..close(),
      Paint()..color = _stackLight,
    );

    // Λεπτές γραμμές φύλλων στις άκρες
    for (final f in [0.30, 0.58, 0.82]) {
      final lEdgeL = Offset.lerp(lBotOut, lFrontTop, f)!;
      final lEdgeR = Offset.lerp(lBotIn, lSpineTop, f)!;
      canvas.drawLine(lEdgeL, lEdgeR, linePaint);

      final rEdgeL = Offset.lerp(rBotIn, rSpineTop, f)!;
      final rEdgeR = Offset.lerp(rBotOut, rFrontTop, f)!;
      canvas.drawLine(rEdgeL, rEdgeR, linePaint);
    }
  }

  void _drawCastGutterShadow(
    Canvas canvas,
    double pageW,
    double pageH,
    double leftStackH,
    double rightStackH,
    double progress,
    double centerX,
    double centerY,
    double cameraD,
  ) {
    final intensity = sin(pi * progress) * 0.22;
    if (intensity <= 0.01) return;

    final shadowW = pageW * (0.28 + 0.40 * sin(pi * progress));
    final sideSign = progress < 0.5 ? 1.0 : -1.0;
    final stackH = progress < 0.5 ? rightStackH : leftStackH;

    final pTL = _project(0, -pageH * 0.5, stackH + 0.3, centerX, centerY, cameraD);
    final pTR = _project(sideSign * shadowW, -pageH * 0.5, stackH + 0.3, centerX, centerY, cameraD);
    final pBR = _project(sideSign * shadowW, pageH * 0.5, stackH + 0.3, centerX, centerY, cameraD);
    final pBL = _project(0, pageH * 0.5, stackH + 0.3, centerX, centerY, cameraD);

    final shader = ui.Gradient.linear(
      pTL,
      pTR,
      [
        _coverColor.withValues(alpha: intensity),
        _coverColor.withValues(alpha: 0.0),
      ],
    );

    canvas.drawPath(
      Path()
        ..moveTo(pTL.dx, pTL.dy)
        ..lineTo(pTR.dx, pTR.dy)
        ..lineTo(pBR.dx, pBR.dy)
        ..lineTo(pBL.dx, pBL.dy)
        ..close(),
      Paint()..shader = shader,
    );
  }

  /// Υπολογίζει το 3D καμπύλο πλέγμα μιας σελίδας διατηρώντας σταθερό
  /// μήκος τόξου (arc-length), ώστε το χαρτί να λυγίζει φυσικά χωρίς να
  /// «λαστιχάρει».
  _SheetMesh _computeSheetMesh({
    required double progress,
    required double pageW,
    required double pageH,
    required double baseLift,
    required double centerX,
    required double centerY,
    required double cameraD,
  }) {
    final ds = pageW / _cols;
    final vertices = List.generate(
      _rows + 1,
      (_) => List<Offset>.filled(_cols + 1, Offset.zero),
    );
    final worldX = List.generate(
      _rows + 1,
      (_) => List<double>.filled(_cols + 1, 0),
    );
    final stripAngles = List.generate(
      _rows + 1,
      (_) => List<double>.filled(_cols, 0),
    );

    // Ελαφριά διαγώνια καθυστέρηση (ξεφύλλισμα από πάνω-δεξιά γωνία)
    final twistAmount = 0.085 * sin(pi * progress);

    for (int r = 0; r <= _rows; r++) {
      final v = r / _rows;
      final by = (v - 0.5) * pageH;
      final pr = (progress + twistAmount * (0.5 - v)).clamp(0.0, 1.0);

      // Η ράχη (fast) κινείται πρώτη ενώ η ελεύθερη άκρη (slow) ακολουθεί,
      // δημιουργώντας το χαρακτηριστικό οργανικό λύγισμα του χαρτιού.
      final fast = 1.0 - pow(1.0 - pr, 1.65).toDouble();
      final slow = pow(pr, 1.65).toDouble();

      double bx = 0.0;
      double bz = max(1.0, baseLift * 0.14);

      vertices[r][0] = _project(bx, by, bz, centerX, centerY, cameraD);
      worldX[r][0] = bx;

      for (int c = 0; c < _cols; c++) {
        final um = (c + 0.5) / _cols;
        final lagFactor = pow(um, 0.90).toDouble();
        final localPhase = fast * (1.0 - lagFactor) + slow * lagFactor;

        // Φυσική καμπύλη ανοιχτού βιβλίου κοντά στη ράχη (εξαφανίζεται στο mid-flip)
        final archSlope = 0.34 * (exp(-4.5 * um) - 0.21975);
        final restBlend = 1.0 - 2.0 * localPhase;
        final alpha = (pi * localPhase) + restBlend * archSlope;

        stripAngles[r][c] = alpha;
        bx += ds * cos(alpha);
        bz += ds * sin(alpha);

        // Όταν η σελίδα ακουμπάει στη στοίβα, η εξωτερική άκρη κάθεται πάνω στο πάχος της.
        final stackLift = baseLift * 0.82 * ((c + 1) / _cols) * (1.0 - sin(pi * pr));
        final effectiveBz = max(0.8, bz + stackLift);

        vertices[r][c + 1] = _project(bx, by, effectiveBz, centerX, centerY, cameraD);
        worldX[r][c + 1] = bx;
      }
    }

    return _SheetMesh(
      vertices: vertices,
      worldX: worldX,
      stripAngles: stripAngles,
    );
  }

  /// Σχεδιάζει είτε το δεξί είτε το αριστερό μισό (ως προς τη ράχη) ενός πλέγματος,
  /// με αυτόματο back-face culling ώστε η πίσω όψη να διαβάζεται κανονικά
  /// αριστερά-προς-δεξιά.
  void _drawSheetHalf({
    required Canvas canvas,
    required _SheetMesh mesh,
    required ui.Image frontImage,
    required ui.Image backImage,
    required bool drawRightHalf,
    required bool drawLeftHalf,
  }) {
    final frontPos = <Offset>[];
    final frontUv = <Offset>[];
    final frontCol = <Color>[];

    final backPos = <Offset>[];
    final backUv = <Offset>[];
    final backCol = <Color>[];

    for (int c = 0; c < _cols; c++) {
      final u0 = c / _cols;
      final u1 = (c + 1) / _cols;
      final um = (u0 + u1) * 0.5;

      // Διακριτική σκιά κοντά στη ράχη (gutter ambient occlusion)
      final gutterAO = 1.0 - 0.16 * exp(-um * 5.8);

      for (int r = 0; r < _rows; r++) {
        final v0 = r / _rows;
        final v1 = (r + 1) / _rows;

        final p00 = mesh.vertices[r][c];
        final p10 = mesh.vertices[r][c + 1];
        final p11 = mesh.vertices[r + 1][c + 1];
        final p01 = mesh.vertices[r + 1][c];

        final avgX = 0.25 *
            (mesh.worldX[r][c] +
                mesh.worldX[r][c + 1] +
                mesh.worldX[r + 1][c + 1] +
                mesh.worldX[r + 1][c]);
        final isRight = avgX >= 0;
        if (isRight && !drawRightHalf) continue;
        if (!isRight && !drawLeftHalf) continue;

        final cross = (p10.dx - p00.dx) * (p01.dy - p00.dy) -
            (p10.dy - p00.dy) * (p01.dx - p00.dx);
        final alpha = mesh.stripAngles[r][c];

        if (cross >= 0) {
          // Μπροστινή όψη (δεξιά πλευρά όσο σηκώνεται)
          final light = _shadeForNormal(-sin(alpha), cos(alpha), gutterAO);
          final uv00 = Offset(u0 * pageImgW, v0 * pageImgH);
          final uv10 = Offset(u1 * pageImgW, v0 * pageImgH);
          final uv11 = Offset(u1 * pageImgW, v1 * pageImgH);
          final uv01 = Offset(u0 * pageImgW, v1 * pageImgH);

          frontPos.addAll([p00, p10, p11, p00, p11, p01]);
          frontUv.addAll([uv00, uv10, uv11, uv00, uv11, uv01]);
          frontCol.addAll([light, light, light, light, light, light]);
        } else {
          // Πίσω όψη (καθρεφτισμένο u ώστε το κείμενο να διαβάζεται σωστά αριστερά)
          final light = _shadeForNormal(sin(alpha), -cos(alpha), gutterAO);
          final uv00 = Offset((1.0 - u0) * pageImgW, v0 * pageImgH);
          final uv10 = Offset((1.0 - u1) * pageImgW, v0 * pageImgH);
          final uv11 = Offset((1.0 - u1) * pageImgW, v1 * pageImgH);
          final uv01 = Offset((1.0 - u0) * pageImgW, v1 * pageImgH);

          backPos.addAll([p00, p10, p11, p00, p11, p01]);
          backUv.addAll([uv00, uv10, uv11, uv00, uv11, uv01]);
          backCol.addAll([light, light, light, light, light, light]);
        }
      }
    }

    if (frontPos.isNotEmpty) {
      final vertices = ui.Vertices(
        ui.VertexMode.triangles,
        frontPos,
        textureCoordinates: frontUv,
        colors: frontCol,
      );
      final paint = Paint()
        ..shader = ui.ImageShader(
          frontImage,
          ui.TileMode.clamp,
          ui.TileMode.clamp,
          Matrix4.identity().storage,
          filterQuality: FilterQuality.medium,
        )
        ..isAntiAlias = true;
      canvas.drawVertices(vertices, BlendMode.modulate, paint);
    }

    if (backPos.isNotEmpty) {
      final vertices = ui.Vertices(
        ui.VertexMode.triangles,
        backPos,
        textureCoordinates: backUv,
        colors: backCol,
      );
      final paint = Paint()
        ..shader = ui.ImageShader(
          backImage,
          ui.TileMode.clamp,
          ui.TileMode.clamp,
          Matrix4.identity().storage,
          filterQuality: FilterQuality.medium,
        )
        ..isAntiAlias = true;
      canvas.drawVertices(vertices, BlendMode.modulate, paint);
    }
  }

  /// Υπολογίζει απαλή θερμή φωτεινότητα για κάθε λωρίδα ανάλογα με την κλίση της.
  Color _shadeForNormal(double nx, double nz, double gutterAO) {
    // Απαλό φως από πάνω-αριστερά
    final dot = (nx * -0.26 + nz * 0.965).clamp(-1.0, 1.0);
    final brightness = (0.79 + 0.21 * (dot * 0.5 + 0.5)) * gutterAO;
    final clamped = brightness.clamp(0.68, 1.0);

    final r = (255 * clamped).round();
    final g = (251 * clamped).round();
    final b = (245 * clamped).round();
    return Color.fromARGB(255, r, g, b);
  }

  @override
  bool shouldRepaint(covariant _CurvedBookPainter oldDelegate) => true;
}

class _SheetMesh {
  const _SheetMesh({
    required this.vertices,
    required this.worldX,
    required this.stripAngles,
  });

  final List<List<Offset>> vertices;
  final List<List<double>> worldX;
  final List<List<double>> stripAngles;
}

class _IndexedMesh {
  const _IndexedMesh({required this.index, required this.mesh});

  final int index;
  final _SheetMesh mesh;
}

/// Προ-σχεδιάζει κάθε σελίδα σε `ui.Image` στα χρώματα της εφαρμογής
/// (`#FAF4E8`, `#61162B`, `#C85A32`, `#D4B59E`) με κλασική τυπογραφία βιβλίου.
class _BookPageImageRenderer {
  static const Color _paperRight = Color(0xFFFAF4E8);
  static const Color _paperLeft = Color(0xFFF5ECE0);
  static const Color _burgundy = Color(0xFF61162B);
  static const Color _terracotta = Color(0xFFC85A32);
  static const Color _border = Color(0xFFD4B59E);
  static const Color _muted = Color(0xFF5D4D4A);
  static const Color _chipFill = Color(0xFFF2D8B3);

  static ui.Image renderEndpaper({
    required double width,
    required double height,
  }) {
    return _record(width, height, (canvas) {
      _drawPaperBase(canvas, width, height, _paperLeft, isRightPage: false);
      _drawOrnamentLine(canvas, width, height * 0.42);
      _drawCenteredText(
        canvas: canvas,
        pageWidth: width,
        text: 'Reading It',
        centerY: height * 0.49,
        maxWidth: width * 0.72,
        style: const TextStyle(
          fontFamily: 'serif',
          fontSize: 34,
          fontWeight: FontWeight.w700,
          color: _burgundy,
          letterSpacing: 0.6,
        ),
        maxLines: 1,
      );
      _drawCenteredText(
        canvas: canvas,
        pageWidth: width,
        text: 'OPENING YOUR LIBRARY',
        centerY: height * 0.56,
        maxWidth: width * 0.76,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: _terracotta,
          letterSpacing: 2.0,
        ),
        maxLines: 1,
      );
      _drawOrnamentLine(canvas, width, height * 0.62);
    });
  }

  static ui.Image renderCoverIntro({
    required double width,
    required double height,
  }) {
    return _record(width, height, (canvas) {
      _drawPaperBase(canvas, width, height, _paperRight, isRightPage: true);
      _drawOrnamentLine(canvas, width, height * 0.43);
      _drawCenteredText(
        canvas: canvas,
        pageWidth: width,
        text: 'Turning to\nyour next read',
        centerY: height * 0.50,
        maxWidth: width * 0.76,
        style: const TextStyle(
          fontFamily: 'serif',
          fontSize: 30,
          fontWeight: FontWeight.w600,
          color: _burgundy,
          height: 1.25,
        ),
        maxLines: 2,
      );
      _drawOrnamentLine(canvas, width, height * 0.59);
    });
  }

  static ui.Image renderCandidateFront({
    required Book book,
    required int pageNumber,
    required double width,
    required double height,
  }) {
    return _record(width, height, (canvas) {
      _drawPaperBase(canvas, width, height, _paperRight, isRightPage: true);

      // Διακριτικό διακοσμητικό σύμβολο ψηλά
      _drawCenteredText(
        canvas: canvas,
        pageWidth: width,
        text: '✦',
        centerY: height * 0.25,
        maxWidth: width * 0.7,
        style: const TextStyle(
          fontSize: 22,
          color: _terracotta,
        ),
        maxLines: 1,
      );

      _drawOrnamentLine(canvas, width, height * 0.31);

      // Μεγάλος ευανάγνωστος τίτλος βιβλίου (λυγίζει μαζί με τη σελίδα!)
      final titleFontSize = _fitTitleFontSize(book.title);
      _drawCenteredText(
        canvas: canvas,
        pageWidth: width,
        text: book.title,
        centerY: height * 0.49,
        maxWidth: width * 0.76,
        style: TextStyle(
          fontFamily: 'serif',
          fontSize: titleFontSize,
          fontWeight: FontWeight.w700,
          color: _burgundy,
          height: 1.2,
        ),
        maxLines: 4,
      );

      if (book.author != null) {
        _drawCenteredText(
          canvas: canvas,
          pageWidth: width,
          text: book.author!,
          centerY: height * 0.67,
          maxWidth: width * 0.72,
          style: const TextStyle(
            fontFamily: 'serif',
            fontStyle: FontStyle.italic,
            fontSize: 20,
            color: _muted,
          ),
          maxLines: 2,
        );
      }

      _drawOrnamentLine(canvas, width, height * 0.75);
      _drawPageNumber(canvas, '$pageNumber', width, height);
    });
  }

  static ui.Image renderCandidateBack({
    required Book book,
    required int pageNumber,
    required double width,
    required double height,
  }) {
    return _record(width, height, (canvas) {
      _drawPaperBase(canvas, width, height, _paperLeft, isRightPage: false);

      // Απαλή τυπωμένη αισθητική βιβλίου με γραμμές κειμένου
      _drawCenteredText(
        canvas: canvas,
        pageWidth: width,
        text: book.title.toUpperCase(),
        centerY: height * 0.16,
        maxWidth: width * 0.70,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: _muted.withValues(alpha: 0.65),
          letterSpacing: 1.6,
        ),
        maxLines: 1,
      );

      final linePaint = Paint()
        ..color = _border.withValues(alpha: 0.45)
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;

      final left = width * 0.16;
      final right = width * 0.84;
      for (int i = 0; i < 8; i++) {
        final y = height * (0.28 + i * 0.055);
        final lineRight = i == 7 ? left + (right - left) * 0.52 : right;
        canvas.drawLine(Offset(left, y), Offset(lineRight, y), linePaint);
      }

      if (book.tags.isNotEmpty) {
        _drawCenteredText(
          canvas: canvas,
          pageWidth: width,
          text: book.tags.take(2).map((t) => t.label).join('  ·  '),
          centerY: height * 0.76,
          maxWidth: width * 0.72,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: _terracotta.withValues(alpha: 0.82),
          ),
          maxLines: 1,
        );
      }

      _drawPageNumber(canvas, '$pageNumber', width, height);
    });
  }

  static ui.Image renderWinnerLeft({
    required Book book,
    required double width,
    required double height,
  }) {
    return _record(width, height, (canvas) {
      _drawPaperBase(canvas, width, height, _paperLeft, isRightPage: false);

      _drawCenteredText(
        canvas: canvas,
        pageWidth: width,
        text: 'YOUR NEXT READ',
        centerY: height * 0.27,
        maxWidth: width * 0.78,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: _terracotta,
          letterSpacing: 2.2,
        ),
        maxLines: 1,
      );

      _drawOrnamentLine(canvas, width, height * 0.34);

      _drawCenteredText(
        canvas: canvas,
        pageWidth: width,
        text: book.author ?? 'Selected for you',
        centerY: height * 0.48,
        maxWidth: width * 0.76,
        style: TextStyle(
          fontFamily: 'serif',
          fontStyle: book.author != null ? FontStyle.italic : FontStyle.normal,
          fontSize: 28,
          fontWeight: FontWeight.w600,
          color: _burgundy,
        ),
        maxLines: 2,
      );

      if (book.tags.isNotEmpty) {
        _drawTagPills(canvas, book.tags.take(3).map((t) => t.label).toList(), width, height * 0.64);
      }

      _drawOrnamentLine(canvas, width, height * 0.76);
      _drawCenteredText(
        canvas: canvas,
        pageWidth: width,
        text: '✦',
        centerY: height * 0.83,
        maxWidth: width * 0.5,
        style: const TextStyle(fontSize: 22, color: _terracotta),
        maxLines: 1,
      );
    });
  }

  static ui.Image renderWinnerRight({
    required Book book,
    required double width,
    required double height,
  }) {
    return _record(width, height, (canvas) {
      _drawPaperBase(canvas, width, height, _paperRight, isRightPage: true);

      _drawOrnamentLine(canvas, width, height * 0.28);

      final titleFontSize = _fitTitleFontSize(book.title) + 3;
      _drawCenteredText(
        canvas: canvas,
        pageWidth: width,
        text: book.title,
        centerY: height * 0.50,
        maxWidth: width * 0.78,
        style: TextStyle(
          fontFamily: 'serif',
          fontSize: titleFontSize,
          fontWeight: FontWeight.w800,
          color: _burgundy,
          height: 1.18,
        ),
        maxLines: 4,
      );

      _drawOrnamentLine(canvas, width, height * 0.73);
      _drawCenteredText(
        canvas: canvas,
        pageWidth: width,
        text: 'ENJOY THE JOURNEY',
        centerY: height * 0.82,
        maxWidth: width * 0.76,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: _terracotta,
          letterSpacing: 1.8,
        ),
        maxLines: 1,
      );
    });
  }

  static ui.Image _record(
    double width,
    double height,
    void Function(Canvas canvas) draw,
  ) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, width, height));
    draw(canvas);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(width.round(), height.round());
    picture.dispose();
    return image;
  }

  static void _drawPaperBase(
    Canvas canvas,
    double width,
    double height,
    Color baseColor, {
    required bool isRightPage,
  }) {
    // Βασικό χρώμα χαρτιού
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width, height),
      Paint()..color = baseColor,
    );

    // Απαλή σκιά βάθους προς τη ράχη
    final spineGradient = ui.Gradient.linear(
      Offset(isRightPage ? 0 : width, 0),
      Offset(isRightPage ? width * 0.16 : width * 0.84, 0),
      [
        const Color(0xFF4E342E).withValues(alpha: 0.16),
        const Color(0xFF4E342E).withValues(alpha: 0.0),
      ],
    );
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width, height),
      Paint()..shader = spineGradient,
    );

    // Λεπτό εσωτερικό πλαίσιο βιβλίου
    final frameRect = Rect.fromLTWH(18, 18, width - 36, height - 36);
    canvas.drawRect(
      frameRect,
      Paint()
        ..color = _border.withValues(alpha: 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width, height),
      Paint()
        ..color = _border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }

  static void _drawOrnamentLine(Canvas canvas, double width, double y) {
    final paint = Paint()
      ..color = _border
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;

    final cx = width * 0.5;
    canvas.drawLine(Offset(width * 0.22, y), Offset(cx - 14, y), paint);
    canvas.drawLine(Offset(cx + 14, y), Offset(width * 0.78, y), paint);

    // Μικρός ρόμβος στο κέντρο
    final diamond = Path()
      ..moveTo(cx, y - 5)
      ..lineTo(cx + 5, y)
      ..lineTo(cx, y + 5)
      ..lineTo(cx - 5, y)
      ..close();
    canvas.drawPath(diamond, Paint()..color = _terracotta);
  }

  static void _drawTagPills(
    Canvas canvas,
    List<String> labels,
    double width,
    double centerY,
  ) {
    final rowText = labels.join('  ·  ');
    final painter = TextPainter(
      text: TextSpan(
        text: rowText,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: _burgundy,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: 2,
      ellipsis: '…',
    )..layout(maxWidth: width * 0.68);

    final pillRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(width * 0.5, centerY),
        width: min(width * 0.78, painter.width + 32),
        height: painter.height + 16,
      ),
      const Radius.circular(14),
    );

    canvas.drawRRect(pillRect, Paint()..color = _chipFill);
    canvas.drawRRect(
      pillRect,
      Paint()
        ..color = _border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    painter.paint(
      canvas,
      Offset((width - painter.width) * 0.5, centerY - painter.height * 0.5),
    );
  }

  static void _drawCenteredText({
    required Canvas canvas,
    required double pageWidth,
    required String text,
    required double centerY,
    required double maxWidth,
    required TextStyle style,
    required int maxLines,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: maxLines,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);

    painter.paint(
      canvas,
      Offset(
        (pageWidth - painter.width) * 0.5,
        centerY - painter.height * 0.5,
      ),
    );
  }

  static void _drawPageNumber(
    Canvas canvas,
    String text,
    double width,
    double height,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'serif',
          fontSize: 16,
          color: _muted.withValues(alpha: 0.72),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    painter.paint(
      canvas,
      Offset((width - painter.width) * 0.5, height - 52),
    );
  }

  static double _fitTitleFontSize(String title) {
    final len = title.trim().length;
    if (len <= 12) return 44;
    if (len <= 22) return 38;
    if (len <= 34) return 32;
    return 27;
  }
}
