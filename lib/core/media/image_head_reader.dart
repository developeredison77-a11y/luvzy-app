import 'package:image_picker/image_picker.dart';

/// The first bytes of a picked photo, enough to tell its real format; empty
/// when the file cannot be read.
Future<List<int>> readImageHead(XFile file) async {
  try {
    final bytes = <int>[];
    await for (final chunk in file.openRead(0, 16)) {
      bytes.addAll(chunk);
      if (bytes.length >= 16) break;
    }
    return bytes;
  } catch (_) {
    return const [];
  }
}
