import 'dart:async';
import 'dart:convert';

import 'package:book_app/core/models/book_model.dart';
import 'package:book_app/core/utils/app_logger.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// An ordered list of unique books that is kept on the device.
///
/// Every account has its own copy: call [open] when a user enters the app and
/// [close] when they leave. Until [open] finishes, the shelf works in memory.
class BookShelf extends ChangeNotifier {
  BookShelf(this.name);

  final String name;
  final List<BookModel> _items = [];
  String? _key;

  List<BookModel> get items => List.unmodifiable(_items);

  bool contains(BookModel book) => _items.any((item) => item.id == book.id);

  Future<void> open(String userId) async {
    final key = '${name}_v1_$userId';
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = _decode(prefs.getString(key));
      // Books added while this was loading belong to the same user.
      final addedMeanwhile = _key == null
          ? _items.where((book) => !stored.any((s) => s.id == book.id)).toList()
          : const <BookModel>[];
      _items
        ..clear()
        ..addAll(stored)
        ..addAll(addedMeanwhile);
      _key = key;
      if (addedMeanwhile.isNotEmpty) unawaited(_save());
      notifyListeners();
    } catch (e, st) {
      AppLogger.reportError(e, st, reason: 'open $name failed');
    }
  }

  /// Hides this account's books. The stored copy is kept for the next login.
  void close() {
    _key = null;
    if (_items.isEmpty) return;
    _items.clear();
    notifyListeners();
  }

  /// Returns false when the book was already there.
  bool add(BookModel book) {
    if (contains(book)) return false;
    _items.add(book);
    _changed();
    return true;
  }

  bool remove(BookModel book) {
    final before = _items.length;
    _items.removeWhere((item) => item.id == book.id);
    if (_items.length == before) return false;
    _changed();
    return true;
  }

  void clear() {
    if (_items.isEmpty) return;
    _items.clear();
    _changed();
  }

  void _changed() {
    notifyListeners();
    unawaited(_save());
  }

  Future<void> _save() async {
    final key = _key;
    if (key == null) return;
    final value = jsonEncode([for (final book in _items) book.toStorage()]);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, value);
    } catch (e, st) {
      AppLogger.reportError(e, st, reason: 'save $name failed');
    }
  }

  static List<BookModel> _decode(String? source) {
    if (source == null) return const [];
    try {
      final list = jsonDecode(source);
      if (list is! List) return const [];
      return [
        for (final entry in list.whereType<Map<String, dynamic>>())
          BookModel.fromStorage(entry),
      ].where((book) => book.id.isNotEmpty).toList();
    } on FormatException {
      return const [];
    }
  }
}
