import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

Future<String> persistCover(
  Uint8List bytes,
  String filename, {
  String mimeType = 'image/jpeg',
}) async {
  final directory = await getApplicationDocumentsDirectory();
  final covers = Directory(p.join(directory.path, 'covers'));
  await covers.create(recursive: true);
  final destination = File(p.join(covers.path, filename));
  await destination.writeAsBytes(bytes, flush: true);
  return destination.path;
}

/// The bytes of a cover saved by an older version: a file on this device or
/// a `data:` URI. Null when it is not readable here (for example a path from
/// another device).
Future<Uint8List?> readLegacyCover(String source) async {
  if (source.startsWith('data:')) {
    final separator = source.indexOf(',');
    if (separator < 0) return null;
    try {
      return base64Decode(source.substring(separator + 1));
    } on FormatException {
      return null;
    }
  }
  if (source.startsWith('http://') || source.startsWith('https://')) {
    return null;
  }
  final file = File(source);
  return await file.exists() ? file.readAsBytes() : null;
}
