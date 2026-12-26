import 'package:book_app/app.dart';
import 'package:book_app/core/account/account_service.dart';
import 'package:book_app/core/library/library_controller.dart';
import 'package:book_app/core/library/library_entry.dart';
import 'package:book_app/core/library/library_store.dart';
import 'package:book_app/core/models/book_model.dart';
import 'package:book_app/core/navigation/nav_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../tool/memory_services.dart';

/// The day on which every test takes place.
final today = DateTime(2026, 12, 26, 12);

BookModel book(
  String title, {
  String author = 'Jane Austen',
  int year = 1813,
  int pages = 300,
  BookAccess access = BookAccess.none,
  List<String> subjects = const ['Mystery', 'Classics'],
  double rating = 4.2,
}) => BookModel(
  id: 'OL${title.replaceAll(' ', '')}W',
  title: title,
  authors: [author],
  year: year,
  pageCount: pages,
  access: access,
  subjects: subjects,
  rating: rating,
  ratingsCount: 120,
);

LibraryEntry entryFor(
  BookModel book, {
  ReadingStatus? status = ReadingStatus.wantToRead,
  bool toBuy = false,
  int page = 0,
  int myRating = 0,
  String note = '',
  DateTime? finishedAt,
  DateTime? updatedAt,
  bool removed = false,
}) => LibraryEntry(
  book: book,
  status: status,
  toBuy: toBuy,
  page: page,
  myRating: myRating,
  note: note,
  finishedAt: finishedAt,
  addedAt: today,
  updatedAt: updatedAt ?? today,
  removed: removed,
);

final testBooks = [
  book('Emma', access: BookAccess.free),
  book('Persuasion', year: 1817, access: BookAccess.borrow),
  book('Dune', author: 'Frank Herbert', year: 1965, subjects: ['Science']),
  book('New Moon Rising', author: 'Ada North', year: 2026),
  book(
    'A Rather Long Title About the Life of Letters in a Small Country Town',
    author: 'Maximiliana von Hohenstaufen-Wolfenbüttel',
    year: 2025,
  ),
];

const sara = Account(id: 'sara', email: 'sara@example.com', name: 'Sara');
const saraPassword = 'secret-1';

/// The whole app on services in memory.
class LaunchedApp {
  LaunchedApp({this.welcomeSeen = true, Map<String, Object> stored = const {}})
    : _stored = {if (welcomeSeen) 'settings_welcome_seen': true, ...stored};

  final bool welcomeSeen;
  final Map<String, Object> _stored;
  final catalog = MemoryCatalog(testBooks);
  final remote = MemoryLibrary();
  late final accounts = MemoryAccounts()
    ..library = remote
    ..add(sara, password: saraPassword);
  late SharedPreferences prefs;
  bool _isFirstStart = true;

  LibraryController get library => Get.find();

  /// Puts books into the library of a guest, or of an account.
  Future<void> collect(
    List<LibraryEntry> entries, {
    String owner = LibraryController.guest,
    Map<int, int> goals = const {},
  }) async {
    await _prepare();
    await LibraryStore(prefs)
        .write(owner, StoredLibrary(entries: entries, goals: goals));
  }

  Future<void> _prepare() async {
    if (!_isFirstStart) return;
    _isFirstStart = false;
    SharedPreferences.setMockInitialValues(_stored);
    prefs = await SharedPreferences.getInstance();
  }

  /// Starts the app. Called again, it starts like after being closed.
  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
    Brightness brightness = Brightness.light,
    bool settle = true,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher
      ..textScaleFactorTestValue = textScale
      ..platformBrightnessTestValue = brightness;
    addTearDown(tester.view.reset);
    // Not all test values: clearing the locale would wake GetX up after the
    // end of the test.
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    addTearDown(Get.reset);
    await _prepare();
    await tester.pumpWidget(const SizedBox());
    Get.reset();
    registerServices(
      prefs: prefs,
      catalog: catalog,
      accounts: accounts,
      remote: remote,
      now: () => today,
    );
    await tester.pumpWidget(BookApp(key: UniqueKey()));
    settle ? await tester.pumpAndSettle() : await tester.pump();
  }
}

extension AppActions on WidgetTester {
  Future<void> tapAndSettle(Finder finder) async {
    if (finder.evaluate().isEmpty) {
      // Further down in a list that builds only what shows.
      await scrollUntilVisible(
        finder,
        200,
        scrollable: find
            .byWidgetPredicate(
              (widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down,
            )
            .hitTestable()
            .first,
      );
    }
    await ensureVisible(finder.first);
    await pumpAndSettle();
    await tap(finder.first);
    await pumpAndSettle();
  }

  Future<void> openTab(AppTab tab) async {
    Get.find<NavController>().open(tab);
    await pumpAndSettle();
  }

  Future<void> openBookNamed(String title) =>
      tapAndSettle(find.text(title).hitTestable());

  Future<void> search(String text) async {
    await openTab(AppTab.browse);
    await enterText(find.byType(TextField), text);
    await testTextInput.receiveAction(TextInputAction.search);
    await pumpAndSettle();
  }

  Future<void> signIn({String password = saraPassword}) async {
    await enterText(find.byType(TextFormField).first, sara.email);
    await enterText(find.byType(TextFormField).last, password);
    await tapAndSettle(find.widgetWithText(FilledButton, 'Sign in'));
  }
}
