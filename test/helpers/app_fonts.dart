import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

/// The Material icon font inside the Flutter SDK that runs the tests, found
/// through the FLUTTER_ROOT the tool sets for the test process.
String? get _materialIconsFallback {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null || root.isEmpty) return null;
  return [
    root,
    'bin',
    'cache',
    'artifacts',
    'material_fonts',
    'materialicons-regular.otf',
  ].join(Platform.pathSeparator);
}

/// Loads every font family the app bundles (Quicksand, the icon fonts of
/// packages) so widget tests draw real glyphs instead of the test font's
/// boxes. Call it once from `setUpAll`, outside fake async.
Future<void> loadAppFonts() async {
  final manifest =
      json.decode(await rootBundle.loadString('FontManifest.json'))
          as List<dynamic>;
  final loaded = <String>{};
  for (final entry in manifest) {
    final family = (entry as Map<String, dynamic>)['family'] as String;
    final loader = FontLoader(family);
    for (final font in entry['fonts'] as List<dynamic>) {
      final asset = (font as Map<String, dynamic>)['asset'] as String;
      loader.addFont(rootBundle.load(asset));
    }
    await loader.load();
    loaded.add(family);
  }
  if (!loaded.contains('MaterialIcons')) {
    final path = _materialIconsFallback;
    final file = path == null ? null : File(path);
    if (file != null && file.existsSync()) {
      final bytes = file.readAsBytesSync();
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
    }
  }
}
