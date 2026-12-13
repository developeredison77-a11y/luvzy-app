import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/text/text.dart';
import '../../../../../injection_container.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../domain/entities/notification_permission_status.dart';
import '../bloc/notification_settings_bloc.dart';

/// The Settings entry for the phone notification permission: shows whether
/// notifications are on and offers "Turn on" (system prompt) or "Manage" /
/// "Open settings" (phone settings). This is the way to enable notifications
/// after declining the one-time explanation page.
class NotificationPermissionTile extends StatelessWidget {
  const NotificationPermissionTile({super.key});

  @override
  Widget build(BuildContext context) {
    // The module may be absent (a page shown on its own in a test harness).
    if (!sl.isRegistered<NotificationSettingsBloc>()) {
      return const SizedBox.shrink();
    }
    return BlocProvider(
      create: (_) =>
          sl<NotificationSettingsBloc>()
            ..add(const NotificationSettingsStarted()),
      child: const _TileBody(),
    );
  }
}

class _TileBody extends StatefulWidget {
  const _TileBody();

  @override
  State<_TileBody> createState() => _TileBodyState();
}

class _TileBodyState extends State<_TileBody> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<NotificationSettingsBloc>().add(
        const NotificationSettingsResumed(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    return BlocBuilder<NotificationSettingsBloc, NotificationSettingsState>(
      builder: (context, state) {
        if (state is! NotificationSettingsLoaded) {
          return const SizedBox.shrink();
        }
        final status = state.status;
        final on = status.isGranted;
        final blocked =
            status == NotificationPermissionStatus.permanentlyDenied;
        final description = on
            ? l10n.notificationSettingsOn
            : blocked
            ? l10n.notificationSettingsBlocked
            : l10n.notificationSettingsOff;
        final action = on
            ? l10n.notificationSettingsManage
            : blocked
            ? l10n.notificationPromptOpenSettings
            : l10n.notificationSettingsTurnOn;
        return AppCard(
          key: const ValueKey('notification-permission-tile'),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
          child: Row(
            children: [
              Icon(
                on
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_off_outlined,
                color: on ? Palette.good : Palette.violet,
              ),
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
                      description,
                      style: Styles.quicksand11.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                key: const ValueKey('notification-permission-action'),
                onPressed: () => context.read<NotificationSettingsBloc>().add(
                  const NotificationSettingsActionPressed(),
                ),
                child: Text(action, style: Styles.quicksand14Bold),
              ),
            ],
          ),
        );
      },
    );
  }
}
