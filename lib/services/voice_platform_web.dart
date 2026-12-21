import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'voice_platform_adapter.dart';

VoicePlatformAdapter createVoicePlatformAdapterImpl() =>
    _WebVoicePlatformAdapter();

class _WebVoicePlatformAdapter implements VoicePlatformAdapter {
  final _transcriptCtrl = StreamController<VoiceTranscriptEvent>.broadcast();
  final _errorCtrl = StreamController<String>.broadcast();
  final _listeningCtrl = StreamController<bool>.broadcast();

  bool _disposed = false;
  JSObject? _recognition;
  web.MediaStream? _mediaStream;
  web.MediaRecorder? _mediaRecorder;
  final List<web.Blob> _audioChunks = [];
  Completer<void>? _stopCompleter;
  DateTime? _recordingStartedAt;
  String _recordingMimeType = 'audio/webm';

  @override
  Stream<VoiceTranscriptEvent> get transcriptStream => _transcriptCtrl.stream;

  @override
  Stream<String> get errorStream => _errorCtrl.stream;

  @override
  Stream<bool> get listeningStateStream => _listeningCtrl.stream;

  JSFunction? _speechRecognitionConstructor() {
    try {
      final w = web.window as JSObject;
      for (final name in const ['SpeechRecognition', 'webkitSpeechRecognition']) {
        if (w.hasProperty(name.toJS).toDart) {
          final prop = w.getProperty(name.toJS);
          if (prop != null && !prop.isUndefinedOrNull && prop.typeofEquals('function')) {
            return prop as JSFunction;
          }
        }
      }
    } catch (_) {}
    return null;
  }

  bool _hasMediaRecorderSupport() {
    try {
      final nav = web.window.navigator as JSObject;
      final w = web.window as JSObject;
      return nav.hasProperty('mediaDevices'.toJS).toDart &&
          w.hasProperty('MediaRecorder'.toJS).toDart;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<VoiceCapabilities> getCapabilities() async {
    return VoiceCapabilities(
      speechAvailable: _speechRecognitionConstructor() != null,
      audioRecordingAvailable: _hasMediaRecorderSupport(),
    );
  }

  @override
  Future<bool> requestPermission() async {
    if (!_hasMediaRecorderSupport()) {
      return _speechRecognitionConstructor() != null;
    }
    web.MediaStream? stream;
    try {
      stream = await web.window.navigator.mediaDevices
          .getUserMedia(web.MediaStreamConstraints(audio: true.toJS))
          .toDart;
      return true;
    } catch (e) {
      if (!_disposed) {
        _errorCtrl.add('$e');
      }
      return false;
    } finally {
      _stopMediaStream(stream);
    }
  }

  @override
  Future<void> startSpeech({required String localeId}) async {
    await cancelSpeech();
    await cancelAudioRecording();

    final ctor = _speechRecognitionConstructor();
    if (ctor == null) {
      if (!_disposed) {
        _listeningCtrl.add(false);
        _errorCtrl.add('SpeechRecognition API is not supported in this browser.');
      }
      return;
    }

    try {
      final rec = ctor.callAsConstructor<JSObject>();
      rec.setProperty('lang'.toJS, localeId.toJS);
      rec.setProperty('interimResults'.toJS, true.toJS);
      rec.setProperty('continuous'.toJS, true.toJS);
      rec.setProperty('maxAlternatives'.toJS, 1.toJS);

      rec.setProperty(
        'onresult'.toJS,
        ((JSObject event) {
          if (_disposed) return;
          final parsed = _extractRecognitionTranscript(event);
          if (parsed != null) {
            _transcriptCtrl.add(parsed);
          }
        }).toJS,
      );

      rec.setProperty(
        'onerror'.toJS,
        ((JSObject event) {
          if (_disposed) return;
          final errCode =
              event.getProperty('error'.toJS)?.dartify()?.toString() ?? 'error';
          if (errCode != 'aborted') {
            _errorCtrl.add(errCode);
          }
          _listeningCtrl.add(false);
        }).toJS,
      );

      rec.setProperty(
        'onend'.toJS,
        (() {
          _recognition = null;
          if (!_disposed) {
            _listeningCtrl.add(false);
          }
        }).toJS,
      );

      _recognition = rec;
      rec.callMethod('start'.toJS);
      if (!_disposed) {
        _listeningCtrl.add(true);
      }
    } catch (e) {
      _recognition = null;
      if (!_disposed) {
        _listeningCtrl.add(false);
        _errorCtrl.add('$e');
      }
    }
  }

  VoiceTranscriptEvent? _extractRecognitionTranscript(JSObject event) {
    try {
      final resultsObj = event.getProperty('results'.toJS);
      if (resultsObj == null || resultsObj.isUndefinedOrNull) return null;
      final results = resultsObj as JSObject;
      final len =
          (results.getProperty('length'.toJS)?.dartify() as num?)?.toInt() ?? 0;
      if (len <= 0) return null;

      final parts = <String>[];
      var allFinal = true;
      for (var i = 0; i < len; i++) {
        final itemAny = results.getProperty(i.toString().toJS);
        if (itemAny == null || itemAny.isUndefinedOrNull) continue;
        final item = itemAny as JSObject;
        final isFinal = item.getProperty('isFinal'.toJS)?.dartify() == true;
        if (!isFinal) allFinal = false;

        final altAny = item.getProperty('0'.toJS);
        if (altAny == null || altAny.isUndefinedOrNull) continue;
        final alt = altAny as JSObject;
        final transcript =
            alt.getProperty('transcript'.toJS)?.dartify()?.toString().trim() ??
                '';
        if (transcript.isNotEmpty) {
          parts.add(transcript);
        }
      }
      final combined = parts.join(' ').trim();
      if (combined.isEmpty) return null;
      return VoiceTranscriptEvent(text: combined, isFinal: allFinal);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> stopSpeech() async {
    final rec = _recognition;
    if (rec != null) {
      try {
        rec.callMethod('stop'.toJS);
      } catch (_) {}
      _recognition = null;
    }
    if (!_disposed) {
      _listeningCtrl.add(false);
    }
  }

  @override
  Future<void> cancelSpeech() async {
    final rec = _recognition;
    if (rec != null) {
      try {
        rec.callMethod('abort'.toJS);
      } catch (_) {}
      _recognition = null;
    }
    if (!_disposed) {
      _listeningCtrl.add(false);
    }
  }

  String? _pickPreferredAudioMimeType() {
    const candidates = [
      'audio/webm;codecs=opus',
      'audio/webm',
      'audio/mp4',
      'audio/ogg;codecs=opus',
    ];
    for (final mime in candidates) {
      try {
        if (web.MediaRecorder.isTypeSupported(mime)) {
          return mime;
        }
      } catch (_) {}
    }
    return null;
  }

  @override
  Future<void> startAudioRecording() async {
    await cancelSpeech();
    await cancelAudioRecording();

    if (!_hasMediaRecorderSupport()) {
      if (!_disposed) {
        _listeningCtrl.add(false);
        _errorCtrl.add('MediaRecorder API is not supported in this browser.');
      }
      return;
    }

    try {
      final stream = await web.window.navigator.mediaDevices
          .getUserMedia(web.MediaStreamConstraints(audio: true.toJS))
          .toDart;
      _mediaStream = stream;
      _audioChunks.clear();

      final preferred = _pickPreferredAudioMimeType();
      final recorder = preferred != null
          ? web.MediaRecorder(
              stream,
              web.MediaRecorderOptions(mimeType: preferred),
            )
          : web.MediaRecorder(stream);

      _mediaRecorder = recorder;
      final reportedMime = recorder.mimeType.trim();
      _recordingMimeType = (reportedMime.isNotEmpty
              ? reportedMime
              : (preferred ?? 'audio/webm'))
          .split(';')
          .first
          .trim();

      final stopCompleter = Completer<void>();
      _stopCompleter = stopCompleter;

      recorder.ondataavailable = ((web.BlobEvent event) {
        final chunk = event.data;
        if (chunk.size > 0) {
          _audioChunks.add(chunk);
        }
      }).toJS;

      recorder.onstop = (() {
        if (!stopCompleter.isCompleted) {
          stopCompleter.complete();
        }
      }).toJS;

      recorder.onerror = (() {
        if (!stopCompleter.isCompleted) {
          stopCompleter.complete();
        }
        if (!_disposed) {
          _errorCtrl.add('Audio recording error');
          _listeningCtrl.add(false);
        }
      }).toJS;

      _recordingStartedAt = DateTime.now();
      recorder.start(250);
      if (!_disposed) {
        _listeningCtrl.add(true);
      }
    } catch (e) {
      _stopMediaStream(_mediaStream);
      _mediaStream = null;
      _mediaRecorder = null;
      if (!_disposed) {
        _listeningCtrl.add(false);
        _errorCtrl.add('$e');
      }
    }
  }

  @override
  Future<VoiceRecordedAudio?> stopAudioRecording() async {
    final recorder = _mediaRecorder;
    final stream = _mediaStream;
    final stopCompleter = _stopCompleter;
    final startedAt = _recordingStartedAt;

    _mediaRecorder = null;
    _mediaStream = null;
    _stopCompleter = null;
    _recordingStartedAt = null;

    if (!_disposed) {
      _listeningCtrl.add(false);
    }

    if (recorder == null) {
      _stopMediaStream(stream);
      return null;
    }

    try {
      if (recorder.state != 'inactive') {
        recorder.stop();
        if (stopCompleter != null && !stopCompleter.isCompleted) {
          await stopCompleter.future.timeout(
            const Duration(seconds: 3),
            onTimeout: () {},
          );
        }
      }

      if (_audioChunks.isEmpty) {
        return null;
      }

      final blobParts = <JSAny>[
        for (final c in _audioChunks) c as JSAny,
      ].toJS;
      final merged = web.Blob(
        blobParts,
        web.BlobPropertyBag(type: _recordingMimeType),
      );
      final arrayBuffer = await merged.arrayBuffer().toDart;
      final bytes = arrayBuffer.toDart.asUint8List();
      if (bytes.isEmpty) return null;

      final durationMs = startedAt != null
          ? DateTime.now().difference(startedAt).inMilliseconds
          : 0;

      return VoiceRecordedAudio(
        base64Data: base64Encode(bytes),
        mimeType: _recordingMimeType,
        durationMs: durationMs < 0 ? 0 : durationMs,
      );
    } catch (e) {
      if (!_disposed) {
        _errorCtrl.add('$e');
      }
      return null;
    } finally {
      _audioChunks.clear();
      _stopMediaStream(stream);
    }
  }

  @override
  Future<void> cancelAudioRecording() async {
    final recorder = _mediaRecorder;
    final stream = _mediaStream;
    final stopCompleter = _stopCompleter;

    _mediaRecorder = null;
    _mediaStream = null;
    _stopCompleter = null;
    _recordingStartedAt = null;

    if (stopCompleter != null && !stopCompleter.isCompleted) {
      stopCompleter.complete();
    }
    if (recorder != null && recorder.state != 'inactive') {
      try {
        recorder.stop();
      } catch (_) {}
    }
    _audioChunks.clear();
    _stopMediaStream(stream);
    if (!_disposed) {
      _listeningCtrl.add(false);
    }
  }

  void _stopMediaStream(web.MediaStream? stream) {
    if (stream == null) return;
    try {
      for (final track in stream.getTracks().toDart) {
        track.stop();
      }
    } catch (_) {}
  }

  @override
  Stream<bool> get speakingStateStream => const Stream.empty();

  @override
  Future<void> speak(String text, {required String localeId}) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _disposed) return;
    try {
      final w = web.window as JSObject;
      if (!w.hasProperty('speechSynthesis'.toJS).toDart) return;
      final synth = w.getProperty('speechSynthesis'.toJS);
      if (synth == null || synth.isUndefinedOrNull) return;
      final synthObj = synth as JSObject;
      synthObj.callMethod('cancel'.toJS);

      final ctor = w.getProperty('SpeechSynthesisUtterance'.toJS);
      if (ctor == null || ctor.isUndefinedOrNull) return;
      final utterance =
          (ctor as JSFunction).callAsConstructor<JSObject>(trimmed.toJS);
      utterance.setProperty('lang'.toJS, localeId.toJS);
      utterance.setProperty('rate'.toJS, 1.0.toJS);
      synthObj.callMethod('speak'.toJS, utterance);
    } catch (_) {
      // Ignore browser speechSynthesis errors.
    }
  }

  @override
  Future<void> stopSpeaking() async {
    try {
      final w = web.window as JSObject;
      if (!w.hasProperty('speechSynthesis'.toJS).toDart) return;
      final synth = w.getProperty('speechSynthesis'.toJS);
      if (synth == null || synth.isUndefinedOrNull) return;
      (synth as JSObject).callMethod('cancel'.toJS);
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await stopSpeaking();
    await cancelSpeech();
    await cancelAudioRecording();
    await _transcriptCtrl.close();
    await _errorCtrl.close();
    await _listeningCtrl.close();
  }
}
