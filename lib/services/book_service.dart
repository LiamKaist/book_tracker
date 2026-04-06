import 'dart:io';
import 'package:drift/drift.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import '../database/database.dart';
import '../models/toc_entry.dart';
import '../main.dart';

class BookService {
  // Imports a book: copies the file to app storage, saves book + chapters to DB.
  // Returns the new book's database ID.
  Future<int> importBook({
    required String sourcePath,
    required String title,
    required String? author,
    required List<TocEntry> chapters,
    required int totalPages,
  }) async {
    // Copy the PDF into the app's own documents directory.
    // This is important because the original file (e.g. in Downloads) could be
    // moved or deleted by the user — we want our own stable copy.
    final destPath = await _copyToAppStorage(sourcePath);

    // Insert the book row and get its auto-generated ID
    final bookId = await db.into(db.books).insert(
      BooksCompanion.insert(
        title: title,
        author: Value(author),
        filePath: destPath,
        totalPages: Value(totalPages),
        importedAt: DateTime.now().toIso8601String(),
      ),
    );

    // Save the chapter tree
    await _saveChapters(bookId, chapters);

    return bookId;
  }

  // Checks whether a file path is already in the library (prevents duplicates)
  Future<bool> bookExists(String filePath) async {
    final rows = await (db.select(db.books)
          ..where((b) => b.filePath.equals(filePath)))
        .get();
    return rows.isNotEmpty;
  }

  // Updates the last-opened timestamp and resume page for a book
  Future<void> updateReadingProgress(int bookId, int lastPage) async {
    await (db.update(db.books)..where((b) => b.id.equals(bookId))).write(
      BooksCompanion(
        lastPage: Value(lastPage),
        lastOpenedAt: Value(DateTime.now().toIso8601String()),
      ),
    );
  }

  // ── Private helpers ──────────────────────────────────────────────────────

  Future<String> _copyToAppStorage(String sourcePath) async {
    final docsDir = await getApplicationDocumentsDirectory();
    final booksDir = Directory(p.join(docsDir.path, 'books'));
    await booksDir.create(recursive: true);

    // Use a timestamp prefix to avoid filename collisions
    final fileName = p.basename(sourcePath);
    final destPath = p.join(booksDir.path, '${DateTime.now().millisecondsSinceEpoch}_$fileName');

    await File(sourcePath).copy(destPath);
    return destPath;
  }

  Future<void> _saveChapters(int bookId, List<TocEntry> entries) async {
    // Convert flat list (with depth) → tree (with parent_id).
    //
    // Algorithm: keep a map of depth → last inserted chapter ID.
    // When we insert a chapter at depth N, its parent is the last ID at depth N-1.
    //
    // Example for: 1(d0), 1.1(d1), 1.2(d1), 2(d0), 2.1(d1)
    //   depth 0 → id 1  → parent null
    //   depth 1 → id 2  → parent 1
    //   depth 1 → id 3  → parent 1  (still uses last d0 = 1)
    //   depth 0 → id 4  → parent null
    //   depth 1 → id 5  → parent 4  (now uses last d0 = 4)
    final parentAtDepth = <int, int>{};

    for (int i = 0; i < entries.length; i++) {
      final entry = entries[i];
      final parentId = entry.depth > 0 ? parentAtDepth[entry.depth - 1] : null;

      final chapterId = await db.into(db.chapters).insert(
        ChaptersCompanion.insert(
          bookId: bookId,
          parentId: Value(parentId),
          number: entry.number,
          title: entry.title,
          pageNumber: Value(entry.pageNumber),
          orderIndex: i,
        ),
      );

      parentAtDepth[entry.depth] = chapterId;
    }
  }
}
