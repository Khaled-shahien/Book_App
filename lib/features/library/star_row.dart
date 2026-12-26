import 'package:book_app/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// The reader's own rating. With [onChanged] every star is a button, and a
/// tap on the last one again takes the rating away.
class StarRow extends StatelessWidget {
  const StarRow({super.key, required this.stars, this.onChanged});

  final int stars;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    Icon star(int number, double size) => Icon(
      number <= stars ? Icons.star_rounded : Icons.star_outline_rounded,
      size: size,
      color: number <= stars ? context.colors.accent : context.colors.inkSoft,
    );
    if (onChanged == null) {
      return Semantics(
        label: 'Your rating: $stars of 5',
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [for (var i = 1; i <= 5; i++) star(i, 18)],
        ),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Semantics(
            selected: i == stars,
            child: IconButton(
              tooltip: i == 1 ? '1 star' : '$i stars',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
              onPressed: () => onChanged!(i == stars ? 0 : i),
              icon: star(i, 30),
            ),
          ),
      ],
    );
  }
}
