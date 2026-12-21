package cn.ciji.word_checkin

import android.os.Build
import android.os.Bundle
import android.speech.tts.TextToSpeech
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

class MainActivity : FlutterActivity(), TextToSpeech.OnInitListener {
    private val channelName = "cn.ciji.word_checkin/speech"
    private var tts: TextToSpeech? = null
    private var ttsReady = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableHighRefreshRate()
        tts = TextToSpeech(this, this)
    }

    /// Adapt to Variable Refresh Rate (LTPO 1-120Hz) and high-refresh Android displays.
    /// Requests the highest peak refresh mode while allowing the OS compositor to
    /// dynamically scale refresh rate down when static (saving battery & avoiding jank).
    private fun enableHighRefreshRate() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        try {
            val currentDisplay = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                display
            } else {
                @Suppress("DEPRECATION")
                windowManager.defaultDisplay
            } ?: return

            val currentMode = currentDisplay.mode
            val bestMode = currentDisplay.supportedModes
                .filter {
                    it.physicalWidth == currentMode.physicalWidth &&
                        it.physicalHeight == currentMode.physicalHeight
                }
                .maxByOrNull { it.refreshRate }

            if (bestMode != null) {
                val params = window.attributes
                // On Android 11+ (API 30+), setting preferredRefreshRate lets LTPO/VRR
                // ramp smoothly up to peak Hz during touch/scroll and drop when idle.
                params.preferredRefreshRate = bestMode.refreshRate
                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R &&
                    bestMode.modeId != currentMode.modeId
                ) {
                    params.preferredDisplayModeId = bestMode.modeId
                }
                window.attributes = params
            }
        } catch (_: Exception) {
            // Gracefully ignore on devices restricting display mode changes
        }
    }

    override fun onInit(status: Int) {
        if (status == TextToSpeech.SUCCESS) {
            val result = tts?.setLanguage(Locale.US)
            ttsReady = result != TextToSpeech.LANG_MISSING_DATA &&
                result != TextToSpeech.LANG_NOT_SUPPORTED
            tts?.setSpeechRate(0.92f)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "speak" -> {
                        val text = call.argument<String>("text") ?: ""
                        val rate = call.argument<Double>("rate")?.toFloat() ?: 0.92f
                        if (text.isNotEmpty() && ttsReady) {
                            tts?.setSpeechRate(rate)
                            tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "word_tts")
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    }
                    "stop" -> {
                        tts?.stop()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        tts?.stop()
        tts?.shutdown()
        super.onDestroy()
    }
}
