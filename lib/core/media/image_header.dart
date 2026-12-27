/// [name] with an extension that matches the image's real format, read from
/// its first bytes ([head], 16 are enough). Pickers may re-encode a photo
/// under its original name (a JPEG called `IMG.heic`), and the server and
/// upload type go by the extension. A name is kept when the format is not
/// recognised.
String withSniffedExtension(String name, List<int> head) {
  final extension = _sniff(head);
  if (extension == null) return name;
  final dot = name.lastIndexOf('.');
  final base = dot <= 0 ? name : name.substring(0, dot);
  return '$base.$extension';
}

/// HEIF major brands. `avif` is deliberately absent: it is not a HEIC photo.
const _heifBrands = [
  'heic',
  'heix',
  'hevc',
  'hevx',
  'heim',
  'heis',
  'mif1',
  'msf1',
];

String? _sniff(List<int> b) {
  bool at(int offset, String text) {
    if (b.length < offset + text.length) return false;
    for (var i = 0; i < text.length; i++) {
      if (b[offset + i] != text.codeUnitAt(i)) return false;
    }
    return true;
  }

  if (b.length >= 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) {
    return 'jpg';
  }
  if (b.length >= 4 && b[0] == 0x89 && at(1, 'PNG')) return 'png';
  if (at(0, 'GIF8')) return 'gif';
  if (at(0, 'RIFF') && at(8, 'WEBP')) return 'webp';
  if (at(4, 'ftyp') && (_heifBrands.any((brand) => at(8, brand)))) {
    return 'heic';
  }
  return null;
}
