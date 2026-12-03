package com.fannz.zunify.data

import android.content.Context
import com.fannz.zunify.model.AudioQualityTier
import com.fannz.zunify.model.ResolvedAudioStream
import com.fannz.zunify.model.SmartCacheStats
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.ConcurrentHashMap

/**
 * Unified LRU Smart Audio Cache (quality-tier aware, atomic writes, truncated-download guard)
 * + Offline Song Downloads (100% compatible with legacy Flutter `zunify_private_vault`)
 * + Offline Synced Lyrics Cache.
 */
class SmartAudioCache(
    context: Context,
    private val prefs: ZunifyPrefs
) {
    private val appFilesDir = context.applicationContext.filesDir
    private val cacheDir = File(context.applicationContext.cacheDir, "smart_audio_cache").apply { mkdirs() }
    private val offlineDir = File(appFilesDir, "offline_music").apply { mkdirs() }
    private val legacyFlutterVault = File(appFilesDir, "zunify_private_vault")
    private val offlineLyricsDir = File(appFilesDir, "offline_lyrics").apply { mkdirs() }
    private val indexFile = File(cacheDir, "index.json")

    private val inFlight = ConcurrentHashMap.newKeySet<String>()
    private val tierIndex = ConcurrentHashMap<String, Int>()

    private val _stats = MutableStateFlow(computeStats())
    val stats: StateFlow<SmartCacheStats> = _stats.asStateFlow()

    init {
        loadTierIndex()
    }

    private fun tierRank(tier: AudioQualityTier): Int = when (tier) {
        AudioQualityTier.LOW -> 1
        AudioQualityTier.STANDARD -> 2
        AudioQualityTier.AUTO -> 3
        AudioQualityTier.HIGH -> 3
        AudioQualityTier.LOSSLESS -> 4
    }

    private fun loadTierIndex() {
        runCatching {
            if (!indexFile.exists()) return
            val obj = JSONObject(indexFile.readText(Charsets.UTF_8))
            val it = obj.keys()
            while (it.hasNext()) {
                val k = it.next()
                tierIndex[k] = obj.optInt(k, 2)
            }
        }
    }

    @Synchronized
    private fun saveTierIndex() {
        runCatching {
            val obj = JSONObject()
            tierIndex.forEach { (k, v) -> obj.put(k, v) }
            indexFile.writeText(obj.toString(), Charsets.UTF_8)
        }
    }

    fun setMaxMb(mb: Int) {
        prefs.smartCacheMaxMb = mb.coerceAtLeast(0)
        if (mb <= 0) clearCacheSync() else trimToBudgetSync()
        _stats.value = computeStats()
    }

    fun getOfflineFile(videoId: String, explicitPath: String? = null): File? {
        if (!explicitPath.isNullOrBlank()) {
            val direct = File(explicitPath)
            if (direct.exists() && direct.length() > 8192L) return direct
        }
        val safe = sanitize(videoId)
        val exts = listOf("flac", "m4a", "webm", "mp3", "opus")
        for (ext in exts) {
            val f = File(offlineDir, "$safe.$ext")
            if (f.exists() && f.length() > 8192L) return f
        }
        // Seamless compatibility with legacy Flutter v2.0.2/v3.0.0 offline vault!
        if (legacyFlutterVault.exists()) {
            for (ext in exts) {
                val lf = File(legacyFlutterVault, "track_$safe.$ext")
                if (lf.exists() && lf.length() > 8192L) return lf
                val lf2 = File(legacyFlutterVault, "track_$videoId.$ext")
                if (lf2.exists() && lf2.length() > 8192L) return lf2
            }
        }
        return null
    }

    fun getCachedFile(videoId: String, minTier: AudioQualityTier = AudioQualityTier.LOW): File? {
        if (prefs.smartCacheMaxMb <= 0) return null
        val safe = sanitize(videoId)
        val cachedRank = tierIndex[safe] ?: 2
        if (cachedRank < tierRank(minTier)) return null
        for (ext in listOf("flac", "m4a", "webm", "opus")) {
            val f = File(cacheDir, "$safe.$ext")
            if (f.exists() && f.length() > 8192L) {
                f.setLastModified(System.currentTimeMillis())
                return f
            }
        }
        return null
    }

    suspend fun cacheTrackInBackground(
        videoId: String,
        stream: ResolvedAudioStream,
        tier: AudioQualityTier = AudioQualityTier.HIGH
    ) = withContext(Dispatchers.IO) {
        if (prefs.smartCacheMaxMb <= 0 || stream.isDashManifest) return@withContext
        val safe = sanitize(videoId)
        if (getOfflineFile(videoId) != null) return@withContext
        if (getCachedFile(videoId, minTier = tier) != null) return@withContext
        if (!inFlight.add("cache_$safe")) return@withContext

        val ext = stream.fileExtension.ifBlank { if (stream.isLossless) "flac" else "m4a" }
        val target = File(cacheDir, "$safe.$ext")
        val tmp = File(cacheDir, "$safe.${System.nanoTime()}.tmp")
        try {
            val ok = downloadUrlToFile(stream.url, stream.headers, tmp, maxBytes = 75L * 1024L * 1024L, onProgress = null)
            if (ok && tmp.length() > 16_384L) {
                // Remove any lower-quality cached variant
                for (oldExt in listOf("flac", "m4a", "webm", "opus")) {
                    if (oldExt != ext) File(cacheDir, "$safe.$oldExt").delete()
                }
                if (target.exists()) target.delete()
                tmp.renameTo(target)
                tierIndex[safe] = tierRank(tier)
                saveTierIndex()
                trimToBudgetSync()
                _stats.value = computeStats()
            } else {
                tmp.delete()
            }
        } catch (_: Exception) {
            tmp.delete()
        } finally {
            inFlight.remove("cache_$safe")
        }
    }

    suspend fun downloadForOffline(
        videoId: String,
        stream: ResolvedAudioStream,
        onProgress: (Float) -> Unit
    ): File? = withContext(Dispatchers.IO) {
        val safe = sanitize(videoId)
        if (!inFlight.add("dl_$safe")) return@withContext null
        val ext = stream.fileExtension.ifBlank { if (stream.isLossless && !stream.isDashManifest) "flac" else "m4a" }
        val target = File(offlineDir, "$safe.$ext")
        val tmp = File(offlineDir, "$safe.${System.nanoTime()}.part")
        try {
            val ok = downloadUrlToFile(stream.url, stream.headers, tmp, maxBytes = 150L * 1024L * 1024L, onProgress = onProgress)
            if (ok && tmp.length() > 16_384L) {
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
        } finally {
            inFlight.remove("dl_$safe")
        }
    }

    fun deleteOffline(videoId: String, explicitPath: String? = null) {
        if (!explicitPath.isNullOrBlank()) runCatching { File(explicitPath).delete() }
        val safe = sanitize(videoId)
        for (ext in listOf("flac", "m4a", "webm", "mp3", "opus")) {
            File(offlineDir, "$safe.$ext").delete()
            File(legacyFlutterVault, "track_$safe.$ext").delete()
            File(legacyFlutterVault, "track_$videoId.$ext").delete()
        }
        File(offlineLyricsDir, "$safe.json").delete()
    }

    fun saveOfflineLyricsJson(videoId: String, json: String) {
        runCatching {
            File(offlineLyricsDir, "${sanitize(videoId)}.json").writeText(json, Charsets.UTF_8)
        }
    }

    fun loadOfflineLyricsJson(videoId: String): String? {
        return runCatching {
            val f = File(offlineLyricsDir, "${sanitize(videoId)}.json")
            if (f.exists() && f.length() > 20L) f.readText(Charsets.UTF_8) else null
        }.getOrNull()
    }

    suspend fun clearAllCache() = withContext(Dispatchers.IO) {
        clearCacheSync()
        _stats.value = computeStats()
    }

    private fun clearCacheSync() {
        cacheDir.listFiles()?.forEach { it.delete() }
        tierIndex.clear()
    }

    private fun trimToBudgetSync() {
        val maxBytes = prefs.smartCacheMaxMb.toLong() * 1024L * 1024L
        if (maxBytes <= 0L) {
            clearCacheSync()
            return
        }
        val files = cacheDir.listFiles()
            ?.filter { it.isFile && !it.name.endsWith(".tmp") && it.name != "index.json" }
            ?.sortedBy { it.lastModified() }
            ?: return
        var total = files.sumOf { it.length() }
        for (f in files) {
            if (total <= maxBytes) break
            total -= f.length()
            tierIndex.remove(f.nameWithoutExtension)
            f.delete()
        }
        saveTierIndex()
    }

    private fun computeStats(): SmartCacheStats {
        val maxMb = prefs.smartCacheMaxMb
        val files = cacheDir.listFiles()
            ?.filter { it.isFile && !it.name.endsWith(".tmp") && it.name != "index.json" }
            ?: emptyList()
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
        maxBytes: Long,
        onProgress: ((Float) -> Unit)?
    ): Boolean {
        val conn = (URL(url).openConnection() as HttpURLConnection).apply {
            requestMethod = "GET"
            connectTimeout = 15_000
            readTimeout = 20_000
            instanceFollowRedirects = true
            for ((k, v) in headers) setRequestProperty(k, v)
        }
        try {
            if (conn.responseCode !in 200..299) return false
            val total = conn.contentLengthLong
            if (total > maxBytes) return false
            var received = 0L
            conn.inputStream.use { input ->
                FileOutputStream(dest).use { out ->
                    val buf = ByteArray(16_384)
                    while (true) {
                        val read = input.read(buf)
                        if (read < 0) break
                        if (read == 0) continue
                        received += read
                        if (received > maxBytes) return false
                        out.write(buf, 0, read)
                        if (total > 0L && onProgress != null) {
                            onProgress((received.toFloat() / total.toFloat()).coerceIn(0f, 0.99f))
                        }
                    }
                    out.flush()
                }
            }
            // Reject truncated partial downloads!
            if (total > 0L && received < (total * 0.96).toLong()) return false
            return true
        } finally {
            conn.disconnect()
        }
    }

    private fun sanitize(id: String): String = id.replace(Regex("[^a-zA-Z0-9_-]"), "_")
}
