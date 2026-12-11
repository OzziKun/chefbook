import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';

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
      mimeType: 'application/json',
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
  final xFile = XFile.fromData(
    bytes,
    name: filename,
    mimeType: 'application/json',
  );
  await SharePlus.instance.share(
    ShareParams(
      files: [xFile],
      text: '$shareText ($filename)',
      subject: 'ChefBook Backup',
    ),
  );
}
