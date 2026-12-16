import '../../../domain/entities/blocked_member.dart';

/// Layout-only content for the blocked list loading skeleton: the page draws
/// its real rows with these members and a `PageSkeleton` paints them as bones.
/// Nothing here is shown as content; it only gives the text the length real
/// text has. The photo is null, so no request is made.
abstract final class BlockedPlaceholders {
  // Full names, as members usually register: the title wraps to two lines at
  // phone width, so every row has the usual three lines.
  static const _names = [
    'Rohan Mehta',
    'Aman Verma',
    'Karan Malhotra',
    'Dev Kapoor',
  ];

  /// The blocked member at [index]: every third one is blocked in chat only.
  static BlockedMember member(int index) => BlockedMember(
    id: -(index + 1),
    name: _names[index % _names.length],
    age: 24 + index,
    scope: index % 3 == 2 ? BlockScope.chat : BlockScope.all,
  );
}
