package com.fannz.zunifyg.model

import org.json.JSONArray
import org.json.JSONObject

data class LiteSong(
    val videoId: String,
    val title: String,
    val artist: String,
    val durationSeconds: Int,
    val thumbnailUrl: String,
    val localPath: String? = null,
    val isDownloaded: Boolean = false
) {
    val formattedDuration: String
        get() {
            val s = durationSeconds.coerceAtLeast(0)
            return "${s / 60}:${(s % 60).toString().padStart(2, '0')}"
        }

    fun toJson(): JSONObject = JSONObject().apply {
        put("v", videoId)
        put("t", title)
        put("a", artist)
        put("d", durationSeconds)
        put("u", thumbnailUrl)
        if (!localPath.isNullOrEmpty()) put("lp", localPath)
        if (isDownloaded) put("dl", 1)
    }

    companion object {
        fun fromJson(obj: JSONObject): LiteSong = LiteSong(
            videoId = obj.optString("v", ""),
            title = obj.optString("t", "Unknown"),
            artist = obj.optString("a", "Unknown Artist"),
            durationSeconds = obj.optInt("d", 180),
            thumbnailUrl = obj.optString("u", ""),
            localPath = obj.optString("lp", "").ifEmpty { null },
            isDownloaded = obj.optInt("dl", 0) == 1 || obj.optBoolean("dl", false)
        )
    }
}

data class LitePlaylist(
    val id: String,
    val name: String,
    val songs: List<LiteSong>
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("n", name)
        val arr = JSONArray()
        for (s in songs) arr.put(s.toJson())
        put("s", arr)
    }

    companion object {
        fun fromJson(obj: JSONObject): LitePlaylist {
            val arr = obj.optJSONArray("s") ?: JSONArray()
            val list = ArrayList<LiteSong>(arr.length())
            for (i in 0 until arr.length()) {
                val item = arr.optJSONObject(i) ?: continue
                val song = LiteSong.fromJson(item)
                if (song.videoId.isNotEmpty()) list.add(song)
            }
            return LitePlaylist(
                id = obj.optString("id", ""),
                name = obj.optString("n", "Playlist"),
                songs = list
            )
        }
    }
}

data class LiteAudioStream(
    val url: String,
    val hlsUrl: String?,
    val userAgent: String,
    val bitrateKbps: Int
)

enum class QualityTier(val key: String, val shortLabel: String, val fullLabel: String) {
    LOW("low", "64k", "Hemat (64k)"),
    STANDARD("standard", "128k", "Normal (128k)"),
    HIGH("high", "160k", "Tinggi (160k)");

    companion object {
        fun fromKey(key: String?): QualityTier = when (key) {
            "standard" -> STANDARD
            "high" -> HIGH
            else -> LOW
        }
    }
}

data class PlaybackSnapshot(
    val queue: List<LiteSong> = emptyList(),
    val currentIndex: Int = -1,
    val isPlaying: Boolean = false,
    val isLoading: Boolean = false,
    val isFetchingRadio: Boolean = false,
    val isPendingResume: Boolean = false,
    val savedResumePosMs: Long = 0L,
    val qualityTier: QualityTier = QualityTier.LOW,
    val repeatMode: Int = 0, // 0 = Off, 1 = All, 2 = One
    val autoRadioEnabled: Boolean = true,
    val gameMixMode: Boolean = true,
    val activeBitrateKbps: Int = 64,
    val playlists: List<LitePlaylist> = emptyList(),
    val downloadedSongs: List<LiteSong> = emptyList(),
    val downloadedIds: Set<String> = emptySet(),
    val searchHistory: List<String> = emptyList()
) {
    val currentSong: LiteSong?
        get() = queue.getOrNull(currentIndex)

    fun isDownloaded(videoId: String): Boolean = videoId in downloadedIds
}
