import '../../../../core/utils/json_read.dart';
import '../../domain/entities/host_plan.dart';

class HostPlanModel extends HostPlan {
  const HostPlanModel({
    required super.id,
    required super.name,
    required super.slug,
    required super.chatMessageLimit,
    required super.chatCoinsPerPackage,
    required super.audioCoinsPerMinute,
    required super.videoCoinsPerMinute,
    super.description,
    super.isDefault,
    super.commissionPercentage,
    super.earnings,
    super.minimumLifetimeWithdrawalMinor,
    super.eligible,
  });

  factory HostPlanModel.fromJson(Object? json) {
    final map = asMap(json);
    final earnings = map['earnings_paise'];
    return HostPlanModel(
      id: asInt(map['id']),
      name: asString(map['name']),
      slug: asString(map['slug']),
      description: asStringOrNull(map['description']),
      isDefault: asBool(map['is_default']),
      chatMessageLimit: asInt(map['chat_message_limit']),
      chatCoinsPerPackage: asInt(map['chat_coins_per_package']),
      audioCoinsPerMinute: asInt(map['audio_coins_per_minute']),
      videoCoinsPerMinute: asInt(map['video_coins_per_minute']),
      commissionPercentage: asStringOrNull(map['commission_percentage']),
      minimumLifetimeWithdrawalMinor: asInt(
        map['minimum_lifetime_withdrawal_minor'],
      ),
      eligible: map.containsKey('eligible') ? asBool(map['eligible']) : true,
      earnings: earnings is Map
          ? HostPlanEarnings(
              chatPackage: asInt(earnings['chat_package']),
              audioMinute: asInt(earnings['audio_minute']),
              videoMinute: asInt(earnings['video_minute']),
            )
          : null,
    );
  }
}

class CurrentHostPlanModel extends CurrentHostPlan {
  const CurrentHostPlanModel({
    required super.changeIntervalDays,
    super.plan,
    super.selectedAt,
    super.nextChangeAt,
    super.lifetimeWithdrawnMinor,
  });

  factory CurrentHostPlanModel.fromJson(Object? json) {
    final map = asMap(json);
    return CurrentHostPlanModel(
      plan: map['plan'] is Map ? HostPlanModel.fromJson(map['plan']) : null,
      selectedAt: asDate(map['selected_at']),
      changeIntervalDays: asInt(map['change_interval_days'], 7),
      nextChangeAt: asDate(map['next_change_at']),
      lifetimeWithdrawnMinor: map['lifetime_withdrawn_minor'] == null
          ? null
          : asInt(map['lifetime_withdrawn_minor']),
    );
  }
}
