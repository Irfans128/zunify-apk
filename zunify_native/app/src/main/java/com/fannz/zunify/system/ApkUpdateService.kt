package com.fannz.zunify.system

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import com.fannz.zunify.data.ZunifyPrefs
import com.fannz.zunify.model.AppInfo
import com.fannz.zunify.model.UpdateInfo
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL

/**
 * Serverless In-App Updater via GitHub Releases + Android FileProvider APK Installer.
 * Prioritizes Native universal APK (never downgrading to legacy Flutter arm64) and matches ABI cleanly.
 */
class ApkUpdateService(
    private val context: Context,
    private val prefs: ZunifyPrefs
) {
    suspend fun fetchLatestRelease(): UpdateInfo? = withContext(Dispatchers.IO) {
        runCatching {
            val conn = (URL("https://api.github.com/repos/${AppInfo.UPDATE_REPO}/releases/latest")
                .openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                connectTimeout = 8_000
                readTimeout = 8_000
                setRequestProperty("Accept", "application/vnd.github+json")
                setRequestProperty("User-Agent", "Zunify-Native-Updater")
            }
            try {
                if (conn.responseCode != 200) return@withContext null
                val raw = conn.inputStream.bufferedReader(Charsets.UTF_8).use { it.readText() }
                parseRelease(JSONObject(raw))
            } finally {
                conn.disconnect()
            }
        }.getOrNull()
    }

    suspend fun checkForUpdate(manual: Boolean = false): UpdateInfo? {
        val now = System.currentTimeMillis()
        if (!manual && now - prefs.lastUpdateCheckMs < 6L * 3600_000L) return null
        val info = fetchLatestRelease() ?: return null
        prefs.lastUpdateCheckMs = now
        if (!isNewer(info.version, AppInfo.VERSION)) return null
        if (!manual && prefs.skippedUpdateVersion == info.version) return null
        return info
    }

    fun skipVersion(version: String) {
        prefs.skippedUpdateVersion = version
    }

    fun getCachedApkIfReady(fileName: String, expectedBytes: Long): File? {
        val safeName = fileName.replace(Regex("[^a-zA-Z0-9._-]"), "_")
        val dest = File(context.cacheDir, safeName)
        if (!dest.exists()) return null
        if (expectedBytes > 0L) {
            return if (dest.length() == expectedBytes) dest else null
        }
        return if (dest.length() > 500_000L) dest else null
    }

    suspend fun downloadApk(
        url: String,
        fileName: String,
        expectedBytes: Long,
        onProgress: (Float) -> Unit
    ): File? = withContext(Dispatchers.IO) {
        val safeName = fileName.replace(Regex("[^a-zA-Z0-9._-]"), "_")
        val dest = File(context.cacheDir, safeName)
        if (dest.exists() && expectedBytes > 0L && dest.length() == expectedBytes) {
            withContext(Dispatchers.Main) { onProgress(1f) }
            return@withContext dest
        }
        val tmp = File(context.cacheDir, "$safeName.part")
        try {
            val conn = (URL(url).openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                connectTimeout = 15_000
                readTimeout = 25_000
                instanceFollowRedirects = true
            }
            var received = 0L
            var total = expectedBytes
            try {
                if (conn.responseCode !in 200..299) return@withContext null
                if (conn.contentLengthLong > 0L) total = conn.contentLengthLong
                var lastReportMs = 0L
                conn.inputStream.use { input ->
                    FileOutputStream(tmp).use { out ->
                        val buf = ByteArray(16_384)
                        while (true) {
                            val r = input.read(buf)
                            if (r <= 0) break
                            out.write(buf, 0, r)
                            received += r
                            val now = System.currentTimeMillis()
                            if (total > 0L && now - lastReportMs >= 80L) {
                                lastReportMs = now
                                val p = (received.toFloat() / total.toFloat()).coerceIn(0f, 0.99f)
                                withContext(Dispatchers.Main) { onProgress(p) }
                            }
                        }
                        out.flush()
                    }
                }
            } finally {
                conn.disconnect()
            }
            val validSize = if (total > 0L) received >= (total * 0.98).toLong() else received > 500_000L
            if (!validSize) {
                tmp.delete()
                return@withContext null
            }
            if (dest.exists()) dest.delete()
            tmp.renameTo(dest)
            withContext(Dispatchers.Main) { onProgress(1f) }
            dest
        } catch (_: Exception) {
            tmp.delete()
            null
        }
    }

    fun installApk(activityContext: Context, apkFile: File): Boolean {
        if (!apkFile.exists()) return false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            !activityContext.packageManager.canRequestPackageInstalls()
        ) {
            runCatching {
                val permIntent = Intent(
                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:${activityContext.packageName}")
                ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                activityContext.startActivity(permIntent)
            }
            return false
        }
        return runCatching {
            val uri = FileProvider.getUriForFile(
                activityContext,
                "${activityContext.packageName}.fileprovider",
                apkFile
            )
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            activityContext.startActivity(intent)
            true
        }.getOrDefault(false)
    }

    private fun parseRelease(r: JSONObject): UpdateInfo? {
        val tag = r.optString("tag_name", "").trim()
        if (tag.isEmpty()) return null
        val assetsArr = r.optJSONArray("assets") ?: return null
        val apks = ArrayList<JSONObject>()
        for (i in 0 until assetsArr.length()) {
            val a = assetsArr.optJSONObject(i) ?: continue
            if (a.optString("name", "").endsWith(".apk", true)) apks.add(a)
        }
        if (apks.isEmpty()) return null

        val isArm64 = Build.SUPPORTED_ABIS.any { it.contains("arm64", true) }
        val zunifyGList = apks.filter { it.optString("name").contains("zunifyg", true) }
        val zunifyG = zunifyGList.firstOrNull { it.optString("name").contains("native", true) }
            ?: (if (isArm64) zunifyGList.firstOrNull { it.optString("name").contains("arm64", true) } else null)
            ?: zunifyGList.firstOrNull { it.optString("name").contains("universal", true) }
            ?: zunifyGList.firstOrNull()

        val mainApks = apks.filterNot { it.optString("name").contains("zunifyg", true) }
        val preferred = mainApks.firstOrNull { it.optString("name").contains("native", true) }
            ?: (if (isArm64) mainApks.firstOrNull { it.optString("name").contains("arm64", true) } else null)
            ?: mainApks.firstOrNull { it.optString("name").contains("universal", true) }
            ?: mainApks.firstOrNull()
            ?: apks.first()

        return UpdateInfo(
            version = tag.removePrefix("v").removePrefix("V"),
            changelog = r.optString("body", "").trim(),
            apkUrl = preferred.optString("browser_download_url", ""),
            apkName = preferred.optString("name", "Zunify.apk"),
            apkSizeBytes = preferred.optLong("size", 0L),
            releasePageUrl = r.optString("html_url", ""),
            zunifyGUrl = zunifyG?.optString("browser_download_url", "")?.ifBlank { null },
            zunifyGName = zunifyG?.optString("name", "")?.ifBlank { null },
            zunifyGSizeBytes = zunifyG?.optLong("size", 0L) ?: 0L
        )
    }

    companion object {
        fun isNewer(remote: String, local: String): Boolean {
            val r = parseParts(remote)
            val l = parseParts(local)
            for (i in 0..2) {
                if (r[i] != l[i]) return r[i] > l[i]
            }
            return false
        }

        private fun parseParts(v: String): IntArray {
            val parts = v.replace(Regex("[^0-9.]"), "").split(".").map { it.toIntOrNull() ?: 0 }
            return intArrayOf(
                parts.getOrElse(0) { 0 },
                parts.getOrElse(1) { 0 },
                parts.getOrElse(2) { 0 }
            )
        }
    }
}
