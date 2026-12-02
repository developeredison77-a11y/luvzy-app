import 'package:flutter/widgets.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'app.dart';
import 'core/config/font_licenses.dart';
import 'injection_container.dart';

// Kept so code that still imports the entry point keeps compiling.
export 'app.dart' show LuvzyApp;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // `.env` holds public values only; without it the defaults apply.
  await dotenv.load(isOptional: true);
  registerFontLicenses();
  await initDependencyInjection();
  runApp(const LuvzyApp());
}
