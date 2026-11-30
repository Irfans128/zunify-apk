package com.fannz.zunify

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.Rect
import android.graphics.RectF
import android.os.Build
import android.view.KeyEvent
import android.widget.RemoteViews
import java.io.File
import java.net.HttpURLConnection
import java.net.URL

/**
 * Zunify 3-Theme Home Screen Music Widget (Liquid Glass, Neo-Brutalism, Classic iPod).
 * Updates live whenever the active track, playback state, or app theme changes,
 * and dispatches standard MediaButton intents directly into AudioService even in background.
 */
class ZunifyMusicWidgetProvider : AppWidgetProvider() {

    companion object {
        private const val PREFS_NAME = "zunify_widget_prefs"
        private const val ACTION_PLAY_PAUSE = "com.fannz.zunify.widget.PLAY_PAUSE"
        private const val ACTION_PREV = "com.fannz.zunify.widget.PREV"
        private const val ACTION_NEXT = "com.fannz.zunify.widget.NEXT"

        @Volatile
        private var cachedArtUrl: String = ""
        @Volatile
        private var cachedArtBitmap: Bitmap? = null

        fun updateFromFlutter(
            context: Context,
            title: String,
            artist: String,
            artUrl: String,
            isPlaying: Boolean,
            themeStyle: String,
            accentColor: Int
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit()
                .putString("title", title)
                .putString("artist", artist)
                .putString("artUrl", artUrl)
                .putBoolean("isPlaying", isPlaying)
                .putString("themeStyle", themeStyle)
                .putInt("accentColor", accentColor)
                .apply()

            refreshAllWidgets(context)
        }

        fun refreshAllWidgets(context: Context) {
            val appWidgetManager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, ZunifyMusicWidgetProvider::class.java)
            val ids = appWidgetManager.getAppWidgetIds(component)
            if (ids.isEmpty()) return

            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val title = prefs.getString("title", "")?.ifBlank { "Belum ada lagu diputar" }
                ?: "Belum ada lagu diputar"
            val artist = prefs.getString("artist", "")?.ifBlank { "Ketuk untuk buka Zunify" }
                ?: "Ketuk untuk buka Zunify"
            val artUrl = prefs.getString("artUrl", "") ?: ""
            val isPlaying = prefs.getBoolean("isPlaying", false)
            val themeStyle = prefs.getString("themeStyle", "liquid") ?: "liquid"
            val accentColor = prefs.getInt("accentColor", Color.parseColor("#38BDF8"))

            val cacheKey = "$themeStyle|$artUrl"
            val needsArtLoad = artUrl.isNotBlank() && (cacheKey != cachedArtUrl || cachedArtBitmap == null)

            // Push immediate layout update first (instant play/pause & theme feedback)
            pushRemoteViews(
                context = context,
                appWidgetManager = appWidgetManager,
                ids = ids,
                title = title,
                artist = artist,
                isPlaying = isPlaying,
                themeStyle = themeStyle,
                accentColor = accentColor,
                artBitmap = if (cacheKey == cachedArtUrl) cachedArtBitmap else null
            )

            // Fetch rounded cover bitmap asynchronously when track or theme changes
            if (needsArtLoad) {
                val appCtx = context.applicationContext
                Thread {
                    val bmp = loadRoundedCoverBitmap(artUrl, themeStyle)
                    if (bmp != null) {
                        cachedArtUrl = cacheKey
                        cachedArtBitmap = bmp
                        val mgr = AppWidgetManager.getInstance(appCtx)
                        val liveIds = mgr.getAppWidgetIds(
                            ComponentName(appCtx, ZunifyMusicWidgetProvider::class.java)
                        )
                        if (liveIds.isNotEmpty()) {
                            pushRemoteViews(
                                context = appCtx,
                                appWidgetManager = mgr,
                                ids = liveIds,
                                title = title,
                                artist = artist,
                                isPlaying = isPlaying,
                                themeStyle = themeStyle,
                                accentColor = accentColor,
                                artBitmap = bmp
                            )
                        }
                    }
                }.start()
            }
        }

        private fun pushRemoteViews(
            context: Context,
            appWidgetManager: AppWidgetManager,
            ids: IntArray,
            title: String,
            artist: String,
            isPlaying: Boolean,
            themeStyle: String,
            accentColor: Int,
            artBitmap: Bitmap?
        ) {
            val isBrutal = themeStyle == "brutal"
            val isIpod = themeStyle == "ipod"

            val bgRes = when {
                isBrutal -> R.drawable.widget_bg_brutal
                isIpod -> R.drawable.widget_bg_ipod
                else -> R.drawable.widget_bg_liquid
            }
            val playBgRes = when {
                isBrutal -> R.drawable.widget_play_brutal
                isIpod -> R.drawable.widget_play_ipod
                else -> R.drawable.widget_play_liquid
            }
            val badgeText = when {
                isBrutal -> "ZUNIFY • NEO-BRUTALISM"
                isIpod -> "ZUNIFY • CLASSIC iPOD"
                else -> "ZUNIFY • LIQUID GLASS"
            }

            val badgeColor = when {
                isBrutal -> Color.parseColor("#9A5B00")
                isIpod -> Color.parseColor("#2563EB")
                else -> accentColor
            }
            val titleColor = if (isBrutal || isIpod) Color.parseColor("#0F172A") else Color.WHITE
            val artistColor = when {
                isBrutal -> Color.parseColor("#575046")
                isIpod -> Color.parseColor("#475569")
                else -> Color.parseColor("#B3FFFFFF")
            }
            val navIconColor = if (isBrutal || isIpod) Color.parseColor("#1E293B") else Color.WHITE
            val playIconColor = when {
                isIpod -> Color.WHITE
                else -> Color.parseColor("#111111")
            }

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            val pendingFlags = PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
            val openAppPending = PendingIntent.getActivity(context, 300, launchIntent, pendingFlags)

            val prevPending = buildActionPendingIntent(context, ACTION_PREV, 301, pendingFlags)
            val playPending = buildActionPendingIntent(context, ACTION_PLAY_PAUSE, 302, pendingFlags)
            val nextPending = buildActionPendingIntent(context, ACTION_NEXT, 303, pendingFlags)

            for (appWidgetId in ids) {
                val views = RemoteViews(context.packageName, R.layout.zunify_music_widget)
                views.setInt(R.id.widget_root, "setBackgroundResource", bgRes)
                views.setInt(R.id.widget_btn_play, "setBackgroundResource", playBgRes)

                views.setTextViewText(R.id.widget_badge, badgeText)
                views.setTextColor(R.id.widget_badge, badgeColor)
                views.setTextViewText(R.id.widget_title, title)
                views.setTextColor(R.id.widget_title, titleColor)
                views.setTextViewText(R.id.widget_artist, artist)
                views.setTextColor(R.id.widget_artist, artistColor)

                views.setImageViewResource(
                    R.id.widget_btn_play,
                    if (isPlaying) R.drawable.ic_widget_pause else R.drawable.ic_widget_play
                )
                views.setInt(R.id.widget_btn_prev, "setColorFilter", navIconColor)
                views.setInt(R.id.widget_btn_next, "setColorFilter", navIconColor)
                views.setInt(R.id.widget_btn_play, "setColorFilter", playIconColor)

                if (artBitmap != null && !artBitmap.isRecycled) {
                    views.setImageViewBitmap(R.id.widget_cover, artBitmap)
                } else {
                    views.setImageViewResource(R.id.widget_cover, R.mipmap.launcher_icon)
                }

                views.setOnClickPendingIntent(R.id.widget_cover, openAppPending)
                views.setOnClickPendingIntent(R.id.widget_info_area, openAppPending)
                views.setOnClickPendingIntent(R.id.widget_btn_prev, prevPending)
                views.setOnClickPendingIntent(R.id.widget_btn_play, playPending)
                views.setOnClickPendingIntent(R.id.widget_btn_next, nextPending)

                appWidgetManager.updateAppWidget(appWidgetId, views)
            }
        }

        private fun buildActionPendingIntent(
            context: Context,
            action: String,
            requestCode: Int,
            flags: Int
        ): PendingIntent {
            val intent = Intent(context, ZunifyMusicWidgetProvider::class.java).apply {
                this.action = action
            }
            return PendingIntent.getBroadcast(context, requestCode, intent, flags)
        }

        private fun loadRoundedCoverBitmap(artUrl: String, themeStyle: String): Bitmap? {
            var conn: HttpURLConnection? = null
            var raw: Bitmap? = null
            return try {
                raw = if (artUrl.startsWith("file://") || artUrl.startsWith("/")) {
                    val path = artUrl.removePrefix("file://")
                    if (File(path).exists()) BitmapFactory.decodeFile(path) else null
                } else {
                    conn = (URL(artUrl).openConnection() as HttpURLConnection).apply {
                        connectTimeout = 5000
                        readTimeout = 6000
                        doInput = true
                        setRequestProperty("User-Agent", "Zunify/3.0")
                    }
                    if (conn.responseCode in 200..299) {
                        conn.inputStream.use { BitmapFactory.decodeStream(it) }
                    } else {
                        null
                    }
                }
                if (raw == null) return null

                val size = 192
                val scaled = Bitmap.createScaledBitmap(raw, size, size, true)
                val out = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
                val canvas = Canvas(out)
                val paint = Paint(Paint.ANTI_ALIAS_FLAG)
                val radius = if (themeStyle == "brutal") 22f else 32f
                val rect = Rect(0, 0, size, size)
                val rectF = RectF(rect)
                canvas.drawRoundRect(rectF, radius, radius, paint)
                paint.xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_IN)
                canvas.drawBitmap(scaled, rect, rect, paint)

                if (themeStyle == "brutal") {
                    val stroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                        style = Paint.Style.STROKE
                        strokeWidth = 6f
                        color = Color.parseColor("#111111")
                    }
                    canvas.drawRoundRect(RectF(3f, 3f, size - 3f, size - 3f), radius, radius, stroke)
                }

                if (scaled !== raw) scaled.recycle()
                raw.recycle()
                out
            } catch (_: Exception) {
                try {
                    raw?.recycle()
                } catch (_: Exception) {}
                null
            } finally {
                try {
                    conn?.disconnect()
                } catch (_: Exception) {}
            }
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        refreshAllWidgets(context)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        val keyCode = when (intent.action) {
            ACTION_PLAY_PAUSE -> KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE
            ACTION_PREV -> KeyEvent.KEYCODE_MEDIA_PREVIOUS
            ACTION_NEXT -> KeyEvent.KEYCODE_MEDIA_NEXT
            else -> null
        } ?: return

        try {
            val mediaBtnIntent = Intent(Intent.ACTION_MEDIA_BUTTON).apply {
                component = ComponentName(
                    context,
                    "com.ryanheise.audioservice.MediaButtonReceiver"
                )
                putExtra(
                    Intent.EXTRA_KEY_EVENT,
                    KeyEvent(KeyEvent.ACTION_DOWN, keyCode)
                )
            }
            context.sendBroadcast(mediaBtnIntent)
        } catch (_: Exception) {
            try {
                val launch = Intent(context, MainActivity::class.java).apply {
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
                }
                context.startActivity(launch)
            } catch (_: Exception) {}
        }
    }
}
