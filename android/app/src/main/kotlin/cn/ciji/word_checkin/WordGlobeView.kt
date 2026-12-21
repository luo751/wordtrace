package cn.ciji.word_checkin

import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RadialGradient
import android.graphics.Shader
import android.graphics.Typeface
import android.view.MotionEvent
import android.view.View
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.sqrt

/**
 * Interactive 3D Crystal Icosahedron + Orbiting Word Globe in pure Android Canvas.
 * - Unlimited 360-degree rotation via 3x3 incremental orthogonal rotation matrix (zero gimbal lock).
 * - Seamless center-to-home zoom-in launch animation (launchProgress 0 -> 1).
 * - Auto-sleep after ~3s coasting -> 0% idle CPU/GPU power drain.
 */
class WordGlobeView(context: Context) : View(context) {

    private data class Vec3(val x: Float, val y: Float, val z: Float)

    private class Mat3(
        val m00: Float, val m01: Float, val m02: Float,
        val m10: Float, val m11: Float, val m12: Float,
        val m20: Float, val m21: Float, val m22: Float,
    ) {
        fun transform(v: Vec3) = Vec3(
            m00 * v.x + m01 * v.y + m02 * v.z,
            m10 * v.x + m11 * v.y + m12 * v.z,
            m20 * v.x + m21 * v.y + m22 * v.z,
        )

        fun multiply(o: Mat3) = Mat3(
            m00 * o.m00 + m01 * o.m10 + m02 * o.m20,
            m00 * o.m01 + m01 * o.m11 + m02 * o.m21,
            m00 * o.m02 + m01 * o.m12 + m02 * o.m22,
            m10 * o.m00 + m11 * o.m10 + m12 * o.m20,
            m10 * o.m01 + m11 * o.m11 + m12 * o.m21,
            m10 * o.m02 + m11 * o.m12 + m12 * o.m22,
            m20 * o.m00 + m21 * o.m10 + m22 * o.m20,
            m20 * o.m01 + m21 * o.m11 + m22 * o.m21,
            m20 * o.m02 + m21 * o.m12 + m22 * o.m22,
        )

        fun orthonormalized(): Mat3 {
            val l0 = sqrt(m00 * m00 + m10 * m10 + m20 * m20).coerceAtLeast(1e-6f)
            val c0x = m00 / l0; val c0y = m10 / l0; val c0z = m20 / l0
            val dot01 = c0x * m01 + c0y * m11 + c0z * m21
            var c1x = m01 - dot01 * c0x; var c1y = m11 - dot01 * c0y; var c1z = m21 - dot01 * c0z
            val l1 = sqrt(c1x * c1x + c1y * c1y + c1z * c1z).coerceAtLeast(1e-6f)
            c1x /= l1; c1y /= l1; c1z /= l1
            val c2x = c0y * c1z - c0z * c1y
            val c2y = c0z * c1x - c0x * c1z
            val c2z = c0x * c1y - c0y * c1x
            return Mat3(c0x, c1x, c2x, c0y, c1y, c2y, c0z, c1z, c2z)
        }

        companion object {
            fun fromEuler(rx: Float, ry: Float): Mat3 {
                val cx = cos(rx); val sx = sin(rx)
                val cy = cos(ry); val sy = sin(ry)
                return Mat3(
                    cy, 0f, sy,
                    sx * sy, cx, -sx * cy,
                    -cx * sy, sx, cx * cy,
                )
            }
        }
    }

    private val icoVerts: List<Vec3>
    private val icoEdges: List<Pair<Int, Int>>
    private val icoFaces: List<Triple<Int, Int, Int>>

    init {
        val phi = ((1.0 + sqrt(5.0)) / 2.0).toFloat()
        val raw = listOf(
            Vec3(-1f, phi, 0f), Vec3(1f, phi, 0f), Vec3(-1f, -phi, 0f), Vec3(1f, -phi, 0f),
            Vec3(0f, -1f, phi), Vec3(0f, 1f, phi), Vec3(0f, -1f, -phi), Vec3(0f, 1f, -phi),
            Vec3(phi, 0f, -1f), Vec3(phi, 0f, 1f), Vec3(-phi, 0f, -1f), Vec3(-phi, 0f, 1f),
        )
        icoVerts = raw.map { v ->
            val l = sqrt(v.x * v.x + v.y * v.y + v.z * v.z)
            Vec3(v.x / l, v.y / l, v.z / l)
        }
        val edges = ArrayList<Pair<Int, Int>>()
        for (i in icoVerts.indices) {
            for (j in i + 1 until icoVerts.size) {
                val a = icoVerts[i]; val b = icoVerts[j]
                val d = sqrt((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y) + (a.z - b.z) * (a.z - b.z))
                if (d < 1.15f) edges.add(i to j)
            }
        }
        icoEdges = edges
        icoFaces = listOf(
            Triple(0, 11, 5), Triple(0, 5, 1), Triple(0, 1, 7), Triple(0, 7, 10), Triple(0, 10, 11),
            Triple(1, 5, 9), Triple(5, 11, 4), Triple(11, 10, 2), Triple(10, 7, 6), Triple(7, 1, 8),
            Triple(3, 9, 4), Triple(3, 4, 2), Triple(3, 2, 6), Triple(3, 6, 8), Triple(3, 8, 9),
            Triple(4, 9, 5), Triple(2, 4, 11), Triple(6, 2, 10), Triple(8, 6, 7), Triple(9, 8, 1),
        )
    }

    var words: List<WordEntry> = emptyList()
        set(value) {
            field = value
            wordSpheres = buildSpherePoints(value.size)
            invalidate()
        }

    var onTapWord: ((WordEntry) -> Unit)? = null
    var onDoubleTapRefresh: (() -> Unit)? = null

    var launchProgress: Float = 1f
        set(value) {
            field = value.coerceIn(0f, 1f)
            invalidate()
        }
    var isLaunching: Boolean = false
        set(value) {
            val finished = field && !value
            field = value
            if (finished) {
                coastFrames = 0
                wakeUp(vy = 0.012f, vx = 0.0015f)
            }
        }

    // Exact screen coordinates & radius captured from Android 12+ SplashScreen iconView
    private var launchOriginScreenX: Float? = null
    private var launchOriginScreenY: Float? = null
    private var launchStartCoreRadius: Float? = null

    fun setLaunchOrigin(screenX: Float, screenY: Float, coreRadiusPx: Float) {
        launchOriginScreenX = screenX
        launchOriginScreenY = screenY
        launchStartCoreRadius = coreRadiusPx
        invalidate()
    }

    private var wordSpheres: List<Vec3> = emptyList()
    private var rot: Mat3 = Mat3.fromEuler(0.32f, 0.45f)
    private var velX = 0.002f
    private var velY = 0.016f
    private var orthoCounter = 0
    private var coastFrames = 0
    private var dragging = false
    private var animating = false

    private var downX = 0f
    private var downY = 0f
    private var lastX = 0f
    private var lastY = 0f
    private var movedDist = 0f
    private var lastTapTime = 0L

    private data class WordHit(val entry: WordEntry, val x: Float, val y: Float, val depth: Float)
    private val lastHits = ArrayList<WordHit>()

    private val glowPaint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val ringPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE }
    private val facePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.FILL }
    private val edgePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeCap = Paint.Cap.ROUND }
    private val dotPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.FILL }
    private val textPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { textAlign = Paint.Align.CENTER }
    private val facePath = Path()

    private val frameRunnable = object : Runnable {
        override fun run() {
            if (!animating) return
            if (!dragging) {
                if (isLaunching) {
                    applyIncrementalRotation(0.004f, 0.022f)
                } else {
                    coastFrames++
                    if (coastFrames <= 165) {
                        velX *= 0.992f
                        velY *= 0.992f
                    } else {
                        velX *= 0.92f
                        velY *= 0.92f
                    }
                    applyIncrementalRotation(velX, velY)
                    if (coastFrames > 180 && abs(velX) < 0.0005f && abs(velY) < 0.0005f) {
                        velX = 0f
                        velY = 0f
                        animating = false
                        invalidate()
                        return
                    }
                }
                invalidate()
            }
            if (animating) postOnAnimation(this)
        }
    }

    private fun buildSpherePoints(n: Int): List<Vec3> {
        if (n <= 0) return emptyList()
        val golden = (Math.PI * (3.0 - sqrt(5.0))).toFloat()
        return List(n) { i ->
            val y = 1f - (i.toFloat() / max(1, n - 1)) * 2f
            val r = sqrt(max(0f, 1f - y * y))
            val t = golden * i
            Vec3(cos(t) * r, y * 0.84f, sin(t) * r)
        }
    }

    fun wakeUp(vy: Float? = null, vx: Float? = null) {
        coastFrames = 0
        if (vy != null) velY = vy
        if (vx != null) velX = vx
        if (!animating) {
            animating = true
            postOnAnimation(frameRunnable)
        }
    }

    private fun applyIncrementalRotation(dx: Float, dy: Float) {
        rot = Mat3.fromEuler(dx, dy).multiply(rot)
        orthoCounter++
        if (orthoCounter >= 60) {
            orthoCounter = 0
            rot = rot.orthonormalized()
        }
    }

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        wakeUp(vy = 0.018f, vx = 0.003f)
    }

    override fun onDetachedFromWindow() {
        animating = false
        removeCallbacks(frameRunnable)
        super.onDetachedFromWindow()
    }

    override fun onTouchEvent(event: MotionEvent): Boolean {
        if (launchProgress < 0.85f) return false
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                dragging = true
                downX = event.x; downY = event.y
                lastX = event.x; lastY = event.y
                movedDist = 0f
                parent?.requestDisallowInterceptTouchEvent(true)
                return true
            }
            MotionEvent.ACTION_MOVE -> {
                val dx = event.x - lastX
                val dy = event.y - lastY
                movedDist += hypot(dx, dy)
                lastX = event.x; lastY = event.y
                applyIncrementalRotation(dy * 0.009f, -dx * 0.009f)
                velX = (dy * 0.006f).coerceIn(-0.06f, 0.06f)
                velY = (-dx * 0.006f).coerceIn(-0.06f, 0.06f)
                invalidate()
                return true
            }
            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                dragging = false
                if (movedDist < context.dpf(10f) && event.actionMasked == MotionEvent.ACTION_UP) {
                    val hit = lastHits.asReversed().firstOrNull {
                        hypot(it.x - event.x, it.y - event.y) < context.dpf(38f)
                    }
                    if (hit != null) {
                        onTapWord?.invoke(hit.entry)
                    } else {
                        val now = System.currentTimeMillis()
                        if (now - lastTapTime < 320L) {
                            onDoubleTapRefresh?.invoke()
                            wakeUp(vy = 0.022f, vx = 0.004f)
                        }
                        lastTapTime = now
                    }
                } else {
                    wakeUp()
                }
                return true
            }
        }
        return super.onTouchEvent(event)
    }

    override fun onDraw(canvas: Canvas) {
        val w = width.toFloat()
        val h = height.toFloat()
        if (w <= 0f || h <= 0f) return

        val dark = context.isDarkTheme()
        val primary = if (dark) 0xFF7CC4FF.toInt() else 0xFF1D4ED8.toInt()
        val accent = if (dark) 0xFF38BDF8.toInt() else 0xFF2563EB.toInt()

        val p = launchProgress
        val wordsOpacity = ((p - 0.56f) / 0.44f).coerceIn(0f, 1f)
        val spread = 0.52f + 0.48f * (1f - (1f - wordsOpacity) * (1f - wordsOpacity) * (1f - wordsOpacity))

        val homeX = w * 0.5f
        val homeY = h * 0.48f
        val loc = IntArray(2)
        getLocationOnScreen(loc)
        val startX = (launchOriginScreenX ?: (resources.displayMetrics.widthPixels * 0.5f)) - loc[0]
        val startY = (launchOriginScreenY ?: (resources.displayMetrics.heightPixels * 0.5f)) - loc[1]
        val cx = startX + (homeX - startX) * p
        val cy = startY + (homeY - startY) * p

        val baseRadius = min(w, h) * 0.41f
        val targetCoreRadius = baseRadius * 0.48f
        val startCore = launchStartCoreRadius ?: (targetCoreRadius * 0.44f)
        val coreRadius = startCore + (targetCoreRadius - startCore) * p
        val globeRadius = baseRadius * 1.04f * (coreRadius / targetCoreRadius.coerceAtLeast(1f))

        // Soft luminous halo behind 3D crystal
        glowPaint.shader = RadialGradient(
            cx, cy, coreRadius * 1.9f,
            adjustAlpha(accent, if (dark) 0.24f else 0.16f),
            0x00000000,
            Shader.TileMode.CLAMP,
        )
        canvas.drawCircle(cx, cy, coreRadius * 1.9f, glowPaint)

        // Subtle orbital ring
        ringPaint.strokeWidth = context.dpf(1f)
        ringPaint.color = adjustAlpha(primary, (if (dark) 0.16f else 0.10f) * wordsOpacity)
        canvas.drawCircle(cx, cy, globeRadius * 0.96f, ringPaint)

        // Project 3D crystal icosahedron
        val projCore = icoVerts.map { v ->
            val r = rot.transform(v)
            val persp = 2.6f / (2.6f - r.z * 0.55f)
            Triple(cx + r.x * coreRadius * persp, cy + r.y * coreRadius * persp, r.z)
        }

        // Translucent crystal faces sorted back-to-front
        val sortedFaces = icoFaces.map { f ->
            val zAvg = (projCore[f.first].third + projCore[f.second].third + projCore[f.third].third) / 3f
            f to zAvg
        }.sortedBy { it.second }

        for ((f, z) in sortedFaces) {
            val a = projCore[f.first]; val b = projCore[f.second]; val c = projCore[f.third]
            val depth = ((z + 1f) * 0.5f).coerceIn(0f, 1f)
            facePath.reset()
            facePath.moveTo(a.first, a.second)
            facePath.lineTo(b.first, b.second)
            facePath.lineTo(c.first, c.second)
            facePath.close()
            facePaint.color = adjustAlpha(
                if (dark) 0xFF38BDF8.toInt() else 0xFF60A5FA.toInt(),
                (0.05f + 0.13f * depth),
            )
            canvas.drawPath(facePath, facePaint)
        }

        // Crystal edges
        for ((i, j) in icoEdges) {
            val a = projCore[i]; val b = projCore[j]
            val depth = (((a.third + b.third) * 0.5f + 1f) * 0.5f).coerceIn(0f, 1f)
            edgePaint.strokeWidth = context.dpf(0.8f + 0.9f * depth)
            edgePaint.color = adjustAlpha(primary, 0.22f + 0.52f * depth)
            canvas.drawLine(a.first, a.second, b.first, b.second, edgePaint)
        }

        // Crystal vertices
        for ((vx, vy, vz) in projCore) {
            val depth = ((vz + 1f) * 0.5f).coerceIn(0f, 1f)
            dotPaint.color = adjustAlpha(if (dark) Color.WHITE else accent, 0.35f + 0.6f * depth)
            canvas.drawCircle(vx, vy, context.dpf(1.8f + 1.5f * depth), dotPaint)
        }

        // Orbiting 3D Words
        lastHits.clear()
        if (wordsOpacity > 0.01f && words.isNotEmpty()) {
            val hits = ArrayList<WordHit>(words.size)
            for (i in words.indices) {
                val sp = wordSpheres.getOrNull(i) ?: continue
                val r = rot.transform(sp)
                val persp = 2.6f / (2.6f - r.z)
                val px = cx + r.x * globeRadius * spread * persp
                val py = cy + r.y * globeRadius * spread * persp
                hits.add(WordHit(words[i], px, py, r.z))
            }
            hits.sortBy { it.depth }
            lastHits.addAll(hits)

            // Faint constellation lines between front words
            edgePaint.strokeWidth = context.dpf(0.75f)
            for (i in hits.indices) {
                val a = hits[i]
                val b = hits[(i + 1) % hits.size]
                edgePaint.color = adjustAlpha(primary, 0.10f * wordsOpacity)
                canvas.drawLine(a.x, a.y, b.x, b.y, edgePaint)
            }

            for (item in hits) {
                val depth = ((item.depth + 1f) * 0.5f).coerceIn(0f, 1f)
                val alpha = (0.18f + 0.82f * depth) * wordsOpacity
                val spSize = 11f + 7.5f * depth
                textPaint.textSize = spSize * resources.displayMetrics.scaledDensity
                textPaint.typeface = if (depth > 0.55f) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
                textPaint.color = adjustAlpha(if (dark) 0xFFE2E8F0.toInt() else 0xFF1E3A8A.toInt(), alpha)
                canvas.drawText(item.entry.word, item.x, item.y, textPaint)

                dotPaint.color = adjustAlpha(accent, alpha * 0.85f)
                canvas.drawCircle(item.x, item.y + context.dpf(6f), context.dpf(1.6f + 1.1f * depth), dotPaint)
            }
        }
    }
}
