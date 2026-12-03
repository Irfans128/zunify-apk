package com.fannz.zunify.data

import android.content.Context
import com.fannz.zunify.model.ResolvedAudioStream
import com.fannz.zunify.model.SmartCacheStats
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.withContext
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL

/**
 * Unified LRU Smart Audio Cache (instant 0-second replays) + Offline Song Downloads.
 */
class SmartAudioCache(
    context: Context,
    private val prefs: ZunifyPrefs
) {
    private val cacheDir = File(context.applicationContext.cacheDir, "smart_audio_cache").apply { mkdirs() }
    private val offlineDir = File(context.applicationContext.filesDir, "offline_music").apply { mkdirs() }

    private val _stats = MutableStateFlow(computeStats())
    val stats: StateFlow<SmartCacheStats> = _stats.asStateFlow()

    fun setMaxMb(mb: Int) {
        prefs.smartCacheMaxMb = mb.coerceAtLeast(0)
        if (mb <= 0) {
            clearCacheSync()
        } else {
            trimToBudgetSync()
        }
        _stats.value = computeStats()
    }

    fun getOfflineFile(videoId: String): File? {
        val safe = sanitize(videoId)
        for (ext in listOf("m4a", "flac", "webm", "mp3", "opus")) {
            val f = File(offlineDir, "$safe.$ext")
            if (f.exists() && f.length() > 8192L) return f
        }
        return null
    }

    fun getCachedFile(videoId: String): File? {
        if (prefs.smartCacheMaxMb <= 0) return null
        val safe = sanitize(videoId)
        for (ext in listOf("m4a", "flac", "webm", "opus")) {
            val f = File(cacheDir, "$safe.$ext")
            if (f.exists() && f.length() > 8192L) {
                f.setLastModified(System.currentTimeMillis())
                return f
            }
        }
        return null
    }

    suspend fun cacheTrackInBackground(videoId: String, stream: ResolvedAudioStream) =
        withContext(Dispatchers.IO) {
            if (prefs.smartCacheMaxMb <= 0 || stream.isDashManifest) return@withContext
            if (getCachedFile(videoId) != null || getOfflineFile(videoId) != null) return@withContext
            val target = File(cacheDir, "${sanitize(videoId)}.${stream.fileExtension}")
            val tmp = File(cacheDir, "${sanitize(videoId)}.tmp")
            runCatching {
                downloadUrlToFile(stream.url, stream.headers, tmp, null)
                if (tmp.length() > 16_384L) {
                    tmp.renameTo(target)
                    trimToBudgetSync()
                    _stats.value = computeStats()
                } else {
                    tmp.delete()
                }
            }.onFailure { tmp.delete() }
        }

    suspend fun downloadForOffline(
        videoId: String,
        stream: ResolvedAudioStream,
        onProgress: (Float) -> Unit
    ): File? = withContext(Dispatchers.IO) {
        val ext = if (stream.isLossless && !stream.isDashManifest) "flac" else "m4a"
        val target = File(offlineDir, "${sanitize(videoId)}.$ext")
        val tmp = File(offlineDir, "${sanitize(videoId)}.part")
        try {
            downloadUrlToFile(stream.url, stream.headers, tmp, onProgress)
            if (tmp.length() > 16_384L) {
                if (target.exists()) target.delete()
                tmp.renameTo(target)
                onProgress(1f)
                target
            } else {
                tmp.delete()
                null
            }
        } catch (_: Exception) {
            tmp.delete()
            null
        }
    }

    fun deleteOffline(videoId: String) {
        val safe = sanitize(videoId)
        for (ext in listOf("m4a", "flac", "webm", "mp3", "opus")) {
            File(offlineDir, "$safe.$ext").delete()
        }
    }

    suspend fun clearAllCache() = withContext(Dispatchers.IO) {
        clearCacheSync()
        _stats.value = computeStats()
    }

    private fun clearCacheSync() {
        cacheDir.listFiles()?.forEach { it.delete() }
    }

    private fun trimToBudgetSync() {
        val maxBytes = prefs.smartCacheMaxMb.toLong() * 1024L * 1024L
        if (maxBytes <= 0L) {
            clearCacheSync()
            return
        }
        val files = cacheDir.listFiles()
            ?.filter { it.isFile && !it.name.endsWith(".tmp") }
            ?.sortedBy { it.lastModified() }
            ?: return
        var total = files.sumOf { it.length() }
        for (f in files) {
            if (total <= maxBytes) break
            total -= f.length()
            f.delete()
        }
    }

    private fun computeStats(): SmartCacheStats {
        val maxMb = prefs.smartCacheMaxMb
        val files = cacheDir.listFiles()?.filter { it.isFile && !it.name.endsWith(".tmp") } ?: emptyList()
        return SmartCacheStats(
            enabled = maxMb > 0,
            usedBytes = files.sumOf { it.length() },
            maxMb = maxMb,
            trackCount = files.size
        )
    }

    private fun downloadUrlToFile(
        url: String,
        headers: Map<String, String>,
        dest: File,
        onProgress: ((Float) -> Unit)?
    ) {
        val conn = (URL(url).openConnection() as HttpURLConnection).apply {
            requestMethod = "GET"
            connectTimeout = 15_000
            readTimeout = 20_000
            instanceFollowRedirects = true
            for ((k, v) in headers) setRequestProperty(k, v)
        }
        try {
            if (conn.responseCode !in 200..299) throw IllegalStateException("HTTP ${conn.responseCode}")
            val total = conn.contentLengthLong
            var received = 0L
            conn.inputStream.use { input ->
                FileOutputStream(dest).use { out ->
                    val buf = ByteArray(16_384)
                    while (true) {
                        val read = input.read(buf)
                        if (read <= 0) break
                        out.write(buf, 0, read)
                        received += read
                        if (total > 0L && onProgress != null) {
                            onProgress((received.toFloat() / total.toFloat()).coerceIn(0f, 0.99f))
                        }
                    }
                    out.flush()
                }
            }
        } finally {
            conn.disconnect()
        }
    }

    private fun sanitize(id: String): String = id.replace(Regex("[^a-zA-Z0-9_-]"), "_")
}
