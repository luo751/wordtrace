package cn.ciji.word_checkin

import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView

enum class Glyph {
    BOLT, BOOK, SEARCH, CALENDAR, STAR, STAR_FILLED, REFRESH, TARGET, SPARKLE, QUIZ, THEME, UPDATE,
    USER, CHECK, CHEVRON, CHEVRON_DOWN, BACK, PLUS, CLOSE, SPEAKER, FLAME, TROPHY, SHUFFLE, SORT,
    CARDS, SUN, MOON, ARROW_RIGHT,
}

/**
 * Crisp, zero-dependency Apple-style vector glyph drawn on Canvas (replaces clunky OS emojis).
 */
class VectorGlyphView(
    context: Context,
    initialGlyph: Glyph,
    tintColor: Int = Color.WHITE,
    private val strokeDp: Float = 1.9f,
) : View(context) {

    var glyph: Glyph = initialGlyph
        set(value) {
            if (field != value) {
                field = value
                invalidate()
            }
        }

    var tint: Int = tintColor
        set(value) {
            field = value
            paint.color = value
            fillPaint.color = value
            invalidate()
        }

    private val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeCap = Paint.Cap.ROUND
        strokeJoin = Paint.Join.ROUND
        color = tintColor
    }
    private val fillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.FILL
        color = tintColor
    }
    private val path = Path()
    private val path2 = Path()
    private val rect = RectF()

    override fun onDraw(canvas: Canvas) {
        val s = minOf(width, height).toFloat()
        if (s <= 0f) return
        val ox = (width - s) * 0.5f
        val oy = (height - s) * 0.5f
        paint.strokeWidth = context.dpf(strokeDp)
        path.reset()
        path2.reset()

        fun x(f: Float) = ox + s * f
        fun y(f: Float) = oy + s * f

        when (glyph) {
            Glyph.BOLT -> {
                path.moveTo(x(0.56f), y(0.10f))
                path.lineTo(x(0.22f), y(0.56f))
                path.lineTo(x(0.48f), y(0.56f))
                path.lineTo(x(0.42f), y(0.90f))
                path.lineTo(x(0.78f), y(0.42f))
                path.lineTo(x(0.52f), y(0.42f))
                path.close()
                canvas.drawPath(path, fillPaint)
            }
            Glyph.BOOK -> {
                path.moveTo(x(0.50f), y(0.26f))
                path.lineTo(x(0.50f), y(0.80f))
                path.moveTo(x(0.14f), y(0.24f))
                path.quadTo(x(0.34f), y(0.18f), x(0.50f), y(0.28f))
                path.quadTo(x(0.66f), y(0.18f), x(0.86f), y(0.24f))
                path.lineTo(x(0.86f), y(0.76f))
                path.quadTo(x(0.66f), y(0.70f), x(0.50f), y(0.80f))
                path.quadTo(x(0.34f), y(0.70f), x(0.14f), y(0.76f))
                path.close()
                canvas.drawPath(path, paint)
            }
            Glyph.SEARCH -> {
                canvas.drawCircle(x(0.44f), y(0.44f), s * 0.25f, paint)
                canvas.drawLine(x(0.63f), y(0.63f), x(0.82f), y(0.82f), paint)
            }
            Glyph.CALENDAR -> {
                rect.set(x(0.16f), y(0.22f), x(0.84f), y(0.84f))
                canvas.drawRoundRect(rect, s * 0.14f, s * 0.14f, paint)
                canvas.drawLine(x(0.16f), y(0.40f), x(0.84f), y(0.40f), paint)
                canvas.drawLine(x(0.34f), y(0.14f), x(0.34f), y(0.28f), paint)
                canvas.drawLine(x(0.66f), y(0.14f), x(0.66f), y(0.28f), paint)
                canvas.drawCircle(x(0.50f), y(0.62f), s * 0.06f, fillPaint)
            }
            Glyph.STAR, Glyph.STAR_FILLED -> {
                val cx = x(0.50f)
                val cy = y(0.53f)
                val rOut = s * 0.37f
                val rIn = s * 0.165f
                for (i in 0 until 10) {
                    val ang = Math.toRadians(-90.0 + i * 36.0)
                    val r = if (i % 2 == 0) rOut else rIn
                    val px = cx + (Math.cos(ang) * r).toFloat()
                    val py = cy + (Math.sin(ang) * r).toFloat()
                    if (i == 0) path.moveTo(px, py) else path.lineTo(px, py)
                }
                path.close()
                if (glyph == Glyph.STAR_FILLED) canvas.drawPath(path, fillPaint)
                canvas.drawPath(path, paint)
            }
            Glyph.REFRESH -> {
                rect.set(x(0.20f), y(0.20f), x(0.80f), y(0.80f))
                canvas.drawArc(rect, -60f, 290f, false, paint)
                path.moveTo(x(0.68f), y(0.13f))
                path.lineTo(x(0.76f), y(0.30f))
                path.lineTo(x(0.58f), y(0.33f))
                canvas.drawPath(path, paint)
            }
            Glyph.TARGET -> {
                canvas.drawCircle(x(0.50f), y(0.50f), s * 0.34f, paint)
                canvas.drawCircle(x(0.50f), y(0.50f), s * 0.19f, paint)
                canvas.drawCircle(x(0.50f), y(0.50f), s * 0.065f, fillPaint)
            }
            Glyph.SPARKLE -> {
                path.moveTo(x(0.46f), y(0.12f))
                path.quadTo(x(0.49f), y(0.45f), x(0.80f), y(0.48f))
                path.quadTo(x(0.49f), y(0.51f), x(0.46f), y(0.84f))
                path.quadTo(x(0.43f), y(0.51f), x(0.12f), y(0.48f))
                path.quadTo(x(0.43f), y(0.45f), x(0.46f), y(0.12f))
                path.close()
                canvas.drawPath(path, fillPaint)
                // small companion twinkle
                path2.moveTo(x(0.78f), y(0.10f))
                path2.quadTo(x(0.79f), y(0.20f), x(0.88f), y(0.21f))
                path2.quadTo(x(0.79f), y(0.22f), x(0.78f), y(0.32f))
                path2.quadTo(x(0.77f), y(0.22f), x(0.68f), y(0.21f))
                path2.quadTo(x(0.77f), y(0.20f), x(0.78f), y(0.10f))
                path2.close()
                canvas.drawPath(path2, fillPaint)
            }
            Glyph.QUIZ -> {
                rect.set(x(0.18f), y(0.16f), x(0.82f), y(0.84f))
                canvas.drawRoundRect(rect, s * 0.14f, s * 0.14f, paint)
                canvas.drawLine(x(0.32f), y(0.38f), x(0.68f), y(0.38f), paint)
                canvas.drawLine(x(0.32f), y(0.54f), x(0.68f), y(0.54f), paint)
                canvas.drawLine(x(0.32f), y(0.70f), x(0.54f), y(0.70f), paint)
            }
            Glyph.THEME -> {
                canvas.drawCircle(x(0.50f), y(0.50f), s * 0.32f, paint)
                rect.set(x(0.18f), y(0.18f), x(0.82f), y(0.82f))
                canvas.drawArc(rect, -90f, 180f, true, fillPaint)
            }
            Glyph.UPDATE -> {
                canvas.drawLine(x(0.50f), y(0.16f), x(0.50f), y(0.64f), paint)
                path.moveTo(x(0.31f), y(0.47f))
                path.lineTo(x(0.50f), y(0.66f))
                path.lineTo(x(0.69f), y(0.47f))
                canvas.drawPath(path, paint)
                canvas.drawLine(x(0.22f), y(0.82f), x(0.78f), y(0.82f), paint)
            }
            Glyph.USER -> {
                canvas.drawCircle(x(0.50f), y(0.34f), s * 0.16f, paint)
                path.moveTo(x(0.20f), y(0.82f))
                path.quadTo(x(0.50f), y(0.52f), x(0.80f), y(0.82f))
                canvas.drawPath(path, paint)
            }
            Glyph.CHECK -> {
                path.moveTo(x(0.22f), y(0.52f))
                path.lineTo(x(0.42f), y(0.72f))
                path.lineTo(x(0.80f), y(0.30f))
                canvas.drawPath(path, paint)
            }
            Glyph.CHEVRON -> {
                path.moveTo(x(0.38f), y(0.24f))
                path.lineTo(x(0.64f), y(0.50f))
                path.lineTo(x(0.38f), y(0.76f))
                canvas.drawPath(path, paint)
            }
            Glyph.CHEVRON_DOWN -> {
                path.moveTo(x(0.26f), y(0.38f))
                path.lineTo(x(0.50f), y(0.62f))
                path.lineTo(x(0.74f), y(0.38f))
                canvas.drawPath(path, paint)
            }
            Glyph.BACK -> {
                path.moveTo(x(0.62f), y(0.24f))
                path.lineTo(x(0.36f), y(0.50f))
                path.lineTo(x(0.62f), y(0.76f))
                canvas.drawPath(path, paint)
            }
            Glyph.PLUS -> {
                canvas.drawLine(x(0.50f), y(0.22f), x(0.50f), y(0.78f), paint)
                canvas.drawLine(x(0.22f), y(0.50f), x(0.78f), y(0.50f), paint)
            }
            Glyph.CLOSE -> {
                canvas.drawLine(x(0.28f), y(0.28f), x(0.72f), y(0.72f), paint)
                canvas.drawLine(x(0.72f), y(0.28f), x(0.28f), y(0.72f), paint)
            }
            Glyph.SPEAKER -> {
                path.moveTo(x(0.14f), y(0.40f))
                path.lineTo(x(0.28f), y(0.40f))
                path.lineTo(x(0.46f), y(0.24f))
                path.lineTo(x(0.46f), y(0.76f))
                path.lineTo(x(0.28f), y(0.60f))
                path.lineTo(x(0.14f), y(0.60f))
                path.close()
                canvas.drawPath(path, fillPaint)
                canvas.drawPath(path, paint)
                rect.set(x(0.46f) - s * 0.14f, y(0.50f) - s * 0.14f, x(0.46f) + s * 0.14f, y(0.50f) + s * 0.14f)
                canvas.drawArc(rect, -45f, 90f, false, paint)
                rect.set(x(0.46f) - s * 0.28f, y(0.50f) - s * 0.28f, x(0.46f) + s * 0.28f, y(0.50f) + s * 0.28f)
                canvas.drawArc(rect, -50f, 100f, false, paint)
            }
            Glyph.FLAME -> {
                path.moveTo(x(0.50f), y(0.10f))
                path.cubicTo(x(0.62f), y(0.28f), x(0.80f), y(0.40f), x(0.78f), y(0.62f))
                path.cubicTo(x(0.76f), y(0.80f), x(0.64f), y(0.90f), x(0.50f), y(0.90f))
                path.cubicTo(x(0.36f), y(0.90f), x(0.22f), y(0.80f), x(0.22f), y(0.62f))
                path.cubicTo(x(0.22f), y(0.48f), x(0.30f), y(0.40f), x(0.36f), y(0.33f))
                path.cubicTo(x(0.38f), y(0.45f), x(0.44f), y(0.50f), x(0.48f), y(0.50f))
                path.cubicTo(x(0.44f), y(0.36f), x(0.45f), y(0.22f), x(0.50f), y(0.10f))
                path.close()
                canvas.drawPath(path, fillPaint)
            }
            Glyph.TROPHY -> {
                path.moveTo(x(0.30f), y(0.16f))
                path.lineTo(x(0.70f), y(0.16f))
                path.lineTo(x(0.70f), y(0.38f))
                path.cubicTo(x(0.70f), y(0.54f), x(0.60f), y(0.60f), x(0.50f), y(0.60f))
                path.cubicTo(x(0.40f), y(0.60f), x(0.30f), y(0.54f), x(0.30f), y(0.38f))
                path.close()
                canvas.drawPath(path, paint)
                path2.moveTo(x(0.30f), y(0.22f))
                path2.quadTo(x(0.14f), y(0.22f), x(0.16f), y(0.34f))
                path2.quadTo(x(0.18f), y(0.44f), x(0.32f), y(0.45f))
                path2.moveTo(x(0.70f), y(0.22f))
                path2.quadTo(x(0.86f), y(0.22f), x(0.84f), y(0.34f))
                path2.quadTo(x(0.82f), y(0.44f), x(0.68f), y(0.45f))
                canvas.drawPath(path2, paint)
                canvas.drawLine(x(0.50f), y(0.60f), x(0.50f), y(0.74f), paint)
                rect.set(x(0.34f), y(0.74f), x(0.66f), y(0.86f))
                canvas.drawRoundRect(rect, s * 0.04f, s * 0.04f, paint)
            }
            Glyph.SHUFFLE -> {
                path.moveTo(x(0.14f), y(0.32f))
                path.lineTo(x(0.32f), y(0.32f))
                path.cubicTo(x(0.52f), y(0.32f), x(0.50f), y(0.68f), x(0.70f), y(0.68f))
                path.lineTo(x(0.84f), y(0.68f))
                path.moveTo(x(0.14f), y(0.68f))
                path.lineTo(x(0.32f), y(0.68f))
                path.cubicTo(x(0.52f), y(0.68f), x(0.50f), y(0.32f), x(0.70f), y(0.32f))
                path.lineTo(x(0.84f), y(0.32f))
                path.moveTo(x(0.74f), y(0.22f))
                path.lineTo(x(0.84f), y(0.32f))
                path.lineTo(x(0.74f), y(0.42f))
                path.moveTo(x(0.74f), y(0.58f))
                path.lineTo(x(0.84f), y(0.68f))
                path.lineTo(x(0.74f), y(0.78f))
                canvas.drawPath(path, paint)
            }
            Glyph.SORT -> {
                canvas.drawLine(x(0.16f), y(0.28f), x(0.56f), y(0.28f), paint)
                canvas.drawLine(x(0.16f), y(0.50f), x(0.48f), y(0.50f), paint)
                canvas.drawLine(x(0.16f), y(0.72f), x(0.38f), y(0.72f), paint)
                canvas.drawLine(x(0.74f), y(0.20f), x(0.74f), y(0.80f), paint)
                path.moveTo(x(0.63f), y(0.68f))
                path.lineTo(x(0.74f), y(0.80f))
                path.lineTo(x(0.85f), y(0.68f))
                canvas.drawPath(path, paint)
            }
            Glyph.CARDS -> {
                rect.set(x(0.16f), y(0.32f), x(0.70f), y(0.84f))
                canvas.drawRoundRect(rect, s * 0.09f, s * 0.09f, paint)
                path.moveTo(x(0.32f), y(0.32f))
                path.lineTo(x(0.32f), y(0.24f))
                path.quadTo(x(0.32f), y(0.16f), x(0.40f), y(0.16f))
                path.lineTo(x(0.76f), y(0.16f))
                path.quadTo(x(0.84f), y(0.16f), x(0.84f), y(0.24f))
                path.lineTo(x(0.84f), y(0.60f))
                path.quadTo(x(0.84f), y(0.68f), x(0.76f), y(0.68f))
                path.lineTo(x(0.70f), y(0.68f))
                canvas.drawPath(path, paint)
            }
            Glyph.SUN -> {
                canvas.drawCircle(x(0.50f), y(0.50f), s * 0.15f, paint)
                for (i in 0 until 8) {
                    val ang = Math.toRadians(i * 45.0)
                    val c = Math.cos(ang).toFloat()
                    val sn = Math.sin(ang).toFloat()
                    canvas.drawLine(
                        x(0.50f) + c * s * 0.27f, y(0.50f) + sn * s * 0.27f,
                        x(0.50f) + c * s * 0.37f, y(0.50f) + sn * s * 0.37f,
                        paint,
                    )
                }
            }
            Glyph.MOON -> {
                path.addCircle(x(0.48f), y(0.52f), s * 0.32f, Path.Direction.CW)
                path2.addCircle(x(0.68f), y(0.36f), s * 0.27f, Path.Direction.CW)
                path.op(path2, Path.Op.DIFFERENCE)
                canvas.drawPath(path, fillPaint)
            }
            Glyph.ARROW_RIGHT -> {
                canvas.drawLine(x(0.20f), y(0.50f), x(0.80f), y(0.50f), paint)
                path.moveTo(x(0.58f), y(0.28f))
                path.lineTo(x(0.80f), y(0.50f))
                path.lineTo(x(0.58f), y(0.72f))
                canvas.drawPath(path, paint)
            }
        }
    }
}

/**
 * iOS Settings-style rounded-square badge hosting a crisp vector glyph.
 * soft = tinted translucent glass (accent glyph); solid = luminous filled squircle (white glyph).
 */
fun Context.buildIconBadge(glyph: Glyph, accentColor: Int, sizeDp: Int = 34, solid: Boolean = false): FrameLayout {
    val dark = isDarkTheme()
    val badge = FrameLayout(this).apply {
        background = if (solid) {
            GradientDrawable(
                GradientDrawable.Orientation.TL_BR,
                intArrayOf(blendWithWhite(accentColor, 0.22f), accentColor),
            ).apply {
                cornerRadius = dpf(sizeDp * 0.30f)
                setStroke(dp(1), 0x40FFFFFF)
            }
        } else {
            GradientDrawable(
                GradientDrawable.Orientation.TL_BR,
                intArrayOf(
                    adjustAlpha(accentColor, if (dark) 0.28f else 0.16f),
                    adjustAlpha(accentColor, if (dark) 0.14f else 0.08f),
                ),
            ).apply {
                cornerRadius = dpf(sizeDp * 0.30f)
                setStroke(dp(1), adjustAlpha(accentColor, if (dark) 0.30f else 0.18f))
            }
        }
    }
    val iconSize = dp((sizeDp * 0.58f).toInt())
    badge.addView(
        VectorGlyphView(this, glyph, if (solid) Color.WHITE else accentColor, 1.85f),
        FrameLayout.LayoutParams(iconSize, iconSize, Gravity.CENTER),
    )
    badge.layoutParams = FrameLayout.LayoutParams(dp(sizeDp), dp(sizeDp))
    return badge
}

/**
 * Compact capsule label: crisp vector glyph + bold text (replaces "⚡ 12 天" style emoji strings).
 */
class GlyphLabelPill(
    context: Context,
    initialGlyph: Glyph,
    initialColor: Int,
    textSp: Float = 13f,
    iconDp: Int = 14,
) : LinearLayout(context) {

    val icon: VectorGlyphView = VectorGlyphView(context, initialGlyph, initialColor, 2f)
    val label: TextView = TextView(context).apply {
        setTextSize(TypedValue.COMPLEX_UNIT_SP, textSp)
        typeface = Typeface.DEFAULT_BOLD
        includeFontPadding = false
        setTextColor(initialColor)
    }

    init {
        orientation = LinearLayout.HORIZONTAL
        gravity = Gravity.CENTER_VERTICAL
        addView(icon, LinearLayout.LayoutParams(context.dp(iconDp), context.dp(iconDp)))
        addView(
            label,
            LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
                marginStart = context.dp(6)
            },
        )
    }

    fun bind(glyph: Glyph, text: CharSequence, iconColor: Int, textColor: Int = iconColor) {
        icon.glyph = glyph
        icon.tint = iconColor
        label.text = text
        label.setTextColor(textColor)
    }
}
