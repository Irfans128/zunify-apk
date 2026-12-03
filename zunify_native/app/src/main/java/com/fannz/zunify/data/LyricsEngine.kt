package com.fannz.zunify.data

import com.fannz.zunify.model.LyricLine
import com.fannz.zunify.model.LyricWord
import com.fannz.zunify.model.Song
import com.fannz.zunify.model.SyncedLyrics
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.util.concurrent.ConcurrentHashMap
import kotlin.math.abs

/**
 * Complete 7-Source Parallel Synced Lyrics Engine:
 * 1. Apple Music Studio TTML (word-by-word, recursive nested x-bg stripping, ttm:agent filter, syllable merge)
 * 2. LyricsPlus (KPoe multi-source word sync, primary vocalist only)
 * 3. SimpMusic Lyrics API (RichSync <mm:ss.xx> + synced + plainLyric + native /translated/id)
 * 4. LRCLIB (Synced + Plain, duration-fit scored)
 * 5. LRC.red (2-step hits[].isrc -> /s/{isrc}.lrc)
 * 6. NetEase Cloud Music (title/duration verified + credit stripping)
 * 7. YouTube Music InnerTube MPLYt (browse lyrics tab)
 *
 * Plus: Offline cached lyrics, manual provider switching, timing offset (-2s..+2s),
 * real Romanization (dt=rm), and 3-server Indonesian translation (POST GTX -> clients5 -> Lingva -> MyMemory autodetect).
 */
class LyricsEngine(
    private val prefs: ZunifyPrefs,
    private val ytMusic: YtMusicClient,
    private val smartCache: SmartAudioCache
) {
    data class LyricsUiState(
        val videoId: String? = null,
        val isLoading: Boolean = false,
        val lyrics: SyncedLyrics? = null,
        val availableSources: List<String> = emptyList(),
        val activeLineIndex: Int = -1,
        val syncOffsetMs: Long = 0L,
        val showTranslation: Boolean = false,
        val showRomanization: Boolean = false,
        val isTranslating: Boolean = false,
        val isRomanizing: Boolean = false
    )

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private var loadJob: Job? = null
    private var translateJob: Job? = null
    private var romanizeJob: Job? = null

    private val memoryCache = ConcurrentHashMap<String, SyncedLyrics>()
    private val providerPool = ConcurrentHashMap<String, List<SyncedLyrics>>()
    private var lastSong: Song? = null
    private var lastPosMs: Long = 0L

    private val _state = MutableStateFlow(LyricsUiState())
    val state: StateFlow<LyricsUiState> = _state.asStateFlow()

    fun loadForSong(song: Song, forceRefresh: Boolean = false) {
        if (!forceRefresh && _state.value.videoId == song.videoId && _state.value.lyrics != null) return
        lastSong = song
        loadJob?.cancel()
        translateJob?.cancel()
        romanizeJob?.cancel()

        if (!forceRefresh) {
            memoryCache[song.videoId]?.let { cached ->
                val pool = providerPool[song.videoId].orEmpty()
                _state.value = LyricsUiState(
                    videoId = song.videoId,
                    isLoading = false,
                    lyrics = cached,
                    availableSources = pool.map { it.source }.ifEmpty { listOf(cached.source) },
                    activeLineIndex = findActiveLine(cached, lastPosMs, 0L),
                    showTranslation = _state.value.showTranslation && cached.shouldShowTranslation,
                    showRomanization = _state.value.showRomanization && cached.hasNonLatinScript
                )
                return
            }
        }

        _state.value = LyricsUiState(
            videoId = song.videoId,
            isLoading = true,
            showTranslation = _state.value.showTranslation,
            showRomanization = _state.value.showRomanization
        )

        loadJob = scope.launch {
            // Check offline cached lyrics first if not forcing refresh
            if (!forceRefresh) {
                val offline = withContext(Dispatchers.IO) { loadOfflineLyrics(song.videoId) }
                if (offline != null) {
                    memoryCache[song.videoId] = offline
                    _state.value = _state.value.copy(
                        isLoading = false,
                        lyrics = offline,
                        availableSources = listOf(offline.source),
                        activeLineIndex = findActiveLine(offline, lastPosMs, _state.value.syncOffsetMs)
                    )
                    return@launch
                }
            }

            val allResults = withContext(Dispatchers.IO) { fetchAll7Sources(song) }
            val best = allResults.firstOrNull()
            if (best != null) {
                memoryCache[song.videoId] = best
                providerPool[song.videoId] = allResults
            }

            _state.value = _state.value.copy(
                isLoading = false,
                lyrics = best,
                availableSources = allResults.map { it.source },
                activeLineIndex = if (best != null) findActiveLine(best, lastPosMs, _state.value.syncOffsetMs) else -1
            )

            if (best != null && _state.value.showTranslation && best.shouldShowTranslation) {
                translateInBackground(song.videoId, best)
            }
            if (best != null && _state.value.showRomanization && best.hasNonLatinScript) {
                romanizeInBackground(song.videoId, best)
            }
        }
    }

    fun reloadCurrent() {
        val song = lastSong ?: return
        memoryCache.remove(song.videoId)
        providerPool.remove(song.videoId)
        loadForSong(song, forceRefresh = true)
    }

    fun selectProvider(sourceName: String) {
        val vid = _state.value.videoId ?: return
        val match = providerPool[vid]?.firstOrNull { it.source == sourceName } ?: return
        memoryCache[vid] = match
        _state.value = _state.value.copy(
            lyrics = match,
            activeLineIndex = findActiveLine(match, lastPosMs, _state.value.syncOffsetMs)
        )
        if (_state.value.showTranslation && match.shouldShowTranslation) {
            translateInBackground(vid, match)
        }
        if (_state.value.showRomanization && match.hasNonLatinScript) {
            romanizeInBackground(vid, match)
        }
    }

    fun adjustSyncOffset(deltaMs: Long) {
        val next = (_state.value.syncOffsetMs + deltaMs).coerceIn(-3000L, 3000L)
        val lyr = _state.value.lyrics
        _state.value = _state.value.copy(
            syncOffsetMs = next,
            activeLineIndex = if (lyr != null) findActiveLine(lyr, lastPosMs, next) else -1
        )
    }

    fun resetSyncOffset() {
        val lyr = _state.value.lyrics
        _state.value = _state.value.copy(
            syncOffsetMs = 0L,
            activeLineIndex = if (lyr != null) findActiveLine(lyr, lastPosMs, 0L) else -1
        )
    }

    fun updatePlaybackPosition(positionMs: Long) {
        lastPosMs = positionMs
        val cur = _state.value
        val lyr = cur.lyrics ?: return
        if (!lyr.isSynced) return
        val idx = findActiveLine(lyr, positionMs, cur.syncOffsetMs)
        if (idx != cur.activeLineIndex) {
            _state.value = cur.copy(activeLineIndex = idx)
        }
    }

    fun toggleTranslation() {
        val cur = _state.value
        val nextShow = !cur.showTranslation
        _state.value = cur.copy(showTranslation = nextShow)
        val lyr = cur.lyrics
        val vid = cur.videoId
        if (nextShow && lyr != null && vid != null && lyr.lines.none { !it.translatedIndoText.isNullOrBlank() }) {
            translateInBackground(vid, lyr)
        }
    }

    fun toggleRomanization() {
        val cur = _state.value
        val nextShow = !cur.showRomanization
        _state.value = cur.copy(showRomanization = nextShow)
        val lyr = cur.lyrics
        val vid = cur.videoId
        if (nextShow && lyr != null && vid != null && lyr.lines.none { !it.romanizedText.isNullOrBlank() }) {
            romanizeInBackground(vid, lyr)
        }
    }

    suspend fun prefetchForOffline(song: Song) = withContext(Dispatchers.IO) {
        runCatching {
            val best = memoryCache[song.videoId] ?: fetchAll7Sources(song).firstOrNull() ?: return@runCatching
            saveOfflineLyrics(song.videoId, best)
        }
    }

    private fun findActiveLine(lyrics: SyncedLyrics, posMs: Long, offsetMs: Long): Int {
        if (!lyrics.isSynced || lyrics.lines.isEmpty()) return -1
        val eff = posMs + offsetMs + 180L
        var lo = 0
        var hi = lyrics.lines.lastIndex
        var ans = -1
        while (lo <= hi) {
            val mid = (lo + hi) ushr 1
            if (lyrics.lines[mid].timestampMs <= eff) {
                ans = mid
                lo = mid + 1
            } else {
                hi = mid - 1
            }
        }
        return ans
    }

    // --- Parallel 7-Source Race + Duration-Fit Scoring ---
    private suspend fun fetchAll7Sources(song: Song): List<SyncedLyrics> = coroutineScope {
        val cleanTitle = cleanQuery(song.title)
        val cleanArtist = cleanArtist(song.artist)
        val durSec = song.durationSeconds

        val tasks = listOf(
            async(Dispatchers.IO) { withTimeoutOrNull(4500L) { fetchAppleMusicTtml(cleanTitle, cleanArtist, durSec) } },
            async(Dispatchers.IO) { withTimeoutOrNull(4500L) { fetchLyricsPlus(cleanTitle, cleanArtist, durSec) } },
            async(Dispatchers.IO) { withTimeoutOrNull(4000L) { fetchSimpMusic(song.videoId) } },
            async(Dispatchers.IO) { withTimeoutOrNull(4500L) { fetchLrcLib(cleanTitle, cleanArtist, durSec) } },
            async(Dispatchers.IO) { withTimeoutOrNull(4000L) { fetchLrcRed(cleanTitle, cleanArtist) } },
            async(Dispatchers.IO) { withTimeoutOrNull(4000L) { fetchNetEase(cleanTitle, cleanArtist, durSec) } },
            async(Dispatchers.IO) { withTimeoutOrNull(4000L) { fetchYtMusicPlain(song.videoId) } }
        )

        val raw = tasks.awaitAll().filterNotNull().filter { it.lines.size >= 2 }
        if (raw.isEmpty()) return@coroutineScope emptyList()

        // Score every provider: Word Sync + Priority + Duration Fit
        fun score(s: SyncedLyrics): Int {
            var sc = when {
                s.source.startsWith("Apple Music") -> 100
                s.source.startsWith("LyricsPlus") -> 92
                s.source.startsWith("SimpMusic") -> 84
                s.source.startsWith("LRCLIB") -> 76
                s.source.startsWith("LRC.red") -> 70
                s.source.startsWith("NetEase") -> 62
                else -> 30
            }
            if (s.hasWordSync) sc += 25
            if (s.isSynced) sc += 30 else sc -= 40
            if (s.isSynced && durSec > 30 && s.lines.isNotEmpty()) {
                val spanSec = (s.lines.last().timestampMs / 1000L).toInt()
                val diff = abs(spanSec - durSec)
                if (spanSec > durSec + 25) sc -= 35 // clearly longer/wrong version!
                else if (diff <= 30) sc += 12
            }
            if (s.lines.size >= 12) sc += 6
            return sc
        }

        val dedup = LinkedHashMap<String, SyncedLyrics>()
        for (item in raw.sortedByDescending { score(it) }) {
            dedup.putIfAbsent(item.source, item)
        }
        dedup.values.toList()
    }

    // --- Source 1: Apple Music Studio TTML (boidu.dev live primary + binimum fallback) ---
    private fun fetchAppleMusicTtml(title: String, artist: String, durSec: Int): SyncedLyrics? {
        val qT = URLEncoder.encode(title, "UTF-8")
        val qA = URLEncoder.encode(artist, "UTF-8")
        val durParam = if (durSec > 20) "&d=$durSec" else ""
        val durLongParam = if (durSec > 20) "&duration=$durSec" else ""
        val urls = listOf(
            "https://lyrics-api.boidu.dev/getLyrics?s=$qT&a=$qA$durParam",
            "https://lyricsplus.binimum.org/v2/lyrics/get?title=$qT&artist=$qA$durLongParam&source=apple"
        )
        for (url in urls) {
            val body = httpGet(url, 3_800) ?: continue
            val parsed = parseTtmlOrLyricsPlus(body, "Apple Music Studio")
            if (parsed != null && parsed.lines.size >= 3) return parsed
        }
        return null
    }

    // --- Source 2: LyricsPlus (binimum.org live primary) ---
    private fun fetchLyricsPlus(title: String, artist: String, durSec: Int): SyncedLyrics? {
        val qT = URLEncoder.encode(title, "UTF-8")
        val qA = URLEncoder.encode(artist, "UTF-8")
        val durParam = if (durSec > 20) "&duration=$durSec" else ""
        val urls = listOf(
            "https://lyricsplus.binimum.org/v2/lyrics/get?title=$qT&artist=$qA$durParam"
        )
        for (url in urls) {
            val body = httpGet(url, 3_800) ?: continue
            val parsed = parseTtmlOrLyricsPlus(body, "LyricsPlus")
            if (parsed != null && parsed.lines.size >= 3) return parsed
        }
        return null
    }

    private fun parseTtmlOrLyricsPlus(raw: String, sourceLabel: String): SyncedLyrics? = runCatching {
        val trimmed = raw.trim()
        if (trimmed.startsWith("<")) return parseTtmlXml(trimmed, sourceLabel)

        val root = JSONObject(trimmed)
        val ttml = (if (!root.isNull("ttml")) root.optString("ttml", "") else "")
            .ifBlank { if (!root.isNull("lyrics") && root.opt("lyrics") is String) root.optString("lyrics", "") else "" }
        if (ttml.trim().startsWith("<")) return parseTtmlXml(ttml, sourceLabel)

        val arr = root.optJSONArray("lyrics") ?: return null
        val lines = ArrayList<LyricLine>()
        var hasWord = false

        for (i in 0 until arr.length()) {
            val item = arr.optJSONObject(i) ?: continue
            if (item.optBoolean("isBackground", false)) continue
            val singer = item.optString("singer", "").lowercase()
            if (singer == "other" || singer == "v2000" || singer.contains("bg")) continue

            val startMs = item.optLong("time", -1L)
            val durMs = item.optLong("duration", 0L)
            val syllabus = item.optJSONArray("syllabus")
            val words = ArrayList<LyricWord>()
            val lineBuilder = StringBuilder()

            if (syllabus != null && syllabus.length() > 0) {
                var pendingText = StringBuilder()
                var pendingStart = -1L
                var pendingEnd = -1L

                fun flushWord() {
                    val w = pendingText.toString().trim()
                    if (w.isNotEmpty() && pendingStart >= 0L) {
                        words.add(LyricWord(w, pendingStart, pendingEnd.coerceAtLeast(pendingStart + 120L)))
                        if (lineBuilder.isNotEmpty()) lineBuilder.append(' ')
                        lineBuilder.append(w)
                    }
                    pendingText = StringBuilder()
                    pendingStart = -1L
                    pendingEnd = -1L
                }

                for (j in 0 until syllabus.length()) {
                    val el = syllabus.optJSONObject(j) ?: continue
                    if (el.optBoolean("isBackground", false)) continue
                    val rawWord = decodeXmlEntities(el.optString("text", ""))
                    if (rawWord.isBlank()) continue
                    val wStart = el.optLong("time", startMs)
                    val wEnd = wStart + el.optLong("duration", 260L).coerceAtLeast(100L)
                    val isPart = el.optBoolean("isPartOfWord", false)
                    val endsWithSpace = rawWord.endsWith(" ")

                    if (pendingStart < 0L) pendingStart = wStart
                    pendingText.append(rawWord.trim())
                    pendingEnd = wEnd

                    if (!isPart || endsWithSpace) {
                        flushWord()
                    }
                }
                flushWord()
                if (words.isNotEmpty()) hasWord = true
            }

            val finalText = stripTrailingBackingVocals(
                lineBuilder.toString().ifBlank { decodeXmlEntities(item.optString("text", "")) }.trim()
            )
            if (finalText.isEmpty() || startMs < 0L) continue
            lines.add(
                LyricLine(
                    timestampMs = startMs,
                    endMs = if (durMs > 0L) startMs + durMs else null,
                    text = finalText,
                    words = words
                )
            )
        }
        if (lines.isEmpty()) return null
        finalizeSyncedLyrics(sourceLabel, true, hasWord, lines)
    }.getOrNull()

    private fun parseTtmlXml(xml: String, sourceLabel: String): SyncedLyrics? {
        // Identify excluded non-vocal agents (<ttm:agent type="other" xml:id="v2000">)
        val excludedAgents = HashSet<String>(listOf("v2000", "other"))
        for (am in TTML_AGENT_RE.findAll(xml)) {
            val tag = am.value.lowercase()
            if (tag.contains("type=\"other\"") || tag.contains("type='other'")) {
                TTML_XML_ID_RE.find(am.value)?.groupValues?.getOrNull(1)?.let { excludedAgents.add(it) }
            }
        }

        val lines = ArrayList<LyricLine>()
        var hasWord = false
        for (m in TTML_P_RE.findAll(xml)) {
            val attrs = m.groupValues[1]
            val innerRaw = m.groupValues[2]
            if (attrs.contains("x-bg", ignoreCase = true)) continue
            val agentId = TTML_P_AGENT_RE.find(attrs)?.groupValues?.getOrNull(1)
            if (agentId != null && agentId in excludedAgents) continue

            val beginStr = TTML_BEGIN_RE.find(attrs)?.groupValues?.getOrNull(1) ?: continue
            val endStr = TTML_END_RE.find(attrs)?.groupValues?.getOrNull(1)
            val startMs = parseTtmlTime(beginStr) ?: continue
            val endMs = endStr?.let(::parseTtmlTime)

            // Balanced recursive stripping of nested <span ttm:role="x-bg">...</span>!
            val inner = stripNestedXBgSpans(innerRaw)

            val words = ArrayList<LyricWord>()
            var pendingText = StringBuilder()
            var pendingStart = -1L
            var pendingEnd = -1L

            fun flushWord() {
                val w = pendingText.toString().trim()
                if (w.isNotEmpty() && pendingStart >= 0L) {
                    words.add(LyricWord(w, pendingStart, pendingEnd.coerceAtLeast(pendingStart + 120L)))
                }
                pendingText = StringBuilder()
                pendingStart = -1L
                pendingEnd = -1L
            }

            var lastEndIdx = 0
            for (wm in TTML_SPAN_RE.findAll(inner)) {
                val sAttrs = wm.groupValues[1]
                if (sAttrs.contains("x-bg", ignoreCase = true)) continue
                val gapBefore = inner.substring(lastEndIdx, wm.range.first)
                if (gapBefore.contains(" ") || gapBefore.contains("\n")) flushWord()
                lastEndIdx = wm.range.last + 1

                val wText = decodeXmlEntities(wm.groupValues[2].replace(HTML_TAG_RE, ""))
                val wb = TTML_BEGIN_RE.find(sAttrs)?.groupValues?.getOrNull(1)?.let(::parseTtmlTime)
                val we = TTML_END_RE.find(sAttrs)?.groupValues?.getOrNull(1)?.let(::parseTtmlTime)
                if (wText.isNotBlank() && wb != null) {
                    if (pendingStart < 0L) pendingStart = wb
                    pendingText.append(wText.trim())
                    pendingEnd = we ?: (wb + 260L)
                    if (wText.endsWith(" ")) flushWord()
                }
            }
            flushWord()
            if (words.isNotEmpty()) hasWord = true

            val cleanText = stripTrailingBackingVocals(
                if (words.isNotEmpty()) words.joinToString(" ") { it.text }
                else decodeXmlEntities(inner.replace(HTML_TAG_RE, " ")).replace(MULTI_SPACE_RE, " ").trim()
            )
            if (cleanText.isNotEmpty()) {
                lines.add(LyricLine(startMs, endMs, cleanText, words))
            }
        }
        if (lines.isEmpty()) return null
        return finalizeSyncedLyrics(sourceLabel, true, hasWord, lines)
    }

    /**
     * Balanced depth-counting removal of `<span ... x-bg ...> ... </span>` so nested word spans
     * inside background vocals never leak!
     */
    private fun stripNestedXBgSpans(input: String): String {
        val sb = StringBuilder(input.length)
        var i = 0
        val lower = input.lowercase()
        while (i < input.length) {
            val openIdx = lower.indexOf("<span", i)
            if (openIdx < 0) {
                sb.append(input, i, input.length)
                break
            }
            val gtIdx = input.indexOf('>', openIdx)
            if (gtIdx < 0) {
                sb.append(input, i, input.length)
                break
            }
            val tagHeader = lower.substring(openIdx, gtIdx + 1)
            if (tagHeader.contains("x-bg")) {
                sb.append(input, i, openIdx)
                var depth = 1
                var cur = gtIdx + 1
                while (cur < input.length && depth > 0) {
                    val nextOpen = lower.indexOf("<span", cur)
                    val nextClose = lower.indexOf("</span>", cur)
                    if (nextClose < 0) {
                        cur = input.length
                        break
                    }
                    if (nextOpen in 0 until nextClose) {
                        depth++
                        cur = nextOpen + 5
                    } else {
                        depth--
                        cur = nextClose + 7
                    }
                }
                i = cur
            } else {
                sb.append(input, i, gtIdx + 1)
                i = gtIdx + 1
            }
        }
        return sb.toString()
    }

    // --- Source 3: SimpMusic Lyrics API ---
    private fun fetchSimpMusic(videoId: String): SyncedLyrics? = runCatching {
        val body = httpGet(
            "https://api-lyrics.simpmusic.org/v1/$videoId",
            timeoutMs = 3_500,
            userAgent = "SimpMusicLyrics/1.0.0"
        ) ?: return null
        val root = JSONObject(body)
        val data = root.optJSONObject("data") ?: root.optJSONArray("data")?.optJSONObject(0) ?: root
        val rich = data.optString("richSyncLyrics", "").trim()
        val synced = data.optString("syncedLyrics", "").trim()
        val plain = data.optString("plainLyric", "").ifBlank { data.optString("plainLyrics", "") }.trim()

        if (rich.isNotEmpty() && !rich.startsWith("[{")) {
            val parsed = parseRichOrLrc(rich, "SimpMusic")
            if (parsed != null && parsed.lines.size >= 3) return parsed
        }
        if (synced.isNotEmpty()) {
            val parsed = parseRichOrLrc(synced, "SimpMusic")
            if (parsed != null && parsed.lines.size >= 3) return parsed
        }
        if (plain.isNotEmpty()) return parsePlain(plain, "SimpMusic")
        null
    }.getOrNull()

    // --- Source 4: LRCLIB ---
    private fun fetchLrcLib(title: String, artist: String, durSec: Int): SyncedLyrics? = runCatching {
        val encT = URLEncoder.encode(title, "UTF-8")
        val encA = URLEncoder.encode(artist, "UTF-8")
        val exact = httpGet("https://lrclib.net/api/get?track_name=$encT&artist_name=$encA", 3_500)
        if (exact != null) {
            val o = JSONObject(exact)
            val synced = o.optString("syncedLyrics", "")
            if (synced.isNotBlank()) parseRichOrLrc(synced, "LRCLIB")?.let { return it }
            val plain = o.optString("plainLyrics", "")
            if (plain.isNotBlank()) return parsePlain(plain, "LRCLIB")
        }
        val encQ = URLEncoder.encode("$title $artist", "UTF-8")
        val searchRaw = httpGet("https://lrclib.net/api/search?q=$encQ", 3_500) ?: return null
        val arr = JSONArray(searchRaw)
        var bestObj: JSONObject? = null
        var bestDiff = Int.MAX_VALUE
        for (i in 0 until minOf(arr.length(), 10)) {
            val o = arr.optJSONObject(i) ?: continue
            val synced = o.optString("syncedLyrics", "")
            if (synced.isBlank()) continue
            val d = o.optInt("duration", 0)
            val diff = if (durSec > 20 && d > 20) abs(d - durSec) else 0
            if (diff < bestDiff) {
                bestDiff = diff
                bestObj = o
            }
        }
        bestObj?.optString("syncedLyrics")?.takeIf { it.isNotBlank() }?.let {
            return parseRichOrLrc(it, "LRCLIB")
        }
        for (i in 0 until minOf(arr.length(), 5)) {
            val plain = arr.optJSONObject(i)?.optString("plainLyrics", "").orEmpty()
            if (plain.isNotBlank()) return parsePlain(plain, "LRCLIB")
        }
        null
    }.getOrNull()

    // --- Source 5: LRC.red (Fixed 2-step hits[].isrc -> /s/{isrc}.lrc) ---
    private fun fetchLrcRed(title: String, artist: String): SyncedLyrics? = runCatching {
        val enc = URLEncoder.encode("$artist $title", "UTF-8")
        val raw = httpGet("https://lrc.red/search.json?q=$enc", 3_000) ?: return null
        val trimmed = raw.trim()
        val hits = if (trimmed.startsWith("{")) {
            JSONObject(trimmed).optJSONArray("hits")
        } else {
            JSONArray(trimmed)
        } ?: return null

        for (i in 0 until minOf(hits.length(), 5)) {
            val o = hits.optJSONObject(i) ?: continue
            val directLrc = o.optString("lrc", "")
            if (directLrc.isNotBlank()) {
                parseRichOrLrc(directLrc, "LRC.red")?.let { return it }
            }
            val isrc = o.optString("isrc", "").trim()
            if (isrc.isNotEmpty()) {
                val lrcBody = httpGet("https://lrc.red/s/$isrc.lrc", 3_000) ?: continue
                parseRichOrLrc(lrcBody, "LRC.red")?.let { return it }
            }
        }
        null
    }.getOrNull()

    // --- Source 6: NetEase Cloud Music (Verified Title + Duration + Credit Stripping) ---
    private fun fetchNetEase(title: String, artist: String, durSec: Int): SyncedLyrics? = runCatching {
        val enc = URLEncoder.encode("$title $artist", "UTF-8")
        val searchRaw = httpGet("https://music.163.com/api/search/get/web?s=$enc&type=1&limit=6", 3_000)
            ?: return null
        val songs = JSONObject(searchRaw).optJSONObject("result")?.optJSONArray("songs") ?: return null
        val normTitle = title.lowercase().replace(Regex("[^a-z0-9]"), "")

        var chosenId = 0L
        for (i in 0 until songs.length()) {
            val s = songs.optJSONObject(i) ?: continue
            val sName = s.optString("name", "").lowercase().replace(Regex("[^a-z0-9]"), "")
            val sDurSec = (s.optLong("duration", 0L) / 1000L).toInt()
            val titleMatch = normTitle.isEmpty() || sName.contains(normTitle) || normTitle.contains(sName)
            val durMatch = durSec <= 20 || sDurSec <= 20 || abs(sDurSec - durSec) <= 15
            if (titleMatch && durMatch) {
                chosenId = s.optLong("id", 0L)
                break
            }
        }
        if (chosenId <= 0L) return null
        val lrcRaw = httpGet("https://music.163.com/api/song/lyric?id=$chosenId&lv=1&tv=-1", 3_000)
            ?: return null
        val lrc = JSONObject(lrcRaw).optJSONObject("lrc")?.optString("lyric", "").orEmpty()
        if (lrc.isBlank()) return null
        parseRichOrLrc(lrc, "NetEase", stripCredits = true)
    }.getOrNull()

    // --- Source 7: YouTube Music Native MPLYt Lyrics ---
    private suspend fun fetchYtMusicPlain(videoId: String): SyncedLyrics? {
        val text = ytMusic.fetchYtMusicLyrics(videoId) ?: return null
        return parsePlain(text, "YouTube Music")
    }

    private fun parseRichOrLrc(raw: String, source: String, stripCredits: Boolean = false): SyncedLyrics? {
        val lines = ArrayList<LyricLine>()
        var hasWord = false
        for (line in raw.lines()) {
            val matches = LRC_TAG_RE.findAll(line).toList()
            if (matches.isEmpty()) continue
            val contentRaw = line.replace(LRC_TAG_RE, "").trim()
            if (contentRaw.isEmpty()) continue

            // Parse inline <mm:ss.xx> word timestamps if present (RichSync / Enhanced LRC)
            val inlineMatches = INLINE_WORD_TS_RE.findAll(contentRaw).toList()
            val words = ArrayList<LyricWord>()
            val cleanText: String
            if (inlineMatches.isNotEmpty()) {
                for (k in inlineMatches.indices) {
                    val m = inlineMatches[k]
                    val wMs = parseMinSecMs(m.groupValues[1], m.groupValues[2], m.groupValues[3])
                    val nextStart = inlineMatches.getOrNull(k + 1)?.range?.first ?: contentRaw.length
                    val seg = decodeXmlEntities(contentRaw.substring(m.range.last + 1, nextStart)).trim()
                    if (seg.isNotEmpty()) {
                        val nextMs = inlineMatches.getOrNull(k + 1)?.let {
                            parseMinSecMs(it.groupValues[1], it.groupValues[2], it.groupValues[3])
                        } ?: (wMs + 350L)
                        words.add(LyricWord(seg, wMs, nextMs.coerceAtLeast(wMs + 100L)))
                    }
                }
                if (words.isNotEmpty()) hasWord = true
                cleanText = words.joinToString(" ") { it.text }.trim()
            } else {
                cleanText = decodeXmlEntities(contentRaw).trim()
            }

            if (cleanText.isEmpty()) continue
            if (stripCredits && CREDIT_LINE_RE.containsMatchIn(cleanText)) continue
            val cleaned = stripTrailingBackingVocals(cleanText)
            if (cleaned.isEmpty()) continue

            for (m in matches) {
                val ts = parseMinSecMs(m.groupValues[1], m.groupValues[2], m.groupValues[3])
                lines.add(LyricLine(ts, null, cleaned, words))
            }
        }
        lines.sortBy { it.timestampMs }
        if (lines.isEmpty()) return null
        return finalizeSyncedLyrics(source, true, hasWord, lines)
    }

    private fun parseMinSecMs(minStr: String, secStr: String, fracStr: String): Long {
        val min = minStr.toLongOrNull() ?: 0L
        val sec = secStr.toLongOrNull() ?: 0L
        val ms = when (fracStr.length) {
            0 -> 0L
            1 -> (fracStr.toLongOrNull() ?: 0L) * 100L
            2 -> (fracStr.toLongOrNull() ?: 0L) * 10L
            else -> fracStr.take(3).toLongOrNull() ?: 0L
        }
        return min * 60_000L + sec * 1_000L + ms
    }

    private fun parsePlain(raw: String, source: String): SyncedLyrics? {
        val lines = raw.lines()
            .map { decodeXmlEntities(it).trim() }
            .filter { it.isNotEmpty() && !CREDIT_LINE_RE.containsMatchIn(it) }
            .mapIndexed { idx, txt -> LyricLine(idx * 3500L, null, txt) }
        if (lines.isEmpty()) return null
        return finalizeSyncedLyrics(source, false, false, lines)
    }

    private fun finalizeSyncedLyrics(
        source: String,
        isSynced: Boolean,
        hasWordSync: Boolean,
        lines: List<LyricLine>
    ): SyncedLyrics {
        val joined = lines.joinToString(" ") { it.text }
        val nonLatin = NON_LATIN_RE.containsMatchIn(joined)
        val isIndonesian = !nonLatin && isLikelyIndonesian(joined)
        return SyncedLyrics(
            source = source,
            isSynced = isSynced,
            hasWordSync = hasWordSync,
            hasNonLatinScript = nonLatin,
            shouldShowTranslation = !isIndonesian,
            lines = lines
        )
    }

    // --- 4-Tier Indonesian Translation (SimpMusic -> Google POST GTX -> clients5 -> Lingva -> MyMemory autodetect) ---
    private fun translateInBackground(videoId: String, lyrics: SyncedLyrics) {
        translateJob?.cancel()
        translateJob = scope.launch {
            _state.value = _state.value.copy(isTranslating = true)
            val translatedLines = withContext(Dispatchers.IO) {
                // Tier 0: SimpMusic pre-translated Indonesian lyrics if available
                val simpTrans = fetchSimpMusicTranslatedId(videoId)
                if (simpTrans != null && simpTrans.size == lyrics.lines.size) {
                    return@withContext lyrics.lines.mapIndexed { i, l -> l.copy(translatedIndoText = simpTrans[i]) }
                }

                // Chunked translation (<= 10 lines & <= 380 chars per batch to avoid 429 & line shifts)
                val out = lyrics.lines.toMutableList()
                var idx = 0
                while (idx < out.size) {
                    val batchIndices = ArrayList<Int>()
                    var charCount = 0
                    while (idx < out.size && batchIndices.size < 10 && charCount + out[idx].text.length < 380) {
                        batchIndices.add(idx)
                        charCount += out[idx].text.length + 1
                        idx++
                    }
                    if (batchIndices.isEmpty()) {
                        batchIndices.add(idx)
                        idx++
                    }
                    val texts = batchIndices.map { out[it].text }
                    val joined = texts.joinToString("\n")
                    val trans = translateChunkToIndo(joined)
                    val parts = trans?.split("\n")?.map { decodeXmlEntities(it).trim() }
                    if (parts != null && parts.size == texts.size) {
                        for (k in batchIndices.indices) {
                            val orig = out[batchIndices[k]]
                            val t = parts[k]
                            if (t.isNotEmpty() && !t.equals(orig.text, true)) {
                                out[batchIndices[k]] = orig.copy(translatedIndoText = t)
                            }
                        }
                    } else if (texts.size > 1) {
                        // Per-line fallback so whole chunk is never discarded!
                        for (bi in batchIndices) {
                            val orig = out[bi]
                            val single = translateChunkToIndo(orig.text)?.trim()
                            if (!single.isNullOrEmpty() && !single.equals(orig.text, true)) {
                                out[bi] = orig.copy(translatedIndoText = decodeXmlEntities(single))
                            }
                        }
                    }
                }
                out
            }

            if (_state.value.videoId == videoId) {
                val updated = lyrics.copy(lines = translatedLines)
                memoryCache[videoId] = updated
                _state.value = _state.value.copy(lyrics = updated, isTranslating = false)
            }
        }
    }

    private fun fetchSimpMusicTranslatedId(videoId: String): List<String>? = runCatching {
        val raw = httpGet(
            "https://api-lyrics.simpmusic.org/v1/translated/$videoId/id",
            timeoutMs = 2_800,
            userAgent = "SimpMusicLyrics/1.0.0"
        ) ?: return null
        val arr = JSONObject(raw).optJSONObject("data")?.optJSONArray("lines") ?: return null
        (0 until arr.length()).map { arr.optJSONObject(it)?.optString("words", "").orEmpty() }
    }.getOrNull()

    private fun JSONArray.safeString(idx: Int): String =
        if (idx in 0 until length() && !isNull(idx)) optString(idx, "") else ""

    private fun translateChunkToIndo(text: String): String? {
        // Server 1: Google Translate GTX via POST form-encoded
        runCatching {
            val form = "q=${URLEncoder.encode(text, "UTF-8")}"
            val raw = httpPostForm(
                "https://translate.googleapis.com/translate_a/single?client=gtx&sl=auto&tl=id&dt=t",
                form,
                4_500
            )
            if (raw != null) {
                val outer = JSONArray(raw).optJSONArray(0)
                if (outer != null) {
                    val sb = StringBuilder()
                    for (i in 0 until outer.length()) {
                        sb.append(outer.optJSONArray(i)?.safeString(0) ?: "")
                    }
                    if (sb.isNotBlank()) return sb.toString()
                }
            }
        }
        // Server 2: Google clients5.google.com
        runCatching {
            val form = "q=${URLEncoder.encode(text, "UTF-8")}"
            val raw = httpPostForm(
                "https://clients5.google.com/translate_a/t?client=dict-chrome-ex&sl=auto&tl=id",
                form,
                4_500
            )
            if (raw != null) {
                val arr = JSONArray(raw)
                val first = arr.opt(0)
                val out = when (first) {
                    is JSONArray -> first.safeString(0)
                    is String -> first
                    else -> ""
                }
                if (out.isNotBlank()) return out
            }
        }
        // Server 3: Lingva mirror (lingva.lunar.icu)
        runCatching {
            val enc = URLEncoder.encode(text, "UTF-8").replace("+", "%20")
            val raw = httpGet("https://lingva.lunar.icu/api/v1/auto/id/$enc", 4_500)
            if (raw != null) {
                val obj = JSONObject(raw)
                val tr = if (!obj.isNull("translation")) obj.optString("translation", "") else ""
                if (tr.isNotBlank()) return tr
            }
        }
        // Server 4: MyMemory autodetect|id
        if (text.length <= 480) {
            runCatching {
                val enc = URLEncoder.encode(text, "UTF-8")
                val raw = httpGet("https://api.mymemory.translated.net/get?q=$enc&langpair=autodetect|id", 4_500)
                if (raw != null) {
                    val rd = JSONObject(raw).optJSONObject("responseData")
                    val tr = if (rd != null && !rd.isNull("translatedText")) rd.optString("translatedText", "") else ""
                    if (tr.isNotBlank() && !tr.contains("MYMEMORY WARNING", true)) return tr
                }
            }
        }
        return null
    }

    // --- Real Romanization (`Cara Baca`) via Google `dt=rm` ---
    private fun romanizeInBackground(videoId: String, lyrics: SyncedLyrics) {
        romanizeJob?.cancel()
        romanizeJob = scope.launch {
            _state.value = _state.value.copy(isRomanizing = true)
            val updatedLines = withContext(Dispatchers.IO) {
                val out = lyrics.lines.toMutableList()
                for (i in out.indices) {
                    val line = out[i]
                    if (!NON_LATIN_RE.containsMatchIn(line.text)) continue
                    val rom = romanizeLineViaGoogle(line.text)
                    if (!rom.isNullOrBlank() && !rom.equals(line.text, true)) {
                        out[i] = line.copy(romanizedText = rom)
                    }
                }
                out
            }
            if (_state.value.videoId == videoId) {
                val updated = lyrics.copy(lines = updatedLines)
                memoryCache[videoId] = updated
                _state.value = _state.value.copy(lyrics = updated, isRomanizing = false)
            }
        }
    }

    private fun romanizeLineViaGoogle(text: String): String? = runCatching {
        val form = "q=${URLEncoder.encode(text, "UTF-8")}"
        val raw = httpPostForm(
            "https://translate.googleapis.com/translate_a/single?client=gtx&sl=auto&tl=en&dt=rm",
            form,
            3_500
        ) ?: return null
        val outer = JSONArray(raw).optJSONArray(0) ?: return null
        val sb = StringBuilder()
        for (i in 0 until outer.length()) {
            val row = outer.optJSONArray(i) ?: continue
            // dt=rm places source transliteration at index 3 (or 2); safeString prevents Android JSONObject.NULL -> "null"!
            val rm = row.safeString(3).ifBlank { row.safeString(2) }
            if (rm.isNotBlank()) {
                if (sb.isNotEmpty()) sb.append(' ')
                sb.append(rm.trim())
            }
        }
        sb.toString().ifBlank { null }
    }.getOrNull()

    // --- Offline Lyrics Serialization ---
    private fun saveOfflineLyrics(videoId: String, lyrics: SyncedLyrics) {
        val obj = JSONObject().apply {
            put("source", lyrics.source)
            put("isSynced", lyrics.isSynced)
            put("hasWordSync", lyrics.hasWordSync)
            put("hasNonLatinScript", lyrics.hasNonLatinScript)
            put("shouldShowTranslation", lyrics.shouldShowTranslation)
            put("lines", JSONArray().apply {
                for (l in lyrics.lines) {
                    put(JSONObject().apply {
                        put("ts", l.timestampMs)
                        if (l.endMs != null) put("end", l.endMs)
                        put("t", l.text)
                        if (!l.romanizedText.isNullOrBlank()) put("rm", l.romanizedText)
                        if (!l.translatedIndoText.isNullOrBlank()) put("id", l.translatedIndoText)
                        if (l.words.isNotEmpty()) {
                            put("w", JSONArray().apply {
                                for (w in l.words) {
                                    put(JSONObject().apply {
                                        put("t", w.text)
                                        put("s", w.startMs)
                                        put("e", w.endMs)
                                    })
                                }
                            })
                        }
                    })
                }
            })
        }
        smartCache.saveOfflineLyricsJson(videoId, obj.toString())
    }

    private fun loadOfflineLyrics(videoId: String): SyncedLyrics? {
        val raw = smartCache.loadOfflineLyricsJson(videoId) ?: return null
        return runCatching {
            val obj = JSONObject(raw)
            val arr = obj.optJSONArray("lines") ?: return null
            val lines = ArrayList<LyricLine>(arr.length())
            for (i in 0 until arr.length()) {
                val lo = arr.optJSONObject(i) ?: continue
                val words = ArrayList<LyricWord>()
                lo.optJSONArray("w")?.let { wa ->
                    for (j in 0 until wa.length()) {
                        val wo = wa.optJSONObject(j) ?: continue
                        words.add(LyricWord(wo.optString("t"), wo.optLong("s"), wo.optLong("e")))
                    }
                }
                lines.add(
                    LyricLine(
                        timestampMs = lo.optLong("ts"),
                        endMs = if (lo.has("end")) lo.optLong("end") else null,
                        text = lo.optString("t"),
                        words = words,
                        romanizedText = lo.optString("rm", "").ifBlank { null },
                        translatedIndoText = lo.optString("id", "").ifBlank { null }
                    )
                )
            }
            SyncedLyrics(
                source = obj.optString("source", "Offline"),
                isSynced = obj.optBoolean("isSynced", true),
                hasWordSync = obj.optBoolean("hasWordSync", false),
                hasNonLatinScript = obj.optBoolean("hasNonLatinScript", false),
                shouldShowTranslation = obj.optBoolean("shouldShowTranslation", false),
                lines = lines
            )
        }.getOrNull()
    }

    private fun parseTtmlTime(raw: String): Long? {
        val s = raw.trim()
        if (s.endsWith("s") && !s.endsWith("ms")) {
            return ((s.dropLast(1).toDoubleOrNull() ?: return null) * 1000.0).toLong()
        }
        if (s.endsWith("ms")) return s.dropLast(2).toLongOrNull()
        val parts = s.split(":")
        return when (parts.size) {
            3 -> {
                val h = parts[0].toLongOrNull() ?: return null
                val m = parts[1].toLongOrNull() ?: return null
                val sec = parts[2].toDoubleOrNull() ?: return null
                h * 3_600_000L + m * 60_000L + (sec * 1000.0).toLong()
            }
            2 -> {
                val m = parts[0].toLongOrNull() ?: return null
                val sec = parts[1].toDoubleOrNull() ?: return null
                m * 60_000L + (sec * 1000.0).toLong()
            }
            1 -> ((parts[0].toDoubleOrNull() ?: return null) * 1000.0).toLong()
            else -> null
        }
    }

    private fun stripTrailingBackingVocals(text: String): String {
        val cleaned = TRAILING_BG_PARENS_RE.replace(text, "").trim()
        return cleaned.ifEmpty { text.trim() }
    }

    private fun isLikelyIndonesian(text: String): Boolean {
        val words = text.lowercase().split(Regex("[^a-z]+")).filter { it.length >= 3 }
        if (words.size < 8) return false
        val hits = words.count { it in INDO_WORDS }
        return hits.toDouble() / words.size.toDouble() >= 0.14
    }

    private fun decodeXmlEntities(s: String): String {
        var out = s
            .replace("&amp;", "&")
            .replace("&lt;", "<")
            .replace("&gt;", ">")
            .replace("&quot;", "\"")
            .replace("&apos;", "'")
            .replace("&#39;", "'")
        out = HEX_ENTITY_RE.replace(out) { m ->
            val cp = m.groupValues[1].toIntOrNull(16)
            if (cp != null) String(Character.toChars(cp)) else m.value
        }
        out = DEC_ENTITY_RE.replace(out) { m ->
            val cp = m.groupValues[1].toIntOrNull()
            if (cp != null) String(Character.toChars(cp)) else m.value
        }
        return out
    }

    private fun cleanQuery(raw: String): String =
        raw.replace(Regex("\\s*[\\(\\[][^\\)\\]]*(official|audio|video|lyric|mv|remaster|hd|4k)[^\\)\\]]*[\\)\\]]", RegexOption.IGNORE_CASE), "")
            .replace(Regex("\\s+(feat\\.?|ft\\.?)\\s+.*$", RegexOption.IGNORE_CASE), "")
            .trim()

    private fun cleanArtist(raw: String): String =
        raw.replace(Regex("\\s*-\\s*Topic$", RegexOption.IGNORE_CASE), "")
            .split(Regex("[,&]")).first().trim()

    private fun httpGet(url: String, timeoutMs: Int, userAgent: String = "Zunify/3.0.0 (Android)"): String? =
        runCatching {
            val conn = (URL(url).openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                connectTimeout = timeoutMs
                readTimeout = timeoutMs
                instanceFollowRedirects = true
                setRequestProperty("User-Agent", userAgent)
            }
            try {
                if (conn.responseCode != 200) return null
                conn.inputStream.bufferedReader(Charsets.UTF_8).use { it.readText() }
            } finally {
                conn.disconnect()
            }
        }.getOrNull()

    private fun httpPostForm(url: String, formBody: String, timeoutMs: Int): String? =
        runCatching {
            val conn = (URL(url).openConnection() as HttpURLConnection).apply {
                requestMethod = "POST"
                doOutput = true
                connectTimeout = timeoutMs
                readTimeout = timeoutMs
                setRequestProperty("Content-Type", "application/x-www-form-urlencoded; charset=UTF-8")
                setRequestProperty("User-Agent", "Mozilla/5.0 (Linux; Android 14)")
            }
            try {
                conn.outputStream.use { it.write(formBody.toByteArray(Charsets.UTF_8)) }
                if (conn.responseCode != 200) return null
                conn.inputStream.bufferedReader(Charsets.UTF_8).use { it.readText() }
            } finally {
                conn.disconnect()
            }
        }.getOrNull()

    companion object {
        private val LRC_TAG_RE = Regex("\\[(\\d{1,3}):(\\d{2})(?:\\.(\\d{1,3}))?\\]")
        private val INLINE_WORD_TS_RE = Regex("<(\\d{1,3}):(\\d{2})(?:\\.(\\d{1,3}))?>")
        private val TTML_AGENT_RE = Regex("<ttm:agent\\b[^>]*>", RegexOption.IGNORE_CASE)
        private val TTML_XML_ID_RE = Regex("xml:id=\"([^\"]+)\"", RegexOption.IGNORE_CASE)
        private val TTML_P_AGENT_RE = Regex("ttm:agent=\"([^\"]+)\"", RegexOption.IGNORE_CASE)
        private val TTML_P_RE = Regex("<p\\b([^>]*)>(.*?)</p>", setOf(RegexOption.DOT_MATCHES_ALL, RegexOption.IGNORE_CASE))
        private val TTML_SPAN_RE = Regex("<span\\b([^>]*)>(.*?)</span>", setOf(RegexOption.DOT_MATCHES_ALL, RegexOption.IGNORE_CASE))
        private val TTML_BEGIN_RE = Regex("begin=\"([^\"]+)\"")
        private val TTML_END_RE = Regex("end=\"([^\"]+)\"")
        private val HTML_TAG_RE = Regex("<[^>]+>")
        private val MULTI_SPACE_RE = Regex("\\s+")
        private val HEX_ENTITY_RE = Regex("&#x([0-9a-fA-F]+);")
        private val DEC_ENTITY_RE = Regex("&#(\\d+);")
        private val TRAILING_BG_PARENS_RE = Regex("\\s*\\((?:ooh|ohh|yeah|whoa|uh|ah|hey|mm+|la+|na+|ha+|backing)[^)]*\\)\\s*$", RegexOption.IGNORE_CASE)
        private val CREDIT_LINE_RE = Regex("^(?:作词|作曲|编曲|制作人|词|曲|混音|Producer|Lyricist|Composer|Sony\\s*/\\s*ATV)\\s*[:：]", RegexOption.IGNORE_CASE)
        private val NON_LATIN_RE = Regex("[\\u3040-\\u30FF\\u3400-\\u9FFF\\uAC00-\\uD7AF\\u0400-\\u04FF\\u0600-\\u06FF\\u0E00-\\u0E7F]")
        private val INDO_WORDS = setOf(
            "yang", "aku", "kamu", "kita", "tidak", "tak", "dengan", "untuk", "dalam",
            "cinta", "hati", "rindu", "pergi", "kembali", "selalu", "tetap", "kau",
            "bisa", "akan", "dari", "pada", "saat", "bila", "jika", "tentang", "semua",
            "jangan", "hanya", "lagi", "terus", "pernah", "ingin", "rasa", "dirimu", "bersama"
        )
    }
}
