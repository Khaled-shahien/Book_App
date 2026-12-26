import 'dart:async';
import 'dart:convert';

import 'package:book_app/core/error/failure.dart';
import 'package:book_app/core/library/library_entry.dart';
import 'package:book_app/core/navigation/nav_controller.dart';
import 'package:book_app/features/book/book_page.dart';
import 'package:book_app/features/discover/discover_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'helpers/launch_app.dart';

void main() {
  late LaunchedApp app;

  setUp(() => app = LaunchedApp());

  Finder filled(String text) => find.widgetWithText(FilledButton, text);
  Finder chip(String text) => find.widgetWithText(ChoiceChip, text);

  group('the first start', () {
    setUp(() => app = LaunchedApp(welcomeSeen: false));

    testWidgets('greets once, then opens the books', (tester) async {
      await app.open(tester);
      expect(find.textContaining('Find your next book'), findsOneWidget);

      await tester.tapAndSettle(find.text('Start reading'));
      expect(find.byType(DiscoverPage), findsOneWidget);

      await app.open(tester);
      expect(find.byType(DiscoverPage), findsOneWidget);
    });

    testWidgets('leads someone with an account to signing in', (tester) async {
      await app.open(tester);
      await tester.tapAndSettle(find.text('I have an account'));

      await tester.signIn();

      expect(find.byType(DiscoverPage), findsOneWidget);
      expect(find.text('You are signed in.'), findsOneWidget);
    });
  });

  group('a book', () {
    testWidgets('goes from the search onto the shelf', (tester) async {
      await app.open(tester);
      await tester.search('dune');
      await tester.openBookNamed('Dune');

      await tester.tapAndSettle(filled('Want to read'));
      expect(chip('Finished'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp('In your books')), findsOneWidget);
    });

    testWidgets('remembers the page, also after a restart', (tester) async {
      await app.collect([
        entryFor(testBooks[0], status: ReadingStatus.reading),
      ]);
      await app.open(tester);

      await tester.tapAndSettle(find.text('Update page'));
      await tester.enterText(find.byType(TextFormField).first, '301');
      await tester.tapAndSettle(filled('Save'));
      expect(find.text('The book ends at 300'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).first, '75');
      await tester.tapAndSettle(filled('Save'));

      expect(find.text('Page 75 of 300, 25%'), findsOneWidget);
      await app.open(tester);
      expect(find.text('Page 75 of 300, 25%'), findsOneWidget);
    });

    testWidgets('on its last page offers to be finished', (tester) async {
      await app.collect([
        entryFor(testBooks[0], status: ReadingStatus.reading),
      ]);
      await app.open(tester);

      await tester.tapAndSettle(find.text('Update page'));
      await tester.enterText(find.byType(TextFormField).first, '300');
      await tester.tapAndSettle(filled('Save'));
      await tester.tapAndSettle(find.text('Mark as finished'));

      await tester.openTab(AppTab.library);
      expect(find.text('1 book in 2026'), findsOneWidget);
    });

    testWidgets('can be rated, dated and written about', (tester) async {
      await app.collect([
        entryFor(
          testBooks[0],
          status: ReadingStatus.finished,
          finishedAt: today,
        ),
      ]);
      await app.open(tester);
      await tester.openTab(AppTab.library);
      await tester.openBookNamed('Emma');

      await tester.tapAndSettle(find.byTooltip('4 stars'));
      await tester.tapAndSettle(find.textContaining('Finished Dec 26'));
      await tester.tapAndSettle(find.text('3'));
      await tester.tapAndSettle(find.text('OK'));
      await tester.tapAndSettle(find.text('Write a note'));
      await tester.enterText(find.byType(TextField), 'Clever and kind.');
      await tester.tapAndSettle(filled('Done'));

      final entry = app.library.entryOf(testBooks[0].id)!;
      expect(entry.myRating, 4);
      expect(entry.finishedAt, DateTime(2026, 12, 3));
      expect(find.text('Clever and kind.'), findsOneWidget);
    });

    testWidgets('keeps a note when the sheet is closed by Back', (
      tester,
    ) async {
      await app.collect([entryFor(testBooks[0])]);
      await app.open(tester);
      await tester.openTab(AppTab.library);
      await tester.openBookNamed('Emma');

      await tester.tapAndSettle(find.text('Write a note'));
      await tester.enterText(find.byType(TextField), 'Half a tho');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.text('Half a tho'), findsOneWidget);
    });

    testWidgets('comes back whole after being removed', (tester) async {
      await app.collect([entryFor(testBooks[0], note: 'Mine')]);
      await app.open(tester);
      await tester.openTab(AppTab.library);
      await tester.openBookNamed('Emma');

      await tester.tapAndSettle(find.text('Remove'));
      expect(filled('Want to read'), findsOneWidget);
      await tester.tapAndSettle(find.text('Undo'));

      expect(find.text('Mine'), findsOneWidget);
    });

    testWidgets('put on the wrong shelf goes back to its page', (tester) async {
      await app.collect([
        entryFor(testBooks[0], status: ReadingStatus.reading, page: 120),
      ]);
      await app.open(tester);
      await tester.openBookNamed('Emma');

      await tester.tapAndSettle(chip('Finished'));
      await tester.tapAndSettle(find.text('Undo'));

      expect(find.text('Page 120 of 300, 40%'), findsOneWidget);
    });

    testWidgets('finished by mistake goes back to its page', (tester) async {
      await app.collect([
        entryFor(testBooks[0], status: ReadingStatus.reading, page: 120),
      ]);
      await app.open(tester);

      await tester.tapAndSettle(find.text('Update page'));
      final page = tester.widget<EditableText>(find.byType(EditableText).first);
      expect(
        page.controller.selection.textInside('120'),
        '120',
        reason: 'typing replaces the old page',
      );
      await tester.tapAndSettle(find.text('I finished it'));
      await tester.tapAndSettle(find.text('Undo'));

      expect(find.text('Page 120 of 300, 40%'), findsOneWidget);
    });

    testWidgets('is stored with the description of its page', (tester) async {
      app.catalog.descriptions[testBooks[0].id] = 'A match maker.';
      await app.open(tester);
      await tester.openBookNamed('Emma');

      await tester.tapAndSettle(filled('Want to read'));

      expect(
        app.library.entryOf(testBooks[0].id)!.book.description,
        'A match maker.',
      );
    });

    testWidgets('to buy moves to the shelf once it is there', (tester) async {
      await app.open(tester);
      await tester.openBookNamed('Emma');
      await tester.tapAndSettle(find.byTooltip('Add to the list to buy'));
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.openTab(AppTab.library);
      await tester.tapAndSettle(find.text('Got it'));

      await tester.tapAndSettle(chip('Want to read 1'));
      expect(find.text('Emma').hitTestable(), findsWidgets);
    });

    testWidgets('shows its description, or why there is none', (tester) async {
      app.catalog.descriptions[testBooks[0].id] = 'A match maker. ' * 60;
      await app.open(tester);
      await tester.openBookNamed('Emma');

      await tester.tapAndSettle(find.text('Read more'));
      expect(find.text('Show less'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      app.catalog.failure = const NetworkFailure();
      await tester.openBookNamed('Persuasion');
      expect(find.textContaining('You seem to be offline'), findsOneWidget);
      app.catalog.failure = null;
      await tester.tapAndSettle(find.text('Try again'));
      expect(find.text('Nobody has described this book yet.'), findsOneWidget);
    });

    testWidgets('leads to others by the same author and back', (tester) async {
      await app.open(tester);
      await tester.openBookNamed('Emma');

      await tester.tapAndSettle(
        find.descendant(
          of: find.byType(BookPageView),
          matching: find.text('Persuasion'),
        ),
      );
      expect(find.text('First published 1817  ·  300 pages'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('First published 1813  ·  300 pages'), findsOneWidget);
    });
  });

  group('searching', () {
    testWidgets('needs three letters and says so', (tester) async {
      await app.open(tester);
      await tester.search('du');

      expect(find.text('Type at least 3 letters'), findsOneWidget);

      await tester.search('?!()');
      expect(find.text('Type at least 3 letters'), findsOneWidget);
    });

    testWidgets('filters, and offers a way out of nothing', (tester) async {
      await app.open(tester);
      await tester.search('dune');
      expect(find.text('1 book'), findsOneWidget);

      await tester.tapAndSettle(find.text('Free to read'));
      expect(find.text('No books found'), findsOneWidget);
      await tester.tapAndSettle(find.text('Clear filters'));

      expect(find.text('1 book'), findsOneWidget);
    });

    testWidgets('can be repeated from the last searches', (tester) async {
      await app.open(tester);
      await tester.search('dune');
      await tester.pageBack();
      await tester.pumpAndSettle();
      await app.open(tester);
      await tester.openTab(AppTab.browse);

      await tester.tapAndSettle(find.widgetWithText(InputChip, 'dune'));
      expect(find.text('1 book'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tapAndSettle(find.text('Clear'));
      expect(find.byType(InputChip), findsNothing);
    });

    testWidgets('tells about a failure and tries again', (tester) async {
      await app.open(tester);
      app.catalog.failure = const NetworkFailure();
      await tester.search('dune');
      expect(find.text('The search did not work'), findsOneWidget);

      app.catalog.failure = null;
      await tester.tapAndSettle(find.text('Try again'));

      expect(find.text('Dune'), findsWidgets);
    });

    testWidgets('by subject does not offer a best match', (tester) async {
      await app.open(tester);
      await tester.openTab(AppTab.browse);
      await tester.tapAndSettle(find.text('Mystery'));
      expect(find.text('Emma'), findsWidgets);
      expect(find.text('Dune'), findsNothing);

      await tester.tapAndSettle(find.text('Most read'));
      expect(find.text('Highest rated'), findsOneWidget);
      expect(find.text('Best match'), findsNothing);
    });
  });

  testWidgets('without a connection Discover offers to try again', (
    tester,
  ) async {
    app.catalog.failure = const NetworkFailure();
    await app.open(tester);
    expect(find.text('No books to show'), findsOneWidget);

    app.catalog.failure = null;
    await tester.tapAndSettle(find.text('Try again'));

    expect(find.text('Emma'), findsWidgets);
  });

  testWidgets('a goal is set, met and removed', (tester) async {
    await app.collect([
      entryFor(testBooks[0], status: ReadingStatus.finished, finishedAt: today),
    ]);
    await app.open(tester);
    await tester.openTab(AppTab.library);

    await tester.tapAndSettle(find.text('Set a goal'));
    for (var i = 12; i > 1; i--) {
      await tester.tap(find.byTooltip('One less'));
      await tester.pump();
    }
    await tester.tapAndSettle(filled('Save'));
    expect(find.text('1 of 1 books in 2026'), findsOneWidget);
    expect(find.text('You reached your goal.'), findsOneWidget);

    await tester.tapAndSettle(find.text('Change goal'));
    await tester.tapAndSettle(find.text('Remove the goal'));
    expect(find.text('1 book in 2026'), findsOneWidget);
  });

  testWidgets('the books of version 1.0.0 are there after the update', (
    tester,
  ) async {
    Map<String, Object> old(String id, String title) => {
      'id': id,
      'title': title,
      'authors': 'Jane Austen',
      'publishedDate': '1815',
    };
    app = LaunchedApp(
      welcomeSeen: false,
      stored: {
        'saved_v1_sara': jsonEncode([old('a', 'Emma')]),
        'cart_v1_sara': jsonEncode([old('b', 'Dune')]),
      },
    );
    app.accounts.current = sara;

    await app.open(tester);
    await tester.openTab(AppTab.library);

    expect(find.text('Emma').hitTestable(), findsWidgets);
    await tester.tapAndSettle(chip('To buy 1'));
    expect(find.text('Dune').hitTestable(), findsWidgets);
  });

  group('an account', () {
    Future<void> openSignIn(WidgetTester tester) async {
      await tester.openTab(AppTab.account);
      await tester.tapAndSettle(find.text('Sign in'));
    }

    testWidgets('takes the books of the guest along', (tester) async {
      await app.collect([entryFor(testBooks[0])]);
      await app.open(tester);
      await openSignIn(tester);
      await tester.signIn();

      expect(find.text('Sara'), findsOneWidget);
      expect(
        find.text('Your books are saved in your account.'),
        findsOneWidget,
      );
      expect(app.remote.books['sara'], hasLength(1));
    });

    testWidgets('says why signing in failed, until it is corrected', (
      tester,
    ) async {
      await app.open(tester);
      await openSignIn(tester);

      await tester.signIn(password: 'wrong');
      expect(find.text('The email or password is not right.'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).last, 'wron');
      await tester.pumpAndSettle();
      expect(find.text('The email or password is not right.'), findsNothing);
    });

    testWidgets('is created once, however often one taps', (tester) async {
      await app.open(tester);
      await tester.openTab(AppTab.account);
      await tester.tapAndSettle(find.text('Create an account'));
      final fields = find.byType(TextFormField);
      for (final (index, text) in [
        (0, 'Mona'),
        (1, 'mona@example.com'),
        (2, 'secret-22'),
        (3, 'secret-22'),
      ]) {
        await tester.enterText(fields.at(index), text);
      }
      final gate = app.accounts.gate = Completer<void>();
      await tester.ensureVisible(filled('Create account'));
      await tester.pumpAndSettle();
      await tester.tap(filled('Create account'));
      await tester.pump();
      await tester.tap(find.text('One moment'), warnIfMissed: false);
      gate.complete();
      await tester.pumpAndSettle();

      expect(find.text('Mona'), findsOneWidget);
      expect(app.accounts.accounts, hasLength(2));
    });

    testWidgets('is created without leaving the keyboard', (tester) async {
      await app.open(tester);
      await tester.openTab(AppTab.account);
      await tester.tapAndSettle(find.text('Create an account'));

      await tester.tapAndSettle(find.byType(TextFormField).first);
      for (final (text, action) in [
        ('Mona', TextInputAction.next),
        ('mona@example.com', TextInputAction.next),
        ('secret-22', TextInputAction.next),
        ('secret-22', TextInputAction.done),
      ]) {
        tester.testTextInput.enterText(text);
        await tester.testTextInput.receiveAction(action);
        await tester.pumpAndSettle();
      }

      expect(app.accounts.current?.name, 'Mona');
    });

    testWidgets('asks for the address before sending a link', (tester) async {
      await app.open(tester);
      await openSignIn(tester);
      await tester.tapAndSettle(find.text('Forgot your password?'));
      expect(find.textContaining('Enter your email address'), findsOneWidget);
      expect(app.accounts.resets, isEmpty);

      await tester.enterText(find.byType(TextFormField).first, sara.email);
      await tester.tapAndSettle(find.text('Forgot your password?'));
      expect(app.accounts.resets, [sara.email]);
    });

    testWidgets('can change its name', (tester) async {
      app.accounts.current = sara;
      await app.open(tester);
      await tester.openTab(AppTab.account);
      await tester.tapAndSettle(find.text('Change name'));
      await tester.enterText(find.byType(TextFormField), 'Sara K');
      app.accounts.failure = 'You seem to be offline. Check your connection.';
      await tester.tapAndSettle(filled('Save'));
      expect(find.textContaining('You seem to be offline'), findsOneWidget);

      await tester.tapAndSettle(filled('Save'));
      expect(find.text('Sara K'), findsOneWidget);
    });

    testWidgets('is deleted only with the password', (tester) async {
      app.accounts.current = sara;
      await app.open(tester);
      app.library.setStatus(testBooks[0], ReadingStatus.reading);
      await tester.openTab(AppTab.account);
      await tester.tapAndSettle(find.text('Delete account'));

      await tester.enterText(find.byType(TextFormField), 'wrong');
      await tester.tapAndSettle(filled('Delete'));
      expect(find.text('The password is not right.'), findsOneWidget);
      expect(app.accounts.accounts, isNotEmpty);

      await tester.enterText(find.byType(TextFormField), saraPassword);
      await tester.tapAndSettle(filled('Delete'));
      expect(find.text('Your account was deleted.'), findsOneWidget);
      expect(app.accounts.accounts, isEmpty);
      expect(app.library.entries, isEmpty);
      expect(app.remote.books['sara'], isNull);
    });

    testWidgets('tells when books cannot be saved online', (tester) async {
      app.accounts.current = sara;
      app.remote.isRefusing = true;
      await app.open(tester);
      await tester.openTab(AppTab.account);

      expect(find.textContaining('on this phone only'), findsOneWidget);
    });
  });

  testWidgets('the look is chosen by the reader and stays', (tester) async {
    await app.open(tester);
    await tester.openTab(AppTab.account);
    await tester.tapAndSettle(find.text('Appearance'));
    await tester.tapAndSettle(find.text('Dark'));

    await app.open(tester);
    expect(
      Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
      Brightness.dark,
    );
  });

  testWidgets('Back leads to the first tab before it leaves', (tester) async {
    await app.open(tester);
    await tester.openTab(AppTab.account);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(Get.find<NavController>().tab, AppTab.discover);
  });
}
