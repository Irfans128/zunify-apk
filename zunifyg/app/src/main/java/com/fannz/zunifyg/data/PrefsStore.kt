package com.fannz.zunifyg.data

import android.content.Context
import android.content.SharedPreferences
import com.fannz.zunifyg.model.LitePlaylist
import com.fannz.zunifyg.model.LiteSong
import com.fannz.zunifyg.model.QualityTier
import org.json.JSONArray
import org.json.JSONObject

class PrefsStore(context: Context) {
    private val prefs: SharedPreferences =
        context.applicationContext.getSharedPreferences("zunifyg_prefs", Context.MODE_PRIVATE)

    var qualityTier: QualityTier
        get() = QualityTier.fromKey(prefs.getString(K_QUALITY, "low"))
        set(value) { prefs.edit().putString(K_QUALITY, value.key).apply() }

    var repeatMode: Int
        get() = prefs.getInt(K_REPEAT, 0).coerceIn(0, 2)
        set(value) { prefs.edit().putInt(K_REPEAT, value.coerceIn(0, 2)).apply() }

    var autoRadioEnabled: Boolean
        get() = prefs.getBoolean(K_AUTO_RADIO, true)
        set(value) { prefs.edit().putBoolean(K_AUTO_RADIO, value).apply() }

    var gameMixMode: Boolean
        get() = prefs.getBoolean(K_GAME_MIX, true)
        set(value) { prefs.edit().putBoolean(K_GAME_MIX, value).apply() }

    var musicVolume: Float
        get() = prefs.getFloat(K_VOLUME, 1.0f).coerceIn(0f, 1f)
        set(value) { prefs.edit().putFloat(K_VOLUME, value.coerceIn(0f, 1f)).apply() }

    fun loadPlaylists(): List<LitePlaylist> {
        val raw = prefs.getString(K_PLAYLISTS, null) ?: return emptyList()
        return runCatching {
            val arr = JSONArray(raw)
            buildList(arr.length()) {
                for (i in 0 until arr.length()) {
                    arr.optJSONObject(i)?.let { add(LitePlaylist.fromJson(it)) }
                }
            }
        }.getOrDefault(emptyList())
    }

    fun savePlaylists(list: List<LitePlaylist>) {
        val arr = JSONArray()
        for (pl in list) arr.put(pl.toJson())
        prefs.edit().putString(K_PLAYLISTS, arr.toString()).apply()
    }

    fun loadDownloads(): List<LiteSong> {
        val raw = prefs.getString(K_DOWNLOADS, null) ?: return emptyList()
        return runCatching {
            val arr = JSONArray(raw)
            buildList(arr.length()) {
                for (i in 0 until arr.length()) {
                    arr.optJSONObject(i)?.let {
                        val song = LiteSong.fromJson(it)
                        if (song.videoId.isNotEmpty()) add(song)
                    }
                }
            }
        }.getOrDefault(emptyList())
    }

    fun saveDownloads(list: List<LiteSong>) {
        val arr = JSONArray()
        for (s in list) arr.put(s.toJson())
        prefs.edit().putString(K_DOWNLOADS, arr.toString()).apply()
    }

    fun loadSearchHistory(): List<String> {
        val raw = prefs.getString(K_HISTORY, null) ?: return emptyList()
        return runCatching {
            val arr = JSONArray(raw)
            buildList(arr.length()) {
                for (i in 0 until arr.length()) {
                    val q = arr.optString(i, "").trim()
                    if (q.isNotEmpty()) add(q)
                }
            }
        }.getOrDefault(emptyList())
    }

    fun saveSearchHistory(list: List<String>) {
        val arr = JSONArray()
        for (q in list) arr.put(q)
        prefs.edit().putString(K_HISTORY, arr.toString()).apply()
    }

    fun loadLastPlayback(): Pair<LiteSong, Long>? {
        val raw = prefs.getString(K_LAST_SONG, null) ?: return null
        val posMs = prefs.getLong(K_LAST_POS_MS, 0L).coerceAtLeast(0L)
        return runCatching {
            val song = LiteSong.fromJson(JSONObject(raw))
            if (song.videoId.isNotEmpty()) song to posMs else null
        }.getOrNull()
    }

    fun saveLastPlayback(song: LiteSong, posMs: Long) {
        prefs.edit()
            .putString(K_LAST_SONG, song.toJson().toString())
            .putLong(K_LAST_POS_MS, posMs.coerceAtLeast(0L))
            .apply()
    }

    companion object {
        private const val K_QUALITY = "zg_quality_tier"
        private const val K_REPEAT = "zg_repeat_mode"
        private const val K_AUTO_RADIO = "zg_auto_radio"
        private const val K_GAME_MIX = "zg_game_mix_mode"
        private const val K_VOLUME = "zg_music_volume"
        private const val K_PLAYLISTS = "zg_playlists_v1"
        private const val K_DOWNLOADS = "zg_downloads_v1"
        private const val K_HISTORY = "zg_search_history_v1"
        private const val K_LAST_SONG = "zg_last_song_v1"
        private const val K_LAST_POS_MS = "zg_last_pos_ms"
    }
}
