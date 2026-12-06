import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../../../../discovery/active_members/presentation/widgets/active_members_section.dart';
import '../../../domain/entities/call_record.dart';
import '../../../domain/entities/callable_profile.dart';
import '../../../random/presentation/random_call_action.dart';
import '../bloc/calls_bloc.dart';
import '../bloc/calls_event.dart';
import '../bloc/calls_state.dart';
import '../widgets/call_history_tile.dart';
import '../widgets/callable_profile_card.dart';

/// Calls: random and direct calls to hosts online now (callers), the
/// receive-calls note (hosts) and the call log with filters and
/// swipe-to-remove.
class CallsPage extends StatefulWidget {
  const CallsPage({super.key});

  @override
  State<CallsPage> createState() => _CallsPageState();
}

class _CallsPageState extends State<CallsPage> {
  /// Which calls the log shows (a view choice only).
  CallKindFilter _filter = CallKindFilter.all;

  Future<void> _refresh() async {
    final bloc = context.read<CallsBloc>();
    bloc.add(const CallsRefreshRequested());
    await bloc.stream.firstWhere(
      (state) => state is CallsLoaded && state.history is! CallsSectionLoading,
    );
  }

  @override
  Widget build(BuildContext context) => BlocConsumer<CallsBloc, CallsState>(
    listenWhen: (previous, next) =>
        next is CallsLoaded &&
        next.hideFailure != null &&
        (previous is! CallsLoaded || previous.hideFailure != next.hideFailure),
    listener: (context, state) {
      final failure = (state as CallsLoaded).hideFailure?.failure;
      if (failure != null) {
        AppToast.error(context, appText.failureMessage(failure));
      }
    },
    builder: (context, state) {
      final l10n = appText;
      return PageScroll(
        onRefresh: _refresh,
        children: [
          PageHeading(
            eyebrow: l10n.callsListEyebrow,
            title: l10n.commonNavCalls,
            subtitle: l10n.callsListSubtitle,
          ),
          ...switch (state) {
            CallsInitial() => const [SkeletonList(count: 3)],
            CallsLoaded() => _sections(context, state),
          },
        ],
      );
    },
  );

  List<Widget> _sections(BuildContext context, CallsLoaded state) {
    final l10n = appText;
    final unavailable = state.callsUnavailable;
    final records = state.visibleHistory
        .where((call) => _filter.matches(call))
        .toList();
    return [
      if (unavailable) ...[
        StateNote(
          icon: Icons.phone_disabled,
          title: l10n.callsUnavailableTitle,
          message: l10n.callsUnavailableMessage,
        ),
        const SizedBox(height: 15),
      ],
      if (state.receivesCalls) ...[
        StateNote(
          icon: Icons.favorite_border,
          title: l10n.callsListReceiveTitle,
          message: l10n.callsListReceiveMessage,
        ),
        const SizedBox(height: 15),
        const ActiveMembersSection(),
      ] else ...[
        _RandomCallCard(
          enabled: !unavailable,
          receivesCalls: state.receivesCalls,
        ),
        const SizedBox(height: 13),
        _ProfilesSection(section: state.profiles, enabled: !unavailable),
      ],
      const SizedBox(height: 18),
      Text(
        l10n.callsListActivityHeading,
        style: Styles.quicksandDynamic(size: 17, weight: FontWeight.w800),
      ),
      const SizedBox(height: 6),
      Wrap(
        spacing: 7,
        children: [
          for (final filter in CallKindFilter.values)
            ChoiceChip(
              label: Text(filter.label(l10n)),
              selected: _filter == filter,
              onSelected: (_) => setState(() => _filter = filter),
            ),
        ],
      ),
      const SizedBox(height: 8),
      ...switch (state.history) {
        CallsSectionLoading() => const [
          LoadingSkeleton(height: 56, radius: 18),
        ],
        CallsSectionFailed(:final failure) => [
          ErrorNote(
            title: l10n.callsListHistoryUnavailable,
            message: l10n.failureMessage(failure),
            onRetry: () =>
                context.read<CallsBloc>().add(const CallHistoryRetried()),
          ),
        ],
        CallsSectionReady() when records.isEmpty => [
          StateNote(
            icon: Icons.history,
            title: l10n.callsListHistoryEmptyTitle,
            message: l10n.callsListHistoryEmptyMessage,
          ),
        ],
        CallsSectionReady() => [
          for (final record in records)
            CallHistoryTile(
              key: ValueKey(
                'call-${record.id}-${state.restores[record.id] ?? 0}',
              ),
              call: record,
              onRemove: () =>
                  context.read<CallsBloc>().add(CallHideRequested(record)),
            ),
        ],
      },
      const SizedBox(height: 12),
      StateNote(
        icon: Icons.shield_outlined,
        title: l10n.callsListLiveTitle,
        message: l10n.callsListLiveMessage,
      ),
    ];
  }
}

/// Call log filter: everything or one kind of call.
enum CallKindFilter {
  all,
  incoming,
  outgoing,
  missed;

  bool matches(CallRecord call) =>
      this == all || callKindOf(call) == CallKind.values.byName(name);

  String label(AppText l10n) => switch (this) {
    all => l10n.callsFilterAll,
    incoming => l10n.callsFilterIncoming,
    outgoing => l10n.callsFilterOutgoing,
    missed => l10n.callsFilterMissed,
  };
}

class _RandomCallCard extends StatelessWidget {
  const _RandomCallCard({required this.enabled, required this.receivesCalls});

  final bool enabled;
  final bool receivesCalls;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    // The whole card starts the call through the same shared action as the
    // Find button, so one tap path and one duplicate-tap guard.
    return RandomCallAction(
      // The page already knows the role (hosts never see this card).
      readRole: () => receivesCalls ? 'girl' : 'boy',
      builder: (context, view) => AppCard(
        key: const ValueKey('calls-random-card'),
        onTap: enabled ? view.start : null,
        gradient: const LinearGradient(
          colors: [Color(0xFF321E5E), Color(0xFF201A38)],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Eyebrow(l10n.callsListRandomEyebrow),
                  const SizedBox(height: 5),
                  Text(
                    l10n.callsListRandomTitle,
                    style: Styles.quicksandDynamic(
                      size: 17,
                      weight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    l10n.callsListRandomSubtitle,
                    style: Styles.quicksand11.copyWith(
                      color: AppColors.of(context).textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            GradientButton(
              compact: true,
              label: l10n.callsListFind,
              icon: Icons.videocam,
              busy: view.busy,
              onPressed: enabled ? view.start : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfilesSection extends StatelessWidget {
  const _ProfilesSection({required this.section, required this.enabled});

  final CallsSection<List<CallableProfile>> section;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.callsListAvailableTitle,
                style: Styles.quicksandDynamic(
                  size: 17,
                  weight: FontWeight.w800,
                ),
              ),
            ),
            if (section case CallsSectionReady(:final value))
              Text(
                l10n.callsListActiveCount(value.length),
                style: Styles.quicksand11.copyWith(color: Palette.violet),
              ),
          ],
        ),
        const SizedBox(height: 8),
        ...switch (section) {
          CallsSectionLoading() => const [
            LoadingSkeleton(height: 66, radius: 22),
            SizedBox(height: 9),
            LoadingSkeleton(height: 66, radius: 22),
          ],
          CallsSectionFailed(:final failure) => [
            ErrorNote(
              title: l10n.callsListProfilesUnavailable,
              message: l10n.failureMessage(failure),
              onRetry: () => context.read<CallsBloc>().add(
                const CallableProfilesRetried(),
              ),
            ),
          ],
          CallsSectionReady(:final value) when value.isEmpty => [
            StateNote(
              icon: Icons.people_outline,
              title: l10n.callsListNobodyOnline,
              message: l10n.callsListEmptyMessage,
            ),
          ],
          CallsSectionReady(:final value) => [
            for (final profile in value)
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: CallableProfileCard(profile: profile, enabled: enabled),
              ),
          ],
        },
      ],
    );
  }
}
