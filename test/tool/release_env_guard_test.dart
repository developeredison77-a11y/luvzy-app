// The Android release script's .env guard (tool/build_android_release.sh,
// LUVZY_CHECK_ENV_ONLY=1): launch decision 2026-12-29, Google Play Billing
// only, so a release build never ships user choice (alternative) billing.
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _validEnv = '''
LUVZY_API_BASE_URL=https://api.example.test/api/mobile/v1
REVERB_HOST=ws.example.test
REVERB_SCHEME=https
LUVZY_RAZORPAY_CHECKOUT=false
LUVZY_SIDELOAD_TEST_BILLING=false
''';

/// Runs only the env check of a copy of the script, against [env], in a
/// temporary folder (the script reads `.env` next to its own `tool/` folder).
Future<ProcessResult> _check(String env) async {
  final root = await Directory.systemTemp.createTemp('luvzy_release_env_');
  addTearDown(() => root.delete(recursive: true));
  final script = File('tool/build_android_release.sh').readAsStringSync();
  final tool = Directory('${root.path}/tool')..createSync();
  // A Windows checkout may have CRLF line endings; bash needs LF.
  File(
    '${tool.path}/build_android_release.sh',
  ).writeAsStringSync(script.replaceAll('\r\n', '\n'));
  File('${root.path}/.env').writeAsStringSync(env);
  return Process.run(
    'bash',
    ['tool/build_android_release.sh', 'aab'],
    workingDirectory: root.path,
    environment: {'LUVZY_CHECK_ENV_ONLY': '1'},
  );
}

bool _hasBash() {
  try {
    return Process.runSync('bash', ['-c', 'exit 0']).exitCode == 0;
  } on ProcessException {
    return false;
  }
}

void main() {
  final skip = _hasBash() ? false : 'bash is not available';

  test('a release .env without the key or with false passes', () async {
    for (final line in [
      '',
      'LUVZY_USER_CHOICE_BILLING=\n',
      'LUVZY_USER_CHOICE_BILLING=false\n',
    ]) {
      final result = await _check(_validEnv + line);
      expect(result.exitCode, 0, reason: '$line\n${result.stderr}');
    }
  }, skip: skip);

  test(
    'a release .env that enables user choice billing stops the build',
    () async {
      for (final value in ['true', ' true ', 'TRUE', '"true"', '1', 'yes']) {
        final result = await _check(
          '${_validEnv}LUVZY_USER_CHOICE_BILLING=$value\n',
        );
        expect(result.exitCode, isNot(0), reason: value);
        expect(
          result.stderr as String,
          contains(
            'LUVZY_USER_CHOICE_BILLING in .env must be empty or exactly false '
            'for a release build',
          ),
          reason: value,
        );
        expect(
          result.stderr as String,
          contains(
            'Google Play Billing only; alternative billing is not allowed',
          ),
          reason: value,
        );
      }
    },
    skip: skip,
  );
}
