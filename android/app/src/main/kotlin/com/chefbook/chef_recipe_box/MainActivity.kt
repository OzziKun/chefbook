package com.chefbook.chef_recipe_box

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL_NAME = "com.chefbook/share_intent"
        private const val MAX_FILE_BYTES = 12 * 1024 * 1024 // 12 MB
    }

    private var shareChannel: MethodChannel? = null
    private var pendingSharedText: String? = null
    private var pendingSharedFileContent: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleShareIntent(intent, deliverImmediately = false)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        shareChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL_NAME
        ).also { channel ->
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
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleShareIntent(intent, deliverImmediately = true)
    }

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
            val streamUri: Uri? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
            } else {
                @Suppress("DEPRECATION")
                intent.getParcelableExtra(Intent.EXTRA_STREAM)
            }
            if (streamUri != null) {
                val content = readUriText(streamUri)
                if (!content.isNullOrEmpty()) {
                    deliverFileContent(content, deliverImmediately)
                    return
                }
            }

            if (intent.type?.startsWith("text/") == true) {
                val sharedText = intent.getStringExtra(Intent.EXTRA_TEXT)?.trim()
                    ?: intent.getStringExtra(Intent.EXTRA_SUBJECT)?.trim()
                if (!sharedText.isNullOrEmpty()) {
                    if (deliverImmediately && shareChannel != null) {
                        shareChannel?.invokeMethod("onSharedText", sharedText)
                    } else {
                        pendingSharedText = sharedText
                    }
                }
            }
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
