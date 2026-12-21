package cn.ciji.word_checkin

import android.content.Intent
import android.graphics.Typeface
import android.os.Bundle
import android.text.Editable
import android.text.TextWatcher
import android.util.TypedValue
import android.view.Gravity
import android.view.ViewGroup
import android.view.inputmethod.EditorInfo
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
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/**
 * Fast native word search screen + hidden Hacker Console triggers (`/hack`, `sudo root`, `#0x1337`).
 */
class WordSearchActivity : AppCompatActivity() {

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private lateinit var repo: WordRepository
    private lateinit var resultCol: LinearLayout
    private var searchJob: Job? = null

    private val secretCommands = setOf("/hack", "sudo root", "#0x1337")

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        configureEdgeToEdge()
        repo = WordRepository.get(this)

        val root = AuroraBackgroundView(this)
        val col = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        col.addView(buildBackHeader("查词", "支持中英文即时检索"))

        val searchWrap = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            background = liquidGlassSurface(22f)
            setPadding(dp(14), dp(4), dp(14), dp(4))
        }
        searchWrap.addView(
            VectorGlyphView(this, Glyph.SEARCH, textSub(), 2f),
            LinearLayout.LayoutParams(dp(18), dp(18)).apply { marginEnd = dp(10) },
        )
        val searchBox = EditText(this).apply {
            hint = "输入英文单词或中文释义…"
            setHintTextColor(textSub())
            setTextColor(textPrimary())
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            background = null
            setPadding(0, dp(10), 0, dp(10))
            isSingleLine = true
            imeOptions = EditorInfo.IME_ACTION_SEARCH
            setOnEditorActionListener { _, actionId, _ ->
                if (actionId == EditorInfo.IME_ACTION_SEARCH) {
                    handleInput(text.toString())
                    true
                } else false
            }
            addTextChangedListener(object : TextWatcher {
                override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) = Unit
                override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) = Unit
                override fun afterTextChanged(s: Editable?) {
                    handleInput(s?.toString().orEmpty())
                }
            })
        }
        searchWrap.addView(searchBox, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        col.addView(
            searchWrap,
            LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
                setMargins(dp(18), dp(4), dp(18), dp(12))
            },
        )

        val scroll = ScrollView(this)
        resultCol = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(18), 0, dp(18), dp(24))
        }
        scroll.addView(resultCol)
        col.addView(scroll, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))

        root.addView(col, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        ViewCompat.setOnApplyWindowInsetsListener(root) { _, insets ->
            val sys = insets.getInsets(WindowInsetsCompat.Type.systemBars())
            col.setPadding(0, sys.top, 0, sys.bottom)
            insets
        }
        setContentView(root)
    }

    override fun onDestroy() {
        scope.cancel()
        super.onDestroy()
    }

    private fun handleInput(raw: String) {
        val q = raw.trim()
        if (secretCommands.contains(q.lowercase())) {
            startActivity(Intent(this, HackerConsoleActivity::class.java))
            finish()
            return
        }
        searchJob?.cancel()
        if (q.isEmpty()) {
            resultCol.removeAllViews()
            return
        }
        searchJob = scope.launch {
            delay(160)
            val list = repo.searchWords(q, 45)
            renderResults(list)
        }
    }

    private fun renderResults(list: List<WordEntry>) {
        resultCol.removeAllViews()
        if (list.isEmpty()) {
            resultCol.addView(
                TextView(this).apply {
                    text = "未找到匹配单词"
                    gravity = Gravity.CENTER
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
                    setTextColor(textSub())
                    setPadding(0, dp(36), 0, 0)
                },
            )
            return
        }
        for (w in list) {
            val item = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                background = liquidGlassSurface(18f)
                setPadding(dp(16), dp(12), dp(16), dp(12))
                attachPressBounce(0.98f) { showWordPreviewDialog(w, repo, scope) }
            }
            val top = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.CENTER_VERTICAL
            }
            top.addView(
                TextView(this).apply {
                    text = w.word
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 16.5f)
                    typeface = Typeface.DEFAULT_BOLD
                    setTextColor(textPrimary())
                },
            )
            if (w.phonetic.isNotBlank()) {
                top.addView(
                    TextView(this).apply {
                        text = "  ${w.phonetic}"
                        typeface = IpaFont.get(this@WordSearchActivity)
                        setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
                        setTextColor(textSub())
                    },
                )
            }
            item.addView(top)
            item.addView(
                TextView(this).apply {
                    text = w.meaning
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 13.5f)
                    setTextColor(textSub())
                    setPadding(0, dp(4), 0, 0)
                },
            )
            resultCol.addView(
                item,
                LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
                    bottomMargin = dp(8)
                },
            )
        }
    }
}
