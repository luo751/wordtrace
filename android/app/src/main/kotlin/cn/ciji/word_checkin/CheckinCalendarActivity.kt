package cn.ciji.word_checkin

import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast
import androidx.appcompat.app.AppCompatActivity
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import java.util.Calendar
import java.util.Locale

class CheckinCalendarActivity : AppCompatActivity() {

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private lateinit var repo: WordRepository

    private var calMonth: Calendar = Calendar.getInstance().apply { set(Calendar.DAY_OF_MONTH, 1) }
    private var selectedDateKey: String = WordRepository.todayKey()

    private lateinit var streakTv: TextView
    private lateinit var totalTv: TextView
    private lateinit var monthTv: TextView
    private lateinit var gridHost: LinearLayout
    private lateinit var detailTitleTv: TextView
    private lateinit var detailSubTv: TextView
    private lateinit var noteInput: EditText

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        configureEdgeToEdge()
        repo = WordRepository.get(this)

        val root = AuroraBackgroundView(this)
        val scroll = ScrollView(this).apply { isVerticalScrollBarEnabled = false }
        val col = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(0, 0, 0, dp(28))
        }
        col.addView(buildBackHeader("学习打卡", "每一天的积累都清晰可见"))

        val body = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(18), dp(4), dp(18), 0)
        }

        // Top 2 cards (vector glyphs, no emojis)
        val statRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        statRow.addView(buildTopStat(Glyph.FLAME, "连续打卡", AppColors.AMBER) { streakTv = it }, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f).apply { marginEnd = dp(10) })
        statRow.addView(buildTopStat(Glyph.CALENDAR, "累计打卡", AppColors.PRIMARY) { totalTv = it }, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        body.addView(statRow)

        // Calendar Card
        val calCard = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = liquidGlassSurface(24f)
            setPadding(dp(14), dp(16), dp(14), dp(16))
        }
        val navRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(6), 0, dp(6), dp(10))
        }
        val prev = glassCircleButton(Glyph.BACK, textPrimary(), 34) {
            calMonth.add(Calendar.MONTH, -1)
            renderCalendar()
        }
        monthTv = TextView(this).apply {
            gravity = Gravity.CENTER
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(textPrimary())
        }
        val next = glassCircleButton(Glyph.CHEVRON, textPrimary(), 34) {
            calMonth.add(Calendar.MONTH, 1)
            renderCalendar()
        }
        navRow.addView(prev, LinearLayout.LayoutParams(dp(34), dp(34)))
        navRow.addView(monthTv, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        navRow.addView(next, LinearLayout.LayoutParams(dp(34), dp(34)))
        calCard.addView(navRow)

        gridHost = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        calCard.addView(gridHost)
        body.addView(
            calCard,
            LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
                topMargin = dp(14)
            },
        )

        // Selected Date Detail + Note
        val detailCard = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = liquidGlassSurface(24f)
            setPadding(dp(18), dp(16), dp(18), dp(16))
        }
        detailTitleTv = TextView(this).apply {
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(textPrimary())
        }
        detailSubTv = TextView(this).apply {
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
            setTextColor(textSub())
            setPadding(0, dp(4), 0, dp(10))
        }
        noteInput = EditText(this).apply {
            hint = "写一句当天的学习心得…"
            setHintTextColor(textSub())
            setTextColor(textPrimary())
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            background = glassCardDrawable(14f)
            setPadding(dp(12), dp(10), dp(12), dp(10))
        }
        val saveBtn = TextView(this).apply {
            text = "保存打卡日记"
            gravity = Gravity.CENTER
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(Color.WHITE)
            background = glassPillDrawable(AppColors.PRIMARY, filled = true)
            setPadding(0, dp(11), 0, dp(11))
            attachPressBounce {
                scope.launch {
                    repo.saveDailyNote(selectedDateKey, noteInput.text.toString())
                    Toast.makeText(this@CheckinCalendarActivity, "已保存日记", Toast.LENGTH_SHORT).show()
                }
            }
        }
        detailCard.addView(detailTitleTv)
        detailCard.addView(detailSubTv)
        detailCard.addView(noteInput)
        detailCard.addView(
            saveBtn,
            LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
                topMargin = dp(10)
            },
        )
        body.addView(
            detailCard,
            LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
                topMargin = dp(14)
            },
        )

        col.addView(body)
        scroll.addView(col)
        val pageHost = FrameLayout(this)
        pageHost.addView(scroll, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        root.addView(pageHost, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        ViewCompat.setOnApplyWindowInsetsListener(root) { _, insets ->
            val sys = insets.getInsets(WindowInsetsCompat.Type.systemBars())
            pageHost.setPadding(0, sys.top, 0, sys.bottom)
            insets
        }
        setContentView(root)
        renderAll()
    }

    override fun onDestroy() {
        scope.cancel()
        super.onDestroy()
    }

    private fun buildTopStat(glyph: Glyph, label: String, tint: Int, bind: (TextView) -> Unit): LinearLayout {
        val box = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = liquidGlassSurface(22f, tint)
            setPadding(dp(16), dp(14), dp(16), dp(14))
        }
        val titleRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        titleRow.addView(VectorGlyphView(this, glyph, tint, 2f), LinearLayout.LayoutParams(dp(15), dp(15)))
        titleRow.addView(
            TextView(this).apply {
                text = label
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
                typeface = Fonts.medium
                setTextColor(textSub())
                setPadding(dp(6), 0, 0, 0)
            },
        )
        box.addView(titleRow)
        val v = TextView(this).apply {
            text = "0 天"
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 24f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(textPrimary())
            setPadding(0, dp(6), 0, 0)
        }
        bind(v)
        box.addView(v)
        return box
    }

    private fun renderAll() {
        streakTv.text = "${repo.streakDays} 天"
        totalTv.text = "${repo.totalCheckinDays} 天"
        renderCalendar()
        renderDetail()
    }

    private fun renderCalendar() {
        val y = calMonth.get(Calendar.YEAR)
        val m = calMonth.get(Calendar.MONTH) + 1
        monthTv.text = "${y}年 ${m}月"
        gridHost.removeAllViews()

        val weekHeader = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        for (d in arrayOf("一", "二", "三", "四", "五", "六", "日")) {
            weekHeader.addView(
                TextView(this).apply {
                    text = d
                    gravity = Gravity.CENTER
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
                    setTextColor(textSub())
                    setPadding(0, dp(4), 0, dp(8))
                },
                LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f),
            )
        }
        gridHost.addView(weekHeader)

        val firstDay = (calMonth.clone() as Calendar).apply { set(Calendar.DAY_OF_MONTH, 1) }
        val offset = (firstDay.get(Calendar.DAY_OF_WEEK) + 5) % 7
        val daysInMonth = firstDay.getActualMaximum(Calendar.DAY_OF_MONTH)
        val totalCells = ((offset + daysInMonth + 6) / 7) * 7
        val today = WordRepository.todayKey()

        var cellIdx = 0
        while (cellIdx < totalCells) {
            val row = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
            for (c in 0 until 7) {
                val day = cellIdx - offset + 1
                if (day in 1..daysInMonth) {
                    val key = String.format(Locale.US, "%04d-%02d-%02d", y, m, day)
                    val checked = repo.recordsByDate[key]?.checkedIn == true
                    val selected = key == selectedDateKey
                    val isToday = key == today
                    val tv = TextView(this).apply {
                        text = "$day"
                        gravity = Gravity.CENTER
                        setTextSize(TypedValue.COMPLEX_UNIT_SP, 13.5f)
                        typeface = if (checked || selected || isToday) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
                        setTextColor(if (checked) Color.WHITE else textPrimary())
                        background = GradientDrawable().apply {
                            setColor(if (checked) 0xFF60A5FA.toInt() else Color.TRANSPARENT)
                            cornerRadius = dpf(12f)
                            if (selected) setStroke(dp(2), AppColors.AMBER)
                            else if (isToday) setStroke(dp(1), AppColors.PRIMARY)
                        }
                        setOnClickListener {
                            selectedDateKey = key
                            renderCalendar()
                            renderDetail()
                        }
                    }
                    row.addView(tv, LinearLayout.LayoutParams(0, dp(38), 1f).apply { setMargins(dp(3), dp(3), dp(3), dp(3)) })
                } else {
                    row.addView(View(this), LinearLayout.LayoutParams(0, dp(38), 1f))
                }
                cellIdx++
            }
            gridHost.addView(row)
        }
    }

    private fun renderDetail() {
        val rec = repo.recordsByDate[selectedDateKey]
        detailTitleTv.text = if (selectedDateKey == WordRepository.todayKey()) "今天 ($selectedDateKey)" else selectedDateKey
        detailSubTv.text = if (rec != null) {
            "新学 ${rec.studiedCount} 词 · 复习 ${rec.reviewedCount} 词 · ${if (rec.checkedIn) "已打卡" else "未打卡"}"
        } else {
            "当日暂无学习记录"
        }
        noteInput.setText(rec?.note ?: "")
    }
}
