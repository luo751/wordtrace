package cn.ciji.word_checkin

import android.animation.ValueAnimator
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Bundle
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.animation.DecelerateInterpolator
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

class MainActivity : AppCompatActivity() {

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private lateinit var repo: WordRepository

    private var currentTab = 0
    private var launchStarted = false
    private var splashHandoffRegistered = false
    private var loadedBookId = ""

    private lateinit var studyContainer: LinearLayout
    private lateinit var profilePage: FrameLayout
    private lateinit var profileScroll: ScrollView
    private lateinit var navCapsule: FrameLayout
    private lateinit var navIndicator: View
    private lateinit var tabStudyTv: TextView
    private lateinit var tabProfileTv: TextView
    private lateinit var tabStudyIcon: VectorGlyphView
    private lateinit var tabProfileIcon: VectorGlyphView

    // Study Tab Views
    private lateinit var topBar: LinearLayout
    private lateinit var streakPill: GlyphLabelPill
    private lateinit var learnedPill: GlyphLabelPill
    private lateinit var todayPill: GlyphLabelPill
    private lateinit var globeView: WordGlobeView
    private lateinit var heroCardWrap: LinearLayout
    private lateinit var bookNumTv: TextView
    private lateinit var bookNameTv: TextView
    private lateinit var goalBadge: GlyphLabelPill
    private lateinit var bookProgressBar: CapsuleProgressView
    private lateinit var bookProgressTv: TextView
    private lateinit var newBtnSubTv: TextView
    private lateinit var reviewBtnSubTv: TextView
    private lateinit var loadingHintTv: TextView

    // Profile Tab Views
    private lateinit var profHeroSub: TextView
    private lateinit var profStreakTv: TextView
    private lateinit var profTotalTv: TextView
    private lateinit var profLearnedTv: TextView
    private lateinit var profCheckinSub: TextView
    private lateinit var profFavSub: TextView
    private lateinit var profReviewSub: TextView
    private lateinit var profGoalVal: TextView
    private lateinit var profOrderVal: TextView
    private lateinit var profQuizVal: TextView
    private lateinit var profThemeVal: TextView
    private lateinit var profVersionVal: TextView

    private val repoListener: () -> Unit = {
        renderAll()
        if (repo.initialized && loadedBookId != repo.currentBookId) {
            loadGlobeWords()
        }
        // Only trigger fallback launch animation if Android 12+ SplashScreen handoff is NOT active
        if (!repo.loading && !launchStarted && !splashHandoffRegistered) {
            globeView.post { startLaunchChoreography() }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        repo = WordRepository.get(this)
        applyAppThemeMode(repo.readThemeModeSync())
        super.onCreate(savedInstanceState)
        configureEdgeToEdge()
        TtsSpeaker.init(this)

        buildRootUi()

        if (savedInstanceState != null) {
            // Activity recreated (e.g., theme switch): show immediately without replaying splash
            launchStarted = true
            globeView.launchProgress = 1f
            globeView.isLaunching = false
            topBar.alpha = 1f; topBar.translationY = 0f
            heroCardWrap.alpha = 1f; heroCardWrap.translationY = 0f
            navCapsule.alpha = 1f; navCapsule.translationY = 0f
            loadingHintTv.visibility = View.GONE
            if (savedInstanceState.getInt(STATE_TAB, 0) == 1) switchTab(1, animate = false)
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            // Android 12+ seamless SplashScreen handoff:
            // Wait for OS splash exit, capture exact launcher icon screen position & size,
            // cross-spin-fade the static OS icon over 180ms while our 3D crystal takes over at the exact pixel!
            splashHandoffRegistered = true
            splashScreen.setOnExitAnimationListener { splashView ->
                val icon = try { splashView.iconView } catch (_: Exception) { null }
                if (icon != null && icon.width > 0) {
                    val loc = IntArray(2)
                    icon.getLocationOnScreen(loc)
                    val iconCx = loc[0] + icon.width * 0.5f
                    val iconCy = loc[1] + icon.height * 0.5f
                    val iconCoreRadius = icon.width * 0.34f
                    globeView.setLaunchOrigin(iconCx, iconCy, iconCoreRadius)
                    // Start 3D crystal spinning & zooming immediately underneath
                    startLaunchChoreography()
                    // Smoothly spin & fade out the static OS icon over 180ms so the handoff is seamless
                    icon.animate()
                        .alpha(0f)
                        .rotation(32f)
                        .scaleX(1.12f)
                        .scaleY(1.12f)
                        .setDuration(180L)
                        .withEndAction { splashView.remove() }
                        .start()
                    splashView.animate()
                        .alpha(0f)
                        .setDuration(180L)
                        .start()
                } else {
                    splashView.remove()
                    globeView.post { startLaunchChoreography() }
                }
            }
            // Safety fallback in case OEM ROM skips setOnExitAnimationListener
            globeView.postDelayed({
                if (!launchStarted) startLaunchChoreography()
            }, 450L)
        }

        repo.addListener(repoListener)

        scope.launch {
            repo.init()
            loadGlobeWords()
        }
        scope.launch {
            delay(2000)
            UpdateService.cleanupOldApks(this@MainActivity)
        }
        scope.launch {
            delay(3500)
            val res = UpdateService.checkForUpdate(this@MainActivity)
            if (res.hasUpdate && res.latest != null && !isFinishing) {
                showUpdateDialog(res.currentVersion, res.latest, scope)
            }
        }
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        outState.putInt(STATE_TAB, currentTab)
    }

    override fun onResume() {
        super.onResume()
        if (repo.initialized) {
            scope.launch { repo.refreshDashboard() }
        }
    }

    override fun onDestroy() {
        repo.removeListener(repoListener)
        scope.cancel()
        super.onDestroy()
    }

    private fun accent(): Int = if (isDarkTheme()) AppColors.PRIMARY_LIGHT else AppColors.PRIMARY

    private fun buildRootUi() {
        val root = AuroraBackgroundView(this)
        val contentHost = FrameLayout(this)

        studyContainer = buildStudyTab()
        // Profile page container holds the status-bar inset, so scrolled content is clipped
        // below the clock and never collides with it.
        profilePage = FrameLayout(this).apply { visibility = View.GONE }
        profileScroll = buildProfileTab()
        profilePage.addView(profileScroll, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))

        contentHost.addView(studyContainer, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        contentHost.addView(profilePage, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))

        loadingHintTv = TextView(this).apply {
            text = repo.initHint
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
            setTextColor(textSub())
            gravity = Gravity.CENTER
            visibility = if (repo.loading) View.VISIBLE else View.GONE
        }
        contentHost.addView(
            loadingHintTv,
            FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT, Gravity.BOTTOM).apply {
                bottomMargin = dp(115)
            },
        )

        root.addView(contentHost, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))

        // Sleek centered 2-tab Liquid Glass capsule
        navCapsule = buildBottomCapsule().apply { alpha = 0f }
        val navLp = FrameLayout.LayoutParams(dp(NAV_WIDTH_DP), dp(62), Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL).apply {
            bottomMargin = dp(16)
        }
        root.addView(navCapsule, navLp)

        ViewCompat.setOnApplyWindowInsetsListener(root) { _, insets ->
            val sys = insets.getInsets(WindowInsetsCompat.Type.systemBars())
            studyContainer.setPadding(dp(16), sys.top + dp(10), dp(16), sys.bottom + dp(94))
            profilePage.setPadding(0, sys.top, 0, 0)
            profileScroll.setPadding(0, dp(6), 0, sys.bottom + dp(108))
            (navCapsule.layoutParams as FrameLayout.LayoutParams).bottomMargin = sys.bottom + dp(14)
            navCapsule.requestLayout()
            insets
        }

        setContentView(root)
    }

    // ───────────────────────── Study Tab ─────────────────────────

    private fun buildStudyTab(): LinearLayout {
        val col = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }

        // 1. Top floating status bar (vector glyph capsules)
        topBar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            alpha = 0f
            translationY = -dpf(14f)
        }
        streakPill = buildStatusPill(Glyph.BOLT, AppColors.AMBER, "0 天").apply {
            attachPressBounce { startActivity(Intent(this@MainActivity, CheckinCalendarActivity::class.java)) }
        }
        learnedPill = buildStatusPill(Glyph.BOOK, accent(), "0 词").apply {
            attachPressBounce { showBookPickerDialog() }
        }
        todayPill = GlyphLabelPill(this, Glyph.TARGET, accent(), 12f, 13).apply {
            label.text = "0/20"
            background = liquidGlassSurface(999f, AppColors.PRIMARY)
            setPadding(dp(11), dp(8), dp(12), dp(8))
            attachPressBounce { startActivity(Intent(this@MainActivity, CheckinCalendarActivity::class.java)) }
        }
        val searchBtn = glassCircleButton(Glyph.SEARCH, textPrimary(), 36) {
            startActivity(Intent(this@MainActivity, WordSearchActivity::class.java))
        }

        topBar.addView(streakPill)
        topBar.addView(learnedPill, LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply { marginStart = dp(8) })
        topBar.addView(View(this), LinearLayout.LayoutParams(0, 1, 1f))
        topBar.addView(todayPill)
        topBar.addView(searchBtn, LinearLayout.LayoutParams(dp(36), dp(36)).apply { marginStart = dp(8) })
        col.addView(topBar, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))

        // 2. Full-width centered 3D Crystal Word Globe
        globeView = WordGlobeView(this).apply {
            launchProgress = 0f
            isLaunching = true
            onTapWord = { w -> showWordPreviewDialog(w, repo, scope) }
            onDoubleTapRefresh = { loadGlobeWords() }
        }
        col.addView(globeView, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))

        // 3. Lower Bookmark-Tab Hero Card
        heroCardWrap = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            alpha = 0f
            translationY = dpf(24f)
        }
        val tabRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.BOTTOM
            setPadding(dp(16), 0, 0, 0)
        }
        val dark = isDarkTheme()
        val tabTop = if (dark) 0xFF1E2D47.toInt() else 0xFFFFFFFF.toInt()
        val tabBottom = if (dark) 0xFF17253D.toInt() else 0xFAFBFDFF.toInt()
        bookNumTv = TextView(this).apply {
            text = "01"
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
            typeface = Typeface.DEFAULT_BOLD
            letterSpacing = 0.04f
            setTextColor(accent())
            setPadding(dp(18), dp(7), dp(18), dp(7))
            background = GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM, intArrayOf(tabTop, tabBottom)).apply {
                cornerRadii = floatArrayOf(dpf(14f), dpf(14f), dpf(14f), dpf(14f), 0f, 0f, 0f, 0f)
            }
        }
        val addBookTab = FrameLayout(this).apply {
            background = GradientDrawable().apply {
                setColor(if (dark) 0x1AFFFFFF else 0x8CFFFFFF.toInt())
                cornerRadii = floatArrayOf(dpf(14f), dpf(14f), dpf(14f), dpf(14f), 0f, 0f, 0f, 0f)
            }
            attachPressBounce(0.92f) { showBookPickerDialog() }
        }
        addBookTab.addView(
            VectorGlyphView(this, Glyph.PLUS, textSub(), 2.1f),
            FrameLayout.LayoutParams(dp(14), dp(14), Gravity.CENTER),
        )
        tabRow.addView(bookNumTv)
        tabRow.addView(addBookTab, LinearLayout.LayoutParams(dp(44), dp(28)).apply { marginStart = dp(4) })
        heroCardWrap.addView(tabRow)

        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = liquidGlassSurface(28f)
            setPadding(dp(20), dp(18), dp(20), dp(20))
        }
        val bookHeaderRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        val bookNameRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            attachPressBounce(0.97f) { showBookPickerDialog() }
        }
        bookNameTv = TextView(this).apply {
            text = "四级高频"
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 23f)
            typeface = Typeface.DEFAULT_BOLD
            letterSpacing = -0.01f
            setTextColor(textPrimary())
            maxLines = 1
        }
        bookNameRow.addView(bookNameTv)
        bookNameRow.addView(
            VectorGlyphView(this, Glyph.CHEVRON_DOWN, textSub(), 2.2f),
            LinearLayout.LayoutParams(dp(16), dp(16)).apply { marginStart = dp(6) },
        )
        goalBadge = GlyphLabelPill(this, Glyph.TARGET, textSub(), 11.5f, 12).apply {
            label.text = "20 词/天"
            background = glassPillDrawable()
            setPadding(dp(10), dp(6), dp(11), dp(6))
            attachPressBounce { showGoalDialog() }
        }
        bookHeaderRow.addView(bookNameRow, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        bookHeaderRow.addView(goalBadge)
        card.addView(bookHeaderRow)

        val progRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(0, dp(16), 0, dp(18))
            setOnClickListener { showBookPickerDialog() }
        }
        bookProgressBar = CapsuleProgressView(this).apply {
            fillColor = AppColors.PRIMARY
        }
        bookProgressTv = TextView(this).apply {
            text = "0/3500 词"
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(textSub())
            setPadding(dp(12), 0, 0, 0)
        }
        progRow.addView(bookProgressBar, LinearLayout.LayoutParams(0, dp(8), 1f))
        progRow.addView(bookProgressTv)
        card.addView(progRow)

        val ctaRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        val newBtn = buildCtaPill("新学", "0/20 词", Glyph.SPARKLE, filled = true) { tv -> newBtnSubTv = tv }
        newBtn.attachPressBounce { startStudySession(isReview = false) }
        val revBtn = buildCtaPill("复习", "0 待复习", Glyph.REFRESH, filled = false) { tv -> reviewBtnSubTv = tv }
        revBtn.attachPressBounce { startStudySession(isReview = true) }

        ctaRow.addView(newBtn, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f).apply { marginEnd = dp(10) })
        ctaRow.addView(revBtn, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        card.addView(ctaRow)

        heroCardWrap.addView(card)
        col.addView(heroCardWrap)
        return col
    }

    private fun buildStatusPill(glyph: Glyph, iconColor: Int, initText: String): GlyphLabelPill =
        GlyphLabelPill(this, glyph, iconColor, 13f, 14).apply {
            label.text = initText
            label.setTextColor(textPrimary())
            background = liquidGlassSurface(999f)
            setPadding(dp(12), dp(8), dp(13), dp(8))
        }

    private fun buildCtaPill(
        title: String,
        sub: String,
        glyph: Glyph,
        filled: Boolean,
        bindSub: (TextView) -> Unit,
    ): LinearLayout {
        val fg = if (filled) Color.WHITE else accent()
        val pill = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            background = if (filled) glassPillDrawable(AppColors.PRIMARY, filled = true) else liquidGlassSurface(999f, AppColors.PRIMARY)
            setPadding(dp(16), dp(14), dp(16), dp(14))
            if (filled) elevation = dpf(3f)
        }
        pill.addView(VectorGlyphView(this, glyph, fg, 2f), LinearLayout.LayoutParams(dp(17), dp(17)))
        pill.addView(
            TextView(this).apply {
                text = title
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
                typeface = Typeface.DEFAULT_BOLD
                setTextColor(fg)
                setPadding(dp(8), 0, 0, 0)
            },
            LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f),
        )
        val subTv = TextView(this).apply {
            text = sub
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(if (filled) 0xDDFFFFFF.toInt() else adjustAlpha(fg, 0.80f))
        }
        bindSub(subTv)
        pill.addView(subTv)
        return pill
    }

    // ───────────────────────── Profile Tab ─────────────────────────

    private fun buildProfileTab(): ScrollView {
        val scroll = ScrollView(this).apply {
            isVerticalScrollBarEnabled = false
            clipToPadding = false
            overScrollMode = View.OVER_SCROLL_NEVER
            isVerticalFadingEdgeEnabled = true
            setFadingEdgeLength(dp(22))
        }
        val col = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(18), dp(8), dp(18), dp(36))
        }

        col.addView(
            TextView(this).apply {
                text = "我的"
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 32f)
                typeface = Typeface.DEFAULT_BOLD
                letterSpacing = -0.02f
                setTextColor(textPrimary())
                setPadding(dp(2), 0, 0, 0)
            },
        )
        col.addView(
            TextView(this).apply {
                text = "学习档案与偏好设置"
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 13.5f)
                setTextColor(textSub())
                setPadding(dp(2), dp(2), 0, dp(16))
            },
        )

        // 1. Hero identity + 3-column stats card
        val heroCard = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = liquidGlassSurface(26f)
            setPadding(dp(18), dp(18), dp(18), dp(16))
        }
        val idRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        val klein = kleinAccent()
        val avatar = FrameLayout(this).apply {
            background = GradientDrawable(
                GradientDrawable.Orientation.TL_BR,
                intArrayOf(blendWithWhite(AppColors.PRIMARY, 0.25f), AppColors.KLEIN),
            ).apply {
                shape = GradientDrawable.OVAL
                setStroke(dp(2), 0x59FFFFFF)
            }
            elevation = dpf(4f)
        }
        avatar.addView(
            VectorGlyphView(this, Glyph.USER, Color.WHITE, 2.2f),
            FrameLayout.LayoutParams(dp(28), dp(28), Gravity.CENTER),
        )
        idRow.addView(avatar, LinearLayout.LayoutParams(dp(54), dp(54)))
        val idText = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(14), 0, 0, 0)
        }
        idText.addView(
            TextView(this).apply {
                text = "词迹学习者"
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 18f)
                typeface = Typeface.DEFAULT_BOLD
                setTextColor(textPrimary())
            },
        )
        profHeroSub = TextView(this).apply {
            text = "正在学习 · 四级高频"
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
            setTextColor(textSub())
            setPadding(0, dp(3), 0, 0)
        }
        idText.addView(profHeroSub)
        idRow.addView(idText, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        val switchBookBtn = GlyphLabelPill(this, Glyph.BOOK, klein, 12f, 13).apply {
            label.text = "换词书"
            background = glassPillDrawable(AppColors.PRIMARY)
            setPadding(dp(10), dp(6), dp(11), dp(6))
            attachPressBounce { showBookPickerDialog() }
        }
        idRow.addView(switchBookBtn)
        heroCard.addView(idRow)

        heroCard.addView(
            buildDivider(),
            LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 1).apply {
                topMargin = dp(16)
                bottomMargin = dp(14)
            },
        )
        val statsRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        statsRow.addView(buildStatCol(Glyph.FLAME, "连续打卡", "0 天", AppColors.AMBER) { profStreakTv = it }, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        statsRow.addView(buildStatCol(Glyph.CALENDAR, "累计打卡", "0 天", accent()) { profTotalTv = it }, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        statsRow.addView(buildStatCol(Glyph.BOOK, "已背单词", "0 词", AppColors.KNOW) { profLearnedTv = it }, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        heroCard.addView(statsRow)
        col.addView(heroCard)

        // 2. Learning Archive Group
        col.addView(buildSectionLabel("学习档案"))
        val archiveCard = buildGroupCard()
        archiveCard.addView(buildMenuRow(Glyph.CALENDAR, AppColors.FORGET, "学习打卡日历", "今日未打卡", { profCheckinSub = it }) {
            startActivity(Intent(this, CheckinCalendarActivity::class.java))
        })
        archiveCard.addView(buildRowDivider())
        archiveCard.addView(buildMenuRow(Glyph.STAR_FILLED, AppColors.AMBER, "我的生词收藏", "0 个单词", { profFavSub = it }) {
            startActivity(Intent(this, FavoritesActivity::class.java))
        })
        archiveCard.addView(buildRowDivider())
        archiveCard.addView(buildMenuRow(Glyph.REFRESH, AppColors.KNOW, "记忆曲线复习", "0 词待复习", { profReviewSub = it }) {
            startActivity(Intent(this, ReviewActivity::class.java))
        })
        col.addView(archiveCard)

        // 3. Preferences Group — every row opens a unified Liquid Glass option dialog
        col.addView(buildSectionLabel("学习偏好与外观"))
        val prefCard = buildGroupCard()
        prefCard.addView(buildMenuRow(Glyph.TARGET, AppColors.ORANGE, "每日新词目标", "20 词/天", { profGoalVal = it }) {
            showGoalDialog()
        })
        prefCard.addView(buildRowDivider())
        prefCard.addView(buildMenuRow(Glyph.SPARKLE, AppColors.PURPLE, "背词出词顺序", "核心优先", { profOrderVal = it }) {
            showOrderDialog()
        })
        prefCard.addView(buildRowDivider())
        prefCard.addView(buildMenuRow(Glyph.QUIZ, AppColors.PRIMARY, "默认学习模式", "四选一测验", { profQuizVal = it }) {
            showQuizModeDialog()
        })
        prefCard.addView(buildRowDivider())
        prefCard.addView(buildMenuRow(Glyph.THEME, AppColors.INDIGO, "界面主题模式", "跟随系统", { profThemeVal = it }) {
            showThemeDialog()
        })
        col.addView(prefCard)

        // 4. About & Update
        col.addView(buildSectionLabel("关于与更新"))
        val updCard = buildGroupCard()
        updCard.addView(buildMenuRow(Glyph.UPDATE, AppColors.TEAL, "检查应用更新", "v${UpdateService.getCurrentVersion(this)}", { profVersionVal = it }) {
            manualCheckUpdate()
        })
        col.addView(updCard)

        col.addView(
            TextView(this).apply {
                text = "词迹 WordTrace · 轻量原生 · 离线可用"
                gravity = Gravity.CENTER
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 11.5f)
                setTextColor(adjustAlpha(textSub(), 0.75f))
                setPadding(0, dp(22), 0, 0)
            },
            LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT),
        )

        scroll.addView(col)
        return scroll
    }

    private fun buildGroupCard(): LinearLayout = LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL
        background = liquidGlassSurface(24f)
        setPadding(dp(14), dp(4), dp(14), dp(4))
    }

    private fun buildStatCol(glyph: Glyph, label: String, initVal: String, color: Int, bind: (TextView) -> Unit): LinearLayout {
        val box = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
        }
        box.addView(VectorGlyphView(this, glyph, color, 2f), LinearLayout.LayoutParams(dp(18), dp(18)))
        val valTv = TextView(this).apply {
            text = initVal
            gravity = Gravity.CENTER
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 20f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(textPrimary())
            setPadding(0, dp(6), 0, 0)
        }
        bind(valTv)
        box.addView(valTv, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
        box.addView(
            TextView(this).apply {
                text = label
                gravity = Gravity.CENTER
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
                setTextColor(textSub())
                setPadding(0, dp(2), 0, 0)
            },
            LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT),
        )
        return box
    }

    private fun buildSectionLabel(text: String): TextView = TextView(this).apply {
        this.text = text
        setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
        typeface = Fonts.medium
        letterSpacing = 0.02f
        setTextColor(textSub())
        setPadding(dp(8), dp(22), 0, dp(8))
    }

    private fun buildMenuRow(
        glyph: Glyph,
        color: Int,
        title: String,
        trailing: String,
        bindTrailing: (TextView) -> Unit,
        onClick: () -> Unit,
    ): LinearLayout {
        val row = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(2), dp(12), dp(2), dp(12))
            attachPressBounce(0.975f) { onClick() }
        }
        row.addView(buildIconBadge(glyph, color, 32, solid = true), LinearLayout.LayoutParams(dp(32), dp(32)))
        row.addView(
            TextView(this).apply {
                text = title
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 15.5f)
                typeface = Fonts.medium
                setTextColor(textPrimary())
                setPadding(dp(13), 0, dp(8), 0)
                maxLines = 1
            },
            LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f),
        )
        val trailTv = TextView(this).apply {
            text = trailing
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13.5f)
            setTextColor(textSub())
            maxLines = 1
        }
        bindTrailing(trailTv)
        row.addView(trailTv)
        row.addView(
            VectorGlyphView(this, Glyph.CHEVRON, adjustAlpha(textSub(), 0.7f), 2f),
            LinearLayout.LayoutParams(dp(15), dp(15)).apply { marginStart = dp(4) },
        )
        return row
    }

    private fun buildDivider(): View = View(this).apply {
        setBackgroundColor(if (isDarkTheme()) 0x16FFFFFF else 0x120F172A)
    }

    /** Hairline inset under the text column (iOS grouped-list style). */
    private fun buildRowDivider(): View = buildDivider().apply {
        layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 1).apply {
            marginStart = dp(47)
        }
    }

    // ───────────────────────── Bottom Capsule ─────────────────────────

    private fun buildBottomCapsule(): FrameLayout {
        val capsule = FrameLayout(this).apply {
            background = liquidGlassSurface(31f, opaque = true)
            elevation = dpf(12f)
            setPadding(dp(5), dp(5), dp(5), dp(5))
        }
        val tabW = dp((NAV_WIDTH_DP - 10) / 2)
        navIndicator = View(this).apply {
            background = liquidGlassSurface(999f, AppColors.PRIMARY)
        }
        capsule.addView(navIndicator, FrameLayout.LayoutParams(tabW, ViewGroup.LayoutParams.MATCH_PARENT))

        val row = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        tabStudyIcon = VectorGlyphView(this, Glyph.BOOK, textSub(), 2f)
        tabStudyTv = TextView(this)
        tabProfileIcon = VectorGlyphView(this, Glyph.USER, textSub(), 2f)
        tabProfileTv = TextView(this)
        row.addView(buildTabItem(tabStudyIcon, tabStudyTv, "背词") { switchTab(0) }, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.MATCH_PARENT, 1f))
        row.addView(buildTabItem(tabProfileIcon, tabProfileTv, "我的") { switchTab(1) }, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.MATCH_PARENT, 1f))
        capsule.addView(row, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        updateTabStyles(animate = false)
        return capsule
    }

    private fun buildTabItem(icon: VectorGlyphView, tv: TextView, title: String, onClick: () -> Unit): LinearLayout {
        val item = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
            attachPressBounce(0.92f) { onClick() }
        }
        item.addView(icon, LinearLayout.LayoutParams(dp(19), dp(19)))
        tv.apply {
            text = title
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14.5f)
            includeFontPadding = false
            setPadding(dp(7), 0, 0, 0)
        }
        item.addView(tv)
        return item
    }

    private fun switchTab(idx: Int, animate: Boolean = true) {
        if (currentTab == idx) return
        currentTab = idx
        val show: View = if (idx == 0) studyContainer else profilePage
        val hide: View = if (idx == 0) profilePage else studyContainer
        hide.visibility = View.GONE
        show.visibility = View.VISIBLE
        if (animate) {
            show.alpha = 0f
            show.translationY = dpf(10f)
            show.animate().alpha(1f).translationY(0f).setDuration(240L)
                .setInterpolator(DecelerateInterpolator(2f)).start()
        } else {
            show.alpha = 1f
            show.translationY = 0f
        }
        updateTabStyles(animate)
    }

    private fun updateTabStyles(animate: Boolean) {
        val active = accent()
        val inactive = textSub()
        tabStudyTv.setTextColor(if (currentTab == 0) active else inactive)
        tabStudyTv.typeface = if (currentTab == 0) Typeface.DEFAULT_BOLD else Fonts.medium
        tabStudyIcon.tint = if (currentTab == 0) active else inactive
        tabProfileTv.setTextColor(if (currentTab == 1) active else inactive)
        tabProfileTv.typeface = if (currentTab == 1) Typeface.DEFAULT_BOLD else Fonts.medium
        tabProfileIcon.tint = if (currentTab == 1) active else inactive
        val targetX = if (currentTab == 0) 0f else dp((NAV_WIDTH_DP - 10) / 2).toFloat()
        if (animate) {
            navIndicator.animate().translationX(targetX).setDuration(300L)
                .setInterpolator(android.view.animation.OvershootInterpolator(0.9f)).start()
        } else {
            navIndicator.translationX = targetX
        }
    }

    // ───────────────────────── Launch & Render ─────────────────────────

    private fun startLaunchChoreography() {
        if (launchStarted) return
        launchStarted = true
        loadingHintTv.visibility = View.GONE
        globeView.wakeUp(vy = 0.026f, vx = 0.005f)
        ValueAnimator.ofFloat(0f, 1f).apply {
            duration = 1050L
            interpolator = DecelerateInterpolator(2.6f)
            addUpdateListener { anim ->
                val v = anim.animatedValue as Float
                globeView.launchProgress = v
                val uiAlpha = ((v - 0.52f) / 0.48f).coerceIn(0f, 1f)
                topBar.alpha = uiAlpha
                topBar.translationY = -dpf(16f) * (1f - uiAlpha)
                heroCardWrap.alpha = uiAlpha
                heroCardWrap.translationY = dpf(26f) * (1f - uiAlpha)
                navCapsule.alpha = uiAlpha
                navCapsule.translationY = dpf(18f) * (1f - uiAlpha)
                if (v >= 0.99f) globeView.isLaunching = false
            }
            start()
        }
    }

    private fun loadGlobeWords() {
        if (!repo.initialized) return
        scope.launch {
            val words = repo.fetchConstellationWords(10)
            if (words.isNotEmpty()) {
                loadedBookId = repo.currentBookId
                globeView.words = words
            }
        }
    }

    private fun renderAll() {
        loadingHintTv.text = repo.initHint
        if (!repo.initialized) return

        val bookIdx = WordRepository.ALL_BOOKS.indexOfFirst { it.id == repo.currentBookId }.coerceAtLeast(0) + 1
        bookNumTv.text = bookIdx.toString().padStart(2, '0')
        bookNameTv.text = repo.currentBook.name
        goalBadge.label.text = "${repo.dailyGoal} 词/天"

        streakPill.label.text = "${repo.streakDays} 天"
        learnedPill.label.text = "${repo.bookLearnedWords} 词"
        if (repo.todayCheckedIn) {
            todayPill.bind(Glyph.CHECK, "已打卡", AppColors.KNOW)
            todayPill.background = liquidGlassSurface(999f, AppColors.KNOW)
        } else {
            todayPill.bind(Glyph.TARGET, "${repo.todayStudied}/${repo.dailyGoal}", accent())
            todayPill.background = liquidGlassSurface(999f, AppColors.PRIMARY)
        }

        bookProgressBar.progress = repo.bookProgress
        bookProgressTv.text = "${repo.bookLearnedWords}/${repo.bookTotalWords} 词"
        newBtnSubTv.text = "${repo.todayStudied}/${repo.dailyGoal} 词"
        reviewBtnSubTv.text = "${repo.dueReviewCount} 待复习"

        // Profile Tab
        profHeroSub.text = "正在学习 · ${repo.currentBook.name}"
        profStreakTv.text = "${repo.streakDays} 天"
        profTotalTv.text = "${repo.totalCheckinDays} 天"
        profLearnedTv.text = "${repo.bookLearnedWords} 词"
        profCheckinSub.text = if (repo.todayCheckedIn) "今日已打卡" else "今日未打卡"
        profCheckinSub.setTextColor(if (repo.todayCheckedIn) AppColors.KNOW else textSub())
        profFavSub.text = "${repo.favoriteWords.size} 个单词"
        profReviewSub.text = "${repo.dueReviewCount} 词待复习"
        profGoalVal.text = "${repo.dailyGoal} 词/天"
        profOrderVal.text = repo.studyOrderMode.label
        profQuizVal.text = repo.studyQuizMode.label
        profThemeVal.text = repo.themeMode.label
        profVersionVal.text = "v${UpdateService.getCurrentVersion(this)}"
    }

    private fun startStudySession(isReview: Boolean) {
        if (isReview && repo.dueReviewCount == 0) {
            startActivity(Intent(this, ReviewActivity::class.java))
            return
        }
        startActivity(
            Intent(this, StudySessionActivity::class.java).apply {
                putExtra("is_review", isReview)
            },
        )
    }

    // ───────────────────────── Liquid Glass Option Dialogs ─────────────────────────

    private fun showBookPickerDialog() {
        scope.launch {
            val stats = repo.getAllBookStats()
            if (isFinishing) return@launch
            val palette = intArrayOf(AppColors.PRIMARY, AppColors.PURPLE, AppColors.FORGET, AppColors.TEAL)
            val options = WordRepository.ALL_BOOKS.mapIndexed { i, book ->
                val (learned, total) = stats[book.id] ?: (0 to 0)
                LiquidOptionItem(
                    title = book.name,
                    subtitle = "${book.description} · 已学 $learned/$total",
                    selected = book.id == repo.currentBookId,
                    glyph = Glyph.BOOK,
                    glyphColor = palette[i % palette.size],
                ) {
                    scope.launch {
                        repo.setCurrentBook(book.id)
                        loadGlobeWords()
                    }
                }
            }
            showLiquidOptionDialog("选择词书", "切换词书后，学习进度与复习计划会分别独立保存", options, Glyph.BOOK, AppColors.PRIMARY)
        }
    }

    private fun showGoalDialog() {
        val presets = listOf(
            10 to "轻松起步 · 约 5 分钟",
            15 to "稳步积累 · 约 8 分钟",
            20 to "推荐节奏 · 约 10 分钟",
            30 to "进阶冲刺 · 约 15 分钟",
            50 to "考前突击 · 约 25 分钟",
        )
        val options = presets.map { (g, sub) ->
            LiquidOptionItem(
                title = "$g 词 / 天",
                subtitle = sub,
                selected = repo.dailyGoal == g,
                glyph = Glyph.TARGET,
                glyphColor = AppColors.ORANGE,
            ) {
                scope.launch { repo.setDailyGoal(g) }
            }
        }
        showLiquidOptionDialog("每日新词目标", "完成每日新词目标后，会自动点亮当天的打卡标记", options, Glyph.TARGET, AppColors.ORANGE)
    }

    private fun showOrderDialog() {
        val options = StudyOrderMode.values().map { mode ->
            val (glyph, sub) = when (mode) {
                StudyOrderMode.IMPORTANT -> Glyph.SPARKLE to "核心必考词优先出现，高效抓住重点"
                StudyOrderMode.RANDOM -> Glyph.SHUFFLE to "全词库随机乱序，打破位置记忆"
                StudyOrderMode.SEQUENTIAL -> Glyph.SORT to "按 A-Z 字母顺序依次推进"
            }
            LiquidOptionItem(
                title = mode.label,
                subtitle = sub,
                selected = repo.studyOrderMode == mode,
                glyph = glyph,
                glyphColor = AppColors.PURPLE,
            ) {
                scope.launch {
                    repo.setStudyOrderMode(mode)
                    Toast.makeText(this@MainActivity, mode.tip, Toast.LENGTH_SHORT).show()
                }
            }
        }
        showLiquidOptionDialog("背词出词顺序", "决定新词出现的先后顺序，随时可以切换", options, Glyph.SPARKLE, AppColors.PURPLE)
    }

    private fun showQuizModeDialog() {
        val options = StudyQuizMode.values().map { mode ->
            val (glyph, sub) = when (mode) {
                StudyQuizMode.QUIZ -> Glyph.QUIZ to "从四个中文释义中选出正确答案"
                StudyQuizMode.FLASHCARD -> Glyph.CARDS to "先回想再翻面，自评 认识 / 模糊 / 不认识"
            }
            LiquidOptionItem(
                title = mode.label,
                subtitle = sub,
                selected = repo.studyQuizMode == mode,
                glyph = glyph,
                glyphColor = AppColors.PRIMARY,
            ) {
                scope.launch { repo.setStudyQuizMode(mode) }
            }
        }
        showLiquidOptionDialog("默认学习模式", "背词与复习时默认使用的答题方式", options, Glyph.QUIZ, AppColors.PRIMARY)
    }

    private fun showThemeDialog() {
        val options = AppThemeMode.values().map { mode ->
            val (glyph, sub) = when (mode) {
                AppThemeMode.SYSTEM -> Glyph.THEME to "随系统设置自动切换浅色 / 深色"
                AppThemeMode.LIGHT -> Glyph.SUN to "通透明亮的浅色液态玻璃"
                AppThemeMode.DARK -> Glyph.MOON to "沉浸护眼的深色液态玻璃"
            }
            LiquidOptionItem(
                title = mode.label,
                subtitle = sub,
                selected = repo.themeMode == mode,
                glyph = glyph,
                glyphColor = AppColors.INDIGO,
            ) {
                scope.launch {
                    repo.setThemeMode(mode)
                    applyAppThemeMode(mode)
                }
            }
        }
        showLiquidOptionDialog("界面主题模式", "选择你喜欢的界面外观", options, Glyph.THEME, AppColors.INDIGO)
    }

    private fun manualCheckUpdate() {
        Toast.makeText(this, "正在检查最新版本…", Toast.LENGTH_SHORT).show()
        scope.launch {
            val res = UpdateService.checkForUpdate(this@MainActivity)
            if (res.errorMessage != null) {
                Toast.makeText(this@MainActivity, res.errorMessage, Toast.LENGTH_SHORT).show()
            } else if (res.hasUpdate && res.latest != null) {
                showUpdateDialog(res.currentVersion, res.latest, scope)
            } else {
                Toast.makeText(this@MainActivity, "当前已是最新版本 (v${res.currentVersion})", Toast.LENGTH_SHORT).show()
            }
        }
    }

    private companion object {
        const val STATE_TAB = "main_tab"
        const val NAV_WIDTH_DP = 248
    }
}
