/// A parsed `x.y.z` app version. Build suffixes (`1.2.3+4`, `1.2.3-beta`)
/// are ignored; missing parts count as 0 (`1.2` is `1.2.0`).
final class AppVersion implements Comparable<AppVersion> {
  const AppVersion._(this.major, this.minor, this.patch);

  final int major;
  final int minor;
  final int patch;

  static final _pattern = RegExp(r'^(\d+)(?:\.(\d+))?(?:\.(\d+))?$');

  /// The version in [raw], or null when it is missing or not numeric.
  static AppVersion? tryParse(String? raw) {
    if (raw == null) return null;
    final core = raw.trim().split(RegExp('[+-]')).first;
    final match = _pattern.firstMatch(core);
    if (match == null) return null;
    int part(int group) => int.tryParse(match.group(group) ?? '0') ?? 0;
    return AppVersion._(part(1), part(2), part(3));
  }

  @override
  int compareTo(AppVersion other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    return patch.compareTo(other.patch);
  }

  @override
  bool operator ==(Object other) =>
      other is AppVersion && compareTo(other) == 0;

  @override
  int get hashCode => Object.hash(major, minor, patch);

  @override
  String toString() => '$major.$minor.$patch';
}

/// Whether [installed] is older than [required]. False when either side is
/// missing or unreadable (never block on a version that cannot be compared).
bool isOlderVersion(String? installed, String? required) {
  final left = AppVersion.tryParse(installed);
  final right = AppVersion.tryParse(required);
  if (left == null || right == null) return false;
  return left.compareTo(right) < 0;
}
