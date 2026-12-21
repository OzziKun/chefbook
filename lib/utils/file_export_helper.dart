import 'dart:typed_data';

import 'file_export_helper_stub.dart'
    if (dart.library.js_interop) 'file_export_helper_web.dart';

/// Кроссплатформенное сохранение JSON-бэкапа:
/// - Android / iOS: открывает нативный выбор папки FilePicker.saveFile (где доступен Google Диск / Файлы) с фолбэком на SharePlus
/// - Web: мгновенное скачивание JSON-файла через Blob
/// Возвращает true если сохранение/экспорт выполнен, false если пользователь отменил.
Future<bool> saveBackupToDeviceOrShare({
  required String filename,
  required String jsonContent,
  String dialogTitle = 'Сохранить бэкап ChefBook',
  String shareText = 'Резервная копия ChefBook',
}) {
  return saveBackupToDeviceOrShareImpl(
    filename: filename,
    jsonContent: jsonContent,
    dialogTitle: dialogTitle,
    shareText: shareText,
  );
}

/// Явная отправка JSON-бэкапа через Share sheet (Android/iOS) или скачивание на Web
Future<void> exportJsonFile({
  required String filename,
  required String jsonContent,
  String shareText = 'Резервная копия ChefBook',
}) {
  return exportJsonFileImpl(
    filename: filename,
    jsonContent: jsonContent,
    shareText: shareText,
  );
}

/// Кроссплатформенный экспорт / отправка готовой PNG-карточки (Stories / Пост)
Future<void> exportBinaryImageOrShare({
  required String filename,
  required Uint8List pngBytes,
  String? shareText,
}) {
  return exportBinaryImageOrShareImpl(
    filename: filename,
    pngBytes: pngBytes,
    shareText: shareText,
  );
}
