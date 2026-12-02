// The same app journeys on a device or emulator:
// `flutter test integration_test/app_journeys_test.dart -d <device>`.
import 'package:integration_test/integration_test.dart';

import '../test/journeys/journeys.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  defineJourneys();
}
