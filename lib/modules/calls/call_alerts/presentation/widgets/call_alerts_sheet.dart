import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../injection_container.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../domain/entities/call_alerts.dart';
import '../../../domain/usecases/get_call_alerts_readiness.dart';
import '../../../domain/usecases/open_call_alerts_settings.dart';
import '../../../domain/usecases/request_call_alerts_permission.dart';

/// Explains why LUVZY asks for notifications before the system prompt.
/// True when the member chose to continue.
Future<bool?> showCallAlertsSheet(BuildContext context) =>
    showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Glass.sheetFill,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(Glass.sheetRadius),
        ),
        side: BorderSide(color: Glass.border),
      ),
      builder: (context) => const CallAlertsSheet(),
    );

class CallAlertsSheet extends StatelessWidget {
  const CallAlertsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 26),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Eyebrow(l10n.callsAlertsExplainEyebrow),
            const SizedBox(height: 7),
            Text(
              l10n.callsAlertsExplainTitle,
              style: Styles.quicksandDynamic(size: 23, weight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Text(
              l10n.callsAlertsExplainMessage,
              style: Styles.quicksand14.copyWith(color: colors.textMuted),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: GradientButton(
                key: const ValueKey('call-alerts-continue'),
                label: l10n.callsAlertsExplainContinue,
                icon: Icons.notifications_active_rounded,
                onPressed: () => Navigator.of(context).pop(true),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: TextButton(
                key: const ValueKey('call-alerts-later'),
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(
                  l10n.callsAlertsExplainLater,
                  style: Styles.quicksand14.copyWith(color: colors.textMuted),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The call setup checklist: notifications (needed), the lock-screen call
/// screen and battery settings (advice). Callable from anywhere, for example
/// the go-online flow. The use cases default to the app's own; tests pass
/// fakes.
Future<void> showCallChecklistSheet(
  BuildContext context, {
  GetCallAlertsReadiness? getReadiness,
  OpenCallAlertsSettings? openSettings,
  RequestCallAlertsPermission? requestPermission,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Glass.sheetFill,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(
      top: Radius.circular(Glass.sheetRadius),
    ),
    side: BorderSide(color: Glass.border),
  ),
  builder: (context) => CallChecklistSheet(
    getReadiness: getReadiness ?? sl<GetCallAlertsReadiness>(),
    openSettings: openSettings ?? sl<OpenCallAlertsSettings>(),
    requestPermission: requestPermission ?? sl<RequestCallAlertsPermission>(),
  ),
);

class CallChecklistSheet extends StatefulWidget {
  const CallChecklistSheet({
    required this.getReadiness,
    required this.openSettings,
    required this.requestPermission,
    super.key,
  });

  final GetCallAlertsReadiness getReadiness;
  final OpenCallAlertsSettings openSettings;
  final RequestCallAlertsPermission requestPermission;

  @override
  State<CallChecklistSheet> createState() => _CallChecklistSheetState();
}

class _CallChecklistSheetState extends State<CallChecklistSheet>
    with WidgetsBindingObserver {
  CallAlertsReadiness? _readiness;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from the system settings: show what changed.
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final readiness = await widget.getReadiness();
    if (mounted) setState(() => _readiness = readiness);
  }

  Future<void> _allowNotifications() async {
    final result = await widget.requestPermission();
    final readiness = await widget.getReadiness();
    if (!mounted) return;
    setState(() => _readiness = readiness);
    // The system will not ask again: go to the settings page.
    if (!(readiness.notifications && readiness.callChannel) &&
        result != CallAlertsPermissionResult.denied) {
      await widget.openSettings(CallAlertsSetting.notifications);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final readiness = _readiness;
    final rows = <Widget>[];
    if (readiness != null) {
      final notificationsOk = readiness.notifications && readiness.callChannel;
      rows.add(
        _ChecklistRow(
          key: const ValueKey('call-checklist-notifications'),
          done: notificationsOk,
          text: l10n.callsChecklistNotifications,
          action: notificationsOk ? null : l10n.callsChecklistAllow,
          onAction: _allowNotifications,
        ),
      );
      // Only Android 14+ can report this as off.
      if (!readiness.fullScreen) {
        rows.add(
          _ChecklistRow(
            key: const ValueKey('call-checklist-full-screen'),
            done: false,
            text: l10n.callsChecklistFullScreen,
            action: l10n.callsChecklistAllow,
            onAction: () => widget.openSettings(CallAlertsSetting.fullScreen),
          ),
        );
      }
      if (readiness.needsBatteryAdvice) {
        rows.add(
          _ChecklistRow(
            key: const ValueKey('call-checklist-battery'),
            done: false,
            text: l10n.callsChecklistBattery,
            action: l10n.callsChecklistOpenBattery,
            onAction: () => widget.openSettings(CallAlertsSetting.battery),
          ),
        );
      }
      if (readiness.isPowerSaveOn) {
        rows.add(
          _ChecklistRow(
            key: const ValueKey('call-checklist-power-save'),
            done: false,
            text: l10n.callsChecklistPowerSave,
          ),
        );
      }
      if (readiness.isSamsung) {
        rows.add(
          _ChecklistRow(
            key: const ValueKey('call-checklist-samsung'),
            done: false,
            text: l10n.callsChecklistSamsung,
            action: l10n.callsChecklistOpenBattery,
            onAction: () => widget.openSettings(CallAlertsSetting.battery),
          ),
        );
      }
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 26),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Eyebrow(l10n.callsAlertsExplainEyebrow),
              const SizedBox(height: 7),
              Text(
                l10n.callsChecklistTitle,
                style: Styles.quicksandDynamic(
                  size: 23,
                  weight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              ...rows,
              const SizedBox(height: 4),
              Text(
                l10n.callsChecklistMayMiss,
                key: const ValueKey('call-checklist-may-miss'),
                style: Styles.quicksandDynamic(
                  size: 12,
                  color: colors.textMuted,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: GradientButton(
                  key: const ValueKey('call-checklist-done'),
                  label: l10n.callsChecklistDone,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChecklistRow extends StatelessWidget {
  const _ChecklistRow({
    required this.done,
    required this.text,
    this.action,
    this.onAction,
    super.key,
  });

  final bool done;
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            done ? Icons.check_circle_rounded : Icons.info_outline_rounded,
            color: done ? Palette.good : Palette.gold,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  text,
                  style: Styles.quicksand14.copyWith(color: colors.textMuted),
                ),
                if (action != null && onAction != null)
                  TextButton(
                    onPressed: onAction,
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      action!,
                      style: Styles.quicksand14.copyWith(
                        color: Palette.violet,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
