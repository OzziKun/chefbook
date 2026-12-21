import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

Future<bool> saveBackupToDeviceOrShareImpl({
  required String filename,
  required String jsonContent,
  required String dialogTitle,
  required String shareText,
}) async {
  await exportJsonFileImpl(
    filename: filename,
    jsonContent: jsonContent,
    shareText: shareText,
  );
  return true;
}

Future<void> exportJsonFileImpl({
  required String filename,
  required String jsonContent,
  required String shareText,
}) async {
  final bytes = utf8.encode(jsonContent);
  final blobParts = <JSAny>[bytes.toJS].toJS;
  final blob = web.Blob(
    blobParts,
    web.BlobPropertyBag(type: 'application/json;charset=utf-8'),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.document.createElement('a') as web.HTMLAnchorElement;
  anchor.href = url;
  anchor.download = filename;
  anchor.style.display = 'none';
  web.document.body?.appendChild(anchor);
  anchor.click();
  anchor.remove();
  web.URL.revokeObjectURL(url);
}

Future<void> exportBinaryImageOrShareImpl({
  required String filename,
  required Uint8List pngBytes,
  String? shareText,
}) async {
  final finalName = filename.toLowerCase().endsWith('.png')
      ? filename
      : '$filename.png';
  final blobParts = <JSAny>[pngBytes.toJS].toJS;
  final blob = web.Blob(
    blobParts,
    web.BlobPropertyBag(type: 'image/png'),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.document.createElement('a') as web.HTMLAnchorElement;
  anchor.href = url;
  anchor.download = finalName;
  anchor.style.display = 'none';
  web.document.body?.appendChild(anchor);
  anchor.click();
  anchor.remove();
  web.URL.revokeObjectURL(url);
}
