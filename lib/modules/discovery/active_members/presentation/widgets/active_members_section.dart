import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/text/text.dart';
import '../../../../../injection_container.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../../../domain/entities/active_profile.dart';
import '../../../presentation/widgets/member_title.dart';
import '../bloc/active_members_bloc.dart';
import '../bloc/active_members_event.dart';
import '../bloc/active_members_state.dart';

/// The members who are online now, each with an interest button. Girls see
/// it on the Calls page (members call her; she can show interest in who is
/// online). Loads and follows live changes by itself; shows nothing when the
/// discovery module is not installed ([createBloc] null and none registered).
class ActiveMembersSection extends StatelessWidget {
  const ActiveMembersSection({this.createBloc, super.key});

  /// Builds the section's bloc; the app's registered one by default.
  final ActiveMembersBloc Function()? createBloc;

  @override
  Widget build(BuildContext context) {
    final create =
        createBloc ??
        (sl.isRegistered<ActiveMembersBloc>()
            ? () => sl<ActiveMembersBloc>()
            : null);
    if (create == null) return const SizedBox.shrink();
    return BlocProvider(
      create: (_) => create()..add(const ActiveMembersStarted()),
      child: const _ActiveMembers(),
    );
  }
}

class _ActiveMembers extends StatelessWidget {
  const _ActiveMembers();

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return BlocConsumer<ActiveMembersBloc, ActiveMembersState>(
      listenWhen: (previous, current) =>
          current is ActiveMembersInterestSet ||
          current is ActiveMembersActionFailed,
      listener: (context, state) {
        switch (state) {
          case ActiveMembersInterestSet(:final name, :final interested):
            AppToast.show(
              context,
              interested
                  ? l10n.discoveryToastInterestSent(name)
                  : l10n.discoveryToastInterestWithdrawn,
            );
          case ActiveMembersActionFailed(:final failure):
            AppToast.error(context, l10n.failureMessage(failure));
          default:
            break;
        }
      },
      builder: (context, state) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: switch (state) {
          ActiveMembersInitial() || ActiveMembersLoading() => const [
            LoadingSkeleton(height: 66, radius: 22),
          ],
          ActiveMembersFailure(:final failure) => [
            ErrorNote(
              title: l10n.discoveryActiveUnavailable,
              message: l10n.failureMessage(failure),
              onRetry: () => context.read<ActiveMembersBloc>().add(
                const ActiveMembersRetried(),
              ),
            ),
          ],
          ActiveMembersLoaded(:final profiles) when profiles.isEmpty => [
            EmptyState(
              icon: Icons.people_outline,
              title: l10n.discoveryActiveEmptyTitle,
              message: l10n.discoveryActiveEmptyMessage,
            ),
          ],
          ActiveMembersLoaded() => [
            Text(
              l10n.discoveryActiveHeading(state.online),
              style: Styles.quicksand17.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            for (final person in state.profiles)
              _ActiveMemberCard(
                key: ValueKey('active-${person.profileKey}'),
                person: person,
                busy: state.pending.contains(person.profileKey),
              ),
          ],
        },
      ),
    );
  }
}

class _ActiveMemberCard extends StatelessWidget {
  const _ActiveMemberCard({
    required this.person,
    required this.busy,
    super.key,
  });

  final ActiveProfile person;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final title = memberTitle(l10n, person.name, person.age);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        child: Row(
          children: [
            MemberAvatar(
              name: person.name,
              photoUrl: person.photoUrl,
              size: 48,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Styles.quicksand14Bold,
                  ),
                  Text(
                    l10n.commonPresenceOnline,
                    style: Styles.quicksand11.copyWith(color: colors.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: busy
                  ? null
                  : () => context.read<ActiveMembersBloc>().add(
                      ActiveMembersInterestToggled(person),
                    ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, 48),
                foregroundColor: colors.textPrimary,
                side: BorderSide(color: colors.fieldBorder),
              ),
              child: Text(
                person.interested
                    ? l10n.discoveryActionUndo
                    : l10n.discoveryActionInterest,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
