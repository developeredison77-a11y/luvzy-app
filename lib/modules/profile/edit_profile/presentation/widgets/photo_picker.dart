import 'package:image_picker/image_picker.dart';

import '../../../domain/entities/profile_photo.dart';

/// Lets the member choose a photo; null when they backed out.
typedef PhotoPicker = Future<ProfilePhotoFile?> Function();

/// The device gallery (`image_picker`), scaled down before upload.
Future<ProfilePhotoFile?> pickPhotoFromGallery() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 2048,
    maxHeight: 2048,
    imageQuality: 88,
  );
  if (file == null) return null;
  return ProfilePhotoFile(
    path: file.path,
    filename: file.name,
    length: await file.length(),
  );
}
