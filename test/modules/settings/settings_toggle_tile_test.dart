// Settings switches use the app theme's colours: a white knob on a purple
// track when on (no violet knob override).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/settings/settings/presentation/widgets/settings_toggle_tile.dart';
import 'package:luvzy_app/shared/style/app_theme.dart';
import 'package:luvzy_app/shared/style/palette.dart';

void main() {
  testWidgets('an on switch has a white knob on a purple track', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: SettingsToggleTile(
            title: 'Notifications',
            description: 'Get alerts',
            value: true,
            onChanged: (_) {},
          ),
        ),
      ),
    );

    final tile = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
    expect(tile.activeColor, isNull);
    expect(tile.thumbColor, isNull);
    final theme = Theme.of(tester.element(find.byType(Switch))).switchTheme;
    const on = {WidgetState.selected};
    expect(theme.thumbColor!.resolve(on), Palette.white);
    expect(theme.trackColor!.resolve(on), Palette.purple);
  });
}
