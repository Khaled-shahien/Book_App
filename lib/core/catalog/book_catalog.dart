import 'package:book_app/core/models/book_model.dart';
import 'package:dio/dio.dart';

enum BookSort {
  relevance('Best match'),
  mostRead('Most read'),
  topRated('Highest rated'),
  newest('Newest');

  const BookSort(this.label);

  final String label;
}

/// Languages offered as a filter, with the code the catalog uses.
enum BookLanguage {
  arabic('ara', 'Arabic'),
  english('eng', 'English'),
  french('fre', 'French'),
  german('ger', 'German'),
  spanish('spa', 'Spanish');

  const BookLanguage(this.code, this.label);

  final String code;
  final String label;
}

/// What to look for. Two equal queries give the same books.
class BookQuery {
  const BookQuery({
    this.text = '',
    this.author,
    this.subject,
    this.newSince,
    this.freeOnly = false,
    this.language,
    this.sort = BookSort.relevance,
  });

  /// Shorter searches are refused by the catalog.
  static const minimumLength = 3;

  /// [text] without anything the search would read as an operator.
  static String words(String text) => text
      .replaceAll(RegExp(r'[\\/:"(){}\[\]^~*?!|&<>]'), ' ')
      .split(RegExp(r'\s+'))
      .map(
        (word) => const {'AND', 'OR', 'NOT', 'TO'}.contains(word)
            ? word.toLowerCase()
            : word.replaceFirst(RegExp('^[-+]+'), ''),
      )
      .where((word) => word.isNotEmpty)
      .join(' ');

  /// Words typed by the reader: a title, an author, an ISBN.
  final String text;
  final String? author;
  final String? subject;

  /// Only books first published in this year or later.
  final int? newSince;
  final bool freeOnly;
  final BookLanguage? language;
  final BookSort sort;

  BookQuery copyWith({
    String? text,
    bool? freeOnly,
    BookLanguage? Function()? language,
    BookSort? sort,
  }) => BookQuery(
    text: text ?? this.text,
    author: author,
    subject: subject,
    newSince: newSince,
    freeOnly: freeOnly ?? this.freeOnly,
    language: language == null ? this.language : language(),
    sort: sort ?? this.sort,
  );

  @override
  bool operator ==(Object other) =>
      other is BookQuery &&
      other.text == text &&
      other.author == author &&
      other.subject == subject &&
      other.newSince == newSince &&
      other.freeOnly == freeOnly &&
      other.language == language &&
      other.sort == sort;

  @override
  int get hashCode =>
      Object.hash(text, author, subject, newSince, freeOnly, language, sort);
}

class BookPage {
  const BookPage({required this.books, required this.total, this.next});

  final List<BookModel> books;

  /// Books found in all pages together.
  final int total;

  /// Number of the page after this one, or null at the end.
  final int? next;
}

/// Where the app finds books. Every method throws a `Failure` on error.
abstract interface class BookCatalog {
  Future<BookPage> search(
    BookQuery query, {
    int page = 1,
    int pageSize = 20,
    CancelToken? cancelToken,
  });

  /// Books that readers opened most today.
  Future<List<BookModel>> trending({int limit = 12});

  /// The description of [book], or an empty text when there is none.
  Future<String> description(BookModel book);
}
