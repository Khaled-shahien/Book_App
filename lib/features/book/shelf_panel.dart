import 'package:book_app/core/library/library_controller.dart';
import 'package:book_app/core/library/library_entry.dart';
import 'package:book_app/core/models/book_model.dart';
import 'package:book_app/core/theme/app_theme.dart';
import 'package:book_app/core/widgets/messages.dart';
import 'package:book_app/core/widgets/sheet.dart';
import 'package:book_app/features/library/page_sheet.dart';
import 'package:book_app/features/library/reading_card.dart';
import 'package:book_app/features/library/star_row.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// The reader's side of a book: its shelf, the page, a rating and a note.
class ShelfPanel extends GetView<LibraryController> {
  const ShelfPanel({super.key, required this.book});

  final BookModel book;

  @override
  Widget build(BuildContext context) => Obx(() {
    final entry = controller.entryOf(book.id);
    final status = entry?.status;
    return entry == null || status == null
        ? _add()
        : _Shelved(entry: entry, status: status);
  });

  Widget _add() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FilledButton.icon(
        onPressed: () => controller.setStatus(book, ReadingStatus.wantToRead),
        icon: const Icon(Icons.bookmark_add_outlined, size: 20),
        label: const Text('Want to read'),
      ),
      const SizedBox(height: 12),
      Row(
        spacing: 12,
        children: [
          for (final (status, text) in [
            (ReadingStatus.reading, 'Reading it'),
            (ReadingStatus.finished, 'Finished it'),
          ])
            Expanded(
              child: OutlinedButton(
                onPressed: () => controller.setStatus(book, status),
                child: Text(text, textAlign: TextAlign.center),
              ),
            ),
        ],
      ),
    ],
  );
}

class _Shelved extends StatelessWidget {
  const _Shelved({required this.entry, required this.status});

  final LibraryEntry entry;
  final ReadingStatus status;

  LibraryController get _library => Get.find();

  void _remove(BuildContext context) {
    final undo = _library.undoTo(entry);
    _library.remove(entry.id);
    ScaffoldMessenger.of(context)
        .say('Removed from your books.', action: 'Undo', onAction: undo);
  }

  /// Another shelf changes the page and the dates too, so it can be undone.
  void _move(BuildContext context, ReadingStatus shelf) {
    if (shelf == status) return;
    final undo = _library.undoTo(entry);
    _library.setStatus(entry.book, shelf);
    ScaffoldMessenger.of(context)
        .say('Moved to "${shelf.label}".', action: 'Undo', onAction: undo);
  }

  Future<void> _chooseDay(BuildContext context) async {
    final today = _library.now();
    final earliest = DateTime(1950);
    final known = entry.finishedAt ?? today;
    final day = await showDatePicker(
      context: context,
      // Another phone may have stored a day that this one does not offer.
      initialDate: known.isAfter(today) || known.isBefore(earliest)
          ? today
          : known,
      firstDate: earliest,
      lastDate: today,
      helpText: 'When did you finish it?',
    );
    if (day != null) _library.setFinishedAt(entry.id, day);
  }

  @override
  Widget build(BuildContext context) {
    final texts = context.texts;
    final finishedAt = entry.finishedAt;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              children: [
                for (final item in const [
                  ReadingStatus.wantToRead,
                  ReadingStatus.reading,
                  ReadingStatus.finished,
                ])
                  ChoiceChip(
                    showCheckmark: false,
                    label: Text(item.label),
                    selected: item == status,
                    onSelected: (_) => _move(context, item),
                  ),
              ],
            ),
            if (status == ReadingStatus.reading) ...[
              const SizedBox(height: 14),
              ReadingProgress(entry: entry),
              TextButton(
                style: _flush,
                onPressed: () => showPageSheet(context, entry),
                child: const Text('Update page'),
              ),
            ],
            if (status == ReadingStatus.finished) ...[
              if (finishedAt != null)
                TextButton.icon(
                  style: _flush,
                  onPressed: () => _chooseDay(context),
                  icon: const Icon(Icons.edit_calendar_outlined, size: 18),
                  label: Text(
                    'Finished ${MaterialLocalizations.of(context).formatShortDate(finishedAt)}',
                  ),
                ),
              Text('Your rating', style: texts.bodySmall),
              // The first star stands on the margin of the texts.
              Transform.translate(
                offset: const Offset(-9, 0),
                child: StarRow(
                  stars: entry.myRating,
                  onChanged: (stars) => _library.setRating(entry.id, stars),
                ),
              ),
            ],
            if (entry.note.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(entry.note, style: texts.bodyLarge),
            ],
            const SizedBox(height: 4),
            Wrap(
              spacing: 20,
              children: [
                TextButton(
                  style: _flush,
                  onPressed: () =>
                      showAppSheet<void>(context, _NoteSheet(entry: entry)),
                  child: Text(
                    entry.note.isEmpty ? 'Write a note' : 'Edit note',
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    foregroundColor: context.colors.danger,
                  ),
                  onPressed: () => _remove(context),
                  child: const Text('Remove'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static final _flush = TextButton.styleFrom(padding: EdgeInsets.zero);
}

class _NoteSheet extends StatefulWidget {
  const _NoteSheet({required this.entry});

  final LibraryEntry entry;

  @override
  State<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<_NoteSheet> {
  late final _note = TextEditingController(text: widget.entry.note);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _keep() {
    if (_note.text.trim() == widget.entry.note) return;
    Get.find<LibraryController>().setNote(widget.entry.id, _note.text);
  }

  // However the sheet is closed, nothing that was written gets lost.
  @override
  Widget build(BuildContext context) => PopScope(
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) _keep();
    },
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Your note', style: context.texts.titleLarge),
        const SizedBox(height: 4),
        Text('Only you can see it.', style: context.texts.bodySmall),
        const SizedBox(height: 16),
        TextField(
          controller: _note,
          autofocus: true,
          minLines: 4,
          maxLines: 8,
          maxLength: LibraryEntry.longestNote,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: 'A thought, a quote, a page to come back to',
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ],
    ),
  );
}
