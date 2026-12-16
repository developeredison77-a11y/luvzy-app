import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_header_base.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../gate/presentation/widgets/auth_gate_listener.dart';
import '../../../login/presentation/pages/login_page.dart';

/// The first page for a signed-out member: the brand, Get started
/// (registration) and Sign in.
class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  static const _gutter = EdgeInsets.symmetric(horizontal: 16);

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    return SessionNoticeListener(
      child: Scaffold(
        body: DecoratedBox(
          decoration: const BoxDecoration(gradient: Palette.glow),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                // No side padding: the poster runs edge to edge; the rest keeps
                // the 16 px gutter.
                padding: const EdgeInsets.only(top: 12, bottom: 16),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - 28,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: _gutter,
                        child: Row(
                          children: [const LuvzyWordmark(), const Spacer()],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Padding(
                        padding: _gutter,
                        child: Eyebrow(l10n.authEyebrowConnectionStartsHere),
                      ),
                      const SizedBox(height: 12),
                      _Poster(
                        tagline: l10n.authWelcomeTagline,
                        title: l10n.authWelcomeTitle,
                        subtitle: l10n.authWelcomeSubtitle,
                      ),
                      const SizedBox(height: 16),
                      Padding(
                        padding: _gutter,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            GradientButton(
                              label: l10n.authWelcomeGetStarted,
                              icon: Icons.arrow_forward_rounded,
                              onPressed: () =>
                                  context.push(LoginPage.registerLocation),
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  l10n.authSwitchHaveAccount,
                                  style: Styles.quicksand13.copyWith(
                                    color: colors.textMuted,
                                  ),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      context.push(AppRoutes.login),
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(48, 48),
                                  ),
                                  child: Text(
                                    l10n.commonSignIn,
                                    style: Styles.quicksand14Bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              l10n.authWelcomeFooter,
                              textAlign: TextAlign.center,
                              style: Styles.quicksand11.copyWith(
                                color: colors.textDim,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Poster extends StatelessWidget {
  const _Poster({
    required this.tagline,
    required this.title,
    required this.subtitle,
  });

  final String tagline;
  final String title;
  final String subtitle;

  @override
  // Full width, so no rounded corners against the screen edges.
  Widget build(BuildContext context) => ClipRect(
    child: AspectRatio(
      aspectRatio: 3 / 4,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Same hero as the website (main-model); keep the face in frame.
          Image.asset(
            'assets/images/main-model.webp',
            fit: BoxFit.cover,
            alignment: const Alignment(0, -0.4),
            excludeFromSemantics: true,
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [Color(0xEB090618), Color(0x29110824)],
                stops: [0, .6],
              ),
            ),
          ),
          PositionedDirectional(
            start: 20,
            end: 20,
            bottom: 22,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.favorite_border_rounded,
                      size: 15,
                      color: Palette.eyebrow,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        tagline,
                        style: Styles.quicksand12Bold.copyWith(
                          color: Palette.eyebrow,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: Styles.quicksand28Bold.copyWith(
                      color: Palette.white,
                      height: 1.2,
                    ),
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  subtitle,
                  style: Styles.quicksand13.copyWith(
                    color: Palette.text,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
