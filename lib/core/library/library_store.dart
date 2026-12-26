import 'dart:convert';

import 'package:book_app/core/library/library_entry.dart';
import 'package:book_app/core/models/book_model.dart';
import 'package:book_app/core/utils/app_logger.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What is stored on the phone for one reader.
class StoredLibrary {
  const StoredLibrary({
    this.entries = const [],
    this.goals = const {},
    this.unmet = const {},
  });

  final List<LibraryEntry> entries;

  /// Books the reader wants to finish, by year.
  final Map<int, int> goals;

  /// Ids of books that were collected without knowing what the account has
  /// about them: before signing in, or with version 1.0.0.
  final Set<String> unmet;
}

/// Keeps one library per account on the phone, and one for the guest.
class LibraryStore {
  const LibraryStore(this._prefs, {this.now = DateTime.now});

  final SharedPreferences _prefs;
  final DateTime Function() now;

  static String keyFor(String owner) => 'library_v1_$owner';

  /// The two lists of version 1.0.0.
  static String oldSavedKey(String owner) => 'saved_v1_$owner';
  static String oldCartKey(String owner) => 'cart_v1_$owner';

  Future<StoredLibrary> read(String owner) async {
    final text = _prefs.getString(keyFor(owner));
    if (text == null) return _moveOldLists(owner);
    try {
      final json = jsonDecode(text) as Map<String, dynamic>;
      final goals = json['goals'];
      final unmet = json['unmet'];
      return StoredLibrary(
        entries: [
          for (final item in json['entries'] as List)
            ?LibraryEntry.fromJson(item),
        ],
        goals: {
          if (goals is Map<String, dynamic>)
            for (final MapEntry(:key, :value) in goals.entries)
              if ((int.tryParse(key), value) case (final int year, final int n))
                year: n,
        },
        unmet: {if (unmet is List) ...unmet.whereType<String>()},
      );
    } catch (e, st) {
      AppLogger.reportError(e, st, reason: 'library of the phone unreadable');
      // The next change would write over it, so a copy is put aside first.
      await _prefs.setString('${keyFor(owner)}_unreadable', text);
      return const StoredLibrary();
    }
  }

  Future<bool> write(String owner, StoredLibrary library) => _prefs.setString(
    keyFor(owner),
    jsonEncode({
      'entries': [for (final entry in library.entries) entry.toJson()],
      'goals': {
        for (final MapEntry(:key, :value) in library.goals.entries)
          '$key': value,
      },
      if (library.unmet.isNotEmpty) 'unmet': [...library.unmet],
    }),
  );

  Future<void> delete(String owner) async {
    for (final key in [
      keyFor(owner),
      '${keyFor(owner)}_unreadable',
      oldSavedKey(owner),
      oldCartKey(owner),
    ]) {
      await _prefs.remove(key);
    }
  }

  /// Version 1.0.0 had saved books and a cart. Saved books become "Want to
  /// read" and the cart becomes the list of books to buy.
  Future<StoredLibrary> _moveOldLists(String owner) async {
    final saved = _readOldList(oldSavedKey(owner));
    final cart = _readOldList(oldCartKey(owner));
    if (saved.isEmpty && cart.isEmpty) return const StoredLibrary();

    final inCart = {for (final book in cart) book.id};
    final books = {
      for (final book in [...saved, ...cart]) book.id: book,
    };
    final savedIds = {for (final book in saved) book.id};
    final time = now();
    var position = 0;
    final library = StoredLibrary(
      entries: [
        for (final book in books.values)
          LibraryEntry(
            book: book,
            // Keeps the order in which the books were added.
            addedAt: time.add(Duration(milliseconds: position)),
            updatedAt: time.add(Duration(milliseconds: position++)),
            status: savedIds.contains(book.id)
                ? ReadingStatus.wantToRead
                : null,
            toBuy: inCart.contains(book.id),
          ),
      ],
      unmet: {...books.keys},
    );
    if (await write(owner, library)) {
      await _prefs.remove(oldSavedKey(owner));
      await _prefs.remove(oldCartKey(owner));
    }
    return library;
  }

  List<BookModel> _readOldList(String key) {
    final text = _prefs.getString(key);
    if (text == null) return const [];
    try {
      return [
        for (final item
            in (jsonDecode(text) as List).whereType<Map<String, dynamic>>())
          if (BookModel.fromStorage(item) case final book
              when book.id.isNotEmpty)
            book,
      ];
    } catch (e, st) {
      AppLogger.reportError(e, st, reason: 'old list $key unreadable');
      return const [];
    }
  }
}
