import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/wallet/data/models/wallet_models.dart';

Map<String, Object?> _json([Map<String, Object?> extra = const {}]) => {
  'id': 1,
  'code': 'P1',
  'name': 'Pack 1',
  'coins': 100,
  'bonus_coins': 10,
  'total_coins': 110,
  'price_minor': 4900,
  'currency': 'INR',
  ...extra,
};

void main() {
  group('CoinPackageModel image_url', () {
    test('missing field is null', () {
      expect(CoinPackageModel.fromJson(_json()).imageUrl, isNull);
    });

    test('null, empty, blank and non-string values are null', () {
      for (final value in <Object?>[null, '', '   ', 5, true, <String>[]]) {
        expect(
          CoinPackageModel.fromJson(_json({'image_url': value})).imageUrl,
          isNull,
          reason: '$value',
        );
      }
    });

    test('keeps http and https URLs', () {
      const https = 'https://cdn.example.com/coins/p1.png?v=abc123';
      expect(
        CoinPackageModel.fromJson(_json({'image_url': https})).imageUrl,
        https,
      );
      expect(
        CoinPackageModel.fromJson(
          _json({'image_url': 'http://10.0.2.2/c.png'}),
        ).imageUrl,
        'http://10.0.2.2/c.png',
      );
    });

    test('rejects other schemes and hostless values', () {
      for (final value in [
        'javascript:alert(1)',
        'file:///sdcard/c.png',
        'ftp://cdn.example.com/c.png',
        'data:image/png;base64,AAAA',
        '/storage/coins/p1.png',
        'https://',
        'not a url',
      ]) {
        expect(
          CoinPackageModel.fromJson(_json({'image_url': value})).imageUrl,
          isNull,
          reason: value,
        );
      }
    });

    test('imageUrl takes part in equality', () {
      final a = CoinPackageModel.fromJson(
        _json({'image_url': 'https://cdn.example.com/a.png'}),
      );
      final b = CoinPackageModel.fromJson(
        _json({'image_url': 'https://cdn.example.com/b.png'}),
      );
      expect(a == b, isFalse);
    });
  });
}
