package cn.ciji.word_checkin

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL

object UpdateService {
    private const val REPO_OWNER = "luo751"
    private const val REPO_NAME = "wordtrace"

    private val MANIFEST_URLS = listOf(
        "https://testingcf.jsdelivr.net/gh/$REPO_OWNER/$REPO_NAME@main/latest.json",
        "https://cdn.jsdelivr.net/gh/$REPO_OWNER/$REPO_NAME@main/latest.json",
        "https://fastly.jsdelivr.net/gh/$REPO_OWNER/$REPO_NAME@main/latest.json",
        "https://raw.githubusercontent.com/$REPO_OWNER/$REPO_NAME/main/latest.json",
    )

    private data class Route(val label: String, val prefix: String) {
        fun wrap(url: String) = if (prefix.isEmpty()) url else "$prefix$url"
    }

    private val DOWNLOAD_ROUTES = listOf(
        Route("GitHub 直连", ""),
        Route("加速线路 A", "https://ghfast.top/"),
        Route("加速线路 B", "https://gh-proxy.com/"),
        Route("加速线路 C", "https://ghproxy.net/"),
        Route("加速线路 D", "https://github.moeyy.xyz/"),
        Route("加速线路 E", "https://gh.ddlc.top/"),
    )

    fun getCurrentVersion(context: Context): String {
        return try {
            val info = context.packageManager.getPackageInfo(context.packageName, 0)
            normalizeVersion(info.versionName ?: "3.3.0")
        } catch (_: Exception) {
            "3.3.0"
        }
    }

    fun normalizeVersion(raw: String): String {
        return raw.trim().removePrefix("v").removePrefix("V").substringBefore('+')
    }

    fun isNewerVersion(remote: String, local: String): Boolean {
        val r = normalizeVersion(remote).split('.').map { it.toIntOrNull() ?: 0 }
        val l = normalizeVersion(local).split('.').map { it.toIntOrNull() ?: 0 }
        val len = maxOf(r.size, l.size)
        for (i in 0 until len) {
            val rv = r.getOrElse(i) { 0 }
            val lv = l.getOrElse(i) { 0 }
            if (rv != lv) return rv > lv
        }
        return false
    }

    fun cleanupOldApks(context: Context) {
        try {
            context.cacheDir.listFiles()?.forEach { f ->
                if (f.isFile && f.name.endsWith(".apk", ignoreCase = true)) {
                    f.delete()
                }
            }
        } catch (_: Exception) {
        }
    }

    suspend fun checkForUpdate(context: Context): UpdateCheckResult = withContext(Dispatchers.IO) {
        val cur = getCurrentVersion(context)
        val ts = System.currentTimeMillis()
        val results = coroutineScope {
            MANIFEST_URLS.map { base ->
                async {
                    try {
                        val conn = (URL("$base?t=$ts").openConnection() as HttpURLConnection).apply {
                            connectTimeout = 5000
                            readTimeout = 5000
                            setRequestProperty("User-Agent", "WordTrace-Android/$cur")
                        }
                        if (conn.responseCode == 200) {
                            val body = conn.inputStream.bufferedReader().readText()
                            conn.disconnect()
                            val j = JSONObject(body)
                            val ver = normalizeVersion(j.optString("version", j.optString("tag", "")))
                            val apkUrl = j.optString("apkUrl", "")
                            if (ver.isNotEmpty() && apkUrl.isNotEmpty()) {
                                AppReleaseInfo(
                                    tagName = j.optString("tag", "v$ver"),
                                    version = ver,
                                    title = j.optString("title", "词迹 v$ver"),
                                    notes = j.optString("notes", "性能优化与体验升级"),
                                    apkUrl = apkUrl,
                                    apkName = j.optString("apkName", "wordtrace-v$ver-arm64.apk"),
                                    apkSize = j.optLong("apkSize", 0L),
                                )
                            } else null
                        } else {
                            conn.disconnect()
                            null
                        }
                    } catch (_: Exception) {
                        null
                    }
                }
            }.awaitAll()
        }
        val latest = results.filterNotNull().maxWithOrNull { a, b ->
            when {
                isNewerVersion(a.version, b.version) -> 1
                isNewerVersion(b.version, a.version) -> -1
                else -> 0
            }
        }
        if (latest != null) {
            UpdateCheckResult(currentVersion = cur, latest = latest)
        } else {
            UpdateCheckResult(currentVersion = cur, errorMessage = "检查更新失败，请检查网络后重试")
        }
    }

    fun formatSize(bytes: Long): String {
        if (bytes <= 0L) return "约 3 MB"
        val mb = bytes / (1024.0 * 1024.0)
        return if (mb >= 1.0) String.format(java.util.Locale.US, "%.2f MB", mb)
        else String.format(java.util.Locale.US, "%.0f KB", bytes / 1024.0)
    }

    suspend fun downloadApk(
        context: Context,
        release: AppReleaseInfo,
        onStatus: (String) -> Unit,
        onProgress: (Float, Long, Long) -> Unit,
    ): File? = withContext(Dispatchers.IO) {
        withContext(Dispatchers.Main) { onStatus("正在并发测速 6 条下载线路…") }
        val ranked = coroutineScope {
            DOWNLOAD_ROUTES.map { route ->
                async {
                    val start = System.currentTimeMillis()
                    try {
                        val conn = (URL(route.wrap(release.apkUrl)).openConnection() as HttpURLConnection).apply {
                            requestMethod = "HEAD"
                            instanceFollowRedirects = true
                            connectTimeout = 4000
                            readTimeout = 4000
                            setRequestProperty("User-Agent", "WordTrace-Android")
                        }
                        val code = conn.responseCode
                        conn.disconnect()
                        if (code in 200..399) route to (System.currentTimeMillis() - start) else null
                    } catch (_: Exception) {
                        null
                    }
                }
            }.awaitAll().filterNotNull().sortedBy { it.second }.map { it.first }
        }.ifEmpty { DOWNLOAD_ROUTES }

        val targetFile = File(context.cacheDir, release.apkName)
        for (route in ranked) {
            try {
                withContext(Dispatchers.Main) { onStatus("正在通过 ${route.label} 下载…") }
                val conn = (URL(route.wrap(release.apkUrl)).openConnection() as HttpURLConnection).apply {
                    instanceFollowRedirects = true
                    connectTimeout = 10000
                    readTimeout = 20000
                    setRequestProperty("User-Agent", "WordTrace-Android")
                }
                if (conn.responseCode !in 200..299) {
                    conn.disconnect()
                    continue
                }
                val total = conn.contentLengthLong.coerceAtLeast(release.apkSize).coerceAtLeast(1L)
                var downloaded = 0L
                val buf = ByteArray(16 * 1024)
                conn.inputStream.use { input ->
                    FileOutputStream(targetFile).use { out ->
                        while (true) {
                            val n = input.read(buf)
                            if (n <= 0) break
                            out.write(buf, 0, n)
                            downloaded += n
                            val pct = (downloaded.toFloat() / total).coerceIn(0f, 1f)
                            withContext(Dispatchers.Main) { onProgress(pct, downloaded, total) }
                        }
                    }
                }
                conn.disconnect()
                if (targetFile.exists() && targetFile.length() > 100_000L) {
                    return@withContext targetFile
                }
            } catch (_: Exception) {
                targetFile.delete()
            }
        }
        null
    }

    fun installApk(context: Context, file: File): String {
        if (!file.exists()) return "file_not_found"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            !context.packageManager.canRequestPackageInstalls()
        ) {
            try {
                val permIntent = Intent(
                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:${context.packageName}"),
                ).apply { addFlags(Intent.FLAG_ACTIVITY_NEW_TASK) }
                context.startActivity(permIntent)
                return "permission_required"
            } catch (_: Exception) {
            }
        }
        return try {
            val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", file)
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            context.startActivity(intent)
            "ok"
        } catch (e: Exception) {
            "error:${e.message}"
        }
    }
}
