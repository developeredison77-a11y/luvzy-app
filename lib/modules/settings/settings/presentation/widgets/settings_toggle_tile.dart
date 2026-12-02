import 'package:flutter/material.dart';

import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';

/// A switch row of the settings card. [onChanged] is null while the change
/// is being saved.
class SettingsToggleTile extends StatelessWidget {
  const SettingsToggleTile({
    required this.title,
    required this.description,
    required this.value,
    required this.onChanged,
    super.key,
  });

  final String title;
  final String description;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return SwitchListTile(
      value: value,
      onChanged: onChanged,
      title: Text(title, style: Styles.quicksand14Bold),
      subtitle: Text(
        description,
        style: Styles.quicksand11.copyWith(color: colors.textMuted),
      ),
      activeColor: Palette.violet,
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 2),
    );
  }
}
