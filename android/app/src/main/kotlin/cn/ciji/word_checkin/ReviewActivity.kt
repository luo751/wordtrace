package cn.ciji.word_checkin

import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.os.Bundle
import android.util.TypedValue
import android.view.Gravity
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import androidx.appcompat.app.AppCompatActivity
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat

class ReviewActivity : AppCompatActivity() {

    private lateinit var repo: WordRepository

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        configureEdgeToEdge()
        repo = WordRepository.get(this)

        val root = AuroraBackgroundView(this)
        val scroll = ScrollView(this)
        val col = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        col.addView(buildBackHeader("单词复习", "${repo.currentBook.name} · 按艾宾浩斯记忆曲线安排"))

        val body = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(18), dp(10), dp(18), dp(24))
        }

        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            background = glassCardDrawable(26f)
            setPadding(dp(22), dp(28), dp(22), dp(26))
        }
        val hasDue = repo.dueReviewCount > 0
        card.addView(
            TextView(this).apply {
                text = if (hasDue) "${repo.dueReviewCount}" else "✓"
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 44f)
                typeface = Typeface.DEFAULT_BOLD
                setTextColor(if (hasDue) AppColors.PRIMARY else AppColors.KNOW)
            },
        )
        card.addView(
            TextView(this).apply {
                text = if (hasDue) "今日有 ${repo.dueReviewCount} 个单词到达复习节点" else "今日复习任务已全部清空"
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 15.5f)
                typeface = Typeface.DEFAULT_BOLD
                setTextColor(textPrimary())
                setPadding(0, dp(8), 0, dp(6))
            },
        )
        card.addView(
            TextView(this).apply {
                text = "复习间隔：1天 → 2天 → 4天 → 7天 → 15天 → 30天"
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
                setTextColor(textSub())
                setPadding(0, 0, 0, dp(20))
            },
        )
        val btn = TextView(this).apply {
            text = if (hasDue) "立即开始复习" else "返回去学新词"
            gravity = Gravity.CENTER
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15.5f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(Color.WHITE)
            background = glassPillDrawable(AppColors.PRIMARY, filled = true)
            setPadding(dp(28), dp(13), dp(28), dp(13))
            setOnClickListener {
                if (hasDue) {
                    startActivity(Intent(this@ReviewActivity, StudySessionActivity::class.java).apply { putExtra("is_review", true) })
                    finish()
                } else {
                    finish()
                }
            }
        }
        card.addView(btn, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
        body.addView(card)

        col.addView(body)
        scroll.addView(col)
        root.addView(scroll, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        ViewCompat.setOnApplyWindowInsetsListener(root) { _, insets ->
            val sys = insets.getInsets(WindowInsetsCompat.Type.systemBars())
            scroll.setPadding(0, sys.top, 0, sys.bottom)
            insets
        }
        setContentView(root)
    }
}
