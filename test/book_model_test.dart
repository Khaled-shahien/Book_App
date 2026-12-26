import 'package:book_app/core/models/book_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a stored book is read back as it was', () {
    const book = BookModel(
      id: 'OL1W',
      title: 'Emma',
      authors: ['Jane Austen', 'Someone Else'],
      coverUrl: 'https://covers.openlibrary.org/b/id/1-L.jpg',
      description: 'A match maker.',
      year: 1815,
      subjects: ['Fiction'],
      rating: 4.1,
      ratingsCount: 12,
      pageCount: 474,
      access: BookAccess.free,
    );

    expect(BookModel.fromStorage(book.toStorage()).toStorage(), {
      'id': 'OL1W',
      'title': 'Emma',
      'authors': ['Jane Austen', 'Someone Else'],
      'coverUrl': 'https://covers.openlibrary.org/b/id/1-L.jpg',
      'description': 'A match maker.',
      'year': 1815,
      'subjects': ['Fiction'],
      'rating': 4.1,
      'ratingsCount': 12,
      'pageCount': 474,
      'access': 'free',
      'source': 'openLibrary',
    });
  });

  test('whatever a catalog says, the account can store it', () {
    final stored = BookModel(
      id: 'OL1W',
      title: 'x' * 9000,
      authors: List.filled(300, 'y' * 900),
      coverUrl: 'z' * 5000,
      description: 'd' * 90000,
      year: -800,
      subjects: List.filled(300, 's' * 900),
      rating: 77,
      ratingsCount: -1,
      pageCount: 9999999,
    ).toStorage();

    // The limits of firestore.rules.
    expect((stored['title'] as String).length, lessThanOrEqualTo(2000));
    expect(stored['authors'] as List, hasLength(lessThanOrEqualTo(20)));
    expect((stored['coverUrl'] as String).length, lessThanOrEqualTo(2000));
    expect((stored['description'] as String).length, lessThanOrEqualTo(4000));
    expect(stored.containsKey('year'), isFalse);
    expect(stored['subjects'] as List, hasLength(lessThanOrEqualTo(20)));
    expect(stored['rating'], 5);
    expect(stored['ratingsCount'], 0);
    expect(stored['pageCount'], 100000);
  });

  group('a book stored by version 1.0.0', () {
    Map<String, dynamic> stored(Map<String, dynamic> changes) => {
      'id': 'abc_123',
      'title': 'Clean Code',
      'authors': 'Robert C. Martin, Dean Wampler',
      'thumbnail': 'https://books.google.com/cover.jpg',
      'description': 'A handbook',
      'publishedDate': '2008-08-01',
      'category': 'Computers',
      'rating': 4,
      'ratingsCount': 12,
      'pageCount': 464,
      'isFree': false,
      ...changes,
    };

    test('keeps everything and still leads to Google Books', () {
      final book = BookModel.fromStorage(stored({}));

      expect(book.id, 'abc_123');
      expect(book.title, 'Clean Code');
      expect(book.authors, ['Robert C. Martin', 'Dean Wampler']);
      expect(book.coverUrl, 'https://books.google.com/cover.jpg');
      expect(book.description, 'A handbook');
      expect(book.year, 2008);
      expect(book.subjects, ['Computers']);
      expect(book.pageCount, 464);
      expect(book.source, BookSource.googleBooks);
      expect('${book.webUrl}', 'https://books.google.com/books?id=abc_123');
    });

    test('loses the texts that stood for missing facts', () {
      final book = BookModel.fromStorage(
        stored({
          'title': 'No Title',
          'authors': 'Unknown Author',
          'description': 'No Description',
          'publishedDate': 'Unknown',
          'category': 'General',
        }),
      );

      expect(book.title, BookModel.untitled);
      expect(book.authors, isEmpty);
      expect(book.description, isEmpty);
      expect(book.year, isNull);
      expect(book.subjects, isEmpty);
    });

    test('can lack or spoil any value', () {
      final book = BookModel.fromStorage({
        'id': 'x',
        'authors': 7,
        'rating': 'high',
        'pageCount': double.infinity,
        'publishedDate': '19',
      });

      expect(book.id, 'x');
      expect(book.pageCount, 0);
      expect(book.rating, 0);
      expect(book.year, isNull);
    });
  });
}
