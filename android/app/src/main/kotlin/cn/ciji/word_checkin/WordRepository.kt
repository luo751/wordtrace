package cn.ciji.word_checkin

import android.content.ContentValues
import android.content.Context
import android.content.SharedPreferences
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.io.BufferedReader
import java.io.InputStreamReader
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import java.util.concurrent.CopyOnWriteArrayList
import java.util.zip.GZIPInputStream

/**
 * Pure native SQLite + SharedPreferences repository.
 * 100% schema- and key-compatible with Flutter v3.2.0 (`word_checkin_v2.db` + `FlutterSharedPreferences`)
 * so upgrading to v3.3.0 preserves all learned words, check-in records, streak, and favorites losslessly.
 */
class WordRepository private constructor(private val appContext: Context) {

    companion object {
        @Volatile
        private var instance: WordRepository? = null

        fun get(context: Context): WordRepository {
            return instance ?: synchronized(this) {
                instance ?: WordRepository(context.applicationContext).also { instance = it }
            }
        }

        private const val CURRENT_DICT_VERSION = 2
        private val REVIEW_INTERVALS = intArrayOf(1, 2, 4, 7, 15, 30)

        val ALL_BOOKS = listOf(
            WordBookMeta("cet4", "四级高频", "大学英语四级核心精炼（3500词）", "words/cet4.json.gz"),
            WordBookMeta("cet6", "六级高频", "大学英语六级高阶精炼（3500词）", "words/cet6.json.gz"),
            WordBookMeta("kaoyan", "考研核心", "考研英语大纲核心精炼（3800词）", "words/kaoyan.json.gz"),
            WordBookMeta("high_school", "高中核心", "高中高考核心精炼（3200词）", "words/high_school.json.gz"),
        )

        fun formatDateKey(cal: Calendar): String {
            val y = cal.get(Calendar.YEAR)
            val m = cal.get(Calendar.MONTH) + 1
            val d = cal.get(Calendar.DAY_OF_MONTH)
            return String.format(Locale.US, "%04d-%02d-%02d", y, m, d)
        }

        fun todayKey(): String = formatDateKey(Calendar.getInstance())

        fun offsetDateKey(daysOffset: Int): String {
            val cal = Calendar.getInstance()
            cal.add(Calendar.DAY_OF_YEAR, daysOffset)
            return formatDateKey(cal)
        }

        fun parseDateKey(key: String): Calendar {
            val cal = Calendar.getInstance()
            try {
                val sdf = SimpleDateFormat("yyyy-MM-dd", Locale.US)
                val d = sdf.parse(key)
                if (d != null) cal.time = d
            } catch (_: Exception) {
            }
            cal.set(Calendar.HOUR_OF_DAY, 0)
            cal.set(Calendar.MINUTE, 0)
            cal.set(Calendar.SECOND, 0)
            cal.set(Calendar.MILLISECOND, 0)
            return cal
        }
    }

    private val prefs: SharedPreferences =
        appContext.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)

    private val dbHelper = object : SQLiteOpenHelper(appContext, "word_checkin_v2.db", null, 1) {
        override fun onCreate(db: SQLiteDatabase) {
            db.execSQL(
                """
                CREATE TABLE IF NOT EXISTS words (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    book_id TEXT NOT NULL,
                    word TEXT NOT NULL,
                    phonetic TEXT,
                    meaning TEXT,
                    example TEXT,
                    example_cn TEXT
                )
                """.trimIndent(),
            )
            db.execSQL("CREATE INDEX IF NOT EXISTS idx_words_book ON words(book_id)")
            db.execSQL("CREATE INDEX IF NOT EXISTS idx_words_word ON words(word)")

            db.execSQL(
                """
                CREATE TABLE IF NOT EXISTS word_progress (
                    word_id INTEGER PRIMARY KEY,
                    stage INTEGER NOT NULL DEFAULT 0,
                    next_review_date TEXT NOT NULL,
                    last_studied_date TEXT NOT NULL,
                    review_count INTEGER NOT NULL DEFAULT 0
                )
                """.trimIndent(),
            )
            db.execSQL("CREATE INDEX IF NOT EXISTS idx_progress_due ON word_progress(next_review_date)")

            db.execSQL(
                """
                CREATE TABLE IF NOT EXISTS favorites (
                    word_id INTEGER PRIMARY KEY,
                    created_at INTEGER NOT NULL
                )
                """.trimIndent(),
            )

            db.execSQL(
                """
                CREATE TABLE IF NOT EXISTS daily_records (
                    date_key TEXT PRIMARY KEY,
                    studied_count INTEGER NOT NULL DEFAULT 0,
                    reviewed_count INTEGER NOT NULL DEFAULT 0,
                    checked_in INTEGER NOT NULL DEFAULT 0,
                    note TEXT NOT NULL DEFAULT ''
                )
                """.trimIndent(),
            )
        }

        override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) = Unit
    }

    private val listeners = CopyOnWriteArrayList<() -> Unit>()

    @Volatile var initialized = false
        private set
    @Volatile var loading = true
        private set
    @Volatile var initHint = "正在准备词库…"
        private set

    var currentBookId: String = "cet4"
        private set
    var dailyGoal: Int = 20
        private set
    var studyOrderMode: StudyOrderMode = StudyOrderMode.IMPORTANT
        private set
    var studyQuizMode: StudyQuizMode = StudyQuizMode.QUIZ
        private set
    var themeMode: AppThemeMode = AppThemeMode.SYSTEM
        private set

    var bookTotalWords: Int = 0
        private set
    var bookLearnedWords: Int = 0
        private set
    var dueReviewCount: Int = 0
        private set
    var todayStudied: Int = 0
        private set
    var todayReviewed: Int = 0
        private set
    var todayCheckedIn: Boolean = false
        private set
    var streakDays: Int = 0
        private set
    var totalCheckinDays: Int = 0
        private set

    var favoriteIds: Set<Int> = emptySet()
        private set
    var favoriteWords: List<WordEntry> = emptyList()
        private set
    var recordsByDate: Map<String, DailyRecord> = emptyMap()
        private set

    val currentBook: WordBookMeta
        get() = ALL_BOOKS.firstOrNull { it.id == currentBookId } ?: ALL_BOOKS.first()

    val bookProgress: Float
        get() = if (bookTotalWords <= 0) 0f else (bookLearnedWords.toFloat() / bookTotalWords).coerceIn(0f, 1f)

    fun addListener(listener: () -> Unit) {
        listeners.add(listener)
    }

    fun removeListener(listener: () -> Unit) {
        listeners.remove(listener)
    }

    private fun notifyListeners() {
        for (l in listeners) l()
    }

    private fun readPrefInt(key: String, default: Int): Int {
        val k = "flutter.$key"
        return try {
            if (prefs.contains(k)) prefs.getLong(k, default.toLong()).toInt() else default
        } catch (_: ClassCastException) {
            try {
                prefs.getInt(k, default)
            } catch (_: Exception) {
                default
            }
        }
    }

    private fun writePrefInt(key: String, value: Int) {
        prefs.edit().putLong("flutter.$key", value.toLong()).apply()
    }

    private fun readPrefString(key: String, default: String): String {
        return prefs.getString("flutter.$key", default) ?: default
    }

    private fun writePrefString(key: String, value: String) {
        prefs.edit().putString("flutter.$key", value).apply()
    }

    fun readThemeModeSync(): AppThemeMode {
        return AppThemeMode.fromIndex(readPrefInt("theme_mode", 0))
    }

    suspend fun init() = withContext(Dispatchers.IO) {
        if (initialized) return@withContext
        loading = true
        currentBookId = readPrefString("current_book_id", "cet4")
        if (ALL_BOOKS.none { it.id == currentBookId }) currentBookId = "cet4"
        dailyGoal = readPrefInt("daily_goal", 20).coerceIn(5, 200)
        studyOrderMode = StudyOrderMode.fromIndex(readPrefInt("study_order_mode", 0))
        studyQuizMode = StudyQuizMode.fromIndex(readPrefInt("study_quiz_mode", 0))
        themeMode = AppThemeMode.fromIndex(readPrefInt("theme_mode", 0))

        seedIfNeeded()
        refreshDashboardInternal()

        initialized = true
        loading = false
        withContext(Dispatchers.Main) { notifyListeners() }
    }

    private fun seedIfNeeded() {
        val db = dbHelper.writableDatabase
        val existingCount = querySingleInt(db, "SELECT COUNT(*) FROM words")
        val savedDictVer = readPrefInt("dict_version", 1)
        if (existingCount > 0 && savedDictVer >= CURRENT_DICT_VERSION) return

        // Lossless migration if upgrading from v1 dict
        val oldProgress = mutableMapOf<String, Quad<Int, String, String, Int>>()
        val oldFavorites = mutableMapOf<String, Long>()
        if (existingCount > 0) {
            db.rawQuery(
                """
                SELECT w.book_id, w.word, p.stage, p.next_review_date, p.last_studied_date, p.review_count
                FROM word_progress p JOIN words w ON w.id = p.word_id
                """.trimIndent(),
                null,
            ).use { c ->
                while (c.moveToNext()) {
                    val key = "${c.getString(0)}:${c.getString(1).lowercase(Locale.US)}"
                    oldProgress[key] = Quad(c.getInt(2), c.getString(3), c.getString(4), c.getInt(5))
                }
            }
            db.rawQuery(
                "SELECT w.book_id, w.word, f.created_at FROM favorites f JOIN words w ON w.id = f.word_id",
                null,
            ).use { c ->
                while (c.moveToNext()) {
                    val key = "${c.getString(0)}:${c.getString(1).lowercase(Locale.US)}"
                    oldFavorites[key] = c.getLong(2)
                }
            }
        }

        db.beginTransaction()
        try {
            if (existingCount > 0) {
                db.delete("favorites", null, null)
                db.delete("word_progress", null, null)
                db.delete("words", null, null)
            }

            val insertWord = db.compileStatement(
                "INSERT INTO words (book_id, word, phonetic, meaning, example, example_cn) VALUES (?, ?, ?, ?, ?, ?)",
            )
            val insertProg = db.compileStatement(
                "INSERT OR REPLACE INTO word_progress (word_id, stage, next_review_date, last_studied_date, review_count) VALUES (?, ?, ?, ?, ?)",
            )
            val insertFav = db.compileStatement(
                "INSERT OR REPLACE INTO favorites (word_id, created_at) VALUES (?, ?)",
            )

            for (book in ALL_BOOKS) {
                initHint = "正在装载 ${book.name}…"
                val jsonText = appContext.assets.open(book.assetPath).use { raw ->
                    GZIPInputStream(raw).use { gz ->
                        BufferedReader(InputStreamReader(gz, Charsets.UTF_8)).readText()
                    }
                }
                val root = JSONObject(jsonText)
                val arr = root.getJSONArray("words")
                for (i in 0 until arr.length()) {
                    val obj = arr.getJSONObject(i)
                    val w = obj.optString("word", "").trim()
                    if (w.isEmpty()) continue
                    insertWord.clearBindings()
                    insertWord.bindString(1, book.id)
                    insertWord.bindString(2, w)
                    insertWord.bindString(3, obj.optString("phonetic", ""))
                    insertWord.bindString(4, obj.optString("meaning", ""))
                    insertWord.bindString(5, obj.optString("example", ""))
                    insertWord.bindString(6, obj.optString("example_cn", ""))
                    val newId = insertWord.executeInsert()

                    val k = "${book.id}:${w.lowercase(Locale.US)}"
                    oldProgress[k]?.let { p ->
                        insertProg.clearBindings()
                        insertProg.bindLong(1, newId)
                        insertProg.bindLong(2, p.first.toLong())
                        insertProg.bindString(3, p.second)
                        insertProg.bindString(4, p.third)
                        insertProg.bindLong(5, p.fourth.toLong())
                        insertProg.executeInsert()
                    }
                    oldFavorites[k]?.let { ts ->
                        insertFav.clearBindings()
                        insertFav.bindLong(1, newId)
                        insertFav.bindLong(2, ts)
                        insertFav.executeInsert()
                    }
                }
            }
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
        writePrefInt("dict_version", CURRENT_DICT_VERSION)
    }

    private data class Quad<A, B, C, D>(val first: A, val second: B, val third: C, val fourth: D)

    private fun querySingleInt(db: SQLiteDatabase, sql: String, args: Array<String>? = null): Int {
        db.rawQuery(sql, args).use { c ->
            return if (c.moveToFirst()) c.getInt(0) else 0
        }
    }

    suspend fun refreshDashboard() = withContext(Dispatchers.IO) {
        refreshDashboardInternal()
        withContext(Dispatchers.Main) { notifyListeners() }
    }

    private fun refreshDashboardInternal() {
        val db = dbHelper.readableDatabase
        val today = todayKey()

        bookTotalWords = querySingleInt(db, "SELECT COUNT(*) FROM words WHERE book_id = ?", arrayOf(currentBookId))
        bookLearnedWords = querySingleInt(
            db,
            "SELECT COUNT(*) FROM word_progress p JOIN words w ON w.id = p.word_id WHERE w.book_id = ?",
            arrayOf(currentBookId),
        )
        dueReviewCount = querySingleInt(
            db,
            "SELECT COUNT(*) FROM word_progress p JOIN words w ON w.id = p.word_id WHERE w.book_id = ? AND p.next_review_date <= ?",
            arrayOf(currentBookId, today),
        )

        val recMap = LinkedHashMap<String, DailyRecord>()
        var totalCheckins = 0
        db.rawQuery("SELECT date_key, studied_count, reviewed_count, checked_in, note FROM daily_records ORDER BY date_key DESC", null).use { c ->
            while (c.moveToNext()) {
                val dk = c.getString(0)
                val checked = c.getInt(3) == 1
                if (checked) totalCheckins++
                recMap[dk] = DailyRecord(
                    dateKey = dk,
                    studiedCount = c.getInt(1),
                    reviewedCount = c.getInt(2),
                    checkedIn = checked,
                    note = c.getString(4) ?: "",
                )
            }
        }
        recordsByDate = recMap
        totalCheckinDays = totalCheckins

        val todayRec = recMap[today]
        todayStudied = todayRec?.studiedCount ?: 0
        todayReviewed = todayRec?.reviewedCount ?: 0
        todayCheckedIn = todayRec?.checkedIn ?: false
        streakDays = computeStreak(recMap)

        val favIds = HashSet<Int>()
        val favList = ArrayList<WordEntry>()
        db.rawQuery(
            """
            SELECT w.id, w.book_id, w.word, w.phonetic, w.meaning, w.example, w.example_cn, COALESCE(p.stage, 0)
            FROM favorites f
            JOIN words w ON w.id = f.word_id
            LEFT JOIN word_progress p ON p.word_id = w.id
            ORDER BY f.created_at DESC
            """.trimIndent(),
            null,
        ).use { c ->
            while (c.moveToNext()) {
                val id = c.getInt(0)
                favIds.add(id)
                favList.add(
                    WordEntry(
                        id = id,
                        bookId = c.getString(1),
                        word = c.getString(2),
                        phonetic = c.getString(3) ?: "",
                        meaning = c.getString(4) ?: "",
                        example = c.getString(5) ?: "",
                        exampleCn = c.getString(6) ?: "",
                        stage = c.getInt(7),
                        isFavorite = true,
                    ),
                )
            }
        }
        favoriteIds = favIds
        favoriteWords = favList
    }

    private fun computeStreak(map: Map<String, DailyRecord>): Int {
        val cal = Calendar.getInstance()
        if (map[formatDateKey(cal)]?.checkedIn != true) {
            cal.add(Calendar.DAY_OF_YEAR, -1)
        }
        var streak = 0
        while (map[formatDateKey(cal)]?.checkedIn == true) {
            streak++
            cal.add(Calendar.DAY_OF_YEAR, -1)
        }
        return streak
    }

    fun isFavorite(wordId: Int): Boolean = favoriteIds.contains(wordId)

    suspend fun setCurrentBook(bookId: String) = withContext(Dispatchers.IO) {
        if (ALL_BOOKS.none { it.id == bookId }) return@withContext
        currentBookId = bookId
        writePrefString("current_book_id", bookId)
        refreshDashboardInternal()
        withContext(Dispatchers.Main) { notifyListeners() }
    }

    suspend fun setDailyGoal(goal: Int) = withContext(Dispatchers.IO) {
        dailyGoal = goal.coerceIn(5, 200)
        writePrefInt("daily_goal", dailyGoal)
        withContext(Dispatchers.Main) { notifyListeners() }
    }

    suspend fun setStudyOrderMode(mode: StudyOrderMode) = withContext(Dispatchers.IO) {
        studyOrderMode = mode
        writePrefInt("study_order_mode", mode.index)
        withContext(Dispatchers.Main) { notifyListeners() }
    }

    suspend fun cycleStudyOrderMode(): StudyOrderMode = withContext(Dispatchers.IO) {
        studyOrderMode = studyOrderMode.next()
        writePrefInt("study_order_mode", studyOrderMode.index)
        withContext(Dispatchers.Main) { notifyListeners() }
        studyOrderMode
    }

    suspend fun setStudyQuizMode(mode: StudyQuizMode) = withContext(Dispatchers.IO) {
        studyQuizMode = mode
        writePrefInt("study_quiz_mode", mode.index)
        withContext(Dispatchers.Main) { notifyListeners() }
    }

    suspend fun toggleStudyQuizMode(): StudyQuizMode = withContext(Dispatchers.IO) {
        studyQuizMode = studyQuizMode.toggle()
        writePrefInt("study_quiz_mode", studyQuizMode.index)
        withContext(Dispatchers.Main) { notifyListeners() }
        studyQuizMode
    }

    suspend fun setThemeMode(mode: AppThemeMode) = withContext(Dispatchers.IO) {
        themeMode = mode
        writePrefInt("theme_mode", mode.index)
        withContext(Dispatchers.Main) { notifyListeners() }
    }

    suspend fun cycleThemeMode(): AppThemeMode = withContext(Dispatchers.IO) {
        themeMode = themeMode.next()
        writePrefInt("theme_mode", themeMode.index)
        withContext(Dispatchers.Main) { notifyListeners() }
        themeMode
    }

    suspend fun getAllBookStats(): Map<String, Pair<Int, Int>> = withContext(Dispatchers.IO) {
        val db = dbHelper.readableDatabase
        val result = LinkedHashMap<String, Pair<Int, Int>>()
        for (book in ALL_BOOKS) {
            val total = querySingleInt(db, "SELECT COUNT(*) FROM words WHERE book_id = ?", arrayOf(book.id))
            val learned = querySingleInt(
                db,
                "SELECT COUNT(*) FROM word_progress p JOIN words w ON w.id = p.word_id WHERE w.book_id = ?",
                arrayOf(book.id),
            )
            result[book.id] = learned to total
        }
        result
    }

    suspend fun fetchConstellationWords(count: Int = 10): List<WordEntry> = withContext(Dispatchers.IO) {
        val db = dbHelper.readableDatabase
        val list = ArrayList<WordEntry>()
        db.rawQuery(
            """
            SELECT w.id, w.book_id, w.word, w.phonetic, w.meaning, w.example, w.example_cn, COALESCE(p.stage, 0)
            FROM words w
            LEFT JOIN word_progress p ON p.word_id = w.id
            WHERE w.book_id = ? AND LENGTH(w.word) BETWEEN 4 AND 12
            ORDER BY RANDOM()
            LIMIT ?
            """.trimIndent(),
            arrayOf(currentBookId, count.toString()),
        ).use { c ->
            while (c.moveToNext()) {
                val id = c.getInt(0)
                list.add(
                    WordEntry(
                        id = id,
                        bookId = c.getString(1),
                        word = c.getString(2),
                        phonetic = c.getString(3) ?: "",
                        meaning = c.getString(4) ?: "",
                        example = c.getString(5) ?: "",
                        exampleCn = c.getString(6) ?: "",
                        stage = c.getInt(7),
                        isFavorite = favoriteIds.contains(id),
                    ),
                )
            }
        }
        list
    }

    suspend fun fetchNewWordsForSession(limit: Int? = null): List<WordEntry> = withContext(Dispatchers.IO) {
        val db = dbHelper.readableDatabase
        val target = limit ?: (dailyGoal - todayStudied).coerceAtLeast(10).coerceAtMost(dailyGoal.coerceAtLeast(10))
        val poolLimit = if (studyOrderMode == StudyOrderMode.IMPORTANT) target * 3 else target
        val orderClause = when (studyOrderMode) {
            StudyOrderMode.RANDOM -> "ORDER BY RANDOM()"
            StudyOrderMode.SEQUENTIAL -> "ORDER BY LOWER(w.word) ASC"
            StudyOrderMode.IMPORTANT -> "ORDER BY w.id ASC"
        }
        val list = ArrayList<WordEntry>()
        db.rawQuery(
            """
            SELECT w.id, w.book_id, w.word, w.phonetic, w.meaning, w.example, w.example_cn
            FROM words w
            LEFT JOIN word_progress p ON p.word_id = w.id
            WHERE w.book_id = ? AND p.word_id IS NULL
            $orderClause
            LIMIT ?
            """.trimIndent(),
            arrayOf(currentBookId, poolLimit.toString()),
        ).use { c ->
            while (c.moveToNext()) {
                val id = c.getInt(0)
                list.add(
                    WordEntry(
                        id = id,
                        bookId = c.getString(1),
                        word = c.getString(2),
                        phonetic = c.getString(3) ?: "",
                        meaning = c.getString(4) ?: "",
                        example = c.getString(5) ?: "",
                        exampleCn = c.getString(6) ?: "",
                        stage = 0,
                        isFavorite = favoriteIds.contains(id),
                    ),
                )
            }
        }
        if (studyOrderMode == StudyOrderMode.IMPORTANT) {
            list.sortByDescending { it.importanceLevel }
            list.take(target)
        } else {
            list
        }
    }

    suspend fun fetchDueReviewWords(limit: Int = 30): List<WordEntry> = withContext(Dispatchers.IO) {
        val db = dbHelper.readableDatabase
        val today = todayKey()
        val list = ArrayList<WordEntry>()
        db.rawQuery(
            """
            SELECT w.id, w.book_id, w.word, w.phonetic, w.meaning, w.example, w.example_cn, p.stage
            FROM word_progress p
            JOIN words w ON w.id = p.word_id
            WHERE w.book_id = ? AND p.next_review_date <= ?
            ORDER BY p.next_review_date ASC, p.stage ASC
            LIMIT ?
            """.trimIndent(),
            arrayOf(currentBookId, today, limit.toString()),
        ).use { c ->
            while (c.moveToNext()) {
                val id = c.getInt(0)
                list.add(
                    WordEntry(
                        id = id,
                        bookId = c.getString(1),
                        word = c.getString(2),
                        phonetic = c.getString(3) ?: "",
                        meaning = c.getString(4) ?: "",
                        example = c.getString(5) ?: "",
                        exampleCn = c.getString(6) ?: "",
                        stage = c.getInt(7),
                        isFavorite = favoriteIds.contains(id),
                    ),
                )
            }
        }
        list
    }

    suspend fun fetchQuizDistractors(excludeWordId: Int, count: Int = 3): List<String> = withContext(Dispatchers.IO) {
        val db = dbHelper.readableDatabase
        val list = ArrayList<String>()
        db.rawQuery(
            "SELECT meaning FROM words WHERE book_id = ? AND id != ? AND meaning != '' ORDER BY RANDOM() LIMIT ?",
            arrayOf(currentBookId, excludeWordId.toString(), count.toString()),
        ).use { c ->
            while (c.moveToNext()) {
                val m = c.getString(0)?.trim().orEmpty()
                if (m.isNotEmpty()) list.add(m)
            }
        }
        list
    }

    suspend fun recordWordStudy(word: WordEntry, quality: Int, isReview: Boolean) = withContext(Dispatchers.IO) {
        val db = dbHelper.writableDatabase
        val today = todayKey()
        // quality: 0 = forgot, 1 = vague, 2 = know
        val newStage = when (quality) {
            2 -> (word.stage + 1).coerceAtMost(REVIEW_INTERVALS.size)
            1 -> word.stage.coerceAtLeast(1)
            else -> 0
        }
        val nextDays = when (quality) {
            0 -> 1
            1 -> 1
            else -> REVIEW_INTERVALS[(newStage - 1).coerceIn(0, REVIEW_INTERVALS.lastIndex)]
        }
        val nextDate = offsetDateKey(nextDays)

        val cv = ContentValues().apply {
            put("word_id", word.id)
            put("stage", newStage)
            put("next_review_date", nextDate)
            put("last_studied_date", today)
            put("review_count", word.stage + 1)
        }
        db.insertWithOnConflict("word_progress", null, cv, SQLiteDatabase.CONFLICT_REPLACE)

        // Update daily_records
        val existing = recordsByDate[today]
        val newStudied = (existing?.studiedCount ?: 0) + if (isReview) 0 else 1
        val newReviewed = (existing?.reviewedCount ?: 0) + if (isReview) 1 else 0
        val checkedIn = (existing?.checkedIn == true) || newStudied >= dailyGoal || (isReview && newReviewed >= 10)
        val recCv = ContentValues().apply {
            put("date_key", today)
            put("studied_count", newStudied)
            put("reviewed_count", newReviewed)
            put("checked_in", if (checkedIn) 1 else 0)
            put("note", existing?.note ?: "")
        }
        db.insertWithOnConflict("daily_records", null, recCv, SQLiteDatabase.CONFLICT_REPLACE)

        refreshDashboardInternal()
        withContext(Dispatchers.Main) { notifyListeners() }
    }

    suspend fun toggleFavorite(wordId: Int): Boolean = withContext(Dispatchers.IO) {
        val db = dbHelper.writableDatabase
        val nowFav = if (favoriteIds.contains(wordId)) {
            db.delete("favorites", "word_id = ?", arrayOf(wordId.toString()))
            false
        } else {
            val cv = ContentValues().apply {
                put("word_id", wordId)
                put("created_at", System.currentTimeMillis())
            }
            db.insertWithOnConflict("favorites", null, cv, SQLiteDatabase.CONFLICT_REPLACE)
            true
        }
        refreshDashboardInternal()
        withContext(Dispatchers.Main) { notifyListeners() }
        nowFav
    }

    suspend fun saveDailyNote(dateKey: String, note: String) = withContext(Dispatchers.IO) {
        val db = dbHelper.writableDatabase
        val existing = recordsByDate[dateKey]
        val cv = ContentValues().apply {
            put("date_key", dateKey)
            put("studied_count", existing?.studiedCount ?: 0)
            put("reviewed_count", existing?.reviewedCount ?: 0)
            put("checked_in", if (existing?.checkedIn == true) 1 else 0)
            put("note", note.trim())
        }
        db.insertWithOnConflict("daily_records", null, cv, SQLiteDatabase.CONFLICT_REPLACE)
        refreshDashboardInternal()
        withContext(Dispatchers.Main) { notifyListeners() }
    }

    suspend fun searchWords(query: String, limit: Int = 50): List<WordEntry> = withContext(Dispatchers.IO) {
        val q = query.trim()
        if (q.isEmpty()) return@withContext emptyList()
        val db = dbHelper.readableDatabase
        val like = "%$q%"
        val list = ArrayList<WordEntry>()
        db.rawQuery(
            """
            SELECT w.id, w.book_id, w.word, w.phonetic, w.meaning, w.example, w.example_cn, COALESCE(p.stage, 0)
            FROM words w
            LEFT JOIN word_progress p ON p.word_id = w.id
            WHERE w.word LIKE ? OR w.meaning LIKE ?
            ORDER BY CASE WHEN w.book_id = ? THEN 0 ELSE 1 END,
                     CASE WHEN LOWER(w.word) = LOWER(?) THEN 0 WHEN LOWER(w.word) LIKE LOWER(?) THEN 1 ELSE 2 END,
                     LENGTH(w.word) ASC
            LIMIT ?
            """.trimIndent(),
            arrayOf(like, like, currentBookId, q, "$q%", limit.toString()),
        ).use { c ->
            while (c.moveToNext()) {
                val id = c.getInt(0)
                list.add(
                    WordEntry(
                        id = id,
                        bookId = c.getString(1),
                        word = c.getString(2),
                        phonetic = c.getString(3) ?: "",
                        meaning = c.getString(4) ?: "",
                        example = c.getString(5) ?: "",
                        exampleCn = c.getString(6) ?: "",
                        stage = c.getInt(7),
                        isFavorite = favoriteIds.contains(id),
                    ),
                )
            }
        }
        list
    }

    // =========================================================================
    // Consistent Non-Contradictory Hacker Console Engine
    // =========================================================================

    private fun syncWordProgressToCount(db: SQLiteDatabase, targetCount: Int, dateKey: String) {
        val clamped = targetCount.coerceIn(0, bookTotalWords)
        val current = querySingleInt(
            db,
            "SELECT COUNT(*) FROM word_progress p JOIN words w ON w.id = p.word_id WHERE w.book_id = ?",
            arrayOf(currentBookId),
        )
        if (clamped > current) {
            val need = clamped - current
            val nextDate = offsetDateKey(2)
            val ids = ArrayList<Int>(need)
            db.rawQuery(
                """
                SELECT w.id FROM words w
                LEFT JOIN word_progress p ON p.word_id = w.id
                WHERE w.book_id = ? AND p.word_id IS NULL
                ORDER BY w.id ASC LIMIT ?
                """.trimIndent(),
                arrayOf(currentBookId, need.toString()),
            ).use { c ->
                while (c.moveToNext()) ids.add(c.getInt(0))
            }
            val stmt = db.compileStatement(
                "INSERT OR REPLACE INTO word_progress (word_id, stage, next_review_date, last_studied_date, review_count) VALUES (?, 1, ?, ?, 1)",
            )
            for (id in ids) {
                stmt.clearBindings()
                stmt.bindLong(1, id.toLong())
                stmt.bindString(2, nextDate)
                stmt.bindString(3, dateKey)
                stmt.executeInsert()
            }
        } else if (clamped < current) {
            val drop = current - clamped
            val ids = ArrayList<Int>(drop)
            db.rawQuery(
                """
                SELECT p.word_id FROM word_progress p
                JOIN words w ON w.id = p.word_id
                WHERE w.book_id = ?
                ORDER BY p.last_studied_date DESC, p.word_id DESC LIMIT ?
                """.trimIndent(),
                arrayOf(currentBookId, drop.toString()),
            ).use { c ->
                while (c.moveToNext()) ids.add(c.getInt(0))
            }
            for (id in ids) {
                db.delete("word_progress", "word_id = ?", arrayOf(id.toString()))
            }
        }
    }

    suspend fun hackSetConsistentDateCheckin(dateKey: String, checkedIn: Boolean): String = withContext(Dispatchers.IO) {
        val db = dbHelper.writableDatabase
        val existing = recordsByDate[dateKey]
        val wasChecked = existing?.checkedIn == true
        db.beginTransaction()
        try {
            if (checkedIn) {
                val studied = (existing?.studiedCount ?: 0).coerceAtLeast(dailyGoal)
                val cv = ContentValues().apply {
                    put("date_key", dateKey)
                    put("studied_count", studied)
                    put("reviewed_count", existing?.reviewedCount ?: 0)
                    put("checked_in", 1)
                    put("note", existing?.note ?: "")
                }
                db.insertWithOnConflict("daily_records", null, cv, SQLiteDatabase.CONFLICT_REPLACE)
                if (!wasChecked) {
                    syncWordProgressToCount(db, bookLearnedWords + dailyGoal, dateKey)
                }
            } else {
                val cv = ContentValues().apply {
                    put("date_key", dateKey)
                    put("studied_count", 0)
                    put("reviewed_count", 0)
                    put("checked_in", 0)
                    put("note", existing?.note ?: "")
                }
                db.insertWithOnConflict("daily_records", null, cv, SQLiteDatabase.CONFLICT_REPLACE)
                if (wasChecked) {
                    syncWordProgressToCount(db, (bookLearnedWords - dailyGoal).coerceAtLeast(0), dateKey)
                }
            }
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
        refreshDashboardInternal()
        withContext(Dispatchers.Main) { notifyListeners() }
        if (checkedIn) {
            "$dateKey 已设为「已打卡」→ 已背 $bookLearnedWords 词，连续 $streakDays 天，累计 $totalCheckinDays 天"
        } else {
            "$dateKey 已取消打卡 → 已背 $bookLearnedWords 词，连续 $streakDays 天，累计 $totalCheckinDays 天"
        }
    }

    suspend fun hackSetConsistentStreak(days: Int): String = withContext(Dispatchers.IO) {
        val target = days.coerceIn(0, 365)
        val db = dbHelper.writableDatabase
        db.beginTransaction()
        try {
            val today = Calendar.getInstance()
            // Ensure break day right before streak is unchecked so streak == target
            val breakCal = Calendar.getInstance().apply { add(Calendar.DAY_OF_YEAR, -target) }
            val breakKey = formatDateKey(breakCal)
            db.delete("daily_records", "date_key = ?", arrayOf(breakKey))

            for (i in 0 until target) {
                val cal = Calendar.getInstance().apply { add(Calendar.DAY_OF_YEAR, -i) }
                val k = formatDateKey(cal)
                val existing = recordsByDate[k]
                val cv = ContentValues().apply {
                    put("date_key", k)
                    put("studied_count", (existing?.studiedCount ?: 0).coerceAtLeast(dailyGoal))
                    put("reviewed_count", existing?.reviewedCount ?: 0)
                    put("checked_in", 1)
                    put("note", existing?.note ?: "")
                }
                db.insertWithOnConflict("daily_records", null, cv, SQLiteDatabase.CONFLICT_REPLACE)
            }
            val minWords = (target * dailyGoal).coerceAtMost(bookTotalWords)
            if (bookLearnedWords < minWords) {
                syncWordProgressToCount(db, minWords, formatDateKey(today))
            }
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
        refreshDashboardInternal()
        withContext(Dispatchers.Main) { notifyListeners() }
        "已同步连续打卡 $streakDays 天 → 累计打卡 $totalCheckinDays 天，已背 $bookLearnedWords 词"
    }

    suspend fun hackSetConsistentTotalCheckins(days: Int): String = withContext(Dispatchers.IO) {
        val target = days.coerceIn(0, 1000)
        val db = dbHelper.writableDatabase
        db.beginTransaction()
        try {
            val curChecked = recordsByDate.values.filter { it.checkedIn }.sortedBy { it.dateKey }
            if (target > curChecked.size) {
                var need = target - curChecked.size
                var offset = 0
                while (need > 0 && offset < 2000) {
                    val k = offsetDateKey(-offset)
                    if (recordsByDate[k]?.checkedIn != true) {
                        val cv = ContentValues().apply {
                            put("date_key", k)
                            put("studied_count", dailyGoal)
                            put("reviewed_count", 0)
                            put("checked_in", 1)
                            put("note", "")
                        }
                        db.insertWithOnConflict("daily_records", null, cv, SQLiteDatabase.CONFLICT_REPLACE)
                        need--
                    }
                    offset++
                }
            } else if (target < curChecked.size) {
                val drop = curChecked.size - target
                for (i in 0 until drop) {
                    db.delete("daily_records", "date_key = ?", arrayOf(curChecked[i].dateKey))
                }
            }
            val minWords = (target * dailyGoal).coerceAtMost(bookTotalWords)
            if (bookLearnedWords < minWords) {
                syncWordProgressToCount(db, minWords, todayKey())
            }
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
        refreshDashboardInternal()
        withContext(Dispatchers.Main) { notifyListeners() }
        "已同步累计打卡 $totalCheckinDays 天 → 连续打卡 $streakDays 天，已背 $bookLearnedWords 词"
    }

    suspend fun hackSetConsistentLearnedCount(targetWords: Int): String = withContext(Dispatchers.IO) {
        val clamped = targetWords.coerceIn(0, bookTotalWords)
        val db = dbHelper.writableDatabase
        db.beginTransaction()
        try {
            syncWordProgressToCount(db, clamped, todayKey())
            val impliedDays = if (dailyGoal > 0) (clamped / dailyGoal).coerceAtMost(365) else 0
            if (impliedDays > totalCheckinDays) {
                var need = impliedDays - totalCheckinDays
                var offset = 0
                while (need > 0 && offset < 1200) {
                    val k = offsetDateKey(-offset)
                    if (recordsByDate[k]?.checkedIn != true) {
                        val cv = ContentValues().apply {
                            put("date_key", k)
                            put("studied_count", dailyGoal)
                            put("reviewed_count", 0)
                            put("checked_in", 1)
                            put("note", "")
                        }
                        db.insertWithOnConflict("daily_records", null, cv, SQLiteDatabase.CONFLICT_REPLACE)
                        need--
                    }
                    offset++
                }
            }
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
        refreshDashboardInternal()
        withContext(Dispatchers.Main) { notifyListeners() }
        "已同步当前词书已背 $bookLearnedWords/$bookTotalWords 词 → 累计打卡 $totalCheckinDays 天"
    }

    suspend fun hackMakeAllLearnedDue(): String = withContext(Dispatchers.IO) {
        val db = dbHelper.writableDatabase
        val today = todayKey()
        db.execSQL(
            """
            UPDATE word_progress SET next_review_date = ?
            WHERE word_id IN (SELECT id FROM words WHERE book_id = ?)
            """.trimIndent(),
            arrayOf(today, currentBookId),
        )
        refreshDashboardInternal()
        withContext(Dispatchers.Main) { notifyListeners() }
        "已将当前词书已学词全部设为今日待复习（待复习 $dueReviewCount 词）"
    }
}
