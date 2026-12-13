import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_header_base.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../domain/entities/app_permission.dart';
import '../bloc/permissions_prompt_bloc.dart';
import '../bloc/permissions_prompt_event.dart';
import '../bloc/permissions_prompt_state.dart';
import '../widgets/permission_row_tile.dart';

/// Lists every permission that is still off, each with an "Allow" button.
/// Opened on top of Home once per login or registration; "Not now" (or Back)
/// closes it. Coming back from the phone settings re-checks the rows and the
/// page closes by itself when nothing is left.
class PermissionsPromptPage extends StatefulWidget {
  const PermissionsPromptPage({super.key});

  @override
  State<PermissionsPromptPage> createState() => _PermissionsPromptPageState();
}

class _PermissionsPromptPageState extends State<PermissionsPromptPage>
    with WidgetsBindingObserver {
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
      context.read<PermissionsPromptBloc>().add(
        const PermissionsPromptResumed(),
      );
    }
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: Palette.glow),
        child: SafeArea(
          child: BlocConsumer<PermissionsPromptBloc, PermissionsPromptState>(
            listenWhen: (previous, current) => current is PermissionsPromptDone,
            listener: (context, state) {
              if (state is! PermissionsPromptDone) return;
              if (state.allOn) {
                AppToast.success(context, l10n.permissionsPromptToastAllOn);
              }
              _close();
            },
            builder: (context, state) {
              final bloc = context.read<PermissionsPromptBloc>();
              final rows = switch (state) {
                PermissionsPromptReady(:final rows) => rows,
                PermissionsPromptRequesting(:final rows) => rows,
                _ => const <PermissionPromptRow>[],
              };
              final requesting = state is PermissionsPromptRequesting
                  ? state.requesting
                  : null;
              final ready = state is PermissionsPromptReady;
              return PageScroll(
                children: [
                  const SizedBox(height: 8),
                  const Center(child: LuvzyWordmark()),
                  const SizedBox(height: 26),
                  Center(
                    child: Container(
                      width: 88,
                      height: 88,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: Palette.gradient,
                        boxShadow: Glass.glow(alpha: .45, blur: 28),
                      ),
                      child: const Icon(
                        Icons.verified_user_rounded,
                        size: 42,
                        color: Palette.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Center(child: Eyebrow(l10n.permissionsPromptEyebrow)),
                  const SizedBox(height: 8),
                  Semantics(
                    header: true,
                    child: Text(
                      l10n.permissionsPromptTitle,
                      textAlign: TextAlign.center,
                      style: Styles.quicksandDynamic(
                        size: 26,
                        weight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.permissionsPromptSubtitle,
                    textAlign: TextAlign.center,
                    style: Styles.quicksand14.copyWith(color: colors.textMuted),
                  ),
                  const SizedBox(height: 24),
                  for (final row in rows)
                    PermissionRowTile(
                      icon: _icon(row.permission),
                      title: _title(row.permission),
                      body: _body(row.permission),
                      actionLabel: row.opensSettings
                          ? l10n.notificationPromptOpenSettings
                          : l10n.permissionsPromptAllow,
                      actionKey: ValueKey(
                        'permission-allow-${row.permission.name}',
                      ),
                      busy: requesting == row.permission,
                      onPressed: ready
                          ? () => bloc.add(
                              PermissionsPromptAllowPressed(row.permission),
                            )
                          : null,
                    ),
                  const SizedBox(height: 8),
                  Center(
                    child: TextButton(
                      key: const ValueKey('permissions-prompt-later'),
                      onPressed: requesting != null
                          ? null
                          : () => bloc.add(const PermissionsPromptDeclined()),
                      child: Text(
                        l10n.permissionsPromptNotNow,
                        style: Styles.quicksand14.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.permissionsPromptFootnote,
                    textAlign: TextAlign.center,
                    style: Styles.quicksand11.copyWith(color: colors.textMuted),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  static IconData _icon(AppPermission permission) => switch (permission) {
    AppPermission.notifications => Icons.notifications_active_rounded,
    AppPermission.fullScreenCalls => Icons.phone_android_rounded,
    AppPermission.camera => Icons.videocam_rounded,
    AppPermission.microphone => Icons.mic_rounded,
    AppPermission.nearbyDevices => Icons.bluetooth_audio_rounded,
    AppPermission.pictureInPicture => Icons.picture_in_picture_alt_rounded,
  };

  static String _title(AppPermission permission) => switch (permission) {
    AppPermission.notifications => appText.permissionNotificationsTitle,
    AppPermission.fullScreenCalls => appText.permissionFullScreenTitle,
    AppPermission.camera => appText.permissionCameraTitle,
    AppPermission.microphone => appText.permissionMicrophoneTitle,
    AppPermission.nearbyDevices => appText.permissionNearbyTitle,
    AppPermission.pictureInPicture => appText.permissionPipTitle,
  };

  static String _body(AppPermission permission) => switch (permission) {
    AppPermission.notifications => appText.permissionNotificationsBody,
    AppPermission.fullScreenCalls => appText.permissionFullScreenBody,
    AppPermission.camera => appText.permissionCameraBody,
    AppPermission.microphone => appText.permissionMicrophoneBody,
    AppPermission.nearbyDevices => appText.permissionNearbyBody,
    AppPermission.pictureInPicture => appText.permissionPipBody,
  };
}
