package com.fannz.zunify.data

import android.content.ContentValues
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import com.fannz.zunify.model.Song
import com.fannz.zunify.model.WeeklyRapot
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.util.Calendar

/**
 * Direct SQLite store compatible with legacy `zunify_rapot_stats.db` from v2.0.2,
 * powering Weekly Rapot insights and personalized listening-history weighting.
 */
class RapotDatabase(context: Context) : SQLiteOpenHelper(
    context.applicationContext,
    "zunify_rapot_stats.db",
    null,
    1
) {
    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL(
            """
            CREATE TABLE IF NOT EXISTS listening_logs (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                video_id TEXT NOT NULL,
                title TEXT NOT NULL,
                artist TEXT NOT NULL,
                thumbnail_url TEXT,
                listened_seconds INTEGER NOT NULL,
                timestamp_ms INTEGER NOT NULL
            )
            """.trimIndent()
        )
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {
        onCreate(db)
    }

    suspend fun logListen(song: Song, listenedSeconds: Int) = withContext(Dispatchers.IO) {
        if (listenedSeconds < 12) return@withContext
        runCatching {
            val cv = ContentValues().apply {
                put("video_id", song.videoId)
                put("title", song.title)
                put("artist", song.artist)
                put("thumbnail_url", song.thumbnailUrl)
                put("listened_seconds", listenedSeconds)
                put("timestamp_ms", System.currentTimeMillis())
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
                    SELECT artist, SUM(listened_seconds) AS total
                    FROM listening_logs
                    WHERE timestamp_ms >= ?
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
        val since = System.currentTimeMillis() - 7L * 24L * 3600_000L
        var totalSec = 0
        var totalPlays = 0
        val songCounts = LinkedHashMap<String, Pair<Song, Int>>()
        val artistCounts = LinkedHashMap<String, Int>()
        val hourBuckets = IntArray(4) // 0=Pagi, 1=Siang, 2=Sore, 3=Malam

        runCatching {
            readableDatabase.rawQuery(
                """
                SELECT video_id, title, artist, thumbnail_url, listened_seconds, timestamp_ms
                FROM listening_logs
                WHERE timestamp_ms >= ?
                ORDER BY timestamp_ms DESC
                """.trimIndent(),
                arrayOf(since.toString())
            ).use { c ->
                val cal = Calendar.getInstance()
                while (c.moveToNext()) {
                    val vid = c.getString(0) ?: continue
                    val title = c.getString(1) ?: "Unknown"
                    val artist = c.getString(2) ?: "Unknown Artist"
                    val thumb = c.getString(3) ?: ""
                    val sec = c.getInt(4).coerceAtLeast(0)
                    val ts = c.getLong(5)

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
                    artistCounts[artist] = (artistCounts[artist] ?: 0) + 1

                    cal.timeInMillis = ts
                    val h = cal.get(Calendar.HOUR_OF_DAY)
                    val bucket = when (h) {
                        in 5..10 -> 0
                        in 11..14 -> 1
                        in 15..18 -> 2
                        else -> 3
                    }
                    hourBuckets[bucket]++
                }
            }
        }

        val totalMin = (totalSec / 60).coerceAtLeast(0)
        val topSongs = songCounts.values.sortedByDescending { it.second }.take(5)
        val topArtists = artistCounts.entries.sortedByDescending { it.value }
            .take(5)
            .map { it.key to it.value }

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

        WeeklyRapot(
            totalMinutes = totalMin,
            totalPlays = totalPlays,
            topSongs = topSongs,
            topArtists = topArtists,
            peakHourLabel = peakLabel,
            vibeTitle = vibeTitle,
            vibeSummary = vibeSummary
        )
    }
}
