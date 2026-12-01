package com.fannz.zunifyg

import android.app.Application
import android.content.ComponentCallbacks2
import com.fannz.zunifyg.data.ImageLoader
import com.fannz.zunifyg.player.MusicEngine

class ZunifyGApp : Application() {

    override fun onCreate() {
        super.onCreate()
        MusicEngine.init(this)
    }

    @Suppress("DEPRECATION")
    override fun onTrimMemory(level: Int) {
        super.onTrimMemory(level)
        if (level >= ComponentCallbacks2.TRIM_MEMORY_UI_HIDDEN) {
            ImageLoader.clearMemory()
            MusicEngine.onAppBackgrounded()
        }
    }

    override fun onLowMemory() {
        super.onLowMemory()
        ImageLoader.clearMemory()
        MusicEngine.onAppBackgrounded()
    }
}
