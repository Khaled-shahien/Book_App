import 'dart:async';

import 'package:book_app/core/library/library_entry.dart';
import 'package:book_app/core/library/library_remote.dart';
import 'package:book_app/core/library/library_store.dart';
import 'package:book_app/core/models/book_model.dart';
import 'package:book_app/core/utils/app_logger.dart';
import 'package:get/get.dart';

/// Where the books of the reader are kept besides this phone.
enum SyncState {
  /// Nobody is signed in.
  phoneOnly,

  /// Waiting for the server, for example without a connection.
  waiting,

  /// The account has every book.
  saved,

  /// The server does not accept books for this account.
  refused,
}

/// The library of the person using the app.
///
/// The copy on the phone is always complete and always answers first. With an
/// account, the books are also kept online: for every book the newest change
/// wins, whichever phone it came from.
class LibraryController extends GetxController {
  LibraryController({
    required this.store,
    this.remote,
    this.now = DateTime.now,
    this.retryAfter = const Duration(seconds: 30),
  });

  /// Owner of the books of someone who has not signed in.
  static const guest = 'guest';

  /// How long other devices can still learn that a book was removed.
  static const _removalMemory = Duration(days: 180);

  final LibraryStore store;
  final LibraryRemote? remote;
  final DateTime Function() now;
  final Duration retryAfter;

  final _entries = <String, LibraryEntry>{}.obs;
  final _goals = <int, int>{}.obs;
  final _syncState = SyncState.phoneOnly.obs;

  /// See [StoredLibrary.unmet]. These wait for the first answer of the server
  /// instead of being sent, or they would replace what is there.
  final _unmet = <String>{};

  String _owner = guest;
  bool _isOpen = false;
  int _opening = 0;
  StreamSubscription<RemoteBooks>? _changes;
  Timer? _retry;
  Future<void> _writing = Future.value();

  SyncState get syncState => _syncState.value;

  /// All books, the one changed last first.
  List<LibraryEntry> get entries =>
      _entries.values.where((entry) => !entry.removed).toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  List<LibraryEntry> withStatus(ReadingStatus status) =>
      entries.where((entry) => entry.status == status).toList();

  List<LibraryEntry> get toBuy =>
      entries.where((entry) => entry.toBuy).toList();

  LibraryEntry? entryOf(String bookId) {
    final entry = _entries[bookId];
    return entry == null || entry.removed ? null : entry;
  }

  List<LibraryEntry> finishedIn(int year) =>
      withStatus(ReadingStatus.finished)
          .where((entry) => entry.finishedAt?.year == year)
          .toList();

  int goalFor(int year) => _goals[year] ?? 0;

  // Opening and closing.

  /// Shows the books of [owner]. Books collected before signing in join the
  /// account.
  Future<void> open(String owner) async {
    final opening = ++_opening;
    _stopSync();
    await _writing;
    final own = await store.read(owner);
    var collected = owner == guest
        ? const StoredLibrary()
        : await store.read(guest);
    if (opening != _opening || isClosed) return;
    if (_isOpen && _owner == guest && owner != guest) {
      // What the guest changed while the stored books were being read.
      collected = StoredLibrary(
        entries: _entries.values.toList(),
        goals: Map.of(_goals),
      );
    }

    final oldest = now().subtract(_removalMemory);
    final all = {
      for (final entry in own.entries)
        if (!entry.removed || entry.updatedAt.isAfter(oldest)) entry.id: entry,
    };
    for (final entry in collected.entries) {
      if (entry.removed) continue;
      final known = all[entry.id];
      all[entry.id] = known == null || known.removed
          ? entry
          : _join(known, entry);
    }
    _owner = owner;
    _isOpen = true;
    _unmet
      ..clear()
      ..addAll(
        {
          ...own.unmet,
          if (owner != guest) ...collected.entries.map((entry) => entry.id),
        }.where(all.containsKey),
      );
    _goals.assignAll({...collected.goals, ...own.goals});
    _entries.assignAll(all);
    if (collected.entries.isNotEmpty || collected.goals.isNotEmpty) {
      // Only after the account has them may the guest lose them.
      if (await _write()) await store.delete(guest);
      if (opening != _opening || isClosed) return;
    }
    if (owner != guest && remote != null) _startSync();
  }

  /// Removes everything this phone keeps for [owner].
  Future<void> forget(String owner) async {
    if (owner == _owner) {
      ++_opening;
      _stopSync();
      _entries.clear();
      _goals.clear();
      _unmet.clear();
    }
    await _writing;
    await store.delete(owner);
  }

  LibraryEntry _join(LibraryEntry a, LibraryEntry b) {
    final (newer, older) = a.updatedAt.isAfter(b.updatedAt) ? (a, b) : (b, a);
    return newer
        .joinedWith(older)
        .copyWith(updatedAt: _timeAfter(newer.updatedAt));
  }

  /// Now, or just after [previous] when that came from a phone whose clock
  /// runs ahead: a change must win over the one it was made on top of.
  DateTime _timeAfter(DateTime? previous) {
    final time = now();
    return previous != null && !time.isAfter(previous)
        ? previous.add(const Duration(milliseconds: 1))
        : time;
  }

  // Changes made by the reader.

  /// Puts [book] on a shelf. A null [status] takes it off, and the book
  /// leaves the library unless it is still to be bought.
  void setStatus(BookModel book, ReadingStatus? status) {
    final entry = _entryFor(book);
    if (entry.status == status) return;
    final time = now();
    _change(switch (status) {
      null when !entry.toBuy => entry.copyWith(removed: true),
      ReadingStatus.reading => entry.copyWith(
        status: () => status,
        startedAt: () => entry.status == ReadingStatus.finished
            ? time
            : entry.startedAt ?? time,
        finishedAt: () => null,
        // Reading it again starts at the first page.
        page: entry.status == ReadingStatus.finished ? 0 : entry.page,
      ),
      ReadingStatus.finished => entry.copyWith(
        status: () => status,
        finishedAt: () => time,
        page: book.pageCount > 0 ? book.pageCount : entry.page,
      ),
      _ => entry.copyWith(status: () => status, finishedAt: () => null),
    });
  }

  void setToBuy(BookModel book, {required bool toBuy}) {
    final entry = _entryFor(book);
    if (entry.toBuy == toBuy) return;
    _change(
      entry.copyWith(toBuy: toBuy, removed: !toBuy && entry.status == null),
    );
  }

  /// Takes a book off the list to buy. A book that was only there now stands
  /// on the shelf, waiting to be read.
  void markBought(String bookId) => _edit(
    bookId,
    (entry) => entry.copyWith(
      toBuy: false,
      status: () => entry.status ?? ReadingStatus.wantToRead,
    ),
  );

  /// [pages] is the length of the reader's own copy, when it is another
  /// edition than the one in the catalog.
  void setPage(String bookId, int page, {int? pages}) => _edit(
    bookId,
    (entry) => entry.copyWith(
      page: page.clamp(0, 100000),
      book: entry.book.copyWith(pageCount: pages?.clamp(0, 100000)),
    ),
  );

  void setRating(String bookId, int stars) =>
      _edit(bookId, (entry) => entry.copyWith(myRating: stars.clamp(0, 5)));

  void setNote(String bookId, String note) => _edit(
    bookId,
    (entry) => entry.copyWith(note: LibraryEntry.limitNote(note.trim())),
  );

  void setFinishedAt(String bookId, DateTime day) =>
      _edit(bookId, (entry) => entry.copyWith(finishedAt: () => day));

  /// Keeps the longer description that the book's own page has.
  void setDescription(String bookId, String description) {
    final entry = entryOf(bookId);
    if (entry == null || entry.book.description == description) return;
    // Not a change by the reader, so the time stays as it is.
    _entries[bookId] = entry.copyWith(
      book: entry.book.copyWith(description: description),
    );
    unawaited(_write());
  }

  void remove(String bookId) =>
      _edit(bookId, (entry) => entry.copyWith(removed: true));

  /// Brings [entry] back as it is now, whatever changes until then. Does
  /// nothing once the library belongs to someone else.
  void Function() undoTo(LibraryEntry entry) {
    final owner = _owner;
    return () {
      if (_owner == owner) _change(entry.copyWith(removed: false));
    };
  }

  /// Zero removes the goal.
  void setGoal(int year, int books) {
    if (books <= 0) {
      _goals.remove(year);
    } else {
      _goals[year] = books;
    }
    unawaited(_write());
  }

  LibraryEntry _entryFor(BookModel book) {
    final time = now();
    return entryOf(book.id) ??
        LibraryEntry(book: book, addedAt: time, updatedAt: time);
  }

  void _edit(String bookId, LibraryEntry Function(LibraryEntry) change) {
    final entry = entryOf(bookId);
    if (entry != null) _change(change(entry));
  }

  void _change(LibraryEntry changed) {
    final entry = changed.copyWith(
      updatedAt: _timeAfter(_entries[changed.id]?.updatedAt),
    );
    if (entry.removed && _owner == guest) {
      _entries.remove(entry.id);
    } else {
      _entries[entry.id] = entry;
    }
    unawaited(_write());
    if (_changes != null && !_unmet.contains(entry.id)) _send([entry]);
  }

  Future<bool> _write() {
    final owner = _owner;
    final library = StoredLibrary(
      entries: _entries.values.toList(),
      goals: Map.of(_goals),
      unmet: Set.of(_unmet),
    );
    final result = _writing.then((_) async {
      try {
        return await store.write(owner, library);
      } catch (e, st) {
        AppLogger.reportError(e, st, reason: 'library was not stored');
        return false;
      }
    });
    _writing = result;
    return result;
  }

  // The copy of the account.

  void _startSync() {
    final owner = _owner;
    var serverAnswered = false;
    // The state of the server over which a book was last sent again. A server
    // that keeps refusing a book is not asked without end.
    final repaired = <String, (DateTime, DateTime?)>{};
    _syncState.value = SyncState.waiting;
    _changes = remote!
        .watch(owner)
        .listen(
          (books) {
            final known = {for (final entry in books.entries) entry.id: entry};
            if (books.isFromServer) _meet(known);
            _receive(books.entries);
            if (!books.isFromServer) {
              _syncState.value = SyncState.waiting;
              return;
            }
            // Later the account may lack a book because it is being deleted
            // on another phone. An older state can come at any time, from a
            // phone that was offline.
            final outdated = [
              for (final entry in _entries.values)
                if (known[entry.id] case final there
                    when there == null
                        ? !serverAnswered
                        : there.updatedAt.isBefore(entry.updatedAt))
                  if (repaired[entry.id] != (entry.updatedAt, there?.updatedAt))
                    entry,
            ];
            serverAnswered = true;
            for (final entry in outdated) {
              repaired[entry.id] = (
                entry.updatedAt,
                known[entry.id]?.updatedAt,
              );
            }
            _send(outdated);
            if (_syncState.value != SyncState.refused) {
              _syncState.value = SyncState.saved;
            }
          },
          // An error ends the stream for good.
          onError: (Object error, StackTrace stackTrace) {
            _stopSync();
            if (error is LibraryRefused) {
              _syncState.value = SyncState.refused;
              return;
            }
            AppLogger.reportError(error, stackTrace, reason: 'library sync');
            _syncState.value = SyncState.waiting;
            _retry = Timer(retryAfter, () {
              if (_owner == owner && !isClosed) _startSync();
            });
          },
        );
  }

  /// Joins the books that were collected without the account with what the
  /// server knows about them.
  void _meet(Map<String, LibraryEntry> known) {
    if (_unmet.isEmpty) return;
    for (final id in _unmet) {
      final (mine, there) = (_entries[id], known[id]);
      if (mine == null || mine.removed) continue;
      if (there == null || there.removed) {
        // Newer than the removal, whatever the clocks say.
        _entries[id] = mine.copyWith(updatedAt: _timeAfter(there?.updatedAt));
      } else {
        _entries[id] = _join(there, mine);
      }
    }
    _unmet.clear();
    unawaited(_write());
  }

  void _receive(List<LibraryEntry> incoming) {
    final newer = {
      for (final entry in incoming)
        if (_entries[entry.id] case final mine
            when !_unmet.contains(entry.id) &&
                (mine == null || mine.updatedAt.isBefore(entry.updatedAt)))
          entry.id: entry,
    };
    if (newer.isEmpty) return;
    _entries.addAll(newer);
    unawaited(_write());
  }

  void _send(List<LibraryEntry> changed) {
    if (changed.isEmpty) return;
    unawaited(
      remote!.save(_owner, changed).catchError((Object e, StackTrace st) {
        if (isClosed) return;
        if (e is LibraryRefused) _syncState.value = SyncState.refused;
        AppLogger.reportError(e, st, reason: 'books were not sent');
      }),
    );
  }

  void _stopSync() {
    unawaited(_changes?.cancel());
    _changes = null;
    _retry?.cancel();
    _retry = null;
    _syncState.value = SyncState.phoneOnly;
  }

  @override
  void onClose() {
    _stopSync();
    super.onClose();
  }
}
