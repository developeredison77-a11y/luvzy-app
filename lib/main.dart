import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'app.dart';
import 'core/config/app_env.dart';
import 'core/config/font_licenses.dart';
import 'core/lifecycle/app_lifecycle.dart';
import 'injection_container.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Release builds keep error text out of logcat and bug reports; debug builds keep their logs.
  if (kReleaseMode) debugPrint = (String? message, {int? wrapWidth}) {};
  // `.env` holds public values only; without it the defaults apply.
  await dotenv.load(isOptional: true);
  if (kReleaseMode) {
    // Refuse to start a release build that would talk to a local or cleartext API.
    final problem = AppEnv.releaseApiBaseUrlProblem(
      AppEnv.fromDotenv().apiBaseUrl,
    );
    if (problem != null) throw StateError(problem);
  }
  registerFontLicenses();
  await initDependencyInjection();
  sl<AppLifecycle>().start();
  runApp(const LuvzyApp());
}
