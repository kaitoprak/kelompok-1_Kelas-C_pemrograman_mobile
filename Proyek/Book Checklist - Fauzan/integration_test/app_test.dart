// End-to-end test of the main MyShelf user journey on a real device/desktop.
//
// Run with:  flutter test integration_test -d windows   (or an Android device)
// See README.md -> "Integration tests" for details.

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/user_journey.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'E2E: init app, navigate tabs, search catalog, validate and add entry',
    runMainUserJourney,
  );
}
