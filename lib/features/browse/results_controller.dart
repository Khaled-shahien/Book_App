import 'dart:async';

import 'package:book_app/core/catalog/book_catalog.dart';
import 'package:book_app/core/error/failure.dart';
import 'package:book_app/core/models/book_model.dart';
import 'package:book_app/core/utils/app_logger.dart';
import 'package:dio/dio.dart';
import 'package:get/get.dart';

/// The books found for one query, page after page.
class ResultsController extends GetxController {
  ResultsController({required this.catalog, required BookQuery query})
    : _query = Rx(query);

  final BookCatalog catalog;
  final Rx<BookQuery> _query;

  final books = <BookModel>[].obs;
  final total = 0.obs;
  final isLoading = false.obs;

  /// Why the first page, or the next one, did not come.
  final error = RxnString();

  int? _next;
  CancelToken? _request;

  BookQuery get query => _query.value;

  bool get hasMore => _next != null;

  @override
  void onInit() {
    super.onInit();
    unawaited(reload());
  }

  @override
  void onClose() {
    _request?.cancel();
    super.onClose();
  }

  Future<void> change(BookQuery query) async {
    if (query == this.query) return;
    _query.value = query;
    await reload();
  }

  Future<void> reload() {
    books.clear();
    total.value = 0;
    _next = 1;
    return _load(1);
  }

  /// Called when the end of the list comes near.
  Future<void> loadMore() async {
    final next = _next;
    if (next == null || isLoading.value || error.value != null) return;
    await _load(next);
  }

  Future<void> retry() => _load(_next ?? 1);

  Future<void> _load(int page) async {
    // An older answer must never replace a newer one.
    _request?.cancel();
    final request = _request = CancelToken();
    error.value = null;
    isLoading.value = true;
    try {
      final result = await catalog.search(
        query,
        page: page,
        cancelToken: request,
      );
      if (request != _request || isClosed) return;
      final known = {for (final book in books) book.id};
      books.addAll(result.books.where((book) => known.add(book.id)));
      total.value = result.total;
      _next = result.next;
    } catch (e, st) {
      if (request != _request || isClosed) return;
      if (e is! Failure) AppLogger.reportError(e, st, reason: 'search');
      error.value = (e is Failure ? e : const UnknownFailure()).message;
    }
    isLoading.value = false;
  }
}
