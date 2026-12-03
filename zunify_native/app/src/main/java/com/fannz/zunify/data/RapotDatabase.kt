package com.fannz.zunify.data

import android.content.ContentValues
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import com.fannz.zunify.model.RapotArtistStat
import com.fannz.zunify.model.Song
import com.fannz.zunify.model.WeeklyRapot
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/**
 * 100% Schema-Compatible SQLite database matching Flutter v2.0.2/v3.0.0 `zunify_rapot_stats.db`!
 * Columns: videoId, title, artist, thumbnailUrl, highResArtUrl, durationListenedSec, playedAtMs, hourOfDay, weekday.
 * Also seamlessly migrates any alpha snake_case `listening_logs` table via PRAGMA table_info on upgrade/open.
 */
class RapotDatabase(context: Context) : SQLiteOpenHelper(
    context.applicationContext,
    "zunify_rapot_stats.db",
    null,
    2
) {
    override fun onCreate(db: SQLiteDatabase) {
        createCanonicalTable(db)
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {
        ensureCanonicalSchema(db)
    }

    override fun onOpen(db: SQLiteDatabase) {
        super.onOpen(db)
        if (!db.isReadOnly) {
            runCatching { ensureCanonicalSchema(db) }
        }
    }

    private fun createCanonicalTable(db: SQLiteDatabase) {
        db.execSQL(
            """
            CREATE TABLE IF NOT EXISTS listening_logs (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                videoId TEXT NOT NULL,
                title TEXT NOT NULL,
                artist TEXT NOT NULL,
                thumbnailUrl TEXT,
                highResArtUrl TEXT NOT NULL DEFAULT '',
                durationListenedSec INTEGER NOT NULL,
                playedAtMs INTEGER NOT NULL,
                hourOfDay INTEGER NOT NULL DEFAULT 12,
                weekday INTEGER NOT NULL DEFAULT 1
            )
            """.trimIndent()
        )
        db.execSQL("CREATE INDEX IF NOT EXISTS idx_playedAtMs ON listening_logs(playedAtMs)")
    }

    private fun ensureCanonicalSchema(db: SQLiteDatabase) {
        val cols = HashSet<String>()
        db.rawQuery("PRAGMA table_info(listening_logs)", null).use { c ->
            while (c.moveToNext()) cols.add(c.getString(1))
        }
        if (cols.isEmpty()) {
            createCanonicalTable(db)
            return
        }
        // Migrate legacy alpha snake_case table -> Flutter camelCase canonical table
        if ("video_id" in cols && "videoId" !in cols) {
            db.beginTransaction()
            try {
                db.execSQL("ALTER TABLE listening_logs RENAME TO listening_logs_old")
                createCanonicalTable(db)
                db.rawQuery(
                    "SELECT video_id, title, artist, thumbnail_url, listened_seconds, timestamp_ms FROM listening_logs_old",
                    null
                ).use { c ->
                    val cal = Calendar.getInstance()
                    while (c.moveToNext()) {
                        val ts = c.getLong(5)
                        cal.timeInMillis = ts
                        val hour = cal.get(Calendar.HOUR_OF_DAY)
                        // Dart/ISO weekday: 1=Mon .. 7=Sun
                        val dow = cal.get(Calendar.DAY_OF_WEEK)
                        val weekday = if (dow == Calendar.SUNDAY) 7 else dow - 1
                        val vid = c.getString(0) ?: continue
                        val thumb = c.getString(3).orEmpty()
                        val cv = ContentValues().apply {
                            put("videoId", vid)
                            put("title", c.getString(1) ?: "Unknown")
                            put("artist", c.getString(2) ?: "Unknown Artist")
                            put("thumbnailUrl", thumb)
                            put("highResArtUrl", thumb)
                            put("durationListenedSec", c.getInt(4).coerceAtLeast(0))
                            put("playedAtMs", ts)
                            put("hourOfDay", hour)
                            put("weekday", weekday)
                        }
                        db.insert("listening_logs", null, cv)
                    }
                }
                db.execSQL("DROP TABLE IF EXISTS listening_logs_old")
                db.setTransactionSuccessful()
            } finally {
                db.endTransaction()
            }
        } else {
            // Ensure optional Flutter columns exist if migrating from older Flutter build
            if ("highResArtUrl" !in cols) {
                db.execSQL("ALTER TABLE listening_logs ADD COLUMN highResArtUrl TEXT NOT NULL DEFAULT ''")
            }
            if ("hourOfDay" !in cols) {
                db.execSQL("ALTER TABLE listening_logs ADD COLUMN hourOfDay INTEGER NOT NULL DEFAULT 12")
            }
            if ("weekday" !in cols) {
                db.execSQL("ALTER TABLE listening_logs ADD COLUMN weekday INTEGER NOT NULL DEFAULT 1")
            }
            db.execSQL("CREATE INDEX IF NOT EXISTS idx_playedAtMs ON listening_logs(playedAtMs)")
        }
    }

    suspend fun logListen(song: Song, listenedSeconds: Int) = withContext(Dispatchers.IO) {
        if (listenedSeconds < 12) return@withContext
        runCatching {
            val now = System.currentTimeMillis()
            val cal = Calendar.getInstance().apply { timeInMillis = now }
            val hour = cal.get(Calendar.HOUR_OF_DAY)
            val dow = cal.get(Calendar.DAY_OF_WEEK)
            val weekday = if (dow == Calendar.SUNDAY) 7 else dow - 1 // 1=Mon .. 7=Sun
            val cv = ContentValues().apply {
                put("videoId", song.videoId)
                put("title", song.title)
                put("artist", song.artist)
                put("thumbnailUrl", song.thumbnailUrl)
                put("highResArtUrl", song.highResArtUrl)
                put("durationListenedSec", listenedSeconds)
                put("playedAtMs", now)
                put("hourOfDay", hour)
                put("weekday", weekday)
            }
            writableDatabase.insert("listening_logs", null, cv)
        }
    }

    suspend fun getTopArtists(daysBack: Int = 30, limit: Int = 8): List<String> =
        withContext(Dispatchers.IO) {
            val since = System.currentTimeMillis() - daysBack * 24L * 3600_000L
            val out = ArrayList<String>()
            runCatching {
                readableDatabase.rawQuery(
                    """
                    SELECT artist, SUM(durationListenedSec) AS total
                    FROM listening_logs
                    WHERE playedAtMs >= ?
                    GROUP BY artist
                    ORDER BY total DESC
                    LIMIT ?
                    """.trimIndent(),
                    arrayOf(since.toString(), limit.toString())
                ).use { c ->
                    while (c.moveToNext()) {
                        val a = c.getString(0)?.trim().orEmpty()
                        if (a.isNotEmpty() && !a.equals("Unknown Artist", true)) out.add(a)
                    }
                }
            }
            out
        }

    suspend fun buildWeeklyRapot(): WeeklyRapot = withContext(Dispatchers.IO) {
        val nowMs = System.currentTimeMillis()
        val since = nowMs - 7L * 24L * 3600_000L
        var totalSec = 0
        var totalPlays = 0
        val songCounts = LinkedHashMap<String, Pair<Song, Int>>()
        val artistPlays = LinkedHashMap<String, Int>()
        val artistSec = LinkedHashMap<String, Int>()
        val artistThumb = LinkedHashMap<String, String>()
        val hourBuckets = IntArray(4) // 0=Pagi, 1=Siang, 2=Sore, 3=Malam
        val weekdaySec = IntArray(7) // 0=Sen .. 6=Min

        runCatching {
            readableDatabase.rawQuery(
                """
                SELECT videoId, title, artist, thumbnailUrl, highResArtUrl, durationListenedSec, playedAtMs, hourOfDay, weekday
                FROM listening_logs
                WHERE playedAtMs >= ?
                ORDER BY playedAtMs DESC
                """.trimIndent(),
                arrayOf(since.toString())
            ).use { c ->
                val cal = Calendar.getInstance()
                while (c.moveToNext()) {
                    val vid = c.getString(0) ?: continue
                    val title = c.getString(1) ?: "Unknown"
                    val artist = c.getString(2) ?: "Unknown Artist"
                    val thumb = c.getString(3).orEmpty().ifBlank { c.getString(4).orEmpty() }
                    val sec = c.getInt(5).coerceAtLeast(0)
                    val ts = c.getLong(6)

                    totalSec += sec
                    totalPlays++
                    val prev = songCounts[vid]
                    val song = prev?.first ?: Song(
                        videoId = vid,
                        title = title,
                        artist = artist,
                        thumbnailUrl = thumb
                    )
                    songCounts[vid] = song to ((prev?.second ?: 0) + 1)
                    artistPlays[artist] = (artistPlays[artist] ?: 0) + 1
                    artistSec[artist] = (artistSec[artist] ?: 0) + sec
                    if (thumb.isNotBlank() && artistThumb[artist].isNullOrBlank()) {
                        artistThumb[artist] = thumb
                    }

                    cal.timeInMillis = ts
                    val h = cal.get(Calendar.HOUR_OF_DAY)
                    val bucket = when (h) {
                        in 5..10 -> 0
                        in 11..14 -> 1
                        in 15..18 -> 2
                        else -> 3
                    }
                    hourBuckets[bucket]++

                    val dow = cal.get(Calendar.DAY_OF_WEEK)
                    val wdIdx = if (dow == Calendar.SUNDAY) 6 else (dow - Calendar.MONDAY).coerceIn(0, 6)
                    weekdaySec[wdIdx] += sec
                }
            }
        }

        val totalMin = (totalSec / 60).coerceAtLeast(0)
        val topSongs = songCounts.values.sortedByDescending { it.second }.take(5)
        val topArtists = artistPlays.entries.sortedByDescending { it.value }
            .take(5)
            .map { it.key to it.value }
        val topArtistStats = artistPlays.entries.sortedByDescending { it.value }
            .take(6)
            .map { (name, plays) ->
                RapotArtistStat(
                    name = name,
                    playCount = plays,
                    totalMinutes = ((artistSec[name] ?: 0) / 60).coerceAtLeast(1),
                    thumbnailUrl = artistThumb[name].orEmpty()
                )
            }
        val minutesPerWeekday = weekdaySec.map { (it / 60).coerceAtLeast(0) }

        val peakIdx = hourBuckets.indices.maxByOrNull { hourBuckets[it] } ?: 3
        val peakLabel = when (peakIdx) {
            0 -> "Pagi Produktif (05:00 – 11:00)"
            1 -> "Siang Santai (11:00 – 15:00)"
            2 -> "Sore Senja (15:00 – 19:00)"
            else -> "Begadang Syahdu (19:00 – 05:00)"
        }
        val (vibeTitle, vibeSummary) = when {
            totalPlays == 0 -> "Siap Mengukir Vibe Minggu Ini" to
                "Putar beberapa lagu favoritmu minggu ini untuk membuka statistik lengkap!"
            peakIdx == 3 && totalMin >= 60 -> "Penjelajah Malam" to
                "Kamu paling sering tenggelam dalam musik saat suasana malam mulai tenang."
            totalMin >= 240 -> "Audiophile Sejati" to
                "Musik sudah jadi soundtrack utama hampir sepanjang harimu minggu ini!"
            else -> "Penikmat Ritme Harian" to
                "Pilihan lagumu seimbang dan selalu pas menemani rutinitas harian."
        }

        val fmt = SimpleDateFormat("d MMM", Locale("id", "ID"))
        val weekLabel = "${fmt.format(Date(since))} – ${fmt.format(Date(nowMs))}"

        WeeklyRapot(
            totalMinutes = totalMin,
            totalPlays = totalPlays,
            uniqueSongs = songCounts.size,
            uniqueArtists = artistPlays.size,
            topSongs = topSongs,
            topArtists = topArtists,
            topArtistStats = topArtistStats,
            minutesPerWeekday = minutesPerWeekday,
            weekLabel = weekLabel,
            peakHourLabel = peakLabel,
            vibeTitle = vibeTitle,
            vibeSummary = vibeSummary
        )
    }
}
