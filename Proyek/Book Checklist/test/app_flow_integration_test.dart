// Headless run of the end-to-end journey, so `flutter test` covers it without
// a device. The scenario itself lives in integration_test/support/.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../integration_test/support/user_journey.dart';

void main() {
  testWidgets(
    'E2E (headless): init app, navigate tabs, search catalog, validate and '
    'add entry',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);

      await runMainUserJourney(tester);
    },
  );
}
