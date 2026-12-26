import 'dart:async';

import 'package:book_app/core/catalog/book_catalog.dart';
import 'package:book_app/core/catalog/catalog_cache.dart';
import 'package:book_app/core/error/failure.dart';
import 'package:book_app/core/models/book_model.dart';
import 'package:book_app/core/utils/app_logger.dart';
import 'package:get/get.dart';

/// One row of books on the Discover page.
class DiscoverList {
  DiscoverList({
    required this.id,
    required this.title,
    required this.text,
    this.query,
  });

  final String id;
  final String title;

  /// Where the choice of books comes from.
  final String text;

  /// Null for the books of the day, which have no longer list.
  final BookQuery? query;

  final books = <BookModel>[].obs;
  final isLoading = false.obs;
  final error = RxnString();
}

class DiscoverController extends GetxController {
  DiscoverController({
    required this.catalog,
    required this.cache,
    DateTime Function() now = DateTime.now,
  }) : lists = [
         DiscoverList(
           id: 'trending',
           title: 'Trending today',
           text: 'What readers of Open Library look up most',
         ),
         DiscoverList(
           id: 'new',
           title: 'New books',
           text: 'First published since ${now().year - 1}',
           query: BookQuery(newSince: now().year - 1, sort: BookSort.mostRead),
         ),
         DiscoverList(
           id: 'free',
           title: 'Free to read',
           text: 'Whole books, open to everyone',
           query: const BookQuery(freeOnly: true, sort: BookSort.mostRead),
         ),
         DiscoverList(
           id: 'mystery',
           title: 'Mystery',
           text: 'Most read by others',
           query: const BookQuery(subject: 'mystery', sort: BookSort.mostRead),
         ),
         DiscoverList(
           id: 'science',
           title: 'Science',
           text: 'Most read by others',
           query: const BookQuery(subject: 'science', sort: BookSort.mostRead),
         ),
       ];

  static const _rowLength = 12;

  final BookCatalog catalog;
  final CatalogCache cache;
  final List<DiscoverList> lists;

  bool _isLoading = false;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Fills the rows, stored ones first. One request at a time, as the free
  /// catalog asks for. Returns what went wrong, if anything did.
  Future<String?> load({bool evenIfFresh = false}) async {
    if (_isLoading) return null;
    _isLoading = true;
    final waiting = <DiscoverList>[];
    for (final list in lists) {
      final stored = cache.read(list.id);
      if (stored != null && list.books.isEmpty) {
        list.books.assignAll(stored.books);
      }
      if (evenIfFresh || stored == null || !stored.isFresh) {
        waiting.add(list);
        list.isLoading.value = list.books.isEmpty;
        list.error.value = null;
      }
    }
    Failure? failure;
    for (final list in waiting) {
      if (failure is NetworkFailure || failure is TimeoutFailure) {
        // The other rows would only make the reader wait for the same answer.
        list
          ..isLoading.value = false
          ..error.value = failure!.message;
        continue;
      }
      failure = await _loadList(list) ?? failure;
      if (isClosed) return null;
    }
    _isLoading = false;
    return failure?.message;
  }

  /// Tries one row again.
  Future<void> retry(DiscoverList list) async {
    if (list.isLoading.value) return;
    list
      ..isLoading.value = true
      ..error.value = null;
    await _loadList(list);
  }

  Future<Failure?> _loadList(DiscoverList list) async {
    Failure? failure;
    try {
      final books = switch (list.query) {
        null => await catalog.trending(),
        final query => (await catalog.search(
          query,
          pageSize: _rowLength,
        )).books,
      };
      if (isClosed) return null;
      if (books.isNotEmpty) {
        list.books.assignAll(books);
        unawaited(cache.write(list.id, books));
      }
    } catch (e, st) {
      if (isClosed) return null;
      if (e is! Failure) AppLogger.reportError(e, st, reason: 'row ${list.id}');
      failure = e is Failure ? e : const UnknownFailure();
      list.error.value = failure.message;
    }
    list.isLoading.value = false;
    return failure;
  }

  /// The one text to show when nothing at all could be loaded.
  String? get failure =>
      lists.every((list) => list.books.isEmpty && list.error.value != null)
      ? lists.first.error.value
      : null;
}
