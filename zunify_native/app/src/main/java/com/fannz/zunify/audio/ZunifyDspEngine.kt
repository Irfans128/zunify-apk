package com.fannz.zunify.audio

import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.media.AudioMixerAttributes
import android.media.audiofx.AudioEffect
import android.media.audiofx.BassBoost
import android.media.audiofx.DynamicsProcessing
import android.media.audiofx.Equalizer
import android.media.audiofx.LoudnessEnhancer
import android.media.audiofx.Virtualizer
import android.os.Build
import android.provider.Settings
import com.fannz.zunify.data.ZunifyPrefs
import com.fannz.zunify.model.DspStatus
import com.fannz.zunify.model.EqPreset
import com.fannz.zunify.model.UsbDacStatus
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlin.math.abs
import kotlin.math.ln
import kotlin.math.log10

/**
 * Pure Native Android Hardware DSP Engine (Zero MethodChannel latency, zero Room/Soundstage bloat).
 * Directly binds ExoPlayer's `audioSessionId` to:
 * - Universal 5-Band Hardware Equalizer + DynamicsProcessing Pre-EQ fallback + Limiter
 * - Hardware BassBoost (with sub-bass EQ contour fallback if OEM HAL lacks strength)
 * - 3D Virtualizer (isolated safely)
 * - LoudnessEnhancer (Auto-Gain Normalization)
 * - True L/R Stereo Balance (DynamicsProcessing channel input gain)
 * - Android 14+ USB DAC Bit-Perfect Mixer bypass
 */
class ZunifyDspEngine(
    private val context: Context,
    private val prefs: ZunifyPrefs
) {
    data class DspUiState(
        val eqEnabled: Boolean = false,
        val presetName: String = "Normal",
        val bandsMb: List<Int> = listOf(0, 0, 0, 0, 0),
        val bassBoost: Int = 0,
        val virtualizer: Int = 0,
        val loudnessEnabled: Boolean = false,
        val loudnessGainMb: Int = 350,
        val stereoBalance: Float = 0f,
        val systemMonoAudio: Boolean = false,
        val bitPerfectEnabled: Boolean = false,
        val dspStatus: DspStatus = DspStatus(),
        val usbDacStatus: UsbDacStatus = UsbDacStatus()
    )

    private var equalizer: Equalizer? = null
    private var bassBoost: BassBoost? = null
    private var virtualizer: Virtualizer? = null
    private var loudnessEnhancer: LoudnessEnhancer? = null
    private var dynamicsProcessing: DynamicsProcessing? = null
    private var useDynamicsForEq = false
    private var currentSessionId = -1

    private val bandLevelsMb = prefs.eqBandsMb.toIntArray().let {
        if (it.size == 5) it else intArrayOf(0, 0, 0, 0, 0)
    }
    private var eqEnabledState = prefs.eqEnabled
    private var presetNameState = if (prefs.eqPresetName.equals("Flat", true)) "Normal" else prefs.eqPresetName
    private var bassBoostState = prefs.bassBoostStrength
    private var virtualizerState = prefs.virtualizerStrength
    private var loudnessEnabledState = prefs.loudnessNormEnabled
    private var loudnessGainState = prefs.loudnessGainMb
    private var stereoBalanceState = prefs.stereoBalance
    private var bitPerfectState = prefs.bitPerfectDacEnabled

    private val _state = MutableStateFlow(buildUiState())
    val state: StateFlow<DspUiState> = _state.asStateFlow()

    init {
        if (bitPerfectState) {
            setBitPerfectUsbDac(true)
        }
    }

    @Synchronized
    fun bindToSession(sessionId: Int) {
        if (sessionId <= 0) return
        val needInit = sessionId != currentSessionId ||
            (equalizer == null && dynamicsProcessing == null)
        if (needInit) {
            releaseEffects()
            currentSessionId = sessionId
            useDynamicsForEq = false
            broadcastAudioSession(sessionId, open = true)

            equalizer = runCatching { Equalizer(100, sessionId) }
                .getOrElse { runCatching { Equalizer(0, sessionId) }.getOrNull() }
            bassBoost = runCatching { BassBoost(100, sessionId) }
                .getOrElse { runCatching { BassBoost(0, sessionId) }.getOrNull() }

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                dynamicsProcessing = runCatching {
                    val cfg = DynamicsProcessing.Config.Builder(
                        DynamicsProcessing.VARIANT_FAVOR_FREQUENCY_RESOLUTION,
                        2,
                        true, 5,
                        false, 0,
                        false, 0,
                        true
                    ).build()
                    val dp = runCatching { DynamicsProcessing(100, sessionId, cfg) }
                        .getOrElse { DynamicsProcessing(0, sessionId, cfg) }
                    dp.setLimiterAllChannelsTo(
                        DynamicsProcessing.Limiter(true, true, 0, 1.0f, 60.0f, 10.0f, -0.5f, 0.0f)
                    )
                    dp
                }.getOrNull()
            }

            virtualizer = runCatching { Virtualizer(100, sessionId) }
                .getOrElse { runCatching { Virtualizer(0, sessionId) }.getOrNull() }
            loudnessEnhancer = runCatching { LoudnessEnhancer(sessionId) }.getOrNull()
        }
        applyAllEffects()
        emitState()
    }

    @Synchronized
    fun setEqEnabled(enabled: Boolean) {
        eqEnabledState = enabled
        prefs.eqEnabled = enabled
        applyAllEffects()
        emitState()
    }

    @Synchronized
    fun applyPreset(preset: EqPreset) {
        eqEnabledState = true
        presetNameState = preset.name
        for (i in 0 until 5) bandLevelsMb[i] = preset.bandsMb.getOrElse(i) { 0 }.coerceIn(-1500, 1500)
        bassBoostState = preset.bassBoost.coerceIn(0, 1000)
        virtualizerState = preset.virtualizer.coerceIn(0, 1000)
        prefs.eqEnabled = true
        prefs.eqPresetName = presetNameState
        prefs.eqBandsMb = bandLevelsMb.toList()
        prefs.bassBoostStrength = bassBoostState
        prefs.virtualizerStrength = virtualizerState
        applyAllEffects()
        emitState()
    }

    @Synchronized
    fun setBandLevel(bandIndex: Int, levelMb: Int) {
        val idx = bandIndex.coerceIn(0, 4)
        bandLevelsMb[idx] = levelMb.coerceIn(-1500, 1500)
        if (!eqEnabledState) {
            eqEnabledState = true
            prefs.eqEnabled = true
        }
        presetNameState = "Kustom"
        prefs.eqPresetName = presetNameState
        prefs.eqBandsMb = bandLevelsMb.toList()
        applyEqualizerAndBass()
        emitState()
    }

    @Synchronized
    fun setBassBoost(strength: Int) {
        bassBoostState = strength.coerceIn(0, 1000)
        if (!eqEnabledState && bassBoostState > 0) {
            eqEnabledState = true
            prefs.eqEnabled = true
        }
        prefs.bassBoostStrength = bassBoostState
        applyEqualizerAndBass()
        emitState()
    }

    @Synchronized
    fun setVirtualizer(strength: Int) {
        virtualizerState = strength.coerceIn(0, 1000)
        if (!eqEnabledState && virtualizerState > 0) {
            eqEnabledState = true
            prefs.eqEnabled = true
        }
        prefs.virtualizerStrength = virtualizerState
        applyVirtualizer()
        emitState()
    }

    @Synchronized
    fun setLoudnessNorm(enabled: Boolean, gainMb: Int = loudnessGainState) {
        loudnessEnabledState = enabled
        loudnessGainState = gainMb.coerceIn(0, 750)
        prefs.loudnessNormEnabled = enabled
        prefs.loudnessGainMb = loudnessGainState
        applyLoudness()
        syncDynamicsMasterEnabled()
        emitState()
    }

    @Synchronized
    fun setStereoBalance(balance: Float) {
        stereoBalanceState = balance.coerceIn(-1f, 1f)
        prefs.stereoBalance = stereoBalanceState
        applyStereoBalance()
        syncDynamicsMasterEnabled()
        emitState()
    }

    @Synchronized
    fun resetAll() {
        eqEnabledState = false
        presetNameState = "Normal"
        for (i in 0 until 5) bandLevelsMb[i] = 0
        bassBoostState = 0
        virtualizerState = 0
        stereoBalanceState = 0f
        prefs.eqEnabled = false
        prefs.eqPresetName = "Normal"
        prefs.eqBandsMb = listOf(0, 0, 0, 0, 0)
        prefs.bassBoostStrength = 0
        prefs.virtualizerStrength = 0
        prefs.stereoBalance = 0f
        applyAllEffects()
        emitState()
    }

    @Synchronized
    fun setBitPerfectUsbDac(enabled: Boolean) {
        bitPerfectState = enabled
        prefs.bitPerfectDacEnabled = enabled
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            runCatching {
                val am = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return@runCatching
                val usb = findUsbAudioDevice(am) ?: return@runCatching
                val attrs = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build()
                if (enabled) {
                    val best = am.getSupportedMixerAttributes(usb)
                        .filter { it.mixerBehavior == AudioMixerAttributes.MIXER_BEHAVIOR_BIT_PERFECT }
                        .maxByOrNull { it.format.sampleRate }
                    if (best != null) am.setPreferredMixerAttributes(attrs, usb, best)
                } else {
                    am.clearPreferredMixerAttributes(attrs, usb)
                }
            }
        }
        emitState()
    }

    @Synchronized
    fun refreshStatus() {
        emitState()
    }

    fun openSystemMonoAudioSettings() {
        runCatching {
            context.startActivity(
                Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
        }
    }

    @Synchronized
    fun releaseEffects() {
        if (currentSessionId > 0) broadcastAudioSession(currentSessionId, open = false)
        currentSessionId = -1
        runCatching { equalizer?.release() }
        runCatching { bassBoost?.release() }
        runCatching { virtualizer?.release() }
        runCatching { loudnessEnhancer?.release() }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            runCatching { dynamicsProcessing?.release() }
        }
        equalizer = null
        bassBoost = null
        virtualizer = null
        loudnessEnhancer = null
        dynamicsProcessing = null
        useDynamicsForEq = false
    }

    private fun applyAllEffects() {
        applyEqualizerAndBass()
        applyStereoBalance()
        applyVirtualizer()
        applyLoudness()
        syncDynamicsMasterEnabled()
    }

    private fun applyEqualizerAndBass() {
        val cutoffs = floatArrayOf(120f, 450f, 1800f, 6800f, 20000f)
        var hwEqWorks = false

        var hwBassWorks = false
        bassBoost?.let { bb ->
            runCatching {
                val str = bassBoostState.coerceIn(0, 1000).toShort()
                val wantBb = eqEnabledState && str > 0
                if (bb.strengthSupported) {
                    bb.setStrength(if (wantBb) str else 0)
                    val rc = bb.setEnabled(wantBb)
                    hwBassWorks = !wantBb || (rc == AudioEffect.SUCCESS && bb.enabled)
                } else {
                    bb.enabled = false
                }
            }
        }

        val eff = bandLevelsMb.copyOf()
        if (!hwBassWorks && eqEnabledState && bassBoostState > 0) {
            val norm = bassBoostState / 1000f
            eff[0] = (eff[0] + (norm * 520f).toInt()).coerceIn(-1500, 1500)
            eff[1] = (eff[1] + (norm * 240f).toInt()).coerceIn(-1500, 1500)
        }

        equalizer?.let { eq ->
            runCatching {
                val rc = eq.setEnabled(eqEnabledState)
                val ok = !eqEnabledState || (rc == AudioEffect.SUCCESS && eq.enabled)
                if (ok) {
                    if (eqEnabledState) {
                        val num = eq.numberOfBands.toInt()
                        val range = eq.bandLevelRange
                        val minMb = range[0].toInt()
                        val maxMb = range[1].toInt()
                        for (b in 0 until num) {
                            val target = if (num == 5) eff[b] else {
                                interpolateForFreq((eq.getCenterFreq(b.toShort()) / 1000f).coerceAtLeast(30f), eff)
                            }
                            eq.setBandLevel(b.toShort(), target.coerceIn(minMb, maxMb).toShort())
                        }
                    }
                    hwEqWorks = true
                }
            }
        }

        useDynamicsForEq = !hwEqWorks && Build.VERSION.SDK_INT >= Build.VERSION_CODES.P && dynamicsProcessing != null

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P && dynamicsProcessing != null) {
            runCatching {
                val dp = dynamicsProcessing!!
                val preActive = useDynamicsForEq && eqEnabledState
                if (preActive && !dp.enabled) dp.enabled = true
                val preEq = DynamicsProcessing.Eq(true, preActive, 5)
                val bassNorm = bassBoostState / 1000f
                for (i in 0 until 5) {
                    val baseDb = bandLevelsMb[i] / 100f
                    val gainDb = when (i) {
                        0 -> (baseDb + bassNorm * 7.5f).coerceIn(-15f, 15f)
                        1 -> (baseDb + bassNorm * 3.5f).coerceIn(-15f, 15f)
                        else -> baseDb.coerceIn(-15f, 15f)
                    }
                    preEq.setBand(i, DynamicsProcessing.EqBand(preActive, cutoffs[i], if (preActive) gainDb else 0f))
                }
                dp.setPreEqAllChannelsTo(preEq)
                if (preActive) {
                    for (i in 0 until 5) dp.setPreEqBandAllChannelsTo(i, preEq.getBand(i))
                }
            }
        }
        syncDynamicsMasterEnabled()
    }

    private fun applyVirtualizer() {
        val v = virtualizer ?: return
        runCatching {
            val eff = if (eqEnabledState) virtualizerState.coerceIn(0, 1000) else 0
            if (v.strengthSupported) v.setStrength(eff.toShort())
            v.enabled = eff > 0
        }
    }

    private fun applyLoudness() {
        val le = loudnessEnhancer ?: return
        runCatching {
            le.setTargetGain(if (loudnessEnabledState) loudnessGainState else 0)
            le.enabled = loudnessEnabledState
        }
    }

    private fun applyStereoBalance() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) return
        val dp = dynamicsProcessing ?: return
        runCatching {
            val b = stereoBalanceState.coerceIn(-1f, 1f)
            if (abs(b) < 0.015f) {
                dp.setInputGainbyChannel(0, 0f)
                dp.setInputGainbyChannel(1, 0f)
            } else {
                if (!dp.enabled) dp.enabled = true
                val leftDb = if (b > 0f) {
                    if (b >= 0.96f) -60f else (20.0 * log10((1.0 - b).coerceAtLeast(0.01))).toFloat()
                } else 0f
                val rightDb = if (b < 0f) {
                    if (b <= -0.96f) -60f else (20.0 * log10((1.0 + b).coerceAtLeast(0.01))).toFloat()
                } else 0f
                dp.setInputGainbyChannel(0, leftDb)
                dp.setInputGainbyChannel(1, rightDb)
            }
        }
    }

    private fun syncDynamicsMasterEnabled() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) return
        val dp = dynamicsProcessing ?: return
        runCatching {
            // Keep transparent -0.5 dB soft Limiter active whenever EQ/BassBoost or Loudness is on
            // (preEq stays disabled when hardware Equalizer is active, so EQ is never doubled while clipping is eliminated!)
            dp.enabled = eqEnabledState || loudnessEnabledState || abs(stereoBalanceState) >= 0.015f
        }
    }

    private fun interpolateForFreq(freqHz: Float, levels: IntArray): Int {
        val anchors = floatArrayOf(60f, 230f, 910f, 3600f, 14000f)
        if (freqHz <= anchors.first()) return levels.first()
        if (freqHz >= anchors.last()) return levels.last()
        val logF = ln(freqHz.toDouble())
        for (i in 0 until anchors.size - 1) {
            if (freqHz <= anchors[i + 1]) {
                val l0 = ln(anchors[i].toDouble())
                val l1 = ln(anchors[i + 1].toDouble())
                val t = ((logF - l0) / (l1 - l0)).coerceIn(0.0, 1.0)
                return (levels[i] + (levels[i + 1] - levels[i]) * t).toInt()
            }
        }
        return levels.last()
    }

    private fun broadcastAudioSession(sessionId: Int, open: Boolean) {
        runCatching {
            val action = if (open) AudioEffect.ACTION_OPEN_AUDIO_EFFECT_CONTROL_SESSION
            else AudioEffect.ACTION_CLOSE_AUDIO_EFFECT_CONTROL_SESSION
            context.sendBroadcast(
                Intent(action).apply {
                    putExtra(AudioEffect.EXTRA_AUDIO_SESSION, sessionId)
                    putExtra(AudioEffect.EXTRA_PACKAGE_NAME, context.packageName)
                    putExtra(AudioEffect.EXTRA_CONTENT_TYPE, AudioEffect.CONTENT_TYPE_MUSIC)
                }
            )
        }
    }

    private fun findUsbAudioDevice(am: AudioManager): AudioDeviceInfo? = runCatching {
        am.getDevices(AudioManager.GET_DEVICES_OUTPUTS).firstOrNull {
            it.type == AudioDeviceInfo.TYPE_USB_DEVICE || it.type == AudioDeviceInfo.TYPE_USB_HEADSET
        }
    }.getOrNull()

    private fun queryUsbDacStatus(): UsbDacStatus {
        val apiOk = Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE
        val am = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        val usb = am?.let { findUsbAudioDevice(it) }
        val connected = usb != null
        val name = usb?.productName?.toString()?.trim().orEmpty()
            .ifEmpty { if (connected) "USB Audio DAC" else "" }
        var bpSupported = false
        var maxRate = usb?.sampleRates?.maxOrNull() ?: 48000
        if (apiOk && am != null && usb != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            runCatching {
                val bp = am.getSupportedMixerAttributes(usb)
                    .filter { it.mixerBehavior == AudioMixerAttributes.MIXER_BEHAVIOR_BIT_PERFECT }
                bpSupported = bp.isNotEmpty()
                bp.maxOfOrNull { it.format.sampleRate }?.let { maxRate = it }
            }
        }
        return UsbDacStatus(
            supportedApi = apiOk,
            usbConnected = connected,
            dacName = name,
            bitPerfectSupported = bpSupported,
            bitPerfectActive = bitPerfectState && bpSupported,
            maxSampleRate = maxRate
        )
    }

    private fun buildUiState(): DspUiState {
        val hasDp = Build.VERSION.SDK_INT >= Build.VERSION_CODES.P && dynamicsProcessing != null
        val usingDp = hasDp && useDynamicsForEq
        val hwEq = equalizer != null
        val eqActiveNow = runCatching {
            when {
                !eqEnabledState -> false
                hwEq && !useDynamicsForEq -> equalizer?.enabled == true
                usingDp -> dynamicsProcessing?.enabled == true
                else -> false
            }
        }.getOrDefault(false)
        val mono = runCatching {
            Settings.System.getInt(context.contentResolver, "master_mono", 0) == 1
        }.getOrDefault(false)

        return DspUiState(
            eqEnabled = eqEnabledState,
            presetName = presetNameState,
            bandsMb = bandLevelsMb.toList(),
            bassBoost = bassBoostState,
            virtualizer = virtualizerState,
            loudnessEnabled = loudnessEnabledState,
            loudnessGainMb = loudnessGainState,
            stereoBalance = stereoBalanceState,
            systemMonoAudio = mono,
            bitPerfectEnabled = bitPerfectState,
            dspStatus = DspStatus(
                sessionBound = currentSessionId > 0,
                sessionId = currentSessionId,
                usingDynamicsProcessing = usingDp,
                eqReady = hwEq || hasDp,
                eqActive = eqActiveNow,
                balanceReady = hasDp
            ),
            usbDacStatus = queryUsbDacStatus()
        )
    }

    private fun emitState() {
        _state.value = buildUiState()
    }
}
