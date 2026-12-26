import 'dart:async';

import 'package:book_app/core/catalog/book_catalog.dart';
import 'package:book_app/core/error/failure.dart';
import 'package:book_app/core/models/book_model.dart';
import 'package:book_app/core/utils/app_logger.dart';
import 'package:dio/dio.dart';

/// [BookCatalog] on the public Open Library API, which needs no key.
///
/// * Timeouts on connect, send and receive.
/// * Transient errors are tried again, with a growing pause.
/// * Every error becomes a typed [Failure]; raw exceptions never leak.
class OpenLibraryCatalog implements BookCatalog {
  OpenLibraryCatalog({
    Dio? dio,
    this.maxRetries = 2,
    this.retryBaseDelay = const Duration(milliseconds: 600),
  }) : _dio = dio ?? _createDio();

  static const baseUrl = 'https://openlibrary.org/';

  /// Only what the app shows: a whole record is about twenty times larger.
  static const _fields =
      'key,title,author_name,first_publish_year,cover_i,subject,'
      'ratings_average,ratings_count,number_of_pages_median,ebook_access';

  final Dio _dio;
  final int maxRetries;
  final Duration retryBaseDelay;

  static Dio _createDio() => Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 25),
      // Open Library asks apps to say who they are.
      headers: {'User-Agent': 'BookApp/1.1 (open source reading app)'},
    ),
  );

  @override
  Future<BookPage> search(
    BookQuery query, {
    int page = 1,
    int pageSize = 20,
    CancelToken? cancelToken,
  }) async {
    final body = await _get('search.json', {
      'q': toQueryText(query),
      'sort': ?_sortKey(query),
      'page': page,
      'limit': pageSize,
      'fields': _fields,
    }, cancelToken);
    final docs = body['docs'];
    final total = body['numFound'];
    final received = docs is List ? docs.length : 0;
    final all = total is int ? total : received;
    return BookPage(
      books: parseBooks(docs),
      total: all,
      next: received == pageSize && page * pageSize < all ? page + 1 : null,
    );
  }

  @override
  Future<List<BookModel>> trending({int limit = 12}) async {
    final body = await _get('trending/daily.json', {
      'limit': limit,
      'fields': _fields,
    }, null);
    return parseBooks(body['works']);
  }

  @override
  Future<String> description(BookModel book) async {
    if (book.source != BookSource.openLibrary) return book.description;
    var body = await _get('works/${book.id}.json', const {}, null);
    // Works that were merged into another one point to it.
    final location = body['location'];
    if (location is String && location.startsWith('/works/')) {
      body = await _get('${location.substring(1)}.json', const {}, null);
    }
    final value = body['description'];
    final text = value is Map ? value['value'] : value;
    return text is String ? cleanDescription(text) : '';
  }

  /// The search language of Open Library, built so that no word typed by a
  /// reader can act as an operator or break the search.
  static String toQueryText(BookQuery query) {
    String words(String text) => text
        .replaceAll(RegExp(r'[\\/:"(){}\[\]^~*?!|&<>]'), ' ')
        .split(RegExp(r'\s+'))
        .map(
          (word) => const {'AND', 'OR', 'NOT', 'TO'}.contains(word)
              ? word.toLowerCase()
              : word.replaceFirst(RegExp('^[-+]+'), ''),
        )
        .where((word) => word.isNotEmpty)
        .join(' ');

    return [
      if (words(query.text) case final text when text.isNotEmpty) text,
      if (query.author case final author?) 'author:"${words(author)}"',
      if (query.subject case final subject?) 'subject:"${words(subject)}"',
      if (query.newSince case final year?) 'first_publish_year:[$year TO *]',
      if (query.freeOnly) 'ebook_access:public',
      if (query.language case final language?) 'language:${language.code}',
    ].join(' AND ');
  }

  static String? _sortKey(BookQuery query) => switch (query.sort) {
    BookSort.mostRead => 'readinglog',
    BookSort.topRated => 'rating',
    BookSort.newest => 'new',
    // Without words there is nothing to match, only an arbitrary order.
    BookSort.relevance => query.text.trim().isEmpty ? 'readinglog' : null,
  };

  Future<Map<String, dynamic>> _get(
    String path,
    Map<String, Object> params,
    CancelToken? cancelToken,
  ) async {
    for (var attempt = 0; ; attempt++) {
      try {
        AppLogger.debug('GET $path (attempt ${attempt + 1})');
        final response = await _dio.get<Object?>(
          path,
          queryParameters: params,
          cancelToken: cancelToken,
        );
        final body = response.data;
        if (body is Map<String, dynamic>) return body;
        throw const ServerFailure();
      } on DioException catch (e, st) {
        if (e.type == DioExceptionType.cancel) rethrow;
        final failure = toFailure(e);
        final isTransient = switch (failure) {
          NetworkFailure() || TimeoutFailure() => true,
          _ => (e.response?.statusCode ?? 0) >= 500,
        };
        if (isTransient && attempt < maxRetries) {
          await Future<void>.delayed(retryBaseDelay * (1 << attempt));
          if (cancelToken?.isCancelled ?? false) rethrow;
          continue;
        }
        AppLogger.reportError(e, st, reason: 'GET $path failed');
        throw failure;
      }
    }
  }

  /// Reads a list of books. Entries that are not books are left out.
  static List<BookModel> parseBooks(Object? docs) {
    if (docs is! List) return const [];
    final seen = <String>{};
    return [
      for (final doc in docs.whereType<Map<String, dynamic>>())
        if (_parseBook(doc) case final book? when seen.add(book.id)) book,
    ];
  }

  static BookModel? _parseBook(Map<String, dynamic> doc) {
    final key = doc['key'];
    if (key is! String || !key.startsWith('/works/')) return null;
    final id = key.substring('/works/'.length);
    final title = doc['title'];
    if (id.isEmpty || title is! String || title.trim().isEmpty) return null;
    final cover = doc['cover_i'];
    final rating = doc['ratings_average'];
    final pages = doc['number_of_pages_median'];
    final year = doc['first_publish_year'];
    final ratings = doc['ratings_count'];
    return BookModel(
      id: id,
      title: title.trim(),
      authors: _names(doc['author_name'], 3),
      coverUrl: cover is int && cover > 0
          ? 'https://covers.openlibrary.org/b/id/$cover-L.jpg'
          : '',
      year: year is int && year > 0 ? year : null,
      subjects: _subjects(doc['subject']),
      rating: rating is num ? rating.toDouble() : 0,
      ratingsCount: ratings is int ? ratings : 0,
      pageCount: pages is num ? pages.toInt() : 0,
      access: switch (doc['ebook_access']) {
        'public' => BookAccess.free,
        'borrowable' => BookAccess.borrow,
        'no_ebook' || 'printdisabled' => BookAccess.none,
        _ => BookAccess.unknown,
      },
    );
  }

  static List<String> _names(Object? value, int most) => value is List
      ? value
            .whereType<String>()
            .map((name) => name.trim())
            .where((name) => name.isNotEmpty)
            .toSet()
            .take(most)
            .toList()
      : const [];

  /// Library subjects are long lists with codes and duplicates. Keeps a few
  /// that a reader can use.
  static List<String> _subjects(Object? value) {
    final result = <String>[];
    final seen = <String>{};
    for (final raw in _names(value, 60)) {
      if (raw.length > 28 || raw.contains(RegExp(r'[=:_/(),\d]|--'))) continue;
      final subject = raw[0].toUpperCase() + raw.substring(1);
      if (seen.add(subject.toLowerCase())) result.add(subject);
      if (result.length == 6) break;
    }
    return result;
  }

  /// Descriptions are written by volunteers in Markdown, often followed by
  /// links and notes about other editions.
  static String cleanDescription(String text) {
    final body = text
        .replaceAll('\r\n', '\n')
        .split(RegExp(r'\n\s*(-{4,}|\*{4,}|_{4,})'))
        .first
        .replaceAll(RegExp(r'\(?\[source\]\S*\)?', caseSensitive: false), '')
        .replaceAll(RegExp(r'^\s*\[\d+\]:.*$', multiLine: true), '')
        .replaceAllMapped(
          RegExp(r'\[([^\]]+)\]\([^)]*\)'),
          (match) => match[1]!,
        )
        .replaceAllMapped(RegExp(r'\[([^\]]+)\]\[\d+\]'), (match) => match[1]!)
        .replaceAll(RegExp(r'<[^>]{1,40}>'), '')
        .replaceAll(RegExp(r'(\*\*|__)(?=\S)|(?<=\S)(\*\*|__)'), '')
        .replaceAll(RegExp(r'(?<![\w*])\*(?=\S)|(?<=\S)\*(?![\w*])'), '')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n');
    return body.trim();
  }

  static Failure toFailure(DioException e) => switch (e.type) {
    DioExceptionType.connectionTimeout ||
    DioExceptionType.sendTimeout ||
    DioExceptionType.receiveTimeout ||
    DioExceptionType.transformTimeout => const TimeoutFailure(),
    DioExceptionType.connectionError => const NetworkFailure(),
    DioExceptionType.badCertificate => const NetworkFailure(
      'A secure connection could not be made.',
    ),
    DioExceptionType.badResponse => switch (e.response?.statusCode) {
      429 => const RateLimitFailure(),
      _ => const ServerFailure(),
    },
    DioExceptionType.cancel ||
    DioExceptionType.unknown => const UnknownFailure(),
  };
}
