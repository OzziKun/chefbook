import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';

String _mimeTypeForFilename(String filename) {
  final lower = filename.toLowerCase();
  if (lower.endsWith('.chefcard') || lower.endsWith('.chefbook')) {
    return 'application/octet-stream';
  }
  return 'application/json';
}

Future<bool> saveBackupToDeviceOrShareImpl({
  required String filename,
  required String jsonContent,
  required String dialogTitle,
  required String shareText,
}) async {
  final bytes = Uint8List.fromList(utf8.encode(jsonContent));
  try {
    final savedUri = await FilePicker.saveFile(
      dialogTitle: dialogTitle,
      fileName: filename,
      bytes: bytes,
      mimeType: _mimeTypeForFilename(filename),
    );
    return savedUri != null;
  } catch (_) {
    // Fallback to SharePlus if saveFile is unsupported on a specific platform/OEM
    await exportJsonFileImpl(
      filename: filename,
      jsonContent: jsonContent,
      shareText: shareText,
    );
    return true;
  }
}

Future<void> exportJsonFileImpl({
  required String filename,
  required String jsonContent,
  required String shareText,
}) async {
  final bytes = Uint8List.fromList(utf8.encode(jsonContent));
  final mime = _mimeTypeForFilename(filename);

  // On Android/iOS, XFile.fromData ignores `name` and share_plus falls back to a random UUID .json file.
  // Writing a real temporary file preserves the exact `.chefcard` / `.chefbook` name and extension.
  final safeName = filename.replaceAll(RegExp(r'[/\\:*?"<>|]'), '_');
  final tempDir = await Directory.systemTemp.createTemp('chefbook_share_');
  final tempFile = File('${tempDir.path}/$safeName');
  await tempFile.writeAsBytes(bytes, flush: true);

  final xFile = XFile(
    tempFile.path,
    name: safeName,
    mimeType: mime,
  );
  await SharePlus.instance.share(
    ShareParams(
      files: [xFile],
      fileNameOverrides: [safeName],
      text: '$shareText ($safeName)',
      subject: safeName.endsWith('.chefcard') ? 'ChefBook Tech Card' : 'ChefBook Backup',
    ),
  );
}

Future<void> exportBinaryImageOrShareImpl({
  required String filename,
  required Uint8List pngBytes,
  String? shareText,
}) async {
  final safeName = filename.replaceAll(RegExp(r'[/\\:*?"<>|]'), '_');
  final finalName = safeName.toLowerCase().endsWith('.png')
      ? safeName
      : '$safeName.png';
  final tempDir = await Directory.systemTemp.createTemp('chefbook_card_');
  final tempFile = File('${tempDir.path}/$finalName');
  await tempFile.writeAsBytes(pngBytes, flush: true);

  final xFile = XFile(
    tempFile.path,
    name: finalName,
    mimeType: 'image/png',
  );
  await SharePlus.instance.share(
    ShareParams(
      files: [xFile],
      fileNameOverrides: [finalName],
      text: shareText,
      subject: 'ChefBook Recipe Card',
    ),
  );
}
