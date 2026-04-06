import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import '../models/toc_entry.dart';
import '../services/book_service.dart';

// Shows the extracted TOC before saving to the database.
// The user can edit chapter titles, numbers, page numbers, and delete/add rows.
// This screen is the safety net for when regex extraction isn't perfect.
class TocConfirmScreen extends StatefulWidget {
  final String filePath;
  final List<TocEntry> initialEntries;
  final int totalPages;

  const TocConfirmScreen({
    super.key,
    required this.filePath,
    required this.initialEntries,
    required this.totalPages,
  });

  @override
  State<TocConfirmScreen> createState() => _TocConfirmScreenState();
}

class _TocConfirmScreenState extends State<TocConfirmScreen> {
  late List<TocEntry> _entries;
  late TextEditingController _titleCtrl;
  late TextEditingController _authorCtrl;
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    _entries = List.from(widget.initialEntries);
    // Pre-fill the title with the filename (without extension) as a starting point
    _titleCtrl = TextEditingController(
      text: p.basenameWithoutExtension(widget.filePath),
    );
    _authorCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _authorCtrl.dispose();
    super.dispose();
  }

  // ── Import ────────────────────────────────────────────────────────────────

  Future<void> _import() async {
    if (_titleCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a book title')),
      );
      return;
    }

    setState(() => _importing = true);

    try {
      await BookService().importBook(
        sourcePath: widget.filePath,
        title: _titleCtrl.text.trim(),
        author: _authorCtrl.text.trim().isEmpty ? null : _authorCtrl.text.trim(),
        chapters: _entries,
        totalPages: widget.totalPages,
      );
      // Pop and return true so the calling screen knows the import succeeded
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _importing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import failed: $e')),
        );
      }
    }
  }

  // ── Edit / Add dialogs ────────────────────────────────────────────────────

  void _editEntry(int index) {
    final entry = _entries[index];
    final numberCtrl = TextEditingController(text: entry.number);
    final titleCtrl = TextEditingController(text: entry.title);
    final pageCtrl = TextEditingController(
      text: entry.pageNumber?.toString() ?? '',
    );

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit chapter'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: numberCtrl,
              decoration: const InputDecoration(labelText: 'Number  (e.g. 2.1)'),
            ),
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            TextField(
              controller: pageCtrl,
              decoration: const InputDecoration(labelText: 'Page'),
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                _entries[index] = _entries[index].copyWith(
                  number: numberCtrl.text.trim(),
                  title: titleCtrl.text.trim(),
                  pageNumber: int.tryParse(pageCtrl.text),
                );
              });
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _addEntry() {
    final numberCtrl = TextEditingController();
    final titleCtrl = TextEditingController();
    final pageCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add chapter'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: numberCtrl,
              decoration: const InputDecoration(labelText: 'Number  (e.g. 3.1)'),
            ),
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            TextField(
              controller: pageCtrl,
              decoration: const InputDecoration(labelText: 'Page'),
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              final number = numberCtrl.text.trim();
              // Infer depth from the chapter number (count dots)
              final depth = number.isEmpty
                  ? 0
                  : '.'.allMatches(number).length;
              setState(() {
                _entries.add(TocEntry(
                  number: number,
                  title: titleCtrl.text.trim(),
                  pageNumber: int.tryParse(pageCtrl.text),
                  depth: depth,
                ));
              });
              Navigator.pop(ctx);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Review & Import')),
      // FAB to add a new chapter manually
      floatingActionButton: FloatingActionButton(
        onPressed: _addEntry,
        tooltip: 'Add chapter',
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          // ── Book metadata ──────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              children: [
                TextField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Book title',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _authorCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Author (optional)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),

          // ── Chapter count label ────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '${_entries.length} chapters detected  •  tap to edit  •  swipe to delete',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ),

          // ── Chapter list ───────────────────────────────────────────────
          Expanded(
            child: _entries.isEmpty
                ? const Center(
                    child: Text(
                      'No chapters detected.\nTap + to add them manually.',
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.builder(
                    itemCount: _entries.length,
                    itemBuilder: (ctx, i) {
                      final entry = _entries[i];
                      return Dismissible(
                        // Key must be unique — using index is fine here since
                        // the list is rebuilt on every setState
                        key: ValueKey('$i-${entry.title}'),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          color: Colors.red.shade400,
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 16),
                          child: const Icon(Icons.delete, color: Colors.white),
                        ),
                        onDismissed: (_) {
                          setState(() => _entries.removeAt(i));
                        },
                        child: ListTile(
                          // Indent each level by 20px so the tree structure is visible
                          contentPadding: EdgeInsets.only(
                            left: 16.0 + entry.depth * 20.0,
                            right: 16,
                          ),
                          title: Text(
                            entry.number.isEmpty
                                ? entry.title
                                : '${entry.number}  ${entry.title}',
                            style: TextStyle(
                              fontSize: entry.depth == 0 ? 15 : 14,
                              fontWeight: entry.depth == 0
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                            ),
                          ),
                          trailing: entry.pageNumber != null
                              ? Text(
                                  'p.${entry.pageNumber}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                )
                              : null,
                          onTap: () => _editEntry(i),
                        ),
                      );
                    },
                  ),
          ),

          // ── Bottom buttons ─────────────────────────────────────────────
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _importing ? null : () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _importing ? null : _import,
                      child: _importing
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Import book'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
