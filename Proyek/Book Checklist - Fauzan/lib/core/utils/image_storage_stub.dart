import 'dart:convert';
import 'dart:typed_data';

Future<String> persistCover(
  Uint8List bytes,
  String filename, {
  String mimeType = 'image/jpeg',
}) async => 'data:$mimeType;base64,${base64Encode(bytes)}';

/// The bytes of a cover saved by an older version (a `data:` URI), or null.
Future<Uint8List?> readLegacyCover(String source) async =>
    decodeDataUri(source);

/// Decodes a base64 `data:` URI, or returns null.
Uint8List? decodeDataUri(String source) {
  if (!source.startsWith('data:')) return null;
  final separator = source.indexOf(',');
  if (separator < 0) return null;
  try {
    return base64Decode(source.substring(separator + 1));
  } on FormatException {
    return null;
  }
}
