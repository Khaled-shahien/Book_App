import 'dart:async';

import 'package:book_app/core/catalog/book_catalog.dart';
import 'package:book_app/core/error/failure.dart';
import 'package:book_app/features/browse/results_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tool/memory_services.dart';
import 'helpers/launch_app.dart';

void main() {
  const query = BookQuery(text: 'book', sort: BookSort.mostRead);

  MemoryCatalog manyBooks() =>
      MemoryCatalog([for (var i = 1; i <= 45; i++) book('Book $i')]);

  Future<ResultsController> start(MemoryCatalog catalog) async {
    final results = ResultsController(catalog: catalog, query: query)..onInit();
    addTearDown(results.onClose);
    await pumpEventQueue();
    return results;
  }

  test('loads page after page until the end', () async {
    final results = await start(manyBooks());
    expect(results.books, hasLength(20));
    expect(results.total.value, 45);

    await results.loadMore();
    await results.loadMore();

    expect(results.books, hasLength(45));
    expect(results.hasMore, isFalse);
    await results.loadMore();
    expect(results.books, hasLength(45));
  });

  test('asks for the next page once, however often it is wanted', () async {
    final catalog = manyBooks();
    final results = await start(catalog);

    final gate = catalog.gate = Completer<void>();
    final loads = [results.loadMore(), results.loadMore()];
    gate.complete();
    await Future.wait(loads);

    expect(results.books, hasLength(40));
    expect(catalog.queries, hasLength(2));
  });

  test('an older answer never replaces a newer one', () async {
    final catalog = MemoryCatalog(testBooks);
    final results = await start(catalog);

    final slow = catalog.gate = Completer<void>();
    final first = results.change(query.copyWith(text: 'emma'));
    catalog.gate = null;
    await results.change(query.copyWith(text: 'dune'));
    slow.complete();
    await first;

    expect(results.books.single.title, 'Dune');
    expect(results.isLoading.value, isFalse);
  });

  test('a page that fails keeps the books and can be tried again', () async {
    final catalog = manyBooks();
    final results = await start(catalog);
    catalog.failure = const NetworkFailure();

    await results.loadMore();
    expect(results.books, hasLength(20));
    expect(results.error.value, contains('offline'));

    // Scrolling on must not send request after request.
    final requests = catalog.queries.length;
    await results.loadMore();
    expect(catalog.queries, hasLength(requests));

    catalog.failure = null;
    await results.retry();
    expect(results.books, hasLength(40));
    expect(results.error.value, isNull);
  });

  test('the same query does not load again', () async {
    final catalog = MemoryCatalog(testBooks);
    final results = await start(catalog);

    await results.change(query.copyWith());

    expect(catalog.queries, hasLength(1));
  });
}
