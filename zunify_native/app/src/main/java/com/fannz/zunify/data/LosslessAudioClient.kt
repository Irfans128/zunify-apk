package com.fannz.zunify.data

import android.content.Context
import android.net.Uri
import android.util.Base64
import com.fannz.zunify.model.ResolvedAudioStream
import com.fannz.zunify.model.Song
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.util.Locale
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicInteger
import kotlin.math.abs

/**
 * Native Kotlin Lossless / Hi-Res 24-bit FLAC Engine (Monochrome / HiFi Tidal Public Mirrors).
 * - Auto-refreshes live mirror registry from monochrome-music/monochrome
 * - Parallel top-3 host racing + dead-host cooldown cache
 * - Strict title + artist + duration scoring so tracks never mismatch
 * - Decodes BTS FLAC & MPEG-DASH XML manifests for native Media3 playback
 */
class LosslessAudioClient(context: Context) {

    private val tempDir = context.applicationContext.cacheDir
    @Volatile private var apiInstances: List<String> = FALLBACK_API_INSTANCES
    @Volatile private var streamInstances: List<String> = FALLBACK_STREAM_INSTANCES
    @Volatile private var registryLoadedAtMs: Long = 0L
    @Volatile private var preferredApiHost: String? = null
    @Volatile private var preferredStreamHost: String? = null

    private val failedUntil = ConcurrentHashMap<String, Long>()
    private val trackCache = ConcurrentHashMap<String, Pair<ResolvedAudioStream?, Long>>()

    fun invalidateTrack(videoId: String) {
        trackCache.remove("${videoId}_hires")
        trackCache.remove("${videoId}_cd")
    }

    suspend fun resolveLossless(song: Song, preferHiRes: Boolean = true): ResolvedAudioStream? =
        withContext(Dispatchers.IO) {
            val cacheKey = "${song.videoId}_${if (preferHiRes) "hires" else "cd"}"
            trackCache[cacheKey]?.let { (cached, exp) ->
                if (System.currentTimeMillis() < exp) return@withContext cached
            }

            if (NON_STUDIO_RE.containsMatchIn(song.title.lowercase())) return@withContext null

            runCatching {
                withTimeoutOrNull(1200L) { refreshRegistryIfNeeded() }
                val cleanTitle = cleanTitle(song.title)
                val cleanArtist = cleanArtist(song.artist)
                if (cleanTitle.isEmpty()) return@withContext null

                val matchId = searchBestTrackId(
                    cleanTitle = cleanTitle,
                    cleanArtist = cleanArtist,
                    rawTitle = song.title,
                    targetDurationSec = song.durationSeconds
                )
                if (matchId == null) {
                    trackCache[cacheKey] = null to (System.currentTimeMillis() + 15 * 60_000L)
                    return@withContext null
                }

                val stream = fetchStreamForTrackId(matchId, preferHiRes)
                if (stream != null) {
                    if (trackCache.size > 40) trackCache.clear()
                    trackCache[cacheKey] = stream to (System.currentTimeMillis() + 45 * 60_000L)
                }
                stream
            }.getOrNull()
        }

    private fun refreshRegistryIfNeeded() {
        val now = System.currentTimeMillis()
        if (now - registryLoadedAtMs < 6L * 3600_000L) return
        val raw = httpGet(INSTANCES_REGISTRY_URL, 3_500) ?: return
        runCatching {
            val obj = JSONObject(raw)
            val apis = jsonStringList(obj.optJSONArray("api"))
            val streams = jsonStringList(obj.optJSONArray("streaming"))
            if (apis.isNotEmpty()) apiInstances = apis
            if (streams.isNotEmpty()) streamInstances = streams
            registryLoadedAtMs = now
        }
    }

    private fun jsonStringList(arr: JSONArray?): List<String> {
        if (arr == null) return emptyList()
        return (0 until arr.length()).mapNotNull { i ->
            arr.optString(i, "").trim().trimEnd('/').takeIf { it.startsWith("http") }
        }
    }

    private fun isCoolingDown(host: String): Boolean {
        val until = failedUntil[host] ?: return false
        if (System.currentTimeMillis() > until) {
            failedUntil.remove(host)
            return false
        }
        return true
    }

    private fun markFailed(host: String) {
        failedUntil[host] = System.currentTimeMillis() + 8 * 60_000L
        if (preferredApiHost == host) preferredApiHost = null
        if (preferredStreamHost == host) preferredStreamHost = null
    }

    private fun orderedHealthy(pool: List<String>, preferred: String?): List<String> {
        val out = ArrayList<String>()
        if (preferred != null && !isCoolingDown(preferred)) out.add(preferred)
        for (h in pool) {
            if (h != preferred && !isCoolingDown(h)) out.add(h)
        }
        return if (out.isEmpty()) pool.take(3) else out
    }

    private suspend fun searchBestTrackId(
        cleanTitle: String,
        cleanArtist: String,
        rawTitle: String,
        targetDurationSec: Int
    ): String? = coroutineScope {
        val query = "$cleanArtist $cleanTitle".trim()
        val encoded = URLEncoder.encode(query, "UTF-8")
        val allHosts = orderedHealthy(apiInstances, preferredApiHost).take(9)
        if (allHosts.isEmpty()) return@coroutineScope null

        // Race healthy mirrors in parallel batches of 3 so if top-3 hosts are ISP-blocked/down,
        // we seamlessly roll over to hosts #4..#9 without hanging playback!
        var foundItems: List<JSONObject>? = null
        for (batch in allHosts.chunked(3)) {
            val winner = CompletableDeferred<List<JSONObject>?>()
            val remaining = AtomicInteger(batch.size)
            val jobs = batch.map { host ->
                launch(Dispatchers.IO) {
                    val (code, raw) = httpGetWithStatus("$host/search/?s=$encoded", 2_600)
                    if (code <= -1 || code >= 500) {
                        markFailed(host)
                    } else if (raw != null) {
                        val items = extractSearchItems(raw)
                        if (items.isNotEmpty()) {
                            preferredApiHost = host
                            winner.complete(items)
                            return@launch
                        }
                    }
                    if (remaining.decrementAndGet() == 0) winner.complete(null)
                }
            }

            val items = withTimeoutOrNull(2_900L) { winner.await() }
            jobs.forEach { it.cancel() }
            if (!items.isNullOrEmpty()) {
                foundItems = items
                break
            }
        }
        if (foundItems.isNullOrEmpty()) return@coroutineScope null

        pickBestMatch(foundItems, cleanTitle, cleanArtist, rawTitle, targetDurationSec)
    }

    private fun extractSearchItems(raw: String): List<JSONObject> = runCatching {
        val root = JSONObject(raw)
        val arr = root.optJSONArray("items")
            ?: root.optJSONObject("data")?.optJSONArray("items")
            ?: root.optJSONObject("data")?.optJSONObject("tracks")?.optJSONArray("items")
            ?: root.optJSONObject("tracks")?.optJSONArray("items")
            ?: return emptyList()
        (0 until arr.length()).mapNotNull { arr.optJSONObject(it) }
    }.getOrDefault(emptyList())

    private fun pickBestMatch(
        items: List<JSONObject>,
        cleanTitle: String,
        cleanArtist: String,
        rawTitle: String,
        targetDurationSec: Int
    ): String? {
        val normTitle = normalize(cleanTitle)
        val normArtist = normalize(cleanArtist)
        val rawLow = rawTitle.lowercase()
        val wantsAcoustic = rawLow.contains("acoustic")
        val wantsLive = rawLow.contains("live")
        val wantsRemix = rawLow.contains("remix")
        val wantsInst = rawLow.contains("instrumental")

        var bestId: String? = null
        var bestScore = -1.0

        for (item in items.take(12)) {
            val id = item.opt("id")?.toString()?.takeIf { it.isNotBlank() } ?: continue
            val itemTitle = item.optString("title", "").trim()
            if (itemTitle.isEmpty()) continue
            val version = item.optString("version", "").trim()
            val fullLow = if (version.isNotEmpty()) "$itemTitle ($version)".lowercase() else itemTitle.lowercase()

            if (!wantsAcoustic && fullLow.contains("acoustic")) continue
            if (!wantsLive && LIVE_RE.containsMatchIn(fullLow)) continue
            if (!wantsRemix && fullLow.contains("remix")) continue
            if (!wantsInst && fullLow.contains("instrumental")) continue
            if (fullLow.contains("karaoke") || fullLow.contains("tribute")) continue

            val artists = ArrayList<String>()
            item.optJSONObject("artist")?.optString("name")?.takeIf { it.isNotBlank() }?.let { artists.add(it) }
            item.optJSONArray("artists")?.let { arr ->
                for (i in 0 until arr.length()) {
                    arr.optJSONObject(i)?.optString("name")?.takeIf { it.isNotBlank() }?.let { artists.add(it) }
                }
            }
            val joinedArtists = normalize(artists.joinToString(" "))
            val normItem = normalize(itemTitle)

            var score = 0.0
            score += when {
                normItem == normTitle -> 55.0
                normItem.contains(normTitle) || normTitle.contains(normItem) -> 36.0
                else -> {
                    val ov = tokenOverlap(normTitle, normItem)
                    if (ov < 0.65) continue
                    ov * 34.0
                }
            }

            if (normArtist.isNotEmpty() && joinedArtists.isNotEmpty()) {
                score += when {
                    joinedArtists.contains(normArtist) || normArtist.contains(joinedArtists) -> 35.0
                    else -> {
                        val ov = tokenOverlap(normArtist, joinedArtists)
                        if (ov < 0.45) continue
                        ov * 30.0
                    }
                }
            }

            val dur = item.optInt("duration", 0)
            if (targetDurationSec > 30 && dur > 30) {
                val diff = abs(dur - targetDurationSec)
                score += when {
                    diff <= 2 -> 24.0
                    diff <= 5 -> 14.0
                    diff <= 8 -> 4.0
                    else -> continue
                }
            }

            if (item.optString("audioQuality", "").uppercase().contains("LOSSLESS")) score += 8.0
            if (score > bestScore) {
                bestScore = score
                bestId = id
            }
        }
        return if (bestScore >= 62.0) bestId else null
    }

    private fun fetchStreamForTrackId(trackId: String, preferHiRes: Boolean): ResolvedAudioStream? {
        val hosts = orderedHealthy(streamInstances, preferredStreamHost).take(6)
        val tiers = if (preferHiRes) listOf("HI_RES_LOSSLESS", "LOSSLESS") else listOf("LOSSLESS")

        for (quality in tiers) {
            for (host in hosts) {
                if (isCoolingDown(host)) continue
                val (code, raw) = httpGetWithStatus("$host/track/?id=$trackId&quality=$quality", 2_800)
                if (code <= -1 || code >= 500) {
                    markFailed(host)
                    continue
                }
                if (raw == null) continue // e.g., HTTP 404 when track lacks 24-bit HI_RES — don't ban mirror!
                val parsed = parseTrackResponse(
                    raw = raw,
                    trackId = trackId,
                    allowDashXml = preferHiRes && quality == "HI_RES_LOSSLESS"
                )
                if (parsed != null) {
                    preferredStreamHost = host
                    return parsed
                }
            }
        }
        return null
    }

    private fun parseTrackResponse(
        raw: String,
        trackId: String,
        allowDashXml: Boolean
    ): ResolvedAudioStream? = runCatching {
        val trimmed = raw.trim()
        var info: JSONObject? = null
        var directUrl: String? = null

        if (trimmed.startsWith("{")) {
            val root = JSONObject(trimmed)
            info = root.optJSONObject("data") ?: root
            directUrl = info.optString("OriginalTrackUrl", "").ifBlank { null }
        } else if (trimmed.startsWith("[")) {
            val arr = JSONArray(trimmed)
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                if (obj.has("manifest")) info = obj
                if (directUrl == null) {
                    directUrl = obj.optString("OriginalTrackUrl", "").ifBlank { null }
                }
            }
        }

        var streamUrl = directUrl?.takeIf { it.startsWith("http") }
        var mimeType = "audio/flac"
        var isDash = false

        if (streamUrl == null && info != null) {
            val manifestAny = info.opt("manifest")
            if (manifestAny is String && manifestAny.isNotBlank()) {
                val ext = extractFromManifest(manifestAny, trackId, allowDashXml)
                if (ext != null) {
                    streamUrl = ext.first
                    mimeType = ext.second ?: mimeType
                    isDash = ext.third
                }
            } else if (manifestAny is JSONObject) {
                val urls = manifestAny.optJSONArray("urls")
                if (urls != null && urls.length() > 0) streamUrl = urls.optString(0)
                manifestAny.optString("mimeType", "").takeIf { it.isNotBlank() }?.let { mimeType = it }
            }
        }

        val finalUrl = streamUrl?.takeIf { it.startsWith("http") || it.startsWith("file://") }
            ?: return null

        val bitDepth = info?.optInt("bitDepth", 16) ?: 16
        val sampleRate = info?.optInt("sampleRate", 44100) ?: 44100
        val aq = info?.optString("audioQuality", "LOSSLESS")?.uppercase() ?: "LOSSLESS"
        val isFlac = isDash || mimeType.lowercase().contains("flac") ||
            finalUrl.lowercase().contains(".flac") || aq.contains("LOSSLESS")
        val khz = if (sampleRate >= 1000) {
            if (sampleRate % 1000 == 0) "${sampleRate / 1000}kHz"
            else String.format(Locale.US, "%.1fkHz", sampleRate / 1000.0)
        } else "44.1kHz"
        val label = if (isFlac) {
            if (bitDepth >= 24 || sampleRate > 48000 || aq.contains("HI_RES")) {
                "HI-RES FLAC • ${bitDepth}-bit $khz"
            } else {
                "FLAC • ${bitDepth}-bit $khz"
            }
        } else {
            "LOSSLESS • $khz"
        }

        ResolvedAudioStream(
            url = finalUrl,
            headers = mapOf("User-Agent" to UA),
            bitrateKbps = if (isFlac) (if (bitDepth >= 24 || sampleRate > 48000) 2800 else 950) else 320,
            mimeType = mimeType,
            isLossless = true,
            isDashManifest = isDash,
            formatLabel = label,
            fileExtension = if (isFlac) "flac" else "m4a"
        )
    }.getOrNull()

    private fun extractFromManifest(
        rawManifest: String,
        trackId: String,
        allowDashXml: Boolean
    ): Triple<String, String?, Boolean>? {
        var text = rawManifest.trim()
        if (!text.startsWith("{") && !text.startsWith("<")) {
            text = runCatching {
                String(Base64.decode(text, Base64.DEFAULT), Charsets.UTF_8)
            }.getOrNull() ?: return null
        }

        if (text.startsWith("{")) {
            return runCatching {
                val obj = JSONObject(text)
                val mime = obj.optString("mimeType", "").ifBlank { null }
                val urls = obj.optJSONArray("urls") ?: return null
                val candidates = (0 until urls.length())
                    .mapNotNull { urls.optString(it).takeIf { u -> u.startsWith("http") } }
                val pick = candidates.firstOrNull { it.lowercase().contains("flac") }
                    ?: candidates.firstOrNull()
                    ?: return null
                Triple(pick, mime, false)
            }.getOrNull()
        }

        if (allowDashXml && (text.startsWith("<?xml") || text.contains("<MPD"))) {
            return runCatching {
                // Clean stale .mpd temp files older than 1 hour
                val cutoff = System.currentTimeMillis() - 3600_000L
                tempDir.listFiles { _, name -> name.startsWith("zunify_hires_") && name.endsWith(".mpd") }
                    ?.forEach { if (it.lastModified() < cutoff) it.delete() }
                val safe = trackId.replace(Regex("[^a-zA-Z0-9_-]"), "")
                val mpd = File(tempDir, "zunify_hires_$safe.mpd")
                mpd.writeText(text, Charsets.UTF_8)
                Triple(Uri.fromFile(mpd).toString(), "application/dash+xml", true)
            }.getOrNull()
        }
        return null
    }

    private fun httpGet(url: String, timeoutMs: Int): String? = httpGetWithStatus(url, timeoutMs).second

    private fun httpGetWithStatus(url: String, timeoutMs: Int): Pair<Int, String?> {
        return runCatching {
            val conn = (URL(url).openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                connectTimeout = timeoutMs
                readTimeout = timeoutMs
                setRequestProperty("User-Agent", UA)
                setRequestProperty("Accept", "application/json")
            }
            try {
                val code = conn.responseCode
                if (code != 200) return code to null
                val body = conn.inputStream.bufferedReader(Charsets.UTF_8).use { it.readText() }
                val trimmed = body.trimStart()
                // Reject ISP block / captive portal HTML redirects disguised as HTTP 200!
                if (!trimmed.startsWith("{") && !trimmed.startsWith("[")) return -2 to null
                200 to body
            } finally {
                conn.disconnect()
            }
        }.getOrDefault(-1 to null)
    }

    private fun cleanTitle(raw: String): String = raw
        .replace(TITLE_PARENS_RE, "")
        .replace(FEAT_RE, "")
        .replace(DASH_SUFFIX_RE, "")
        .trim()

    private fun cleanArtist(raw: String): String = raw
        .replace(TOPIC_RE, "")
        .replace(ARTIST_SPLIT_RE, "")
        .trim()

    private fun normalize(input: String): String = input.lowercase()
        .replace(QUOTE_RE, "")
        .replace(NON_ALNUM_RE, " ")
        .replace(SPACES_RE, " ")
        .trim()

    private fun tokenOverlap(a: String, b: String): Double {
        val ta = a.split(' ').filter { it.length >= 2 }.toSet()
        val tb = b.split(' ').filter { it.length >= 2 }.toSet()
        if (ta.isEmpty() || tb.isEmpty()) return 0.0
        val common = ta.intersect(tb).size
        val denom = minOf(ta.size, tb.size)
        return if (denom > 0) common.toDouble() / denom.toDouble() else 0.0
    }

    companion object {
        private const val INSTANCES_REGISTRY_URL =
            "https://raw.githubusercontent.com/monochrome-music/monochrome/main/public/instances.json"
        private const val UA =
            "Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 Chrome/126.0 Mobile Safari/537.36"

        private val FALLBACK_API_INSTANCES = listOf(
            "https://api.monochrome.tf",
            "https://arran.monochrome.tf",
            "https://eu-central.monochrome.tf",
            "https://us-west.monochrome.tf",
            "https://triton.squid.wtf",
            "https://wolf.qqdl.site",
            "https://maus.qqdl.site",
            "https://vogel.qqdl.site",
            "https://hund.qqdl.site",
            "https://tidal.kinoplus.online"
        )
        private val FALLBACK_STREAM_INSTANCES = listOf(
            "https://arran.monochrome.tf",
            "https://triton.squid.wtf",
            "https://wolf.qqdl.site",
            "https://maus.qqdl.site",
            "https://vogel.qqdl.site",
            "https://katze.qqdl.site",
            "https://hund.qqdl.site",
            "https://hifi.p1nkhamster.xyz"
        )

        private val NON_STUDIO_RE = Regex("\\b(slowed|sped\\s*up|nightcore|8d\\s*audio|jedag\\s*jedug|dj\\s+remix|koplo|karaoke|mashup|lofi\\s*remix)\\b")
        private val LIVE_RE = Regex("\\blive\\b")
        private val TITLE_PARENS_RE = Regex("\\s*[(\\[][^)\\]]*(official|video|lyric|lirik|audio|mv|visualizer|remaster|hd|4k|feat\\.?|ft\\.?|with\\s)[^)\\]]*[)\\]]", RegexOption.IGNORE_CASE)
        private val FEAT_RE = Regex("\\s+(?:feat\\.?|ft\\.?)\\s+.*$", RegexOption.IGNORE_CASE)
        private val DASH_SUFFIX_RE = Regex("\\s+-\\s+.*$")
        private val TOPIC_RE = Regex("\\s*-\\s*Topic$", RegexOption.IGNORE_CASE)
        private val ARTIST_SPLIT_RE = Regex("\\s*(?:feat\\.?|ft\\.?|&|,).*$", RegexOption.IGNORE_CASE)
        private val QUOTE_RE = Regex("['’`]")
        private val NON_ALNUM_RE = Regex("[^a-z0-9\\s]")
        private val SPACES_RE = Regex("\\s+")
    }
}
