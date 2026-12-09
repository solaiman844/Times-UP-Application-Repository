package com.example.math_world

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.speech.tts.TextToSpeech
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var speech: TextToSpeech? = null
    private var speechReady = false
    private var exportResult: MethodChannel.Result? = null
    private var exportContent: String? = null
    private var importResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        speech = TextToSpeech(this) { status -> speechReady = status == TextToSpeech.SUCCESS }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mathlab/device")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "speak" -> {
                        val language = call.argument<String>("language") ?: "en-US"
                        val text = call.argument<String>("text") ?: ""
                        val languages = if (language.startsWith("fil")) setOf("fil", "tl") else setOf("en")
                        val voice = if (speechReady) speech?.voices?.firstOrNull {
                            it.locale.language in languages && !it.isNetworkConnectionRequired &&
                                !(it.features?.contains(TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED) ?: false)
                        } else null
                        if (voice == null) {
                            result.success(false)
                        } else {
                            speech?.voice = voice
                            speech?.setSpeechRate(0.85f)
                            result.success(speech?.speak(text, TextToSpeech.QUEUE_FLUSH, Bundle(), "mathlab-prompt") == TextToSpeech.SUCCESS)
                        }
                    }
                    "stopVoice" -> { speech?.stop(); result.success(null) }
                    "exportCsv", "exportJson" -> {
                        if (exportResult != null) {
                            result.error("BUSY", "An export is already open.", null)
                        } else {
                            exportContent = call.argument<String>("content") ?: ""
                            exportResult = result
                            val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = if (call.method == "exportJson") "application/json" else "text/csv"
                                putExtra(Intent.EXTRA_TITLE, call.argument<String>("filename") ?: "mathlab.csv")
                            }
                            try { startActivityForResult(intent, 4101) }
                            catch (error: Exception) {
                                exportResult = null
                                exportContent = null
                                result.error("EXPORT", error.message, null)
                            }
                        }
                    }
                    "importJson" -> {
                        if (importResult != null) {
                            result.error("BUSY", "An import is already open.", null)
                        } else {
                            importResult = result
                            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "*/*"
                                putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("application/json", "text/plain", "application/octet-stream"))
                            }
                            try { startActivityForResult(intent, 4102) }
                            catch (error: Exception) {
                                importResult = null
                                result.error("IMPORT", error.message, null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Deprecated("Used for the document picker result")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == 4102) {
            val pending = importResult ?: return
            importResult = null
            val uri = data?.data
            if (resultCode != Activity.RESULT_OK || uri == null) { pending.success(null); return }
            try {
                val content = contentResolver.openInputStream(uri)?.use { stream ->
                    val output = java.io.ByteArrayOutputStream()
                    val buffer = ByteArray(8192)
                    while (true) {
                        val count = stream.read(buffer)
                        if (count == -1) break
                        if (output.size() + count > 4 * 1024 * 1024) throw IllegalArgumentException("Backup must be smaller than 4 MB.")
                        output.write(buffer, 0, count)
                    }
                    output.toString("UTF-8")
                } ?: throw IllegalStateException("Cannot open the selected file.")
                pending.success(content)
            } catch (error: Exception) { pending.error("IMPORT", error.message, null) }
            return
        }
        if (requestCode != 4101) return
        val pending = exportResult ?: return
        val content = exportContent ?: ""
        exportResult = null
        exportContent = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            pending.success(false)
            return
        }
        try {
            val stream = contentResolver.openOutputStream(uri, "wt")
                ?: throw IllegalStateException("Cannot open the selected file.")
            stream.bufferedWriter(Charsets.UTF_8).use { it.write(content) }
            pending.success(true)
        } catch (error: Exception) { pending.error("EXPORT", error.message, null) }
    }

    override fun onStop() { speech?.stop(); super.onStop() }
    override fun onDestroy() {
        speech?.stop()
        speech?.shutdown()
        exportResult?.error("CLOSED", "The activity closed.", null)
        exportResult = null
        importResult?.error("CLOSED", "The activity closed.", null)
        importResult = null
        super.onDestroy()
    }
}
