import 'dart:async';

import 'package:book_app/core/catalog/book_catalog.dart';
import 'package:book_app/core/error/failure.dart';
import 'package:book_app/core/library/library_controller.dart';
import 'package:book_app/core/models/book_model.dart';
import 'package:book_app/core/utils/app_logger.dart';
import 'package:get/get.dart';

/// What the page of a book loads besides what the lists already know.
class BookController extends GetxController {
  BookController({
    required this.book,
    required this.catalog,
    required this.library,
  }) : description = (library.entryOf(book.id)?.book ?? book).description.obs;

  final BookModel book;
  final BookCatalog catalog;
  final LibraryController library;

  final RxString description;
  final isLoading = false.obs;
  final error = RxnString();
  final moreByAuthor = <BookModel>[].obs;

  /// The book with the description, so that it is stored with it.
  BookModel get complete => book.copyWith(description: description.value);

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  Future<void> load() async {
    if (description.isEmpty) await _loadDescription();
    if (!isClosed) await _loadMoreByAuthor();
  }

  Future<void> _loadDescription() async {
    isLoading.value = true;
    error.value = null;
    try {
      final text = await catalog.description(book);
      if (isClosed) return;
      description.value = text;
      if (text.isNotEmpty) library.setDescription(book.id, text);
    } catch (e, st) {
      if (isClosed) return;
      if (e is! Failure) AppLogger.reportError(e, st, reason: 'description');
      error.value = (e is Failure ? e : const UnknownFailure()).message;
    }
    isLoading.value = false;
  }

  /// An extra, so it stays away quietly when it cannot be loaded.
  Future<void> _loadMoreByAuthor() async {
    if (book.authors.isEmpty || moreByAuthor.isNotEmpty) return;
    try {
      final found = await catalog.search(
        BookQuery(author: book.authors.first, sort: BookSort.mostRead),
        pageSize: 10,
      );
      if (isClosed) return;
      moreByAuthor.assignAll(found.books.where((other) => other.id != book.id));
    } on Failure catch (e) {
      AppLogger.debug('more by the author: ${e.message}');
    }
  }
}
