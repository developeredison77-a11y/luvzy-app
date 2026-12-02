import 'package:intl/intl.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';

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
