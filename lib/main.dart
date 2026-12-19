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
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
          useMaterial3: true,
        ),
        home: const MainShell(),
      ),
    );
  }
}
