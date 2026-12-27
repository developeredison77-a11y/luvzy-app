import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../auth/domain/entities/communication_settings.dart';
import '../../../../notification_permission/settings_entry/presentation/widgets/notification_permission_tile.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../injection_container.dart';
import '../../../../auth/gate/presentation/bloc/viewer_role.dart';
import '../../../../notification_permission/settings_entry/presentation/bloc/notification_settings_bloc.dart';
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
      body: _ResumeRefresh(
        child: SafeArea(
          top: false,
          child: BlocConsumer<SettingsBloc, SettingsState>(
            listenWhen: (previous, current) =>
                current is SettingsActionFailed || current is SettingsSaved,
            listener: (context, state) {
              if (state is SettingsActionFailed) {
                AppToast.error(context, l10n.failureMessage(state.failure));
              } else if (state is SettingsSaved) {
                _toastSaved(context, state);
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
                  SettingsInitial() || SettingsLoading() => [
                    PageSkeleton(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: _loaded(
                          context,
                          SettingsLoaded(
                            isGirl: isGirlMember(context),
                            notificationsEnabled: true,
                            online: true,
                          ),
                          skeleton: true,
                        ),
                      ),
                    ),
                  ],
                  SettingsFailure(:final failure) => [
                    PageFailure(
                      title: l10n.settingsScreenUnavailable,
                      failure: failure,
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
      ),
    );
  }

  void _toastSaved(BuildContext context, SettingsSaved state) {
    final l10n = appText;
    String turned(String setting, bool on) => on
        ? l10n.settingsToastTurnedOn(setting)
        : l10n.settingsToastTurnedOff(setting);
    final message = switch (state.item) {
      SettingsItem.notifications => turned(
        l10n.commonNavNotifications,
        state.notificationsEnabled,
      ),
      SettingsItem.promotional => turned(
        l10n.settingsScreenPromotionalTitle,
        state.promotionalEnabled,
      ),
      SettingsItem.offlineAlerts => turned(
        l10n.settingsScreenOfflineAlertsTitle,
        state.offlineAlertsEnabled ?? false,
      ),
      SettingsItem.presence =>
        state.online
            ? l10n.commonToastPresenceOnline
            : l10n.commonToastPresenceOffline,
      SettingsItem.communication => switch (state.kind) {
        null => null,
        final kind => turned(switch (kind) {
          CommunicationKind.videoCall => l10n.settingsCommunicationVideoTitle,
          CommunicationKind.audioCall => l10n.settingsCommunicationAudioTitle,
          CommunicationKind.chat => l10n.settingsCommunicationChatTitle,
        }, state.communication.isOn(kind)),
      },
      SettingsItem.signOut => null,
    };
    if (message != null) AppToast.success(context, message);
  }

  /// The loaded page; [skeleton] draws it for a [PageSkeleton] (no live Bloc).
  List<Widget> _loaded(
    BuildContext context,
    SettingsLoaded state, {
    bool skeleton = false,
  }) {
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
            SettingsToggleTile(
              title: l10n.settingsScreenPromotionalTitle,
              description: l10n.settingsScreenPromotionalDescription,
              value: state.promotionalEnabled,
              onChanged: state.promotionalBusy || state.signingOut
                  ? null
                  : (value) => bloc.add(SettingsPromotionalToggled(value)),
            ),
            if (state.isGirl)
              SettingsToggleTile(
                title: l10n.settingsScreenOnlineTitle,
                description: state.presenceLocked
                    ? l10n.presenceLockedInCallHint
                    : l10n.settingsScreenOnlineDescription,
                value: state.online,
                onChanged:
                    state.presenceBusy ||
                        state.signingOut ||
                        state.presenceLocked
                    ? null
                    : (value) => bloc.add(SettingsPresenceToggled(value)),
              ),
            if (state.isGirl && state.offlineAlertsEnabled != null)
              SettingsToggleTile(
                title: l10n.settingsScreenOfflineAlertsTitle,
                description: l10n.settingsScreenOfflineAlertsDescription,
                value: state.offlineAlertsEnabled!,
                onChanged: state.offlineAlertsBusy || state.signingOut
                    ? null
                    : (value) => bloc.add(SettingsOfflineAlertsToggled(value)),
              ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      skeleton
          ? const _PermissionTilePlaceholder()
          : const NotificationPermissionTile(),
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

/// Reloads the settings quietly each time the app returns to the foreground,
/// so a switch changed from another device shows up here.
class _ResumeRefresh extends StatefulWidget {
  const _ResumeRefresh({required this.child});

  final Widget child;

  @override
  State<_ResumeRefresh> createState() => _ResumeRefreshState();
}

class _ResumeRefreshState extends State<_ResumeRefresh> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (mounted) {
          context.read<SettingsBloc>().add(const SettingsRefreshRequested());
        }
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The permission tile with a made-up status, for the skeleton: the real tile
/// starts its own Bloc, which a skeleton must not do. Like the real tile it is
/// absent where the permission module is not registered.
class _PermissionTilePlaceholder extends StatelessWidget {
  const _PermissionTilePlaceholder();

  @override
  Widget build(BuildContext context) {
    if (!sl.isRegistered<NotificationSettingsBloc>()) {
      return const SizedBox.shrink();
    }
    final l10n = appText;
    final colors = AppColors.of(context);
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      child: Row(
        children: [
          const Icon(Icons.notifications_off_outlined, color: Palette.violet),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.notificationSettingsTitle,
                  style: Styles.quicksand14Bold,
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.notificationSettingsOff,
                  style: Styles.quicksand11.copyWith(color: colors.textMuted),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: null,
            child: Text(
              l10n.notificationSettingsTurnOn,
              style: Styles.quicksand14Bold,
            ),
          ),
        ],
      ),
    );
  }
}
