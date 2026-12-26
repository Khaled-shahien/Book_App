import 'dart:math' as math;

import 'package:book_app/core/models/book_model.dart';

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

  static const longestNote = 2000;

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

  /// This entry, with what it lacks taken from [other].
  LibraryEntry filledFrom(LibraryEntry other) => copyWith(
    status: () => status ?? other.status,
    toBuy: toBuy || other.toBuy,
    page: math.max(page, other.page),
    myRating: myRating == 0 ? other.myRating : myRating,
    note: note.isEmpty ? other.note : note,
    startedAt: () => startedAt ?? other.startedAt,
    finishedAt: () => finishedAt ?? other.finishedAt,
  );

  Map<String, dynamic> toJson() => {
    'book': book.toStorage(),
    'status': ?status?.name,
    'toBuy': toBuy,
    'page': page,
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
      page: number(json['page'], 100000),
      myRating: number(json['myRating'], 5),
      note: note is String ? note : '',
      startedAt: time(json['startedAt']),
      finishedAt: time(json['finishedAt']),
      removed: json['removed'] == true,
    );
  }
}
