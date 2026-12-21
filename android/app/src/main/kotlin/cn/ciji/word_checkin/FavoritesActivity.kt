package cn.ciji.word_checkin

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
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

class FavoritesActivity : AppCompatActivity() {

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private lateinit var repo: WordRepository
    private lateinit var listCol: LinearLayout

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        configureEdgeToEdge()
        repo = WordRepository.get(this)

        val root = AuroraBackgroundView(this)
        val col = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        col.addView(buildBackHeader("我的收藏", "重点难词随时回看"))

        val scroll = ScrollView(this)
        listCol = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(18), dp(4), dp(18), dp(24))
        }
        scroll.addView(listCol)
        col.addView(scroll, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))

        root.addView(col, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        ViewCompat.setOnApplyWindowInsetsListener(root) { _, insets ->
            val sys = insets.getInsets(WindowInsetsCompat.Type.systemBars())
            col.setPadding(0, sys.top, 0, sys.bottom)
            insets
        }
        setContentView(root)
        renderList()
    }

    override fun onDestroy() {
        scope.cancel()
        super.onDestroy()
    }

    private fun renderList() {
        listCol.removeAllViews()
        val favs = repo.favoriteWords
        if (favs.isEmpty()) {
            listCol.addView(
                TextView(this).apply {
                    text = "暂无收藏单词\n背词或查词时点击 ☆ 即可收藏"
                    gravity = Gravity.CENTER
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
                    setTextColor(textSub())
                    setPadding(0, dp(64), 0, 0)
                },
            )
            return
        }
        for (w in favs) {
            val card = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.CENTER_VERTICAL
                background = glassCardDrawable(20f)
                setPadding(dp(16), dp(14), dp(16), dp(14))
                setOnClickListener { showWordPreviewDialog(w, repo, scope) }
            }
            val textCol = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
            textCol.addView(
                TextView(this).apply {
                    text = w.word
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 17f)
                    typeface = Typeface.DEFAULT_BOLD
                    setTextColor(textPrimary())
                },
            )
            textCol.addView(
                TextView(this).apply {
                    text = w.meaning
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
                    setTextColor(textSub())
                    setPadding(0, dp(3), 0, 0)
                },
            )
            card.addView(textCol, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
            card.addView(
                TextView(this).apply {
                    text = "★"
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 20f)
                    setTextColor(AppColors.AMBER)
                    setPadding(dp(12), dp(6), dp(4), dp(6))
                    setOnClickListener {
                        scope.launch {
                            repo.toggleFavorite(w.id)
                            renderList()
                        }
                    }
                },
            )
            listCol.addView(
                card,
                LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
                    bottomMargin = dp(10)
                },
            )
        }
    }
}
