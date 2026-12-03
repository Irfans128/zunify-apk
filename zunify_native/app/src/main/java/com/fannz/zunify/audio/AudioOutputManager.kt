package com.fannz.zunify.audio

import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioDeviceCallback
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.media.MediaRoute2Info
import android.media.MediaRouter2
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.mediarouter.app.SystemOutputSwitcherDialogController
import com.fannz.zunify.model.AudioOutputDevice
import com.fannz.zunify.model.AudioOutputState
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlin.math.roundToInt

/**
 * Live Native Android Audio Output Manager (TWS / Bluetooth / Wired / USB DAC / Phone Speaker).
 */
class AudioOutputManager(private val context: Context) {

    private val am = context.applicationContext.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
    private val mainHandler = Handler(Looper.getMainLooper())

    private val _state = MutableStateFlow(queryNow())
    val state: StateFlow<AudioOutputState> = _state.asStateFlow()

    private val deviceCallback = object : AudioDeviceCallback() {
        override fun onAudioDevicesAdded(addedDevices: Array<out AudioDeviceInfo>?) {
            refresh()
        }

        override fun onAudioDevicesRemoved(removedDevices: Array<out AudioDeviceInfo>?) {
            refresh()
        }
    }

    init {
        runCatching { am?.registerAudioDeviceCallback(deviceCallback, mainHandler) }
    }

    fun refresh(): AudioOutputState {
        val next = queryNow()
        _state.value = next
        return next
    }

    fun setMediaVolume(ratio: Float) {
        val manager = am ?: return
        runCatching {
            val max = manager.getStreamMaxVolume(AudioManager.STREAM_MUSIC).coerceAtLeast(1)
            val target = (ratio.coerceIn(0f, 1f) * max).roundToInt().coerceIn(0, max)
            manager.setStreamVolume(AudioManager.STREAM_MUSIC, target, 0)
        }
        refresh()
    }

    fun openOutputSwitcher(activityContext: Context): String {
        fun scheduleRefresh() {
            mainHandler.postDelayed({ refresh() }, 900L)
            mainHandler.postDelayed({ refresh() }, 2200L)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            runCatching {
                if (MediaRouter2.getInstance(activityContext).showSystemOutputSwitcher()) {
                    scheduleRefresh()
                    return "system"
                }
            }
        }
        runCatching {
            if (SystemOutputSwitcherDialogController.showDialog(activityContext)) {
                scheduleRefresh()
                return "system"
            }
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            runCatching {
                activityContext.startActivity(
                    Intent(Settings.Panel.ACTION_VOLUME).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                )
                scheduleRefresh()
                return "panel"
            }
        }
        return runCatching {
            activityContext.startActivity(
                Intent(Settings.ACTION_BLUETOOTH_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
            scheduleRefresh()
            "bluetooth"
        }.getOrDefault("failed")
    }

    fun openBluetoothSettings(activityContext: Context) {
        runCatching {
            activityContext.startActivity(
                Intent(Settings.ACTION_BLUETOOTH_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
        }
    }

    @Suppress("DEPRECATION")
    private fun queryNow(): AudioOutputState {
        val manager = am ?: return AudioOutputState()
        val maxVol = manager.getStreamMaxVolume(AudioManager.STREAM_MUSIC).coerceAtLeast(1)
        val curVol = manager.getStreamVolume(AudioManager.STREAM_MUSIC).coerceIn(0, maxVol)
        val volRatio = curVol.toFloat() / maxVol.toFloat()

        val activeIds = HashSet<Int>()
        var routerCat: String? = null
        var routerName: String? = null

        if (Build.VERSION.SDK_INT >= 33) {
            runCatching {
                val attrs = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build()
                manager.getAudioDevicesForAttributes(attrs).forEach { activeIds.add(it.id) }
            }
        }

        if (activeIds.isEmpty() && Build.VERSION.SDK_INT >= 30) {
            runCatching {
                val first = MediaRouter2.getInstance(context).systemController.selectedRoutes.firstOrNull()
                if (first != null) {
                    routerName = first.name?.toString()?.trim()
                    routerCat = when (first.type) {
                        MediaRoute2Info.TYPE_BLUETOOTH_A2DP, 26 -> "bluetooth"
                        MediaRoute2Info.TYPE_WIRED_HEADSET, MediaRoute2Info.TYPE_WIRED_HEADPHONES -> "wired"
                        MediaRoute2Info.TYPE_USB_DEVICE, MediaRoute2Info.TYPE_USB_HEADSET -> "usb"
                        else -> "speaker"
                    }
                }
            }
        }

        val sorted = manager.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
            .filter { isMediaOutput(it.type) }
            .sortedBy {
                when (categorize(it.type)) {
                    "bluetooth" -> 0
                    "usb" -> 1
                    "wired" -> 2
                    else -> 3
                }
            }

        val fallbackCat = when {
            sorted.any { categorize(it.type) == "usb" } -> "usb"
            sorted.any { categorize(it.type) == "wired" } -> "wired"
            manager.isBluetoothA2dpOn || sorted.any { categorize(it.type) == "bluetooth" } -> "bluetooth"
            else -> "speaker"
        }

        val seen = HashSet<String>()
        val list = ArrayList<AudioOutputDevice>()
        var activeId = -1
        var activeName = "Speaker Ponsel"
        var activeCat = "speaker"

        for (dev in sorted) {
            val cat = categorize(dev.type)
            val name = friendlyName(dev, cat)
            if (!seen.add("$cat:${name.lowercase()}")) continue
            val isAct = when {
                activeIds.isNotEmpty() -> activeIds.contains(dev.id)
                routerCat != null -> cat == routerCat
                else -> cat == fallbackCat && activeId == -1
            }
            if (isAct && activeId == -1) {
                activeId = dev.id
                activeName = if (!routerName.isNullOrBlank() && cat == "bluetooth" && name == "TWS / Bluetooth") {
                    routerName!!
                } else name
                activeCat = cat
            }
            val maxRate = runCatching { dev.sampleRates?.maxOrNull() ?: 48000 }.getOrDefault(48000)
            list.add(AudioOutputDevice(dev.id, name, cat, isAct, maxRate))
        }

        if (list.none { it.category == "speaker" }) {
            val spkAct = activeId == -1
            if (spkAct) {
                activeName = "Speaker Ponsel"
                activeCat = "speaker"
            }
            list.add(AudioOutputDevice(0, "Speaker Ponsel", "speaker", spkAct, 48000))
        }

        return AudioOutputState(
            devices = list,
            activeDeviceId = activeId,
            activeDeviceName = activeName,
            activeCategory = activeCat,
            volume = volRatio,
            currentVolume = curVol,
            maxVolume = maxVol
        )
    }

    private fun categorize(type: Int): String = when (type) {
        AudioDeviceInfo.TYPE_BUILTIN_SPEAKER -> "speaker"
        AudioDeviceInfo.TYPE_BLUETOOTH_A2DP, AudioDeviceInfo.TYPE_BLUETOOTH_SCO -> "bluetooth"
        AudioDeviceInfo.TYPE_WIRED_HEADSET, AudioDeviceInfo.TYPE_WIRED_HEADPHONES, AudioDeviceInfo.TYPE_AUX_LINE -> "wired"
        AudioDeviceInfo.TYPE_USB_DEVICE, AudioDeviceInfo.TYPE_USB_HEADSET, AudioDeviceInfo.TYPE_USB_ACCESSORY -> "usb"
        else -> if (Build.VERSION.SDK_INT >= 31 &&
            (type == AudioDeviceInfo.TYPE_BLE_HEADSET || type == AudioDeviceInfo.TYPE_BLE_SPEAKER)
        ) "bluetooth" else "other"
    }

    private fun isMediaOutput(type: Int): Boolean {
        if (type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER ||
            type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP ||
            type == AudioDeviceInfo.TYPE_WIRED_HEADSET ||
            type == AudioDeviceInfo.TYPE_WIRED_HEADPHONES ||
            type == AudioDeviceInfo.TYPE_USB_DEVICE ||
            type == AudioDeviceInfo.TYPE_USB_HEADSET
        ) return true
        return Build.VERSION.SDK_INT >= 31 &&
            (type == AudioDeviceInfo.TYPE_BLE_HEADSET || type == AudioDeviceInfo.TYPE_BLE_SPEAKER)
    }

    private fun friendlyName(dev: AudioDeviceInfo, category: String): String {
        if (category == "speaker") return "Speaker Ponsel"
        val raw = dev.productName?.toString()?.trim().orEmpty()
        val model = Build.MODEL?.trim().orEmpty()
        if (raw.isNotEmpty() && !raw.equals(model, ignoreCase = true) && raw.length <= 42) return raw
        return when (category) {
            "bluetooth" -> "TWS / Bluetooth"
            "wired" -> "Headset Kabel"
            "usb" -> "USB-C DAC / Audio"
            else -> "Perangkat Audio"
        }
    }
}
