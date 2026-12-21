package cn.ciji.word_checkin

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.speech.tts.TextToSpeech
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale

class MainActivity : FlutterActivity(), TextToSpeech.OnInitListener {
    private val speechChannelName = "cn.ciji.word_checkin/speech"
    private val updaterChannelName = "cn.ciji.word_checkin/updater"
    private var tts: TextToSpeech? = null
    private var ttsReady = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableHighRefreshRate()
        tts = TextToSpeech(this, this)
    }

    /// Adapt to Variable Refresh Rate (LTPO 1-120Hz) and high-refresh Android displays.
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

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, speechChannelName)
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

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, updaterChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getAppVersion" -> {
                        try {
                            val pInfo = packageManager.getPackageInfo(packageName, 0)
                            result.success(pInfo.versionName ?: "2.6.0")
                        } catch (_: Exception) {
                            result.success("2.6.0")
                        }
                    }
                    "getCacheDir" -> {
                        result.success(cacheDir.absolutePath)
                    }
                    "installApk" -> {
                        val apkPath = call.argument<String>("path")
                        if (apkPath.isNullOrEmpty()) {
                            result.success("invalid_path")
                            return@setMethodCallHandler
                        }
                        val status = launchApkInstaller(apkPath)
                        result.success(status)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun launchApkInstaller(apkPath: String): String {
        val file = File(apkPath)
        if (!file.exists()) return "file_not_found"

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            !packageManager.canRequestPackageInstalls()
        ) {
            try {
                val permIntent = Intent(
                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:$packageName"),
                )
                permIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(permIntent)
                return "permission_required"
            } catch (_: Exception) {
                // Fall through to normal install intent
            }
        }

        return try {
            val uri = FileProvider.getUriForFile(
                this,
                "$packageName.fileprovider",
                file,
            )
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(intent)
            "ok"
        } catch (e: Exception) {
            "error:${e.message}"
        }
    }

    override fun onDestroy() {
        tts?.stop()
        tts?.shutdown()
        super.onDestroy()
    }
}
