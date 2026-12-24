import 'package:flutter/material.dart';

import '../../../../shared/style/app_colors.dart';
import '../../../../shared/style/app_dimens.dart';
import '../../../../shared/style/palette.dart';
import '../../../../shared/style/text_styles.dart';
import '../../../../shared/widgets/page_scroll.dart';

/// Full-screen layout of a block page: brand icon, title, texts and actions.
/// The system Back button never leaves it.
class AppBlockView extends StatelessWidget {
  const AppBlockView({
    required this.icon,
    required this.title,
    required this.messages,
    this.actions = const [],
    super.key,
  });

  final IconData icon;
  final String title;

  /// Paragraphs under the title, in order.
  final List<String> messages;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Palette.background,
        body: SafeArea(
          child: Center(
            child: PageScroll(
              padding: const EdgeInsets.all(AppDimens.pagePadding + 4),
              children: [
                const SizedBox(height: 24),
                Center(
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: Palette.gradient,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(22),
                      child: Icon(icon, size: 44, color: Palette.white),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: Styles.quicksand24Bold.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                for (final message in messages) ...[
                  const SizedBox(height: 14),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: Styles.quicksand15Medium.copyWith(
                      color: colors.textMuted,
                      height: 1.45,
                    ),
                  ),
                ],
                const SizedBox(height: 32),
                for (final action in actions) ...[
                  action,
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
