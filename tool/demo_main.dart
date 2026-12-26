import 'package:book_app/app.dart';
import 'package:book_app/core/account/account_service.dart';
import 'package:book_app/core/catalog/open_library_catalog.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'memory_services.dart';

/// Runs the app without a Firebase project:
///
///     flutter run -t tool/demo_main.dart
///
/// The books are real. Accounts and their online copy live only as long as
/// the app runs; `demo@example.com` with `reading-2026` is there from the
/// start.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final library = MemoryLibrary();
  registerServices(
    prefs: await SharedPreferences.getInstance(),
    catalog: OpenLibraryCatalog(),
    accounts: MemoryAccounts()
      ..library = library
      ..add(
        const Account(id: 'demo', email: 'demo@example.com', name: 'Demo'),
        password: 'reading-2026',
      ),
    remote: library,
  );
  runApp(const BookApp());
}
