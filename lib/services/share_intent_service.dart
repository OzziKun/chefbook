import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Сервис приёма системных «Поделиться → ChefBook» и открытия файлов `.chefcard`/`.chefbook`
/// (Android ACTION_SEND / ACTION_VIEW). Безопасный no-op на Web, iOS и в unit/widget-тестах.
class ShareIntentService {
  static const MethodChannel _channel = MethodChannel('com.chefbook/share_intent');

  final StreamController<String> _sharedTextController =
      StreamController<String>.broadcast();
  final StreamController<String> _sharedFileController =
      StreamController<String>.broadcast();
  bool _initialized = false;

  Stream<String> get sharedTextStream => _sharedTextController.stream;
  Stream<String> get sharedFileStream => _sharedFileController.stream;

  bool get _isAndroidNative =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  void initialize() {
    if (_initialized) return;
    _initialized = true;
    if (!_isAndroidNative) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onSharedText') {
        final raw = call.arguments?.toString().trim();
        if (raw != null && raw.isNotEmpty) {
          _sharedTextController.add(raw);
        }
      } else if (call.method == 'onSharedFileContent') {
        final raw = call.arguments?.toString().trim();
        if (raw != null && raw.isNotEmpty) {
          _sharedFileController.add(raw);
        }
      }
    });
  }

  Future<String?> getInitialSharedText() async {
    if (!_isAndroidNative) return null;
    try {
      final raw = await _channel.invokeMethod<String>('getInitialSharedText');
      final trimmed = raw?.trim();
      return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<String?> getInitialSharedFileContent() async {
    if (!_isAndroidNative) return null;
    try {
      final raw =
          await _channel.invokeMethod<String>('getInitialSharedFileContent');
      final trimmed = raw?.trim();
      return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Извлечь первую HTTP/HTTPS ссылку из произвольного расшаренного текста
  /// (например: «Крутой рецепт борща https://eda.ru/recepty/...»).
  static String? extractFirstUrl(String sharedText) {
    final match = RegExp(
      r'https?://[^\s<>"\x27\)\]]+',
      caseSensitive: false,
    ).firstMatch(sharedText);
    return match?.group(0);
  }

  void dispose() {
    if (_isAndroidNative && _initialized) {
      _channel.setMethodCallHandler(null);
    }
    _sharedTextController.close();
    _sharedFileController.close();
  }
}
