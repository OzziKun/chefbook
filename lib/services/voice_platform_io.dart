import 'dart:async';

import 'package:flutter/services.dart';

import 'voice_platform_adapter.dart';

VoicePlatformAdapter createVoicePlatformAdapterImpl() =>
    _IoVoicePlatformAdapter();

class _IoVoicePlatformAdapter implements VoicePlatformAdapter {
  static const _channel = MethodChannel('com.chefbook/voice');

  final _transcriptCtrl = StreamController<VoiceTranscriptEvent>.broadcast();
  final _errorCtrl = StreamController<String>.broadcast();
  final _listeningCtrl = StreamController<bool>.broadcast();
  final _speakingCtrl = StreamController<bool>.broadcast();
  bool _disposed = false;
  bool _handlerRegistered = false;
  double? _lastRms;

  void _ensureHandlerRegistered() {
    if (_disposed || _handlerRegistered) return;
    _handlerRegistered = true;
    _channel.setMethodCallHandler(_handleNativeCall);
  }

  Future<dynamic> _handleNativeCall(MethodCall call) async {
    if (_disposed) return null;
    switch (call.method) {
      case 'onSpeechResult':
        final args = call.arguments;
        if (args is Map) {
          final text = args['text']?.toString() ?? '';
          final isFinal = args['isFinal'] == true;
          final level = (args['soundLevel'] as num?)?.toDouble() ?? _lastRms;
          _transcriptCtrl.add(
            VoiceTranscriptEvent(
              text: text,
              isFinal: isFinal,
              soundLevel: level,
            ),
          );
        }
        return null;
      case 'onSpeechError':
        final args = call.arguments;
        var message = 'Voice recognition error';
        if (args is Map) {
          message = args['message']?.toString() ?? message;
        } else if (args is String && args.trim().isNotEmpty) {
          message = args;
        }
        _errorCtrl.add(message);
        _listeningCtrl.add(false);
        return null;
      case 'onListeningState':
        _listeningCtrl.add(call.arguments == true);
        return null;
      case 'onTtsState':
        _speakingCtrl.add(call.arguments == true);
        return null;
      case 'onRmsChanged':
        if (call.arguments is num) {
          _lastRms = (call.arguments as num).toDouble();
        }
        return null;
      default:
        return null;
    }
  }

  @override
  Stream<VoiceTranscriptEvent> get transcriptStream => _transcriptCtrl.stream;

  @override
  Stream<String> get errorStream => _errorCtrl.stream;

  @override
  Stream<bool> get listeningStateStream => _listeningCtrl.stream;

  @override
  Stream<bool> get speakingStateStream => _speakingCtrl.stream;

  @override
  Future<VoiceCapabilities> getCapabilities() async {
    _ensureHandlerRegistered();
    try {
      final res = await _channel.invokeMethod<dynamic>('getCapabilities');
      if (res is Map) {
        return VoiceCapabilities(
          speechAvailable: res['speechAvailable'] == true,
          audioRecordingAvailable: res['audioRecordingAvailable'] == true,
        );
      }
    } on MissingPluginException {
      // Desktop / headless tests without native channel.
    } on PlatformException {
      // Ignore capability probe error.
    }
    return const VoiceCapabilities(
      speechAvailable: false,
      audioRecordingAvailable: false,
    );
  }

  @override
  Future<bool> requestPermission() async {
    _ensureHandlerRegistered();
    try {
      final granted = await _channel.invokeMethod<bool>('requestPermission');
      return granted == true;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (e) {
      if (!_disposed) {
        _errorCtrl.add(e.message ?? e.code);
      }
      return false;
    }
  }

  @override
  Future<void> startSpeech({required String localeId}) async {
    _ensureHandlerRegistered();
    try {
      await _channel.invokeMethod<void>('startSpeech', {'localeId': localeId});
    } on MissingPluginException {
      if (!_disposed) {
        _listeningCtrl.add(false);
        _errorCtrl.add('Speech recognition is unavailable on this platform.');
      }
    } on PlatformException catch (e) {
      if (!_disposed) {
        _listeningCtrl.add(false);
        _errorCtrl.add(e.message ?? e.code);
      }
    }
  }

  @override
  Future<void> stopSpeech() async {
    try {
      await _channel.invokeMethod<void>('stopSpeech');
    } on MissingPluginException {
      if (!_disposed) _listeningCtrl.add(false);
    } on PlatformException {
      if (!_disposed) _listeningCtrl.add(false);
    }
  }

  @override
  Future<void> cancelSpeech() async {
    try {
      await _channel.invokeMethod<void>('cancelSpeech');
    } on MissingPluginException {
      if (!_disposed) _listeningCtrl.add(false);
    } on PlatformException {
      if (!_disposed) _listeningCtrl.add(false);
    }
  }

  @override
  Future<void> startAudioRecording() async {
    _ensureHandlerRegistered();
    try {
      await _channel.invokeMethod<void>('startAudioRecording');
      if (!_disposed) _listeningCtrl.add(true);
    } on MissingPluginException {
      if (!_disposed) {
        _listeningCtrl.add(false);
        _errorCtrl.add('Audio recording is unavailable on this platform.');
      }
    } on PlatformException catch (e) {
      if (!_disposed) {
        _listeningCtrl.add(false);
        _errorCtrl.add(e.message ?? e.code);
      }
    }
  }

  @override
  Future<VoiceRecordedAudio?> stopAudioRecording() async {
    try {
      final res = await _channel.invokeMethod<dynamic>('stopAudioRecording');
      if (!_disposed) _listeningCtrl.add(false);
      if (res is Map) {
        final b64 = res['base64']?.toString() ?? '';
        if (b64.isEmpty) return null;
        final mime = res['mimeType']?.toString() ?? 'audio/mp4';
        final durationMs = (res['durationMs'] as num?)?.toInt() ?? 0;
        return VoiceRecordedAudio(
          base64Data: b64,
          mimeType: mime,
          durationMs: durationMs,
        );
      }
      return null;
    } on MissingPluginException {
      if (!_disposed) _listeningCtrl.add(false);
      return null;
    } on PlatformException catch (e) {
      if (!_disposed) {
        _listeningCtrl.add(false);
        _errorCtrl.add(e.message ?? e.code);
      }
      return null;
    }
  }

  @override
  Future<void> cancelAudioRecording() async {
    try {
      await _channel.invokeMethod<void>('cancelAudioRecording');
    } on MissingPluginException {
      // Ignore
    } on PlatformException {
      // Ignore
    } finally {
      if (!_disposed) _listeningCtrl.add(false);
    }
  }

  @override
  Future<void> speak(String text, {required String localeId}) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    _ensureHandlerRegistered();
    try {
      await _channel.invokeMethod<void>('speak', {
        'text': trimmed,
        'localeId': localeId,
      });
    } on MissingPluginException {
      // Ignore on unsupported desktop/tests.
    } on PlatformException {
      // Ignore transient TTS errors.
    }
  }

  @override
  Future<void> stopSpeaking() async {
    try {
      await _channel.invokeMethod<void>('stopSpeaking');
    } on MissingPluginException {
      // Ignore
    } on PlatformException {
      // Ignore
    }
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    if (_handlerRegistered) {
      _handlerRegistered = false;
      _channel.setMethodCallHandler(null);
    }
    await _transcriptCtrl.close();
    await _errorCtrl.close();
    await _listeningCtrl.close();
    await _speakingCtrl.close();
  }
}
