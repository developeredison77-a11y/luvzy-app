import '../../../domain/entities/host_plan.dart';

/// Layout-only content for the host plans loading skeleton: the page draws its
/// real cards with these plans and a `PageSkeleton` paints them as bones.
/// Nothing here is ever shown as content; it gives text the length real text
/// has (plan names, coin rates, rupee earnings).
abstract final class HostPlansPlaceholders {
  static const plans = [
    HostPlan(
      id: -1,
      name: 'Basic',
      slug: 'basic',
      description: 'Our starter plan for new hosts.',
      isDefault: true,
      chatMessageLimit: 20,
      chatCoinsPerPackage: 50,
      audioCoinsPerMinute: 10,
      videoCoinsPerMinute: 20,
      commissionPercentage: '50.00',
      earnings: HostPlanEarnings(
        chatPackage: 2500,
        audioMinute: 500,
        videoMinute: 1000,
      ),
    ),
    HostPlan(
      id: -2,
      name: 'Silver',
      slug: 'silver',
      description: 'A higher share on every call.',
      chatMessageLimit: 20,
      chatCoinsPerPackage: 60,
      audioCoinsPerMinute: 12,
      videoCoinsPerMinute: 24,
      commissionPercentage: '60.00',
      minimumLifetimeWithdrawalMinor: 2000000,
      earnings: HostPlanEarnings(
        chatPackage: 3600,
        audioMinute: 720,
        videoMinute: 1440,
      ),
    ),
    HostPlan(
      id: -3,
      name: 'Gold',
      slug: 'gold',
      description: 'The best share for active hosts.',
      chatMessageLimit: 20,
      chatCoinsPerPackage: 80,
      audioCoinsPerMinute: 16,
      videoCoinsPerMinute: 32,
      commissionPercentage: '70.00',
      minimumLifetimeWithdrawalMinor: 5000000,
      eligible: false,
      earnings: HostPlanEarnings(
        chatPackage: 5600,
        audioMinute: 1120,
        videoMinute: 2240,
      ),
    ),
  ];

  /// The host is on the middle plan and may change it now.
  static final current = CurrentHostPlan(
    plan: plans[1],
    selectedAt: DateTime(2026, 11, 20),
    changeIntervalDays: 30,
    lifetimeWithdrawnMinor: 2500000,
  );
}
