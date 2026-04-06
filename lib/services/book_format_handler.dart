import 'package:flutter/material.dart';
import '../models/toc_entry.dart';

// The result of extracting a TOC from a book file.
// Bundles the chapter list and total page count so we only open the file once.
class TocExtractionResult {
  final List<TocEntry> entries;
  final int totalPages;

  const TocExtractionResult({required this.entries, required this.totalPages});
}

// ─── Abstract interface ───────────────────────────────────────────────────────
//
// Any book format (PDF, EPUB, etc.) must implement these two methods.
// The rest of the app only talks to BookFormatHandler — never to a specific
// format class directly. This is what makes adding new formats easy later.
//
abstract class BookFormatHandler {
  // File extensions this handler can open (e.g. ['pdf'])
  List<String> get supportedExtensions;

  // Extracts the table of contents and page count from the book file
  Future<TocExtractionResult> extractTableOfContents(String filePath);

  // Returns the widget used to display the book content in the reader screen
  Widget buildReader(String filePath, {int initialPage = 0});
}

// ─── Format registry ──────────────────────────────────────────────────────────
//
// Maps file extensions to their handler.
// To add EPUB support later:
//   formatHandlers['epub'] = EpubFormatHandler();
// Nothing else in the app needs to change.
//
final Map<String, BookFormatHandler> formatHandlers = {};
