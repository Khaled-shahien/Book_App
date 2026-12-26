import 'package:book_app/core/library/library_controller.dart';
import 'package:book_app/core/library/library_entry.dart';
import 'package:book_app/core/models/book_model.dart';
import 'package:book_app/core/theme/app_theme.dart';
import 'package:book_app/core/widgets/book_cover.dart';
import 'package:book_app/features/book/book_page.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

void openBook(BookModel book) =>
    Get.to<void>(() => BookPageView(book: book), preventDuplicates: false);

/// A book standing in a row: its cover, title and author.
class BookCard extends StatelessWidget {
  const BookCard({super.key, required this.book});

  static const width = 120.0;

  final BookModel book;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: () => openBook(book),
          borderRadius: BorderRadius.circular(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  BookCover(book: book, width: width),
                  Positioned(right: 6, bottom: 6, child: ShelfMark(book.id)),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                book.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.texts.titleMedium!.copyWith(fontSize: 14),
              ),
              if (book.authors.isNotEmpty)
                Text(
                  book.authors.first,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.texts.bodySmall,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// A book in a list, with what helps to choose it.
class BookTile extends StatelessWidget {
  const BookTile({super.key, required this.book, this.margin = 20});

  final BookModel book;

  /// Space on both sides, inside the part that can be tapped.
  final double margin;

  @override
  Widget build(BuildContext context) {
    final facts = [
      if (book.year case final year?) '$year',
      if (book.pageCount > 0) '${book.pageCount} pages',
      if (book.access == BookAccess.free) 'Free to read',
    ];
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: () => openBook(book),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: margin, vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BookCover(book: book, width: 64),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        book.title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: context.texts.titleMedium,
                      ),
                      if (book.authors.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          book.authorLine,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.texts.bodyMedium,
                        ),
                      ],
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (book.rating > 0) BookRating(book: book),
                          if (facts.isNotEmpty)
                            Text(
                              facts.join('  ·  '),
                              style: context.texts.bodySmall,
                            ),
                          ShelfMark(book.id, withLabel: true),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The average of all readers, for example a star and "4.3".
class BookRating extends StatelessWidget {
  const BookRating({super.key, required this.book, this.withCount = false});

  final BookModel book;
  final bool withCount;

  @override
  Widget build(BuildContext context) {
    final average = book.rating.toStringAsFixed(1);
    final count = book.ratingsCount;
    return Text.rich(
      TextSpan(
        children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Icon(
              Icons.star_rounded,
              size: 18,
              color: context.colors.accent,
            ),
          ),
          TextSpan(
            text: ' $average',
            style: context.texts.labelMedium,
            semanticsLabel: 'Rated $average of 5',
          ),
          if (withCount && count > 0)
            TextSpan(
              text: '  from $count ${count == 1 ? 'reader' : 'readers'}',
            ),
        ],
        style: context.texts.bodySmall,
      ),
    );
  }
}

/// Tells that a book is already in the reader's library, and on which shelf.
class ShelfMark extends StatelessWidget {
  const ShelfMark(this.bookId, {super.key, this.withLabel = false});

  final String bookId;
  final bool withLabel;

  @override
  Widget build(BuildContext context) => Obx(() {
    final entry = Get.find<LibraryController>().entryOf(bookId);
    if (entry == null) return const SizedBox.shrink();
    final label = entry.status?.label ?? 'To buy';
    final colors = context.colors;
    return Semantics(
      label: 'In your books: $label',
      excludeSemantics: true,
      child: Container(
        padding: withLabel
            ? const EdgeInsets.symmetric(horizontal: 8, vertical: 3)
            : const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: colors.ink,
          borderRadius: BorderRadius.circular(6),
        ),
        child: withLabel
            ? Text(
                label,
                style: context.texts.labelSmall!.copyWith(color: colors.paper),
              )
            : Icon(entry.icon, size: 16, color: colors.paper),
      ),
    );
  });
}

extension LibraryEntryIcon on LibraryEntry {
  IconData get icon => switch (status) {
    ReadingStatus.reading => Icons.auto_stories_outlined,
    ReadingStatus.wantToRead => Icons.bookmark_outline_rounded,
    ReadingStatus.finished => Icons.check_rounded,
    null => Icons.shopping_basket_outlined,
  };
}
