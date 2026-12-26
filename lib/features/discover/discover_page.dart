import 'package:book_app/core/library/library_controller.dart';
import 'package:book_app/core/library/library_entry.dart';
import 'package:book_app/core/theme/app_theme.dart';
import 'package:book_app/core/widgets/messages.dart';
import 'package:book_app/core/widgets/page_width.dart';
import 'package:book_app/core/widgets/status_message.dart';
import 'package:book_app/features/book/book_card.dart';
import 'package:book_app/features/browse/results_page.dart';
import 'package:book_app/features/discover/discover_controller.dart';
import 'package:book_app/features/library/reading_card.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class DiscoverPage extends GetView<DiscoverController> {
  const DiscoverPage({super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final sides = PageWidth.sides(constraints.maxWidth);
      return RefreshIndicator(
        onRefresh: () async {
          final messenger = ScaffoldMessenger.of(context);
          final error = await controller.load(evenIfFresh: true);
          // Books are still there, so nothing else tells about the failure.
          if (error != null && controller.failure == null) messenger.say(error);
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              pinned: true,
              titleSpacing: sides.left,
              title: Row(
                children: [
                  Image.asset(
                    'assets/images/mark.png',
                    width: 32,
                    excludeFromSemantics: true,
                    color: context.colors.ink,
                  ),
                  const SizedBox(width: 12),
                  const Text('Discover'),
                ],
              ),
            ),
            SliverToBoxAdapter(child: _ReadingNow(sides: sides)),
            Obx(
              () => controller.failure == null
                  ? SliverList.builder(
                      itemCount: controller.lists.length,
                      itemBuilder: (context, index) =>
                          _Row(list: controller.lists[index], side: sides.left),
                    )
                  : SliverToBoxAdapter(
                      child: StatusMessage(
                        icon: Icons.cloud_off_rounded,
                        title: 'No books to show',
                        text: controller.failure!,
                        action: 'Try again',
                        onAction: () => controller.load(evenIfFresh: true),
                      ),
                    ),
            ),
            const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
          ],
        ),
      );
    },
  );
}

/// The books being read now, so that the page number is one tap away.
class _ReadingNow extends StatelessWidget {
  const _ReadingNow({required this.sides});

  final EdgeInsets sides;

  @override
  Widget build(BuildContext context) => Obx(() {
    final reading = Get.find<LibraryController>().withStatus(
      ReadingStatus.reading,
    );
    if (reading.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: sides.copyWith(top: 8, bottom: 8),
      child: ReadingCard(entry: reading.first),
    );
  });
}

class _Row extends GetView<DiscoverController> {
  const _Row({required this.list, required this.side});

  final DiscoverList list;
  final double side;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(left: side, right: side - 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(list.title, style: context.texts.titleLarge),
                    ),
                    Text(list.text, style: context.texts.bodySmall),
                  ],
                ),
              ),
              if (list.query case final query?)
                TextButton(
                  onPressed: () => openResults(query, title: list.title),
                  child: Text(
                    'See all',
                    semanticsLabel: 'See all: ${list.title}',
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Obx(() {
          if (list.books.isEmpty && list.error.value != null) {
            return Padding(
              padding: EdgeInsets.symmetric(horizontal: side),
              child: _RowError(
                text: list.error.value!,
                onRetry: () => controller.retry(list),
              ),
            );
          }
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: side),
            clipBehavior: Clip.none,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 16,
              children: list.books.isEmpty
                  ? List.filled(6, const _EmptyCard())
                  : [for (final book in list.books) BookCard(book: book)],
            ),
          );
        }),
      ],
    ),
  );
}

class _RowError extends StatelessWidget {
  const _RowError({required this.text, required this.onRetry});

  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Text(text, style: context.texts.bodyMedium),
          TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    ),
  );
}

/// Holds the place of a book that is on its way.
class _EmptyCard extends StatelessWidget {
  const _EmptyCard();

  @override
  Widget build(BuildContext context) {
    Widget block(double width, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.colors.line,
        borderRadius: BorderRadius.circular(6),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        block(BookCard.width, BookCard.width * 1.5),
        block(BookCard.width * 0.9, 12),
        block(BookCard.width * 0.6, 10),
      ],
    );
  }
}
