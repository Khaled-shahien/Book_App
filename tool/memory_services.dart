import 'dart:async';

import 'package:book_app/core/account/account_service.dart';
import 'package:book_app/core/catalog/book_catalog.dart';
import 'package:book_app/core/error/failure.dart';
import 'package:book_app/core/library/library_entry.dart';
import 'package:book_app/core/library/library_remote.dart';
import 'package:book_app/core/models/book_model.dart';
import 'package:dio/dio.dart';

/// Accounts that live as long as the app runs. For the demo and for tests.
class MemoryAccounts implements AccountService {
  final _changes = StreamController<Account?>.broadcast();
  final passwords = <String, String>{};
  final accounts = <String, Account>{};
  Account? current;

  /// Thrown by the next action.
  String? failure;

  /// Holds back every action until it is completed.
  Completer<void>? gate;

  final resets = <String>[];
  LibraryRemote? library;

  void add(Account account, {required String password}) {
    accounts[account.email] = account;
    passwords[account.email] = password;
  }

  void _become(Account? account) => _changes.add(current = account);

  Future<void> _act() async {
    await gate?.future;
    if (failure case final message?) {
      failure = null;
      throw AccountFailure(message);
    }
  }

  @override
  bool get isSignedIn => current != null;

  @override
  Stream<Account?> get changes async* {
    yield current;
    yield* _changes.stream;
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    await _act();
    if (accounts[email] == null || passwords[email] != password) {
      throw const AccountFailure('The email or password is not right.');
    }
    _become(accounts[email]);
  }

  @override
  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    await _act();
    if (accounts.containsKey(email)) {
      throw const AccountFailure('An account with this email already exists.');
    }
    final account = Account(
      id: 'user${accounts.length + 1}',
      email: email,
      name: name,
    );
    add(account, password: password);
    _become(account);
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    await _act();
    resets.add(email);
  }

  @override
  Future<void> changeName(String name) async {
    await _act();
    final old = current!;
    final account = Account(id: old.id, email: old.email, name: name);
    accounts[old.email] = account;
    _become(account);
  }

  @override
  Future<void> signOut() async {
    await _act();
    _become(null);
  }

  @override
  Future<void> delete({required String password}) async {
    await _act();
    final account = current!;
    if (passwords[account.email] != password) {
      throw const AccountFailure('The email or password is not right.');
    }
    if (library case final MemoryLibrary library) {
      library.books.remove(account.id);
    }
    accounts.remove(account.email);
    _become(null);
  }
}

/// The online copy of the libraries, which can be offline or refuse. Like
/// Firestore it keeps what is written offline, shows it at once, and sends it
/// later whatever the server has by then.
class MemoryLibrary implements LibraryRemote {
  final books = <String, Map<String, LibraryEntry>>{};
  final _queue = <(String, LibraryEntry)>[];
  final _changed = StreamController<String>.broadcast();

  bool _isOffline = false;
  bool isRefusing = false;

  /// How often books were sent, also when they were refused.
  int saves = 0;

  bool get isOffline => _isOffline;

  set isOffline(bool value) {
    _isOffline = value;
    if (value) return;
    for (final (userId, entry) in _queue) {
      (books[userId] ??= {})[entry.id] = entry;
    }
    _queue.clear();
    books.keys.toList().forEach(_changed.add);
  }

  /// Ends the open streams with an error, like a server that goes away.
  final _errors = StreamController<Object>.broadcast();

  void breakStreams(Object error) => _errors.add(error);

  void put(String userId, LibraryEntry entry) {
    (books[userId] ??= {})[entry.id] = entry;
    _changed.add(userId);
  }

  RemoteBooks _now(String userId) => RemoteBooks([
    ...{
      // Without a connection only what this phone wrote is known.
      if (!isOffline) ...?books[userId],
      for (final (owner, entry) in _queue)
        if (owner == userId) entry.id: entry,
    }.values,
  ], isFromServer: !isOffline);

  @override
  Stream<RemoteBooks> watch(String userId) => Stream.multi((out) {
    if (isRefusing) {
      out
        ..addError(const LibraryRefused())
        ..close();
      return;
    }
    out.add(_now(userId));
    final changes = _changed.stream
        .where((id) => id == userId)
        .listen((_) => out.add(_now(userId)));
    final errors = _errors.stream.listen((error) {
      out
        ..addError(error)
        ..close();
    });
    out.onCancel = () async {
      await changes.cancel();
      await errors.cancel();
    };
  });

  @override
  Future<void> save(String userId, List<LibraryEntry> entries) async {
    saves++;
    if (isRefusing) throw const LibraryRefused();
    // What the server stores is what comes back.
    final sent = [
      for (final entry in entries) LibraryEntry.fromJson(entry.toJson())!,
    ];
    if (isOffline) {
      _queue.addAll([for (final entry in sent) (userId, entry)]);
      _changed.add(userId);
      return Completer<void>().future;
    }
    for (final entry in sent) {
      put(userId, entry);
    }
  }
}

/// A catalog with a few books, and failures on request.
class MemoryCatalog implements BookCatalog {
  MemoryCatalog(this.books);

  final List<BookModel> books;
  final descriptions = <String, String>{};
  final queries = <(BookQuery, int)>[];

  Failure? failure;

  /// Holds back every answer until it is completed.
  Completer<void>? gate;

  Future<void> _answer() async {
    final failure = this.failure;
    await gate?.future;
    if (failure != null) throw failure;
  }

  @override
  Future<BookPage> search(
    BookQuery query, {
    int page = 1,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    queries.add((query, page));
    await _answer();
    bool has(String text, String? part) =>
        part == null || text.toLowerCase().contains(part.toLowerCase());
    final found = books
        .where(
          (book) =>
              (has(book.title, query.text) ||
                  has(book.authorLine, query.text)) &&
              has(book.authorLine, query.author) &&
              has(book.subjects.join(' '), query.subject) &&
              (!query.freeOnly || book.access == BookAccess.free) &&
              (book.year ?? 0) >= (query.newSince ?? 0),
        )
        .toList();
    final end = page * pageSize;
    return BookPage(
      books: found.skip(end - pageSize).take(pageSize).toList(),
      total: found.length,
      next: end < found.length ? page + 1 : null,
    );
  }

  @override
  Future<List<BookModel>> trending({int limit = 12}) async {
    await _answer();
    return books.take(limit).toList();
  }

  @override
  Future<String> description(BookModel book) async {
    await _answer();
    return descriptions[book.id] ?? book.description;
  }
}
