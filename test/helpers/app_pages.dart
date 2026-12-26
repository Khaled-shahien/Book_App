import 'package:book_app/core/error/failure.dart';
import 'package:book_app/core/library/library_entry.dart';
import 'package:book_app/core/navigation/nav_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'launch_app.dart';

typedef AppPage = ({
  Future<void> Function(LaunchedApp app)? prepare,
  Future<void> Function(WidgetTester tester)? go,
});

final _emma = testBooks[0];
final _library = [
  entryFor(_emma, status: ReadingStatus.reading, page: 120, note: 'Slowly.'),
  entryFor(testBooks[1]),
  entryFor(testBooks[4], status: null, toBuy: true),
  entryFor(
    testBooks[2],
    status: ReadingStatus.finished,
    myRating: 4,
    note: 'Sand, and a lot of it.',
    finishedAt: today,
  ),
];

Future<void> _collect(LaunchedApp app) =>
    app.collect(_library, goals: const {2026: 12});

Future<void> _signedIn(LaunchedApp app) async => app.accounts.current = sara;

Future<void> Function(WidgetTester) _tab(AppTab tab, [String? thenTap]) =>
    (tester) async {
      await tester.openTab(tab);
      if (thenTap != null) await tester.tapAndSettle(find.text(thenTap));
    };

Future<void> Function(WidgetTester) _shelf(String name) => (tester) async {
  await tester.openTab(AppTab.library);
  await tester.tapAndSettle(find.widgetWithText(ChoiceChip, name));
};

/// Every page and state of the app, for the checks that must hold everywhere.
final appPages = <String, AppPage>{
  'welcome': (prepare: (app) async => {}, go: null),
  'discover': (prepare: _collect, go: null),
  'discover without a connection': (
    prepare: (app) async => app.catalog.failure = const NetworkFailure(),
    go: null,
  ),
  'browse': (
    prepare: null,
    go: (tester) async {
      await tester.search('dune');
      await tester.pageBack();
      await tester.pumpAndSettle();
    },
  ),
  'a subject': (prepare: _collect, go: _tab(AppTab.browse, 'Mystery')),
  'results': (prepare: _collect, go: (tester) => tester.search('jane')),
  'no results': (prepare: null, go: (tester) => tester.search('zzzz')),
  'a new book': (prepare: null, go: (tester) => tester.openBookNamed('Emma')),
  'a book being read': (
    prepare: _collect,
    go: (tester) => tester.openBookNamed('Emma'),
  ),
  'a finished book': (
    prepare: _collect,
    go: (tester) async {
      await _shelf('Finished 1')(tester);
      await tester.openBookNamed('Dune');
    },
  ),
  'page sheet': (
    prepare: _collect,
    go: (tester) => tester.tapAndSettle(find.text('Update page')),
  ),
  'note sheet': (
    prepare: _collect,
    go: (tester) async {
      await tester.openBookNamed('Emma');
      await tester.tapAndSettle(find.text('Edit note'));
    },
  ),
  'reading shelf': (prepare: _collect, go: _tab(AppTab.library)),
  'shelf to read': (prepare: _collect, go: _shelf('Want to read 1')),
  'finished shelf': (prepare: _collect, go: _shelf('Finished 1')),
  'shelf to buy': (prepare: _collect, go: _shelf('To buy 1')),
  'empty shelf': (prepare: null, go: _tab(AppTab.library)),
  'goal sheet': (prepare: _collect, go: _tab(AppTab.library, 'Change goal')),
  'account of a guest': (prepare: null, go: _tab(AppTab.account)),
  'account': (prepare: _signedIn, go: _tab(AppTab.account)),
  'name dialog': (prepare: _signedIn, go: _tab(AppTab.account, 'Change name')),
  'delete dialog': (
    prepare: _signedIn,
    go: _tab(AppTab.account, 'Delete account'),
  ),
  'appearance sheet': (prepare: null, go: _tab(AppTab.account, 'Appearance')),
  'sign in': (
    prepare: null,
    go: (tester) async {
      await _tab(AppTab.account, 'Sign in')(tester);
      await tester.signIn(password: 'wrong');
    },
  ),
  'create account': (
    prepare: null,
    go: (tester) async {
      await _tab(AppTab.account, 'Create an account')(tester);
      await tester.tapAndSettle(
        find.widgetWithText(FilledButton, 'Create account'),
      );
    },
  ),
};

/// Opens a page of [appPages].
Future<void> openPage(
  WidgetTester tester,
  String name, {
  Size size = const Size(390, 844),
  double textScale = 1,
  Brightness brightness = Brightness.light,
}) async {
  final page = appPages[name]!;
  final app = LaunchedApp(welcomeSeen: name != 'welcome');
  await page.prepare?.call(app);
  await app.open(
    tester,
    size: size,
    textScale: textScale,
    brightness: brightness,
  );
  await page.go?.call(tester);
}
