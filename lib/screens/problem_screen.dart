import 'package:flutter/material.dart';
import 'package:drift/drift.dart' show OrderingTerm, Value;
import '../database/database.dart';
import '../main.dart';

class ProblemScreen extends StatelessWidget {
  final Problem problem;
  const ProblemScreen({super.key, required this.problem});

  Future<void> _addEntry(BuildContext context) async {
    await showModalBottomSheet(
      context: context,
      // isScrollControlled lets the sheet expand when the keyboard appears
      isScrollControlled: true,
      builder: (_) => _AddEntrySheet(problemId: problem.id),
    );
  }

  Future<void> _deleteEntry(int id) async {
    await (db.delete(db.problemEntries)..where((e) => e.id.equals(id))).go();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Problem ${problem.number}'),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Problem description (if one was provided)
          if (problem.description != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Problem',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: Colors.grey,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(problem.description!),
                    ],
                  ),
                ),
              ),
            ),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text(
              'Attempts',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),

          // List of solution attempts
          Expanded(
            child: StreamBuilder<List<ProblemEntry>>(
              stream: (db.select(db.problemEntries)
                    ..where((e) => e.problemId.equals(problem.id))
                    ..orderBy([(e) => OrderingTerm.desc(e.createdAt)]))
                  .watch(),
              builder: (context, snapshot) {
                final entries = snapshot.data ?? [];

                if (entries.isEmpty) {
                  return const Center(
                    child: Text(
                      'No attempts yet.\nTap + to record your solution.',
                      textAlign: TextAlign.center,
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: entries.length,
                  itemBuilder: (ctx, i) => _EntryCard(
                    entry: entries[i],
                    attemptNumber: entries.length - i, // newest = highest number
                    onDelete: () => _deleteEntry(entries[i].id),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addEntry(context),
        icon: const Icon(Icons.edit_note),
        label: const Text('Add attempt'),
      ),
    );
  }
}

// ─── Entry card ───────────────────────────────────────────────────────────────

class _EntryCard extends StatelessWidget {
  final ProblemEntry entry;
  final int attemptNumber;
  final VoidCallback onDelete;

  const _EntryCard({
    required this.entry,
    required this.attemptNumber,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    // isCorrect is stored as int?: 1 = correct, 0 = incorrect, null = not marked
    final correctness = switch (entry.isCorrect) {
      1 => (Icons.check_circle, Colors.green, 'Correct'),
      0 => (Icons.cancel, Colors.red, 'Incorrect'),
      _ => (Icons.help_outline, Colors.grey, 'Not marked'),
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row: attempt number + correctness indicator + delete
            Row(
              children: [
                Text(
                  'Attempt $attemptNumber',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: Colors.grey,
                      ),
                ),
                const Spacer(),
                Icon(correctness.$1, color: correctness.$2, size: 18),
                const SizedBox(width: 4),
                Text(
                  correctness.$3,
                  style: TextStyle(fontSize: 12, color: correctness.$2),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: onDelete,
                  child: const Icon(Icons.delete_outline, size: 18, color: Colors.grey),
                ),
              ],
            ),
            const Divider(height: 16),

            // Solution
            Text(
              'Solution',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Colors.grey),
            ),
            const SizedBox(height: 4),
            Text(entry.solution),

            // Feedback (optional)
            if (entry.feedback != null) ...[
              const SizedBox(height: 12),
              Text(
                'Feedback',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Colors.grey),
              ),
              const SizedBox(height: 4),
              Text(entry.feedback!),
            ],
          ],
        ),
      ),
    );
  }
}

// ─── Add entry bottom sheet ───────────────────────────────────────────────────

class _AddEntrySheet extends StatefulWidget {
  final int problemId;
  const _AddEntrySheet({required this.problemId});

  @override
  State<_AddEntrySheet> createState() => _AddEntrySheetState();
}

class _AddEntrySheetState extends State<_AddEntrySheet> {
  final _solutionCtrl = TextEditingController();
  final _feedbackCtrl = TextEditingController();
  // 'none' | 'correct' | 'incorrect'
  String _correctness = 'none';

  @override
  void dispose() {
    _solutionCtrl.dispose();
    _feedbackCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_solutionCtrl.text.trim().isEmpty) return;

    final isCorrect = switch (_correctness) {
      'correct' => 1,
      'incorrect' => 0,
      _ => null,
    };

    final now = DateTime.now().toIso8601String();
    await db.into(db.problemEntries).insert(
      ProblemEntriesCompanion.insert(
        problemId: widget.problemId,
        solution: _solutionCtrl.text.trim(),
        feedback: Value(_feedbackCtrl.text.trim().isEmpty
            ? null
            : _feedbackCtrl.text.trim()),
        isCorrect: Value(isCorrect),
        createdAt: now,
        updatedAt: now,
      ),
    );

    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    // viewInsets.bottom is the height of the keyboard — padding the sheet by
    // this amount keeps the content above the keyboard
    final keyboardPadding = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + keyboardPadding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('New attempt', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 16),

          // Solution field
          TextField(
            controller: _solutionCtrl,
            maxLines: 4,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Your solution',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),

          // Feedback field
          TextField(
            controller: _feedbackCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Feedback / reflection (optional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),

          // Correctness selector
          Text(
            'Did you get it right?',
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'none', label: Text('Not sure')),
              ButtonSegment(
                value: 'correct',
                label: Text('Correct'),
                icon: Icon(Icons.check),
              ),
              ButtonSegment(
                value: 'incorrect',
                label: Text('Incorrect'),
                icon: Icon(Icons.close),
              ),
            ],
            selected: {_correctness},
            onSelectionChanged: (s) => setState(() => _correctness = s.first),
          ),
          const SizedBox(height: 16),

          // Save button
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _save,
              child: const Text('Save attempt'),
            ),
          ),
        ],
      ),
    );
  }
}
