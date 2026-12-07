package com.englishbuddy.app

import com.google.mlkit.common.model.DownloadConditions
import com.google.mlkit.common.model.RemoteModelManager
import com.google.mlkit.nl.translate.TranslateLanguage
import com.google.mlkit.nl.translate.TranslateRemoteModel
import com.google.mlkit.nl.translate.Translation
import com.google.mlkit.nl.translate.Translator
import com.google.mlkit.nl.translate.TranslatorOptions
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Marathi → English on-device translation with Google ML Kit, called from Dart over the
 * "englishbuddy/translate" channel. Everything is created lazily and every error is
 * reported back to Dart (never swallowed), so the app can explain what went wrong.
 */
class MainActivity : FlutterActivity() {
    private var translator: Translator? = null

    private fun marathiModel() = TranslateRemoteModel.Builder(TranslateLanguage.MARATHI).build()

    private fun client(): Translator =
        translator ?: Translation.getClient(
            TranslatorOptions.Builder()
                .setSourceLanguage(TranslateLanguage.MARATHI)
                .setTargetLanguage(TranslateLanguage.ENGLISH)
                .build(),
        ).also { translator = it }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "englishbuddy/translate").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "isReady" ->
                        RemoteModelManager.getInstance().isModelDownloaded(marathiModel())
                            .addOnSuccessListener { result.success(it == true) }
                            .addOnFailureListener { e -> result.error("check_failed", e.toString(), null) }

                    "download" ->
                        // No Wi-Fi requirement: many families use mobile data. The app asks first.
                        client().downloadModelIfNeeded(DownloadConditions.Builder().build())
                            .addOnSuccessListener { result.success(true) }
                            .addOnFailureListener { e -> result.error("download_failed", e.toString(), null) }

                    "translate" -> {
                        val text = call.argument<String>("text") ?: ""
                        client().translate(text)
                            .addOnSuccessListener { result.success(it) }
                            .addOnFailureListener { e -> result.error("translate_failed", e.toString(), null) }
                    }

                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("native_error", e.toString(), null)
            }
        }
    }

    override fun onDestroy() {
        translator?.close()
        translator = null
        super.onDestroy()
    }
}
