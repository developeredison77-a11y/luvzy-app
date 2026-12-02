import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../../../../auth/gate/presentation/bloc/auth_gate_bloc.dart';
import '../../../../auth/gate/presentation/bloc/auth_gate_state.dart';
import '../../../document/presentation/widgets/legal_sections_view.dart';
import '../bloc/host_terms_bloc.dart';
import '../bloc/host_terms_event.dart';
import '../bloc/host_terms_state.dart';

/// Where a host accepts the current Host Terms & Conditions. The auth gate
/// sends a verified host here until she accepts; a girl still waiting for
/// verification opens it from her waiting page.
class HostTermsPage extends StatefulWidget {
  const HostTermsPage({super.key});

  @override
  State<HostTermsPage> createState() => _HostTermsPageState();
}

class _HostTermsPageState extends State<HostTermsPage> {
  bool _agreed = false;

  void _onState(BuildContext context, HostTermsState state) {
    final l10n = appText;
    switch (state) {
      case HostTermsAccepted():
        AppToast.success(context, l10n.legalHostTermsAccepted);
        // From the waiting page: back to it. Otherwise the gate moves on.
        if (context.canPop()) context.pop();
      case HostTermsAcceptFailure(:final failure, :final outdated):
        if (outdated) {
          setState(() => _agreed = false);
          AppToast.info(context, l10n.legalHostTermsOutdated);
        } else {
          AppToast.error(context, l10n.failureMessage(failure));
        }
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final gate = context.select<AuthGateBloc, AuthGateState>(
      (bloc) => bloc.state,
    );
    final gateVersion = gate is AuthGateHostTermsRequired
        ? gate.currentVersion
        : gate.account?.hostTerms?.currentVersion ?? '';
    final reAccepting = gate is AuthGateHostTermsRequired;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: context.canPop()
            ? BackButton(onPressed: () => context.pop())
            : null,
      ),
      body: SafeArea(
        top: false,
        child: BlocConsumer<HostTermsBloc, HostTermsState>(
          listenWhen: (previous, current) =>
              previous is HostTermsAccepting &&
              (current is HostTermsAccepted ||
                  current is HostTermsAcceptFailure),
          listener: _onState,
          builder: (context, state) {
            final bloc = context.read<HostTermsBloc>();
            final document = state.document;
            final version = gateVersion.isNotEmpty
                ? gateVersion
                : document?.hostTermsVersion ?? '';
            final accepting = state is HostTermsAccepting;
            final signingOut = state is HostTermsSigningOut;
            final canAccept =
                document != null && _agreed && !accepting && !signingOut;
            return PageScroll(
              children: [
                PageHeading(
                  eyebrow: l10n.legalHostTermsEyebrow,
                  title: reAccepting
                      ? l10n.legalHostTermsTitle
                      : l10n.legalHostTermsTitleNew,
                  subtitle: l10n.legalHostTermsSubtitle,
                ),
                if (version.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Text(
                      l10n.legalHostTermsVersion(version),
                      style: Styles.quicksand12.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                  ),
                if (state case HostTermsAcceptFailure(outdated: true)) ...[
                  StateNote(
                    icon: Icons.update_rounded,
                    title: l10n.legalHostTermsEyebrow,
                    message: l10n.legalHostTermsOutdated,
                    color: Palette.gold,
                  ),
                  const SizedBox(height: 12),
                ],
                ...switch (state) {
                  HostTermsLoading() => const [
                    SkeletonList(count: 3, itemHeight: 160),
                  ],
                  HostTermsLoadFailure(:final failure) => [
                    ErrorNote(
                      title: l10n.legalLoadErrorTitle,
                      message: l10n.failureMessage(failure),
                      onRetry: () => bloc.add(const HostTermsStarted()),
                    ),
                  ],
                  _ when document != null => [
                    LegalSectionsView(sections: document.hostTermsSections),
                    Center(
                      child: TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: () => context.push(AppRoutes.terms),
                        child: Text(l10n.legalHostTermsReadFull),
                      ),
                    ),
                  ],
                  _ => const <Widget>[],
                },
                const SizedBox(height: 8),
                CheckboxListTile(
                  value: _agreed,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  onChanged: document == null || accepting || signingOut
                      ? null
                      : (value) => setState(() => _agreed = value ?? false),
                  title: Text(
                    l10n.legalHostTermsConsent,
                    style: Styles.quicksand14,
                  ),
                ),
                const SizedBox(height: 10),
                GradientButton(
                  label: accepting
                      ? l10n.legalHostTermsAccepting
                      : l10n.legalHostTermsAccept,
                  busy: accepting,
                  onPressed: canAccept
                      ? () => bloc.add(HostTermsAcceptRequested(gateVersion))
                      : null,
                ),
                if (reAccepting)
                  Center(
                    child: TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: () => context.push(AppRoutes.earnings),
                      child: Text(l10n.legalHostTermsEarnings),
                    ),
                  ),
                const SizedBox(height: 8),
                AppOutlineButton(
                  label: signingOut
                      ? l10n.authSigningOut
                      : l10n.authSignOutButton,
                  icon: Icons.logout_rounded,
                  onPressed: signingOut || accepting
                      ? null
                      : () => bloc.add(const HostTermsSignOutRequested()),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
