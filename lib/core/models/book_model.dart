/// How much of a book can be read online on the site it comes from.
enum BookAccess { unknown, none, borrow, free }

/// The service a book was found in. Books saved by version 1.0.0 came from
/// Google Books; new ones come from Open Library.
enum BookSource { googleBooks, openLibrary }

class BookModel {
  const BookModel({
    required this.id,
    required this.title,
    this.authors = const [],
    this.coverUrl = '',
    this.description = '',
    this.year,
    this.subjects = const [],
    this.rating = 0,
    this.ratingsCount = 0,
    this.pageCount = 0,
    this.access = BookAccess.unknown,
    this.source = BookSource.openLibrary,
  });

  static const untitled = 'Untitled';

  final String id;
  final String title;
  final List<String> authors;
  final String coverUrl;
  final String description;
  final int? year;
  final List<String> subjects;
  final double rating;
  final int ratingsCount;
  final int pageCount;
  final BookAccess access;
  final BookSource source;

  String get authorLine => authors.join(', ');

  /// The page of this book on the site it comes from.
  Uri get webUrl => switch (source) {
    BookSource.openLibrary => Uri.https('openlibrary.org', '/works/$id'),
    BookSource.googleBooks => Uri.https('books.google.com', '/books', {
      'id': id,
    }),
  };

  String get sourceName => switch (source) {
    BookSource.openLibrary => 'Open Library',
    BookSource.googleBooks => 'Google Books',
  };

  /// A copy with what the book's own page, or the reader's copy, knows better.
  BookModel copyWith({String? description, int? pageCount}) => BookModel(
    id: id,
    title: title,
    authors: authors,
    coverUrl: coverUrl,
    description: description ?? this.description,
    year: year,
    subjects: subjects,
    rating: rating,
    ratingsCount: ratingsCount,
    pageCount: pageCount ?? this.pageCount,
    access: access,
    source: source,
  );

  /// Flat format for the device and the account. The values stay inside the
  /// limits of `firestore.rules`, because one refused book would hold up all
  /// others that are saved with it.
  Map<String, dynamic> toStorage() => {
    'id': id,
    'title': _cut(title, 500),
    'authors': [for (final author in authors.take(10)) _cut(author, 200)],
    'coverUrl': coverUrl.length > 1000 ? '' : coverUrl,
    'description': _cut(description, 4000),
    'year': ?(year != null && year! > 0 && year! <= 9999 ? year : null),
    'subjects': [for (final subject in subjects.take(10)) _cut(subject, 100)],
    'rating': rating.clamp(0, 5),
    'ratingsCount': ratingsCount.clamp(0, 1000000000),
    'pageCount': pageCount.clamp(0, 100000),
    'access': access.name,
    'source': source.name,
  };

  static String _cut(String text, int most) =>
      text.length <= most ? text : '${text.substring(0, most - 1)}…';

  /// Reads [toStorage], and the format of version 1.0.0, which had no
  /// `source` and stored placeholder texts for what was missing.
  factory BookModel.fromStorage(Map<String, dynamic> json) {
    final isOld = json['source'] is! String;
    return BookModel(
      id: _string(json['id']),
      title: _string(json['title'], not: 'No Title', fallback: untitled),
      authors: isOld
          ? _string(
              json['authors'],
              not: 'Unknown Author',
            ).split(', ').where((name) => name.isNotEmpty).toList()
          : _strings(json['authors']),
      coverUrl: _string(json[isOld ? 'thumbnail' : 'coverUrl']),
      description: _string(json['description'], not: 'No Description'),
      year: isOld ? _yearOf(json['publishedDate']) : _int(json['year']),
      subjects: isOld
          ? [
              if (_string(json['category'], not: 'General') case final category
                  when category.isNotEmpty)
                category,
            ]
          : _strings(json['subjects']),
      rating: _double(json['rating']),
      ratingsCount: _int(json['ratingsCount']) ?? 0,
      pageCount: _int(json['pageCount']) ?? 0,
      access:
          BookAccess.values.asNameMap()[json['access']] ?? BookAccess.unknown,
      source: isOld
          ? BookSource.googleBooks
          : BookSource.values.asNameMap()[json['source']] ??
                BookSource.openLibrary,
    );
  }

  static String _string(Object? value, {String? not, String fallback = ''}) =>
      value is String && value.trim().isNotEmpty && value != not
      ? value.trim()
      : fallback;

  static List<String> _strings(Object? value) => value is List
      ? value
            .whereType<String>()
            .map((text) => text.trim())
            .where((text) => text.isNotEmpty)
            .toList()
      : const [];

  static int? _int(Object? value) =>
      value is num && value.isFinite ? value.toInt() : null;

  static double _double(Object? value) =>
      value is num && value.isFinite ? value.toDouble() : 0;

  static int? _yearOf(Object? date) => date is String && date.length >= 4
      ? int.tryParse(date.substring(0, 4))
      : null;
}
