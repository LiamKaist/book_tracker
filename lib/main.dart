import 'package:flutter/material.dart';
import 'database/database.dart';
import 'screens/library_screen.dart';
import 'services/book_format_handler.dart';
import 'services/pdf_format_handler.dart';

// Single global database instance shared across the whole app.
final db = AppDatabase();

void main() {
  // Register all supported format handlers.
  // To add EPUB later: formatHandlers['epub'] = EpubFormatHandler();
  formatHandlers['pdf'] = PdfFormatHandler();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Book Tracker',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const LibraryScreen(),
    );
  }
}
