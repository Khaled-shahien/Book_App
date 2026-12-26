import 'package:book_app/core/catalog/book_catalog.dart';
import 'package:book_app/core/theme/app_theme.dart';
import 'package:book_app/core/widgets/page_width.dart';
import 'package:book_app/core/widgets/status_message.dart';
import 'package:book_app/features/book/book_card.dart';
import 'package:book_app/features/browse/results_controller.dart';
import 'package:book_app/features/browse/search_box.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

void openResults(BookQuery query, {String? title}) => Get.to<void>(
  () => ResultsPage(query: query, title: title),
  preventDuplicates: false,
);

/// The books for a search or, with a [title], for a subject or a list.
class ResultsPage extends StatefulWidget {
  const ResultsPage({super.key, required this.query, this.title});

  final BookQuery query;
  final String? title;

  @override
  State<ResultsPage> createState() => _ResultsPageState();
}

class _ResultsPageState extends State<ResultsPage> {
  // The same search can be open twice, so each page has its own results.
  late final _tag = '${identityHashCode(this)}';
  late final _results = Get.put(
    ResultsController(catalog: Get.find(), query: widget.query),
    tag: _tag,
  );

  @override
  void dispose() {
    Get.delete<ResultsController>(tag: _tag);
    super.dispose();
  }

  void _search(String text) => _results.change(
    // New words start from the best match.
    _results.query.copyWith(text: text, sort: BookSort.relevance),
  );

  bool _onScroll(ScrollNotification scroll) {
    if (scroll.metrics.axis == Axis.vertical &&
        scroll.metrics.extentAfter < 600) {
      _results.loadMore();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title ?? 'Search')),
    body: LayoutBuilder(
      builder: (context, constraints) {
        final margin = PageWidth.marginOf(constraints.maxWidth);
        return NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              if (widget.title == null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: margin),
                    child: SearchBox(
                      initialText: widget.query.text,
                      onSearch: _search,
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: Obx(
                  () => _Filters(
                    query: _results.query,
                    margin: margin,
                    onChanged: _results.change,
                  ),
                ),
              ),
              Obx(() => _list(margin)),
            ],
          ),
        );
      },
    ),
  );

  Widget _list(double margin) {
    final books = _results.books;
    final error = _results.error.value;
    final isLoading = _results.isLoading.value;
    if (books.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  semanticsLabel: 'Looking for books',
                ),
              )
            : error != null
            ? StatusMessage(
                icon: Icons.cloud_off_rounded,
                title: 'The search did not work',
                text: error,
                action: 'Try again',
                onAction: _results.retry,
              )
            : _nothingFound(),
      );
    }
    final total = _results.total.value;
    return SliverList.separated(
      itemCount: books.length + 2,
      separatorBuilder: (_, index) => index == 0
          ? const SizedBox.shrink()
          : Divider(indent: margin + 80, endIndent: margin),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: EdgeInsets.fromLTRB(margin, 4, margin, 4),
            child: Text(
              total == 1 ? '1 book' : '${grouped(total)} books',
              style: context.texts.bodySmall,
            ),
          );
        }
        if (index <= books.length) {
          return BookTile(book: books[index - 1], margin: margin);
        }
        return Padding(
          padding: EdgeInsets.fromLTRB(margin, 20, margin, 32),
          child: Center(
            child: isLoading
                ? const CircularProgressIndicator(
                    semanticsLabel: 'Loading more books',
                  )
                : error != null
                ? Column(
                    children: [
                      Text(error, style: context.texts.bodyMedium),
                      TextButton(
                        onPressed: _results.retry,
                        child: const Text('Try again'),
                      ),
                    ],
                  )
                : Text('That is all.', style: context.texts.bodySmall),
          ),
        );
      },
    );
  }

  Widget _nothingFound() {
    final query = _results.query;
    final isFiltered = query.freeOnly || query.language != null;
    return StatusMessage(
      icon: Icons.search_off_rounded,
      title: 'No books found',
      text: isFiltered
          ? 'Nothing fits these filters.'
          : 'Check the spelling, or search for the author alone.',
      action: isFiltered ? 'Clear filters' : null,
      onAction: () => _results.change(
        query.copyWith(freeOnly: false, language: () => null),
      ),
    );
  }
}

/// 12345 as 12,345.
String grouped(int number) =>
    '$number'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');

class _Filters extends StatelessWidget {
  const _Filters({
    required this.query,
    required this.margin,
    required this.onChanged,
  });

  final BookQuery query;
  final double margin;
  final ValueChanged<BookQuery> onChanged;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: EdgeInsets.symmetric(horizontal: margin, vertical: 8),
    child: Row(
      spacing: 8,
      children: [
        _MenuChip<BookSort>(
          name: 'Order',
          label: query.sort == BookSort.relevance && query.text.trim().isEmpty
              ? BookSort.mostRead.label
              : query.sort.label,
          values: [
            for (final sort in BookSort.values)
              // Without words nothing can match better.
              if (sort != BookSort.relevance || query.text.trim().isNotEmpty)
                (sort, sort.label),
          ],
          selected: query.sort,
          onSelected: (sort) => onChanged(query.copyWith(sort: sort)),
        ),
        FilterChip(
          label: const Text('Free to read'),
          selected: query.freeOnly,
          onSelected: (on) => onChanged(query.copyWith(freeOnly: on)),
        ),
        _MenuChip<BookLanguage?>(
          name: 'Language',
          label: query.language?.label ?? 'Any language',
          isOn: query.language != null,
          values: [
            (null, 'Any language'),
            for (final language in BookLanguage.values)
              (language, language.label),
          ],
          selected: query.language,
          onSelected: (language) =>
              onChanged(query.copyWith(language: () => language)),
        ),
      ],
    ),
  );
}

/// A chip that opens a list of choices.
class _MenuChip<T> extends StatelessWidget {
  const _MenuChip({
    required this.name,
    required this.label,
    required this.values,
    required this.selected,
    required this.onSelected,
    this.isOn = false,
  });

  final String name;
  final String label;
  final List<(T, String)> values;
  final T selected;
  final ValueChanged<T> onSelected;
  final bool isOn;

  @override
  Widget build(BuildContext context) => MenuAnchor(
    menuChildren: [
      for (final (value, text) in values)
        MenuItemButton(
          onPressed: () => onSelected(value),
          leadingIcon: Icon(
            Icons.check_rounded,
            color: value == selected ? null : Colors.transparent,
          ),
          child: Text(text),
        ),
    ],
    builder: (context, menu, _) => FilterChip(
      selected: isOn,
      showCheckmark: false,
      onSelected: (_) => menu.isOpen ? menu.close() : menu.open(),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, semanticsLabel: '$name: $label'),
          const SizedBox(width: 4),
          Icon(
            Icons.expand_more_rounded,
            size: 18,
            color: isOn ? context.colors.paper : context.colors.inkSoft,
          ),
        ],
      ),
    ),
  );
}
