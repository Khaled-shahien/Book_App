import 'package:book_app/core/widgets/custom_login_buttom.dart';
import 'package:book_app/features/account/edit_name_dialog.dart';
import 'package:book_app/features/cart/cart_manager.dart';
import 'package:book_app/features/details/book_details_page.dart';
import 'package:book_app/features/home/widgets/books_section.dart';
import 'package:book_app/features/saved/saved_books.dart';
import 'package:book_app/features/saved/saved_books_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../helpers/fixtures.dart';

void main() {
  tearDown(() {
    savedBooks.clear();
    CartManager.clearCart();
  });

  testWidgets('the heart saves the book without touching the cart', (
    tester,
  ) async {
    await tester.pumpWidget(
      GetMaterialApp(
        home: BookDetailsPage(book: book(id: 'a')),
      ),
    );
    await tester.tap(find.byTooltip('Save book'));
    await tester.pump();

    expect(savedBooks.items.single.id, 'a');
    expect(CartManager.cartItems, isEmpty);
    expect(find.byTooltip('Remove from saved books'), findsOneWidget);
  });

  testWidgets('the heart on a card saves the book and fills', (tester) async {
    await tester.pumpWidget(
      GetMaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              height: 300,
              child: BookCard(book: book(id: 'a')),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Save book'));
    await tester.pump();

    expect(savedBooks.items.single.id, 'a');
    expect(find.byIcon(Icons.favorite), findsOneWidget);
    expect(find.byType(BookDetailsPage), findsNothing);
  });

  testWidgets('the primary button is inert while disabled', (tester) async {
    await tester.pumpWidget(
      const GetMaterialApp(
        home: Scaffold(
          body: CustomLoginButton(text: 'Loading...', onPressed: null),
        ),
      ),
    );
    await tester.tap(find.text('Loading...'), warnIfMissed: false);
    await tester.pump();
    expect(find.text('Button pressed!'), findsNothing);
  });

  testWidgets('saved books can be removed down to the empty state', (
    tester,
  ) async {
    savedBooks.add(book(id: 'a'));
    await tester.pumpWidget(const GetMaterialApp(home: SavedBooksPage()));
    expect(find.text('Clean Code'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove Clean Code from saved books'));
    await tester.pump();

    expect(find.text('No saved books yet'), findsOneWidget);
  });

  testWidgets('the name dialog validates and trims', (tester) async {
    String? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showDialog<String>(
              context: context,
              builder: (_) => const EditNameDialog(initialName: 'Sara'),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), ' ');
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('Please enter your username'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), ' Sara Ali ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(result, 'Sara Ali');
  });
}
