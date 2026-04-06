import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../database/database.dart';
import '../main.dart';
import '../services/book_format_handler.dart';
import 'book_screen.dart';
import 'toc_confirm_screen.dart';

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  // ── Import flow ────────────────────────────────────────────────────────────
  // Extracted here so both the FAB and the empty-state button can call it.

  Future<void> _importPdf(BuildContext context) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );

    if (result == null || result.files.single.path == null) return;
    final filePath = result.files.single.path!;

    if (!context.mounted) return;

    // Show a loading dialog while OCR / outline extraction runs.
    // We use a dialog instead of a loading flag because LibraryScreen
    // is a StatelessWidget — no setState needed.
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AlertDialog(
        content: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 16),
            Text('Extracting table of contents…'),
          ],
        ),
      ),
    );

    try {
      final handler = formatHandlers['pdf']!;
      final extraction = await handler.extractTableOfContents(filePath);

      if (!context.mounted) return;
      Navigator.pop(context); // Close loading dialog

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => TocConfirmScreen(
            filePath: filePath,
            initialEntries: extraction.entries,
            totalPages: extraction.totalPages,
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      Navigator.pop(context); // Close loading dialog
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Import failed: $e')),
      );
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Library')),
      // StreamBuilder listens to the books table in real time.
      // Whenever a book is added or deleted, the UI rebuilds automatically.
      body: StreamBuilder<List<Book>>(
        stream: db.select(db.books).watch(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final books = snapshot.data ?? [];

          if (books.isEmpty) {
            return _EmptyLibrary(onImport: () => _importPdf(context));
          }

          return ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: books.length,
            itemBuilder: (context, i) => _BookCard(
              book: books[i],
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => BookScreen(book: books[i])),
              ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _importPdf(context),
        icon: const Icon(Icons.upload_file),
        label: const Text('Import PDF'),
      ),
    );
  }
}

// ── Widgets ────────────────────────────────────────────────────────────────────

class _EmptyLibrary extends StatelessWidget {
  final VoidCallback onImport;
  const _EmptyLibrary({required this.onImport});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.menu_book, size: 64, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Text(
            'No books yet',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'Import a PDF to get started',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: Colors.grey),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: onImport,
            icon: const Icon(Icons.upload_file),
            label: const Text('Import PDF'),
          ),
        ],
      ),
    );
  }
}

class _BookCard extends StatelessWidget {
  final Book book;
  final VoidCallback onTap;
  const _BookCard({required this.book, required this.onTap});

  @override
  Widget build(BuildContext context) {
    // Show reading progress as "page X of Y" if we have both values
    final hasProgress = book.lastPage > 0 && (book.totalPages ?? 0) > 0;
    final progressText = hasProgress
        ? 'Page ${book.lastPage} of ${book.totalPages}'
        : book.totalPages != null
            ? '${book.totalPages} pages'
            : '';

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: const Icon(Icons.picture_as_pdf, size: 36),
        title: Text(
          book.title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (book.author != null)
              Text(book.author!, style: const TextStyle(fontSize: 13)),
            if (progressText.isNotEmpty)
              Text(
                progressText,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: Colors.grey),
              ),
          ],
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
