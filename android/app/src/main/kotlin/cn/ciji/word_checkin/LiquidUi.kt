package cn.ciji.word_checkin

import android.app.Activity
import android.app.Dialog
import android.content.Context
import android.content.res.Configuration
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.RadialGradient
import android.graphics.Shader
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.speech.tts.TextToSpeech
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.Window
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import android.widget.Toast
import androidx.appcompat.app.AppCompatDelegate
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsControllerCompat
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import java.util.Locale

object AppColors {
    const val PRIMARY = 0xFF2563EB.toInt()
    const val PRIMARY_LIGHT = 0xFF60A5FA.toInt()
    const val KNOW = 0xFF10B981.toInt()
    const val VAGUE = 0xFFF59E0B.toInt()
    const val FORGET = 0xFFEF4444.toInt()
    const val AMBER = 0xFFF59E0B.toInt()
    const val PURPLE = 0xFF8B5CF6.toInt()

    const val LIGHT_TEXT = 0xFF0F172A.toInt()
    const val LIGHT_SUB = 0xFF64748B.toInt()
    const val DARK_TEXT = 0xFFF1F5F9.toInt()
    const val DARK_SUB = 0xFF94A3B8.toInt()

    // Cyber Obsidian Hacker Console
    const val HACK_BG = 0xFF060B10.toInt()
    const val HACK_CARD = 0xFF0D1620.toInt()
    const val HACK_GREEN = 0xFF00E676.toInt()
    const val HACK_CYAN = 0xFF00E5FF.toInt()
    const val HACK_BORDER = 0x3300E676
}

fun Context.dp(v: Int): Int = (v * resources.displayMetrics.density + 0.5f).toInt()
fun Context.dpf(v: Float): Float = v * resources.displayMetrics.density

fun Context.isDarkTheme(): Boolean {
    return (resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) ==
        Configuration.UI_MODE_NIGHT_YES
}

fun Context.textPrimary(): Int = if (isDarkTheme()) AppColors.DARK_TEXT else AppColors.LIGHT_TEXT
fun Context.textSub(): Int = if (isDarkTheme()) AppColors.DARK_SUB else AppColors.LIGHT_SUB

fun applyAppThemeMode(mode: AppThemeMode) {
    val night = when (mode) {
        AppThemeMode.SYSTEM -> AppCompatDelegate.MODE_NIGHT_FOLLOW_SYSTEM
        AppThemeMode.LIGHT -> AppCompatDelegate.MODE_NIGHT_NO
        AppThemeMode.DARK -> AppCompatDelegate.MODE_NIGHT_YES
    }
    AppCompatDelegate.setDefaultNightMode(night)
}

fun Activity.configureEdgeToEdge(forceDarkIcons: Boolean? = null) {
    WindowCompat.setDecorFitsSystemWindows(window, false)
    window.statusBarColor = Color.TRANSPARENT
    window.navigationBarColor = Color.TRANSPARENT
    val lightBars = forceDarkIcons ?: !isDarkTheme()
    val controller = WindowInsetsControllerCompat(window, window.decorView)
    controller.isAppearanceLightStatusBars = lightBars
    controller.isAppearanceLightNavigationBars = lightBars
    enableHighRefreshRate()
}

fun Activity.enableHighRefreshRate() {
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
    try {
        val currentDisplay = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            display
        } else {
            @Suppress("DEPRECATION")
            windowManager.defaultDisplay
        } ?: return
        val cur = currentDisplay.mode
        val best = currentDisplay.supportedModes
            .filter { it.physicalWidth == cur.physicalWidth && it.physicalHeight == cur.physicalHeight }
            .maxByOrNull { it.refreshRate }
        if (best != null) {
            val lp = window.attributes
            lp.preferredRefreshRate = best.refreshRate
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R && best.modeId != cur.modeId) {
                lp.preferredDisplayModeId = best.modeId
            }
            window.attributes = lp
        }
    } catch (_: Exception) {
    }
}

object IpaFont {
    @Volatile
    private var cached: Typeface? = null

    fun get(context: Context): Typeface {
        return cached ?: synchronized(this) {
            cached ?: try {
                Typeface.createFromAsset(context.assets, "fonts/DejaVuSans-IPA.ttf")
            } catch (_: Exception) {
                Typeface.SANS_SERIF
            }.also { cached = it }
        }
    }
}

object TtsSpeaker {
    private var tts: TextToSpeech? = null
    private var ready = false

    fun init(context: Context) {
        if (tts != null) return
        tts = TextToSpeech(context.applicationContext) { status ->
            if (status == TextToSpeech.SUCCESS) {
                val res = tts?.setLanguage(Locale.US)
                ready = res != TextToSpeech.LANG_MISSING_DATA && res != TextToSpeech.LANG_NOT_SUPPORTED
                tts?.setSpeechRate(0.92f)
            }
        }
    }

    fun speak(context: Context, text: String) {
        if (tts == null) init(context)
        if (ready && text.isNotBlank()) {
            tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "wt_tts")
        }
    }
}

/**
 * Optical Liquid Glass drawable (gradient fill + luminous border) — zero per-frame GPU blur cost.
 */
fun Context.glassCardDrawable(
    radiusDp: Float = 24f,
    tintColor: Int? = null,
): GradientDrawable {
    val dark = isDarkTheme()
    val colors = if (tintColor != null) {
        intArrayOf(
            adjustAlpha(tintColor, if (dark) 0.24f else 0.14f),
            adjustAlpha(tintColor, if (dark) 0.12f else 0.06f),
        )
    } else if (dark) {
        intArrayOf(0xE615243D.toInt(), 0xE20F1B30.toInt())
    } else {
        intArrayOf(0xF5FFFFFF.toInt(), 0xEAF3F8FF.toInt())
    }
    val stroke = if (dark) 0x29FFFFFF else 0xF5FFFFFF.toInt()
    return GradientDrawable(GradientDrawable.Orientation.TL_BR, colors).apply {
        cornerRadius = dpf(radiusDp)
        setStroke(dp(1), stroke)
    }
}

fun Context.glassPillDrawable(
    tintColor: Int? = null,
    filled: Boolean = false,
): GradientDrawable {
    val dark = isDarkTheme()
    val radius = dpf(999f)
    if (filled) {
        val base = tintColor ?: AppColors.PRIMARY
        return GradientDrawable(
            GradientDrawable.Orientation.TL_BR,
            intArrayOf(blendWithWhite(base, 0.18f), base),
        ).apply {
            cornerRadius = radius
            setStroke(dp(1), 0x55FFFFFF)
        }
    }
    val colors = if (tintColor != null) {
        intArrayOf(
            adjustAlpha(tintColor, if (dark) 0.25f else 0.14f),
            adjustAlpha(tintColor, if (dark) 0.15f else 0.08f),
        )
    } else if (dark) {
        intArrayOf(0x1FFFFFFF, 0x12FFFFFF)
    } else {
        intArrayOf(0xD9FFFFFF.toInt(), 0xB8F1F6FF.toInt())
    }
    val stroke = if (dark) 0x26FFFFFF else 0xEEFFFFFF.toInt()
    return GradientDrawable(GradientDrawable.Orientation.TL_BR, colors).apply {
        cornerRadius = radius
        setStroke(dp(1), stroke)
    }
}

fun adjustAlpha(color: Int, factor: Float): Int {
    val a = (255 * factor.coerceIn(0f, 1f)).toInt()
    return (a shl 24) or (color and 0x00FFFFFF)
}

fun blendWithWhite(color: Int, ratio: Float): Int {
    val r = Color.red(color) + ((255 - Color.red(color)) * ratio).toInt()
    val g = Color.green(color) + ((255 - Color.green(color)) * ratio).toInt()
    val b = Color.blue(color) + ((255 - Color.blue(color)) * ratio).toInt()
    return Color.argb(Color.alpha(color), r.coerceIn(0, 255), g.coerceIn(0, 255), b.coerceIn(0, 255))
}

/**
 * Clean custom rounded-capsule progress bar (avoids Android ProgressBar ClipDrawable quirks).
 */
class CapsuleProgressView(context: Context) : View(context) {
    var progress: Float = 0f
        set(value) {
            field = value.coerceIn(0f, 1f)
            invalidate()
        }

    var fillColor: Int = AppColors.PRIMARY
        set(value) {
            field = value
            invalidate()
        }

    private val trackPaint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG)

    override fun onDraw(canvas: Canvas) {
        val w = width.toFloat()
        val h = height.toFloat()
        if (w <= 0f || h <= 0f) return
        val r = h * 0.5f
        trackPaint.color = if (context.isDarkTheme()) 0x1FFFFFFF else 0xFFE2E8F0.toInt()
        canvas.drawRoundRect(0f, 0f, w, h, r, r, trackPaint)

        if (progress > 0f) {
            fillPaint.color = fillColor
            val fw = (w * progress).coerceAtLeast(h)
            canvas.drawRoundRect(0f, 0f, fw.coerceAtMost(w), h, r, r, fillPaint)
        }
    }
}

/**
 * Static cached Liquid Aurora Mesh background (zero animation, 0% idle GPU).
 */
class AuroraBackgroundView(context: Context) : FrameLayout(context) {
    private val bgPaint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val orbPaint = Paint(Paint.ANTI_ALIAS_FLAG)
    private var cachedW = 0
    private var cachedH = 0
    private var orbShaders: List<Triple<Float, Float, Pair<Float, RadialGradient>>> = emptyList()

    init {
        setWillNotDraw(false)
    }

    override fun onDraw(canvas: Canvas) {
        val w = width.toFloat()
        val h = height.toFloat()
        if (w <= 0f || h <= 0f) return
        val dark = context.isDarkTheme()
        if (cachedW != width || cachedH != height) {
            cachedW = width
            cachedH = height
            bgPaint.shader = LinearGradient(
                0f, 0f, w, h,
                if (dark) intArrayOf(0xFF0A1222.toInt(), 0xFF0F1B33.toInt(), 0xFF0B1426.toInt())
                else intArrayOf(0xFFEAF3FF.toInt(), 0xFFF3F8FF.toInt(), 0xFFF8FBFF.toInt()),
                floatArrayOf(0f, 0.5f, 1f),
                Shader.TileMode.CLAMP,
            )
            val specs = listOf(
                Triple(w * 0.18f, h * 0.12f, w * 0.56f to adjustAlpha(if (dark) 0xFF1D4ED8.toInt() else 0xFF60B5FF.toInt(), if (dark) 0.28f else 0.32f)),
                Triple(w * 0.86f, h * 0.28f, w * 0.46f to adjustAlpha(if (dark) 0xFF6366F1.toInt() else 0xFF818CF8.toInt(), if (dark) 0.20f else 0.18f)),
                Triple(w * 0.24f, h * 0.78f, w * 0.52f to adjustAlpha(if (dark) 0xFF0EA5E9.toInt() else 0xFF38BDF8.toInt(), 0.16f)),
                Triple(w * 0.82f, h * 0.86f, w * 0.40f to adjustAlpha(if (dark) 0xFFF59E0B.toInt() else 0xFFFBBF24.toInt(), if (dark) 0.10f else 0.14f)),
            )
            orbShaders = specs.map { (cx, cy, rc) ->
                val (rad, col) = rc
                Triple(cx, cy, rad to RadialGradient(cx, cy, rad, col, col and 0x00FFFFFF, Shader.TileMode.CLAMP))
            }
        }
        canvas.drawRect(0f, 0f, w, h, bgPaint)
        for ((cx, cy, rs) in orbShaders) {
            orbPaint.shader = rs.second
            canvas.drawCircle(cx, cy, rs.first, orbPaint)
        }
    }
}

fun Activity.buildBackHeader(
    title: String,
    subtitle: String? = null,
    trailing: View? = null,
): LinearLayout {
    val row = LinearLayout(this).apply {
        orientation = LinearLayout.HORIZONTAL
        gravity = Gravity.CENTER_VERTICAL
        setPadding(dp(18), dp(12), dp(18), dp(10))
    }
    val backBtn = TextView(this).apply {
        text = "‹"
        setTextSize(TypedValue.COMPLEX_UNIT_SP, 22f)
        setTextColor(textPrimary())
        gravity = Gravity.CENTER
        background = glassPillDrawable()
        setOnClickListener { finish() }
    }
    row.addView(backBtn, LinearLayout.LayoutParams(dp(40), dp(40)))

    val titleCol = LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL
        setPadding(dp(12), 0, dp(8), 0)
    }
    titleCol.addView(
        TextView(this).apply {
            text = title
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 22f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(textPrimary())
        },
    )
    if (!subtitle.isNullOrBlank()) {
        titleCol.addView(
            TextView(this).apply {
                text = subtitle
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
                setTextColor(textSub())
            },
        )
    }
    row.addView(titleCol, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
    if (trailing != null) row.addView(trailing)
    return row
}

fun Activity.showWordPreviewDialog(word: WordEntry, repo: WordRepository, scope: CoroutineScope) {
    TtsSpeaker.speak(this, word.word)
    val dialog = Dialog(this)
    dialog.requestWindowFeature(Window.FEATURE_NO_TITLE)
    dialog.window?.setBackgroundDrawableResource(android.R.color.transparent)

    var isFav = repo.isFavorite(word.id)
    val box = LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL
        background = glassCardDrawable(26f)
        setPadding(dp(22), dp(20), dp(22), dp(20))
    }
    val topRow = LinearLayout(this).apply {
        orientation = LinearLayout.HORIZONTAL
        gravity = Gravity.CENTER_VERTICAL
    }
    topRow.addView(
        TextView(this).apply {
            text = word.word
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 26f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(textPrimary())
        },
        LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f),
    )
    val favBtn = TextView(this).apply {
        text = if (isFav) "★ 已收藏" else "☆ 收藏"
        setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
        typeface = Typeface.DEFAULT_BOLD
        setTextColor(if (isFav) AppColors.AMBER else textSub())
        background = glassPillDrawable(if (isFav) AppColors.AMBER else null)
        setPadding(dp(12), dp(6), dp(12), dp(6))
        setOnClickListener {
            scope.launch {
                isFav = repo.toggleFavorite(word.id)
                text = if (isFav) "★ 已收藏" else "☆ 收藏"
                setTextColor(if (isFav) AppColors.AMBER else textSub())
                background = glassPillDrawable(if (isFav) AppColors.AMBER else null)
            }
        }
    }
    topRow.addView(favBtn)
    box.addView(topRow)

    if (word.phonetic.isNotBlank()) {
        val phonRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(0, dp(6), 0, dp(10))
        }
        phonRow.addView(
            TextView(this).apply {
                text = "🔊  ${word.phonetic}"
                typeface = IpaFont.get(this@showWordPreviewDialog)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 13.5f)
                setTextColor(if (isDarkTheme()) AppColors.PRIMARY_LIGHT else AppColors.PRIMARY)
                background = glassPillDrawable(AppColors.PRIMARY)
                setPadding(dp(12), dp(5), dp(12), dp(5))
                setOnClickListener { TtsSpeaker.speak(this@showWordPreviewDialog, word.word) }
            },
        )
        phonRow.addView(
            TextView(this).apply {
                text = word.importanceLabel
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 11.5f)
                setTextColor(AppColors.AMBER)
                setPadding(dp(10), 0, 0, 0)
            },
        )
        box.addView(phonRow)
    }

    box.addView(
        TextView(this).apply {
            text = word.meaning
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
            setTextColor(textPrimary())
            setPadding(0, dp(4), 0, dp(10))
        },
    )
    if (word.example.isNotBlank()) {
        box.addView(
            TextView(this).apply {
                text = word.example
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 13.5f)
                setTextColor(textSub())
            },
        )
    }
    if (word.exampleCn.isNotBlank()) {
        box.addView(
            TextView(this).apply {
                text = word.exampleCn
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
                setTextColor(textSub())
                setPadding(0, dp(3), 0, dp(10))
            },
        )
    }

    val closeBtn = TextView(this).apply {
        text = "知道了"
        gravity = Gravity.CENTER
        setTextSize(TypedValue.COMPLEX_UNIT_SP, 14.5f)
        typeface = Typeface.DEFAULT_BOLD
        setTextColor(Color.WHITE)
        background = glassPillDrawable(AppColors.PRIMARY, filled = true)
        setPadding(0, dp(11), 0, dp(11))
        setOnClickListener { dialog.dismiss() }
    }
    box.addView(
        closeBtn,
        LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
            topMargin = dp(10)
        },
    )

    dialog.setContentView(box)
    dialog.window?.setLayout((resources.displayMetrics.widthPixels * 0.88).toInt(), ViewGroup.LayoutParams.WRAP_CONTENT)
    dialog.show()
}

fun Activity.showUpdateDialog(currentVersion: String, release: AppReleaseInfo, scope: CoroutineScope) {
    val dialog = Dialog(this)
    dialog.requestWindowFeature(Window.FEATURE_NO_TITLE)
    dialog.window?.setBackgroundDrawableResource(android.R.color.transparent)

    val box = LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL
        background = glassCardDrawable(26f)
        setPadding(dp(22), dp(20), dp(22), dp(20))
    }
    box.addView(
        TextView(this).apply {
            text = "发现新版本 ${release.tagName}"
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 19f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(textPrimary())
        },
    )
    box.addView(
        TextView(this).apply {
            text = "当前版本 v$currentVersion → 最新版本 v${release.version}"
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
            setTextColor(if (isDarkTheme()) AppColors.PRIMARY_LIGHT else AppColors.PRIMARY)
            setPadding(0, dp(4), 0, dp(12))
        },
    )
    box.addView(
        TextView(this).apply {
            text = release.notes
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13.5f)
            setTextColor(textSub())
            setLineSpacing(dpf(3f), 1f)
        },
    )

    val statusTv = TextView(this).apply {
        text = ""
        setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
        setTextColor(textSub())
        visibility = View.GONE
        setPadding(0, dp(12), 0, dp(4))
    }
    val progressBar = ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal).apply {
        max = 100
        visibility = View.GONE
    }
    box.addView(statusTv)
    box.addView(progressBar, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(8)))

    val btnRow = LinearLayout(this).apply {
        orientation = LinearLayout.HORIZONTAL
        setPadding(0, dp(16), 0, 0)
    }
    val laterBtn = TextView(this).apply {
        text = "稍后再说"
        gravity = Gravity.CENTER
        setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
        setTextColor(textSub())
        background = glassPillDrawable()
        setPadding(0, dp(11), 0, dp(11))
        setOnClickListener { dialog.dismiss() }
    }
    val dlBtn = TextView(this).apply {
        text = "立即更新"
        gravity = Gravity.CENTER
        setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
        typeface = Typeface.DEFAULT_BOLD
        setTextColor(Color.WHITE)
        background = glassPillDrawable(AppColors.PRIMARY, filled = true)
        setPadding(0, dp(11), 0, dp(11))
    }
    dlBtn.setOnClickListener {
        dlBtn.isEnabled = false
        laterBtn.isEnabled = false
        statusTv.visibility = View.VISIBLE
        progressBar.visibility = View.VISIBLE
        scope.launch {
            val file = UpdateService.downloadApk(
                context = this@showUpdateDialog,
                release = release,
                onStatus = { statusTv.text = it },
                onProgress = { progressBar.progress = (it * 100).toInt() },
            )
            if (file != null) {
                statusTv.text = "下载完成，正在拉起安装器…"
                val res = UpdateService.installApk(this@showUpdateDialog, file)
                if (res == "permission_required") {
                    Toast.makeText(this@showUpdateDialog, "请允许安装未知应用后再次点击立即更新", Toast.LENGTH_LONG).show()
                    dlBtn.isEnabled = true
                    laterBtn.isEnabled = true
                } else if (res == "ok") {
                    dialog.dismiss()
                } else {
                    statusTv.text = "拉起安装失败：$res"
                    dlBtn.isEnabled = true
                    laterBtn.isEnabled = true
                }
            } else {
                statusTv.text = "所有线路均下载失败，请稍后重试"
                dlBtn.isEnabled = true
                laterBtn.isEnabled = true
            }
        }
    }

    btnRow.addView(laterBtn, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f).apply { marginEnd = dp(10) })
    btnRow.addView(dlBtn, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1.4f))
    box.addView(btnRow)

    dialog.setContentView(box)
    dialog.window?.setLayout((resources.displayMetrics.widthPixels * 0.88).toInt(), ViewGroup.LayoutParams.WRAP_CONTENT)
    dialog.show()
}
