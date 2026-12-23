import 'package:book_app/core/storage/book_shelf.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('books survive a restart with their details', () async {
    final first = BookShelf('saved');
    await first.open('sara');
    first.add(book(id: 'a', free: true));
    await pumpEventQueue();

    final second = BookShelf('saved');
    await second.open('sara');

    final restored = second.items.single;
    expect(restored.id, 'a');
    expect(restored.title, 'Clean Code');
    expect(restored.authors, 'Robert C. Martin');
    expect(restored.rating, 4);
    expect(restored.isFree, isTrue);
  });

  test('accounts do not see each other and logout keeps the books', () async {
    final shelf = BookShelf('cart');
    await shelf.open('sara');
    shelf.add(book(id: 'a'));
    await pumpEventQueue();

    shelf.close();
    expect(shelf.items, isEmpty);
    await shelf.open('omar');
    expect(shelf.items, isEmpty);

    shelf.close();
    await shelf.open('sara');
    expect(shelf.items.single.id, 'a');
  });

  test('clear erases the stored copy', () async {
    final shelf = BookShelf('cart');
    await shelf.open('sara');
    shelf
      ..add(book(id: 'a'))
      ..clear();
    await pumpEventQueue();

    await shelf.open('sara');
    expect(shelf.items, isEmpty);
  });

  test('a book added while the shelf is loading is kept', () async {
    final first = BookShelf('saved');
    await first.open('u1');
    first.add(book(id: 'old'));
    await pumpEventQueue();

    final second = BookShelf('saved');
    final opening = second.open('u1');
    second.add(book(id: 'new'));
    await opening;

    expect(second.items.map((b) => b.id), ['old', 'new']);
  });

  test('damaged storage opens as an empty shelf', () async {
    for (final value in ['not json', '{}', '[1, {"title": "no id"}]']) {
      SharedPreferences.setMockInitialValues({'cart_v1_sara': value});
      final shelf = BookShelf('cart');
      await shelf.open('sara');
      expect(shelf.items, isEmpty, reason: value);
    }
  });

  test('preview link points at the book on Google Books', () {
    expect(
      book(id: 'x/1').googleBooksUrl.toString(),
      'https://books.google.com/books?id=x%2F1',
    );
  });
}
