import 'package:flutter/material.dart';
import 'package:drift/drift.dart' show OrderingTerm;
import '../database/database.dart';
import '../main.dart';
import 'chapter_screen.dart';
import 'reader_screen.dart';

class BookScreen extends StatelessWidget {
  final Book book;
  const BookScreen({super.key, required this.book});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(book.title),
        actions: [
          // "Read" button — opens the PDF reader
          FilledButton.tonal(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => ReaderScreen(book: book)),
            ),
            child: const Text('Read'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: StreamBuilder<List<Chapter>>(
        // Watch all chapters for this book, in the order they were imported
        stream: (db.select(db.chapters)
              ..where((c) => c.bookId.equals(book.id))
              ..orderBy([(c) => OrderingTerm.asc(c.orderIndex)]))
            .watch(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final chapters = snapshot.data ?? [];

          if (chapters.isEmpty) {
            return const Center(
              child: Text('No chapters found for this book.'),
            );
          }

          // Compute each chapter's depth from its parent chain.
          // We stored parentId in the DB but not depth — we derive it here.
          final depths = _computeDepths(chapters);

          return ListView.builder(
            itemCount: chapters.length,
            itemBuilder: (context, i) {
              final chapter = chapters[i];
              final depth = depths[chapter.id] ?? 0;

              return _ChapterRow(
                chapter: chapter,
                depth: depth,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChapterScreen(chapter: chapter),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  // Walks each chapter's parent chain to count how many ancestors it has.
  // "1"     → 0 ancestors → depth 0 (top-level chapter)
  // "1.2"   → 1 ancestor  → depth 1 (section)
  // "1.2.3" → 2 ancestors → depth 2 (subsection)
  Map<int, int> _computeDepths(List<Chapter> chapters) {
    final map = {for (final c in chapters) c.id: c};
    final depths = <int, int>{};

    for (final chapter in chapters) {
      int depth = 0;
      int? parentId = chapter.parentId;
      while (parentId != null) {
        depth++;
        parentId = map[parentId]?.parentId;
      }
      depths[chapter.id] = depth;
    }
    return depths;
  }
}

// ── Chapter row ────────────────────────────────────────────────────────────────

class _ChapterRow extends StatelessWidget {
  final Chapter chapter;
  final int depth;
  final VoidCallback onTap;

  const _ChapterRow({
    required this.chapter,
    required this.depth,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isTopLevel = depth == 0;

    return InkWell(
      onTap: onTap,
      child: Padding(
        // Indent each nesting level by 20px
        padding: EdgeInsets.only(
          left: 16.0 + depth * 20.0,
          right: 16,
          top: isTopLevel ? 10 : 6,
          bottom: isTopLevel ? 10 : 6,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                chapter.number.isEmpty
                    ? chapter.title
                    : '${chapter.number}  ${chapter.title}',
                style: TextStyle(
                  fontSize: isTopLevel ? 15 : 14,
                  fontWeight:
                      isTopLevel ? FontWeight.w600 : FontWeight.normal,
                  color: isTopLevel ? null : Colors.grey.shade700,
                ),
              ),
            ),
            if (chapter.pageNumber != null)
              Text(
                'p.${chapter.pageNumber}',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: Colors.grey),
              ),
          ],
        ),
      ),
    );
  }
}
