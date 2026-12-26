import 'package:book_app/core/catalog/catalog_cache.dart';
import 'package:book_app/core/error/failure.dart';
import 'package:book_app/features/discover/discover_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../tool/memory_services.dart';
import 'helpers/launch_app.dart';

void main() {
  late SharedPreferences prefs;
  late MemoryCatalog catalog;
  late DateTime clock;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    catalog = MemoryCatalog(testBooks);
    clock = today;
  });

  Future<DiscoverController> start() async {
    final discover = DiscoverController(
      catalog: catalog,
      cache: CatalogCache(prefs, now: () => clock),
      now: () => clock,
    )..onInit();
    await pumpEventQueue();
    return discover;
  }

  test('does not wait for every row when the catalog is too slow', () async {
    catalog.failure = const TimeoutFailure();

    final discover = await start();

    expect(catalog.queries, isEmpty, reason: 'only the first row was tried');
    expect(discover.lists.last.error.value, const TimeoutFailure().message);
  });

  test('fills the rows and keeps them for the next start', () async {
    final first = await start();
    expect(first.lists.first.books, isNotEmpty);
    final requests = catalog.queries.length;

    final second = await start();

    expect(second.lists.first.books, isNotEmpty);
    expect(catalog.queries, hasLength(requests));
  });

  test('shows old books at once and new ones when they come', () async {
    await start();
    clock = today.add(const Duration(hours: 7));
    final requests = catalog.queries.length;

    await start();

    expect(catalog.queries.length, greaterThan(requests));
  });

  test('shows stored books without a connection', () async {
    await start();
    clock = today.add(const Duration(days: 40));
    catalog.failure = const NetworkFailure();

    final discover = await start();

    expect(discover.lists.first.books, isNotEmpty);
    expect(discover.failure, isNull);
    expect(await discover.load(evenIfFresh: true), contains('offline'));
  });

  test('asks once, not for every row, without a connection', () async {
    catalog.failure = const NetworkFailure();

    final discover = await start();

    expect(discover.failure, contains('offline'));
    expect(catalog.queries, isEmpty, reason: 'only the first row was tried');
    expect(
      discover.lists.map((list) => list.isLoading.value),
      everyElement(isFalse),
    );
  });

  test('one row that fails can be tried again alone', () async {
    final discover = await start();
    final row = discover.lists[1];
    row.books.clear();
    catalog.failure = const TimeoutFailure();
    await discover.retry(row);
    expect(row.error.value, contains('too long'));

    catalog.failure = null;
    await discover.retry(row);

    expect(row.error.value, isNull);
    expect(row.books, isNotEmpty);
  });

  test('a stored list that cannot be read is loaded again', () async {
    await prefs.setString('catalog_v1_trending', '{"at": 1, "books": 7}');

    expect((await start()).lists.first.books, isNotEmpty);
  });
}
