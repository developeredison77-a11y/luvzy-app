import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../bloc/settings_bloc.dart';
import '../bloc/settings_event.dart';
import '../bloc/settings_state.dart';
import '../widgets/communication_section.dart';
import '../widgets/settings_links.dart';
import '../widgets/settings_toggle_tile.dart';

/// Notifications, presence and communication (hosts), help and legal links and sign out.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  Future<void> _refresh(BuildContext context) {
    final done = Completer<void>();
    context.read<SettingsBloc>().add(SettingsRefreshRequested(done: done));
    return done.future;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () => context.canPop()
              ? context.pop()
              : context.go(AppRoutes.myProfile),
        ),
        title: Text(l10n.commonNavSettings),
      ),
      body: SafeArea(
        top: false,
        child: BlocConsumer<SettingsBloc, SettingsState>(
          listenWhen: (previous, current) => current is SettingsActionFailed,
          listener: (context, state) {
            if (state is SettingsActionFailed) {
              AppToast.error(context, l10n.failureMessage(state.failure));
            }
          },
          builder: (context, state) => PageScroll(
            onRefresh: () => _refresh(context),
            children: [
              PageHeading(
                eyebrow: l10n.commonNavPreferences,
                title: l10n.commonNavSettings,
                subtitle: l10n.settingsScreenSubtitle,
              ),
              ...switch (state) {
                SettingsInitial() ||
                SettingsLoading() => const [_SettingsSkeleton()],
                SettingsFailure(:final failure) => [
                  ErrorNote(
                    title: l10n.settingsScreenUnavailable,
                    message: l10n.failureMessage(failure),
                    onRetry: () => context.read<SettingsBloc>().add(
                      const SettingsRetried(),
                    ),
                  ),
                ],
                SettingsLoaded() => _loaded(context, state),
              },
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _loaded(BuildContext context, SettingsLoaded state) {
    final l10n = appText;
    final bloc = context.read<SettingsBloc>();
    return [
      AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            SettingsToggleTile(
              title: l10n.commonNavNotifications,
              description: l10n.settingsScreenNotificationsDescription,
              value: state.notificationsEnabled,
              onChanged: state.notificationsBusy || state.signingOut
                  ? null
                  : (value) => bloc.add(SettingsNotificationsToggled(value)),
            ),
            if (state.isGirl)
              SettingsToggleTile(
                title: l10n.settingsScreenOnlineTitle,
                description: l10n.settingsScreenOnlineDescription,
                value: state.online,
                onChanged: state.presenceBusy || state.signingOut
                    ? null
                    : (value) => bloc.add(SettingsPresenceToggled(value)),
              ),
          ],
        ),
      ),
      if (state.isGirl) ...[
        const SizedBox(height: 14),
        CommunicationSection(
          settings: state.communication,
          disabled: state.communicationBusy || state.signingOut,
          onChanged: (kind, enabled) =>
              bloc.add(SettingsCommunicationToggled(kind, enabled)),
        ),
      ],
      const SizedBox(height: 14),
      SettingsLinks(isGirl: state.isGirl),
      const SizedBox(height: 14),
      AppOutlineButton(
        label: l10n.authSignOutButton,
        icon: Icons.logout,
        busy: state.signingOut,
        onPressed: () => bloc.add(const SettingsSignOutRequested()),
      ),
    ];
  }
}

/// Placeholder shaped like the loaded page: a switch card and the link list.
class _SettingsSkeleton extends StatelessWidget {
  const _SettingsSkeleton();

  @override
  Widget build(BuildContext context) => Semantics(
    label: appText.commonLoading,
    child: ExcludeSemantics(
      child: const SkeletonShimmer(
        child: Column(
          children: [
            LoadingSkeleton(height: 84, radius: 22),
            SizedBox(height: 14),
            LoadingSkeleton(height: 260, radius: 22),
            SizedBox(height: 14),
            LoadingSkeleton(height: 50, radius: 25),
          ],
        ),
      ),
    ),
  );
}
