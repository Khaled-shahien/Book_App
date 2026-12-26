import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/app_pages.dart';

/// A layout that does not fit throws, which fails the test.
void main() {
  for (final name in appPages.keys) {
    testWidgets('$name fits a small phone with the largest text', (
      tester,
    ) async {
      await openPage(tester, name, size: const Size(320, 640), textScale: 2);
    });

    testWidgets('$name fits a tablet and a phone held sideways', (
      tester,
    ) async {
      await openPage(tester, name, size: const Size(800, 1280));
      tester.view.physicalSize = const Size(740, 360);
      await tester.pumpAndSettle();
    });
  }
}
