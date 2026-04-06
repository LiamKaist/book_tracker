// Represents one chapter/section extracted from a PDF's table of contents.
// This is a temporary model used during import and the confirmation screen.
// Once the user confirms, these get converted to Chapter rows in the database.
class TocEntry {
  String number;    // e.g. "2.1", "A", "" (empty if book has no chapter numbers)
  String title;     // e.g. "Vectors"
  int? pageNumber;  // Page in the PDF where this chapter starts
  int depth;        // 0 = top-level, 1 = section, 2 = subsection, etc.

  TocEntry({
    required this.number,
    required this.title,
    this.pageNumber,
    required this.depth,
  });

  // Creates a modified copy — used when the user edits an entry on the confirmation screen
  TocEntry copyWith({String? number, String? title, int? pageNumber, int? depth}) {
    return TocEntry(
      number: number ?? this.number,
      title: title ?? this.title,
      pageNumber: pageNumber ?? this.pageNumber,
      depth: depth ?? this.depth,
    );
  }
}
