import 'dart:async';
import 'dart:io';

import 'package:book_app/core/widgets/book_cover.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Real fonts, so that sizes are those of the app, and no network pictures.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final (family, files) in [
    ('Literata', ['Literata-Bold']),
    ('Inter', ['Inter-Regular', 'Inter-Medium', 'Inter-SemiBold']),
  ]) {
    final loader = FontLoader(family);
    for (final file in files) {
      final bytes = File('assets/fonts/$file.ttf').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
  BookCover.debugWithoutPictures = true;
  await testMain();
}
