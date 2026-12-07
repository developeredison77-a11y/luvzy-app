import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../auth/domain/entities/communication_settings.dart';
import 'settings_toggle_tile.dart';

/// Girls only: the three ways boys may reach her. The last one still on is
/// disabled so at least one always stays on.
class CommunicationSection extends StatelessWidget {
  const CommunicationSection({
    required this.settings,
    required this.disabled,
    required this.onChanged,
    super.key,
  });

  final CommunicationSettings settings;

  /// A save is in flight or the member is signing out.
  final bool disabled;
  final void Function(CommunicationKind kind, bool enabled) onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final lastOn = settings.onCount == 1;
    Widget tile(CommunicationKind kind, String title, String on, String off) {
      final value = settings.isOn(kind);
      final isLast = value && lastOn;
      return SettingsToggleTile(
        title: title,
        description: isLast
            ? l10n.settingsCommunicationKeepOne
            : (value ? on : off),
        value: value,
        onChanged: disabled || isLast
            ? null
            : (enabled) => onChanged(kind, enabled),
      );
    }

    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 14, 15, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.settingsCommunicationTitle,
                  style: Styles.quicksand14Bold,
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.settingsCommunicationSubtitle,
                  style: Styles.quicksand11.copyWith(color: colors.textMuted),
                ),
              ],
            ),
          ),
          tile(
            CommunicationKind.videoCall,
            l10n.settingsCommunicationVideoTitle,
            l10n.settingsCommunicationVideoOn,
            l10n.settingsCommunicationVideoOff,
          ),
          tile(
            CommunicationKind.audioCall,
            l10n.settingsCommunicationAudioTitle,
            l10n.settingsCommunicationAudioOn,
            l10n.settingsCommunicationAudioOff,
          ),
          tile(
            CommunicationKind.chat,
            l10n.settingsCommunicationChatTitle,
            l10n.settingsCommunicationChatOn,
            l10n.settingsCommunicationChatOff,
          ),
        ],
      ),
    );
  }
}
