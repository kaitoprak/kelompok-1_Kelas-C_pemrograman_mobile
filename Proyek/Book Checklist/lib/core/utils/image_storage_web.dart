import 'dart:convert';
import 'dart:typed_data';

/// Maximum encoded data-URI length allowed in a Firestore document field,
/// leaving ample headroom below Firestore's 1 MiB document size limit.
const _maxWebCoverChars = 512 * 1024;

Future<String> persistCover(
  Uint8List bytes,
  String filename, {
  String mimeType = 'image/jpeg',
}) async {
  final encoded = 'data:$mimeType;base64,${base64Encode(bytes)}';
  if (encoded.length > _maxWebCoverChars) {
    throw StateError(
      'Image is too large for web storage. Choose a smaller photo or paste an image URL.',
    );
  }
  return encoded;
}
