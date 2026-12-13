import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/widgets/busy_spinner.dart';

/// The message field and send button.
class ThreadComposer extends StatelessWidget {
  const ThreadComposer({
    required this.controller,
    required this.hint,
    required this.enabled,
    required this.sending,
    required this.onSend,
    required this.onChanged,
    super.key,
  });

  final TextEditingController controller;
  final String hint;

  /// False while the allowance is used up.
  final bool enabled;
  final bool sending;
  final VoidCallback onSend;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, value, _) {
          final canSend = enabled && !sending && value.text.trim().isNotEmpty;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  enabled: enabled,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 2000,
                  textInputAction: TextInputAction.send,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) => onChanged(),
                  onSubmitted: (_) {
                    if (canSend) onSend();
                  },
                  decoration: InputDecoration(
                    hintText: hint,
                    counterText: '',
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 13,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: canSend ? Palette.gradient : null,
                  color: canSend ? null : Palette.purple.withValues(alpha: .35),
                  boxShadow: canSend ? Glass.buttonGlow : null,
                ),
                child: IconButton(
                  onPressed: canSend ? onSend : null,
                  tooltip: appText.chatThreadSend,
                  style: IconButton.styleFrom(
                    foregroundColor: Palette.white,
                    disabledForegroundColor: Palette.white.withValues(
                      alpha: .5,
                    ),
                    minimumSize: const Size(48, 48),
                  ),
                  icon: sending
                      ? const BusySpinner(strokeWidth: 2)
                      : const Icon(Icons.send_rounded),
                ),
              ),
            ],
          );
        },
      );
}
