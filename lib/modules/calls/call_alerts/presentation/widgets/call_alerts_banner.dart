import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/glass/glass_card.dart';
import '../bloc/call_alerts_bloc.dart';
import '../bloc/call_alerts_event.dart';
import '../bloc/call_alerts_state.dart';
import 'call_alerts_sheet.dart';

/// A compact note on the girl's Calls page while incoming-call alerts are not
/// ready. Checks again whenever the app returns to the foreground, and shows
/// the explanation sheet when the bloc asks for it.
class CallAlertsBanner extends StatefulWidget {
  const CallAlertsBanner({super.key});

  @override
  State<CallAlertsBanner> createState() => _CallAlertsBannerState();
}

class _CallAlertsBannerState extends State<CallAlertsBanner>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The bloc may have asked before this page was built.
    if (context.read<CallAlertsBloc>().state is CallAlertsExplaining) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _explain(context);
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<CallAlertsBloc>().add(const CallAlertsResumed());
    }
  }

  Future<void> _explain(BuildContext context) async {
    final bloc = context.read<CallAlertsBloc>();
    final accepted = await showCallAlertsSheet(context);
    bloc.add(
      accepted == true
          ? const CallAlertsExplanationAccepted()
          : const CallAlertsExplanationDismissed(),
    );
  }

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<CallAlertsBloc, CallAlertsState>(
        listenWhen: (previous, next) =>
            next is CallAlertsExplaining && previous is! CallAlertsExplaining,
        listener: (context, state) => _explain(context),
        builder: (context, state) {
          final l10n = appText;
          final (String?, String?) copy = switch (state) {
            CallAlertsNotificationsOff() || CallAlertsExplaining() => (
              l10n.callsAlertsNotificationsMessage,
              l10n.callsAlertsTurnOn,
            ),
            CallAlertsFullScreenOff() => (
              l10n.callsAlertsFullScreenMessage,
              l10n.callsAlertsOpenSettings,
            ),
            CallAlertsBatteryAdvice() => (
              l10n.callsAlertsBatteryMessage,
              l10n.callsChecklistOpenBattery,
            ),
            CallAlertsInitial() || CallAlertsReady() => (null, null),
          };
          final (message, action) = copy;
          if (message == null || action == null) return const SizedBox.shrink();
          final colors = AppColors.of(context);
          return Padding(
            padding: const EdgeInsets.only(bottom: 15),
            child: GlassCard(
              key: const ValueKey('call-alerts-banner'),
              borderColor: Glass.borderStrong,
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
              child: Row(
                children: [
                  const Icon(
                    Icons.notifications_active_rounded,
                    color: Palette.violet,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      message,
                      style: Styles.quicksandDynamic(
                        size: 12,
                        color: colors.textMuted,
                      ),
                    ),
                  ),
                  TextButton(
                    key: const ValueKey('call-alerts-action'),
                    onPressed: () => context.read<CallAlertsBloc>().add(
                      const CallAlertsEnableRequested(),
                    ),
                    child: Text(
                      action,
                      style: Styles.quicksand14.copyWith(
                        color: Palette.violet,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (state is CallAlertsBatteryAdvice)
                    IconButton(
                      key: const ValueKey('call-alerts-dismiss'),
                      tooltip: l10n.callsAlertsBatteryDismiss,
                      visualDensity: VisualDensity.compact,
                      onPressed: () => context.read<CallAlertsBloc>().add(
                        const CallAlertsAdviceDismissed(),
                      ),
                      icon: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: colors.textMuted,
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      );
}
