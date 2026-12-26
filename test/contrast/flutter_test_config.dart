import 'dart:async';

import 'package:book_app/core/widgets/book_cover.dart';

/// Without the fonts of the app: the letters of the test font are solid
/// blocks, so the contrast check measures the colors themselves and not the
/// smoothed edges of thin letters.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  BookCover.debugWithoutPictures = true;
  await testMain();
}
