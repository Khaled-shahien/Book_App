import 'package:book_app/core/models/book_model.dart';
import 'package:book_app/features/saved/saved_books.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Heart that adds [book] to the saved books or removes it.
///
/// With [onCover] it is drawn on a small white circle, for use over a cover.
class SaveBookButton extends StatelessWidget {
  const SaveBookButton({
    super.key,
    required this.book,
    this.color = const Color(0xFF6C63FF),
    this.onCover = false,
  });

  final BookModel book;
  final Color color;
  final bool onCover;

  void _toggle() {
    HapticFeedback.selectionClick();
    if (!savedBooks.remove(book)) savedBooks.add(book);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: savedBooks,
      builder: (context, _) {
        final saved = savedBooks.contains(book);
        final heart = Icon(
          saved ? Icons.favorite : Icons.favorite_border,
          color: color,
          size: onCover ? 16 : null,
        );
        return IconButton(
          tooltip: saved ? 'Remove from saved books' : 'Save book',
          onPressed: _toggle,
          icon: onCover
              ? CircleAvatar(
                  radius: 14,
                  backgroundColor: Colors.white,
                  child: heart,
                )
              : heart,
        );
      },
    );
  }
}
