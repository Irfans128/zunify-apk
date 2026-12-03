package com.fannz.zunify.data

import com.fannz.zunify.model.LyricLine
import com.fannz.zunify.model.LyricWord
import com.fannz.zunify.model.Song
import com.fannz.zunify.model.SyncedLyrics
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.util.LinkedHashMap
import kotlin.math.abs

/**
 * 7-Source Synced Lyrics Engine + 3-Server Indonesian Translation Engine:
 * Priority:
 * 1. Apple Music Studio TTML (`lyrics-api.boidu.dev`) — word-by-word, main vocalist only
 * 2. LyricsPlus (`lyricsplus.binimum.org`) — syllable/word sync, skips background vocals
 * 3. SimpMusic (`api-lyrics.simpmusic.org`) — exact YT videoId match
 * 4. LRCLIB (`lrclib.net`) — synced LRC with strict title+artist+duration verification
 * 5. LRC.red (`lrc.red`) — fallback LRC
 * 6. NetEase Cloud Music (`music.163.com`) — Asia / J-Pop / K-Pop synced LRC
 * 7. Plain fallback
 *
 * Strictly primary vocalist only (strips x-bg / background vocal & spoken monologue tags,
 * zero left-right duet layout).
 */
class LyricsEngine(private val prefs: ZunifyPrefs) {

    data class LyricsUiState(
        val songId: String? = null,
        val isLoading: Boolean = false,
        val lyrics: SyncedLyrics? = null,
        val activeLineIndex: Int = -1,
        val showTranslation: Boolean = true,
        val showRomanization: Boolean = true
    )

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private var fetchJob: Job? = null
    private var translateJob: Job? = null

    private val cache = object : LinkedHashMap<String, SyncedLyrics>(32, 0.75f, true) {
        override fun removeEldestEntry(eldest: MutableMap.MutableEntry<String, SyncedLyrics>?): Boolean =
            size > 28
    }

    private val _state = MutableStateFlow(
        LyricsUiState(
            showTranslation = prefs.showLyricTranslation,
            showRomanization = prefs.showLyricRomanization
        )
    )
    val state: StateFlow<LyricsUiState> = _state.asStateFlow()

    fun toggleTranslation() {
        val next = !_state.value.showTranslation
        prefs.showLyricTranslation = next
        _state.value = _state.value.copy(showTranslation = next)
    }

    fun toggleRomanization() {
        val next = !_state.value.showRomanization
        prefs.showLyricRomanization = next
        _state.value = _state.value.copy(showRomanization = next)
    }

    fun loadForSong(song: Song) {
        if (_state.value.songId == song.videoId && (_state.value.lyrics != null || _state.value.isLoading)) {
            return
        }
        fetchJob?.cancel()
        translateJob?.cancel()

        synchronized(cache) { cache[song.videoId] }?.let { cached ->
            _state.value = _state.value.copy(
                songId = song.videoId,
                isLoading = false,
                lyrics = cached,
                activeLineIndex = 0
            )
            return
        }

        _state.value = _state.value.copy(
            songId = song.videoId,
            isLoading = true,
            lyrics = null,
            activeLineIndex = -1
        )

        fetchJob = scope.launch {
            val fetched = withContext(Dispatchers.IO) { fetchFromAllSources(song) }
            if (_state.value.songId != song.videoId) return@launch

            if (fetched != null) {
                synchronized(cache) { cache[song.videoId] = fetched }
                _state.value = _state.value.copy(
                    isLoading = false,
                    lyrics = fetched,
                    activeLineIndex = if (fetched.lines.isNotEmpty()) 0 else -1
                )
                if (fetched.shouldShowTranslation && fetched.lines.any { it.translatedIndoText == null }) {
                    translateInBackground(song.videoId, fetched)
                }
            } else {
                _state.value = _state.value.copy(isLoading = false, lyrics = null, activeLineIndex = -1)
            }
        }
    }

    fun updatePlaybackPosition(positionMs: Long) {
        val st = _state.value
        val lyr = st.lyrics ?: return
        if (!lyr.isSynced || lyr.lines.isEmpty()) return

        // Slight +120ms lead so highlight feels crisp & right on the vocal attack
        val probe = positionMs + 120L
        var lo = 0
        var hi = lyr.lines.lastIndex
        var idx = 0
        while (lo <= hi) {
            val mid = (lo + hi) ushr 1
            if (lyr.lines[mid].timestampMs <= probe) {
                idx = mid
                lo = mid + 1
            } else {
                hi = mid - 1
            }
        }
        if (idx != st.activeLineIndex) {
            _state.value = st.copy(activeLineIndex = idx)
        }
    }

    private fun fetchFromAllSources(song: Song): SyncedLyrics? {
        val title = cleanTitle(song.title)
        val artist = cleanArtist(song.artist)
        val durSec = song.durationSeconds

        // 1. Apple Music Studio TTML (Word-level sync, primary vocalist only)
        fetchAppleMusicTtml(title, artist, durSec)?.let { return finalizeLyrics(it) }

        // 2. LyricsPlus (Word/Syllable sync)
        fetchLyricsPlus(title, artist, durSec)?.let { return finalizeLyrics(it) }

        // 3. SimpMusic (videoId lookup)
        fetchSimpMusic(song.videoId)?.let { return finalizeLyrics(it) }

        // 4. LRCLIB (Synced LRC)
        fetchLrcLib(title, artist, durSec)?.let { return finalizeLyrics(it) }

        // 5. LRC.red
        fetchLrcRed(title, artist)?.let { return finalizeLyrics(it) }

        // 6. NetEase Cloud Music
        fetchNetEase(title, artist)?.let { return finalizeLyrics(it) }

        return null
    }

    private fun finalizeLyrics(raw: SyncedLyrics): SyncedLyrics? {
        val cleaned = raw.lines
            .map { line -> line.copy(text = line.text.trim()) }
            .filter { line ->
                val t = line.text
                t.isNotEmpty() && !isMetadataOrNonSingerLine(t)
            }
        if (cleaned.isEmpty()) return null

        val allText = cleaned.joinToString("\n") { it.text }
        val nonLatin = hasNonLatinCharacters(allText)
        val alreadyIndo = !nonLatin && isLikelyIndonesian(allText)
        return raw.copy(
            lines = cleaned,
            hasNonLatinScript = nonLatin,
            shouldShowTranslation = !alreadyIndo
        )
    }

    // --- Source 1: Apple Music Studio TTML ---
    private fun fetchAppleMusicTtml(title: String, artist: String, durSec: Int): SyncedLyrics? {
        val encT = URLEncoder.encode(title, "UTF-8")
        val encA = URLEncoder.encode(artist, "UTF-8")
        val durParam = if (durSec > 20) "&d=$durSec" else ""
        val raw = httpGet("https://lyrics-api.boidu.dev/getLyrics?s=$encT&a=$encA$durParam", 4_500)
            ?: return null
        val ttml = runCatching {
            val obj = JSONObject(raw)
            obj.optString("ttml", "").ifBlank { obj.optString("lyrics", "") }
        }.getOrNull() ?: if (raw.contains("<tt")) raw else return null
        if (!ttml.contains("<p")) return null

        val lines = parseTtml(ttml)
        if (lines.size < 3) return null
        val hasWords = lines.any { it.words.size >= 2 }
        return SyncedLyrics(
            source = "Apple Music Studio",
            isSynced = true,
            hasWordSync = hasWords,
            lines = lines
        )
    }

    private fun parseTtml(xml: String): List<LyricLine> {
        val out = ArrayList<LyricLine>()
        val pMatches = TTML_P_RE.findAll(xml)
        for (m in pMatches) {
            val attrs = m.groupValues[1]
            // Skip explicit narrator/background-only paragraphs
            if (attrs.contains("x-bg", true)) continue
            val beginStr = TTML_BEGIN_RE.find(attrs)?.groupValues?.getOrNull(1) ?: continue
            val endStr = TTML_END_RE.find(attrs)?.groupValues?.getOrNull(1)
            val startMs = parseTtmlTime(beginStr) ?: continue
            val endMs = endStr?.let { parseTtmlTime(it) }

            // Strip nested <span ttm:role="x-bg">...</span> background vocals cleanly
            var body = m.groupValues[2].replace(TTML_BG_SPAN_RE, "")
            val words = ArrayList<LyricWord>()
            for (wm in TTML_WORD_SPAN_RE.findAll(body)) {
                val wAttrs = wm.groupValues[1]
                val wb = TTML_BEGIN_RE.find(wAttrs)?.groupValues?.getOrNull(1)?.let { parseTtmlTime(it) }
                val we = TTML_END_RE.find(wAttrs)?.groupValues?.getOrNull(1)?.let { parseTtmlTime(it) }
                val wText = decodeHtml(wm.groupValues[2].replace(HTML_TAG_RE, "")).trim()
                if (wb != null && wText.isNotEmpty()) {
                    words.add(LyricWord(wText, wb, we ?: (wb + 350L)))
                }
            }

            val fullText = if (words.isNotEmpty()) {
                words.joinToString(" ") { it.text }
            } else {
                decodeHtml(body.replace(HTML_TAG_RE, " ")).replace(MULTI_SPACE_RE, " ").trim()
            }
            if (fullText.isNotEmpty()) {
                out.add(LyricLine(startMs, endMs, fullText, words))
            }
        }
        return out.sortedBy { it.timestampMs }
    }

    private fun parseTtmlTime(raw: String): Long? {
        val t = raw.trim().removeSuffix("s")
        if (!t.contains(":")) {
            return (t.toDoubleOrNull()?.times(1000.0))?.toLong()
        }
        val parts = t.split(":")
        return when (parts.size) {
            2 -> {
                val m = parts[0].toLongOrNull() ?: return null
                val s = parts[1].toDoubleOrNull() ?: return null
                m * 60_000L + (s * 1000.0).toLong()
            }
            3 -> {
                val h = parts[0].toLongOrNull() ?: return null
                val m = parts[1].toLongOrNull() ?: return null
                val s = parts[2].toDoubleOrNull() ?: return null
                h * 3_600_000L + m * 60_000L + (s * 1000.0).toLong()
            }
            else -> null
        }
    }

    // --- Source 2: LyricsPlus ---
    private fun fetchLyricsPlus(title: String, artist: String, durSec: Int): SyncedLyrics? {
        val encT = URLEncoder.encode(title, "UTF-8")
        val encA = URLEncoder.encode(artist, "UTF-8")
        val durParam = if (durSec > 20) "&duration=$durSec" else ""
        val raw = httpGet("https://lyricsplus.binimum.org/v2/lyrics/get?title=$encT&artist=$encA$durParam", 4_500)
            ?: return null
        return runCatching {
            val root = JSONObject(raw)
            val arr = root.optJSONArray("lyrics") ?: return null
            val lines = ArrayList<LyricLine>()
            for (i in 0 until arr.length()) {
                val item = arr.optJSONObject(i) ?: continue
                // Skip non-primary background vocals
                val el = item.optJSONObject("element")
                if (el?.optBoolean("isBackground", false) == true) continue
                val startMs = item.optLong("time", -1L)
                val dur = item.optLong("duration", 0L)
                val text = item.optString("text", "").trim()
                if (startMs < 0L || text.isEmpty()) continue

                val words = ArrayList<LyricWord>()
                val syl = item.optJSONArray("syllabus")
                if (syl != null) {
                    for (j in 0 until syl.length()) {
                        val s = syl.optJSONObject(j) ?: continue
                        if (s.optBoolean("isBackground", false)) continue
                        val wt = s.optString("text", "").trim()
                        val wStart = s.optLong("time", -1L)
                        val wDur = s.optLong("duration", 250L)
                        if (wStart >= 0L && wt.isNotEmpty()) {
                            words.add(LyricWord(wt, wStart, wStart + wDur))
                        }
                    }
                }
                lines.add(LyricLine(startMs, if (dur > 0L) startMs + dur else null, text, words))
            }
            if (lines.size < 3) return null
            SyncedLyrics(
                source = "LyricsPlus",
                isSynced = true,
                hasWordSync = lines.any { it.words.size >= 2 },
                lines = lines.sortedBy { it.timestampMs }
            )
        }.getOrNull()
    }

    // --- Source 3: SimpMusic ---
    private fun fetchSimpMusic(videoId: String): SyncedLyrics? {
        val raw = httpGet("https://api-lyrics.simpmusic.org/v1/$videoId", 4_000) ?: return null
        return runCatching {
            val obj = JSONObject(raw)
            val data = obj.optJSONArray("data")?.optJSONObject(0) ?: obj.optJSONObject("data") ?: return null
            val synced = data.optString("syncedLyrics", "").ifBlank { data.optString("richSyncLyrics", "") }
            if (synced.isNotBlank()) {
                val lines = parseLrc(synced)
                if (lines.size >= 3) return SyncedLyrics("SimpMusic", true, lines = lines)
            }
            val plain = data.optString("plainLyrics", "")
            if (plain.isNotBlank()) {
                val lines = plain.lines().map { it.trim() }.filter { it.isNotEmpty() }
                    .mapIndexed { idx, txt -> LyricLine(idx * 4000L, null, txt) }
                if (lines.size >= 3) return SyncedLyrics("SimpMusic", false, lines = lines)
            }
            null
        }.getOrNull()
    }

    // --- Source 4: LRCLIB ---
    private fun fetchLrcLib(title: String, artist: String, durSec: Int): SyncedLyrics? {
        val encQ = URLEncoder.encode("$title $artist".trim(), "UTF-8")
        val raw = httpGet("https://lrclib.net/api/search?q=$encQ", 4_500) ?: return null
        val arr = runCatching { JSONArray(raw) }.getOrNull() ?: return null
        val normTitle = title.lowercase()
        val normArtist = artist.lowercase()

        var bestSynced: JSONObject? = null
        var bestPlain: JSONObject? = null
        var bestScore = -1

        for (i in 0 until minOf(arr.length(), 10)) {
            val o = arr.optJSONObject(i) ?: continue
            val t = o.optString("trackName", "").lowercase()
            val a = o.optString("artistName", "").lowercase()
            val d = o.optDouble("duration", 0.0).toInt()
            if (durSec > 25 && d > 25 && abs(d - durSec) > 12) continue

            var score = 0
            if (t == normTitle) score += 40 else if (t.contains(normTitle) || normTitle.contains(t)) score += 24
            if (normArtist.isNotEmpty() && (a.contains(normArtist) || normArtist.contains(a))) score += 30
            if (durSec > 25 && d > 25 && abs(d - durSec) <= 4) score += 20

            val hasSynced = o.optString("syncedLyrics", "").isNotBlank()
            val hasPlain = o.optString("plainLyrics", "").isNotBlank()
            if (hasSynced && score > bestScore) {
                bestScore = score
                bestSynced = o
            } else if (hasPlain && bestPlain == null && score >= 24) {
                bestPlain = o
            }
        }

        bestSynced?.optString("syncedLyrics", "")?.takeIf { it.isNotBlank() }?.let { lrc ->
            val lines = parseLrc(lrc)
            if (lines.size >= 3) return SyncedLyrics("LRCLIB", true, lines = lines)
        }
        bestPlain?.optString("plainLyrics", "")?.takeIf { it.isNotBlank() }?.let { txt ->
            val lines = txt.lines().map { it.trim() }.filter { it.isNotEmpty() }
                .mapIndexed { idx, s -> LyricLine(idx * 4000L, null, s) }
            if (lines.size >= 3) return SyncedLyrics("LRCLIB", false, lines = lines)
        }
        return null
    }

    // --- Source 5: LRC.red ---
    private fun fetchLrcRed(title: String, artist: String): SyncedLyrics? {
        val encQ = URLEncoder.encode("$artist $title".trim(), "UTF-8")
        val raw = httpGet("https://lrc.red/search.json?q=$encQ", 3_500) ?: return null
        return runCatching {
            val first = JSONArray(raw).optJSONObject(0) ?: return null
            val lrc = first.optString("lrc", "").ifBlank { first.optString("lyrics", "") }
            val lines = parseLrc(lrc)
            if (lines.size >= 3) SyncedLyrics("LRC.red", true, lines = lines) else null
        }.getOrNull()
    }

    // --- Source 6: NetEase Cloud Music ---
    private fun fetchNetEase(title: String, artist: String): SyncedLyrics? {
        val encQ = URLEncoder.encode("$title $artist".trim(), "UTF-8")
        val searchRaw = httpGet(
            "https://music.163.com/api/search/get?s=$encQ&type=1&limit=3",
            4_000,
            mapOf("Referer" to "https://music.163.com/")
        ) ?: return null
        val songId = runCatching {
            JSONObject(searchRaw).optJSONObject("result")?.optJSONArray("songs")
                ?.optJSONObject(0)?.optLong("id", -1L)
        }.getOrNull()?.takeIf { it > 0L } ?: return null

        val lyrRaw = httpGet(
            "https://music.163.com/api/song/lyric?id=$songId&lv=1&kv=1&tv=-1",
            4_000,
            mapOf("Referer" to "https://music.163.com/")
        ) ?: return null
        val lrc = runCatching {
            JSONObject(lyrRaw).optJSONObject("lrc")?.optString("lyric", "")
        }.getOrNull() ?: return null
        val lines = parseLrc(lrc)
        return if (lines.size >= 3) SyncedLyrics("NetEase", true, lines = lines) else null
    }

    private fun parseLrc(raw: String): List<LyricLine> {
        val out = ArrayList<LyricLine>()
        for (line in raw.lines()) {
            val matches = LRC_TAG_RE.findAll(line).toList()
            if (matches.isEmpty()) continue
            val text = line.replace(LRC_TAG_RE, "").trim()
            if (text.isEmpty()) continue
            for (m in matches) {
                val min = m.groupValues[1].toLongOrNull() ?: continue
                val sec = m.groupValues[2].toLongOrNull() ?: continue
                val fracRaw = m.groupValues[3]
                val msFrac = when (fracRaw.length) {
                    1 -> (fracRaw.toLongOrNull() ?: 0L) * 100L
                    2 -> (fracRaw.toLongOrNull() ?: 0L) * 10L
                    3 -> fracRaw.toLongOrNull() ?: 0L
                    else -> 0L
                }
                out.add(LyricLine(min * 60_000L + sec * 1000L + msFrac, null, text))
            }
        }
        return out.sortedBy { it.timestampMs }
    }

    // --- 3-Server Indonesian Translation (Google GTX -> Clients5 -> Lingva -> MyMemory) ---
    private fun translateInBackground(songId: String, synced: SyncedLyrics) {
        translateJob?.cancel()
        translateJob = scope.launch(Dispatchers.IO) {
            val uniqueTexts = synced.lines.map { it.text }.distinct()
            val translatedMap = HashMap<String, String>(uniqueTexts.size)

            // Batch translate in chunks of 18 lines for fast single-RTT translation
            for (chunk in uniqueTexts.chunked(18)) {
                val joined = chunk.joinToString("\n")
                val translatedBlock = translateBlock(joined)
                if (translatedBlock != null) {
                    val parts = translatedBlock.lines()
                    if (parts.size == chunk.size) {
                        for (i in chunk.indices) {
                            val res = parts[i].trim()
                            if (res.isNotEmpty() && !res.equals(chunk[i], true)) {
                                translatedMap[chunk[i]] = res
                            }
                        }
                    }
                }
            }

            if (translatedMap.isEmpty()) return@launch
            val updated = synced.copy(
                lines = synced.lines.map { l ->
                    l.copy(translatedIndoText = translatedMap[l.text] ?: l.translatedIndoText)
                }
            )
            synchronized(cache) { cache[songId] = updated }
            withContext(Dispatchers.Main.immediate) {
                if (_state.value.songId == songId) {
                    _state.value = _state.value.copy(lyrics = updated)
                }
            }
        }
    }

    private fun translateBlock(text: String): String? {
        val enc = URLEncoder.encode(text, "UTF-8")

        // Server 1: Google Translate GTX
        httpGet("https://translate.googleapis.com/translate_a/single?client=gtx&sl=auto&tl=id&dt=t&q=$enc", 4_500)
            ?.let { raw ->
                runCatching {
                    val outer = JSONArray(raw).optJSONArray(0) ?: return@runCatching null
                    buildString {
                        for (i in 0 until outer.length()) {
                            append(outer.optJSONArray(i)?.optString(0, "") ?: "")
                        }
                    }.takeIf { it.isNotBlank() }
                }.getOrNull()?.let { return it }
            }

        // Server 2: Lingva mirror
        httpGet("https://lingva.lunar.icu/api/v1/auto/id/$enc", 4_500)?.let { raw ->
            runCatching { JSONObject(raw).optString("translation", "").takeIf { it.isNotBlank() } }
                .getOrNull()?.let { return it }
        }

        // Server 3: MyMemory fallback
        if (text.length <= 450) {
            httpGet("https://api.mymemory.translated.net/get?q=$enc&langpair=en|id", 4_500)?.let { raw ->
                runCatching {
                    JSONObject(raw).optJSONObject("responseData")
                        ?.optString("translatedText", "")?.takeIf { it.isNotBlank() }
                }.getOrNull()?.let { return it }
            }
        }
        return null
    }

    private fun httpGet(url: String, timeoutMs: Int, extraHeaders: Map<String, String> = emptyMap()): String? =
        runCatching {
            val conn = (URL(url).openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                connectTimeout = timeoutMs
                readTimeout = timeoutMs
                setRequestProperty("User-Agent", "Zunify/3.0.0 (Android)")
                for ((k, v) in extraHeaders) setRequestProperty(k, v)
            }
            try {
                if (conn.responseCode != 200) return null
                conn.inputStream.bufferedReader(Charsets.UTF_8).use { it.readText() }
            } finally {
                conn.disconnect()
            }
        }.getOrNull()

    private fun isMetadataOrNonSingerLine(line: String): Boolean {
        val l = line.trim().lowercase()
        if (l == "♪" || l == "♫" || l == "..." || l == "•") return true
        if (l.startsWith("writer") || l.startsWith("composer") || l.startsWith("lyrics by") ||
            l.startsWith("produced by") || l.startsWith("作词") || l.startsWith("作曲")
        ) return true
        if (SECTION_TAG_RE.matches(l)) return true
        if (SPOKEN_NARRATOR_RE.containsMatchIn(l)) return true
        return false
    }

    private fun hasNonLatinCharacters(text: String): Boolean =
        text.any { c -> c.code in 0x3040..0x30FF || c.code in 0x4E00..0x9FFF || c.code in 0xAC00..0xD7AF || c.code in 0x0400..0x04FF || c.code in 0x0600..0x06FF }

    private fun isLikelyIndonesian(text: String): Boolean {
        val words = text.lowercase().split(Regex("[^a-z]+")).filter { it.length >= 2 }
        if (words.size < 6) return false
        val hits = words.count { it in INDO_WORDS }
        return hits.toDouble() / words.size.toDouble() >= 0.14
    }

    private fun decodeHtml(s: String): String = s
        .replace("&amp;", "&")
        .replace("&apos;", "'")
        .replace("&#39;", "'")
        .replace("&quot;", "\"")
        .replace("&lt;", "<")
        .replace("&gt;", ">")

    private fun cleanTitle(raw: String): String = raw
        .replace(Regex("\\s*[(\\[][^)\\]]*(official|video|lyric|lirik|audio|mv|visualizer|remaster|hd|4k|feat\\.?|ft\\.?)[^)\\]]*[)\\]]", RegexOption.IGNORE_CASE), "")
        .replace(Regex("\\s+(?:feat\\.?|ft\\.?)\\s+.*$", RegexOption.IGNORE_CASE), "")
        .trim()

    private fun cleanArtist(raw: String): String = raw
        .replace(Regex("\\s*-\\s*Topic$", RegexOption.IGNORE_CASE), "")
        .replace(Regex("\\s*(?:feat\\.?|ft\\.?|&|,).*$", RegexOption.IGNORE_CASE), "")
        .trim()

    companion object {
        private val LRC_TAG_RE = Regex("\\[(\\d{1,2}):(\\d{2})(?:[.:](\\d{1,3}))?\\]")
        private val TTML_P_RE = Regex("<p\\b([^>]*)>(.*?)</p>", setOf(RegexOption.DOT_MATCHES_ALL, RegexOption.IGNORE_CASE))
        private val TTML_BG_SPAN_RE = Regex("<span\\b[^>]*x-bg[^>]*>.*?</span>", setOf(RegexOption.DOT_MATCHES_ALL, RegexOption.IGNORE_CASE))
        private val TTML_WORD_SPAN_RE = Regex("<span\\b([^>]*begin=[^>]*)>(.*?)</span>", setOf(RegexOption.DOT_MATCHES_ALL, RegexOption.IGNORE_CASE))
        private val TTML_BEGIN_RE = Regex("begin=\"([^\"]+)\"")
        private val TTML_END_RE = Regex("end=\"([^\"]+)\"")
        private val HTML_TAG_RE = Regex("<[^>]+>")
        private val MULTI_SPACE_RE = Regex("\\s+")
        private val SECTION_TAG_RE = Regex("^\\[(intro|outro|verse|chorus|bridge|pre-chorus|instrumental|spoken|interlude).*\\]$")
        private val SPOKEN_NARRATOR_RE = Regex("^\\((narasi|voice\\s*over|spoken|monolog|dialog|pengisi\\s*suara).*\\)$")
        private val INDO_WORDS = setOf(
            "aku", "kamu", "yang", "dan", "tidak", "tak", "di", "ke", "dari", "untuk",
            "ini", "itu", "dengan", "kita", "kau", "ku", "mu", "hati", "cinta", "rindu",
            "selalu", "pernah", "akan", "bisa", "hanya", "saat", "jika", "bila", "semua",
            "lagi", "masih", "sudah", "belum", "jangan", "karena", "karna", "dalam", "tapi"
        )
    }
}
