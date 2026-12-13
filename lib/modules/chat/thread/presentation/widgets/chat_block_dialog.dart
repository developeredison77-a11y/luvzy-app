import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/busy_spinner.dart';
import '../../../domain/entities/chat_block.dart';
import '../bloc/thread_bloc.dart';
import '../bloc/thread_event.dart';
import '../bloc/thread_state.dart';

/// Asks how far to block [name]: messages only or on LUVZY. Nothing is
/// chosen up front, so a block is always a deliberate pick. Sends the block
/// through the [ThreadBloc] above it and closes when it worked; a failure
/// stays in the dialog.
class ChatBlockDialog extends StatefulWidget {
  const ChatBlockDialog({required this.name, super.key});

  final String name;

  @override
  State<ChatBlockDialog> createState() => _ChatBlockDialogState();
}

class _ChatBlockDialogState extends State<ChatBlockDialog> {
  ChatBlockScope? _scope;
  String? _failure;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final name = widget.name;
    return BlocConsumer<ThreadBloc, ThreadState>(
      listenWhen: (previous, current) =>
          current is ThreadMessagesBlocked ||
          current is ThreadBlockedEverywhere ||
          (current is ThreadActionFailed &&
              current.action == ThreadAction.block),
      listener: (context, state) {
        if (state is ThreadActionFailed) {
          setState(
            () => _failure = appText.failureMessage(state.actionFailure),
          );
        } else {
          Navigator.of(context).pop();
        }
      },
      builder: (context, state) {
        final busy = state is ThreadReady && state.busy == ThreadBusy.blocking;
        final scope = _scope;
        return AlertDialog(
          title: Text(l10n.chatBlockTitle(name)),
          scrollable: true,
          content: Semantics(
            container: true,
            label: l10n.chatBlockOptionsLabel,
            explicitChildNodes: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Option(
                  value: ChatBlockScope.messages,
                  groupValue: scope,
                  icon: Icons.speaker_notes_off_outlined,
                  title: l10n.chatBlockMessagesTitle,
                  body: l10n.chatBlockMessagesBody(name),
                  onChanged: busy ? null : (v) => setState(() => _scope = v),
                ),
                _Option(
                  value: ChatBlockScope.everywhere,
                  groupValue: scope,
                  icon: Icons.block_rounded,
                  title: l10n.chatBlockEverywhereTitle,
                  body: l10n.chatBlockEverywhereBody(name),
                  onChanged: busy ? null : (v) => setState(() => _scope = v),
                ),
                if (_failure != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        _failure!,
                        style: Styles.quicksand12.copyWith(
                          color: Palette.danger,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.of(context).pop(),
              child: Text(l10n.commonActionCancel),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Palette.danger,
                foregroundColor: colors.background,
                minimumSize: const Size(48, 48),
              ),
              onPressed: scope == null || busy
                  ? null
                  : () {
                      setState(() => _failure = null);
                      context.read<ThreadBloc>().add(
                        ThreadBlockRequested(scope),
                      );
                    },
              child: BusyContent(
                busy: busy,
                busyLabel: l10n.chatBlockBlocking,
                spinnerColor: Palette.white,
                style: Styles.quicksand14Bold.copyWith(color: Palette.white),
                idle: Text(switch (scope) {
                  ChatBlockScope.messages => l10n.chatBlockConfirmMessages,
                  ChatBlockScope.everywhere => l10n.chatBlockConfirmEverywhere,
                  null => l10n.chatBlockConfirmDefault,
                }),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.value,
    required this.groupValue,
    required this.icon,
    required this.title,
    required this.body,
    required this.onChanged,
  });

  final ChatBlockScope value;
  final ChatBlockScope? groupValue;
  final IconData icon;
  final String title;
  final String body;
  final ValueChanged<ChatBlockScope?>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final selected = value == groupValue;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DecoratedBox(
        decoration: Glass.decoration(
          radius: Glass.fieldRadius,
          borderColor: selected ? Glass.borderStrong : Glass.fieldBorder,
        ),
        // Its own Material, so the tile's ink paints above the glass fill.
        child: Material(
          type: MaterialType.transparency,
          child: RadioListTile<ChatBlockScope>(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Glass.fieldRadius),
            ),
            value: value,
            groupValue: groupValue,
            onChanged: onChanged,
            contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            activeColor: Palette.violet,
            secondary: Icon(icon, color: Palette.danger),
            title: Text(title, style: Styles.quicksand14Bold),
            subtitle: Text(
              body,
              style: Styles.quicksand12.copyWith(color: colors.textMuted),
            ),
          ),
        ),
      ),
    );
  }
}
