import 'dart:async';

import 'voice_platform_adapter.dart';

VoicePlatformAdapter createVoicePlatformAdapterImpl() =>
    _StubVoicePlatformAdapter();

class _StubVoicePlatformAdapter implements VoicePlatformAdapter {
  final _transcriptCtrl = StreamController<VoiceTranscriptEvent>.broadcast();
  final _errorCtrl = StreamController<String>.broadcast();
  final _listeningCtrl = StreamController<bool>.broadcast();

  @override
  Stream<VoiceTranscriptEvent> get transcriptStream => _transcriptCtrl.stream;

  @override
  Stream<String> get errorStream => _errorCtrl.stream;

  @override
  Stream<bool> get listeningStateStream => _listeningCtrl.stream;

  @override
  Stream<bool> get speakingStateStream => const Stream.empty();

  @override
  Future<VoiceCapabilities> getCapabilities() async => const VoiceCapabilities(
        speechAvailable: false,
        audioRecordingAvailable: false,
      );

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<void> startSpeech({required String localeId}) async {
    _listeningCtrl.add(false);
  }

  @override
  Future<void> stopSpeech() async {
    _listeningCtrl.add(false);
  }

  @override
  Future<void> cancelSpeech() async {
    _listeningCtrl.add(false);
  }

  @override
  Future<void> startAudioRecording() async {}

  @override
  Future<VoiceRecordedAudio?> stopAudioRecording() async => null;

  @override
  Future<void> cancelAudioRecording() async {}

  @override
  Future<void> speak(String text, {required String localeId}) async {}

  @override
  Future<void> stopSpeaking() async {}

  @override
  Future<void> dispose() async {
    await _transcriptCtrl.close();
    await _errorCtrl.close();
    await _listeningCtrl.close();
  }
}
