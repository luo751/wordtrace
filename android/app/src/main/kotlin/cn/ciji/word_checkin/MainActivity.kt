package cn.ciji.word_checkin

import android.animation.ValueAnimator
import android.app.Dialog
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
import android.view.Window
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
    private lateinit var profileScroll: ScrollView
    private lateinit var navCapsule: FrameLayout
    private lateinit var navIndicator: View
    private lateinit var tabStudyTv: TextView
    private lateinit var tabProfileTv: TextView

    // Study Tab Views
    private lateinit var topBar: LinearLayout
    private lateinit var streakPillTv: TextView
    private lateinit var learnedPillTv: TextView
    private lateinit var todayStatusTv: TextView
    private lateinit var globeView: WordGlobeView
    private lateinit var heroCardWrap: LinearLayout
    private lateinit var bookNumTv: TextView
    private lateinit var bookNameTv: TextView
    private lateinit var goalBadgeTv: TextView
    private lateinit var bookProgressBar: CapsuleProgressView
    private lateinit var bookProgressTv: TextView
    private lateinit var newBtnSubTv: TextView
    private lateinit var reviewBtnSubTv: TextView
    private lateinit var loadingHintTv: TextView

    // Profile Tab Views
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

    private fun buildRootUi() {
        val root = AuroraBackgroundView(this)
        val contentHost = FrameLayout(this)

        studyContainer = buildStudyTab()
        profileScroll = buildProfileTab().apply { visibility = View.GONE }

        contentHost.addView(studyContainer, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        contentHost.addView(profileScroll, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))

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
        val navLp = FrameLayout.LayoutParams(dp(240), dp(62), Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL).apply {
            bottomMargin = dp(16)
        }
        root.addView(navCapsule, navLp)

        ViewCompat.setOnApplyWindowInsetsListener(root) { _, insets ->
            val sys = insets.getInsets(WindowInsetsCompat.Type.systemBars())
            studyContainer.setPadding(dp(16), sys.top + dp(10), dp(16), sys.bottom + dp(94))
            profileScroll.setPadding(0, sys.top + dp(6), 0, sys.bottom + dp(104))
            (navCapsule.layoutParams as FrameLayout.LayoutParams).bottomMargin = sys.bottom + dp(14)
            navCapsule.requestLayout()
            insets
        }

        setContentView(root)
    }

    private fun buildStudyTab(): LinearLayout {
        val col = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }

        // 1. Top floating status bar
        topBar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            alpha = 0f
            translationY = -dpf(14f)
        }
        streakPillTv = TextView(this).apply {
            text = "⚡ 0 天"
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(textPrimary())
            background = glassPillDrawable()
            setPadding(dp(12), dp(7), dp(12), dp(7))
            setOnClickListener { startActivity(Intent(this@MainActivity, CheckinCalendarActivity::class.java)) }
        }
        learnedPillTv = TextView(this).apply {
            text = "📖 0 词"
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(textPrimary())
            background = glassPillDrawable()
            setPadding(dp(12), dp(7), dp(12), dp(7))
            setOnClickListener { showBookPickerDialog() }
        }
        todayStatusTv = TextView(this).apply {
            text = "0/20"
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 11.5f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(if (isDarkTheme()) AppColors.PRIMARY_LIGHT else AppColors.PRIMARY)
            background = glassPillDrawable(AppColors.PRIMARY)
            setPadding(dp(10), dp(6), dp(10), dp(6))
            setOnClickListener { startActivity(Intent(this@MainActivity, CheckinCalendarActivity::class.java)) }
        }
        val searchBtn = TextView(this).apply {
            text = "🔍"
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            gravity = Gravity.CENTER
            background = glassPillDrawable()
            setOnClickListener { startActivity(Intent(this@MainActivity, WordSearchActivity::class.java)) }
        }

        topBar.addView(streakPillTv)
        topBar.addView(learnedPillTv, LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply { marginStart = dp(8) })
        topBar.addView(View(this), LinearLayout.LayoutParams(0, 1, 1f))
        topBar.addView(todayStatusTv)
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
            setPadding(dp(14), 0, 0, 0)
        }
        val dark = isDarkTheme()
        bookNumTv = TextView(this).apply {
            text = "01"
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(textPrimary())
            setPadding(dp(18), dp(7), dp(18), dp(7))
            background = GradientDrawable().apply {
                setColor(if (dark) 0xFF15243D.toInt() else 0xF0FFFFFF.toInt())
                cornerRadii = floatArrayOf(dpf(14f), dpf(14f), dpf(14f), dpf(14f), 0f, 0f, 0f, 0f)
            }
        }
        val addBookTab = TextView(this).apply {
            text = "+"
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(textSub())
            setPadding(dp(16), dp(6), dp(16), dp(6))
            background = GradientDrawable().apply {
                setColor(if (dark) 0x16FFFFFF else 0x77FFFFFF)
                cornerRadii = floatArrayOf(dpf(14f), dpf(14f), dpf(14f), dpf(14f), 0f, 0f, 0f, 0f)
            }
            setOnClickListener { showBookPickerDialog() }
        }
        tabRow.addView(bookNumTv)
        tabRow.addView(addBookTab, LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply { marginStart = dp(4) })
        heroCardWrap.addView(tabRow)

        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = glassCardDrawable(28f)
            setPadding(dp(20), dp(18), dp(20), dp(20))
        }
        val bookHeaderRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        bookNameTv = TextView(this).apply {
            text = "四级高频  ▾"
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 22f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(textPrimary())
            setOnClickListener { showBookPickerDialog() }
        }
        goalBadgeTv = TextView(this).apply {
            text = "目标 20词/天"
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 11.5f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(textSub())
            background = glassPillDrawable()
            setPadding(dp(10), dp(5), dp(10), dp(5))
            setOnClickListener { showGoalDialog() }
        }
        bookHeaderRow.addView(bookNameTv, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        bookHeaderRow.addView(goalBadgeTv)
        card.addView(bookHeaderRow)

        val progRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(0, dp(16), 0, dp(18))
        }
        bookProgressBar = CapsuleProgressView(this).apply {
            fillColor = AppColors.PRIMARY
        }
        bookProgressTv = TextView(this).apply {
            text = "0/3500 词 ›"
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(textSub())
            setPadding(dp(12), 0, 0, 0)
            setOnClickListener { showBookPickerDialog() }
        }
        progRow.addView(bookProgressBar, LinearLayout.LayoutParams(0, dp(7), 1f))
        progRow.addView(bookProgressTv)
        card.addView(progRow)

        val ctaRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        val newBtn = buildCtaPill("新学", "0/20 词") { tv -> newBtnSubTv = tv }
        newBtn.setOnClickListener { startStudySession(isReview = false) }
        val revBtn = buildCtaPill("复习", "0 待复习") { tv -> reviewBtnSubTv = tv }
        revBtn.setOnClickListener { startStudySession(isReview = true) }

        ctaRow.addView(newBtn, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f).apply { marginEnd = dp(10) })
        ctaRow.addView(revBtn, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        card.addView(ctaRow)

        heroCardWrap.addView(card)
        col.addView(heroCardWrap)
        return col
    }

    private fun buildCtaPill(title: String, sub: String, bindSub: (TextView) -> Unit): LinearLayout {
        val pill = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            background = glassPillDrawable(AppColors.PRIMARY, filled = true)
            setPadding(dp(18), dp(14), dp(18), dp(14))
        }
        pill.addView(
            TextView(this).apply {
                text = title
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
                typeface = Typeface.DEFAULT_BOLD
                setTextColor(Color.WHITE)
            },
            LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f),
        )
        val subTv = TextView(this).apply {
            text = sub
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(0xDDFFFFFF.toInt())
        }
        bindSub(subTv)
        pill.addView(subTv)
        return pill
    }

    private fun buildProfileTab(): ScrollView {
        val scroll = ScrollView(this).apply {
            isVerticalScrollBarEnabled = false
            clipToPadding = false
        }
        val col = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(18), dp(8), dp(18), dp(36))
        }

        col.addView(
            TextView(this).apply {
                text = "我的"
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 26f)
                typeface = Typeface.DEFAULT_BOLD
                setTextColor(textPrimary())
            },
        )
        col.addView(
            TextView(this).apply {
                text = "词迹 · 学习档案与偏好设置"
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
                setTextColor(textSub())
                setPadding(0, dp(2), 0, dp(16))
            },
        )

        // 1. 3-column Stats Card
        val statsCard = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            background = glassCardDrawable(24f)
            setPadding(dp(12), dp(18), dp(12), dp(18))
        }
        statsCard.addView(buildStatCol("连续打卡", "0 天", AppColors.AMBER) { profStreakTv = it }, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        statsCard.addView(buildStatCol("累计打卡", "0 天", AppColors.PRIMARY) { profTotalTv = it }, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        statsCard.addView(buildStatCol("已背单词", "0 词", AppColors.KNOW) { profLearnedTv = it }, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        col.addView(statsCard)

        // 2. Learning Archive Group
        col.addView(buildSectionLabel("学习档案"))
        val archiveCard = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = glassCardDrawable(24f)
            setPadding(dp(16), dp(6), dp(16), dp(6))
        }
        archiveCard.addView(buildMenuRow("📅", "学习打卡日历", "今日未打卡", { profCheckinSub = it }) {
            startActivity(Intent(this, CheckinCalendarActivity::class.java))
        })
        archiveCard.addView(buildDivider())
        archiveCard.addView(buildMenuRow("⭐", "我的生词收藏", "0 个单词", { profFavSub = it }) {
            startActivity(Intent(this, FavoritesActivity::class.java))
        })
        archiveCard.addView(buildDivider())
        archiveCard.addView(buildMenuRow("🔄", "记忆曲线复习", "0 词待复习", { profReviewSub = it }) {
            startActivity(Intent(this, ReviewActivity::class.java))
        })
        col.addView(archiveCard)

        // 3. Preferences Group
        col.addView(buildSectionLabel("学习偏好与外观"))
        val prefCard = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = glassCardDrawable(24f)
            setPadding(dp(16), dp(6), dp(16), dp(6))
        }
        prefCard.addView(buildMenuRow("🎯", "每日新词目标", "20 词/天", { profGoalVal = it }) {
            showGoalDialog()
        })
        prefCard.addView(buildDivider())
        prefCard.addView(buildMenuRow("✨", "背词出词顺序", "核心优先", { profOrderVal = it }) {
            scope.launch {
                val next = repo.cycleStudyOrderMode()
                Toast.makeText(this@MainActivity, next.tip, Toast.LENGTH_SHORT).show()
            }
        })
        prefCard.addView(buildDivider())
        prefCard.addView(buildMenuRow("📝", "默认学习模式", "四选一测验", { profQuizVal = it }) {
            scope.launch {
                val next = repo.toggleStudyQuizMode()
                Toast.makeText(this@MainActivity, "已切换为：${next.label}", Toast.LENGTH_SHORT).show()
            }
        })
        prefCard.addView(buildDivider())
        prefCard.addView(buildMenuRow("🎨", "界面主题模式", "跟随系统", { profThemeVal = it }) {
            scope.launch {
                val next = repo.cycleThemeMode()
                applyAppThemeMode(next)
            }
        })
        col.addView(prefCard)

        // 4. About & Update
        col.addView(buildSectionLabel("关于与更新"))
        val updCard = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = glassCardDrawable(24f)
            setPadding(dp(16), dp(6), dp(16), dp(6))
        }
        updCard.addView(buildMenuRow("🚀", "检查应用更新", "v${UpdateService.getCurrentVersion(this)}", { profVersionVal = it }) {
            manualCheckUpdate()
        })
        col.addView(updCard)

        scroll.addView(col)
        return scroll
    }

    private fun buildStatCol(label: String, initVal: String, color: Int, bind: (TextView) -> Unit): LinearLayout {
        val box = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
        }
        val valTv = TextView(this).apply {
            text = initVal
            gravity = Gravity.CENTER
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 20f)
            typeface = Typeface.DEFAULT_BOLD
            setTextColor(color)
        }
        bind(valTv)
        box.addView(valTv, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
        box.addView(
            TextView(this).apply {
                text = label
                gravity = Gravity.CENTER
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
                setTextColor(textSub())
                setPadding(0, dp(4), 0, 0)
            },
            LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT),
        )
        return box
    }

    private fun buildSectionLabel(text: String): TextView = TextView(this).apply {
        this.text = text
        setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
        typeface = Typeface.DEFAULT_BOLD
        setTextColor(textSub())
        setPadding(dp(6), dp(18), 0, dp(8))
    }

    private fun buildMenuRow(
        icon: String,
        title: String,
        trailing: String,
        bindTrailing: (TextView) -> Unit,
        onClick: () -> Unit,
    ): LinearLayout {
        val row = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(0, dp(14), 0, dp(14))
            setOnClickListener { onClick() }
        }
        row.addView(TextView(this).apply { text = icon; setTextSize(TypedValue.COMPLEX_UNIT_SP, 17f) })
        row.addView(
            TextView(this).apply {
                text = title
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
                typeface = Typeface.DEFAULT_BOLD
                setTextColor(textPrimary())
                setPadding(dp(12), 0, 0, 0)
            },
            LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f),
        )
        val trailTv = TextView(this).apply {
            text = trailing
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
            setTextColor(textSub())
        }
        bindTrailing(trailTv)
        row.addView(trailTv)
        row.addView(
            TextView(this).apply {
                text = " ›"
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 17f)
                setTextColor(textSub())
            },
        )
        return row
    }

    private fun buildDivider(): View = View(this).apply {
        setBackgroundColor(if (isDarkTheme()) 0x16FFFFFF else 0x120F172A)
        layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 1)
    }

    private fun buildBottomCapsule(): FrameLayout {
        val capsule = FrameLayout(this).apply {
            background = glassCardDrawable(31f)
            elevation = dpf(10f)
            setPadding(dp(5), dp(5), dp(5), dp(5))
        }
        navIndicator = View(this).apply {
            background = glassPillDrawable(AppColors.PRIMARY)
        }
        capsule.addView(navIndicator, FrameLayout.LayoutParams(dp(115), ViewGroup.LayoutParams.MATCH_PARENT))

        val row = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        tabStudyTv = TextView(this).apply {
            text = "📖 背词"
            gravity = Gravity.CENTER
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            typeface = Typeface.DEFAULT_BOLD
            setOnClickListener { switchTab(0) }
        }
        tabProfileTv = TextView(this).apply {
            text = "👤 我的"
            gravity = Gravity.CENTER
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            setOnClickListener { switchTab(1) }
        }
        row.addView(tabStudyTv, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.MATCH_PARENT, 1f))
        row.addView(tabProfileTv, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.MATCH_PARENT, 1f))
        capsule.addView(row, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
        updateTabStyles(animate = false)
        return capsule
    }

    private fun switchTab(idx: Int) {
        if (currentTab == idx) return
        currentTab = idx
        studyContainer.visibility = if (idx == 0) View.VISIBLE else View.GONE
        profileScroll.visibility = if (idx == 1) View.VISIBLE else View.GONE
        updateTabStyles(animate = true)
    }

    private fun updateTabStyles(animate: Boolean) {
        val active = if (isDarkTheme()) AppColors.PRIMARY_LIGHT else AppColors.PRIMARY
        val inactive = textSub()
        tabStudyTv.setTextColor(if (currentTab == 0) active else inactive)
        tabStudyTv.typeface = if (currentTab == 0) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
        tabProfileTv.setTextColor(if (currentTab == 1) active else inactive)
        tabProfileTv.typeface = if (currentTab == 1) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
        val targetX = if (currentTab == 0) 0f else dpf(115f)
        if (animate) {
            navIndicator.animate().translationX(targetX).setDuration(240).setInterpolator(DecelerateInterpolator(2f)).start()
        } else {
            navIndicator.translationX = targetX
        }
    }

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
        bookNumTv.text = bookIdx.toString().padLeftZero(2)
        bookNameTv.text = "${repo.currentBook.name}  ▾"
        goalBadgeTv.text = "目标 ${repo.dailyGoal}词/天"

        streakPillTv.text = "⚡ ${repo.streakDays} 天"
        learnedPillTv.text = "📖 ${repo.bookLearnedWords} 词"
        todayStatusTv.text = if (repo.todayCheckedIn) "✓ 已打卡" else "${repo.todayStudied}/${repo.dailyGoal}"
        todayStatusTv.setTextColor(if (repo.todayCheckedIn) AppColors.KNOW else (if (isDarkTheme()) AppColors.PRIMARY_LIGHT else AppColors.PRIMARY))
        todayStatusTv.background = glassPillDrawable(if (repo.todayCheckedIn) AppColors.KNOW else AppColors.PRIMARY)

        bookProgressBar.progress = repo.bookProgress
        bookProgressTv.text = "${repo.bookLearnedWords}/${repo.bookTotalWords} 词 ›"
        newBtnSubTv.text = "${repo.todayStudied}/${repo.dailyGoal} 词"
        reviewBtnSubTv.text = "${repo.dueReviewCount} 待复习"

        // Profile Tab
        profStreakTv.text = "${repo.streakDays} 天"
        profTotalTv.text = "${repo.totalCheckinDays} 天"
        profLearnedTv.text = "${repo.bookLearnedWords} 词"
        profCheckinSub.text = if (repo.todayCheckedIn) "今日已打卡" else "今日未打卡"
        profFavSub.text = "${repo.favoriteWords.size} 个单词"
        profReviewSub.text = "${repo.dueReviewCount} 词待复习"
        profGoalVal.text = "${repo.dailyGoal} 词/天"
        profOrderVal.text = repo.studyOrderMode.label
        profQuizVal.text = repo.studyQuizMode.label
        profThemeVal.text = repo.themeMode.label
        profVersionVal.text = "v${UpdateService.getCurrentVersion(this)}"
    }

    private fun String.padLeftZero(len: Int): String = padStart(len, '0')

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

    private fun showBookPickerDialog() {
        scope.launch {
            val stats = repo.getAllBookStats()
            val dialog = Dialog(this@MainActivity)
            dialog.requestWindowFeature(Window.FEATURE_NO_TITLE)
            dialog.window?.setBackgroundDrawableResource(android.R.color.transparent)

            val box = LinearLayout(this@MainActivity).apply {
                orientation = LinearLayout.VERTICAL
                background = glassCardDrawable(26f)
                setPadding(dp(20), dp(18), dp(20), dp(18))
            }
            box.addView(
                TextView(this@MainActivity).apply {
                    text = "选择词书"
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 18f)
                    typeface = Typeface.DEFAULT_BOLD
                    setTextColor(textPrimary())
                    setPadding(0, 0, 0, dp(12))
                },
            )
            for (book in WordRepository.ALL_BOOKS) {
                val selected = book.id == repo.currentBookId
                val (learned, total) = stats[book.id] ?: (0 to 0)
                val row = LinearLayout(this@MainActivity).apply {
                    orientation = LinearLayout.VERTICAL
                    background = glassCardDrawable(18f, if (selected) AppColors.PRIMARY else null)
                    setPadding(dp(14), dp(12), dp(14), dp(12))
                    setOnClickListener {
                        scope.launch {
                            repo.setCurrentBook(book.id)
                            loadGlobeWords()
                        }
                        dialog.dismiss()
                    }
                }
                row.addView(
                    TextView(this@MainActivity).apply {
                        text = if (selected) "${book.name}  ✓" else book.name
                        setTextSize(TypedValue.COMPLEX_UNIT_SP, 15.5f)
                        typeface = Typeface.DEFAULT_BOLD
                        setTextColor(if (selected) AppColors.PRIMARY else textPrimary())
                    },
                )
                row.addView(
                    TextView(this@MainActivity).apply {
                        text = "${book.description} · 已学 $learned/$total"
                        setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
                        setTextColor(textSub())
                        setPadding(0, dp(3), 0, 0)
                    },
                )
                box.addView(
                    row,
                    LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
                        bottomMargin = dp(10)
                    },
                )
            }
            dialog.setContentView(box)
            dialog.window?.setLayout((resources.displayMetrics.widthPixels * 0.90).toInt(), ViewGroup.LayoutParams.WRAP_CONTENT)
            dialog.show()
        }
    }

    private fun showGoalDialog() {
        val presets = intArrayOf(10, 15, 20, 30, 50)
        val dialog = Dialog(this)
        dialog.requestWindowFeature(Window.FEATURE_NO_TITLE)
        dialog.window?.setBackgroundDrawableResource(android.R.color.transparent)
        val box = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = glassCardDrawable(26f)
            setPadding(dp(20), dp(18), dp(20), dp(20))
        }
        box.addView(
            TextView(this).apply {
                text = "每日新词目标"
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 18f)
                typeface = Typeface.DEFAULT_BOLD
                setTextColor(textPrimary())
            },
        )
        box.addView(
            TextView(this).apply {
                text = "完成每日新词目标后，会自动点亮当天的打卡标记。"
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
                setTextColor(textSub())
                setPadding(0, dp(4), 0, dp(14))
            },
        )
        val row = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        for (g in presets) {
            val active = repo.dailyGoal == g
            val btn = TextView(this).apply {
                text = "$g"
                gravity = Gravity.CENTER
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
                typeface = Typeface.DEFAULT_BOLD
                setTextColor(if (active) Color.WHITE else textPrimary())
                background = glassPillDrawable(AppColors.PRIMARY, filled = active)
                setPadding(0, dp(10), 0, dp(10))
                setOnClickListener {
                    scope.launch { repo.setDailyGoal(g) }
                    dialog.dismiss()
                }
            }
            row.addView(btn, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f).apply { marginEnd = dp(6) })
        }
        box.addView(row)
        dialog.setContentView(box)
        dialog.window?.setLayout((resources.displayMetrics.widthPixels * 0.88).toInt(), ViewGroup.LayoutParams.WRAP_CONTENT)
        dialog.show()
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
}
