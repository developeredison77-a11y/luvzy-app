import '../../../../core/text/text.dart';

/// "Name, 26", or just the name when the age is unknown. A member without a
/// name is shown as a LUVZY member.
String memberTitle(AppText l10n, String name, int? age) {
  final shown = name.trim().isEmpty ? l10n.discoveryMemberFallbackName : name;
  return age == null ? shown : '$shown, $age';
}
