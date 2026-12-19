import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'repositories/local_book_repository.dart';
import 'screens/main_shell.dart';
import 'state/book_provider.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ReadingItApp());
}

class ReadingItApp extends StatelessWidget {
  const ReadingItApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => BookProvider(
        repository: LocalBookRepository(),
      )..loadBooks(),
      child: MaterialApp(
        title: 'Reading It',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          scaffoldBackgroundColor: const Color(0xFFFAF4E8),
          colorScheme: const ColorScheme(
            brightness: Brightness.light,
            primary: Color(0xFF61162B),
            onPrimary: Colors.white,
            secondary: Color(0xFFC85A32),
            onSecondary: Colors.white,
            surface: Color(0xFFFAF4E8),
            onSurface: Color(0xFF61162B),
            onSurfaceVariant: Color(0xFF5D4D4A),
            outline: Color(0xFFD4B59E),
            error: Color(0xFFB3261E),
            onError: Colors.white,
          ),
          appBarTheme: const AppBarTheme(
            backgroundColor: Color(0xFFFAF4E8),
            foregroundColor: Color(0xFF61162B),
            elevation: 0,
            scrolledUnderElevation: 0,
          ),
          navigationBarTheme: NavigationBarThemeData(
            backgroundColor: const Color(0xFFF4ECE0),
            indicatorColor: const Color(0xFFEFE0D4),
            iconTheme: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) {
                return const IconThemeData(color: Color(0xFFC85A32));
              }
              return const IconThemeData(color: Color(0xFF5D4D4A));
            }),
            labelTextStyle: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) {
                return const TextStyle(
                  color: Color(0xFFC85A32),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                );
              }
              return const TextStyle(
                color: Color(0xFF5D4D4A),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              );
            }),
          ),
          chipTheme: ChipThemeData(
            backgroundColor: const Color(0xFFFAF4E8),
            selectedColor: const Color(0xFFF2D8B3),
            side: const BorderSide(color: Color(0xFFD4B59E)),
            labelStyle: const TextStyle(color: Color(0xFF5D4037)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          cardTheme: CardThemeData(
            color: const Color(0xFFF4ECE0),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFFE6D8C5)),
            ),
          ),
        ),
        home: const MainShell(),
      ),
    );
  }
}
