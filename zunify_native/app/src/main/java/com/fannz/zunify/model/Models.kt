package com.fannz.zunify.model

import org.json.JSONArray
import org.json.JSONObject
import java.util.Locale

object AppInfo {
    const val VERSION = "3.0.0"
    const val UPDATE_REPO = "Irfans128/zunify-apk"
    const val CREATOR_SIGNATURE = "Zunify v$VERSION • Create by Fannz/Irfan"
    const val CREATOR_CONTACT = "WA (+6283122013652)  •  TikTok (@fannnamikaze_)"
}

enum class UiThemeMode(val key: String, val label: String) {
    LIQUID_GLASS("liquid_glass", "Liquid Glass"),
    NEO_BRUTALISM("neo_brutalism", "Neo-Brutalism"),
    CLASSIC_IPOD("classic_ipod", "Classic iPod");

    companion object {
        fun fromKey(raw: String?): UiThemeMode = when (raw) {
            "neo_brutalism", "saweria" -> NEO_BRUTALISM
            "classic_ipod" -> CLASSIC_IPOD
            else -> LIQUID_GLASS
        }
    }
}

enum class AudioQualityTier(val key: String, val label: String) {
    AUTO("auto", "Auto"),
    LOW("low", "Rendah"),
    STANDARD("standard", "Standar"),
    HIGH("high", "Tinggi"),
    LOSSLESS("lossless", "Lossless");

    companion object {
        fun fromKey(raw: String?): AudioQualityTier =
            entries.firstOrNull { it.key == raw } ?: AUTO
    }
}

enum class RepeatMode { OFF, ALL, ONE }

data class AccentPreset(
    val id: String,
    val name: String,
    val subtitle: String,
    val primaryArgb: Long,
    val secondaryArgb: Long
)

object AccentPresets {
    val all = listOf(
        AccentPreset("ios_liquid", "Liquid Crystal", "Biru safir & aurora", 0xFF38BDF8, 0xFFC084FC),
        AccentPreset("aurora_prism", "Aurora Prism", "Sian & zamrud kaca", 0xFF22D3EE, 0xFF34D399),
        AccentPreset("brutal_amber", "Mustard Amber", "Kuning tegas", 0xFFFAAE2B, 0xFFFFD166),
        AccentPreset("crimson_z", "Crimson Glow", "Merah rubi cerah", 0xFFFF4D6D, 0xFFFF8FA3),
        AccentPreset("rose_quartz", "Rose Iridescent", "Merah muda kristal", 0xFFF472B6, 0xFFA78BFA),
        AccentPreset("lavender", "Violet Nebula", "Ungu elektrik", 0xFFA78BFA, 0xFF38BDF8),
        AccentPreset("matcha", "Emerald Frost", "Hijau mint jernih", 0xFF34D399, 0xFF60A5FA),
        AccentPreset("ipod_steel", "iPod Classic Blue", "Biru ikonik retro LCD", 0xFF2563EB, 0xFF64748B)
    )

    fun byId(id: String?): AccentPreset = all.firstOrNull { it.id == id } ?: all.first()
}

data class Song(
    val videoId: String,
    val title: String,
    val artist: String,
    val album: String = "",
    val durationSeconds: Int = 200,
    val thumbnailUrl: String = "",
    val localFilePath: String? = null,
    val browseId: String? = null
) {
    val highResArtUrl: String
        get() = when {
            thumbnailUrl.contains("googleusercontent.com") || thumbnailUrl.contains("ggpht.com") ->
                thumbnailUrl.replace(THUMB_SIZE_RE, "=w544-h544-l90-rj")
            thumbnailUrl.isNotBlank() -> thumbnailUrl
            else -> "https://i.ytimg.com/vi/$videoId/hqdefault.jpg"
        }

    val compactThumbUrl: String
        get() = when {
            thumbnailUrl.contains("googleusercontent.com") || thumbnailUrl.contains("ggpht.com") ->
                thumbnailUrl.replace(THUMB_SIZE_RE, "=w160-h160-l80-rj")
            thumbnailUrl.isNotBlank() -> thumbnailUrl
            else -> "https://i.ytimg.com/vi/$videoId/mqdefault.jpg"
        }

    val formattedDuration: String
        get() {
            val s = durationSeconds.coerceAtLeast(0)
            return "${s / 60}:${(s % 60).toString().padStart(2, '0')}"
        }

    fun toJson(): JSONObject = JSONObject().apply {
        put("videoId", videoId)
        put("title", title)
        put("artist", artist)
        put("album", album)
        put("durationSeconds", durationSeconds)
        put("thumbnailUrl", thumbnailUrl)
        if (!localFilePath.isNullOrBlank()) put("localFilePath", localFilePath)
        if (!browseId.isNullOrBlank()) put("browseId", browseId)
    }

    companion object {
        private val THUMB_SIZE_RE = Regex("=w\\d+-h\\d+.*")

        fun fromJson(o: JSONObject): Song? {
            val vid = o.optString("videoId", "").trim()
            if (vid.isEmpty()) return null
            val dur = when {
                o.has("durationSeconds") -> o.optInt("durationSeconds", 200)
                o.has("durationMs") -> (o.optLong("durationMs", 200_000L) / 1000L).toInt()
                else -> 200
            }
            val thumb = o.optString("thumbnailUrl", "").ifBlank { o.optString("highResArtUrl", "") }
            return Song(
                videoId = vid,
                title = o.optString("title", "Unknown").ifBlank { "Unknown" },
                artist = o.optString("artist", "Unknown Artist").ifBlank { "Unknown Artist" },
                album = o.optString("album", ""),
                durationSeconds = dur.coerceAtLeast(0),
                thumbnailUrl = thumb,
                localFilePath = o.optString("localFilePath", "").ifBlank { null },
                browseId = o.optString("browseId", "").ifBlank { null }
            )
        }
    }
}

data class TasteArtistSeed(
    val name: String,
    val thumbnailUrl: String = "",
    val browseId: String? = null
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("name", name)
        put("thumbnailUrl", thumbnailUrl)
        if (!browseId.isNullOrBlank()) put("browseId", browseId)
    }

    companion object {
        fun fromJson(o: JSONObject): TasteArtistSeed? {
            val n = o.optString("name", "").trim()
            if (n.isEmpty()) return null
            return TasteArtistSeed(
                name = n,
                thumbnailUrl = o.optString("thumbnailUrl", ""),
                browseId = o.optString("browseId", "").ifBlank { null }
            )
        }
    }
}

data class Playlist(
    val id: String,
    val name: String,
    val description: String = "",
    val coverUrl: String? = null,
    val origin: String? = null, // "spotify" | "youtube" | null
    val isPinned: Boolean = false,
    val createdAtMs: Long = System.currentTimeMillis(),
    val songs: List<Song> = emptyList()
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("name", name)
        put("description", description)
        if (!coverUrl.isNullOrBlank()) put("coverUrl", coverUrl)
        if (!origin.isNullOrBlank()) put("origin", origin)
        put("isPinned", isPinned)
        put("createdAtMs", createdAtMs)
        put("songs", JSONArray().apply { songs.forEach { put(it.toJson()) } })
    }

    companion object {
        fun fromJson(o: JSONObject): Playlist? {
            val id = o.optString("id", "").trim()
            val name = o.optString("name", "").trim()
            if (id.isEmpty() || name.isEmpty()) return null
            val arr = o.optJSONArray("songs")
            val list = ArrayList<Song>()
            if (arr != null) {
                for (i in 0 until arr.length()) {
                    arr.optJSONObject(i)?.let { Song.fromJson(it) }?.let { list.add(it) }
                }
            }
            val createdMs = when {
                o.has("createdAtMs") -> o.optLong("createdAtMs", System.currentTimeMillis())
                o.has("createdAt") -> runCatching {
                    java.time.Instant.parse(o.optString("createdAt")).toEpochMilli()
                }.getOrElse {
                    runCatching {
                        java.time.LocalDateTime.parse(o.optString("createdAt").take(19))
                            .atZone(java.time.ZoneId.systemDefault()).toInstant().toEpochMilli()
                    }.getOrDefault(System.currentTimeMillis())
                }
                else -> System.currentTimeMillis()
            }
            val rawOrigin = o.optString("origin", "").ifBlank {
                val desc = o.optString("description", "").lowercase()
                when {
                    desc.contains("spotify") -> "spotify"
                    desc.contains("youtube") -> "youtube"
                    else -> ""
                }
            }.ifBlank { null }
            return Playlist(
                id = id,
                name = name,
                description = o.optString("description", ""),
                coverUrl = o.optString("coverUrl", "").ifBlank { null },
                origin = rawOrigin,
                isPinned = o.optBoolean("isPinned", false),
                createdAtMs = createdMs,
                songs = list
            )
        }
    }
}

data class ArtistSummary(
    val name: String,
    val browseId: String? = null,
    val avatarUrl: String = "",
    val subtitle: String = "Artis"
)

data class AlbumItem(
    val browseId: String,
    val title: String,
    val subtitle: String = "",
    val year: String = "",
    val thumbnailUrl: String = ""
)

data class ArtistAlbumDetail(
    val album: AlbumItem,
    val artistName: String,
    val songs: List<Song>
)

data class ArtistProfile(
    val name: String,
    val browseId: String? = null,
    val avatarUrl: String = "",
    val bannerUrl: String = "",
    val monthlyListeners: String = "",
    val description: String = "",
    val topSongs: List<Song> = emptyList(),
    val albums: List<AlbumItem> = emptyList(),
    val relatedArtists: List<ArtistSummary> = emptyList()
)

data class ResolvedAudioStream(
    val url: String,
    val hlsFallbackUrl: String? = null,
    val headers: Map<String, String> = emptyMap(),
    val bitrateKbps: Int = 128,
    val mimeType: String = "audio/mp4",
    val isLossless: Boolean = false,
    val isDashManifest: Boolean = false,
    val formatLabel: String = "AAC",
    val fileExtension: String = "m4a"
)

data class LyricWord(
    val text: String,
    val startMs: Long,
    val endMs: Long
)

data class LyricLine(
    val timestampMs: Long,
    val endMs: Long? = null,
    val text: String,
    val words: List<LyricWord> = emptyList(),
    val romanizedText: String? = null,
    val translatedIndoText: String? = null
)

data class SyncedLyrics(
    val source: String,
    val isSynced: Boolean,
    val hasWordSync: Boolean = false,
    val hasNonLatinScript: Boolean = false,
    val shouldShowTranslation: Boolean = false,
    val lines: List<LyricLine>
)

data class SongBookmark(
    val id: String,
    val positionMs: Long,
    val label: String
)

data class EqPreset(
    val name: String,
    val subtitle: String,
    val bandsMb: List<Int>, // 5 bands: 60Hz, 230Hz, 910Hz, 3.6kHz, 14kHz (-1500..+1500)
    val bassBoost: Int = 0,
    val virtualizer: Int = 0
)

object EqPresets {
    val all = listOf(
        EqPreset("Normal", "Suara rata & murni studio", listOf(0, 0, 0, 0, 0), 0, 0),
        EqPreset("Loudness", "Punchy, hangat & detail di semua volume", listOf(550, 320, -80, 380, 520), 420, 380),
        EqPreset("Bass Boost", "Sub-bass dalam tanpa menutupi vokal", listOf(1050, 720, -100, 220, 380), 880, 350),
        EqPreset("Spatial 3D", "Panggung suara luas & imersif", listOf(620, 280, 120, 540, 780), 480, 920),
        EqPreset("Vokal & Akustik", "Vokal penyanyi & petikan gitar lebih jernih", listOf(-180, 80, 680, 720, 340), 160, 450),
        EqPreset("Pop", "Seimbang untuk Pop Indonesia & Global", listOf(380, 460, 150, 480, 420), 380, 500),
        EqPreset("Rock", "Gebukan drum & gitar lebih bertenaga", listOf(780, 420, -180, 520, 820), 620, 450),
        EqPreset("EDM", "Tendangan bass maksimal & treble tajam", listOf(1150, 680, -220, 420, 850), 950, 780),
        EqPreset("Lo-Fi Chill", "Hangat & lembut untuk santai malam hari", listOf(450, 520, 180, -240, -450), 400, 600)
    )

    fun findByName(raw: String?): EqPreset? {
        val norm = raw?.lowercase()?.trim() ?: return null
        all.firstOrNull { it.name.lowercase() == norm }?.let { return it }
        return when {
            norm.contains("flat") || norm.contains("normal") -> all[0]
            norm.contains("loudness") -> all[1]
            norm.contains("bass") -> all[2]
            norm.contains("spatial") || norm.contains("3d") -> all[3]
            norm.contains("vokal") || norm.contains("akustik") -> all[4]
            norm.contains("pop") -> all[5]
            norm.contains("rock") -> all[6]
            norm.contains("edm") || norm.contains("hip") -> all[7]
            norm.contains("lo-fi") || norm.contains("lofi") || norm.contains("malam") -> all[8]
            else -> null
        }
    }
}

data class PlaybackSpeedPreset(
    val id: String,
    val label: String,
    val speed: Float,
    val pitch: Float
)

object PlaybackSpeedPresets {
    val all = listOf(
        PlaybackSpeedPreset("normal", "Normal", 1.0f, 1.0f),
        PlaybackSpeedPreset("slowed", "Slowed", 0.85f, 0.88f),
        PlaybackSpeedPreset("daycore", "Daycore", 0.82f, 0.82f),
        PlaybackSpeedPreset("sped_up", "Sped Up", 1.18f, 1.12f),
        PlaybackSpeedPreset("nightcore", "Nightcore", 1.25f, 1.22f)
    )
}

data class DspStatus(
    val sessionBound: Boolean = false,
    val sessionId: Int = -1,
    val usingDynamicsProcessing: Boolean = false,
    val eqReady: Boolean = false,
    val eqActive: Boolean = false,
    val balanceReady: Boolean = false
)

data class UsbDacStatus(
    val supportedApi: Boolean = false,
    val usbConnected: Boolean = false,
    val dacName: String = "",
    val bitPerfectSupported: Boolean = false,
    val bitPerfectActive: Boolean = false,
    val maxSampleRate: Int = 48000
)

data class AudioOutputDevice(
    val id: Int,
    val name: String,
    val category: String, // speaker | bluetooth | wired | usb | other
    val isActive: Boolean,
    val maxSampleRate: Int = 48000
)

data class AudioOutputState(
    val devices: List<AudioOutputDevice> = emptyList(),
    val activeDeviceId: Int = -1,
    val activeDeviceName: String = "Speaker Ponsel",
    val activeCategory: String = "speaker",
    val volume: Float = 0.5f,
    val currentVolume: Int = 7,
    val maxVolume: Int = 15
)

data class NetworkQualityInfo(
    val transport: String = "wifi",
    val isMetered: Boolean = false,
    val downstreamKbps: Int = 20000,
    val recommendedTier: AudioQualityTier = AudioQualityTier.HIGH,
    val label: String = "Wi-Fi"
)

data class SmartCacheStats(
    val enabled: Boolean = true,
    val usedBytes: Long = 0L,
    val maxMb: Int = 300,
    val trackCount: Int = 0
) {
    val fillRatio: Float
        get() = if (maxMb <= 0) 0f else (usedBytes.toFloat() / (maxMb.toFloat() * 1024f * 1024f)).coerceIn(0f, 1f)

    val formattedUsage: String
        get() = when {
            usedBytes >= 1024L * 1024L * 1024L -> String.format(Locale.US, "%.2f GB", usedBytes / (1024.0 * 1024.0 * 1024.0))
            usedBytes >= 1024L * 1024L -> String.format(Locale.US, "%.1f MB", usedBytes / (1024.0 * 1024.0))
            usedBytes >= 1024L -> "${usedBytes / 1024L} KB"
            else -> "0 MB"
        }
}

data class RapotArtistStat(
    val name: String,
    val playCount: Int,
    val totalMinutes: Int,
    val thumbnailUrl: String = ""
)

data class WeeklyRapot(
    val totalMinutes: Int,
    val totalPlays: Int,
    val uniqueSongs: Int = 0,
    val uniqueArtists: Int = 0,
    val topSongs: List<Pair<Song, Int>>,
    val topArtists: List<Pair<String, Int>>,
    val topArtistStats: List<RapotArtistStat> = emptyList(),
    val minutesPerWeekday: List<Int> = List(7) { 0 }, // 0=Sen .. 6=Min
    val weekLabel: String = "Minggu Ini",
    val peakHourLabel: String,
    val vibeTitle: String,
    val vibeSummary: String
) {
    val formattedListenTime: String
        get() {
            val h = totalMinutes / 60
            val m = totalMinutes % 60
            return if (h > 0) "${h}j ${m}m" else "$m menit"
        }
}

data class UpdateInfo(
    val version: String,
    val changelog: String,
    val apkUrl: String,
    val apkName: String,
    val apkSizeBytes: Long,
    val releasePageUrl: String,
    val zunifyGUrl: String? = null,
    val zunifyGName: String? = null,
    val zunifyGSizeBytes: Long = 0L
) {
    val hasZunifyG: Boolean get() = !zunifyGUrl.isNullOrBlank()
    val sizeLabel: String
        get() = if (apkSizeBytes <= 0L) "" else String.format(Locale.US, "%.1f MB", apkSizeBytes / (1024.0 * 1024.0))
}
