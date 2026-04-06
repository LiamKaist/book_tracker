import '../models/toc_entry.dart';

// Parses raw OCR text into a list of TocEntry using multiple regex patterns.
// Strategy: try all 5 patterns, pick the one that matches the most lines.
class TocParser {
  // The 5 patterns, defined below
  static final _patterns = [
    _TocPattern(
      name: 'A',
      // "2.1  Vectors ............. 15"
      // Groups: (indent)(number)(title)(page)
      regex: RegExp(r'^(\s*)(\d+(?:\.\d+)*\.?)\s{1,10}(.+?)\s*\.{2,}\s*(\d+)\s*$'),
      hasNumber: true,
    ),
    _TocPattern(
      name: 'B',
      // "2.1  Vectors  15"  (no dots, but 2+ spaces before the page number)
      regex: RegExp(r'^(\s*)(\d+(?:\.\d+)*\.?)\s{2,}(.+?)\s{2,}(\d+)\s*$'),
      hasNumber: true,
    ),
    _TocPattern(
      name: 'C',
      // "Chapter 2: Linear Algebra  14"  or  "Chapter 2 Linear Algebra 14"
      regex: RegExp(
        r'^(\s*)(?:[Cc]hapter|[Cc]h\.?)\s+(\d+)[:\s.\-]+(.+?)\s+(\d+)\s*$',
      ),
      hasNumber: true,
    ),
    _TocPattern(
      name: 'D',
      // "Introduction .............. 1"  (title + dots + page, no chapter number)
      // Must start with a letter to avoid matching random dot-separated lines
      regex: RegExp(r'^(\s*)([A-Za-z].+?)\s*\.{2,}\s*(\d+)\s*$'),
      hasNumber: false,
    ),
    _TocPattern(
      name: 'E',
      // "  Vectors  15"  (indented by 2+ spaces, no number)
      // The required indentation prevents matching regular body text
      regex: RegExp(r'^(\s{2,})(.+?)\s{2,}(\d+)\s*$'),
      hasNumber: false,
    ),
  ];

  // Entry point: takes the raw OCR text, returns structured TocEntry list.
  List<TocEntry> parse(String rawText) {
    final lines = rawText
        .split('\n')
        .map((l) => l.trimRight()) // remove trailing spaces, keep leading (for depth)
        .where((l) => l.trim().isNotEmpty)
        .toList();

    if (lines.isEmpty) return [];

    // Score each pattern by how many lines it can match
    _TocPattern? best;
    int bestScore = 0;

    for (final pattern in _patterns) {
      final score = lines.where((l) => pattern.matches(l)).length;
      if (score > bestScore) {
        bestScore = score;
        best = pattern;
      }
    }

    // Require at least 2 matched lines — otherwise it's probably not a real TOC
    if (best == null || bestScore < 2) return [];

    // Extract entries using the winning pattern
    final entries = <TocEntry>[];
    for (final line in lines) {
      final entry = best.extract(line);
      if (entry != null) entries.add(entry);
    }

    return entries;
  }
}

// ─── Internal pattern class ───────────────────────────────────────────────────

class _TocPattern {
  final String name;
  final RegExp regex;
  final bool hasNumber; // does this pattern capture a chapter number?

  const _TocPattern({
    required this.name,
    required this.regex,
    required this.hasNumber,
  });

  bool matches(String line) => regex.hasMatch(line);

  TocEntry? extract(String line) {
    final match = regex.firstMatch(line);
    if (match == null) return null;

    final indent = match.group(1) ?? '';
    String number = '';
    String title = '';
    int? pageNumber;

    if (hasNumber) {
      // Groups: (indent)(number)(title)(page)
      number = match.group(2)?.trim() ?? '';
      title = match.group(3)?.trim() ?? '';
      pageNumber = int.tryParse(match.group(4) ?? '');
    } else {
      // Groups: (indent)(title)(page)
      title = match.group(2)?.trim() ?? '';
      pageNumber = int.tryParse(match.group(3) ?? '');
    }

    if (title.isEmpty) return null;

    // Determine nesting depth:
    // If the chapter has a number, count its dots: "2" → 0, "2.1" → 1, "2.1.3" → 2
    // Otherwise, infer from leading whitespace (every 2 spaces = 1 level deeper)
    int depth;
    if (number.isNotEmpty) {
      final clean = number.endsWith('.') ? number.substring(0, number.length - 1) : number;
      depth = '.'.allMatches(clean).length;
    } else {
      depth = indent.length ~/ 2;
    }

    return TocEntry(
      number: number,
      title: title,
      pageNumber: pageNumber,
      depth: depth,
    );
  }
}
