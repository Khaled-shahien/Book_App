import 'dart:convert';

import 'package:book_app/core/library/library_controller.dart';
import 'package:book_app/core/library/library_entry.dart';
import 'package:book_app/core/library/library_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../tool/memory_services.dart';
import 'helpers/launch_app.dart';

const guest = LibraryController.guest;

void main() {
  final emma = book('Emma');
  final dune = book('Dune', author: 'Frank Herbert');

  late LibraryStore store;
  late MemoryLibrary remote;
  late DateTime clock;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = LibraryStore(await SharedPreferences.getInstance());
    remote = MemoryLibrary();
    clock = today;
  });

  Future<LibraryController> open(String owner) async {
    final library = LibraryController(
      store: store,
      remote: remote,
      now: () => clock,
      retryAfter: const Duration(milliseconds: 20),
    );
    addTearDown(library.onClose);
    await library.open(owner);
    await pumpEventQueue();
    return library;
  }

  Future<List<LibraryEntry>> stored(String owner) async {
    await pumpEventQueue();
    return (await store.read(owner)).entries;
  }

  group('a book', () {
    test('goes from plan to page to finished', () async {
      final library = await open(guest);

      library.setStatus(emma, ReadingStatus.wantToRead);
      expect(library.entryOf(emma.id)!.startedAt, isNull);

      library
        ..setStatus(emma, ReadingStatus.reading)
        ..setPage(emma.id, 150);
      expect(library.entryOf(emma.id)!.startedAt, today);
      expect(library.entryOf(emma.id)!.progress, 0.5);

      clock = today.add(const Duration(days: 2));
      library.setStatus(emma, ReadingStatus.finished);
      final entry = library.entryOf(emma.id)!;
      expect(entry.finishedAt, clock);
      expect(entry.page, 300);
      expect((await stored(guest)).single.toJson(), entry.toJson());
    });

    test('read again starts at the first page, with a new date', () async {
      final library = await open(guest)
        ..setStatus(emma, ReadingStatus.finished)
        ..setRating(emma.id, 5);
      clock = today.add(const Duration(days: 30));

      library.setStatus(emma, ReadingStatus.reading);

      final entry = library.entryOf(emma.id)!;
      expect(entry.page, 0);
      expect(entry.startedAt, clock);
      expect(entry.finishedAt, isNull);
      expect(entry.myRating, 5);
      expect(library.finishedIn(2026), isEmpty);
    });

    test('can be another edition with other pages', () async {
      final library = await open(guest)
        ..setStatus(emma, ReadingStatus.reading)
        ..setPage(emma.id, 200, pages: 400);

      expect(library.entryOf(emma.id)!.progress, 0.5);
    });

    test('keeps a long note in any script whole', () async {
      final library = await open(guest)
        ..setStatus(emma, ReadingStatus.finished);
      // A letter with its vowel sign counts as one for the reader.
      final note = 'ب\u064E' * 2000;

      library.setNote(emma.id, note);

      expect((await stored(guest)).single.note, note);
    });

    test('with an impossible length can still be stored', () async {
      final library = await open(guest);
      library.setStatus(
        book('Endless', pages: 9000000),
        ReadingStatus.finished,
      );

      // The limit of firestore.rules.
      final json = (await stored(guest)).single.toJson();
      expect(json['page'], lessThanOrEqualTo(100000));
    });

    test('that is only to be bought waits on the shelf once bought', () async {
      final library = await open(guest)
        ..setToBuy(emma, toBuy: true);
      expect(library.entryOf(emma.id)!.status, isNull);

      library.markBought(emma.id);

      expect(library.toBuy, isEmpty);
      expect(library.withStatus(ReadingStatus.wantToRead), hasLength(1));
    });

    test('leaves when it is neither on a shelf nor to be bought', () async {
      final library = await open(guest)
        ..setToBuy(emma, toBuy: true)
        ..setToBuy(emma, toBuy: false)
        ..setStatus(dune, ReadingStatus.reading)
        ..setStatus(dune, null);

      expect(library.entries, isEmpty);
      expect(await stored(guest), isEmpty);
    });

    test('that was removed can be brought back whole', () async {
      final library = await open(guest)
        ..setStatus(emma, ReadingStatus.finished)
        ..setNote(emma.id, '  Clever.  ');
      final entry = library.entryOf(emma.id)!;
      expect(entry.note, 'Clever.');

      final undo = library.undoTo(entry);
      library.remove(emma.id);
      expect(library.entryOf(emma.id), isNull);
      undo();

      expect(library.entryOf(emma.id)!.note, 'Clever.');
      expect(library.entryOf(emma.id)!.status, ReadingStatus.finished);
    });
  });

  test('an undo does not reach into the library of someone else', () async {
    final library = await open('sara')
      ..setStatus(emma, ReadingStatus.reading);
    final undo = library.undoTo(library.entryOf(emma.id)!);
    library.remove(emma.id);

    await library.open(guest);
    undo();

    expect(library.entries, isEmpty);
  });

  test('the goal counts books finished in the year', () async {
    final library = await open(guest)
      ..setGoal(2026, 12)
      ..setStatus(emma, ReadingStatus.finished)
      ..setStatus(dune, ReadingStatus.finished)
      ..setFinishedAt(dune.id, DateTime(2025, 12, 31));

    expect(library.finishedIn(2026).map((entry) => entry.book), [emma]);
    expect(library.goalFor(2026), 12);

    library.setGoal(2026, 0);
    expect(library.goalFor(2026), 0);
  });

  group('signing in', () {
    test('takes the books of the guest into the account', () async {
      final library = await open(guest)
        ..setStatus(emma, ReadingStatus.reading)
        ..setGoal(2026, 10);

      await library.open('sara');
      await pumpEventQueue();

      expect(library.entries.single.book.title, 'Emma');
      expect(library.goalFor(2026), 10);
      expect(remote.books['sara']!.keys, [emma.id]);
      expect(await stored(guest), isEmpty);
    });

    test('loses nothing when both know a book', () async {
      await store.write(
        'sara',
        StoredLibrary(
          entries: [
            entryFor(
              emma,
              status: ReadingStatus.finished,
              myRating: 5,
              note: 'Loved it',
              updatedAt: today.subtract(const Duration(days: 9)),
            ),
          ],
        ),
      );
      final library = await open(guest)
        ..setToBuy(emma, toBuy: true);

      await library.open('sara');

      final entry = library.entries.single;
      expect(entry.status, ReadingStatus.finished);
      expect(entry.toBuy, isTrue);
      expect(entry.myRating, 5);
      expect(entry.note, 'Loved it');
    });

    test('on a new phone meets what the account knows about a book', () async {
      remote.put(
        'sara',
        entryFor(
          emma,
          status: ReadingStatus.finished,
          page: 300,
          myRating: 5,
          note: 'Loved it',
          finishedAt: DateTime(2026, 3),
          updatedAt: today.subtract(const Duration(days: 9)),
        ),
      );
      final library = await open(guest)
        ..setStatus(emma, ReadingStatus.wantToRead)
        ..setNote(emma.id, 'Again?')
        ..setStatus(dune, ReadingStatus.reading);

      await library.open('sara');
      await pumpEventQueue();

      for (final entry in [
        library.entryOf(emma.id)!,
        remote.books['sara']![emma.id]!,
      ]) {
        expect(entry.status, ReadingStatus.finished);
        expect(entry.myRating, 5);
        expect(entry.finishedAt, DateTime(2026, 3));
        expect(entry.note, 'Loved it\n\nAgain?');
      }
      expect(remote.books['sara']![dune.id], isNotNull);
    });

    test('without a connection meets the account later', () async {
      remote
        ..put('sara', entryFor(emma, myRating: 5, note: 'Loved it'))
        ..isOffline = true;
      clock = today.add(const Duration(days: 1));
      final library = await open(guest)
        ..setStatus(emma, ReadingStatus.reading);
      await library.open('sara');
      library.setPage(emma.id, 40);
      await pumpEventQueue();

      // The app is closed and opened again in between.
      library.onClose();
      final again = await open('sara');
      remote.isOffline = false;
      await pumpEventQueue();

      for (final entry in [
        again.entryOf(emma.id)!,
        remote.books['sara']![emma.id]!,
      ]) {
        expect(entry.page, 40);
        expect(entry.status, ReadingStatus.reading);
        expect(entry.myRating, 5);
        expect(entry.note, 'Loved it');
      }
    });

    test('keeps the part of the guest when another clock runs ahead', () async {
      await store.write(
        'sara',
        StoredLibrary(
          entries: [
            entryFor(
              emma,
              status: ReadingStatus.finished,
              updatedAt: today.add(const Duration(days: 2)),
            ),
          ],
        ),
      );
      remote.put('sara', (await store.read('sara')).entries.single);
      final library = await open(guest)
        ..setToBuy(emma, toBuy: true);

      await library.open('sara');
      await pumpEventQueue();

      expect(library.entryOf(emma.id)!.toBuy, isTrue);
      expect(remote.books['sara']![emma.id]!.toBuy, isTrue);
    });

    test('and out again shows each person only their own', () async {
      final library = await open('sara')
        ..setStatus(emma, ReadingStatus.reading);

      await library.open(guest);
      expect(library.entries, isEmpty);
      expect(library.syncState, SyncState.phoneOnly);
      library.setStatus(dune, ReadingStatus.wantToRead);

      await library.open('omar');
      expect(library.entries.single.book.title, 'Dune');
      expect(remote.books['sara']!.keys, [emma.id]);
    });

    test('keeps a change made while the account opens', () async {
      final library = await open(guest)
        ..setStatus(emma, ReadingStatus.reading);
      await pumpEventQueue();

      final opening = library.open('sara');
      library.setPage(emma.id, 77);
      await opening;

      expect(library.entryOf(emma.id)!.page, 77);
    });
  });

  group('the copy of the account', () {
    final earlier = today.subtract(const Duration(days: 1));
    final later = today.add(const Duration(days: 1));

    test('brings the books of another phone', () async {
      remote.put('sara', entryFor(dune, page: 40));

      final library = await open('sara');

      expect(library.entries.single.page, 40);
      expect(library.syncState, SyncState.saved);
      expect((await stored('sara')).single.page, 40);
    });

    test('gets what it lacks or has only in an older state', () async {
      remote.put('sara', entryFor(dune, page: 1, updatedAt: earlier));
      await store.write(
        'sara',
        StoredLibrary(entries: [entryFor(emma), entryFor(dune, page: 2)]),
      );

      await open('sara');

      expect(remote.books['sara']!.keys, containsAll([emma.id, dune.id]));
      expect(remote.books['sara']![dune.id]!.page, 2);
    });

    test('wins with the newer change, also when it comes later', () async {
      final library = await open('sara')
        ..setStatus(emma, ReadingStatus.reading);

      remote.put('sara', entryFor(emma, page: 9, updatedAt: earlier));
      await pumpEventQueue();
      expect(library.entryOf(emma.id)!.page, 0);

      remote.put('sara', entryFor(emma, page: 99, updatedAt: later));
      await pumpEventQueue();
      expect(library.entryOf(emma.id)!.page, 99);
    });

    test(
      'takes a change made after one from a phone that runs ahead',
      () async {
        remote.put('sara', entryFor(emma, page: 5, updatedAt: later));
        final library = await open('sara');

        library.setPage(emma.id, 50);
        await pumpEventQueue();

        expect(library.entryOf(emma.id)!.page, 50);
        expect(remote.books['sara']![emma.id]!.page, 50);
      },
    );

    test('learns that a book was removed', () async {
      final library = await open('sara')
        ..setStatus(emma, ReadingStatus.reading);
      await pumpEventQueue();

      library.remove(emma.id);
      await pumpEventQueue();

      expect(remote.books['sara']![emma.id]!.removed, isTrue);
      expect((await open('sara')).entries, isEmpty);
    });

    test('is repaired after an old change arrives late', () async {
      final library = await open('sara')
        ..setStatus(emma, ReadingStatus.reading)
        ..setPage(emma.id, 200);
      await pumpEventQueue();

      // Another phone was offline and sends what it wrote before.
      remote.put('sara', entryFor(emma, page: 10, updatedAt: earlier));
      await pumpEventQueue();

      expect(library.entryOf(emma.id)!.page, 200);
      expect(remote.books['sara']![emma.id]!.page, 200);
    });

    test('is not asked again and again when it refuses', () async {
      final library = await open('sara')
        ..setStatus(emma, ReadingStatus.reading);
      await pumpEventQueue();
      remote
        ..isRefusing = true
        ..saves = 0;
      library.setPage(emma.id, 5);
      await pumpEventQueue();

      for (var i = 0; i < 5; i++) {
        remote.put('sara', entryFor(dune, page: i));
        await pumpEventQueue();
      }

      expect(library.syncState, SyncState.refused);
      expect(remote.saves, lessThanOrEqualTo(2));
    });

    test(
      'does not get books back that were deleted with the account',
      () async {
        final library = await open('sara')
          ..setStatus(emma, ReadingStatus.reading)
          ..setStatus(dune, ReadingStatus.reading);
        await pumpEventQueue();

        // The account is being deleted on another phone.
        remote.books['sara']!.remove(emma.id);
        remote.put('sara', remote.books['sara']![dune.id]!);
        await pumpEventQueue();

        expect(remote.books['sara']!.keys, [dune.id]);
        expect(library.entries, hasLength(2));
      },
    );

    test('lets books of version 1.0.0 meet what it knows', () async {
      remote.put(
        'sara',
        entryFor(emma, status: ReadingStatus.finished, note: 'Loved it'),
      );
      SharedPreferences.setMockInitialValues({
        'saved_v1_sara': jsonEncode([
          {'id': emma.id, 'title': 'Emma'},
          {'id': dune.id, 'title': 'Dune'},
        ]),
      });
      store = LibraryStore(
        await SharedPreferences.getInstance(),
        now: () => later,
      );
      clock = later;

      final library = await open('sara');

      expect(library.entryOf(emma.id)!.status, ReadingStatus.finished);
      expect(remote.books['sara']![emma.id]!.note, 'Loved it');
      expect(remote.books['sara']![dune.id], isNotNull);
    });

    test('is not needed to read and write', () async {
      remote.isOffline = true;

      final library = await open('sara')
        ..setStatus(emma, ReadingStatus.reading);

      expect(library.syncState, SyncState.waiting);
      expect((await stored('sara')).single.book.title, 'Emma');
    });

    test('may refuse books: they stay on the phone, and it says so', () async {
      remote.isRefusing = true;

      final library = await open('sara')
        ..setStatus(emma, ReadingStatus.reading);
      await pumpEventQueue();

      expect(library.syncState, SyncState.refused);
      expect((await stored('sara')).single.book.title, 'Emma');
    });

    test('is heard again after the connection broke', () async {
      final library = await open('sara');
      remote.breakStreams(Exception('gone'));
      await pumpEventQueue();
      expect(library.syncState, SyncState.waiting);

      await Future<void>.delayed(const Duration(milliseconds: 60));
      remote.put('sara', entryFor(emma));
      await pumpEventQueue();

      expect(library.syncState, SyncState.saved);
      expect(library.entries, hasLength(1));
    });
  });

  test('forgetting an account removes its books from the phone', () async {
    final library = await open('sara')
      ..setStatus(emma, ReadingStatus.reading);

    await library.forget('sara');

    expect(library.entries, isEmpty);
    expect(await stored('sara'), isEmpty);
  });
}
