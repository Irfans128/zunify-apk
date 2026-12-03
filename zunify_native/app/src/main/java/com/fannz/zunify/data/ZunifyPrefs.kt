package com.fannz.zunify.data

import android.content.Context
import android.content.SharedPreferences
import android.util.Base64
import com.fannz.zunify.model.AudioQualityTier
import com.fannz.zunify.model.Playlist
import com.fannz.zunify.model.Song
import com.fannz.zunify.model.SongBookmark
import com.fannz.zunify.model.TasteArtistSeed
import com.fannz.zunify.model.UiThemeMode
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayInputStream
import java.io.ObjectInputStream

/**
 * Modular, zero-overhead SharedPreferences repository with automatic 1-time migration
 * from legacy Flutter v2.0.2 (`FlutterSharedPreferences`) so existing users keep
 * 100% of their username, favorites, playlists, downloads, taste seeds, and settings.
 */
class ZunifyPrefs(context: Context) {

    private val appContext = context.applicationContext
    private val prefs: SharedPreferences =
        appContext.getSharedPreferences("zunify_native_v3", Context.MODE_PRIVATE)

    init {
        migrateFromLegacyFlutterIfNeeded()
    }

    // --- Profile & Onboarding ---
    var username: String
        get() = prefs.getString("username", "Fannz") ?: "Fannz"
        set(v) = prefs.edit().putString("username", v.trim().ifEmpty { "Fannz" }).apply()

    var hasCompletedOnboarding: Boolean
        get() = prefs.getBoolean("onboarding_completed", false)
        set(v) = prefs.edit().putBoolean("onboarding_completed", v).apply()

    var hasCompletedTasteSetup: Boolean
        get() = prefs.getBoolean("taste_setup_completed_v3", false)
        set(v) = prefs.edit().putBoolean("taste_setup_completed_v3", v).apply()

    var seenWhatsNewVersion: String
        get() = prefs.getString("whats_new_seen_version", "") ?: ""
        set(v) = prefs.edit().putString("whats_new_seen_version", v).apply()

    var seenZidnyBirthday2026: Boolean
        get() = prefs.getBoolean("zidny_bday_2026_seen_v3", false)
        set(v) = prefs.edit().putBoolean("zidny_bday_2026_seen_v3", v).apply()

    // --- Theme & Appearance ---
    var uiThemeMode: UiThemeMode
        get() = UiThemeMode.fromKey(prefs.getString("ui_theme_mode", "liquid_glass"))
        set(v) = prefs.edit().putString("ui_theme_mode", v.key).apply()

    var accentPresetId: String
        get() = prefs.getString("accent_preset_id", "ios_liquid") ?: "ios_liquid"
        set(v) = prefs.edit().putString("accent_preset_id", v).apply()

    var oledDarkMode: Boolean
        get() = prefs.getBoolean("oled_dark_mode", false)
        set(v) = prefs.edit().putBoolean("oled_dark_mode", v).apply()

    var dynamicAlbumColorEnabled: Boolean
        get() = prefs.getBoolean("dynamic_album_color", true)
        set(v) = prefs.edit().putBoolean("dynamic_album_color", v).apply()

    var dynamicFullAccentEnabled: Boolean
        get() = prefs.getBoolean("dynamic_full_accent", true)
        set(v) = prefs.edit().putBoolean("dynamic_full_accent", v).apply()

    var playerCoverStyle: String // "artwork" | "vinyl"
        get() = prefs.getString("player_cover_style", "artwork") ?: "artwork"
        set(v) = prefs.edit().putString("player_cover_style", v).apply()

    var waveformSeekbarEnabled: Boolean
        get() = prefs.getBoolean("waveform_seekbar", true)
        set(v) = prefs.edit().putBoolean("waveform_seekbar", v).apply()

    var lyricsCenterAligned: Boolean
        get() = prefs.getBoolean("lyrics_center_aligned", false)
        set(v) = prefs.edit().putBoolean("lyrics_center_aligned", v).apply()

    var lyricsFontScale: Float
        get() = prefs.getFloat("lyrics_font_scale", 1.0f).coerceIn(0.85f, 1.25f)
        set(v) = prefs.edit().putFloat("lyrics_font_scale", v.coerceIn(0.85f, 1.25f)).apply()

    var showLyricTranslation: Boolean
        get() = prefs.getBoolean("show_lyric_translation", true)
        set(v) = prefs.edit().putBoolean("show_lyric_translation", v).apply()

    var showLyricRomanization: Boolean
        get() = prefs.getBoolean("show_lyric_romanization", true)
        set(v) = prefs.edit().putBoolean("show_lyric_romanization", v).apply()

    // --- Audio & Playback ---
    var audioQualityTier: AudioQualityTier
        get() = AudioQualityTier.fromKey(prefs.getString("audio_quality_tier", "auto"))
        set(v) = prefs.edit().putString("audio_quality_tier", v.key).apply()

    var crossfadeSeconds: Int
        get() = prefs.getInt("crossfade_seconds", 0).coerceIn(0, 12)
        set(v) = prefs.edit().putInt("crossfade_seconds", v.coerceIn(0, 12)).apply()

    var skipSilenceEnabled: Boolean
        get() = prefs.getBoolean("skip_silence", false)
        set(v) = prefs.edit().putBoolean("skip_silence", v).apply()

    var loudnessNormEnabled: Boolean
        get() = prefs.getBoolean("loudness_norm_enabled", false)
        set(v) = prefs.edit().putBoolean("loudness_norm_enabled", v).apply()

    var loudnessGainMb: Int
        get() = prefs.getInt("loudness_gain_mb", 350).coerceIn(0, 750)
        set(v) = prefs.edit().putInt("loudness_gain_mb", v.coerceIn(0, 750)).apply()

    var hiRes24BitEnabled: Boolean
        get() = prefs.getBoolean("hires_24bit_enabled", true)
        set(v) = prefs.edit().putBoolean("hires_24bit_enabled", v).apply()

    var bitPerfectDacEnabled: Boolean
        get() = prefs.getBoolean("bit_perfect_dac_enabled", false)
        set(v) = prefs.edit().putBoolean("bit_perfect_dac_enabled", v).apply()

    var autoplayEnabled: Boolean
        get() = prefs.getBoolean("autoplay_enabled", true)
        set(v) = prefs.edit().putBoolean("autoplay_enabled", v).apply()

    var smartCacheMaxMb: Int
        get() = prefs.getInt("smart_cache_max_mb", 300)
        set(v) = prefs.edit().putInt("smart_cache_max_mb", v).apply()

    // --- Equalizer / DSP ---
    var eqEnabled: Boolean
        get() = prefs.getBoolean("eq_enabled", false)
        set(v) = prefs.edit().putBoolean("eq_enabled", v).apply()

    var eqPresetName: String
        get() = prefs.getString("eq_preset_name", "Flat") ?: "Flat"
        set(v) = prefs.edit().putString("eq_preset_name", v).apply()

    var eqBandsMb: List<Int>
        get() {
            val raw = prefs.getString("eq_bands_mb", "0,0,0,0,0") ?: "0,0,0,0,0"
            val parts = raw.split(",").mapNotNull { it.trim().toIntOrNull() }
            return if (parts.size == 5) parts else listOf(0, 0, 0, 0, 0)
        }
        set(v) = prefs.edit().putString("eq_bands_mb", v.take(5).joinToString(",")).apply()

    var bassBoostStrength: Int
        get() = prefs.getInt("eq_bass_boost", 0).coerceIn(0, 1000)
        set(v) = prefs.edit().putInt("eq_bass_boost", v.coerceIn(0, 1000)).apply()

    var virtualizerStrength: Int
        get() = prefs.getInt("eq_virtualizer", 0).coerceIn(0, 1000)
        set(v) = prefs.edit().putInt("eq_virtualizer", v.coerceIn(0, 1000)).apply()

    var stereoBalance: Float
        get() = prefs.getFloat("eq_stereo_balance", 0f).coerceIn(-1f, 1f)
        set(v) = prefs.edit().putFloat("eq_stereo_balance", v.coerceIn(-1f, 1f)).apply()

    // --- Library Collections ---
    fun loadFavorites(): List<Song> = loadSongList("favorite_songs")
    fun saveFavorites(list: List<Song>) = saveSongList("favorite_songs", list)

    fun loadDownloaded(): List<Song> = loadSongList("downloaded_songs")
    fun saveDownloaded(list: List<Song>) = saveSongList("downloaded_songs", list)

    fun loadRecentlyPlayed(): List<Song> = loadSongList("recently_played")
    fun saveRecentlyPlayed(list: List<Song>) = saveSongList("recently_played", list.take(60))

    fun loadTasteSongs(): List<Song> = loadSongList("taste_seed_songs")
    fun saveTasteSongs(list: List<Song>) = saveSongList("taste_seed_songs", list)

    fun loadTasteArtists(): List<TasteArtistSeed> {
        val raw = prefs.getString("taste_seed_artists", null) ?: return emptyList()
        return runCatching {
            val arr = JSONArray(raw)
            (0 until arr.length()).mapNotNull { arr.optJSONObject(it)?.let(TasteArtistSeed::fromJson) }
        }.getOrDefault(emptyList())
    }

    fun saveTasteArtists(list: List<TasteArtistSeed>) {
        val arr = JSONArray().apply { list.forEach { put(it.toJson()) } }
        prefs.edit().putString("taste_seed_artists", arr.toString()).apply()
    }

    fun loadPlaylists(): List<Playlist> {
        val raw = prefs.getString("user_playlists", null) ?: return emptyList()
        return runCatching {
            val arr = JSONArray(raw)
            (0 until arr.length()).mapNotNull { arr.optJSONObject(it)?.let(Playlist::fromJson) }
        }.getOrDefault(emptyList())
    }

    fun savePlaylists(list: List<Playlist>) {
        val arr = JSONArray().apply { list.forEach { put(it.toJson()) } }
        prefs.edit().putString("user_playlists", arr.toString()).apply()
    }

    fun loadSearchHistory(): List<String> {
        val raw = prefs.getString("search_history", null) ?: return emptyList()
        return runCatching {
            val arr = JSONArray(raw)
            (0 until arr.length()).mapNotNull { arr.optString(it).takeIf(String::isNotBlank) }
        }.getOrDefault(emptyList())
    }

    fun saveSearchHistory(list: List<String>) {
        val arr = JSONArray().apply { list.take(25).forEach { put(it) } }
        prefs.edit().putString("search_history", arr.toString()).apply()
    }

    fun loadBookmarks(videoId: String): List<SongBookmark> {
        val raw = prefs.getString("bookmarks_$videoId", null) ?: return emptyList()
        return runCatching {
            val arr = JSONArray(raw)
            (0 until arr.length()).mapNotNull { i ->
                val o = arr.optJSONObject(i) ?: return@mapNotNull null
                SongBookmark(
                    id = o.optString("id", ""),
                    positionMs = o.optLong("posMs", 0L),
                    label = o.optString("label", "Momen Favorit")
                )
            }
        }.getOrDefault(emptyList())
    }

    fun saveBookmarks(videoId: String, list: List<SongBookmark>) {
        val arr = JSONArray().apply {
            list.forEach { b ->
                put(JSONObject().apply {
                    put("id", b.id)
                    put("posMs", b.positionMs)
                    put("label", b.label)
                })
            }
        }
        prefs.edit().putString("bookmarks_$videoId", arr.toString()).apply()
    }

    // --- Resume Playback State (Spotify-style continue where you left off) ---
    fun saveResumeState(song: Song, positionMs: Long, queue: List<Song>, contextName: String?) {
        val obj = JSONObject().apply {
            put("song", song.toJson())
            put("positionMs", positionMs.coerceAtLeast(0L))
            put("contextName", contextName ?: "")
            put("queue", JSONArray().apply { queue.take(40).forEach { put(it.toJson()) } })
        }
        prefs.edit().putString("resume_state_v3", obj.toString()).apply()
    }

    data class ResumeSnapshot(
        val song: Song,
        val positionMs: Long,
        val queue: List<Song>,
        val contextName: String?
    )

    fun loadResumeState(): ResumeSnapshot? {
        val raw = prefs.getString("resume_state_v3", null) ?: return null
        return runCatching {
            val obj = JSONObject(raw)
            val song = obj.optJSONObject("song")?.let(Song::fromJson) ?: return null
            val pos = obj.optLong("positionMs", 0L).coerceAtLeast(0L)
            val ctx = obj.optString("contextName", "").ifBlank { null }
            val qArr = obj.optJSONArray("queue")
            val queue = ArrayList<Song>()
            if (qArr != null) {
                for (i in 0 until qArr.length()) {
                    qArr.optJSONObject(i)?.let(Song::fromJson)?.let { queue.add(it) }
                }
            }
            ResumeSnapshot(song, pos, queue, ctx)
        }.getOrNull()
    }

    // --- Update Checker Throttle ---
    var lastUpdateCheckMs: Long
        get() = prefs.getLong("update_last_check_ms", 0L)
        set(v) = prefs.edit().putLong("update_last_check_ms", v).apply()

    var skippedUpdateVersion: String
        get() = prefs.getString("update_skipped_version", "") ?: ""
        set(v) = prefs.edit().putString("update_skipped_version", v).apply()

    var offlineMode: Boolean
        get() = prefs.getBoolean("offline_mode_v3", false)
        set(v) = prefs.edit().putBoolean("offline_mode_v3", v).apply()

    var seenZidnyNotif2026: Boolean
        get() = prefs.getBoolean("zidny_bday_notif_2026_shown", false)
        set(v) = prefs.edit().putBoolean("zidny_bday_notif_2026_shown", v).apply()

    var lastRapotPopupWeek: String
        get() = prefs.getString("rapot_last_popup_week", "") ?: ""
        set(v) = prefs.edit().putString("rapot_last_popup_week", v).apply()

    fun loadStarterArtistThumbs(): Map<String, String> {
        val raw = prefs.getString("starter_artist_thumbs_v2", null) ?: return emptyMap()
        return runCatching {
            val o = JSONObject(raw)
            val map = LinkedHashMap<String, String>()
            val it = o.keys()
            while (it.hasNext()) {
                val k = it.next()
                val v = o.optString(k, "")
                if (v.isNotBlank()) map[k] = v
            }
            map
        }.getOrDefault(emptyMap())
    }

    fun saveStarterArtistThumbs(map: Map<String, String>) {
        val o = JSONObject()
        map.forEach { (k, v) -> if (v.isNotBlank()) o.put(k, v) }
        prefs.edit().putString("starter_artist_thumbs_v2", o.toString()).apply()
    }

    private fun loadSongList(key: String): List<Song> {
        val raw = prefs.getString(key, null) ?: return emptyList()
        return runCatching {
            val arr = JSONArray(raw)
            (0 until arr.length()).mapNotNull { arr.optJSONObject(it)?.let(Song::fromJson) }
        }.getOrDefault(emptyList())
    }

    private fun saveSongList(key: String, list: List<Song>) {
        val arr = JSONArray().apply { list.forEach { put(it.toJson()) } }
        prefs.edit().putString(key, arr.toString()).apply()
    }

    /**
     * Automatically imports existing Flutter v2.0.2/v3.0.0 user data on first launch after upgrading
     * so users NEVER lose favorites, playlists, downloads, search history, audio/EQ, or theme settings.
     */
    private fun migrateFromLegacyFlutterIfNeeded() {
        if (prefs.getBoolean("migrated_from_flutter_v3_full", false)) return
        prefs.edit().putBoolean("migrated_from_flutter_v3_full", true).apply()

        val legacy = appContext.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        if (legacy.all.isEmpty()) return

        fun safe(block: () -> Unit) { runCatching(block) }
        fun readFlutterInt(key: String, default: Int): Int {
            if (!legacy.contains(key)) return default
            return runCatching { legacy.getLong(key, default.toLong()).toInt() }
                .getOrElse { runCatching { legacy.getInt(key, default) }.getOrDefault(default) }
        }
        fun readFlutterFloat(key: String, default: Float): Float {
            if (!legacy.contains(key)) return default
            val raw = runCatching { legacy.getString(key, null) }.getOrNull()
            if (raw != null) {
                val doublePrefix = "VGhpcyBpcyB0aGUgcHJlZml4IGZvciBhIGRvdWJsZS4"
                val stripped = if (raw.startsWith(doublePrefix)) raw.removePrefix(doublePrefix) else raw
                stripped.toFloatOrNull()?.let { return it }
            }
            return runCatching { legacy.getFloat(key, default) }.getOrDefault(default)
        }

        safe { if (legacy.getBoolean("flutter.onboarding_completed", false)) hasCompletedOnboarding = true }
        safe { if (legacy.getBoolean("flutter.taste_setup_completed_v3", false)) hasCompletedTasteSetup = true }
        safe {
            legacy.getString("flutter.local_user_profile", null)?.let { raw ->
                val name = JSONObject(raw).optString("username", "").trim()
                if (name.isNotEmpty()) username = name
            }
        }
        safe { legacy.getString("flutter.ui_theme_mode_v2", null)?.let { uiThemeMode = UiThemeMode.fromKey(it) } }
        safe { if (legacy.contains("flutter.oled_pure_black")) oledDarkMode = legacy.getBoolean("flutter.oled_pure_black", false) }
        safe {
            legacy.getString("flutter.theme_preset_id_v2", null)?.let { preset ->
                accentPresetId = if (preset == "saweria_amber") "brutal_amber" else preset
            }
        }
        safe { if (legacy.contains("flutter.dynamic_album_color")) dynamicAlbumColorEnabled = legacy.getBoolean("flutter.dynamic_album_color", true) }
        safe { if (legacy.contains("flutter.dynamic_full_accent_v2")) dynamicFullAccentEnabled = legacy.getBoolean("flutter.dynamic_full_accent_v2", false) }
        safe { legacy.getString("flutter.player_cover_style_v2", null)?.let { playerCoverStyle = it } }
        safe { if (legacy.contains("flutter.waveform_seekbar_v3")) waveformSeekbarEnabled = legacy.getBoolean("flutter.waveform_seekbar_v3", true) }
        safe { if (legacy.contains("flutter.lyrics_center_aligned_v2")) lyricsCenterAligned = legacy.getBoolean("flutter.lyrics_center_aligned_v2", false) }
        safe { if (legacy.contains("flutter.lyrics_font_scale_v2")) lyricsFontScale = readFlutterFloat("flutter.lyrics_font_scale_v2", 1.0f) }

        // Audio, DSP & Equalizer preferences
        safe { legacy.getString("flutter.audio_quality_tier_v2", null)?.let { audioQualityTier = AudioQualityTier.fromKey(it) } }
        safe { if (legacy.contains("flutter.crossfade_seconds")) crossfadeSeconds = readFlutterInt("flutter.crossfade_seconds", 0) }
        safe { if (legacy.contains("flutter.skip_silence_enabled_v3")) skipSilenceEnabled = legacy.getBoolean("flutter.skip_silence_enabled_v3", false) }
        safe { if (legacy.contains("flutter.loudness_norm_enabled_v3")) loudnessNormEnabled = legacy.getBoolean("flutter.loudness_norm_enabled_v3", false) }
        safe { if (legacy.contains("flutter.loudness_gain_mb_v3")) loudnessGainMb = readFlutterInt("flutter.loudness_gain_mb_v3", 350) }
        safe { if (legacy.contains("flutter.hires_24bit_enabled_v3")) hiRes24BitEnabled = legacy.getBoolean("flutter.hires_24bit_enabled_v3", true) }
        safe { if (legacy.contains("flutter.bit_perfect_dac_enabled_v3")) bitPerfectDacEnabled = legacy.getBoolean("flutter.bit_perfect_dac_enabled_v3", false) }
        safe { if (legacy.contains("flutter.autoplay_enabled")) autoplayEnabled = legacy.getBoolean("flutter.autoplay_enabled", true) }
        safe { if (legacy.contains("flutter.smart_cache_max_mb_v3")) smartCacheMaxMb = readFlutterInt("flutter.smart_cache_max_mb_v3", 300) }
        safe { if (legacy.contains("flutter.eq_enabled_v2")) eqEnabled = legacy.getBoolean("flutter.eq_enabled_v2", false) }
        safe { legacy.getString("flutter.eq_preset_name_v2", null)?.let { eqPresetName = it } }
        safe {
            legacy.getString("flutter.eq_band_levels_v3", null)?.let { raw ->
                val arr = JSONArray(raw)
                if (arr.length() == 5) eqBandsMb = (0 until 5).map { arr.optInt(it, 0) }
            }
        }
        safe { if (legacy.contains("flutter.eq_bass_boost_v3")) bassBoostStrength = readFlutterInt("flutter.eq_bass_boost_v3", 0) }
        safe { if (legacy.contains("flutter.eq_virtualizer_v3")) virtualizerStrength = readFlutterInt("flutter.eq_virtualizer_v3", 0) }
        safe { if (legacy.contains("flutter.stereo_balance_v3")) stereoBalance = readFlutterFloat("flutter.stereo_balance_v3", 0f) }
        safe {
            if (legacy.getBoolean("flutter.zidny_bday_v300_final_dialog_shown", false)) {
                seenZidnyBirthday2026 = true
            }
        }

        // Collections
        safe {
            decodeFlutterStringList(legacy, "flutter.favorite_songs")
                .mapNotNull { runCatching { Song.fromJson(JSONObject(it)) }.getOrNull() }
                .takeIf { it.isNotEmpty() }
                ?.let { saveFavorites(it) }
        }
        safe {
            decodeFlutterStringList(legacy, "flutter.downloaded_songs")
                .mapNotNull { runCatching { Song.fromJson(JSONObject(it)) }.getOrNull() }
                .takeIf { it.isNotEmpty() }
                ?.let { saveDownloaded(it) }
        }
        safe {
            decodeFlutterStringList(legacy, "flutter.recently_played")
                .mapNotNull { runCatching { Song.fromJson(JSONObject(it)) }.getOrNull() }
                .takeIf { it.isNotEmpty() }
                ?.let { saveRecentlyPlayed(it) }
        }
        safe {
            decodeFlutterStringList(legacy, "flutter.user_playlists")
                .mapNotNull { runCatching { Playlist.fromJson(JSONObject(it)) }.getOrNull() }
                .takeIf { it.isNotEmpty() }
                ?.let { savePlaylists(it) }
        }
        safe {
            decodeFlutterStringList(legacy, "flutter.taste_seed_artists_v3")
                .mapNotNull { runCatching { TasteArtistSeed.fromJson(JSONObject(it)) }.getOrNull() }
                .takeIf { it.isNotEmpty() }
                ?.let { saveTasteArtists(it) }
        }
        safe {
            decodeFlutterStringList(legacy, "flutter.taste_seed_songs_v3")
                .mapNotNull { runCatching { Song.fromJson(JSONObject(it)) }.getOrNull() }
                .takeIf { it.isNotEmpty() }
                ?.let { saveTasteSongs(it) }
        }
        safe {
            val hist = decodeFlutterStringList(legacy, "flutter.zunify_search_history_v1")
                .ifEmpty { decodeFlutterStringList(legacy, "flutter.search_history") }
            if (hist.isNotEmpty()) saveSearchHistory(hist)
        }
        safe {
            legacy.getString("flutter.zunify_resume_playback_v3", null)?.let { raw ->
                val obj = JSONObject(raw)
                val song = obj.optJSONObject("song")?.let(Song::fromJson) ?: return@let
                val pos = obj.optLong("positionMs", 0L)
                val ctx = obj.optString("contextName", "").ifBlank { null }
                val qArr = obj.optJSONArray("queue")
                val q = ArrayList<Song>()
                if (qArr != null) {
                    for (i in 0 until qArr.length()) {
                        qArr.optJSONObject(i)?.let(Song::fromJson)?.let { q.add(it) }
                    }
                }
                saveResumeState(song, pos, q, ctx)
            }
        }
    }

    private fun decodeFlutterStringList(sp: SharedPreferences, key: String): List<String> {
        val raw = sp.getString(key, null) ?: return emptyList()
        val jsonPrefix = "VGhpcyBpcyB0aGUgcHJlZml4IGZvciBhIGxpc3Qu!"
        val legacyPrefix = "VGhpcyBpcyB0aGUgcHJlZml4IGZvciBhIGxpc3Qu"
        return when {
            raw.startsWith(jsonPrefix) -> runCatching {
                val arr = JSONArray(raw.removePrefix(jsonPrefix))
                (0 until arr.length()).mapNotNull { arr.optString(it) }
            }.getOrDefault(emptyList())

            raw.startsWith(legacyPrefix) -> runCatching {
                val bytes = Base64.decode(raw.removePrefix(legacyPrefix), Base64.DEFAULT)
                ObjectInputStream(ByteArrayInputStream(bytes)).use { ois ->
                    val obj = ois.readObject()
                    if (obj is List<*>) obj.mapNotNull { it?.toString() } else emptyList()
                }
            }.getOrDefault(emptyList())

            else -> emptyList()
        }
    }
}
