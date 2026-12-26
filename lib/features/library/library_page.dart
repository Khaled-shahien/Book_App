import 'package:book_app/core/library/library_controller.dart';
import 'package:book_app/core/library/library_entry.dart';
import 'package:book_app/core/navigation/nav_controller.dart';
import 'package:book_app/core/theme/app_theme.dart';
import 'package:book_app/core/widgets/book_cover.dart';
import 'package:book_app/core/widgets/messages.dart';
import 'package:book_app/core/widgets/page_width.dart';
import 'package:book_app/core/widgets/status_message.dart';
import 'package:book_app/core/widgets/web_page.dart';
import 'package:book_app/features/book/book_card.dart';
import 'package:book_app/features/library/goal_card.dart';
import 'package:book_app/features/library/reading_card.dart';
import 'package:book_app/features/library/star_row.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// The shelves of the library page.
enum Shelf {
  reading('Reading', ReadingStatus.reading),
  wantToRead('Want to read', ReadingStatus.wantToRead),
  finished('Finished', ReadingStatus.finished),
  toBuy('To buy', null);

  const Shelf(this.label, this.status);

  final String label;
  final ReadingStatus? status;

  List<LibraryEntry> booksIn(LibraryController library) =>
      status == null ? library.toBuy : library.withStatus(status!);
}

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  final _library = Get.find<LibraryController>();

  /// Null until the reader chooses: then the first shelf with books shows.
  Shelf? _chosen;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final margin = PageWidth.marginOf(constraints.maxWidth);
      return Obx(() {
        final shelf =
            _chosen ??
            Shelf.values.firstWhere(
              (shelf) => shelf.booksIn(_library).isNotEmpty,
              orElse: () => Shelf.wantToRead,
            );
        final books = shelf.booksIn(_library);
        return CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              titleSpacing: margin,
              title: const Text('My books'),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(margin, 4, margin, 12),
              sliver: const SliverToBoxAdapter(child: GoalCard()),
            ),
            SliverToBoxAdapter(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: margin),
                child: Row(
                  spacing: 8,
                  children: [
                    for (final item in Shelf.values)
                      _ShelfChip(
                        shelf: item,
                        count: item.booksIn(_library).length,
                        isSelected: item == shelf,
                        onSelected: () => setState(() => _chosen = item),
                      ),
                  ],
                ),
              ),
            ),
            if (books.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _EmptyShelf(shelf: shelf),
              )
            else if (shelf == Shelf.reading)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(margin, 16, margin, 24),
                sliver: SliverList.separated(
                  itemCount: books.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, index) => ReadingCard(entry: books[index]),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.only(top: 8, bottom: 24),
                sliver: SliverList.separated(
                  itemCount: books.length,
                  separatorBuilder: (_, _) =>
                      Divider(indent: margin + 80, endIndent: margin),
                  itemBuilder: (_, index) => _EntryTile(
                    entry: books[index],
                    shelf: shelf,
                    margin: margin,
                  ),
                ),
              ),
          ],
        );
      });
    },
  );
}

class _ShelfChip extends StatelessWidget {
  const _ShelfChip({
    required this.shelf,
    required this.count,
    required this.isSelected,
    required this.onSelected,
  });

  final Shelf shelf;
  final int count;
  final bool isSelected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) => ChoiceChip(
    showCheckmark: false,
    label: Text(count == 0 ? shelf.label : '${shelf.label} $count'),
    selected: isSelected,
    onSelected: (_) {
      onSelected();
      // The last one can stand half outside the screen.
      Scrollable.ensureVisible(
        context,
        alignment: 0.5,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 200),
      );
    },
  );
}

class _EmptyShelf extends StatelessWidget {
  const _EmptyShelf({required this.shelf});

  final Shelf shelf;

  @override
  Widget build(BuildContext context) {
    final (icon, title, text) = switch (shelf) {
      Shelf.reading => (
        Icons.auto_stories_outlined,
        'No open book',
        'Start one, and its page number stays here.',
      ),
      Shelf.wantToRead => (
        Icons.bookmark_outline_rounded,
        'Nothing on the list yet',
        'Found something good? Keep it here for later.',
      ),
      Shelf.finished => (
        Icons.check_rounded,
        'No finished books yet',
        'When you finish one, rate it and write down what you thought.',
      ),
      Shelf.toBuy => (
        Icons.shopping_basket_outlined,
        'Nothing to buy',
        'Books you want to own wait here until you find a copy.',
      ),
    };
    return StatusMessage(
      icon: icon,
      title: title,
      text: text,
      action: 'Find a book',
      onAction: () => Get.find<NavController>().open(AppTab.browse),
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({
    required this.entry,
    required this.shelf,
    required this.margin,
  });

  final LibraryEntry entry;
  final Shelf shelf;
  final double margin;

  @override
  Widget build(BuildContext context) {
    final book = entry.book;
    final finishedAt = entry.finishedAt;
    return InkWell(
      onTap: () => openBook(book),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: margin, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 16,
          children: [
            BookCover(book: book, width: 64),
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
                  if (shelf == Shelf.finished) ...[
                    if (entry.myRating > 0) ...[
                      const SizedBox(height: 6),
                      StarRow(stars: entry.myRating),
                    ],
                    if (finishedAt != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Finished ${MaterialLocalizations.of(context).formatShortDate(finishedAt)}',
                        style: context.texts.bodySmall,
                      ),
                    ],
                  ],
                  if (entry.note.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      entry.note,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.texts.bodySmall,
                    ),
                  ],
                  if (shelf == Shelf.toBuy)
                    Wrap(
                      children: [
                        TextButton(
                          style: _flush,
                          onPressed: () => openWebPage(context, book.webUrl),
                          child: Text(
                            'Find a copy',
                            semanticsLabel: 'Find a copy of ${book.title}',
                          ),
                        ),
                        const SizedBox(width: 16),
                        TextButton(
                          style: _flush,
                          onPressed: () => _bought(context),
                          child: Text(
                            'Got it',
                            semanticsLabel: 'Got ${book.title}',
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _bought(BuildContext context) {
    final library = Get.find<LibraryController>();
    final undo = library.undoTo(entry);
    library.markBought(entry.id);
    ScaffoldMessenger.of(context).say(
      entry.status == null
          ? 'Moved to "${ReadingStatus.wantToRead.label}".'
          : 'Taken off the list.',
      action: 'Undo',
      onAction: undo,
    );
  }

  static final _flush = TextButton.styleFrom(padding: EdgeInsets.zero);
}
