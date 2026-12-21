package cn.ciji.word_checkin

enum class StudyOrderMode(val index: Int, val label: String, val tip: String) {
    IMPORTANT(0, "核心优先", "背词顺序：核心必考词优先"),
    RANDOM(1, "乱序背词", "背词顺序：全词库乱序"),
    SEQUENTIAL(2, "A-Z 顺序", "背词顺序：A-Z 字母顺序");

    fun next(): StudyOrderMode = entries[(index + 1) % entries.size]

    companion object {
        fun fromIndex(i: Int): StudyOrderMode = entries.getOrElse(i) { IMPORTANT }
    }
}

enum class StudyQuizMode(val index: Int, val label: String) {
    QUIZ(0, "四选一测验"),
    FLASHCARD(1, "记忆卡片");

    fun toggle(): StudyQuizMode = if (this == QUIZ) FLASHCARD else QUIZ

    companion object {
        fun fromIndex(i: Int): StudyQuizMode = entries.getOrElse(i) { QUIZ }
    }
}

enum class AppThemeMode(val index: Int, val label: String) {
    SYSTEM(0, "跟随系统"),
    LIGHT(1, "浅色玻璃"),
    DARK(2, "深色玻璃");

    fun next(): AppThemeMode = entries[(index + 1) % entries.size]

    companion object {
        fun fromIndex(i: Int): AppThemeMode = entries.getOrElse(i) { SYSTEM }
    }
}

data class WordBookMeta(
    val id: String,
    val name: String,
    val description: String,
    val assetPath: String,
)

data class WordEntry(
    val id: Int,
    val bookId: String,
    val word: String,
    val phonetic: String,
    val meaning: String,
    val example: String,
    val exampleCn: String,
    val stage: Int = 0,
    val isFavorite: Boolean = false,
) {
    val importanceLevel: Int
        get() {
            val w = word.trim()
            val len = w.length
            val hasMultiPos = meaning.contains(";") || meaning.contains("；")
            val hasEx = example.isNotBlank()
            if (len in 4..9 && !w.contains(' ') && (hasMultiPos || hasEx)) return 3
            if (len in 3..12 && (hasEx || meaning.length >= 8)) return 2
            return 1
        }

    val importanceLabel: String
        get() = when (importanceLevel) {
            3 -> "★★★ 核心必考"
            2 -> "★★ 高频重点"
            else -> "★ 基础常考"
        }
}

data class DailyRecord(
    val dateKey: String,
    val studiedCount: Int,
    val reviewedCount: Int,
    val checkedIn: Boolean,
    val note: String,
)

data class AppReleaseInfo(
    val tagName: String,
    val version: String,
    val title: String,
    val notes: String,
    val apkUrl: String,
    val apkName: String,
    val apkSize: Long = 0L,
)

data class UpdateCheckResult(
    val currentVersion: String,
    val latest: AppReleaseInfo? = null,
    val errorMessage: String? = null,
) {
    val hasUpdate: Boolean
        get() = latest != null && UpdateService.isNewerVersion(latest.version, currentVersion)
}
