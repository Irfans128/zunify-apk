package com.fannz.zunify.system

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.fannz.zunify.R
import com.fannz.zunify.ui.MainActivity
import com.google.firebase.messaging.FirebaseMessaging
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import java.net.HttpURLConnection
import java.net.URL

object ZunifyFcmHelper {
    const val CHANNEL_ID = "zunify_fcm_sound_v1"
    const val TOPIC_ALL = "zunify_all"

    fun initAndSubscribe(context: Context) {
        val appCtx = context.applicationContext
        ensureChannel(appCtx)
        runCatching { FirebaseMessaging.getInstance().subscribeToTopic(TOPIC_ALL) }
    }

    fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            runCatching {
                val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager ?: return
                val soundUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                val attrs = AudioAttributes.Builder()
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                    .build()
                val ch = NotificationChannel(
                    CHANNEL_ID,
                    "Notifikasi Zunify",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Notifikasi resmi Zunify"
                    setSound(soundUri, attrs)
                    enableVibration(true)
                    vibrationPattern = longArrayOf(0, 240, 120, 240)
                    enableLights(true)
                }
                nm.createNotificationChannel(ch)
            }
        }
    }

    private fun downloadBitmap(url: String): Bitmap? {
        if (url.isBlank()) return null
        return runCatching {
            val conn = (URL(url).openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                connectTimeout = 8_000
                readTimeout = 8_000
                setRequestProperty("User-Agent", "Zunify-FCM")
            }
            try {
                if (conn.responseCode != 200) return null
                val bytes = conn.inputStream.use { it.readBytes() }
                BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
            } finally {
                conn.disconnect()
            }
        }.getOrNull()
    }

    fun postNotification(context: Context, title: String, body: String, imageUrl: String = "") {
        ensureChannel(context)
        val launchIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        val pi = PendingIntent.getActivity(context, 7001, launchIntent, piFlags)

        val bmp = downloadBitmap(imageUrl)
        val builder = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_zunify)
            .setContentTitle(title.ifBlank { "Zunify" })
            .setContentText(body)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(pi)

        if (bmp != null) {
            builder.setLargeIcon(bmp)
                .setStyle(
                    NotificationCompat.BigPictureStyle()
                        .bigPicture(bmp)
                        .bigLargeIcon(null as Bitmap?)
                        .setSummaryText(body)
                )
        } else {
            builder.setStyle(NotificationCompat.BigTextStyle().bigText(body))
        }

        runCatching {
            NotificationManagerCompat.from(context).notify((System.currentTimeMillis() % 100_000L).toInt(), builder.build())
        }
    }
}

class ZunifyFcmService : FirebaseMessagingService() {
    override fun onNewToken(token: String) {
        super.onNewToken(token)
        ZunifyFcmHelper.initAndSubscribe(applicationContext)
    }

    override fun onMessageReceived(message: RemoteMessage) {
        super.onMessageReceived(message)
        val title = message.notification?.title ?: message.data["title"] ?: "Zunify"
        val body = message.notification?.body ?: message.data["body"] ?: ""
        val imageUrl = message.notification?.imageUrl?.toString() ?: message.data["imageUrl"] ?: ""
        if (body.isNotBlank() || title.isNotBlank()) {
            ZunifyFcmHelper.postNotification(applicationContext, title, body, imageUrl)
        }
    }
}
