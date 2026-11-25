import 'dart:convert';
import 'dart:typed_data';

import '../../data/cover_storage.dart';

/// A cover the user picked, checked but not uploaded yet.
class PickedCover {
  const PickedCover(this.bytes, this.mimeType);

  final Uint8List bytes;
  final String mimeType;

  /// A local preview for the form (never saved to Firestore).
  String get previewUri => 'data:$mimeType;base64,${base64Encode(bytes)}';
}

/// Checks a picked image before it is kept for upload: the type comes from
/// the bytes (JPEG, PNG or WebP) and the size must fit [CoverRules.maxBytes].
/// Throws [CoverValidationException] with a user-facing message.
PickedCover checkPickedCover(Uint8List bytes) {
  final mimeType = detectImageMimeType(bytes);
  if (mimeType == null) {
    throw const CoverValidationException(
      'Only JPEG, PNG and WebP images are supported.',
    );
  }
  if (bytes.length > CoverRules.maxBytes) {
    throw const CoverValidationException(
      'The image is too large. Choose one under 2 MB.',
    );
  }
  return PickedCover(bytes, mimeType);
}

/// What to store in `image_path` when saving, or why the save must stop.
class CoverSaveResult {
  const CoverSaveResult.keep() : imagePath = null, error = null;
  const CoverSaveResult.replace(String this.imagePath) : error = null;
  const CoverSaveResult.failed(String this.error) : imagePath = null;

  /// The new `image_path`, or null to keep the form's current value.
  final String? imagePath;

  /// A user-facing reason the cover could not be uploaded; the save is
  /// cancelled so nothing is half-saved.
  final String? error;
}

/// Uploads a [pending] cover (Storage on), or migrates an old local cover
/// at [currentPath]. With Storage off ([covers] null) nothing changes.
///
/// A failed upload of a newly picked cover cancels the save. A failed
/// migration does not: the entry keeps its old cover value.
Future<CoverSaveResult> prepareCoverForSave(
  CoverStorage? covers, {
  Uint8List? pending,
  String? currentPath,
}) async {
  if (covers == null) return const CoverSaveResult.keep();
  if (pending != null) {
    try {
      return CoverSaveResult.replace(await covers.upload(pending));
    } on CoverValidationException catch (error) {
      return CoverSaveResult.failed(error.message);
    } catch (_) {
      return const CoverSaveResult.failed(
        'The cover could not be uploaded. Check your internet connection '
        'and try again.',
      );
    }
  }
  try {
    final migrated = await covers.migrateLegacy(currentPath);
    return migrated == null
        ? const CoverSaveResult.keep()
        : CoverSaveResult.replace(migrated);
  } catch (_) {
    return const CoverSaveResult.keep();
  }
}
