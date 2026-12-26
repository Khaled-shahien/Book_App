import 'package:book_app/core/models/book_model.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// The cover of a book. Until the picture arrives, and for books without one,
/// the book gets a cloth cover with its title on it.
class BookCover extends StatelessWidget {
  const BookCover({super.key, required this.book, required this.width});

  final BookModel book;
  final double width;

  /// Shows cloth covers only, for tests.
  @visibleForTesting
  static bool debugWithoutPictures = false;

  static const _ratio = 1.5;

  /// Small covers do not need the large picture.
  String get _url => width <= 72 && book.coverUrl.endsWith('-L.jpg')
      ? '${book.coverUrl.substring(0, book.coverUrl.length - 6)}-M.jpg'
      : book.coverUrl;

  @override
  Widget build(BuildContext context) {
    final cloth = ClothCover(book: book, width: width);
    final pixels = (width * MediaQuery.devicePixelRatioOf(context)).round();
    return ExcludeSemantics(
      child: Container(
        width: width,
        height: width * _ratio,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(width > 100 ? 6 : 4),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: debugWithoutPictures || book.coverUrl.isEmpty
            ? cloth
            : CachedNetworkImage(
                // Without this a missing cover comes as an empty picture.
                imageUrl: book.source == BookSource.openLibrary
                    ? '$_url?default=false'
                    : _url,
                memCacheWidth: pixels,
                fit: BoxFit.cover,
                fadeInDuration: const Duration(milliseconds: 200),
                fadeOutDuration: Duration.zero,
                placeholder: (_, _) => cloth,
                errorWidget: (_, _, _) => cloth,
              ),
      ),
    );
  }
}

/// A plain book cover made of the title, in the color of old cloth bindings.
class ClothCover extends StatelessWidget {
  const ClothCover({super.key, required this.book, required this.width});

  final BookModel book;
  final double width;

  static const _cloths = [
    Color(0xFF6E2B33),
    Color(0xFF274B3C),
    Color(0xFF25375C),
    Color(0xFF4E2F5B),
    Color(0xFF1F4F57),
    Color(0xFF85411F),
    Color(0xFF3D4453),
    Color(0xFF53542A),
  ];

  static const thread = Color(0xFFF4EFE3);

  /// The same text always gets the same cloth.
  static Color clothFor(String text) =>
      _cloths[text.codeUnits.fold(0, (sum, unit) => sum + unit) %
          _cloths.length];

  @override
  Widget build(BuildContext context) {
    final color = clothFor(book.id);
    final inset = width * 0.08;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Color.lerp(color, Colors.black, 0.35)!, color, color],
          stops: const [0, 0.07, 1],
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(inset * 1.6, inset, inset, inset),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: thread.withValues(alpha: 0.45)),
          ),
          child: Padding(
            padding: EdgeInsets.all(inset * 0.7),
            child: Center(
              child: Text(
                book.title,
                maxLines: 5,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                // Part of the picture: it must stay inside the cover.
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontFamily: 'Literata',
                  fontWeight: FontWeight.w700,
                  fontSize: width * 0.105,
                  height: 1.2,
                  color: thread,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
