import 'dart:async';

import 'package:book_app/core/api/book_services.dart';
import 'package:book_app/core/controllers/nav_controller.dart';
import 'package:book_app/core/error/failure.dart';
import 'package:book_app/core/models/book_model.dart';
import 'package:book_app/core/routes/app_pages.dart';
import 'package:book_app/core/routes/app_routes.dart';
import 'package:book_app/core/theme/app_theme.dart';
import 'package:book_app/core/widgets/main_bottom_nav_bar.dart';
import 'package:book_app/features/cart/cart_manager.dart';
import 'package:book_app/features/home/data/controllers/book_controller.dart';
import 'package:book_app/features/saved/saved_books.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Opens the signed-in screens without a Firebase project:
///
///     flutter run -t tool/demo_main.dart
///
/// Books come from the real Google Books API. Without an API key it often
/// refuses requests; the home screen then shows a few sample classics. The cart and saved books are
/// kept on the device under a demo account. Sign-in, registration and profile
/// changes need Firebase and do not work here.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    GetMaterialApp(
      title: 'Book App demo',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      themeMode: ThemeMode.light,
      initialRoute: Routes.home,
      getPages: [
        for (final page in AppPages.pages)
          if (page.name != Routes.home) page,
        GetPage<void>(
          name: Routes.home,
          page: () => const ModernBottomNavBar(),
          binding: BindingsBuilder<void>(() {
            unawaited(CartManager.shelf.open('demo'));
            unawaited(savedBooks.open('demo'));
            Get
              ..put(NavController())
              ..put(BookController(bookServices: _DemoBookServices()));
          }),
        ),
      ],
    ),
  );
}

class _DemoBookServices extends BookServices {
  static const _classics = [
    ('Pride and Prejudice', 'Jane Austen', '1813', '9780141439518'),
    ('Frankenstein', 'Mary Shelley', '1818', '9780141439471'),
    ('Moby-Dick', 'Herman Melville', '1851', '9780142437247'),
    ('Crime and Punishment', 'Fyodor Dostoyevsky', '1866', '9780140449136'),
    ('Jane Eyre', 'Charlotte Brontë', '1847', '9780141441146'),
    ('Wuthering Heights', 'Emily Brontë', '1847', '9780141439556'),
    ('Dracula', 'Bram Stoker', '1897', '9780141439846'),
  ];

  @override
  Future<List<BookModel>> fetchBooks(
    String query, {
    int maxResults = 30,
    CancelToken? cancelToken,
  }) async {
    try {
      return await super.fetchBooks(
        query,
        maxResults: maxResults,
        cancelToken: cancelToken,
      );
    } on Failure {
      return [
        for (final (title, author, year, isbn) in _classics)
          BookModel(
            id: 'sample-$isbn',
            title: title,
            authors: author,
            thumbnail: 'https://covers.openlibrary.org/b/isbn/$isbn-L.jpg',
            description: 'Sample book shown by the demo entry point.',
            publishedDate: year,
            category: 'Classics',
            rating: 0,
            ratingsCount: 0,
            pageCount: 0,
            isFree: false,
          ),
      ];
    }
  }
}
