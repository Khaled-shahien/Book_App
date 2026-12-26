import 'package:book_app/core/catalog/book_catalog.dart';
import 'package:book_app/core/library/library_controller.dart';
import 'package:book_app/core/models/book_model.dart';
import 'package:book_app/core/theme/app_theme.dart';
import 'package:book_app/core/widgets/book_cover.dart';
import 'package:book_app/core/widgets/messages.dart';
import 'package:book_app/core/widgets/page_width.dart';
import 'package:book_app/core/widgets/web_page.dart';
import 'package:book_app/features/book/book_card.dart';
import 'package:book_app/features/book/book_controller.dart';
import 'package:book_app/features/book/shelf_panel.dart';
import 'package:book_app/features/browse/results_page.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Everything about one book, and what the reader does with it.
class BookPageView extends StatefulWidget {
  const BookPageView({super.key, required this.book});

  final BookModel book;

  @override
  State<BookPageView> createState() => _BookPageViewState();
}

class _BookPageViewState extends State<BookPageView> {
  // One book can lead to another and back to the first.
  late final _tag = '${identityHashCode(this)}';
  late final _controller = Get.put(
    BookController(book: widget.book, catalog: Get.find(), library: Get.find()),
    tag: _tag,
  );

  @override
  void dispose() {
    Get.delete<BookController>(tag: _tag);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final book = widget.book;
    return Scaffold(
      appBar: AppBar(
        actions: [Obx(() => _BuyButton(book: _controller.complete))],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final sides = PageWidth.sides(constraints.maxWidth);
          return ListView(
            padding: const EdgeInsets.only(top: 8, bottom: 32),
            children: [
              Padding(
                padding: sides,
                child: Obx(
                  () => _Head(
                    book: _controller.complete,
                    isWide: constraints.maxWidth > 560,
                  ),
                ),
              ),
              Padding(
                padding: sides.copyWith(top: 28),
                child: Obx(
                  () => _About(
                    text: _controller.description.value,
                    isLoading: _controller.isLoading.value,
                    error: _controller.error.value,
                    onRetry: _controller.load,
                  ),
                ),
              ),
              if (book.subjects.isNotEmpty)
                Padding(
                  padding: sides.copyWith(top: 20),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      for (final subject in book.subjects)
                        ActionChip(
                          label: Text(subject),
                          onPressed: () => openResults(
                            BookQuery(
                              subject: subject.toLowerCase(),
                              sort: BookSort.mostRead,
                            ),
                            title: subject,
                          ),
                        ),
                    ],
                  ),
                ),
              Obx(
                () => _MoreByAuthor(
                  books: _controller.moreByAuthor.toList(),
                  author: book.authors.firstOrNull ?? '',
                  sides: sides,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Cover, title and what the reader does with the book: one below the other
/// on a phone, side by side where there is room.
class _Head extends StatelessWidget {
  const _Head({required this.book, required this.isWide});

  final BookModel book;
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    final cover = BookCover(book: book, width: isWide ? 200 : 168);
    final facts = [
      if (book.year case final year?) 'First published $year',
      if (book.pageCount > 0) '${book.pageCount} pages',
    ];
    final alignment = isWide
        ? CrossAxisAlignment.start
        : CrossAxisAlignment.center;
    final textAlign = isWide ? TextAlign.start : TextAlign.center;
    final text = Column(
      crossAxisAlignment: alignment,
      children: [
        Semantics(
          header: true,
          child: Text(
            book.title,
            style: context.texts.headlineSmall,
            textAlign: textAlign,
          ),
        ),
        if (book.authors.isNotEmpty)
          TextButton(
            style: isWide
                ? TextButton.styleFrom(padding: EdgeInsets.zero)
                : null,
            onPressed: () => openResults(
              BookQuery(author: book.authors.first, sort: BookSort.mostRead),
              title: book.authors.first,
            ),
            child: Text(book.authorLine, textAlign: textAlign),
          ),
        if (facts.isNotEmpty)
          Text(
            facts.join('  ·  '),
            style: context.texts.bodyMedium,
            textAlign: textAlign,
          ),
        if (book.rating > 0) ...[
          const SizedBox(height: 6),
          BookRating(book: book, withCount: true),
        ],
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: ShelfPanel(book: book),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: _WebButton(book: book),
        ),
      ],
    );
    return isWide
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 28,
            children: [
              cover,
              Expanded(child: text),
            ],
          )
        : Column(
            spacing: 20,
            children: [
              Center(child: cover),
              text,
            ],
          );
  }
}

/// To the page of the catalog, where some books can be read.
class _WebButton extends StatelessWidget {
  const _WebButton({required this.book});

  final BookModel book;

  @override
  Widget build(BuildContext context) {
    void open() => openWebPage(context, book.webUrl);
    const icon = Icon(Icons.open_in_new_rounded, size: 20);
    return switch (book.access) {
      BookAccess.free => OutlinedButton.icon(
        onPressed: open,
        icon: icon,
        label: Text('Read it free on ${book.sourceName}'),
      ),
      BookAccess.borrow => OutlinedButton.icon(
        onPressed: open,
        icon: icon,
        label: Text('Borrow it on ${book.sourceName}'),
      ),
      _ => TextButton.icon(
        onPressed: open,
        icon: icon,
        label: Text('See it on ${book.sourceName}'),
      ),
    };
  }
}

class _BuyButton extends StatelessWidget {
  const _BuyButton({required this.book});

  final BookModel book;

  @override
  Widget build(BuildContext context) => Obx(() {
    final library = Get.find<LibraryController>();
    final toBuy = library.entryOf(book.id)?.toBuy ?? false;
    return IconButton(
      tooltip: toBuy ? 'Take off the list to buy' : 'Add to the list to buy',
      isSelected: toBuy,
      icon: const Icon(Icons.add_shopping_cart_rounded),
      selectedIcon: Icon(
        Icons.shopping_cart_checkout_rounded,
        color: context.colors.accent,
      ),
      onPressed: () {
        final before = library.entryOf(book.id);
        final undo = toBuy && before != null
            ? library.undoTo(before)
            : () => library.setToBuy(book, toBuy: false);
        library.setToBuy(book, toBuy: !toBuy);
        ScaffoldMessenger.of(context).say(
          toBuy ? 'Taken off the list to buy.' : 'On your list to buy.',
          action: 'Undo',
          onAction: undo,
        );
      },
    );
  });
}

class _About extends StatefulWidget {
  const _About({
    required this.text,
    required this.isLoading,
    required this.error,
    required this.onRetry,
  });

  final String text;
  final bool isLoading;
  final String? error;
  final VoidCallback onRetry;

  @override
  State<_About> createState() => _AboutState();
}

class _AboutState extends State<_About> {
  static const _shortLength = 360;

  bool _isOpen = false;

  @override
  Widget build(BuildContext context) {
    final text = widget.text;
    final isLong = text.length > _shortLength;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('About this book', style: context.texts.titleLarge),
        ),
        const SizedBox(height: 10),
        if (text.isNotEmpty) ...[
          Text(
            text,
            maxLines: isLong && !_isOpen ? 7 : null,
            overflow: isLong && !_isOpen ? TextOverflow.fade : null,
            style: context.texts.bodyLarge!.copyWith(height: 1.6),
          ),
          if (isLong)
            TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: () => setState(() => _isOpen = !_isOpen),
              child: Text(_isOpen ? 'Show less' : 'Read more'),
            ),
        ] else if (widget.isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: LinearProgressIndicator(
              minHeight: 2,
              semanticsLabel: 'Loading the description',
            ),
          )
        else if (widget.error case final error?) ...[
          Text(error, style: context.texts.bodyMedium),
          TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: widget.onRetry,
            child: const Text('Try again'),
          ),
        ] else
          Text(
            'Nobody has described this book yet.',
            style: context.texts.bodyMedium,
          ),
      ],
    );
  }
}

class _MoreByAuthor extends StatelessWidget {
  const _MoreByAuthor({
    required this.books,
    required this.author,
    required this.sides,
  });

  final List<BookModel> books;
  final String author;
  final EdgeInsets sides;

  @override
  Widget build(BuildContext context) {
    if (books.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: sides.copyWith(top: 32, bottom: 14),
          child: Semantics(
            header: true,
            child: Text('More by $author', style: context.texts.titleLarge),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: sides,
          clipBehavior: Clip.none,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 16,
            children: [for (final book in books) BookCard(book: book)],
          ),
        ),
      ],
    );
  }
}
