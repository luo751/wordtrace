package cn.ciji.word_checkin

import android.graphics.Color
import android.graphics.Typeface
import android.os.Bundle
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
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
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/**
 * Study & Review session screen supporting both 4-Choice Multiple-Choice Quiz mode
 * and Flashcard mode, with TTS audio, IPA phonetics, word importance badges, and favorites.
 */
class StudySessionActivity : AppCompatActivity() {

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private lateinit var repo: WordRepository

    private var isReview = false
    private var words: List<WordEntry> = emptyList()
    private var idx = 0
    private var answered = false
    private var flashcardRevealed = false
    private var currentOptions: List<String> = emptyList()

    private lateinit var progressTv: TextView
    private lateinit var progressBar: CapsuleProgressView
    private lateinit var modeToggleBtn: TextView
    private lateinit var cardContainer: LinearLayout
    private lateinit var bottomBar: LinearLayout

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        configureEdgeToEdge()
        repo = WordRepository.get(this)
        isReview = intent.getBooleanExtra("is_review", false)

        val root = AuroraBackgroundView(this)
        val col = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }

        modeToggleBtn = TextView(this).apply {
            text = repo.studyQuizMode.label
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(if (isDarkTheme()) AppColors.PRIMARY_LIGHT else AppColors.PRIMARY)
            background = glassPillDrawable(AppColors.PRIMARY)
            setPadding(dp(12), dp(7), dp(12), dp(7))
            setOnClickListener {
                scope.launch {
                    val next = repo.toggleStudyQuizMode()
                    text = next.label
                    answered = false
                    flashcardRevealed = false
                    renderCurrentWord()
                }
            }
        }
        col.addView(buildBackHeader(if (isReview) "今日复习" else "学习新词", null, modeToggleBtn))

        val progRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(20), dp(2), dp(20), dp(12))
        }
        progressBar = CapsuleProgressView(this).apply { fillColor = AppColors.PRIMARY }
        progressTv = TextView(this).apply {
            text = "0/0"
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(textSub())
            setPadding(dp(12), 0, 0, 0)
        }
        progRow.addView(progressBar, LinearLayout.LayoutParams(0, dp(6), 1f))
        progRow.addView(progressTv)
        col.addView(progRow)

        val scroll = ScrollView(this).apply { isVerticalScrollBarEnabled = false }
        cardContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(18), dp(4), dp(18), dp(16))
        }
        scroll.addView(cardContainer)
        col.addView(scroll, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))

        bottomBar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(dp(18), dp(8), dp(18), dp(16))
        }
        col.addView(bottomBar)

        root.addView(col, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        ViewCompat.setOnApplyWindowInsetsListener(root) { _, insets ->
            val sys = insets.getInsets(WindowInsetsCompat.Type.systemBars())
            col.setPadding(0, sys.top, 0, sys.bottom)
            insets
        }
        setContentView(root)

        scope.launch {
            if (!repo.initialized) repo.init()
            words = if (isReview) repo.fetchDueReviewWords() else repo.fetchNewWordsForSession()
            if (words.isEmpty()) {
                Toast.makeText(
                    this@StudySessionActivity,
                    if (isReview) "今天暂无待复习单词！" else "这本词书的新词已全部学完！",
                    Toast.LENGTH_SHORT,
                ).show()
                finish()
                return@launch
            }
            prepareWord(0)
        }
    }

    override fun onDestroy() {
        scope.cancel()
        super.onDestroy()
    }

    private fun prepareWord(index: Int) {
        if (index >= words.size) {
            showDoneSummary()
            return
        }
        idx = index
        answered = false
        flashcardRevealed = false
        val w = words[idx]
        TtsSpeaker.speak(this, w.word)
        scope.launch {
            val distractors = repo.fetchQuizDistractors(w.id, 3)
            currentOptions = (distractors + w.meaning).distinct().shuffled()
            renderCurrentWord()
        }
    }

    private fun renderCurrentWord() {
        if (idx >= words.size) return
        val w = words[idx]
        progressTv.text = "${idx + 1}/${words.size}"
        progressBar.progress = (idx + 1).toFloat() / words.size.coerceAtLeast(1)
        cardContainer.removeAllViews()
        bottomBar.removeAllViews()

        // Main Word Card
        val wordCard = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = liquidGlassSurface(28f)
            setPadding(dp(22), dp(22), dp(22), dp(24))
        }

        // Top tags row: importance + favorite
        val tagRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        val impColor = when (w.importanceLevel) {
            3 -> AppColors.FORGET
            2 -> AppColors.AMBER
            else -> AppColors.PRIMARY
        }
        tagRow.addView(
            TextView(this).apply {
                text = w.importanceLabel
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 11.5f)
                typeface = Typeface.DEFAULT_BOLD
                setTextColor(impColor)
                background = glassPillDrawable(impColor)
                setPadding(dp(10), dp(4), dp(10), dp(4))
            },
        )
        tagRow.addView(View(this), LinearLayout.LayoutParams(0, 1, 1f))
        var fav = repo.isFavorite(w.id)
        val favPill = GlyphLabelPill(this, Glyph.STAR, textSub(), 12f, 13).apply {
            setPadding(dp(11), dp(6), dp(12), dp(6))
        }
        paintFavoritePill(favPill, fav)
        favPill.attachPressBounce {
            scope.launch {
                fav = repo.toggleFavorite(w.id)
                paintFavoritePill(favPill, fav)
            }
        }
        tagRow.addView(favPill)
        wordCard.addView(tagRow)

        // Word & Phonetic
        wordCard.addView(
            TextView(this).apply {
                text = w.word
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 36f)
                typeface = Typeface.DEFAULT_BOLD
                letterSpacing = -0.015f
                setTextColor(textPrimary())
                gravity = Gravity.CENTER
                setPadding(0, dp(20), 0, dp(8))
            },
        )
        val phonBtn = GlyphLabelPill(
            this,
            Glyph.SPEAKER,
            if (isDarkTheme()) AppColors.PRIMARY_LIGHT else AppColors.PRIMARY,
            14f,
            15,
        ).apply {
            label.text = if (w.phonetic.isNotBlank()) w.phonetic else "点击朗读"
            label.typeface = IpaFont.get(this@StudySessionActivity)
            background = glassPillDrawable(AppColors.PRIMARY)
            setPadding(dp(14), dp(7), dp(14), dp(7))
        }
        phonBtn.attachPressBounce { TtsSpeaker.speak(this@StudySessionActivity, w.word) }
        wordCard.addView(
            phonBtn,
            LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
                gravity = Gravity.CENTER_HORIZONTAL
                bottomMargin = dp(10)
            },
        )

        if (answered || flashcardRevealed) {
            wordCard.addView(
                TextView(this).apply {
                    text = w.meaning
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 17f)
                    typeface = Typeface.DEFAULT_BOLD
                    setTextColor(textPrimary())
                    gravity = Gravity.CENTER
                    setPadding(0, dp(10), 0, dp(8))
                },
            )
            if (w.example.isNotBlank()) {
                wordCard.addView(
                    TextView(this).apply {
                        text = w.example
                        setTextSize(TypedValue.COMPLEX_UNIT_SP, 13.5f)
                        setTextColor(textSub())
                        setPadding(0, dp(6), 0, dp(2))
                    },
                )
            }
            if (w.exampleCn.isNotBlank()) {
                wordCard.addView(
                    TextView(this).apply {
                        text = w.exampleCn
                        setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
                        setTextColor(textSub())
                    },
                )
            }
        }
        cardContainer.addView(wordCard)

        // Quiz options or Flashcard controls
        if (repo.studyQuizMode == StudyQuizMode.QUIZ) {
            val labels = arrayOf("A", "B", "C", "D")
            val optWrap = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(0, dp(14), 0, 0)
            }
            currentOptions.forEachIndexed { i, opt ->
                val isCorrect = opt == w.meaning
                val tint = when {
                    !answered -> null
                    isCorrect -> AppColors.KNOW
                    else -> null
                }
                val btn = TextView(this).apply {
                    text = "${labels.getOrElse(i) { "" }}.  $opt"
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 14.5f)
                    setTextColor(if (answered && isCorrect) AppColors.KNOW else textPrimary())
                    typeface = if (answered && isCorrect) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
                    background = glassCardDrawable(18f, tint)
                    setPadding(dp(16), dp(14), dp(16), dp(14))
                    isEnabled = !answered
                    setOnClickListener {
                        if (answered) return@setOnClickListener
                        answered = true
                        val quality = if (isCorrect) 2 else 0
                        if (!isCorrect) {
                            background = glassCardDrawable(18f, AppColors.FORGET)
                            setTextColor(AppColors.FORGET)
                        }
                        scope.launch {
                            repo.recordWordStudy(w, quality, isReview)
                            if (isCorrect) {
                                renderCurrentWord()
                                delay(520)
                                prepareWord(idx + 1)
                            } else {
                                renderCurrentWord()
                            }
                        }
                    }
                }
                optWrap.addView(
                    btn,
                    LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
                        bottomMargin = dp(10)
                    },
                )
            }
            cardContainer.addView(optWrap)

            if (answered) {
                val nextBtn = TextView(this).apply {
                    text = "下一词"
                    gravity = Gravity.CENTER
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 15.5f)
                    typeface = Typeface.DEFAULT_BOLD
                    setTextColor(Color.WHITE)
                    background = glassPillDrawable(AppColors.PRIMARY, filled = true)
                    setPadding(0, dp(14), 0, dp(14))
                    attachPressBounce { prepareWord(idx + 1) }
                }
                bottomBar.addView(nextBtn, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
            } else {
                val skipBtn = TextView(this).apply {
                    text = "不认识 / 查看释义"
                    gravity = Gravity.CENTER
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
                    setTextColor(textSub())
                    background = glassPillDrawable()
                    setPadding(0, dp(12), 0, dp(12))
                    setOnClickListener {
                        answered = true
                        scope.launch {
                            repo.recordWordStudy(w, 0, isReview)
                            renderCurrentWord()
                        }
                    }
                }
                bottomBar.addView(skipBtn, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
            }
        } else {
            // Flashcard mode
            if (!flashcardRevealed) {
                val revealBtn = TextView(this).apply {
                    text = "显示释义与例句"
                    gravity = Gravity.CENTER
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 15.5f)
                    typeface = Typeface.DEFAULT_BOLD
                    setTextColor(Color.WHITE)
                    background = glassPillDrawable(AppColors.PRIMARY, filled = true)
                    setPadding(0, dp(14), 0, dp(14))
                    setOnClickListener {
                        flashcardRevealed = true
                        renderCurrentWord()
                    }
                }
                bottomBar.addView(revealBtn, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
            } else {
                val actions = listOf(
                    Triple("不认识", AppColors.FORGET, 0),
                    Triple("模糊", AppColors.VAGUE, 1),
                    Triple("认识", AppColors.KNOW, 2),
                )
                for ((label, color, q) in actions) {
                    val b = TextView(this).apply {
                        text = label
                        gravity = Gravity.CENTER
                        setTextSize(TypedValue.COMPLEX_UNIT_SP, 14.5f)
                        typeface = Typeface.DEFAULT_BOLD
                        setTextColor(Color.WHITE)
                        background = glassPillDrawable(color, filled = true)
                        setPadding(0, dp(13), 0, dp(13))
                        setOnClickListener {
                            scope.launch {
                                repo.recordWordStudy(w, q, isReview)
                                prepareWord(idx + 1)
                            }
                        }
                    }
                    bottomBar.addView(b, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f).apply { marginEnd = dp(8) })
                }
            }
        }
    }

    private fun showDoneSummary() {
        cardContainer.removeAllViews()
        bottomBar.removeAllViews()
        val box = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            background = liquidGlassSurface(28f)
            setPadding(dp(24), dp(36), dp(24), dp(36))
        }
        val trophy = FrameLayout(this).apply {
            background = android.graphics.drawable.GradientDrawable(
                android.graphics.drawable.GradientDrawable.Orientation.TL_BR,
                intArrayOf(blendWithWhite(AppColors.AMBER, 0.25f), AppColors.ORANGE),
            ).apply {
                shape = android.graphics.drawable.GradientDrawable.OVAL
                setStroke(dp(2), 0x66FFFFFF)
            }
            elevation = dpf(6f)
        }
        trophy.addView(
            VectorGlyphView(this, Glyph.TROPHY, Color.WHITE, 2.4f),
            FrameLayout.LayoutParams(dp(40), dp(40), Gravity.CENTER),
        )
        box.addView(trophy, LinearLayout.LayoutParams(dp(76), dp(76)).apply { bottomMargin = dp(6) })
        box.addView(
            TextView(this).apply {
                text = if (isReview) "本轮复习完成！" else "本组学习完成！"
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 22f)
                typeface = Typeface.DEFAULT_BOLD
                setTextColor(textPrimary())
                setPadding(0, dp(10), 0, dp(6))
            },
        )
        box.addView(
            TextView(this).apply {
                text = "共完成 ${words.size} 词 · 连续打卡 ${repo.streakDays} 天"
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
                setTextColor(textSub())
            },
        )
        cardContainer.addView(box)

        val doneBtn = TextView(this).apply {
            text = "返回主页"
            gravity = Gravity.CENTER
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15.5f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(Color.WHITE)
            background = glassPillDrawable(AppColors.PRIMARY, filled = true)
            setPadding(0, dp(14), 0, dp(14))
            attachPressBounce { finish() }
        }
        bottomBar.addView(doneBtn, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
    }
}
