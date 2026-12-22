package com.chefbook.chef_recipe_box

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaRecorder
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.util.Base64
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.Locale

class MainActivity : FlutterActivity() {
    companion object {
        private const val SHARE_CHANNEL_NAME = "com.chefbook/share_intent"
        private const val VOICE_CHANNEL_NAME = "com.chefbook/voice"
        private const val REQ_RECORD_AUDIO = 4102
        private const val MAX_FILE_BYTES = 12 * 1024 * 1024 // 12 MB
    }

    private var shareChannel: MethodChannel? = null
    private var voiceChannel: MethodChannel? = null
    private var pendingSharedText: String? = null
    private var pendingSharedFileContent: String? = null

    private var pendingPermissionResult: MethodChannel.Result? = null
    private var speechRecognizer: SpeechRecognizer? = null
    private var mediaRecorder: MediaRecorder? = null
    private var recordingFile: File? = null
    private var recordingStartedAtMs: Long = 0L

    private var tts: TextToSpeech? = null
    private var ttsReady: Boolean = false
    private var pendingTtsText: String? = null
    private var pendingTtsLocale: String = "ru-RU"
    private var currentTtsUtteranceId: String? = null
    private var ttsUtteranceSeq: Long = 0L

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleShareIntent(intent, deliverImmediately = false)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        shareChannel = MethodChannel(messenger, SHARE_CHANNEL_NAME).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInitialSharedText" -> {
                        val text = pendingSharedText
                        pendingSharedText = null
                        result.success(text)
                    }
                    "getInitialSharedFileContent" -> {
                        val content = pendingSharedFileContent
                        pendingSharedFileContent = null
                        result.success(content)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        voiceChannel = MethodChannel(messenger, VOICE_CHANNEL_NAME).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "getCapabilities" -> {
                        val speechOk = try {
                            SpeechRecognizer.isRecognitionAvailable(this)
                        } catch (_: Exception) {
                            false
                        }
                        result.success(
                            mapOf(
                                "speechAvailable" to speechOk,
                                "audioRecordingAvailable" to true
                            )
                        )
                    }
                    "requestPermission" -> handleRequestRecordPermission(result)
                    "startSpeech" -> {
                        val localeId = call.argument<String>("localeId") ?: "ru-RU"
                        startSpeechRecognition(localeId, result)
                    }
                    "stopSpeech" -> {
                        stopSpeechRecognition(cancel = false)
                        result.success(null)
                    }
                    "cancelSpeech" -> {
                        stopSpeechRecognition(cancel = true)
                        result.success(null)
                    }
                    "startAudioRecording" -> startAudioRecording(result)
                    "stopAudioRecording" -> stopAudioRecording(result)
                    "cancelAudioRecording" -> {
                        cancelAudioRecording()
                        result.success(null)
                    }
                    "speak" -> {
                        val text = call.argument<String>("text") ?: ""
                        val localeId = call.argument<String>("localeId") ?: "ru-RU"
                        speakText(text, localeId)
                        result.success(null)
                    }
                    "stopSpeaking" -> {
                        currentTtsUtteranceId = null
                        tts?.stop()
                        voiceChannel?.invokeMethod("onTtsState", false)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleShareIntent(intent, deliverImmediately = true)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_RECORD_AUDIO) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermissionResult?.success(granted)
            pendingPermissionResult = null
        }
    }

    override fun onDestroy() {
        stopSpeechRecognition(cancel = true)
        cancelAudioRecording()
        currentTtsUtteranceId = null
        tts?.stop()
        tts?.shutdown()
        tts = null
        ttsReady = false
        super.onDestroy()
    }

    private fun speakText(rawText: String, localeId: String) {
        val text = rawText.trim()
        if (text.isEmpty()) return
        val existing = tts
        if (existing == null) {
            pendingTtsText = text
            pendingTtsLocale = localeId
            tts = TextToSpeech(this) { status ->
                ttsReady = status == TextToSpeech.SUCCESS
                if (ttsReady) {
                    tts?.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                        override fun onStart(utteranceId: String?) {
                            if (utteranceId == currentTtsUtteranceId) {
                                runOnUiThread {
                                    voiceChannel?.invokeMethod("onTtsState", true)
                                }
                            }
                        }

                        override fun onDone(utteranceId: String?) {
                            if (utteranceId == currentTtsUtteranceId) {
                                currentTtsUtteranceId = null
                                runOnUiThread {
                                    voiceChannel?.invokeMethod("onTtsState", false)
                                }
                            }
                        }

                        @Deprecated("Deprecated in Java")
                        override fun onError(utteranceId: String?) {
                            if (utteranceId == currentTtsUtteranceId) {
                                currentTtsUtteranceId = null
                                runOnUiThread {
                                    voiceChannel?.invokeMethod("onTtsState", false)
                                }
                            }
                        }

                        override fun onError(utteranceId: String?, errorCode: Int) {
                            if (utteranceId == currentTtsUtteranceId) {
                                currentTtsUtteranceId = null
                                runOnUiThread {
                                    voiceChannel?.invokeMethod("onTtsState", false)
                                }
                            }
                        }
                    })
                    val pending = pendingTtsText
                    pendingTtsText = null
                    if (!pending.isNullOrEmpty()) {
                        runOnUiThread { speakText(pending, pendingTtsLocale) }
                    }
                }
            }
            return
        }
        if (!ttsReady) {
            pendingTtsText = text
            pendingTtsLocale = localeId
            return
        }
        try {
            existing.language = Locale.forLanguageTag(localeId)
        } catch (_: Exception) {}
        val utteranceId = "chefbook_tts_${++ttsUtteranceSeq}"
        currentTtsUtteranceId = utteranceId
        existing.speak(text, TextToSpeech.QUEUE_FLUSH, null, utteranceId)
    }

    // ==================== VOICE: PERMISSIONS, STT & AUDIO ====================

    private fun hasRecordPermission(): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            checkSelfPermission(Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED
    }

    private fun handleRequestRecordPermission(result: MethodChannel.Result) {
        if (hasRecordPermission()) {
            result.success(true)
            return
        }
        pendingPermissionResult?.success(false)
        pendingPermissionResult = result
        requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), REQ_RECORD_AUDIO)
    }

    private fun startSpeechRecognition(localeId: String, result: MethodChannel.Result) {
        if (!hasRecordPermission()) {
            result.error("PERMISSION_DENIED", "Microphone permission is required", null)
            return
        }
        if (!SpeechRecognizer.isRecognitionAvailable(this)) {
            result.error("UNAVAILABLE", "Speech recognition service is unavailable on this device", null)
            return
        }

        runOnUiThread {
            try {
                cancelAudioRecording()
                stopSpeechRecognition(cancel = true, notifyStopped = false)

                val recognizer = SpeechRecognizer.createSpeechRecognizer(this)
                speechRecognizer = recognizer
                recognizer.setRecognitionListener(object : RecognitionListener {
                    override fun onReadyForSpeech(params: Bundle?) {
                        voiceChannel?.invokeMethod("onListeningState", true)
                    }

                    override fun onBeginningOfSpeech() {}

                    override fun onRmsChanged(rmsdB: Float) {
                        voiceChannel?.invokeMethod("onRmsChanged", rmsdB.toDouble())
                    }

                    override fun onBufferReceived(buffer: ByteArray?) {}

                    override fun onEndOfSpeech() {}

                    override fun onError(error: Int) {
                        voiceChannel?.invokeMethod("onListeningState", false)
                        val msg = mapSpeechError(error)
                        voiceChannel?.invokeMethod(
                            "onSpeechError",
                            mapOf("code" to error, "message" to msg)
                        )
                        cleanupSpeechRecognizer()
                    }

                    override fun onResults(results: Bundle?) {
                        val matches =
                            results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                        val text = matches?.firstOrNull()?.trim() ?: ""
                        if (text.isNotEmpty()) {
                            voiceChannel?.invokeMethod(
                                "onSpeechResult",
                                mapOf("text" to text, "isFinal" to true)
                            )
                        }
                        voiceChannel?.invokeMethod("onListeningState", false)
                        cleanupSpeechRecognizer()
                    }

                    override fun onPartialResults(partialResults: Bundle?) {
                        val matches =
                            partialResults?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                        val text = matches?.firstOrNull()?.trim() ?: ""
                        if (text.isNotEmpty()) {
                            voiceChannel?.invokeMethod(
                                "onSpeechResult",
                                mapOf("text" to text, "isFinal" to false)
                            )
                        }
                    }

                    override fun onEvent(eventType: Int, params: Bundle?) {}
                })

                val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                    putExtra(
                        RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                        RecognizerIntent.LANGUAGE_MODEL_FREE_FORM
                    )
                    putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, packageName)
                    putExtra(RecognizerIntent.EXTRA_LANGUAGE, localeId)
                    putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, localeId)
                    putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                    putExtra(
                        RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS,
                        3500L
                    )
                    putExtra(
                        RecognizerIntent.EXTRA_SPEECH_INPUT_POSSIBLY_COMPLETE_SILENCE_LENGTH_MILLIS,
                        2500L
                    )
                }
                recognizer.startListening(intent)
                voiceChannel?.invokeMethod("onListeningState", true)
                result.success(null)
            } catch (e: Exception) {
                cleanupSpeechRecognizer()
                voiceChannel?.invokeMethod("onListeningState", false)
                result.error("SPEECH_START_FAILED", e.message ?: "Failed to start speech recognizer", null)
            }
        }
    }

    private fun stopSpeechRecognition(cancel: Boolean, notifyStopped: Boolean = true) {
        runOnUiThread {
            val recognizer = speechRecognizer
            if (recognizer != null) {
                try {
                    if (cancel) {
                        recognizer.cancel()
                    } else {
                        recognizer.stopListening()
                    }
                } catch (_: Exception) {
                }
                if (cancel) {
                    cleanupSpeechRecognizer()
                }
            }
            if (cancel && notifyStopped) {
                voiceChannel?.invokeMethod("onListeningState", false)
            }
        }
    }

    private fun cleanupSpeechRecognizer() {
        try {
            speechRecognizer?.destroy()
        } catch (_: Exception) {
        }
        speechRecognizer = null
    }

    private fun mapSpeechError(code: Int): String = when (code) {
        SpeechRecognizer.ERROR_AUDIO -> "Audio capture error"
        SpeechRecognizer.ERROR_CLIENT -> "Speech recognizer client error"
        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "Microphone permission required"
        SpeechRecognizer.ERROR_NETWORK,
        SpeechRecognizer.ERROR_NETWORK_TIMEOUT -> "Network error during speech recognition"
        SpeechRecognizer.ERROR_NO_MATCH -> "No speech recognized"
        SpeechRecognizer.ERROR_RECOGNIZER_BUSY -> "Speech recognizer is busy"
        SpeechRecognizer.ERROR_SERVER -> "Speech recognition server error"
        SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "No speech detected (timeout)"
        else -> "Speech recognition error ($code)"
    }

    private fun startAudioRecording(result: MethodChannel.Result) {
        if (!hasRecordPermission()) {
            result.error("PERMISSION_DENIED", "Microphone permission is required", null)
            return
        }
        try {
            stopSpeechRecognition(cancel = true)
            cancelAudioRecording()

            val file = File(cacheDir, "chefbook_voice_${System.currentTimeMillis()}.m4a")
            val recorder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                MediaRecorder(this)
            } else {
                @Suppress("DEPRECATION")
                MediaRecorder()
            }

            recorder.apply {
                setAudioSource(MediaRecorder.AudioSource.MIC)
                setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
                setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
                setAudioSamplingRate(16000)
                setAudioEncodingBitRate(32000)
                setAudioChannels(1)
                setMaxDuration(180_000)
                setOutputFile(file.absolutePath)
                prepare()
                start()
            }
            mediaRecorder = recorder
            recordingFile = file
            recordingStartedAtMs = System.currentTimeMillis()
            result.success(null)
        } catch (e: Exception) {
            cancelAudioRecording()
            result.error("RECORDER_START_FAILED", e.message ?: "Failed to start audio recording", null)
        }
    }

    private fun stopAudioRecording(result: MethodChannel.Result) {
        val recorder = mediaRecorder
        val file = recordingFile
        val startedAt = recordingStartedAtMs
        mediaRecorder = null
        recordingFile = null
        recordingStartedAtMs = 0L

        if (recorder == null || file == null) {
            result.success(null)
            return
        }

        try {
            try {
                recorder.stop()
            } catch (_: RuntimeException) {
                // Ultra-short recording where MediaRecorder captured no valid frames
            }
            try {
                recorder.release()
            } catch (_: Exception) {
            }

            val durationMs = (System.currentTimeMillis() - startedAt).coerceAtLeast(0L)
            Thread {
                val payload: Map<String, Any>? = try {
                    if (file.exists() && file.length() > 0L) {
                        val bytes = file.readBytes()
                        if (bytes.isNotEmpty()) {
                            mapOf(
                                "base64" to Base64.encodeToString(bytes, Base64.NO_WRAP),
                                "mimeType" to "audio/mp4",
                                "durationMs" to durationMs.toInt()
                            )
                        } else {
                            null
                        }
                    } else {
                        null
                    }
                } catch (_: Exception) {
                    null
                } finally {
                    try {
                        file.delete()
                    } catch (_: Exception) {
                    }
                }
                runOnUiThread {
                    result.success(payload)
                }
            }.start()
        } catch (e: Exception) {
            try {
                file.delete()
            } catch (_: Exception) {
            }
            result.error("RECORDER_STOP_FAILED", e.message ?: "Failed to finish audio recording", null)
        }
    }

    private fun cancelAudioRecording() {
        val recorder = mediaRecorder
        val file = recordingFile
        mediaRecorder = null
        recordingFile = null
        recordingStartedAtMs = 0L

        if (recorder != null) {
            try {
                recorder.stop()
            } catch (_: Exception) {
            }
            try {
                recorder.release()
            } catch (_: Exception) {
            }
        }
        try {
            file?.delete()
        } catch (_: Exception) {
        }
    }

    // ==================== SHARE INTENT & FILE OPEN ====================

    private fun handleShareIntent(intent: Intent?, deliverImmediately: Boolean) {
        if (intent == null) return

        // 1. Открытие файла (.chefcard / .chefbook / .json) по нажатию в Telegram / WhatsApp / Файлах
        if (Intent.ACTION_VIEW == intent.action) {
            val uri = intent.data
            if (uri != null) {
                val content = readUriText(uri)
                if (!content.isNullOrEmpty()) {
                    deliverFileContent(content, deliverImmediately)
                }
            }
            return
        }

        // 2. Системное «Поделиться → ChefBook»
        if (Intent.ACTION_SEND == intent.action) {
            val sharedText = intent.getStringExtra(Intent.EXTRA_TEXT)?.trim()?.ifEmpty { null }
                ?: intent.getStringExtra(Intent.EXTRA_SUBJECT)?.trim()?.ifEmpty { null }
            val streamUri: Uri? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
            } else {
                @Suppress("DEPRECATION")
                intent.getParcelableExtra(Intent.EXTRA_STREAM)
            }

            val containsUrl = sharedText != null &&
                Regex("https?://", RegexOption.IGNORE_CASE).containsMatchIn(sharedText)

            // Если браузер прикрепил картинку-превью в EXTRA_STREAM вместе со ссылкой, приоритет — ссылке
            if (sharedText != null && (streamUri == null || containsUrl)) {
                deliverText(sharedText, deliverImmediately)
                return
            }

            if (streamUri != null) {
                val content = readUriText(streamUri)
                if (!content.isNullOrEmpty()) {
                    deliverFileContent(content, deliverImmediately)
                    return
                }
            }

            if (sharedText != null) {
                deliverText(sharedText, deliverImmediately)
            }
        }
    }

    private fun deliverText(text: String, deliverImmediately: Boolean) {
        if (deliverImmediately && shareChannel != null) {
            shareChannel?.invokeMethod("onSharedText", text)
        } else {
            pendingSharedText = text
        }
    }

    private fun deliverFileContent(content: String, deliverImmediately: Boolean) {
        if (deliverImmediately && shareChannel != null) {
            shareChannel?.invokeMethod("onSharedFileContent", content)
        } else {
            pendingSharedFileContent = content
        }
    }

    private fun readUriText(uri: Uri): String? {
        return try {
            contentResolver.openInputStream(uri)?.use { input ->
                val out = ByteArrayOutputStream()
                val buffer = ByteArray(8192)
                var total = 0
                while (true) {
                    val read = input.read(buffer)
                    if (read <= 0) break
                    total += read
                    if (total > MAX_FILE_BYTES) return null
                    out.write(buffer, 0, read)
                }
                out.toString("UTF-8").trim()
            }
        } catch (_: Exception) {
            null
        }
    }
}
