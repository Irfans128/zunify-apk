package com.fannz.zunifyg.data

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Handler
import android.os.Looper
import android.util.LruCache
import android.widget.ImageView
import com.fannz.zunifyg.R
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

/**
 * Zero-dependency 3 MB LruCache image loader for ultra-low RAM footprint.
 * Purges immediately when the user switches to a game (onTrimMemory / onStop).
 */
object ImageLoader {
    private const val MAX_CACHE_KB = 3 * 1024 // 3 MB strict RAM cap

    private val mainHandler = Handler(Looper.getMainLooper())
    private val executor = Executors.newFixedThreadPool(3)

    private val cache = object : LruCache<String, Bitmap>(MAX_CACHE_KB) {
        override fun sizeOf(key: String, value: Bitmap): Int = (value.byteCount / 1024).coerceAtLeast(1)
    }

    fun clearMemory() {
        cache.evictAll()
    }

    fun load(view: ImageView, url: String?, targetPx: Int = 128) {
        if (url.isNullOrEmpty()) {
            view.setTag(R.id.tag_image_url, null)
            view.setImageResource(R.drawable.ic_music_placeholder)
            return
        }

        view.setTag(R.id.tag_image_url, url)
        cache.get(url)?.let { cached ->
            if (!cached.isRecycled) {
                view.setImageBitmap(cached)
                return
            }
        }

        view.setImageResource(R.drawable.ic_music_placeholder)
        executor.execute {
            val bmp = fetchBitmap(url, targetPx) ?: return@execute
            cache.put(url, bmp)
            mainHandler.post {
                if (view.getTag(R.id.tag_image_url) == url && !bmp.isRecycled) {
                    view.setImageBitmap(bmp)
                }
            }
        }
    }

    private fun fetchBitmap(url: String, targetPx: Int): Bitmap? {
        var conn: HttpURLConnection? = null
        return try {
            conn = (URL(url).openConnection() as HttpURLConnection).apply {
                connectTimeout = 6_000
                readTimeout = 6_000
                instanceFollowRedirects = true
            }
            if (conn.responseCode != 200) return null
            val bytes = conn.inputStream.use { it.readBytes() }
            if (bytes.isEmpty()) return null

            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)

            var sample = 1
            val maxDim = maxOf(bounds.outWidth, bounds.outHeight)
            while (maxDim / (sample * 2) >= targetPx) {
                sample *= 2
            }

            val opts = BitmapFactory.Options().apply {
                inSampleSize = sample
                inPreferredConfig = Bitmap.Config.RGB_565 // Half RAM per pixel vs ARGB_8888!
            }
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size, opts)
        } catch (_: Exception) {
            null
        } finally {
            conn?.disconnect()
        }
    }
}
