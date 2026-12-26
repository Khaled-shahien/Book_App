import 'dart:math' as math;

import 'package:book_app/core/models/book_model.dart';
import 'package:flutter/widgets.dart' show StringCharacters;

enum ReadingStatus {
  reading('Reading'),
  wantToRead('Want to read'),
  finished('Finished');

  const ReadingStatus(this.label);

  final String label;
}

/// A book in the reader's own library, with everything they noted about it.
class LibraryEntry {
  const LibraryEntry({
    required this.book,
    required this.addedAt,
    required this.updatedAt,
    this.status,
    this.toBuy = false,
    this.page = 0,
    this.myRating = 0,
    this.note = '',
    this.startedAt,
    this.finishedAt,
    this.removed = false,
  });

  /// In characters as a reader counts them.
  static const longestNote = 2000;

  /// Limits of firestore.rules, which refuses what is above them.
  static const _longestStoredNote = 16000;
  static const _highestPage = 100000;

  final BookModel book;
  final DateTime addedAt;

  /// Decides which copy wins when two devices changed the same book.
  final DateTime updatedAt;

  /// Null for a book that is only on the list of books to buy.
  final ReadingStatus? status;
  final bool toBuy;
  final int page;

  /// One to five stars, or zero when not rated.
  final int myRating;
  final String note;
  final DateTime? startedAt;
  final DateTime? finishedAt;

  /// Kept for a while after removal, so that other devices learn about it.
  final bool removed;

  String get id => book.id;

  /// From 0 to 1, or null when the length of the book is unknown.
  double? get progress =>
      book.pageCount > 0 ? math.min(page / book.pageCount, 1) : null;

  LibraryEntry copyWith({
    BookModel? book,
    DateTime? updatedAt,
    ReadingStatus? Function()? status,
    bool? toBuy,
    int? page,
    int? myRating,
    String? note,
    DateTime? Function()? startedAt,
    DateTime? Function()? finishedAt,
    bool? removed,
  }) => LibraryEntry(
    book: book ?? this.book,
    addedAt: addedAt,
    updatedAt: updatedAt ?? this.updatedAt,
    status: status == null ? this.status : status(),
    toBuy: toBuy ?? this.toBuy,
    page: page ?? this.page,
    myRating: myRating ?? this.myRating,
    note: note ?? this.note,
    startedAt: startedAt == null ? this.startedAt : startedAt(),
    finishedAt: finishedAt == null ? this.finishedAt : finishedAt(),
    removed: removed ?? this.removed,
  );

  /// One entry out of two that were written without knowing of each other.
  /// This one is the newer.
  LibraryEntry joinedWith(LibraryEntry older) {
    // A plan to read a book does not undo having read it.
    final (main, other) =
        status == null ||
            (status == ReadingStatus.wantToRead && older.status != null)
        ? (
            older.status == null ? this : older,
            older.status == null ? older : this,
          )
        : (this, older);
    final description = main.book.description.isEmpty
        ? other.book.description
        : main.book.description;
    return LibraryEntry(
      book: main.book.copyWith(description: description),
      addedAt: older.addedAt,
      updatedAt: updatedAt,
      status: main.status,
      toBuy: toBuy || older.toBuy,
      page: main.status == other.status
          ? math.max(page, older.page)
          : main.page,
      myRating: myRating == 0 ? older.myRating : myRating,
      note: switch ((older.note, note)) {
        (final before, final now) when before.contains(now) => before,
        (final before, final now) when now.contains(before) => now,
        (final before, final now) => limitNote('$before\n\n$now'),
      },
      startedAt: main.startedAt ?? other.startedAt,
      finishedAt: main.status == ReadingStatus.finished
          ? main.finishedAt ?? other.finishedAt
          : main.finishedAt,
    );
  }

  /// [note] cut to what can be stored, never inside a character.
  static String limitNote(String note) {
    final short = note.characters.take(longestNote).toString();
    return short.length <= _longestStoredNote
        ? short
        : String.fromCharCodes(short.runes.take(_longestStoredNote ~/ 2));
  }

  Map<String, dynamic> toJson() => {
    'book': book.toStorage(),
    'status': ?status?.name,
    'toBuy': toBuy,
    'page': page.clamp(0, _highestPage),
    'myRating': myRating,
    'note': note,
    'addedAt': addedAt.millisecondsSinceEpoch,
    'updatedAt': updatedAt.millisecondsSinceEpoch,
    'startedAt': ?startedAt?.millisecondsSinceEpoch,
    'finishedAt': ?finishedAt?.millisecondsSinceEpoch,
    'removed': removed,
  };

  /// Null when [json] does not describe a book.
  static LibraryEntry? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final stored = json['book'];
    if (stored is! Map<String, dynamic>) return null;
    final book = BookModel.fromStorage(stored);
    if (book.id.isEmpty) return null;

    DateTime? time(Object? value) => value is int && value > 0
        ? DateTime.fromMillisecondsSinceEpoch(value)
        : null;
    int number(Object? value, int most) =>
        value is num && value.isFinite ? value.toInt().clamp(0, most) : 0;

    final note = json['note'];
    return LibraryEntry(
      book: book,
      addedAt: time(json['addedAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
      updatedAt:
          time(json['updatedAt']) ?? DateTime.fromMillisecondsSinceEpoch(0),
      status: ReadingStatus.values.asNameMap()[json['status']],
      toBuy: json['toBuy'] == true,
      page: number(json['page'], _highestPage),
      myRating: number(json['myRating'], 5),
      note: note is String ? note : '',
      startedAt: time(json['startedAt']),
      finishedAt: time(json['finishedAt']),
      removed: json['removed'] == true,
    );
  }
}
