import 'package:book_app/app.dart';
import 'package:book_app/core/account/account_service.dart';
import 'package:book_app/core/account/firebase_account_service.dart';
import 'package:book_app/core/catalog/open_library_catalog.dart';
import 'package:book_app/core/library/library_remote.dart';
import 'package:book_app/core/utils/app_logger.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Before anything that can throw.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    AppLogger.reportError(
      details.exception,
      details.stack,
      reason: 'FlutterError',
      fatal: true,
    );
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    AppLogger.reportError(error, stack, reason: 'Uncaught', fatal: true);
    return true;
  };

  _addFontLicenses();
  final hasFirebase = await _startFirebase();
  registerServices(
    prefs: await SharedPreferences.getInstance(),
    catalog: OpenLibraryCatalog(),
    accounts: hasFirebase ? FirebaseAccountService() : const NoAccountService(),
    remote: hasFirebase ? FirestoreLibrary() : null,
  );
  runApp(const BookApp());
}

/// Without the git-ignored configuration of a Firebase project the app works,
/// only without accounts.
Future<bool> _startFirebase() async {
  try {
    await Firebase.initializeApp();
    return true;
  } catch (e, st) {
    AppLogger.reportError(e, st, reason: 'no Firebase in this build');
    return false;
  }
}

void _addFontLicenses() => LicenseRegistry.addLicense(() async* {
  for (final font in ['Inter', 'Literata']) {
    yield LicenseEntryWithLineBreaks([
      font,
    ], await rootBundle.loadString('assets/fonts/OFL-$font.txt'));
  }
});
