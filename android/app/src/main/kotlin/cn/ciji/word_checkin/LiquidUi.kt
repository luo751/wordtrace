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
import android.graphics.drawable.Drawable
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.LayerDrawable
import android.os.Build
import android.speech.tts.TextToSpeech
import android.util.TypedValue
import android.view.Gravity
import android.view.HapticFeedbackConstants
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.view.Window
import android.view.animation.DecelerateInterpolator
import android.view.animation.OvershootInterpolator
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ScrollView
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
    const val KLEIN = 0xFF002FA7.toInt()
    const val KLEIN_LIGHT = 0xFF5B8CFF.toInt()
    const val TEAL = 0xFF14B8A6.toInt()
    const val INDIGO = 0xFF6366F1.toInt()
    const val PINK = 0xFFEC4899.toInt()
    const val ORANGE = 0xFFF97316.toInt()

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
    private val glintPaint = Paint(Paint.ANTI_ALIAS_FLAG)
    private var shaderW = -1
    private var shaderColor = 0

    override fun onDraw(canvas: Canvas) {
        val w = width.toFloat()
        val h = height.toFloat()
        if (w <= 0f || h <= 0f) return
        val r = h * 0.5f
        trackPaint.color = if (context.isDarkTheme()) 0x1FFFFFFF else 0xFFE2E8F0.toInt()
        canvas.drawRoundRect(0f, 0f, w, h, r, r, trackPaint)

        if (progress > 0f) {
            if (shaderW != width || shaderColor != fillColor) {
                shaderW = width
                shaderColor = fillColor
                fillPaint.shader = LinearGradient(
                    0f, 0f, w, 0f,
                    blendWithWhite(fillColor, 0.30f), fillColor,
                    Shader.TileMode.CLAMP,
                )
            }
            val fw = (w * progress).coerceAtLeast(h).coerceAtMost(w)
            canvas.drawRoundRect(0f, 0f, fw, h, r, r, fillPaint)
            // specular top glint
            glintPaint.color = 0x55FFFFFF
            canvas.drawRoundRect(r * 0.6f, h * 0.14f, (fw - r * 0.6f).coerceAtLeast(r * 0.6f), h * 0.42f, r, r, glintPaint)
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

fun Context.kleinAccent(): Int = if (isDarkTheme()) AppColors.KLEIN_LIGHT else AppColors.KLEIN

object Fonts {
    val medium: Typeface by lazy { Typeface.create("sans-serif-medium", Typeface.NORMAL) }
}

/**
 * Luminous Liquid Glass surface: translucent gradient body + specular top sheen + crisp rim light.
 * Pure GradientDrawable layers (zero per-frame blur cost).
 */
fun Context.liquidGlassSurface(
    radiusDp: Float = 24f,
    tintColor: Int? = null,
    opaque: Boolean = false,
): Drawable {
    val dark = isDarkTheme()
    val r = dpf(radiusDp)
    val body: GradientDrawable = if (opaque && tintColor == null) {
        GradientDrawable(
            GradientDrawable.Orientation.TOP_BOTTOM,
            if (dark) {
                intArrayOf(0xF71A2740.toInt(), 0xF5101B2F.toInt())
            } else {
                intArrayOf(0xFCFFFFFF.toInt(), 0xF7F2F6FF.toInt())
            },
        ).apply { cornerRadius = r }
    } else {
        glassCardDrawable(radiusDp, tintColor).apply { setStroke(0, Color.TRANSPARENT) }
    }
    val sheen = GradientDrawable(
        GradientDrawable.Orientation.TOP_BOTTOM,
        intArrayOf(if (dark) 0x26FFFFFF else 0xCCFFFFFF.toInt(), 0x00FFFFFF, 0x00FFFFFF),
    ).apply { cornerRadius = r }
    val rimColor = when {
        tintColor != null -> adjustAlpha(tintColor, if (dark) 0.42f else 0.30f)
        dark -> 0x30FFFFFF
        else -> 0xFFFFFFFF.toInt()
    }
    val rim = GradientDrawable().apply {
        cornerRadius = r
        setColor(Color.TRANSPARENT)
        setStroke(dp(1), rimColor)
    }
    return LayerDrawable(arrayOf<Drawable>(body, sheen, rim))
}

/**
 * Round Liquid Glass icon button hosting a crisp vector glyph.
 */
fun Context.glassCircleButton(glyph: Glyph, tint: Int, sizeDp: Int = 38, onClick: () -> Unit): FrameLayout {
    val btn = FrameLayout(this).apply {
        background = liquidGlassSurface(sizeDp * 0.5f)
        attachPressBounce(0.9f) { onClick() }
    }
    val iconPx = dp((sizeDp * 0.46f).toInt())
    btn.addView(
        VectorGlyphView(this, glyph, tint, 2.0f),
        FrameLayout.LayoutParams(iconPx, iconPx, Gravity.CENTER),
    )
    return btn
}

/**
 * Tactile iOS-style press feedback: quick squash on touch-down, springy overshoot on release + haptic tick.
 */
fun View.attachPressBounce(scale: Float = 0.955f, onClick: () -> Unit) {
    setOnTouchListener { v, ev ->
        when (ev.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                v.animate().scaleX(scale).scaleY(scale).setDuration(110L)
                    .setInterpolator(DecelerateInterpolator()).start()
            }
            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                v.animate().scaleX(1f).scaleY(1f).setDuration(320L)
                    .setInterpolator(OvershootInterpolator(2.2f)).start()
            }
        }
        false
    }
    setOnClickListener {
        performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)
        onClick()
    }
}

data class LiquidOptionItem(
    val title: String,
    val subtitle: String,
    val selected: Boolean,
    val glyph: Glyph? = null,
    val glyphColor: Int = AppColors.PRIMARY,
    val onSelect: () -> Unit,
)

private fun Activity.presentLiquidDialog(dialog: Dialog, box: View, widthFraction: Double = 0.88) {
    dialog.setContentView(box)
    val maxW = dp(440)
    val w = minOf((resources.displayMetrics.widthPixels * widthFraction).toInt(), maxW)
    dialog.window?.setLayout(w, ViewGroup.LayoutParams.WRAP_CONTENT)
    dialog.window?.setGravity(Gravity.CENTER)
    dialog.window?.setDimAmount(if (isDarkTheme()) 0.55f else 0.30f)
    box.alpha = 0f
    box.scaleX = 0.92f
    box.scaleY = 0.92f
    dialog.setOnShowListener {
        box.animate().alpha(1f).scaleX(1f).scaleY(1f).setDuration(280L)
            .setInterpolator(OvershootInterpolator(1.15f)).start()
    }
    dialog.show()
}

private fun Activity.buildDialogHeader(title: String, subtitle: String, glyph: Glyph?, glyphColor: Int): LinearLayout {
    val header = LinearLayout(this).apply {
        orientation = LinearLayout.HORIZONTAL
        gravity = Gravity.CENTER_VERTICAL
    }
    if (glyph != null) {
        header.addView(
            buildIconBadge(glyph, glyphColor, 42, solid = true),
            LinearLayout.LayoutParams(dp(42), dp(42)).apply { marginEnd = dp(14) },
        )
    }
    val textCol = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
    textCol.addView(
        TextView(this).apply {
            text = title
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 19f)
            typeface = Typeface.DEFAULT_BOLD
            letterSpacing = -0.01f
            setTextColor(textPrimary())
        },
    )
    if (subtitle.isNotBlank()) {
        textCol.addView(
            TextView(this).apply {
                text = subtitle
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
                setTextColor(textSub())
                setLineSpacing(dpf(2f), 1f)
                setPadding(0, dp(3), 0, 0)
            },
        )
    }
    header.addView(textCol, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
    return header
}

/**
 * Unified Apple-grade centered floating Liquid Glass option dialog with Klein-blue active state.
 */
fun Activity.showLiquidOptionDialog(
    title: String,
    subtitle: String,
    options: List<LiquidOptionItem>,
    headerGlyph: Glyph? = null,
    headerColor: Int = AppColors.PRIMARY,
) {
    val dark = isDarkTheme()
    val klein = kleinAccent()
    val dialog = Dialog(this)
    dialog.requestWindowFeature(Window.FEATURE_NO_TITLE)
    dialog.window?.setBackgroundDrawableResource(android.R.color.transparent)

    val box = LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL
        background = liquidGlassSurface(30f, opaque = true)
        setPadding(dp(20), dp(22), dp(20), dp(16))
    }
    box.addView(
        buildDialogHeader(title, subtitle, headerGlyph, headerColor),
        LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
            bottomMargin = dp(18)
        },
    )

    for (opt in options) {
        val card = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            background = if (opt.selected) {
                GradientDrawable(
                    GradientDrawable.Orientation.TL_BR,
                    intArrayOf(
                        adjustAlpha(klein, if (dark) 0.30f else 0.13f),
                        adjustAlpha(klein, if (dark) 0.16f else 0.05f),
                    ),
                ).apply {
                    cornerRadius = dpf(18f)
                    setStroke(dp(2), adjustAlpha(klein, if (dark) 0.95f else 0.85f))
                }
            } else {
                glassCardDrawable(18f)
            }
            setPadding(dp(14), dp(12), dp(14), dp(12))
            attachPressBounce(0.97f) {
                dialog.dismiss()
                opt.onSelect()
            }
        }
        if (opt.glyph != null) {
            card.addView(
                buildIconBadge(opt.glyph, if (opt.selected) klein else opt.glyphColor, 36, solid = opt.selected),
                LinearLayout.LayoutParams(dp(36), dp(36)).apply { marginEnd = dp(12) },
            )
        }
        val textCol = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        textCol.addView(
            TextView(this).apply {
                text = opt.title
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 15.5f)
                typeface = Typeface.DEFAULT_BOLD
                setTextColor(if (opt.selected) klein else textPrimary())
            },
        )
        if (opt.subtitle.isNotBlank()) {
            textCol.addView(
                TextView(this).apply {
                    text = opt.subtitle
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
                    setTextColor(textSub())
                    setPadding(0, dp(2), 0, 0)
                },
            )
        }
        card.addView(textCol, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))

        val indicator = FrameLayout(this)
        if (opt.selected) {
            indicator.background = GradientDrawable(
                GradientDrawable.Orientation.TL_BR,
                intArrayOf(blendWithWhite(klein, 0.18f), klein),
            ).apply { shape = GradientDrawable.OVAL }
            indicator.addView(
                VectorGlyphView(this, Glyph.CHECK, Color.WHITE, 2.4f),
                FrameLayout.LayoutParams(dp(14), dp(14), Gravity.CENTER),
            )
        } else {
            indicator.background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(Color.TRANSPARENT)
                setStroke(dp(2), if (dark) 0x40FFFFFF else 0x330F172A)
            }
        }
        card.addView(indicator, LinearLayout.LayoutParams(dp(24), dp(24)).apply { marginStart = dp(10) })

        box.addView(
            card,
            LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
                bottomMargin = dp(10)
            },
        )
    }

    val cancelBtn = TextView(this).apply {
        text = "取消"
        gravity = Gravity.CENTER
        setTextSize(TypedValue.COMPLEX_UNIT_SP, 14.5f)
        typeface = Fonts.medium
        setTextColor(textSub())
        setPadding(0, dp(12), 0, dp(10))
        attachPressBounce { dialog.dismiss() }
    }
    box.addView(cancelBtn, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))

    presentLiquidDialog(dialog, box)
}

fun Activity.buildBackHeader(
    title: String,
    subtitle: String? = null,
    trailing: View? = null,
): LinearLayout {
    val row = LinearLayout(this).apply {
        orientation = LinearLayout.HORIZONTAL
        gravity = Gravity.CENTER_VERTICAL
        setPadding(dp(18), dp(12), dp(18), dp(12))
    }
    val backBtn = glassCircleButton(Glyph.BACK, textPrimary(), 40) { finish() }
    row.addView(backBtn, LinearLayout.LayoutParams(dp(40), dp(40)))

    val titleCol = LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL
        setPadding(dp(14), 0, dp(8), 0)
    }
    titleCol.addView(
        TextView(this).apply {
            text = title
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 23f)
            typeface = Typeface.DEFAULT_BOLD
            letterSpacing = -0.01f
            setTextColor(textPrimary())
        },
    )
    if (!subtitle.isNullOrBlank()) {
        titleCol.addView(
            TextView(this).apply {
                text = subtitle
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
                setTextColor(textSub())
                setPadding(0, dp(1), 0, 0)
            },
        )
    }
    row.addView(titleCol, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
    if (trailing != null) row.addView(trailing)
    return row
}

/**
 * Favorite toggle capsule (vector star) shared by word preview & study session.
 */
fun Context.paintFavoritePill(pill: GlyphLabelPill, isFav: Boolean) {
    pill.bind(
        if (isFav) Glyph.STAR_FILLED else Glyph.STAR,
        if (isFav) "已收藏" else "收藏",
        if (isFav) AppColors.AMBER else textSub(),
    )
    pill.background = glassPillDrawable(if (isFav) AppColors.AMBER else null)
}

fun Activity.showWordPreviewDialog(word: WordEntry, repo: WordRepository, scope: CoroutineScope) {
    TtsSpeaker.speak(this, word.word)
    val dialog = Dialog(this)
    dialog.requestWindowFeature(Window.FEATURE_NO_TITLE)
    dialog.window?.setBackgroundDrawableResource(android.R.color.transparent)
    val accent = if (isDarkTheme()) AppColors.PRIMARY_LIGHT else AppColors.PRIMARY

    var isFav = repo.isFavorite(word.id)
    val box = LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL
        background = liquidGlassSurface(28f, opaque = true)
        setPadding(dp(22), dp(22), dp(22), dp(20))
    }
    val topRow = LinearLayout(this).apply {
        orientation = LinearLayout.HORIZONTAL
        gravity = Gravity.CENTER_VERTICAL
    }
    topRow.addView(
        TextView(this).apply {
            text = word.word
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 28f)
            typeface = Typeface.DEFAULT_BOLD
            letterSpacing = -0.01f
            setTextColor(textPrimary())
        },
        LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f),
    )
    val favBtn = GlyphLabelPill(this, Glyph.STAR, textSub(), 12.5f, 14).apply {
        setPadding(dp(12), dp(7), dp(12), dp(7))
    }
    paintFavoritePill(favBtn, isFav)
    favBtn.attachPressBounce {
        scope.launch {
            isFav = repo.toggleFavorite(word.id)
            paintFavoritePill(favBtn, isFav)
        }
    }
    topRow.addView(favBtn)
    box.addView(topRow)

    val phonRow = LinearLayout(this).apply {
        orientation = LinearLayout.HORIZONTAL
        gravity = Gravity.CENTER_VERTICAL
        setPadding(0, dp(8), 0, dp(12))
    }
    val phonPill = GlyphLabelPill(this, Glyph.SPEAKER, accent, 13.5f, 15).apply {
        label.text = if (word.phonetic.isNotBlank()) word.phonetic else "点击朗读"
        label.typeface = IpaFont.get(this@showWordPreviewDialog)
        background = glassPillDrawable(AppColors.PRIMARY)
        setPadding(dp(12), dp(6), dp(12), dp(6))
    }
    phonPill.attachPressBounce { TtsSpeaker.speak(this@showWordPreviewDialog, word.word) }
    phonRow.addView(phonPill)
    phonRow.addView(
        TextView(this).apply {
            text = word.importanceLabel
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 11.5f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(AppColors.AMBER)
            setPadding(dp(10), 0, 0, 0)
        },
    )
    box.addView(phonRow)

    box.addView(
        TextView(this).apply {
            text = word.meaning
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 16.5f)
            typeface = Fonts.medium
            setTextColor(textPrimary())
            setLineSpacing(dpf(3f), 1f)
            setPadding(0, dp(2), 0, dp(10))
        },
    )
    if (word.example.isNotBlank() || word.exampleCn.isNotBlank()) {
        val exCard = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = glassCardDrawable(16f, AppColors.PRIMARY)
            setPadding(dp(14), dp(12), dp(14), dp(12))
        }
        if (word.example.isNotBlank()) {
            exCard.addView(
                TextView(this).apply {
                    text = word.example
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 13.5f)
                    setTextColor(textPrimary())
                    setLineSpacing(dpf(2f), 1f)
                },
            )
        }
        if (word.exampleCn.isNotBlank()) {
            exCard.addView(
                TextView(this).apply {
                    text = word.exampleCn
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
                    setTextColor(textSub())
                    setPadding(0, dp(4), 0, 0)
                },
            )
        }
        box.addView(
            exCard,
            LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
                bottomMargin = dp(6)
            },
        )
    }

    val closeBtn = TextView(this).apply {
        text = "知道了"
        gravity = Gravity.CENTER
        setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
        typeface = Typeface.DEFAULT_BOLD
        setTextColor(Color.WHITE)
        background = glassPillDrawable(AppColors.PRIMARY, filled = true)
        setPadding(0, dp(12), 0, dp(12))
        attachPressBounce { dialog.dismiss() }
    }
    box.addView(
        closeBtn,
        LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
            topMargin = dp(12)
        },
    )

    presentLiquidDialog(dialog, box)
}

fun Activity.showUpdateDialog(currentVersion: String, release: AppReleaseInfo, scope: CoroutineScope) {
    val klein = kleinAccent()
    val dialog = Dialog(this)
    dialog.requestWindowFeature(Window.FEATURE_NO_TITLE)
    dialog.window?.setBackgroundDrawableResource(android.R.color.transparent)

    val box = LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL
        background = liquidGlassSurface(30f, opaque = true)
        setPadding(dp(22), dp(22), dp(22), dp(20))
    }
    box.addView(
        buildDialogHeader("发现新版本 ${release.tagName}", "v$currentVersion  →  v${release.version}", Glyph.UPDATE, klein),
        LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
            bottomMargin = dp(14)
        },
    )

    // Meta badges: APK size + accelerated routes
    val metaRow = LinearLayout(this).apply {
        orientation = LinearLayout.HORIZONTAL
        gravity = Gravity.CENTER_VERTICAL
        setPadding(0, 0, 0, dp(12))
    }
    val sizeBadge = GlyphLabelPill(this, Glyph.UPDATE, AppColors.KNOW, 12.5f, 13).apply {
        label.text = "安装包 ${UpdateService.formatSize(release.apkSize)}"
        background = glassPillDrawable(AppColors.KNOW)
        setPadding(dp(11), dp(6), dp(12), dp(6))
    }
    metaRow.addView(sizeBadge)
    metaRow.addView(
        GlyphLabelPill(this, Glyph.BOLT, AppColors.AMBER, 12.5f, 13).apply {
            label.text = "多线路加速"
            background = glassPillDrawable(AppColors.AMBER)
            setPadding(dp(11), dp(6), dp(12), dp(6))
        },
        LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
            marginStart = dp(8)
        },
    )
    box.addView(metaRow)

    // Release notes inside an inset glass well (scrolls when long)
    val notesTv = TextView(this).apply {
        text = release.notes.ifBlank { release.title }
        setTextSize(TypedValue.COMPLEX_UNIT_SP, 13.5f)
        setTextColor(textPrimary())
        setLineSpacing(dpf(3.5f), 1f)
    }
    val notesScroll = ScrollView(this).apply {
        isVerticalScrollBarEnabled = false
        background = glassCardDrawable(18f)
        setPadding(dp(14), dp(12), dp(14), dp(12))
        addView(notesTv)
    }
    val notesHeight = if (release.notes.length > 200 || release.notes.count { it == '\n' } > 6) dp(190) else ViewGroup.LayoutParams.WRAP_CONTENT
    box.addView(notesScroll, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, notesHeight))

    // Live download progress block
    val progWrap = LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL
        visibility = View.GONE
        setPadding(0, dp(16), 0, 0)
    }
    val statusRow = LinearLayout(this).apply {
        orientation = LinearLayout.HORIZONTAL
        gravity = Gravity.CENTER_VERTICAL
    }
    val statusTv = TextView(this).apply {
        setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
        setTextColor(textSub())
        maxLines = 1
    }
    val pctTv = TextView(this).apply {
        text = "0%"
        setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
        typeface = Typeface.DEFAULT_BOLD
        setTextColor(klein)
    }
    statusRow.addView(statusTv, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
    statusRow.addView(pctTv)
    progWrap.addView(statusRow)
    val progressBar = CapsuleProgressView(this).apply { fillColor = klein }
    progWrap.addView(
        progressBar,
        LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(8)).apply { topMargin = dp(8) },
    )
    val mbTv = TextView(this).apply {
        text = "已下载 0 KB / ${UpdateService.formatSize(release.apkSize)}"
        setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
        typeface = Typeface.DEFAULT_BOLD
        setTextColor(textSub())
        setPadding(0, dp(7), 0, 0)
    }
    progWrap.addView(mbTv)
    box.addView(progWrap)

    val btnRow = LinearLayout(this).apply {
        orientation = LinearLayout.HORIZONTAL
        setPadding(0, dp(18), 0, 0)
    }
    val laterBtn = TextView(this).apply {
        text = "稍后再说"
        gravity = Gravity.CENTER
        setTextSize(TypedValue.COMPLEX_UNIT_SP, 14.5f)
        typeface = Fonts.medium
        setTextColor(textSub())
        background = glassPillDrawable()
        setPadding(0, dp(12), 0, dp(12))
        attachPressBounce { dialog.dismiss() }
    }
    val dlBtn = TextView(this).apply {
        text = "立即更新"
        gravity = Gravity.CENTER
        setTextSize(TypedValue.COMPLEX_UNIT_SP, 14.5f)
        typeface = Typeface.DEFAULT_BOLD
        setTextColor(Color.WHITE)
        background = glassPillDrawable(klein, filled = true)
        setPadding(0, dp(12), 0, dp(12))
    }
    fun setBusy(busy: Boolean) {
        dlBtn.isEnabled = !busy
        laterBtn.isEnabled = !busy
        dlBtn.alpha = if (busy) 0.72f else 1f
        dlBtn.text = if (busy) "下载中…" else "重新下载"
        dialog.setCanceledOnTouchOutside(!busy)
    }
    dlBtn.attachPressBounce {
        setBusy(true)
        progWrap.visibility = View.VISIBLE
        scope.launch {
            val file = UpdateService.downloadApk(
                context = this@showUpdateDialog,
                release = release,
                onStatus = { statusTv.text = it },
                onProgress = { pct, dlBytes, totalBytes ->
                    progressBar.progress = pct
                    pctTv.text = "${(pct * 100).toInt()}%"
                    sizeBadge.label.text = "安装包 ${UpdateService.formatSize(totalBytes)}"
                    mbTv.text = "已下载 ${UpdateService.formatSize(dlBytes)} / ${UpdateService.formatSize(totalBytes)}"
                },
            )
            if (file != null) {
                progressBar.progress = 1f
                pctTv.text = "100%"
                statusTv.text = "下载完成，正在拉起安装器…"
                val res = UpdateService.installApk(this@showUpdateDialog, file)
                if (res == "permission_required") {
                    Toast.makeText(this@showUpdateDialog, "请允许安装未知应用后再次点击立即更新", Toast.LENGTH_LONG).show()
                    setBusy(false)
                    dlBtn.text = "立即更新"
                } else if (res == "ok") {
                    dialog.dismiss()
                } else {
                    statusTv.text = "拉起安装失败：$res"
                    setBusy(false)
                }
            } else {
                statusTv.text = "所有线路均下载失败，请稍后重试"
                setBusy(false)
            }
        }
    }

    btnRow.addView(laterBtn, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f).apply { marginEnd = dp(10) })
    btnRow.addView(dlBtn, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1.4f))
    box.addView(btnRow)

    presentLiquidDialog(dialog, box)
}
