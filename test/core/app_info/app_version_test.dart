import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/app_info/app_version.dart';

void main() {
  group('AppVersion.tryParse', () {
    test('reads x.y.z, short forms and build suffixes', () {
      expect(AppVersion.tryParse('1.2.3').toString(), '1.2.3');
      expect(AppVersion.tryParse(' 1.2 ').toString(), '1.2.0');
      expect(AppVersion.tryParse('7').toString(), '7.0.0');
      expect(AppVersion.tryParse('1.2.3+45').toString(), '1.2.3');
      expect(AppVersion.tryParse('1.2.3-beta.1').toString(), '1.2.3');
    });

    test('missing or odd values are null', () {
      expect(AppVersion.tryParse(null), isNull);
      expect(AppVersion.tryParse(''), isNull);
      expect(AppVersion.tryParse('abc'), isNull);
      expect(AppVersion.tryParse('1.x.3'), isNull);
      expect(AppVersion.tryParse('1.2.3.4'), isNull);
    });
  });

  group('isOlderVersion', () {
    test('compares numerically, not as text', () {
      expect(isOlderVersion('1.0.9', '1.0.10'), isTrue);
      expect(isOlderVersion('1.0.10', '1.0.9'), isFalse);
      expect(isOlderVersion('1.9.0', '1.10.0'), isTrue);
      expect(isOlderVersion('2.0.0', '10.0.0'), isTrue);
    });

    test('equal versions are not older (also 1.2 vs 1.2.0)', () {
      expect(isOlderVersion('1.2.3', '1.2.3'), isFalse);
      expect(isOlderVersion('1.2', '1.2.0'), isFalse);
      expect(isOlderVersion('1.2.3+9', '1.2.3'), isFalse);
    });

    test('an unknown side never counts as older', () {
      expect(isOlderVersion(null, '1.0.0'), isFalse);
      expect(isOlderVersion('1.0.0', null), isFalse);
      expect(isOlderVersion('dev', '1.0.0'), isFalse);
      expect(isOlderVersion('1.0.0', 'latest'), isFalse);
    });
  });
}
