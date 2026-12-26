import 'package:book_app/core/library/library_entry.dart';
import 'package:book_app/core/theme/app_theme.dart';
import 'package:book_app/core/widgets/book_cover.dart';
import 'package:book_app/features/book/book_card.dart';
import 'package:book_app/features/library/page_sheet.dart';
import 'package:flutter/material.dart';

/// A book being read, how far it is, and the button to move on.
class ReadingCard extends StatelessWidget {
  const ReadingCard({super.key, required this.entry});

  final LibraryEntry entry;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => openBook(entry.book),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 16,
          children: [
            BookCover(book: entry.book, width: 76),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.book.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.texts.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  ReadingProgress(entry: entry),
                  const SizedBox(height: 4),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(
                      onPressed: () => showPageSheet(context, entry),
                      child: Text(
                        'Update page',
                        semanticsLabel: 'Update page of ${entry.book.title}',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// "Page 120 of 604" with a bar, or only the page when the length is unknown.
class ReadingProgress extends StatelessWidget {
  const ReadingProgress({super.key, required this.entry});

  final LibraryEntry entry;

  @override
  Widget build(BuildContext context) {
    final progress = entry.progress;
    final pages = entry.book.pageCount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Text(switch ((entry.page, progress)) {
          (0, null) => 'No page noted yet',
          (0, _) => '$pages pages to go',
          (final page, null) => 'Page $page',
          (final page, final progress?) =>
            'Page $page of $pages, ${(progress * 100).floor()}%',
        }, style: context.texts.bodySmall),
        if (progress != null)
          ExcludeSemantics(child: LinearProgressIndicator(value: progress)),
      ],
    );
  }
}
