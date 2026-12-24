import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_header_base.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../gate/presentation/widgets/auth_gate_listener.dart';
import '../../../login/presentation/pages/login_page.dart';

/// The first page for a signed-out member: a full-screen photo with the
/// brand on top and the welcome text, Get started (registration) and Sign in
/// over its lower part.
class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    // Light status bar icons over the photo, in light and dark theme alike.
    return SessionNoticeListener(
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
        ),
        child: Scaffold(
          backgroundColor: Palette.background,
          body: Stack(
            fit: StackFit.expand,
            children: [
              // Same hero as the website (main-model), edge to edge and behind
              // the status bar; the face stays in the upper half.
              Image.asset(
                'assets/images/main-model.webp',
                fit: BoxFit.cover,
                alignment: const Alignment(0, -0.35),
                excludeFromSemantics: true,
              ),
              // Keeps the status bar and the logo readable.
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xB3090618), Color(0x00090618)],
                    stops: [0, .24],
                  ),
                ),
              ),
              // Darkens the lower part for the text and the buttons.
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      Color(0xF7090618),
                      Color(0xD9090618),
                      Color(0x00090618),
                    ],
                    stops: [0, .34, .66],
                  ),
                ),
              ),
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) => SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight - 24,
                      ),
                      child: IntrinsicHeight(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Row(children: [LuvzyWordmark(), Spacer()]),
                            const SizedBox(height: 10),
                            Eyebrow(l10n.authEyebrowConnectionStartsHere),
                            // The photo shows through between the brand and
                            // the welcome text.
                            const Spacer(),
                            const SizedBox(height: 120),
                            _WelcomeText(
                              tagline: l10n.authWelcomeTagline,
                              title: l10n.authWelcomeTitle,
                              subtitle: l10n.authWelcomeSubtitle,
                            ),
                            const SizedBox(height: 24),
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
                                    color: Palette.muted,
                                  ),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      context.push(AppRoutes.login),
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(48, 48),
                                    foregroundColor: Palette.white,
                                  ),
                                  child: Text(
                                    l10n.commonSignIn,
                                    style: Styles.quicksand14Bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              l10n.authWelcomeFooter,
                              textAlign: TextAlign.center,
                              style: Styles.quicksand11.copyWith(
                                color: Palette.dim,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tagline, title and subtitle over the lower part of the photo.
class _WelcomeText extends StatelessWidget {
  const _WelcomeText({
    required this.tagline,
    required this.title,
    required this.subtitle,
  });

  final String tagline;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Column(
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
              style: Styles.quicksand12Bold.copyWith(color: Palette.eyebrow),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      Semantics(
        header: true,
        child: Text(
          title,
          style: Styles.quicksand32Bold.copyWith(
            color: Palette.white,
            height: 1.15,
          ),
        ),
      ),
      const SizedBox(height: 8),
      Text(
        subtitle,
        style: Styles.quicksand13.copyWith(color: Palette.text, height: 1.5),
      ),
    ],
  );
}
