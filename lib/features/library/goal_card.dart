import 'package:book_app/core/library/library_controller.dart';
import 'package:book_app/core/theme/app_theme.dart';
import 'package:book_app/core/widgets/sheet.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// How many books were finished this year, next to what the reader planned.
class GoalCard extends GetView<LibraryController> {
  const GoalCard({super.key});

  @override
  Widget build(BuildContext context) => Obx(() {
    final year = controller.now().year;
    final finished = controller.finishedIn(year);
    final goal = controller.goalFor(year);
    final done = finished.length;
    final pages = finished.fold(0, (sum, entry) => sum + entry.book.pageCount);
    final books = done == 1 ? '1 book' : '$done books';
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    goal > 0
                        ? '$done of $goal books in $year'
                        : '$books in $year',
                    style: context.texts.titleLarge,
                  ),
                  const SizedBox(height: 2),
                  Text(switch ((goal, done)) {
                    (> 0, _) when done >= goal => 'You reached your goal.',
                    (_, > 0) when pages > 0 => 'About $pages pages read',
                    _ => 'Finished books count here.',
                  }, style: context.texts.bodySmall),
                  if (goal > 0) ...[
                    const SizedBox(height: 12),
                    ExcludeSemantics(
                      child: LinearProgressIndicator(
                        value: (done / goal).clamp(0, 1).toDouble(),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: () => showAppSheet<void>(
                context,
                _GoalSheet(year: year, goal: goal),
              ),
              child: Text(goal > 0 ? 'Change goal' : 'Set a goal'),
            ),
          ],
        ),
      ),
    );
  });
}

class _GoalSheet extends StatefulWidget {
  const _GoalSheet({required this.year, required this.goal});

  final int year;
  final int goal;

  @override
  State<_GoalSheet> createState() => _GoalSheetState();
}

class _GoalSheetState extends State<_GoalSheet> {
  static const _most = 365;

  late int _goal = widget.goal > 0 ? widget.goal : 12;

  void _save(int goal) {
    Get.find<LibraryController>().setGoal(widget.year, goal);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'How many books in ${widget.year}?',
        style: context.texts.titleLarge,
      ),
      const SizedBox(height: 16),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 20,
        children: [
          IconButton.outlined(
            tooltip: 'One less',
            onPressed: _goal > 1 ? () => setState(() => _goal--) : null,
            icon: const Icon(Icons.remove_rounded),
          ),
          Semantics(
            liveRegion: true,
            child: Text('$_goal', style: context.texts.displaySmall),
          ),
          IconButton.outlined(
            tooltip: 'One more',
            onPressed: _goal < _most ? () => setState(() => _goal++) : null,
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      const SizedBox(height: 20),
      FilledButton(onPressed: () => _save(_goal), child: const Text('Save')),
      if (widget.goal > 0) ...[
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => _save(0),
          child: const Text('Remove the goal'),
        ),
      ],
    ],
  );
}
