import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/widgets/glass/glass_card.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/empty_state.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../domain/entities/host_plan.dart';
import '../bloc/host_plans_bloc.dart';
import '../bloc/host_plans_event.dart';
import '../bloc/host_plans_state.dart';
import '../format/plan_formats.dart';
import '../widgets/host_plan_card.dart';
import '../widgets/host_plans_placeholders.dart';

/// A host's plans: what members pay on each plan, what she earns, and the
/// switch. Website: `HostPlansPage` in `App.tsx`. Hosts only; the plan
/// change wait is the server's, and "Contact us" opens the contact form
/// prefilled for a plan-change request.
class HostPlansPage extends StatelessWidget {
  const HostPlansPage({this.now = DateTime.now, super.key});

  /// The time the page compares waits against (a seam for tests).
  final DateTime Function() now;

  void _contact(
    BuildContext context, {
    String? current,
    String? requested,
    DateTime? nextChangeAt,
  }) => context.push(
    hostPlanContactLocation(
      appText,
      currentPlan: current,
      requestedPlan: requested,
      nextChangeAt: nextChangeAt,
    ),
  );

  Future<void> _choose(
    BuildContext context,
    HostPlansLoaded state,
    HostPlan plan,
  ) async {
    final bloc = context.read<HostPlansBloc>();
    final locked = state.current.isLocked(now());
    if (locked) {
      await showDialog<void>(
        context: context,
        builder: (dialog) => _WaitDialog(
          nextChange: state.current.nextChangeAt ?? now(),
          onContact: () {
            Navigator.pop(dialog);
            _contact(
              context,
              current: state.current.plan?.name,
              requested: plan.name,
              nextChangeAt: state.current.nextChangeAt,
            );
          },
        ),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => _ConfirmDialog(
        plan: plan,
        intervalDays: state.current.changeIntervalDays,
        now: now(),
      ),
    );
    if (confirmed == true) bloc.add(HostPlanSelected(plan));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: l10n.commonActionBack,
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.home),
        ),
        title: Text(l10n.hostPlansTitle),
      ),
      body: SafeArea(
        top: false,
        child: BlocConsumer<HostPlansBloc, HostPlansState>(
          listenWhen: (previous, current) =>
              current is HostPlansLoaded &&
              current.switching != HostPlanSwitch.idle &&
              current.switching != HostPlanSwitch.saving &&
              (previous is! HostPlansLoaded ||
                  previous.switching != current.switching),
          listener: (context, state) {
            if (state is! HostPlansLoaded) return;
            final l10n = appText;
            switch (state.switching) {
              case HostPlanSwitch.saved:
                final name =
                    state.current.plan?.name ?? state.switchingTo?.name;
                final next = state.current.nextChangeAt;
                AppToast.success(
                  context,
                  next == null
                      ? l10n.hostPlansNoticeSwitched(name ?? '')
                      : l10n.hostPlansNoticeSwitchedWithDate(
                          name ?? '',
                          formatPlanDate(l10n.localeName, next),
                        ),
                );
                context.read<HostPlansBloc>().add(
                  const HostPlanNoticeDismissed(),
                );
              case HostPlanSwitch.failed:
                final failure = state.switchFailure;
                AppToast.error(
                  context,
                  failure == null
                      ? l10n.hostPlansChangeFailed
                      : l10n.failureMessage(failure),
                );
                context.read<HostPlansBloc>().add(
                  const HostPlanNoticeDismissed(),
                );
              case HostPlanSwitch.idle || HostPlanSwitch.saving:
                break;
            }
          },
          builder: (context, state) {
            final bloc = context.read<HostPlansBloc>();
            return PageScroll(
              onRefresh: () {
                final done = Completer<void>();
                bloc.add(HostPlansRefreshRequested(done: done));
                return done.future;
              },
              children: [
                PageHeading(
                  eyebrow: l10n.hostPlansEyebrow,
                  title: l10n.hostPlansTitle,
                  subtitle: _subtitle(l10n, state),
                ),
                ..._body(context, state),
              ],
            );
          },
        ),
      ),
    );
  }

  String _subtitle(AppText l10n, HostPlansState state) {
    final share = state is HostPlansLoaded
        ? (state.current.plan?.commissionPercentage ??
              (state.plans.isEmpty
                  ? null
                  : state.plans.first.commissionPercentage))
        : null;
    final percent = share == null ? null : double.tryParse(share);
    if (percent == null) return l10n.hostPlansSubtitleShare;
    final text = percent == percent.roundToDouble()
        ? '${percent.round()}%'
        : '$percent%';
    return l10n.hostPlansSubtitlePercent(text);
  }

  List<Widget> _body(BuildContext context, HostPlansState state) {
    final l10n = appText;
    final bloc = context.read<HostPlansBloc>();
    switch (state) {
      case HostPlansInitial() || HostPlansLoading():
        return [
          PageSkeleton(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _loaded(
                context,
                HostPlansLoaded(
                  plans: HostPlansPlaceholders.plans,
                  current: HostPlansPlaceholders.current,
                ),
              ),
            ),
          ),
        ];
      case HostPlansNotHost():
        return [
          EmptyState(
            icon: Icons.workspace_premium_outlined,
            title: l10n.hostPlansInactiveTitle,
            message: l10n.hostPlansInactiveText,
            action: GradientButton(
              label: l10n.hostPlansContactUs,
              onPressed: () => context.push(AppRoutes.newSupportRequest),
            ),
          ),
        ];
      case HostPlansFailure(:final failure):
        return [
          PageFailure(
            title: l10n.hostPlansUnavailableTitle,
            failure: failure,
            onRetry: () => bloc.add(const HostPlansRetried()),
          ),
        ];
      case final HostPlansLoaded loaded:
        return _loaded(context, loaded);
    }
  }

  List<Widget> _loaded(BuildContext context, HostPlansLoaded state) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final current = state.current;
    final locked = current.isLocked(now());
    final next = current.nextChangeAt;
    final currentId = current.plan?.id;
    return [
      GlassCard(
        glow: !inPageSkeleton(context),
        borderColor: Glass.borderStrong,
        gradient: Glass.heroFill,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.workspace_premium, color: Palette.gold),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.hostPlansYourPlan,
                    style: Styles.quicksand11Bold.copyWith(
                      color: Palette.eyebrow,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              current.plan == null
                  ? l10n.hostPlansNoPlan
                  : (current.plan?.name ?? ''),
              style: Styles.quicksand28Bold.copyWith(color: Palette.white),
            ),
            if (current.plan != null &&
                current.plan!.isDefault &&
                current.selectedAt == null)
              Text(
                l10n.hostPlansDefaultTag,
                style: Styles.quicksand12.copyWith(color: colors.textMuted),
              ),
            const SizedBox(height: 6),
            Text(
              locked && next != null
                  ? l10n.hostPlansLockedNote(
                      formatPlanDate(l10n.localeName, next),
                    )
                  : l10n.hostPlansCanChange(current.changeIntervalDays),
              style: Styles.quicksand13.copyWith(color: colors.textMuted),
            ),
            Wrap(
              children: [
                if (locked)
                  TextButton(
                    onPressed: () => _contact(
                      context,
                      current: current.plan?.name,
                      nextChangeAt: next,
                    ),
                    child: Text(l10n.hostPlansContactUs),
                  ),
                TextButton(
                  onPressed: () => context.push(AppRoutes.earnings),
                  child: Text(l10n.hostPlansSeeEarnings),
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      if (state.plans.isEmpty)
        EmptyState(
          icon: Icons.workspace_premium_outlined,
          title: l10n.hostPlansNoneAvailable,
          message: l10n.hostPlansInfo,
        ),
      for (final plan in state.plans)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: HostPlanCard(
            plan: plan,
            isCurrent: plan.id == currentId,
            switchOn: locked ? next : null,
            onChoose: state.saving ? null : () => _choose(context, state, plan),
          ),
        ),
      StateNote(
        icon: Icons.lock_open_rounded,
        title: 'How plans unlock',
        message: hostPlanRuleNote(
          l10n.localeName,
          state.plans,
          current.lifetimeWithdrawnMinor,
        ),
      ),
      const SizedBox(height: 12),
      StateNote(
        icon: Icons.info_outline,
        title: l10n.hostPlansInfoTitle,
        message: l10n.hostPlansInfo,
      ),
    ];
  }
}

class _ConfirmDialog extends StatelessWidget {
  const _ConfirmDialog({
    required this.plan,
    required this.intervalDays,
    required this.now,
  });

  final HostPlan plan;
  final int intervalDays;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final locale = l10n.localeName;
    final date = now.add(Duration(days: intervalDays));
    return AlertDialog(
      title: Text(l10n.hostPlansConfirmTitle(plan.name)),
      content: SingleChildScrollView(
        child: Text(
          l10n.hostPlansConfirmText(
            formatCount(locale, plan.chatCoinsPerPackage),
            formatCount(locale, plan.chatMessageLimit),
            formatCount(locale, plan.audioCoinsPerMinute),
            formatCount(locale, plan.videoCoinsPerMinute),
            formatPlanDate(locale, date),
          ),
          style: TextStyle(color: AppColors.of(context).textMuted),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.commonActionCancel),
        ),
        GradientButton(
          compact: true,
          label: l10n.hostPlansConfirmSwitch(plan.name),
          onPressed: () => Navigator.pop(context, true),
        ),
      ],
    );
  }
}

class _WaitDialog extends StatelessWidget {
  const _WaitDialog({required this.nextChange, required this.onContact});

  final DateTime nextChange;
  final VoidCallback onContact;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return AlertDialog(
      title: Text(
        l10n.hostPlansWaitTitle(formatPlanDate(l10n.localeName, nextChange)),
      ),
      content: SingleChildScrollView(
        child: Text(
          l10n.hostPlansWaitText,
          style: TextStyle(color: AppColors.of(context).textMuted),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.commonActionClose),
        ),
        GradientButton(
          compact: true,
          label: l10n.hostPlansContactUs,
          onPressed: onContact,
        ),
      ],
    );
  }
}
