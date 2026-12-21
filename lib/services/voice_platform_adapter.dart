/// Platform-independent contract and data models for dual-mode voice input
/// (`deviceFree` live STT vs `aiPro` audio capture + AI structuring).
class VoiceCapabilities {
  final bool speechAvailable;
  final bool audioRecordingAvailable;

  const VoiceCapabilities({
    required this.speechAvailable,
    required this.audioRecordingAvailable,
  });

  bool get anyAvailable => speechAvailable || audioRecordingAvailable;
}

class VoiceTranscriptEvent {
  final String text;
  final bool isFinal;
  final double? soundLevel;

  const VoiceTranscriptEvent({
    required this.text,
    required this.isFinal,
    this.soundLevel,
  });
}

class VoiceRecordedAudio {
  final String base64Data;
  final String mimeType;
  final int durationMs;

  const VoiceRecordedAudio({
    required this.base64Data,
    required this.mimeType,
    required this.durationMs,
  });
}

abstract class VoicePlatformAdapter {
  Stream<VoiceTranscriptEvent> get transcriptStream;
  Stream<String> get errorStream;
  Stream<bool> get listeningStateStream;
  Stream<bool> get speakingStateStream;

  Future<VoiceCapabilities> getCapabilities();
  Future<bool> requestPermission();

  Future<void> startSpeech({required String localeId});
  Future<void> stopSpeech();
  Future<void> cancelSpeech();

  Future<void> startAudioRecording();
  Future<VoiceRecordedAudio?> stopAudioRecording();
  Future<void> cancelAudioRecording();

  Future<void> speak(String text, {required String localeId});
  Future<void> stopSpeaking();

  Future<void> dispose();
}
