import 'package:equatable/equatable.dart';

/// What a plan pays the host per unit, in paise (the server's numbers).
class HostPlanEarnings extends Equatable {
  const HostPlanEarnings({
    required this.chatPackage,
    required this.audioMinute,
    required this.videoMinute,
  });

  final int chatPackage;
  final int audioMinute;
  final int videoMinute;

  @override
  List<Object?> get props => [chatPackage, audioMinute, videoMinute];
}

/// A host plan: what members pay (coins) and what the host earns. Every
/// number is the server's.
class HostPlan extends Equatable {
  const HostPlan({
    required this.id,
    required this.name,
    required this.slug,
    required this.chatMessageLimit,
    required this.chatCoinsPerPackage,
    required this.audioCoinsPerMinute,
    required this.videoCoinsPerMinute,
    this.description,
    this.isDefault = false,
    this.commissionPercentage,
    this.earnings,
    this.minimumLifetimeWithdrawalMinor = 0,
    this.eligible = true,
  });

  final int id;
  final String name;
  final String slug;
  final String? description;
  final bool isDefault;
  final int chatMessageLimit;
  final int chatCoinsPerPackage;
  final int audioCoinsPerMinute;
  final int videoCoinsPerMinute;

  /// The host's share, as the server's decimal string ("70.00").
  final String? commissionPercentage;
  final HostPlanEarnings? earnings;

  /// Total completed withdrawals (paise) she needs before she may use this
  /// plan. 0: open to everyone.
  final int minimumLifetimeWithdrawalMinor;

  /// Whether she has unlocked this plan (the server decides; an older API
  /// that does not send it counts as unlocked).
  final bool eligible;

  @override
  List<Object?> get props => [
    id,
    name,
    slug,
    description,
    isDefault,
    chatMessageLimit,
    chatCoinsPerPackage,
    audioCoinsPerMinute,
    videoCoinsPerMinute,
    commissionPercentage,
    earnings,
    minimumLifetimeWithdrawalMinor,
    eligible,
  ];
}

/// The host's own plan and when she may change it again.
class CurrentHostPlan extends Equatable {
  const CurrentHostPlan({
    required this.changeIntervalDays,
    this.plan,
    this.selectedAt,
    this.nextChangeAt,
    this.lifetimeWithdrawnMinor,
  });

  final HostPlan? plan;

  /// Her total completed withdrawals in paise; null when the server did not
  /// send it.
  final int? lifetimeWithdrawnMinor;

  /// Null: the default plan from sign-up (not her own choice).
  final DateTime? selectedAt;
  final int changeIntervalDays;

  /// Null: she can change now.
  final DateTime? nextChangeAt;

  /// Whether the wait is still running at [now] (the server enforces it;
  /// this only decides what the page offers).
  bool isLocked(DateTime now) {
    final next = nextChangeAt;
    return next != null && next.isAfter(now);
  }

  @override
  List<Object?> get props => [
    plan,
    selectedAt,
    changeIntervalDays,
    nextChangeAt,
    lifetimeWithdrawnMinor,
  ];
}
