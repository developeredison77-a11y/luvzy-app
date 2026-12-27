import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/media/image_header.dart';

List<int> _bytes(String text) => [...text.codeUnits, ...List.filled(10, 0)];

void main() {
  test('detects the real format over a misleading name', () {
    expect(
      withSniffedExtension('scaled_IMG.heic', [0xFF, 0xD8, 0xFF, 0xE0, 0, 0]),
      'scaled_IMG.jpg',
    );
    expect(
      withSniffedExtension('a.jpg', [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A]),
      'a.png',
    );
    expect(withSniffedExtension('a.png', _bytes('GIF89a')), 'a.gif');
    expect(
      withSniffedExtension(
        'a.jpg',
        [...'RIFF'.codeUnits] + [0, 0, 0, 0] + 'WEBP'.codeUnits,
      ),
      'a.webp',
    );
    for (final brand in [
      'heic',
      'heix',
      'hevc',
      'hevx',
      'heim',
      'heis',
      'mif1',
      'msf1',
    ]) {
      expect(
        withSniffedExtension('a.jpg', [
          0,
          0,
          0,
          0x18,
          ...'ftyp'.codeUnits,
          ...brand.codeUnits,
          0,
          0,
        ]),
        'a.heic',
      );
    }
  });

  test('does not mistake other containers for an image', () {
    List<int> ftyp(String brand) => [
      0,
      0,
      0,
      0x18,
      ...'ftyp'.codeUnits,
      ...brand.codeUnits,
      0,
      0,
    ];
    List<int> riff(String kind) => [
      ...'RIFF'.codeUnits,
      0,
      0,
      0,
      0,
      ...kind.codeUnits,
    ];
    expect(withSniffedExtension('a.jpg', riff('AVI ')), 'a.jpg');
    expect(withSniffedExtension('a.jpg', riff('WAVE')), 'a.jpg');
    for (final brand in ['isom', 'mp42', 'avif']) {
      expect(withSniffedExtension('a.png', ftyp(brand)), 'a.png');
    }
    // Cut off between offsets 8 and 12: the brand is incomplete.
    expect(withSniffedExtension('a.png', ftyp('heic').sublist(0, 10)), 'a.png');
    expect(withSniffedExtension('a.png', riff('WEBP').sublist(0, 10)), 'a.png');
  });

  test('keeps the name when the format is unknown or the head is short', () {
    expect(withSniffedExtension('a.jpg', const []), 'a.jpg');
    expect(withSniffedExtension('a.txt', 'hello world'.codeUnits), 'a.txt');
    expect(withSniffedExtension('a.jpg', [0xFF, 0xD8]), 'a.jpg');
  });

  test('adds an extension to a bare name', () {
    expect(withSniffedExtension('photo', [0xFF, 0xD8, 0xFF, 0]), 'photo.jpg');
  });
}
