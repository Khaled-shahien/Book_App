import 'dart:convert';

import 'package:book_app/core/models/book_model.dart';
import 'package:book_app/core/utils/app_logger.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lists of the Discover page as they were last seen. They show at once on
/// the next start, and without a connection.
class CatalogCache {
  const CatalogCache(this._prefs, {this.now = DateTime.now});

  final SharedPreferences _prefs;
  final DateTime Function() now;

  /// A list older than this is loaded again.
  static const freshFor = Duration(hours: 6);

  static String _key(String list) => 'catalog_v1_$list';

  ({List<BookModel> books, bool isFresh})? read(String list) {
    final text = _prefs.getString(_key(list));
    if (text == null) return null;
    try {
      final json = jsonDecode(text) as Map<String, dynamic>;
      final age = now().difference(
        DateTime.fromMillisecondsSinceEpoch(json['at'] as int),
      );
      return (
        books: [
          for (final item in json['books'] as List)
            BookModel.fromStorage(item as Map<String, dynamic>),
        ],
        isFresh: !age.isNegative && age < freshFor,
      );
    } catch (e, st) {
      AppLogger.reportError(e, st, reason: 'stored list $list unreadable');
      return null;
    }
  }

  Future<void> write(String list, List<BookModel> books) => _prefs.setString(
    _key(list),
    jsonEncode({
      'at': now().millisecondsSinceEpoch,
      'books': [for (final book in books) book.toStorage()],
    }),
  );
}
