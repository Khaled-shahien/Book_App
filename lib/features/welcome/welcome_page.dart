import 'package:book_app/core/account/session_controller.dart';
import 'package:book_app/core/models/book_model.dart';
import 'package:book_app/core/navigation/app_pages.dart';
import 'package:book_app/core/settings/settings_controller.dart';
import 'package:book_app/core/theme/app_theme.dart';
import 'package:book_app/core/widgets/book_cover.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Shown once, on the first start.
class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  void _start([String? then]) {
    Get.find<SettingsController>().rememberWelcome();
    Get.offAllNamed<void>(Routes.home);
    if (then != null) Get.toNamed<void>(then);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        const _Covers(),
                        const SizedBox(height: 40),
                        Semantics(
                          header: true,
                          child: Text(
                            'Find your next book, and keep your place in it',
                            style: context.texts.headlineMedium,
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Search millions of books, plan what to read, and '
                          'write down what you thought of it. No account '
                          'needed.',
                          style: context.texts.bodyLarge!.copyWith(
                            color: context.colors.inkSoft,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton(
                      onPressed: _start,
                      child: const Text('Start reading'),
                    ),
                    if (Get.find<SessionController>().hasAccounts)
                      TextButton(
                        onPressed: () => _start(Routes.signIn),
                        child: const Text('I have an account'),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Three books that belong to everyone, in their cloth covers.
class _Covers extends StatelessWidget {
  const _Covers();

  static const _books = [
    BookModel(id: 'emma', title: 'Emma'),
    BookModel(id: 'moby-dick', title: 'Moby-Dick'),
    BookModel(id: 'jane', title: 'Jane Eyre'),
  ];

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 200,
    child: Stack(
      alignment: Alignment.center,
      children: [
        for (final (book, x, angle) in [
          (_books[0], -76.0, -0.12),
          (_books[2], 76.0, 0.12),
          (_books[1], 0.0, 0.0),
        ])
          Transform.translate(
            offset: Offset(x, angle == 0 ? 0 : 10),
            child: Transform.rotate(
              angle: angle,
              child: BookCover(book: book, width: 116),
            ),
          ),
      ],
    ),
  );
}
