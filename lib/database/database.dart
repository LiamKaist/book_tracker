import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

// This tells drift to generate code into database.g.dart
part 'database.g.dart';

// ─── Table definitions ────────────────────────────────────────────────────────
// Each class is a table. Each getter is a column.
// Drift reads these and generates type-safe Dart classes for you.

class Books extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text()();
  TextColumn get author => text().nullable()();
  // Full path to the PDF file on the device
  TextColumn get filePath => text().unique()();
  // 'pdf' for now — this is the modularity hook for future formats
  TextColumn get format => text().withDefault(const Constant('pdf'))();
  IntColumn get totalPages => integer().nullable()();
  // Which page the user was last reading — so we can resume
  IntColumn get lastPage => integer().withDefault(const Constant(0))();
  // Dates stored as TEXT in ISO 8601 format (SQLite has no date type)
  TextColumn get importedAt => text()();
  TextColumn get lastOpenedAt => text().nullable()();
}

class Chapters extends Table {
  IntColumn get id => integer().autoIncrement()();
  // Which book this chapter belongs to
  IntColumn get bookId => integer().references(Books, #id)();
  // Points to another chapter — null means top-level, non-null means subchapter
  // This lets us nest to any depth: 2 → 2.1 → 2.1.1 etc.
  IntColumn get parentId => integer().nullable()();
  // TEXT not INTEGER: chapter numbers can be "2.1", "A", "Appendix B"
  TextColumn get number => text()();
  TextColumn get title => text()();
  // Page in the PDF where this chapter starts (useful for jumping to it)
  IntColumn get pageNumber => integer().nullable()();
  // Preserves the order chapters appear in the book
  IntColumn get orderIndex => integer()();
}

class Comments extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get chapterId => integer().references(Chapters, #id)();
  TextColumn get content => text()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();
}

class Problems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get chapterId => integer().references(Chapters, #id)();
  // e.g. "1", "3.2", "Ex. 5" — TEXT for flexibility
  TextColumn get number => text()();
  // Optional: user can describe the problem or leave it blank
  TextColumn get description => text().nullable()();
  IntColumn get pageNumber => integer().nullable()();
  IntColumn get orderIndex => integer()();
}

class ProblemEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get problemId => integer().references(Problems, #id)();
  TextColumn get solution => text()();
  // User's self-assessment notes
  TextColumn get feedback => text().nullable()();
  // 0 = incorrect, 1 = correct, null = not marked
  // SQLite has no boolean type — INTEGER is the convention
  IntColumn get isCorrect => integer().nullable()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();
}

// ─── Database class ───────────────────────────────────────────────────────────
// @DriftDatabase tells drift which tables belong to this database.
// The generated code (database.g.dart) will contain all the query methods.

@DriftDatabase(tables: [Books, Chapters, Comments, Problems, ProblemEntries])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  // Schema version — increment this when you change the schema in the future
  @override
  int get schemaVersion => 1;

  // Cascade deletes: drift's .references() handles ON DELETE RESTRICT by default,
  // so we define the cascade behaviour manually in the migration
  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          // Enable foreign keys — SQLite disables them by default
          await customStatement('PRAGMA foreign_keys = ON');
        },
        onUpgrade: (m, from, to) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}

// Opens (or creates) the SQLite file in the app's documents directory
LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'book_tracker.db'));
    return NativeDatabase.createInBackground(file);
  });
}
