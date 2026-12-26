import 'dart:convert';

import 'package:book_app/core/library/library_entry.dart';
import 'package:book_app/core/library/library_store.dart';
import 'package:book_app/core/models/book_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/launch_app.dart';

void main() {
  late SharedPreferences prefs;

  Future<LibraryStore> store([Map<String, Object> stored = const {}]) async {
    SharedPreferences.setMockInitialValues(stored);
    prefs = await SharedPreferences.getInstance();
    return LibraryStore(prefs, now: () => today);
  }

  /// A book exactly as version 1.0.0 wrote it.
  Map<String, Object> old(String id, String title) => {
    'id': id,
    'title': title,
    'authors': 'Jane Austen',
    'thumbnail': 'https://books.google.com/$id.jpg',
    'description': 'No Description',
    'publishedDate': '1815-12-23',
    'category': 'Fiction',
    'rating': 0.0,
    'ratingsCount': 0,
    'pageCount': 474,
    'isFree': true,
  };

  test('a library is read back as it was', () async {
    final library = await store();
    final entry = entryFor(
      book('Emma'),
      status: ReadingStatus.finished,
      toBuy: true,
      page: 300,
      myRating: 4,
      note: 'سطر عربي',
      finishedAt: DateTime(2026, 3, 4),
    );

    await library.write(
      'sara',
      StoredLibrary(entries: [entry], goals: const {2026: 12}),
    );
    final read = await library.read('sara');

    expect(read.entries.single.toJson(), entry.toJson());
    expect(read.goals, {2026: 12});
    expect((await library.read('omar')).entries, isEmpty);
  });

  group('the lists of version 1.0.0', () {
    test('become shelves, without losing a book', () async {
      final library = await store({
        'saved_v1_sara': jsonEncode([old('a', 'Emma'), old('b', 'Persuasion')]),
        'cart_v1_sara': jsonEncode([old('b', 'Persuasion'), old('c', 'Dune')]),
      });

      final entries = (await library.read('sara')).entries;

      expect(
        [for (final e in entries) (e.book.title, e.status, e.toBuy)],
        [
          ('Emma', ReadingStatus.wantToRead, false),
          ('Persuasion', ReadingStatus.wantToRead, true),
          ('Dune', null, true),
        ],
      );
      expect(entries.first.book.source, BookSource.googleBooks);
    });

    test('are moved once, so a removed book does not come back', () async {
      final library = await store({
        'saved_v1_sara': jsonEncode([old('a', 'Emma')]),
      });

      await library.read('sara');
      expect(prefs.containsKey('saved_v1_sara'), isFalse);
      await library.write('sara', const StoredLibrary());

      expect((await library.read('sara')).entries, isEmpty);
    });

    test('stay with their own account', () async {
      final library = await store({
        'saved_v1_sara': jsonEncode([old('a', 'Emma')]),
      });

      expect((await library.read('omar')).entries, isEmpty);
      expect((await library.read('sara')).entries, hasLength(1));
    });

    test('may be broken', () async {
      final library = await store({
        'saved_v1_sara': 'nonsense',
        'cart_v1_sara': jsonEncode([old('a', 'Emma'), 'nonsense', <String>[]]),
      });

      expect((await library.read('sara')).entries.single.book.title, 'Emma');
    });
  });

  test('a library that cannot be read is put aside, not overwritten', () async {
    final library = await store({'library_v1_sara': '{"entries": [{'});

    expect((await library.read('sara')).entries, isEmpty);
    await library.write('sara', const StoredLibrary());

    expect(prefs.getString('library_v1_sara_unreadable'), '{"entries": [{');
  });

  test('one broken book does not hide the others', () async {
    final library = await store({
      'library_v1_sara': jsonEncode({
        'entries': [
          {'book': 'nonsense'},
          entryFor(book('Emma')).toJson(),
          7,
        ],
        'goals': {'2026': 5, 'x': 1, '2027': 'many'},
      }),
    });

    final read = await library.read('sara');

    expect(read.entries.single.book.title, 'Emma');
    expect(read.goals, {2026: 5});
  });

  test('deleting leaves nothing of the account, and only of it', () async {
    final library = await store({
      'library_v1_sara': jsonEncode({
        'entries': <Object>[],
        'goals': <String, int>{},
      }),
      'library_v1_sara_unreadable': 'x',
      'saved_v1_sara': '[]',
      'cart_v1_sara': '[]',
      'library_v1_omar': '{}',
    });

    await library.delete('sara');

    expect(prefs.getKeys(), {'library_v1_omar'});
  });
}
