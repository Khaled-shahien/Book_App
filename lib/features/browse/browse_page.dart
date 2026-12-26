import 'package:book_app/core/catalog/book_catalog.dart';
import 'package:book_app/core/settings/settings_controller.dart';
import 'package:book_app/core/theme/app_theme.dart';
import 'package:book_app/core/widgets/book_cover.dart';
import 'package:book_app/core/widgets/page_width.dart';
import 'package:book_app/features/browse/results_page.dart';
import 'package:book_app/features/browse/search_box.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Search, and subjects for someone who does not know what to look for.
class BrowsePage extends StatelessWidget {
  const BrowsePage({super.key});

  /// What the reader sees, and the subject of the catalog.
  static const subjects = {
    'Fiction': 'fiction',
    'Mystery': 'mystery',
    'Fantasy': 'fantasy',
    'Romance': 'romance',
    'Science': 'science',
    'History': 'history',
    'Biography': 'biography',
    'Psychology': 'psychology',
    'Philosophy': 'philosophy',
    'Business': 'business',
    'Technology': 'technology',
    'Self-help': 'self-help',
    'Art': 'art',
    'Travel': 'travel',
    'Cooking': 'cooking',
    'Sports': 'sports',
  };

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final sides = PageWidth.sides(constraints.maxWidth);
      return CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverAppBar(
            pinned: true,
            titleSpacing: sides.left,
            title: const Text('Find a book'),
          ),
          SliverPadding(
            padding: sides,
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 4),
                  SearchBox(
                    onSearch: (text) => openResults(BookQuery(text: text)),
                  ),
                  const _RecentSearches(),
                  const SizedBox(height: 28),
                  Semantics(
                    header: true,
                    child: Text('Subjects', style: context.texts.titleLarge),
                  ),
                  const SizedBox(height: 14),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: sides.copyWith(bottom: 32),
            sliver: SliverGrid(
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 260,
                mainAxisExtent: MediaQuery.textScalerOf(context).scale(72),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
              ),
              delegate: SliverChildListDelegate([
                for (final MapEntry(key: name, value: subject)
                    in subjects.entries)
                  _SubjectTile(name: name, subject: subject),
              ]),
            ),
          ),
        ],
      );
    },
  );
}

class _RecentSearches extends GetView<SettingsController> {
  const _RecentSearches();

  @override
  Widget build(BuildContext context) => Obx(() {
    final searches = controller.searches;
    if (searches.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text('Last searches', style: context.texts.titleSmall),
              ),
            ),
            TextButton(
              onPressed: controller.forgetSearches,
              child: const Text('Clear', semanticsLabel: 'Clear last searches'),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final text in searches)
              InputChip(
                label: Text(text),
                onPressed: () {
                  controller.rememberSearch(text);
                  openResults(BookQuery(text: text));
                },
                onDeleted: () => controller.forgetSearch(text),
                deleteButtonTooltipMessage: 'Forget "$text"',
              ),
          ],
        ),
      ],
    );
  });
}

/// A subject, bound like the back of a book.
class _SubjectTile extends StatelessWidget {
  const _SubjectTile({required this.name, required this.subject});

  final String name;
  final String subject;

  @override
  Widget build(BuildContext context) => Material(
    color: ClothCover.clothFor(subject),
    borderRadius: BorderRadius.circular(8),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => openResults(
        BookQuery(subject: subject, sort: BookSort.mostRead),
        title: name,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          spacing: 12,
          children: [
            const _Thread(),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  name,
                  style: context.texts.titleMedium!.copyWith(
                    color: ClothCover.thread,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The two lines pressed into the back of a cloth cover.
class _Thread extends StatelessWidget {
  const _Thread();

  @override
  Widget build(BuildContext context) => Row(
    spacing: 3,
    children: [
      for (final width in [2.0, 1.0])
        Container(width: width, color: ClothCover.thread.withValues(alpha: .6)),
    ],
  );
}
