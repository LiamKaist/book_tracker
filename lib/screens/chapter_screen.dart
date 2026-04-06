import 'package:flutter/material.dart';
import 'package:drift/drift.dart' show OrderingTerm, Value;
import '../database/database.dart';
import '../main.dart';
import 'problem_screen.dart';

class ChapterScreen extends StatelessWidget {
  final Chapter chapter;
  const ChapterScreen({super.key, required this.chapter});

  String get _title => chapter.number.isEmpty
      ? chapter.title
      : '${chapter.number}  ${chapter.title}';

  @override
  Widget build(BuildContext context) {
    // DefaultTabController manages which tab is active.
    // It sits above the Scaffold so both the TabBar and TabBarView can access it.
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_title, overflow: TextOverflow.ellipsis),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.sticky_note_2_outlined), text: 'Notes'),
              Tab(icon: Icon(Icons.assignment_outlined), text: 'Problems'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _NotesTab(chapter: chapter),
            _ProblemsTab(chapter: chapter),
          ],
        ),
      ),
    );
  }
}

// ─── Notes tab ────────────────────────────────────────────────────────────────

class _NotesTab extends StatelessWidget {
  final Chapter chapter;
  const _NotesTab({required this.chapter});

  Future<void> _addNote(BuildContext context) async {
    final ctrl = TextEditingController();
    final saved = await _noteDialog(context, ctrl, title: 'Add note');
    if (!saved || ctrl.text.trim().isEmpty) return;

    final now = DateTime.now().toIso8601String();
    await db.into(db.comments).insert(
      CommentsCompanion.insert(
        chapterId: chapter.id,
        content: ctrl.text.trim(),
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  Future<void> _editNote(BuildContext context, Comment note) async {
    final ctrl = TextEditingController(text: note.content);
    final saved = await _noteDialog(context, ctrl, title: 'Edit note');
    if (!saved || ctrl.text.trim().isEmpty) return;

    await (db.update(db.comments)..where((c) => c.id.equals(note.id))).write(
      CommentsCompanion(
        content: Value(ctrl.text.trim()),
        updatedAt: Value(DateTime.now().toIso8601String()),
      ),
    );
  }

  Future<void> _deleteNote(int id) async {
    await (db.delete(db.comments)..where((c) => c.id.equals(id))).go();
  }

  // Shared dialog for add and edit — takes a pre-filled controller
  Future<bool> _noteDialog(
    BuildContext context,
    TextEditingController ctrl, {
    required String title,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          maxLines: 6,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Write your note here…',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    return result == true;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StreamBuilder<List<Comment>>(
        stream: (db.select(db.comments)
              ..where((c) => c.chapterId.equals(chapter.id))
              ..orderBy([(c) => OrderingTerm.desc(c.createdAt)]))
            .watch(),
        builder: (context, snapshot) {
          final notes = snapshot.data ?? [];

          if (notes.isEmpty) {
            return const Center(
              child: Text(
                'No notes yet.\nTap + to add your first note.',
                textAlign: TextAlign.center,
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(8),
            itemCount: notes.length,
            itemBuilder: (ctx, i) {
              final note = notes[i];
              return Card(
                child: ListTile(
                  title: Text(note.content),
                  subtitle: Text(
                    _formatDate(note.updatedAt),
                    style: const TextStyle(fontSize: 12),
                  ),
                  // Three-dot menu for edit and delete
                  trailing: PopupMenuButton<String>(
                    onSelected: (action) {
                      if (action == 'edit') _editNote(context, note);
                      if (action == 'delete') _deleteNote(note.id);
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Text('Edit')),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _addNote(context),
        tooltip: 'Add note',
        child: const Icon(Icons.add),
      ),
    );
  }

  String _formatDate(String iso) {
    final dt = DateTime.parse(iso);
    return '${dt.day}/${dt.month}/${dt.year}';
  }
}

// ─── Problems tab ─────────────────────────────────────────────────────────────

class _ProblemsTab extends StatelessWidget {
  final Chapter chapter;
  const _ProblemsTab({required this.chapter});

  Future<void> _addProblem(BuildContext context) async {
    final numberCtrl = TextEditingController();
    final descCtrl = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add problem'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: numberCtrl,
              decoration: const InputDecoration(
                labelText: 'Number  (e.g. 3.2, Ex. 5)',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: descCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Add'),
          ),
        ],
      ),
    );

    if (saved != true || numberCtrl.text.trim().isEmpty) return;

    // Use current problem count as order index so new problems go at the end
    final existing = await (db.select(db.problems)
          ..where((p) => p.chapterId.equals(chapter.id)))
        .get();

    await db.into(db.problems).insert(
      ProblemsCompanion.insert(
        chapterId: chapter.id,
        number: numberCtrl.text.trim(),
        description: Value(
          descCtrl.text.trim().isEmpty ? null : descCtrl.text.trim(),
        ),
        orderIndex: existing.length,
      ),
    );
  }

  Future<void> _deleteProblem(int id) async {
    await (db.delete(db.problems)..where((p) => p.id.equals(id))).go();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StreamBuilder<List<Problem>>(
        stream: (db.select(db.problems)
              ..where((p) => p.chapterId.equals(chapter.id))
              ..orderBy([(p) => OrderingTerm.asc(p.orderIndex)]))
            .watch(),
        builder: (context, snapshot) {
          final problems = snapshot.data ?? [];

          if (problems.isEmpty) {
            return const Center(
              child: Text(
                'No problems yet.\nTap + to add one.',
                textAlign: TextAlign.center,
              ),
            );
          }

          return ListView.builder(
            itemCount: problems.length,
            itemBuilder: (ctx, i) {
              final problem = problems[i];
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                  child: Text(
                    problem.number,
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
                title: Text(problem.description ?? 'Problem ${problem.number}'),
                trailing: PopupMenuButton<String>(
                  onSelected: (action) {
                    if (action == 'delete') _deleteProblem(problem.id);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ProblemScreen(problem: problem),
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _addProblem(context),
        tooltip: 'Add problem',
        child: const Icon(Icons.add),
      ),
    );
  }
}
