import 'dart:convert';
import 'dart:typed_data';

import 'package:book_app/core/catalog/book_catalog.dart';
import 'package:book_app/core/catalog/open_library_catalog.dart';
import 'package:book_app/core/error/failure.dart';
import 'package:book_app/core/models/book_model.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers requests from a list, one after the other.
class _Server implements HttpClientAdapter {
  _Server(List<Object> answers) : answers = [...answers];

  /// A status with a body, or an error of the connection.
  final List<Object> answers;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final answer = answers.removeAt(0);
    if (answer is DioExceptionType) {
      throw DioException(requestOptions: options, type: answer);
    }
    final (status, body) = answer as (int, Object);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

(OpenLibraryCatalog, _Server) _catalog(List<Object> answers) {
  final server = _Server(answers);
  final dio = Dio(BaseOptions(baseUrl: OpenLibraryCatalog.baseUrl))
    ..httpClientAdapter = server;
  return (OpenLibraryCatalog(dio: dio, retryBaseDelay: Duration.zero), server);
}

Map<String, Object?> _doc(int number, [Map<String, Object?>? changes]) => {
  'key': '/works/OL${number}W',
  'title': 'Book $number',
  ...?changes,
};

void main() {
  group('search', () {
    test('asks for one page and tells where the next one is', () async {
      final (catalog, server) = _catalog([
        (
          200,
          {
            'numFound': 5,
            'docs': [_doc(1), _doc(2)],
          },
        ),
      ]);

      final page = await catalog.search(
        const BookQuery(text: 'dune', sort: BookSort.topRated),
        page: 2,
        pageSize: 2,
      );

      expect(page.books.map((book) => book.id), ['OL1W', 'OL2W']);
      expect(page.total, 5);
      expect(page.next, 3);
      final asked = server.requests.single;
      expect(asked.path, 'search.json');
      expect(asked.queryParameters, containsPair('q', 'dune'));
      expect(asked.queryParameters, containsPair('sort', 'rating'));
      expect(asked.queryParameters, containsPair('page', 2));
    });

    test('knows the last page', () async {
      final (catalog, _) = _catalog([
        (
          200,
          {
            'numFound': 3,
            'docs': [_doc(3)],
          },
        ),
      ]);

      final page = await catalog.search(
        const BookQuery(text: 'dune'),
        page: 2,
        pageSize: 2,
      );

      expect(page.next, isNull);
    });
  });

  group('the text of a query', () {
    String text(BookQuery query) => OpenLibraryCatalog.toQueryText(query);

    test('joins words and filters', () {
      expect(
        text(
          const BookQuery(
            text: 'طه حسين',
            freeOnly: true,
            language: BookLanguage.arabic,
          ),
        ),
        'طه حسين AND ebook_access:public AND language:ara',
      );
      expect(
        text(const BookQuery(author: 'Naguib Mahfouz')),
        'author:"Naguib Mahfouz"',
      );
      expect(
        text(const BookQuery(subject: 'self-help', newSince: 2025)),
        'subject:"self-help" AND first_publish_year:[2025 TO *]',
      );
    });

    test('turns nothing a reader types into an operator', () {
      for (final (typed, sent) in [
        ('Dune: Part Two', 'Dune Part Two'),
        ('AND', 'and'),
        ('to be OR NOT to be', 'to be or not to be'),
        ('a/b (c) [d] "e" f*', 'a b c d e f'),
        ('-dune +messiah', 'dune messiah'),
        ('C++ Spider-Man', 'C++ Spider-Man'),
      ]) {
        expect(text(BookQuery(text: typed)), sent);
      }
      expect(text(const BookQuery(author: 'O"Brien')), 'author:"O Brien"');
    });
  });

  group('a book', () {
    BookModel read(Map<String, Object?> changes) =>
        OpenLibraryCatalog.parseBooks([_doc(1, changes)]).single;

    test('has what the catalog knows', () {
      final book = read({
        'author_name': ['Frank Herbert', 'Frank Herbert', ' '],
        'first_publish_year': 1965,
        'cover_i': 11481354,
        'ratings_average': 4.327,
        'ratings_count': 477,
        'number_of_pages_median': 604,
        'ebook_access': 'borrowable',
      });

      expect(book.authors, ['Frank Herbert']);
      expect(book.year, 1965);
      expect(
        book.coverUrl,
        'https://covers.openlibrary.org/b/id/11481354-L.jpg',
      );
      expect(book.rating, 4.327);
      expect(book.pageCount, 604);
      expect(book.access, BookAccess.borrow);
      expect('${book.webUrl}', 'https://openlibrary.org/works/OL1W');
    });

    test('keeps only subjects that a reader can use', () {
      final book = read({
        'subject': [
          'Dune (Imaginary place)',
          'fiction',
          'Fiction',
          'nyt:mass-market=2021-01-01',
          'Murder--Fiction.',
          'Science fiction',
          'A subject that is far too long to fit on a button',
        ],
      });

      expect(book.subjects, ['Fiction', 'Science fiction']);
    });

    test('needs a key and a title, and comes once', () {
      expect(
        OpenLibraryCatalog.parseBooks([
          _doc(1),
          _doc(1),
          _doc(2, {'title': ' '}),
          {'title': 'No key'},
          'nonsense',
          _doc(3, {'key': '/authors/OL3A'}),
        ]).map((book) => book.id),
        ['OL1W'],
      );
      expect(OpenLibraryCatalog.parseBooks('nonsense'), isEmpty);
    });
  });

  group('a description', () {
    test('is plain text without notes for librarians', () {
      expect(
        OpenLibraryCatalog.cleanDescription(
          'A **great** book by [Jane](https://example.org/jane), '
          'a *classic*. ([source][1])\r\n\r\n'
          '----------\r\nContains:\r\n[Other][2]\r\n\r\n'
          '  [1]: https://example.org',
        ),
        'A great book by Jane, a classic.',
      );
      expect(
        OpenLibraryCatalog.cleanDescription('2 * 3 * 4 and snake_case_name'),
        '2 * 3 * 4 and snake_case_name',
      );
    });

    test('is found behind a work that was merged into another', () async {
      final (catalog, server) = _catalog([
        (200, {'location': '/works/OL9W'}),
        (
          200,
          {
            'description': {'type': '/type/text', 'value': 'The real one.'},
          },
        ),
      ]);

      expect(
        await catalog.description(const BookModel(id: 'OL1W', title: 'A')),
        'The real one.',
      );
      expect(server.requests.last.path, 'works/OL9W.json');
    });

    test('of an old book is not looked up in the new catalog', () async {
      final (catalog, server) = _catalog([]);

      expect(
        await catalog.description(
          const BookModel(
            id: 'abc',
            title: 'A',
            description: 'Known.',
            source: BookSource.googleBooks,
          ),
        ),
        'Known.',
      );
      expect(server.requests, isEmpty);
    });
  });

  group('when something goes wrong', () {
    Future<Object?> failureOf(List<Object> answers) async {
      final (catalog, _) = _catalog(answers);
      try {
        await catalog.trending();
        return null;
      } catch (e) {
        return e;
      }
    }

    test('a short outage is tried again', () async {
      final (catalog, server) = _catalog([
        (503, {'detail': 'Search is temporarily unavailable.'}),
        DioExceptionType.connectionError,
        (
          200,
          {
            'works': [_doc(1)],
          },
        ),
      ]);

      expect(await catalog.trending(), hasLength(1));
      expect(server.requests, hasLength(3));
    });

    test('a catalog that is too slow is not asked three times', () async {
      final (catalog, server) = _catalog([DioExceptionType.receiveTimeout]);

      await expectLater(catalog.trending(), throwsA(isA<TimeoutFailure>()));
      expect(server.requests, hasLength(1));
    });

    test('every error has its own words', () async {
      expect(
        await failureOf(List.filled(3, DioExceptionType.connectionError)),
        isA<NetworkFailure>(),
      );
      expect(
        await failureOf(List.filled(3, DioExceptionType.receiveTimeout)),
        isA<TimeoutFailure>(),
      );
      expect(
        await failureOf(List.filled(3, (500, 'Internal Server Error'))),
        isA<ServerFailure>(),
      );
      expect(await failureOf([(429, 'x')]), isA<RateLimitFailure>());
      expect(await failureOf([(422, 'x')]), isA<ServerFailure>());
      expect(await failureOf([(200, 'not a map')]), isA<ServerFailure>());
    });
  });
}
