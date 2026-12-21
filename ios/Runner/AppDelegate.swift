import AVFoundation
import Flutter
import Speech
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var voiceBridge: ChefBookVoiceBridge?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ChefBookVoicePlugin") {
      voiceBridge = ChefBookVoiceBridge(messenger: registrar.messenger())
    }
  }
}

private final class ChefBookVoiceBridge: NSObject {
  private let channel: FlutterMethodChannel
  private let audioEngine = AVAudioEngine()
  private var speechRecognizer: SFSpeechRecognizer?
  private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
  private var recognitionTask: SFSpeechRecognitionTask?

  private var audioRecorder: AVAudioRecorder?
  private var recordingUrl: URL?
  private var recordingStartedAt: Date?
  private let speechSynthesizer = AVSpeechSynthesizer()

  init(messenger: FlutterBinaryMessenger) {
    self.channel = FlutterMethodChannel(name: "com.chefbook/voice", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getCapabilities":
      let locale = Locale(identifier: "en-US")
      let speechAvail = (SFSpeechRecognizer(locale: locale)?.isAvailable ?? false) ||
        (SFSpeechRecognizer()?.isAvailable ?? false)
      result([
        "speechAvailable": speechAvail,
        "audioRecordingAvailable": true
      ])
    case "requestPermission":
      requestPermissions(result: result)
    case "startSpeech":
      let args = call.arguments as? [String: Any]
      let localeId = (args?["localeId"] as? String) ?? "ru-RU"
      startSpeech(localeId: localeId, result: result)
    case "stopSpeech":
      stopSpeech(cancel: false)
      result(nil)
    case "cancelSpeech":
      stopSpeech(cancel: true)
      result(nil)
    case "startAudioRecording":
      startAudioRecording(result: result)
    case "stopAudioRecording":
      stopAudioRecording(result: result)
    case "cancelAudioRecording":
      cancelAudioRecording()
      result(nil)
    case "speak":
      let args = call.arguments as? [String: Any]
      let text = (args?["text"] as? String) ?? ""
      let localeId = (args?["localeId"] as? String) ?? "ru-RU"
      speak(text: text, localeId: localeId)
      result(nil)
    case "stopSpeaking":
      stopSpeaking()
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func speak(text: String, localeId: String) {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }
    stopSpeaking()
    let session = AVAudioSession.sharedInstance()
    try? session.setCategory(.playAndRecord, mode: .spokenAudio, options: [.defaultToSpeaker, .duckOthers])
    try? session.setActive(true)
    let utterance = AVSpeechUtterance(string: trimmed)
    utterance.voice = AVSpeechSynthesisVoice(language: localeId)
    utterance.rate = AVSpeechUtteranceDefaultSpeechRate
    speechSynthesizer.speak(utterance)
  }

  private func stopSpeaking() {
    if speechSynthesizer.isSpeaking {
      speechSynthesizer.stopSpeaking(at: .immediate)
    }
  }

  private func requestPermissions(result: @escaping FlutterResult) {
    AVAudioSession.sharedInstance().requestRecordPermission { micGranted in
      guard micGranted else {
        DispatchQueue.main.async { result(false) }
        return
      }
      SFSpeechRecognizer.requestAuthorization { authStatus in
        DispatchQueue.main.async {
          result(authStatus == .authorized)
        }
      }
    }
  }

  private func startSpeech(localeId: String, result: @escaping FlutterResult) {
    cancelAudioRecording()
    stopSpeech(cancel: true)

    let micStatus = AVAudioSession.sharedInstance().recordPermission
    guard micStatus == .granted else {
      result(FlutterError(code: "PERMISSION_DENIED", message: "Microphone permission required", details: nil))
      return
    }
    guard SFSpeechRecognizer.authorizationStatus() == .authorized else {
      result(FlutterError(code: "PERMISSION_DENIED", message: "Speech recognition permission required", details: nil))
      return
    }

    guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: localeId)) ?? SFSpeechRecognizer(),
          recognizer.isAvailable else {
      result(FlutterError(code: "UNAVAILABLE", message: "Speech recognizer unavailable", details: nil))
      return
    }
    speechRecognizer = recognizer

    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(.record, mode: .measurement, options: .duckOthers)
      try session.setActive(true, options: .notifyOthersOnDeactivation)

      let request = SFSpeechAudioBufferRecognitionRequest()
      request.shouldReportPartialResults = true
      recognitionRequest = request

      let inputNode = audioEngine.inputNode
      inputNode.removeTap(onBus: 0)
      let recordingFormat = inputNode.outputFormat(forBus: 0)
      inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
        request.append(buffer)
      }

      audioEngine.prepare()
      try audioEngine.start()

      recognitionTask = recognizer.recognitionTask(with: request) { [weak self] speechResult, error in
        guard let self = self else { return }
        if let speechResult = speechResult {
          let text = speechResult.bestTranscription.formattedString
          let isFinal = speechResult.isFinal
          DispatchQueue.main.async {
            self.channel.invokeMethod("onSpeechResult", arguments: [
              "text": text,
              "isFinal": isFinal
            ])
            if isFinal {
              self.stopSpeech(cancel: true)
            }
          }
        }
        if let error = error {
          DispatchQueue.main.async {
            self.channel.invokeMethod("onSpeechError", arguments: [
              "code": -1,
              "message": error.localizedDescription
            ])
            self.stopSpeech(cancel: true)
          }
        }
      }

      DispatchQueue.main.async {
        self.channel.invokeMethod("onListeningState", arguments: true)
      }
      result(nil)
    } catch {
      stopSpeech(cancel: true)
      result(FlutterError(code: "SPEECH_START_FAILED", message: error.localizedDescription, details: nil))
    }
  }

  private func stopSpeech(cancel: Bool) {
    if audioEngine.isRunning {
      audioEngine.stop()
    }
    audioEngine.inputNode.removeTap(onBus: 0)
    recognitionRequest?.endAudio()
    if cancel {
      recognitionTask?.cancel()
      recognitionTask = nil
      recognitionRequest = nil
      speechRecognizer = nil
      try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
      DispatchQueue.main.async { [weak self] in
        self?.channel.invokeMethod("onListeningState", arguments: false)
      }
    }
  }

  private func startAudioRecording(result: @escaping FlutterResult) {
    stopSpeech(cancel: true)
    cancelAudioRecording()

    guard AVAudioSession.sharedInstance().recordPermission == .granted else {
      result(FlutterError(code: "PERMISSION_DENIED", message: "Microphone permission required", details: nil))
      return
    }

    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth])
      try session.setActive(true)

      let tempUrl = FileManager.default.temporaryDirectory
        .appendingPathComponent("chefbook_voice_\(Int(Date().timeIntervalSince1970 * 1000)).m4a")
      let settings: [String: Any] = [
        AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
        AVSampleRateKey: 16000,
        AVNumberOfChannelsKey: 1,
        AVEncoderBitRateKey: 32000,
        AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue
      ]

      let recorder = try AVAudioRecorder(url: tempUrl, settings: settings)
      recorder.record(forDuration: 180)
      audioRecorder = recorder
      recordingUrl = tempUrl
      recordingStartedAt = Date()
      result(nil)
    } catch {
      cancelAudioRecording()
      result(FlutterError(code: "RECORDER_START_FAILED", message: error.localizedDescription, details: nil))
    }
  }

  private func stopAudioRecording(result: @escaping FlutterResult) {
    guard let recorder = audioRecorder, let url = recordingUrl else {
      result(nil)
      return
    }
    let startedAt = recordingStartedAt
    audioRecorder = nil
    recordingUrl = nil
    recordingStartedAt = nil

    recorder.stop()
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)

    defer {
      try? FileManager.default.removeItem(at: url)
    }

    guard let data = try? Data(contentsOf: url), !data.isEmpty else {
      result(nil)
      return
    }

    let durationMs = Int(max(0, (startedAt.map { Date().timeIntervalSince($0) } ?? 0) * 1000))
    result([
      "base64": data.base64EncodedString(),
      "mimeType": "audio/mp4",
      "durationMs": durationMs
    ])
  }

  private func cancelAudioRecording() {
    audioRecorder?.stop()
    audioRecorder = nil
    if let url = recordingUrl {
      try? FileManager.default.removeItem(at: url)
    }
    recordingUrl = nil
    recordingStartedAt = nil
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
  }
}
