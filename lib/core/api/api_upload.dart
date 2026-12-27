import 'dart:io';

/// One file part of a multipart request.
class ApiUpload {
  const ApiUpload({
    required this.field,
    required this.filename,
    required this.contentType,
    required this.length,
    required this.open,
  });

  /// In-memory upload (tests and small payloads).
  factory ApiUpload.bytes({
    required String field,
    required String filename,
    required String contentType,
    required List<int> bytes,
  }) => ApiUpload(
    field: field,
    filename: filename,
    contentType: contentType,
    length: bytes.length,
    open: () => Stream<List<int>>.value(bytes),
  );

  /// Streams a file from disk with its length, so large videos are never
  /// held in memory.
  static Future<ApiUpload> file({
    required String field,
    required String path,
    String? filename,
  }) async {
    final file = File(path);
    final name = filename ?? path.split(Platform.pathSeparator).last;
    return ApiUpload(
      field: field,
      filename: name,
      contentType: mimeTypeFor(name),
      length: await file.length(),
      open: file.openRead,
    );
  }

  final String field;
  final String filename;
  final String contentType;
  final int length;

  /// Opens the bytes. May be called once per send.
  final Stream<List<int>> Function() open;

  /// [filename] without quotes or line breaks, safe for a
  /// `Content-Disposition` header.
  String get safeFilename =>
      filename.replaceAll('"', '').replaceAll(RegExp(r'[\r\n]'), ' ');

  static String mimeTypeFor(String filename) {
    final dot = filename.lastIndexOf('.');
    final extension = dot < 0 ? '' : filename.substring(dot + 1).toLowerCase();
    return switch (extension) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      'heic' => 'image/heic',
      'heif' => 'image/heif',
      'mp4' => 'video/mp4',
      'webm' => 'video/webm',
      'mov' => 'video/quicktime',
      _ => 'application/octet-stream',
    };
  }
}
