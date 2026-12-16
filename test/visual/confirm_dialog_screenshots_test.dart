// Screenshot harness for the shared confirm dialog (showConfirmDialog), with
// the real Coin pack, sign-out and plain "Continue" labels. Skipped unless
// `--dart-define=LUVZY_SHOTS_DIR=<dir>` is given, then writes one PNG per
// scenario and width into that directory: confirm-<scenario>-<width>.png
// (`-ts2` is text scale 2.0). It records looks and makes no assertions about
// them; any exception raised while rendering goes to
// `exceptions-confirm.txt` next to the images ("none" when clean).
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/shared/style/app_theme.dart';
import 'package:luvzy_app/shared/widgets/confirm_dialog.dart';

import '../helpers/app_fonts.dart';

const _shotsDir = String.fromEnvironment('LUVZY_SHOTS_DIR');
const _height = 760.0;
const _dpr = 2.0;

class _Scenario {
  const _Scenario(this.name, this.title, this.message, this.confirm);
  final String name;
  final String title;
  final String message;
  final String? confirm;
}

final _scenarios = [
  _Scenario(
    'coin-pack',
    appText.walletConfirmPackTitle,
    appText.walletConfirmPackMessage('99', '₹9'),
    appText.walletConfirmPackConfirm,
  ),
  _Scenario(
    'coin-pack-test',
    appText.walletConfirmPackTitle,
    appText.walletConfirmPackMessageTest('99', '₹9'),
    appText.walletConfirmPackConfirm,
  ),
  const _Scenario(
    'plain',
    'Leave this chat?',
    'You can come back later.',
    null,
  ),
];

class _ShotWriter extends GoldenFileComparator {
  _ShotWriter(this.dir);
  final String dir;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    await update(golden, imageBytes);
    return true;
  }

  @override
  Future<void> update(Uri golden, Uint8List imageBytes) async {
    final file = File('$dir/${golden.pathSegments.last}');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(imageBytes);
  }
}

final _exceptions = <String>[];

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
    WidgetsApp.debugAllowBannerOverride = false;
    goldenFileComparator = _ShotWriter(_shotsDir);
  });

  tearDownAll(() async {
    // Skipped run: nowhere to write.
    if (_shotsDir.isEmpty) return;
    final file = File('$_shotsDir/exceptions-confirm.txt');
    await file.parent.create(recursive: true);
    await file.writeAsString(
      _exceptions.isEmpty ? 'none\n' : '${_exceptions.join('\n')}\n',
    );
  });

  for (final s in _scenarios) {
    for (final width in [320.0, 360.0, 412.0]) {
      for (final scale in [1.0, 2.0]) {
        if (scale != 1.0 && width != 360.0) continue;
        final name =
            'confirm-${s.name}-${width.toInt()}${scale == 1.0 ? '' : '-ts2'}.png';
        testWidgets(name, skip: _shotsDir.isEmpty, (tester) async {
          tester.view.physicalSize = Size(width * _dpr, _height * _dpr);
          tester.view.devicePixelRatio = _dpr;
          addTearDown(tester.view.reset);
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.dark,
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: FilledButton(
                      onPressed: () => showConfirmDialog(
                        context,
                        title: s.title,
                        message: s.message,
                        confirm: s.confirm,
                        confirmIcon: s.name.startsWith('coin-pack')
                            ? Icons.lock_rounded
                            : null,
                      ),
                      child: const Text('open'),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('open'));
          await tester.pumpAndSettle();
          await expectLater(find.byType(MaterialApp), matchesGoldenFile(name));
          final error = tester.takeException();
          if (error != null) _exceptions.add('$name: $error');
        });
      }
    }
  }
}
