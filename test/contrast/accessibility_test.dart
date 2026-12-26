import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_pages.dart';

void main() {
  for (final brightness in Brightness.values) {
    for (final name in appPages.keys) {
      testWidgets('$name can be read and tapped by everyone, '
          '${brightness.name}', (tester) async {
        final semantics = tester.ensureSemantics();
        await openPage(tester, name, brightness: brightness);

        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        semantics.dispose();
      });
    }
  }
}
