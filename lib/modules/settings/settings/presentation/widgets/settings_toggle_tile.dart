import 'package:flutter/material.dart';

import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/page_skeleton.dart';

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
    final title = Text(this.title, style: Styles.quicksand14Bold);
    final subtitle = Text(
      description,
      style: Styles.quicksand11.copyWith(color: colors.textMuted),
    );
    const padding = EdgeInsets.symmetric(horizontal: 15, vertical: 2);
    // A skeleton draws the switch as one bone (a switch is not painted by it).
    if (inPageSkeleton(context)) {
      return ListTile(
        title: title,
        subtitle: subtitle,
        contentPadding: padding,
        trailing: const SkeletonBone(
          child: SizedBox(
            width: 52,
            height: 32,
            child: ColoredBox(color: Palette.violet),
          ),
        ),
      );
    }
    return SwitchListTile(
      value: value,
      onChanged: onChanged,
      title: title,
      subtitle: subtitle,
      activeColor: Palette.violet,
      contentPadding: padding,
    );
  }
}
