import 'package:intl/intl.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../domain/entities/host_plan.dart';

/// Paise as rupees in the page's language (₹2.40). Display only: the
/// server computes what a host earns.
String formatPaise(String localeName, int paise) {
  final decimals = paise % 100 == 0 ? 0 : 2;
  for (final locale in [
    localeName == 'en' ? 'en_IN' : localeName.replaceAll('-', '_'),
    'en_IN',
  ]) {
    try {
      return NumberFormat.currency(
        locale: locale,
        name: 'INR',
        symbol: '₹',
        decimalDigits: decimals,
      ).format(paise / 100);
    } on Object {
      continue;
    }
  }
  return '₹${paise / 100}';
}

/// A withdrawal threshold in whole rupees (₹20,000).
String formatRupeesThreshold(String localeName, int paise) =>
    formatPaise(localeName, paise);

/// The rule note: which plans are open to all and which unlock by total
/// completed withdrawals, with her total when known.
String hostPlanRuleNote(
  String localeName,
  List<HostPlan> plans,
  int? lifetimeWithdrawnMinor,
) {
  final locked =
      plans.where((plan) => plan.minimumLifetimeWithdrawalMinor > 0).toList()
        ..sort(
          (a, b) => a.minimumLifetimeWithdrawalMinor.compareTo(
            b.minimumLifetimeWithdrawalMinor,
          ),
        );
  final open = plans.where((plan) => plan.minimumLifetimeWithdrawalMinor == 0);
  final openName = open.isEmpty ? 'The first plan' : open.first.name;
  final steps = locked
      .map(
        (plan) =>
            '${plan.name} unlocks after ${formatRupeesThreshold(localeName, plan.minimumLifetimeWithdrawalMinor)}',
      )
      .join(' and ');
  final rule = locked.isEmpty
      ? 'Higher plans unlock as your total successful withdrawals grow.'
      : '$openName is open to everyone. $steps in total successful withdrawals.';
  if (lifetimeWithdrawnMinor == null) return rule;
  return '$rule You have withdrawn ${formatPaise(localeName, lifetimeWithdrawnMinor)} so far.';
}

/// A date and time in the page's language.
String formatPlanDate(String localeName, DateTime value) =>
    DateFormat.yMMMd(localeName).add_jm().format(value.toLocal());

String formatCount(String localeName, int value) {
  try {
    return NumberFormat.decimalPattern(
      localeName == 'en' ? 'en_IN' : localeName.replaceAll('-', '_'),
    ).format(value);
  } on Object {
    return '$value';
  }
}

/// The contact form for a plan-change request, prefilled like the
/// website's `ContactPrefill`: topic `host_plan`, a subject and a message
/// that name her current plan, the requested plan and her next change date.
String hostPlanContactLocation(
  AppText l10n, {
  String? currentPlan,
  String? requestedPlan,
  DateTime? nextChangeAt,
}) {
  String clean(String? name) =>
      String.fromCharCodes((name ?? '').trim().runes.take(60));
  final current = clean(currentPlan);
  final requested = clean(requestedPlan);
  final date = nextChangeAt == null
      ? ''
      : formatPlanDate(l10n.localeName, nextChangeAt);
  final currentName = current.isEmpty
      ? l10n.hostPlansContactCurrentFallback
      : current;
  final message = requested.isNotEmpty
      ? (date.isNotEmpty
            ? l10n.hostPlansContactMessageChangeDate(
                currentName,
                requested,
                date,
              )
            : l10n.hostPlansContactMessageChange(currentName, requested))
      : (date.isNotEmpty
            ? l10n.hostPlansContactMessageDate(date)
            : l10n.hostPlansContactMessage);
  return Uri(
    path: AppRoutes.newSupportRequest,
    queryParameters: {
      'topic': 'host_plan',
      'subject': l10n.hostPlansContactSubject,
      'message': message,
    },
  ).toString();
}
