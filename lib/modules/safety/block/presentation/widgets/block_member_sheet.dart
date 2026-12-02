import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../domain/entities/blocked_member.dart';
import '../../../report/presentation/widgets/report_member_sheet.dart';
import '../bloc/block_member_bloc.dart';
import '../bloc/block_member_event.dart';
import '../bloc/block_member_state.dart';

/// Who is blocked.
class BlockTarget extends Equatable {
  const BlockTarget({
    required this.userId,
    required this.name,
    this.allowMessagesOnly = false,
  });

  final int userId;
  final String name;

  /// Offer "messages only" next to blocking on all of LUVZY.
  final bool allowMessagesOnly;

  @override
  List<Object?> get props => [userId, name, allowMessagesOnly];
}

/// Asks to confirm blocking [target] and sends `POST /safety/blocked`.
/// Returns the scope the member was blocked with, or null when cancelled.
/// [bloc] is closed with the sheet; other modules open it through
/// `SafetySheets.block`.
Future<BlockScope?> showBlockMemberSheet(
  BuildContext context, {
  required BlockMemberBloc bloc,
  required BlockTarget target,
}) => showModalBottomSheet<BlockScope>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => BlocProvider<BlockMemberBloc>(
    create: (_) => bloc,
    child: BlockMemberSheet(target: target),
  ),
);

/// The confirmation shown by [showBlockMemberSheet].
class BlockMemberSheet extends StatelessWidget {
  const BlockMemberSheet({required this.target, super.key});

  final BlockTarget target;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    return BlocConsumer<BlockMemberBloc, BlockMemberState>(
      listenWhen: (previous, current) =>
          current is BlockDone || current is BlockFailed,
      listener: (context, state) {
        switch (state) {
          case BlockDone(:final scope):
            AppToast.success(
              context,
              scope == BlockScope.chat
                  ? appText.safetyBlockDoneChat(target.name)
                  : appText.safetyBlockDone(target.name),
            );
            Navigator.of(context).pop(scope);
          case BlockFailed(:final failure):
            AppToast.error(context, safetyFailureText(appText, failure));
          default:
            break;
        }
      },
      builder: (context, state) {
        final sending = state is BlockSending;
        final bloc = context.read<BlockMemberBloc>();
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  l10n.safetyBlockTitle(target.name),
                  style: Styles.quicksand17Bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.safetyBlockMessage,
                style: Styles.quicksand13.copyWith(color: colors.textMuted),
              ),
              if (target.allowMessagesOnly) ...[
                const SizedBox(height: 8),
                RadioGroupTile(
                  label: l10n.safetyBlockScopeAll,
                  selected: state.scope == BlockScope.all,
                  onTap: sending
                      ? null
                      : () =>
                            bloc.add(const BlockScopeSelected(BlockScope.all)),
                ),
                RadioGroupTile(
                  label: l10n.safetyBlockScopeChat,
                  selected: state.scope == BlockScope.chat,
                  onTap: sending
                      ? null
                      : () =>
                            bloc.add(const BlockScopeSelected(BlockScope.chat)),
                ),
              ],
              const SizedBox(height: 16),
              GradientButton(
                label: l10n.safetyBlockConfirm,
                icon: Icons.block_rounded,
                busy: sending,
                onPressed: () => bloc.add(BlockConfirmed(target.userId)),
              ),
              const SizedBox(height: 8),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: sending ? null : () => Navigator.of(context).pop(),
                child: Text(l10n.commonActionCancel),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A selectable option row (radio look) with a 48 dp target.
class RadioGroupTile extends StatelessWidget {
  const RadioGroupTile({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    inMutuallyExclusiveGroup: true,
    checked: selected,
    child: ListTile(
      minTileHeight: 48,
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        selected
            ? Icons.radio_button_checked_rounded
            : Icons.radio_button_unchecked_rounded,
      ),
      title: Text(label),
      enabled: onTap != null,
      onTap: onTap,
    ),
  );
}
