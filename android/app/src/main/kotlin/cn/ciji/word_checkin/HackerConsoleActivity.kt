package cn.ciji.word_checkin

import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.text.InputType
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import androidx.appcompat.app.AppCompatActivity
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/**
 * Cyber Obsidian Hidden Hacker Console (Full Chinese UI).
 * - Embedded interactive custom marked calendar (green checkmarks on checked-in dates).
 * - Consistent non-contradictory sync engine for streak, total check-ins, learned words, and date toggle.
 */
class HackerConsoleActivity : AppCompatActivity() {

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private lateinit var repo: WordRepository

    private var calMonth: Calendar = Calendar.getInstance().apply { set(Calendar.DAY_OF_MONTH, 1) }
    private var selectedDateKey: String = WordRepository.todayKey()

    private lateinit var statLineTv: TextView
    private lateinit var monthTitleTv: TextView
    private lateinit var calGridHost: LinearLayout
    private lateinit var selectedDateTv: TextView
    private lateinit var logTv: TextView
    private val logs = ArrayList<String>()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        configureEdgeToEdge(forceDarkIcons = false)
        repo = WordRepository.get(this)

        val root = FrameLayout(this).apply { setBackgroundColor(AppColors.HACK_BG) }
        val scroll = ScrollView(this).apply { isVerticalScrollBarEnabled = false }
        val col = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(16), dp(12), dp(16), dp(28))
        }

        // Top Bar
        val topRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(0, 0, 0, dp(12))
        }
        val exitBtn = TextView(this).apply {
            text = "退出后台"
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(AppColors.HACK_GREEN)
            background = cyberCard(12f)
            setPadding(dp(12), dp(8), dp(12), dp(8))
            setOnClickListener { finish() }
        }
        val titleCol = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(12), 0, dp(8), 0)
        }
        titleCol.addView(
            TextView(this).apply {
                text = "词迹 · 黑客控制后台"
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 18f)
                typeface = Typeface.DEFAULT_BOLD
                setTextColor(AppColors.HACK_GREEN)
            },
        )
        titleCol.addView(
            TextView(this).apply {
                text = "自动联动同步 · 保证全部数据严丝合缝"
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 11.5f)
                setTextColor(0xAA00E676.toInt())
            },
        )
        topRow.addView(exitBtn)
        topRow.addView(titleCol, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        col.addView(topRow)

        // Live Telemetry Strip
        statLineTv = TextView(this).apply {
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
            typeface = Typeface.MONOSPACE
            setTextColor(AppColors.HACK_CYAN)
            background = cyberCard(16f)
            setPadding(dp(14), dp(12), dp(14), dp(12))
        }
        col.addView(
            statLineTv,
            LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
                bottomMargin = dp(14)
            },
        )

        // 1. Embedded Marked Calendar Card
        val calCard = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = cyberCard(18f)
            setPadding(dp(14), dp(14), dp(14), dp(14))
        }
        calCard.addView(
            TextView(this).apply {
                text = "📅 指定日期打卡操控（绿色 ✓ 表示已打卡）"
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 13.5f)
                typeface = Typeface.DEFAULT_BOLD
                setTextColor(AppColors.HACK_GREEN)
            },
        )
        val navRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(0, dp(10), 0, dp(8))
        }
        val prevBtn = cyberSmallBtn("‹ 上月") {
            calMonth.add(Calendar.MONTH, -1)
            renderCalendar()
        }
        monthTitleTv = TextView(this).apply {
            gravity = Gravity.CENTER
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(Color.WHITE)
        }
        val nextBtn = cyberSmallBtn("下月 ›") {
            calMonth.add(Calendar.MONTH, 1)
            renderCalendar()
        }
        navRow.addView(prevBtn)
        navRow.addView(monthTitleTv, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        navRow.addView(nextBtn)
        calCard.addView(navRow)

        calGridHost = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        calCard.addView(calGridHost)

        selectedDateTv = TextView(this).apply {
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
            setTextColor(AppColors.HACK_CYAN)
            setPadding(0, dp(10), 0, dp(8))
        }
        calCard.addView(selectedDateTv)

        val dateBtnRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        val markBtn = cyberActionBtn("✓ 设为已打卡", true) {
            scope.launch {
                val msg = repo.hackSetConsistentDateCheckin(selectedDateKey, true)
                appendLog(msg)
                refreshUi()
            }
        }
        val unmarkBtn = cyberActionBtn("✕ 取消打卡", false) {
            scope.launch {
                val msg = repo.hackSetConsistentDateCheckin(selectedDateKey, false)
                appendLog(msg)
                refreshUi()
            }
        }
        dateBtnRow.addView(markBtn, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f).apply { marginEnd = dp(8) })
        dateBtnRow.addView(unmarkBtn, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        calCard.addView(dateBtnRow)
        col.addView(
            calCard,
            LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
                bottomMargin = dp(14)
            },
        )

        // 2. Consistent Numeric Controls
        col.addView(
            buildNumberHackCard(
                title = "⚡ 调整连续打卡天数（自动补齐日历与词数）",
                hint = "天数 (0-365)",
                btnText = "同步连续天数",
            ) { v ->
                scope.launch {
                    appendLog(repo.hackSetConsistentStreak(v))
                    refreshUi()
                }
            },
        )
        col.addView(
            buildNumberHackCard(
                title = "🗓️ 调整累计打卡天数（自动补齐/裁剪历史）",
                hint = "天数 (0-1000)",
                btnText = "同步累计天数",
            ) { v ->
                scope.launch {
                    appendLog(repo.hackSetConsistentTotalCheckins(v))
                    refreshUi()
                }
            },
        )
        col.addView(
            buildNumberHackCard(
                title = "📚 调整当前词书已背单词数（同步打卡）",
                hint = "词数 (0-${repo.bookTotalWords})",
                btnText = "同步已背词数",
            ) { v ->
                scope.launch {
                    appendLog(repo.hackSetConsistentLearnedCount(v))
                    refreshUi()
                }
            },
        )

        // Quick Action: make all due
        val dueBtn = cyberActionBtn("🔄 一键将已学单词全部设为今日待复习", false) {
            scope.launch {
                appendLog(repo.hackMakeAllLearnedDue())
                refreshUi()
            }
        }
        col.addView(
            dueBtn,
            LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
                bottomMargin = dp(14)
            },
        )

        // 3. Terminal Log
        logTv = TextView(this).apply {
            typeface = Typeface.MONOSPACE
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 11.5f)
            setTextColor(0xCC00E676.toInt())
            background = cyberCard(14f)
            setPadding(dp(12), dp(10), dp(12), dp(10))
            text = "[SYSTEM] 黑客控制台已就绪，所有修改均保证数据自洽。"
        }
        col.addView(logTv)

        scroll.addView(col)
        root.addView(scroll, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        ViewCompat.setOnApplyWindowInsetsListener(root) { _, insets ->
            val sys = insets.getInsets(WindowInsetsCompat.Type.systemBars())
            scroll.setPadding(0, sys.top, 0, sys.bottom)
            insets
        }
        setContentView(root)
        refreshUi()
    }

    override fun onDestroy() {
        scope.cancel()
        super.onDestroy()
    }

    private fun cyberCard(radiusDp: Float): GradientDrawable = GradientDrawable().apply {
        setColor(AppColors.HACK_CARD)
        cornerRadius = dpf(radiusDp)
        setStroke(dp(1), AppColors.HACK_BORDER)
    }

    private fun cyberSmallBtn(label: String, onClick: () -> Unit): TextView = TextView(this).apply {
        text = label
        setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
        setTextColor(AppColors.HACK_GREEN)
        background = cyberCard(10f)
        setPadding(dp(10), dp(6), dp(10), dp(6))
        setOnClickListener { onClick() }
    }

    private fun cyberActionBtn(label: String, filled: Boolean, onClick: () -> Unit): TextView = TextView(this).apply {
        text = label
        gravity = Gravity.CENTER
        setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
        typeface = Typeface.DEFAULT_BOLD
        setTextColor(if (filled) Color.BLACK else AppColors.HACK_GREEN)
        background = GradientDrawable().apply {
            setColor(if (filled) AppColors.HACK_GREEN else 0x1800E676)
            cornerRadius = dpf(12f)
            setStroke(dp(1), AppColors.HACK_GREEN)
        }
        setPadding(dp(10), dp(11), dp(10), dp(11))
        setOnClickListener { onClick() }
    }

    private fun buildNumberHackCard(
        title: String,
        hint: String,
        btnText: String,
        onApply: (Int) -> Unit,
    ): LinearLayout {
        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = cyberCard(18f)
            setPadding(dp(14), dp(12), dp(14), dp(12))
            layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
                bottomMargin = dp(12)
            }
        }
        card.addView(
            TextView(this).apply {
                text = title
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
                typeface = Typeface.DEFAULT_BOLD
                setTextColor(AppColors.HACK_GREEN)
                setPadding(0, 0, 0, dp(8))
            },
        )
        val row = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        val input = EditText(this).apply {
            this.hint = hint
            setHintTextColor(0x6600E676)
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            inputType = InputType.TYPE_CLASS_NUMBER
            background = GradientDrawable().apply {
                setColor(0xFF070D14.toInt())
                cornerRadius = dpf(10f)
                setStroke(dp(1), 0x4400E676)
            }
            setPadding(dp(12), dp(9), dp(12), dp(9))
        }
        val btn = cyberActionBtn(btnText, true) {
            val v = input.text.toString().trim().toIntOrNull()
            if (v != null) {
                onApply(v)
                input.setText("")
            }
        }
        row.addView(input, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1.3f).apply { marginEnd = dp(8) })
        row.addView(btn, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        card.addView(row)
        return card
    }

    private fun refreshUi() {
        statLineTv.text = "词书: ${repo.currentBook.name} | 已背: ${repo.bookLearnedWords}/${repo.bookTotalWords}\n" +
            "连续打卡: ${repo.streakDays} 天 | 累计打卡: ${repo.totalCheckinDays} 天 | 待复习: ${repo.dueReviewCount}"
        val checked = repo.recordsByDate[selectedDateKey]?.checkedIn == true
        selectedDateTv.text = "当前选中: $selectedDateKey （${if (checked) "✓ 已打卡" else "未打卡"}）"
        renderCalendar()
    }

    private fun renderCalendar() {
        val y = calMonth.get(Calendar.YEAR)
        val m = calMonth.get(Calendar.MONTH) + 1
        monthTitleTv.text = "${y}年 ${m}月"
        calGridHost.removeAllViews()

        val weekHeader = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        for (d in arrayOf("一", "二", "三", "四", "五", "六", "日")) {
            weekHeader.addView(
                TextView(this).apply {
                    text = d
                    gravity = Gravity.CENTER
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 11.5f)
                    setTextColor(0x88FFFFFF.toInt())
                    setPadding(0, dp(4), 0, dp(6))
                },
                LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f),
            )
        }
        calGridHost.addView(weekHeader)

        val firstDay = (calMonth.clone() as Calendar).apply { set(Calendar.DAY_OF_MONTH, 1) }
        val offset = ((firstDay.get(Calendar.DAY_OF_WEEK) + 5) % 7) // Monday = 0
        val daysInMonth = firstDay.getActualMaximum(Calendar.DAY_OF_MONTH)
        val totalCells = ((offset + daysInMonth + 6) / 7) * 7

        var cellIdx = 0
        while (cellIdx < totalCells) {
            val row = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
            for (colIdx in 0 until 7) {
                val dayNum = cellIdx - offset + 1
                if (dayNum in 1..daysInMonth) {
                    val key = String.format(Locale.US, "%04d-%02d-%02d", y, m, dayNum)
                    val checked = repo.recordsByDate[key]?.checkedIn == true
                    val selected = key == selectedDateKey
                    val cell = TextView(this).apply {
                        text = if (checked) "$dayNum\n✓" else "$dayNum"
                        gravity = Gravity.CENTER
                        includeFontPadding = false
                        setLineSpacing(0f, 0.92f)
                        setTextSize(TypedValue.COMPLEX_UNIT_SP, 11f)
                        typeface = if (selected || checked) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
                        setTextColor(
                            when {
                                selected -> Color.BLACK
                                checked -> AppColors.HACK_GREEN
                                else -> 0xBBFFFFFF.toInt()
                            },
                        )
                        background = GradientDrawable().apply {
                            setColor(
                                when {
                                    selected -> AppColors.HACK_GREEN
                                    checked -> 0x2600E676
                                    else -> Color.TRANSPARENT
                                },
                            )
                            cornerRadius = dpf(10f)
                            if (selected) setStroke(dp(1), Color.WHITE)
                        }
                        setOnClickListener {
                            selectedDateKey = key
                            refreshUi()
                        }
                    }
                    row.addView(
                        cell,
                        LinearLayout.LayoutParams(0, dp(46), 1f).apply { setMargins(dp(2), dp(2), dp(2), dp(2)) },
                    )
                } else {
                    row.addView(View(this), LinearLayout.LayoutParams(0, dp(46), 1f))
                }
                cellIdx++
            }
            calGridHost.addView(row)
        }
    }

    private fun appendLog(msg: String) {
        val ts = SimpleDateFormat("HH:mm:ss", Locale.US).format(Date())
        logs.add(0, "[$ts] > $msg")
        if (logs.size > 12) logs.removeAt(logs.lastIndex)
        logTv.text = logs.joinToString("\n")
    }
}
