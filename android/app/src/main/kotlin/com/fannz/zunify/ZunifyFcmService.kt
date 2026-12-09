package com.fannz.zunify

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.job.JobScheduler
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.google.firebase.messaging.FirebaseMessaging
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import java.io.File
import java.net.HttpURLConnection
import java.net.URL

object ZunifyFcmHelper {
    const val CHANNEL_ID = "zunify_fcm_sound_v1"
    const val TOPIC_ALL = "zunify_all"
    private const val CHANNEL_NAME = "Notifikasi Zunify"

    fun isAdminPackage(context: Context): Boolean {
        return context.packageName.endsWith(".admin")
    }

    /**
     * Cleans up legacy polling artifacts (jobs, alarms, state files) from previous builds,
     * ensures high-importance sound notification channel exists, and subscribes the device
     * anonymously to the FCM topic (NO Google login required by any user).
     */
    fun initAndSubscribe(context: Context) {
        val appCtx = context.applicationContext
        cleanupLegacyPollingArtifacts(appCtx)
        if (isAdminPackage(appCtx)) return
        ensureSoundChannel(appCtx)
        try {
            FirebaseMessaging.getInstance().subscribeToTopic(TOPIC_ALL)
        } catch (_: Exception) {}
    }

    private fun cleanupLegacyPollingArtifacts(context: Context) {
        try {
            val js = context.getSystemService(Context.JOB_SCHEDULER_SERVICE) as? JobScheduler
            js?.cancel(9410)
            js?.cancel(9412)
        } catch (_: Exception) {}
        try {
            val am = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
            val intent = Intent("com.fannz.zunify.ACTION_POLL_NOTIF").apply {
                setPackage(context.packageName)
            }
            val flags = PendingIntent.FLAG_NO_CREATE or
                (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0)
            val pi = PendingIntent.getBroadcast(context, 9411, intent, flags)
            if (pi != null) {
                am?.cancel(pi)
                pi.cancel()
            }
        } catch (_: Exception) {}
        try {
            File(context.filesDir, "zunify_notif_state.json").delete()
            File(context.filesDir, "zunify_notif.lock").delete()
        } catch (_: Exception) {}
    }

    fun ensureSoundChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                    ?: return
                val soundUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                val audioAttrs = AudioAttributes.Builder()
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                    .build()
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    CHANNEL_NAME,
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Notifikasi resmi Zunify"
                    setSound(soundUri, audioAttrs)
                    enableVibration(true)
                    vibrationPattern = longArrayOf(0, 240, 120, 240)
                    enableLights(true)
                }
                nm.createNotificationChannel(channel)
            } catch (_: Exception) {}
        }
    }

    private fun downloadScaledBitmap(imageUrl: String): Bitmap? {
        if (imageUrl.isBlank()) return null
        var conn: HttpURLConnection? = null
        return try {
            conn = (URL(imageUrl).openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                connectTimeout = 8000
                readTimeout = 8000
                instanceFollowRedirects = true
                setRequestProperty("User-Agent", "Zunify-FCM")
            }
            if (conn.responseCode != HttpURLConnection.HTTP_OK) return null
            val bytes = conn.inputStream.use { it.readBytes() }
            if (bytes.isEmpty()) return null
            val decoded = BitmapFactory.decodeByteArray(bytes, 0, bytes.size) ?: return null
            val maxDim = 1024
            if (decoded.width > maxDim || decoded.height > maxDim) {
                val ratio = maxDim.toFloat() / maxOf(decoded.width, decoded.height).toFloat()
                val nw = (decoded.width * ratio).toInt().coerceAtLeast(1)
                val nh = (decoded.height * ratio).toInt().coerceAtLeast(1)
                val scaled = Bitmap.createScaledBitmap(decoded, nw, nh, true)
                if (scaled != decoded) decoded.recycle()
                scaled
            } else {
                decoded
            }
        } catch (_: Exception) {
            null
        } finally {
            try {
                conn?.disconnect()
            } catch (_: Exception) {}
        }
    }

    fun postSystemNotification(
        context: Context,
        title: String,
        body: String,
        imageUrl: String = ""
    ) {
        ensureSoundChannel(context)
        val bmp = if (imageUrl.isNotBlank()) downloadScaledBitmap(imageUrl) else null
        val notifId = ((System.currentTimeMillis() and 0x7FFFFFFF).toInt()).coerceAtLeast(1001)

        val launchIntent = Intent(context, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or
            (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0)
        val contentIntent = PendingIntent.getActivity(context, notifId, launchIntent, piFlags)
        val soundUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)

        val builder = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_zunify)
            .setContentTitle(title)
            .setContentText(body)
            .setSound(soundUri)
            .setDefaults(NotificationCompat.DEFAULT_ALL)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_MESSAGE)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setContentIntent(contentIntent)

        if (bmp != null) {
            builder.setLargeIcon(bmp)
            builder.setStyle(
                NotificationCompat.BigPictureStyle()
                    .bigPicture(bmp)
                    .bigLargeIcon(null as Bitmap?)
                    .setBigContentTitle(title)
                    .setSummaryText(body)
            )
        } else {
            builder.setStyle(
                NotificationCompat.BigTextStyle()
                    .bigText(body)
                    .setBigContentTitle(title)
            )
        }

        try {
            NotificationManagerCompat.from(context).notify(notifId, builder.build())
        } catch (_: SecurityException) {
        } catch (_: Exception) {}
    }
}

/**
 * Official Firebase Cloud Messaging Service for Zunify.
 * - When app is swiped closed/killed: Android OS & Google Play Services automatically show the notification.
 * - When app is open in foreground: shows ONLY in the OS status bar with sound (never popup in app UI).
 */
class ZunifyFcmService : FirebaseMessagingService() {
    override fun onNewToken(token: String) {
        super.onNewToken(token)
        if (!ZunifyFcmHelper.isAdminPackage(this)) {
            try {
                FirebaseMessaging.getInstance().subscribeToTopic(ZunifyFcmHelper.TOPIC_ALL)
            } catch (_: Exception) {}
        }
    }

    override fun onMessageReceived(message: RemoteMessage) {
        super.onMessageReceived(message)
        if (ZunifyFcmHelper.isAdminPackage(this)) return

        val notif = message.notification
        val title = (notif?.title ?: message.data["title"] ?: "Zunify").trim()
        val body = (notif?.body ?: message.data["body"] ?: "").trim()
        val imgUrl = (notif?.imageUrl?.toString() ?: message.data["image"] ?: "").trim()

        if (body.isEmpty()) return
        ZunifyFcmHelper.postSystemNotification(
            context = applicationContext,
            title = if (title.isEmpty()) "Zunify" else title,
            body = body,
            imageUrl = imgUrl
        )
    }
}

/**
 * Security-Hardened FCM Broadcaster Stub for Public Client APK.
 * Broadcasts are sent server-side via GitHub Actions Secrets (`FCM_SERVICE_ACCOUNT_JSON`);
 * private service-account credentials are NEVER embedded inside public APK source code.
 */
object ZunifyFcmSender {
    fun sendBroadcast(title: String, body: String, imageUrl: String = ""): Boolean {
        return false
    }
}
