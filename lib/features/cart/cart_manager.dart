import 'package:book_app/core/models/book_model.dart';
import 'package:book_app/core/storage/book_shelf.dart';
import 'package:flutter/foundation.dart';

/// Placeholder price for non-free books, in integer minor units (cents).
///
/// The Google Books API does not give us a reliable sellable price, so the
/// app shows a flat demo price. This is a business decision that must be
/// replaced by a server-side price before real checkout (docs/DECISIONS.md).
const int kPlaceholderPriceCents = 999;

int priceCentsFor(BookModel book) => book.isFree ? 0 : kPlaceholderPriceCents;

/// Formats integer cents as `$X.YY` without floating-point arithmetic.
String formatCents(int cents) {
  final dollars = cents ~/ 100;
  final rest = (cents % 100).toString().padLeft(2, '0');
  return '\$$dollars.$rest';
}

/// Cart shared across the app and kept on the device for each account.
///
/// A static facade over a [BookShelf], so call sites stay short and widgets
/// can listen for changes.
class CartManager {
  CartManager._();

  static final BookShelf shelf = BookShelf('cart');

  static Listenable get listenable => shelf;

  static List<BookModel> get cartItems => shelf.items;

  static void addListener(VoidCallback listener) => shelf.addListener(listener);

  static void removeListener(VoidCallback listener) =>
      shelf.removeListener(listener);

  static void addToCart(BookModel book) => shelf.add(book);

  static void removeFromCart(BookModel book) => shelf.remove(book);

  static void clearCart() => shelf.clear();

  static bool isInCart(BookModel book) => shelf.contains(book);

  static int get totalCents =>
      shelf.items.fold<int>(0, (sum, book) => sum + priceCentsFor(book));
}
