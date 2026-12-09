package com.fannz.zunifyg.data

import android.content.Context
import com.fannz.zunifyg.model.LiteSong
import com.fannz.zunifyg.model.QualityTier
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.ConcurrentHashMap

/**
 * Atomic offline downloader for ZunifyG.
 * Writes to `.part`, checks integrity (>= 4 KB & >= 95% contentLength), then atomically renames to `.m4a`.
 */
class LiteDownloadService(
    context: Context,
    private val ytm: LiteYtmService
) {
    private val vaultDir = File(context.applicationContext.filesDir, "zunifyg_vault")
    private val cancelledIds = ConcurrentHashMap.newKeySet<String>()

    private fun ensureVaultDir(): File {
        if (!vaultDir.exists()) vaultDir.mkdirs()
        return vaultDir
    }

    suspend fun cleanOrphanPartFiles() = withContext(Dispatchers.IO) {
        runCatching {
            val dir = ensureVaultDir()
            dir.listFiles()?.forEach { f ->
                if (f.isFile && f.name.endsWith(".part")) f.delete()
            }
        }
    }

    fun cancelDownload(videoId: String) {
        cancelledIds.add(videoId)
    }

    suspend fun downloadSong(
        song: LiteSong,
        qualityTier: QualityTier,
        onProgress: (Float) -> Unit
    ): LiteSong? = withContext(Dispatchers.IO) {
        cancelledIds.remove(song.videoId)
        val dir = ensureVaultDir()
        val finalFile = File(dir, "track_${song.videoId}.m4a")
        val partFile = File(dir, "track_${song.videoId}.m4a.part")
        if (partFile.exists()) partFile.delete()

        var conn: HttpURLConnection? = null
        try {
            val stream = ytm.resolveStream(song.videoId, qualityTier = qualityTier)
                ?: return@withContext null
            if (cancelledIds.contains(song.videoId)) return@withContext null

            conn = (URL(stream.url).openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                connectTimeout = 20_000
                readTimeout = 20_000
                instanceFollowRedirects = true
                setRequestProperty("User-Agent", stream.userAgent)
            }
            val code = conn.responseCode
            if (code !in 200..299) return@withContext null

            val total = conn.contentLengthLong
            var received = 0L
            var lastReported = 0f
            var lastReportMs = 0L
            val buf = ByteArray(16 * 1024)

            conn.inputStream.use { input ->
                FileOutputStream(partFile).use { out ->
                    while (true) {
                        if (cancelledIds.contains(song.videoId)) {
                            partFile.delete()
                            return@withContext null
                        }
                        val read = input.read(buf)
                        if (read <= 0) break
                        out.write(buf, 0, read)
                        received += read
                        if (total > 0L) {
                            val frac = (received.toFloat() / total.toFloat()).coerceIn(0f, 0.98f)
                            val now = System.currentTimeMillis()
                            if (frac - lastReported >= 0.025f || now - lastReportMs >= 250L) {
                                lastReported = frac
                                lastReportMs = now
                                onProgress(frac)
                            }
                        }
                    }
                    out.flush()
                }
            }

            if (cancelledIds.contains(song.videoId)) {
                partFile.delete()
                return@withContext null
            }

            val size = partFile.length()
            if (size < 4096L || (total > 0L && size < (total * 0.95).toLong())) {
                partFile.delete()
                return@withContext null
            }

            if (finalFile.exists()) finalFile.delete()
            if (!partFile.renameTo(finalFile)) {
                partFile.copyTo(finalFile, overwrite = true)
                partFile.delete()
            }

            onProgress(1f)
            song.copy(localPath = finalFile.absolutePath, isDownloaded = true)
        } catch (_: Exception) {
            if (partFile.exists()) partFile.delete()
            null
        } finally {
            conn?.disconnect()
            cancelledIds.remove(song.videoId)
        }
    }

    suspend fun deleteSong(videoId: String) = withContext(Dispatchers.IO) {
        runCatching {
            val dir = ensureVaultDir()
            File(dir, "track_$videoId.m4a").delete()
            File(dir, "track_$videoId.m4a.part").delete()
        }
    }
}
