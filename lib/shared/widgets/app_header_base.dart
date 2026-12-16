import 'package:flutter/material.dart';

import '../style/app_colors.dart';
import '../style/text_styles.dart';
import 'glass/glass_bar.dart';

/// The LUVZY wordmark (the logo image, or the name in text if it fails).
class LuvzyWordmark extends StatelessWidget {
  const LuvzyWordmark({this.width = 116, this.height = 32, super.key});

  final double width;
  final double height;

  /// The brand name, never translated.
  static const brand = 'LUVZY'; // l10n-ignore

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/images/luvzy_logo.webp',
    width: width,
    height: height,
    fit: BoxFit.contain,
    semanticLabel: brand,
    errorBuilder: (_, _, _) => Text(
      brand,
      style: Styles.quicksand24Bold.copyWith(
        color: AppColors.of(context).textPrimary,
      ),
    ),
  );
}

/// Header row of the signed-in shell, on a glass bar with a violet hairline: the wordmark on the start side and
/// [actions] (balance, presence, notifications, avatar) on the end side.
class AppHeaderBase extends StatelessWidget {
  const AppHeaderBase({this.onLogoTap, this.actions = const [], super.key});

  final VoidCallback? onLogoTap;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => GlassBar(
    child: Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 5, 14, 8),
      child: Row(
        children: [
          GestureDetector(onTap: onLogoTap, child: const LuvzyWordmark()),
          const Spacer(),
          ...actions,
        ],
      ),
    ),
  );
}
