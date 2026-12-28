import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../../calls/domain/entities/call_record.dart';
import '../../../../safety/block/presentation/widgets/block_member_sheet.dart';
import '../../../../safety/domain/entities/blocked_member.dart';
import '../../../../safety/domain/entities/member_report.dart';
import '../../../../safety/report/presentation/widgets/report_member_sheet.dart';
import '../../../../safety/safety_module.dart';
import '../../../domain/entities/interaction.dart';
import '../../../domain/entities/member_profile.dart';
import '../../../presentation/widgets/discovery_placeholders.dart';
import '../../../../auth/gate/presentation/bloc/viewer_role.dart';
import '../../../presentation/widgets/member_actions.dart';
import '../../../presentation/widgets/member_title.dart';
import '../bloc/member_profile_bloc.dart';
import '../bloc/member_profile_event.dart';
import '../bloc/member_profile_state.dart';
import '../../../../../shared/widgets/glass/glass_card.dart';
import '../../../../../shared/widgets/glass/glass_pill.dart';

/// Opens the report sheet for a member (the safety module's sheet).
typedef ReportSheet =
    Future<ReportOutcome?> Function(BuildContext context, ReportTarget target);

/// Opens the block sheet for a member (the safety module's sheet).
typedef BlockSheet =
    Future<BlockScope?> Function(BuildContext context, BlockTarget target);

/// A member's profile: photo, about, interests; like or interest,
/// message, call, report and block.
class MemberProfilePage extends StatelessWidget {
  const MemberProfilePage({
    this.reportSheet = SafetySheets.report,
    this.blockSheet = SafetySheets.block,
    super.key,
  });

  final ReportSheet reportSheet;
  final BlockSheet blockSheet;

  /// Back to where the member came from; [blocked] tells the list to drop
  /// the member.
  void _leave(BuildContext context, {bool blocked = false}) {
    if (context.canPop()) {
      context.pop(blocked);
    } else {
      context.go(isGirlMember(context) ? AppRoutes.home : AppRoutes.explore);
    }
  }

  void _onState(BuildContext context, MemberProfileState state) {
    final l10n = appText;
    switch (state) {
      case MemberProfileNotice(:final kind, :final member):
        AppToast.success(context, switch (kind) {
          MemberProfileNoticeKind.liked => l10n.discoveryToastLiked(
            member.name,
          ),
          MemberProfileNoticeKind.unliked => l10n.discoveryToastUnliked,
          MemberProfileNoticeKind.interestSent =>
            l10n.discoveryToastInterestSent(member.name),
          MemberProfileNoticeKind.interestWithdrawn =>
            l10n.discoveryToastInterestWithdrawn,
        });
      case MemberProfileActionFailed(:final failure):
        AppToast.error(context, l10n.failureMessage(failure));
      default:
        break;
    }
  }

  Future<void> _reportOrBlock(
    BuildContext context,
    MemberProfile member,
  ) async {
    final l10n = appText;
    final action = await showModalBottomSheet<_SafetyAction>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.report_outlined, color: Palette.gold),
              title: Text(l10n.discoveryProfileReportTitle),
              subtitle: Text(l10n.discoveryProfileReportSubtitle),
              onTap: () => Navigator.pop(context, _SafetyAction.report),
            ),
            ListTile(
              leading: const Icon(Icons.block, color: Palette.danger),
              title: Text(l10n.discoveryProfileBlockTitle(member.name)),
              subtitle: Text(l10n.discoveryProfileBlockSubtitle),
              onTap: () => Navigator.pop(context, _SafetyAction.block),
            ),
          ],
        ),
      ),
    );
    if (action == null || !context.mounted) return;
    switch (action) {
      case _SafetyAction.report:
        final outcome = await reportSheet(
          context,
          ReportTarget(
            userId: member.id,
            name: member.name,
            source: ReportSource.profile,
          ),
        );
        if (outcome?.blocked == true && context.mounted) {
          _leave(context, blocked: true);
        }
      case _SafetyAction.block:
        final scope = await blockSheet(
          context,
          BlockTarget(userId: member.id, name: member.name),
        );
        if (scope != null && context.mounted) _leave(context, blocked: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final back = Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        onPressed: () => _leave(context),
        icon: const Icon(Icons.arrow_back),
        label: Text(l10n.discoveryProfileBack),
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: AppColors.of(context).textPrimary,
        ),
      ),
    );
    return BlocConsumer<MemberProfileBloc, MemberProfileState>(
      listenWhen: (previous, current) =>
          current is MemberProfileNotice ||
          current is MemberProfileActionFailed,
      listener: _onState,
      builder: (context, state) => PageScroll(
        onRefresh: () {
          final done = Completer<void>();
          context.read<MemberProfileBloc>().add(
            MemberProfileRefreshRequested(done: done),
          );
          return done.future;
        },
        children: [
          back,
          ...switch (state) {
            MemberProfileInitial() ||
            MemberProfileLoading() => [_skeleton(context)],
            MemberProfileFailure(:final failure) => [
              PageFailure(
                title: l10n.discoveryProfileUnavailable,
                failure: failure,
                onRetry: () => context.read<MemberProfileBloc>().add(
                  const MemberProfileRetried(),
                ),
              ),
            ],
            MemberProfileLoaded() => _profile(context, state),
          },
        ],
      ),
    );
  }

  /// The loaded profile, drawn with placeholder content and painted as bones.
  Widget _skeleton(BuildContext context) => PageSkeleton(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: _profile(
        context,
        MemberProfileLoaded(
          member: DiscoveryPlaceholders.profile,
          liked: false,
          interested: false,
          viewerIsGirl: isGirlMember(context),
        ),
        skeleton: true,
      ),
    ),
  );

  List<Widget> _profile(
    BuildContext context,
    MemberProfileLoaded state, {
    bool skeleton = false,
  }) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final member = state.member;
    final bloc = context.read<MemberProfileBloc>();
    final girl = state.viewerIsGirl;
    // A like or an interest both count, as on the website.
    final shown = state.liked || state.interested;
    final title = memberTitle(l10n, member.name, member.age);
    final muted = Styles.quicksand15.copyWith(color: colors.textMuted);
    return [
      // The glow sits outside the clip.
      DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          // A glow would show through the translucent photo bone.
          boxShadow: skeleton
              ? null
              : [
                  BoxShadow(
                    color: Palette.violet.withValues(alpha: .35),
                    blurRadius: 22,
                    spreadRadius: -2,
                  ),
                ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: AspectRatio(
            aspectRatio: 1.45,
            child: Stack(
              fit: StackFit.expand,
              children: [
                MemberPhoto(name: member.name, photoUrl: member.photoUrl),
                SkeletonIgnore(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Palette.background.withValues(alpha: .87),
                        ],
                      ),
                    ),
                  ),
                ),
                PositionedDirectional(
                  start: 18,
                  end: 18,
                  bottom: 18,
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Styles.quicksand24.copyWith(
                      color: Palette.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: Palette.tintBorder, width: 1.5),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 16),
      Row(
        children: [
          Icon(
            member.verified ? Icons.verified_user : Icons.person_outline,
            size: 22,
            color: member.verified ? Palette.violet : colors.textMuted,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              member.verified
                  ? l10n.discoveryProfileVerified
                  : l10n.discoveryProfileMember,
              style: Styles.quicksand16Bold.copyWith(
                color: member.verified ? Palette.violet : colors.textMuted,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 4),
      if (member.work.isNotEmpty) Text(member.work, style: muted),
      if (member.city.isNotEmpty) Text(member.city, style: muted),
      const SizedBox(height: 16),
      GlassCard(
        padding: const EdgeInsets.all(18),
        borderColor: Glass.borderStrong,
        child: Text(
          member.bio.isEmpty ? l10n.discoveryProfileNoBio : member.bio,
          style: member.bio.isEmpty
              ? Styles.quicksand16.copyWith(color: colors.textMuted)
              : Styles.quicksand16.copyWith(color: colors.textPrimary),
        ),
      ),
      if (member.interests.isNotEmpty) ...[
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [for (final value in member.interests) GlassTagPill(value)],
        ),
      ],
      const SizedBox(height: 20),
      GlassPillGrid(
        children: [
          if (girl)
            GlassPill(
              primary: true,
              label: shown
                  ? l10n.discoveryProfileUndoInterest
                  : l10n.discoveryProfileSendInterest,
              icon: shown ? Icons.close : Icons.favorite_border,
              busy: state.pending.contains(InteractionType.interest),
              onPressed: () => bloc.add(const MemberProfileInterestToggled()),
            )
          else
            GlassPill(
              primary: true,
              label: shown
                  ? l10n.discoveryProfileLiked
                  : l10n.discoveryProfileLike,
              icon: shown ? Icons.favorite : Icons.favorite_border,
              busy: state.pending.contains(InteractionType.like),
              onPressed: () => bloc.add(const MemberProfileLikeToggled()),
            ),
          if (!girl && member.canVideo)
            GlassPill(
              label: l10n.discoveryProfileVideoIntro,
              icon: Icons.videocam_outlined,
              onPressed: () => callMember(context, member, CallType.video),
            ),
          if (!girl && member.canAudio)
            GlassPill(
              label: l10n.discoveryProfileAudioCall,
              icon: Icons.call,
              onPressed: () => callMember(context, member, CallType.audio),
            ),
          if (member.canChat)
            GlassPill(
              label: l10n.discoveryProfileMessage,
              icon: LucideIcons.messageCircle,
              onPressed: () => openChatWith(context, member),
            ),
        ],
      ),
      const SizedBox(height: 12),
      GlassPill(
        label: l10n.discoveryProfileReportOrBlock,
        icon: Icons.shield_outlined,
        onPressed: () => _reportOrBlock(context, member),
      ),
    ];
  }
}

enum _SafetyAction { report, block }
