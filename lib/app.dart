import 'package:book_app/core/account/account_service.dart';
import 'package:book_app/core/account/session_controller.dart';
import 'package:book_app/core/catalog/book_catalog.dart';
import 'package:book_app/core/catalog/catalog_cache.dart';
import 'package:book_app/core/library/library_controller.dart';
import 'package:book_app/core/library/library_remote.dart';
import 'package:book_app/core/library/library_store.dart';
import 'package:book_app/core/navigation/app_pages.dart';
import 'package:book_app/core/navigation/nav_controller.dart';
import 'package:book_app/core/settings/settings_controller.dart';
import 'package:book_app/core/theme/app_theme.dart';
import 'package:book_app/features/discover/discover_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Registers what the whole app shares. Tests and the demo give their own
/// catalog and accounts.
void registerServices({
  required SharedPreferences prefs,
  required BookCatalog catalog,
  required AccountService accounts,
  LibraryRemote? remote,
  DateTime Function() now = DateTime.now,
}) {
  final library = LibraryController(
    store: LibraryStore(prefs, now: now),
    remote: remote,
    now: now,
  );
  Get
    ..put(prefs, permanent: true)
    ..put(catalog, permanent: true)
    ..put(library, permanent: true)
    ..put(SettingsController(prefs), permanent: true)
    ..put(
      SessionController(service: accounts, library: library),
      permanent: true,
    )
    ..put(NavController(), permanent: true)
    ..lazyPut(
      () => DiscoverController(
        catalog: catalog,
        cache: CatalogCache(prefs, now: now),
        now: now,
      ),
      fenix: true,
    );
}

class BookApp extends StatefulWidget {
  const BookApp({super.key});

  @override
  State<BookApp> createState() => _BookAppState();
}

class _BookAppState extends State<BookApp> {
  final _settings = Get.find<SettingsController>();

  // Decided once: a later change must not replace the open page.
  // Someone who is signed in knows the app already, from version 1.0.0.
  late final _firstPage =
      _settings.welcomeSeen || Get.find<SessionController>().service.isSignedIn
      ? Routes.home
      : Routes.welcome;

  @override
  Widget build(BuildContext context) => Obx(
    () => GetMaterialApp(
      title: 'Book App',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: _settings.themeMode,
      initialRoute: _firstPage,
      getPages: AppPages.pages,
    ),
  );
}
