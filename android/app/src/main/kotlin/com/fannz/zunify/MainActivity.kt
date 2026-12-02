package com.fannz.zunify

import android.Manifest
import android.app.Activity
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.media.AudioAttributes
import android.media.AudioDeviceCallback
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.media.AudioMixerAttributes
import android.media.MediaRouter2
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import android.media.audiofx.AudioEffect
import android.media.audiofx.BassBoost
import android.media.audiofx.DynamicsProcessing
import android.media.audiofx.EnvironmentalReverb
import android.media.audiofx.Equalizer
import android.media.audiofx.LoudnessEnhancer
import android.media.audiofx.Virtualizer
import androidx.mediarouter.app.SystemOutputSwitcherDialogController
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.MediaStore
import android.provider.Settings
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.util.Base64
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import com.ryanheise.audioservice.AudioServiceFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.nio.ByteBuffer

/**
 * Zunify MainActivity
 * Bridges Flutter audioSessionId directly to Android's hardware DSP Equalizer,
 * BassBoost, Virtualizer, Network Type Detector, Story MP4 Video+Audio Muxer,
 * 90/120Hz High Refresh Rate Display Unlocker, Voice Search, and APK installer.
 */
class MainActivity : AudioServiceFragmentActivity() {
    private val CHANNEL = "com.fannz.zunify/equalizer"

    private var equalizer: Equalizer? = null
    private var bassBoost: BassBoost? = null
    private var virtualizer: Virtualizer? = null
    private var loudnessEnhancer: LoudnessEnhancer? = null
    private var environmentalReverb: EnvironmentalReverb? = null
    private var dynamicsProcessing: DynamicsProcessing? = null
    private var useDynamicsForEq: Boolean = false
    private var eqEnabledState: Boolean = false
    private var bandLevelsMb: IntArray = intArrayOf(0, 0, 0, 0, 0)
    private var bassBoostStrengthState: Int = 0
    private var virtualizerStrengthState: Int = 0
    private var loudnessEnabled: Boolean = false
    private var loudnessGainMb: Int = 350
    private var reverbPresetCode: Int = 0
    private var stereoBalance: Float = 0.0f // -1.0 (Left) .. 0.0 (Center) .. +1.0 (Right)
    private var bitPerfectPreferred: Boolean = false
    private var currentSessionId: Int = -1
    private val mainHandler = Handler(Looper.getMainLooper())
    private var methodChannel: MethodChannel? = null
    private var audioOutputChannel: MethodChannel? = null
    private var audioDeviceCallback: AudioDeviceCallback? = null
    private var speechRecognizer: SpeechRecognizer? = null
    private var lastPartialTranscript: String = ""
    private var pendingVoiceLang: String = "auto"
    private var pendingImageResult: MethodChannel.Result? = null
    private var pendingPermResult: MethodChannel.Result? = null
    private val REQ_PICK_IMAGE = 9401
    private val REQ_RECORD_AUDIO = 9403
    private val REQ_APP_PERMISSIONS = 9404

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        ZunifyFcmHelper.initAndSubscribe(this)
    }

    override fun onResume() {
        super.onResume()
        ZunifyFcmHelper.initAndSubscribe(this)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel = channel
        audioOutputChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.fannz.zunify/audio_output"
        )
        registerAudioDeviceWatcher()
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "initAudioEffects" -> {
                    val sessionId = call.argument<Int>("sessionId") ?: 0
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    try {
                        initEffects(sessionId, enabled)
                        result.success(getDspStatusMap())
                    } catch (e: Exception) {
                        result.error("EQ_INIT_ERR", e.message, null)
                    }
                }
                "applyFullDspState" -> {
                    val sid = call.argument<Int>("sessionId")
                    eqEnabledState = call.argument<Boolean>("enabled") ?: eqEnabledState
                    val bands = call.argument<List<*>>("bands")
                    if (bands != null) {
                        for (i in 0 until minOf(5, bands.size)) {
                            val v = (bands[i] as? Number)?.toInt() ?: 0
                            bandLevelsMb[i] = v.coerceIn(-1500, 1500)
                        }
                    }
                    bassBoostStrengthState =
                        (call.argument<Number>("bassBoost")?.toInt() ?: bassBoostStrengthState)
                            .coerceIn(0, 1000)
                    virtualizerStrengthState =
                        (call.argument<Number>("virtualizer")?.toInt() ?: virtualizerStrengthState)
                            .coerceIn(0, 1000)
                    loudnessEnabled =
                        call.argument<Boolean>("loudnessEnabled") ?: loudnessEnabled
                    loudnessGainMb =
                        (call.argument<Number>("loudnessGainMb")?.toInt() ?: loudnessGainMb)
                            .coerceIn(0, 750)
                    reverbPresetCode =
                        (call.argument<Number>("reverbPreset")?.toInt() ?: reverbPresetCode)
                            .coerceIn(0, 6)
                    stereoBalance =
                        (call.argument<Number>("stereoBalance")?.toFloat() ?: stereoBalance)
                            .coerceIn(-1.0f, 1.0f)
                    ensureEffectsBound(sid)
                    applyAllDspEffects()
                    result.success(getDspStatusMap())
                }
                "getDspStatus" -> {
                    result.success(getDspStatusMap())
                }
                "setEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    val sid = call.argument<Int>("sessionId")
                    eqEnabledState = enabled
                    ensureEffectsBound(sid)
                    applyAllDspEffects()
                    result.success(true)
                }
                "setBandLevel" -> {
                    val band = (call.argument<Int>("band") ?: 0).coerceIn(0, 4)
                    val level = (call.argument<Int>("level") ?: 0).coerceIn(-1500, 1500)
                    val sid = call.argument<Int>("sessionId")
                    bandLevelsMb[band] = level
                    ensureEffectsBound(sid)
                    applyEqualizerAndBassEffects()
                    result.success(true)
                }
                "setBassBoost" -> {
                    val strength = (call.argument<Int>("strength") ?: 0).coerceIn(0, 1000)
                    val sid = call.argument<Int>("sessionId")
                    bassBoostStrengthState = strength
                    ensureEffectsBound(sid)
                    applyEqualizerAndBassEffects()
                    result.success(true)
                }
                "setVirtualizer" -> {
                    val strength = (call.argument<Int>("strength") ?: 0).coerceIn(0, 1000)
                    val sid = call.argument<Int>("sessionId")
                    virtualizerStrengthState = strength
                    ensureEffectsBound(sid)
                    applyVirtualizerEffect()
                    result.success(true)
                }
                "setLoudnessEnhancer" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    val gainMb = (call.argument<Int>("gainMb") ?: 350).coerceIn(0, 750)
                    val sid = call.argument<Int>("sessionId")
                    loudnessEnabled = enabled
                    loudnessGainMb = gainMb
                    ensureEffectsBound(sid)
                    applyLoudnessSettings()
                    result.success(true)
                }
                "setReverbPreset" -> {
                    val preset = (call.argument<Int>("preset") ?: 0).coerceIn(0, 6)
                    val sid = call.argument<Int>("sessionId")
                    reverbPresetCode = preset
                    ensureEffectsBound(sid)
                    applyReverbAndSoundstageEffects()
                    applyVirtualizerEffect()
                    syncDynamicsProcessingMasterEnabled()
                    result.success(true)
                }
                "setStereoBalance" -> {
                    val bal = (call.argument<Double>("balance") ?: 0.0).toFloat().coerceIn(-1.0f, 1.0f)
                    val sid = call.argument<Int>("sessionId")
                    stereoBalance = bal
                    ensureEffectsBound(sid)
                    applyStereoBalanceSettings()
                    syncDynamicsProcessingMasterEnabled()
                    result.success(Build.VERSION.SDK_INT >= Build.VERSION_CODES.P && dynamicsProcessing != null)
                }
                "getSystemMonoAudio" -> {
                    val isMono = try {
                        Settings.System.getInt(contentResolver, "master_mono", 0) == 1
                    } catch (_: Exception) {
                        false
                    }
                    result.success(isMono)
                }
                "openMonoAudioSettings" -> {
                    try {
                        val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                "getUsbDacStatus" -> {
                    result.success(queryUsbDacStatus())
                }
                "setBitPerfectUsbDac" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    bitPerfectPreferred = enabled
                    result.success(applyBitPerfectUsbDac(enabled))
                }
                "getAudioOutputState" -> {
                    result.success(queryAudioOutputState())
                }
                "setMediaVolume" -> {
                    val vol = (call.argument<Double>("volume") ?: 0.5).coerceIn(0.0, 1.0)
                    result.success(applyMediaVolume(vol))
                }
                "openSystemOutputSwitcher" -> {
                    result.success(launchSystemMediaOutputSwitcher())
                }
                "openSoundSettings" -> {
                    try {
                        val intent = Intent(Settings.ACTION_SOUND_SETTINGS).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                "openBluetoothSettings" -> {
                    try {
                        val intent = Intent(Settings.ACTION_BLUETOOTH_SETTINGS).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                "getNetworkType" -> {
                    result.success(detectNetworkType())
                }
                "getNetworkQualityInfo" -> {
                    result.success(detectNetworkQualityInfo())
                }
                "createStoryVideo" -> {
                    val imagePath = call.argument<String>("imagePath") ?: ""
                    val audioPath = call.argument<String>("audioPath") ?: ""
                    val outputPath = call.argument<String>("outputPath") ?: ""
                    val startMs = (call.argument<Number>("startMs")?.toLong() ?: 0L).coerceAtLeast(0L)
                    val durationMs = (call.argument<Number>("durationMs")?.toLong() ?: 20000L).coerceIn(5000L, 30000L)

                    Thread {
                        try {
                            val ok = muxImageAndAudioToMp4(
                                imagePath = imagePath,
                                audioPath = audioPath,
                                outputPath = outputPath,
                                startMs = startMs,
                                durationMs = durationMs
                            )
                            mainHandler.post {
                                if (ok) {
                                    result.success(outputPath)
                                } else {
                                    result.error("MUX_FAIL", "Could not generate story MP4", null)
                                }
                            }
                        } catch (e: Exception) {
                            mainHandler.post {
                                result.error("MUX_ERR", e.message ?: "Unknown mux error", null)
                            }
                        }
                    }.start()
                }
                "installApk" -> {
                    val filePath = call.argument<String>("filePath")
                    if (filePath.isNullOrEmpty()) {
                        result.success(false)
                    } else {
                        try {
                            val file = File(filePath)
                            val uri = FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                file
                            )
                            val intent = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(uri, "application/vnd.android.package-archive")
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("INSTALL_ERR", e.message, null)
                        }
                    }
                }
                "pickImageFromGallery" -> {
                    try {
                        pendingImageResult = result
                        val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
                            type = "image/*"
                            addCategory(Intent.CATEGORY_OPENABLE)
                        }
                        startActivityForResult(
                            Intent.createChooser(intent, "Pilih Gambar Notifikasi"),
                            REQ_PICK_IMAGE
                        )
                    } catch (e: Exception) {
                        pendingImageResult = null
                        result.error("PICK_ERR", e.message, null)
                    }
                }
                "openExternalUrl" -> {
                    val url = call.argument<String>("url") ?: ""
                    if (url.isBlank()) {
                        result.success(false)
                    } else {
                        try {
                            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                }
                "startCustomVoice" -> {
                    val lang = call.argument<String>("lang") ?: "auto"
                    pendingVoiceLang = lang
                    if (ContextCompat.checkSelfPermission(
                            this,
                            Manifest.permission.RECORD_AUDIO
                        ) != PackageManager.PERMISSION_GRANTED
                    ) {
                        ActivityCompat.requestPermissions(
                            this,
                            arrayOf(Manifest.permission.RECORD_AUDIO),
                            REQ_RECORD_AUDIO
                        )
                        result.success("permission_requested")
                    } else {
                        launchCustomSpeechRecognizer(lang)
                        result.success("started")
                    }
                }
                "stopCustomVoice" -> {
                    mainHandler.post {
                        try {
                            speechRecognizer?.stopListening()
                        } catch (_: Exception) {}
                    }
                    result.success(true)
                }
                "cancelCustomVoice" -> {
                    destroySpeechRecognizer()
                    result.success(true)
                }
                "getPermissionsStatus" -> {
                    result.success(getPermissionsStatusMap())
                }
                "requestAppPermissions" -> {
                    val missing = mutableListOf<String>()
                    if (Build.VERSION.SDK_INT >= 33 &&
                        ContextCompat.checkSelfPermission(
                            this,
                            "android.permission.POST_NOTIFICATIONS"
                        ) != PackageManager.PERMISSION_GRANTED
                    ) {
                        missing.add("android.permission.POST_NOTIFICATIONS")
                    }
                    if (ContextCompat.checkSelfPermission(
                            this,
                            Manifest.permission.RECORD_AUDIO
                        ) != PackageManager.PERMISSION_GRANTED
                    ) {
                        missing.add(Manifest.permission.RECORD_AUDIO)
                    }
                    if (missing.isEmpty()) {
                        result.success(getPermissionsStatusMap())
                    } else {
                        pendingPermResult = result
                        ActivityCompat.requestPermissions(
                            this,
                            missing.toTypedArray(),
                            REQ_APP_PERMISSIONS
                        )
                    }
                }
                "openAppPermissionSettings" -> {
                    val target = call.argument<String>("target") ?: "app"
                    try {
                        val intent = if (target == "notif" && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                        } else {
                            Intent(
                                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.fromParts("package", packageName, null)
                            ).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                "saveImageToGallery" -> {
                    val bytes = call.argument<ByteArray>("bytes")
                    val fileName = call.argument<String>("fileName") ?: "QRIS_7FANNZ_STORE.jpg"
                    if (bytes == null || bytes.isEmpty()) {
                        result.success(false)
                    } else {
                        Thread {
                            val ok = saveImageBytesToMediaStore(bytes, fileName)
                            mainHandler.post { result.success(ok) }
                        }.start()
                    }
                }
                "checkBroadcastNative" -> {
                    result.success(true)
                }
                "showNativePushNotification" -> {
                    val title = call.argument<String>("title") ?: "Zunify"
                    val body = call.argument<String>("body") ?: ""
                    val imageUrl = call.argument<String>("imageUrl") ?: ""
                    Thread {
                        ZunifyFcmHelper.postSystemNotification(
                            context = applicationContext,
                            title = title,
                            body = body,
                            imageUrl = imageUrl
                        )
                        mainHandler.post { result.success(true) }
                    }.start()
                }
                "sendFcmBroadcast" -> {
                    val title = call.argument<String>("title") ?: "Zunify"
                    val body = call.argument<String>("body") ?: ""
                    val imageUrl = call.argument<String>("imageUrl") ?: ""
                    Thread {
                        val ok = ZunifyFcmSender.sendBroadcast(
                            title = title,
                            body = body,
                            imageUrl = imageUrl
                        )
                        mainHandler.post { result.success(ok) }
                    }.start()
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun getPermissionsStatusMap(): Map<String, Boolean> {
        val micOk = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.RECORD_AUDIO
        ) == PackageManager.PERMISSION_GRANTED
        val notifRuntimeOk = if (Build.VERSION.SDK_INT >= 33) {
            ContextCompat.checkSelfPermission(
                this,
                "android.permission.POST_NOTIFICATIONS"
            ) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
        val notifEnabled = try {
            NotificationManagerCompat.from(this).areNotificationsEnabled()
        } catch (_: Exception) {
            true
        }
        return mapOf(
            "micGranted" to micOk,
            "notifGranted" to (notifRuntimeOk && notifEnabled)
        )
    }

    private fun saveImageBytesToMediaStore(bytes: ByteArray, fileName: String): Boolean {
        return try {
            val mime = if (fileName.lowercase().endsWith(".png")) "image/png" else "image/jpeg"
            val values = ContentValues().apply {
                put(MediaStore.Images.Media.DISPLAY_NAME, fileName)
                put(MediaStore.Images.Media.MIME_TYPE, mime)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    put(
                        MediaStore.Images.Media.RELATIVE_PATH,
                        Environment.DIRECTORY_PICTURES + "/Zunify"
                    )
                    put(MediaStore.Images.Media.IS_PENDING, 1)
                }
            }
            val resolver = contentResolver
            val uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                ?: return false
            resolver.openOutputStream(uri)?.use { out ->
                out.write(bytes)
                out.flush()
            } ?: return false
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val doneValues = ContentValues().apply {
                    put(MediaStore.Images.Media.IS_PENDING, 0)
                }
                resolver.update(uri, doneValues, null, null)
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun sendVoiceEvent(payload: Map<String, Any?>) {
        mainHandler.post {
            try {
                methodChannel?.invokeMethod("onVoiceEvent", payload)
            } catch (_: Exception) {}
        }
    }

    private fun destroySpeechRecognizer() {
        mainHandler.post {
            try {
                speechRecognizer?.cancel()
            } catch (_: Exception) {}
            try {
                speechRecognizer?.destroy()
            } catch (_: Exception) {}
            speechRecognizer = null
        }
    }

    private fun launchCustomSpeechRecognizer(lang: String) {
        mainHandler.post {
            try {
                speechRecognizer?.cancel()
                speechRecognizer?.destroy()
            } catch (_: Exception) {}
            speechRecognizer = null
            lastPartialTranscript = ""

            if (!SpeechRecognizer.isRecognitionAvailable(this)) {
                sendVoiceEvent(
                    mapOf(
                        "type" to "error",
                        "code" to -1,
                        "message" to "Layanan pengenal suara belum tersedia di perangkat ini."
                    )
                )
                return@post
            }

            try {
                val recognizer = SpeechRecognizer.createSpeechRecognizer(this)
                speechRecognizer = recognizer

                recognizer.setRecognitionListener(object : RecognitionListener {
                    override fun onReadyForSpeech(params: Bundle?) {
                        sendVoiceEvent(mapOf("type" to "ready"))
                    }

                    override fun onBeginningOfSpeech() {
                        sendVoiceEvent(mapOf("type" to "speaking"))
                    }

                    override fun onRmsChanged(rmsdB: Float) {
                        sendVoiceEvent(
                            mapOf(
                                "type" to "rms",
                                "rms" to rmsdB.toDouble()
                            )
                        )
                    }

                    override fun onBufferReceived(buffer: ByteArray?) {}

                    override fun onEndOfSpeech() {
                        sendVoiceEvent(mapOf("type" to "processing"))
                    }

                    override fun onPartialResults(partialResults: Bundle?) {
                        val partials = partialResults
                            ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                        val text = partials?.firstOrNull { it.isNotBlank() }?.trim() ?: ""
                        if (text.isNotEmpty()) {
                            lastPartialTranscript = text
                            sendVoiceEvent(
                                mapOf(
                                    "type" to "partial",
                                    "text" to text
                                )
                            )
                        }
                    }

                    override fun onResults(results: Bundle?) {
                        val matches = results
                            ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                        val best = matches?.firstOrNull { it.isNotBlank() }?.trim()
                            ?: lastPartialTranscript.trim()
                        if (best.isNotEmpty()) {
                            sendVoiceEvent(
                                mapOf(
                                    "type" to "result",
                                    "text" to best
                                )
                            )
                        } else {
                            sendVoiceEvent(
                                mapOf(
                                    "type" to "error",
                                    "code" to SpeechRecognizer.ERROR_NO_MATCH
                                )
                            )
                        }
                    }

                    override fun onError(error: Int) {
                        if ((error == SpeechRecognizer.ERROR_NO_MATCH ||
                                error == SpeechRecognizer.ERROR_SPEECH_TIMEOUT) &&
                            lastPartialTranscript.isNotBlank()
                        ) {
                            val fallback = lastPartialTranscript.trim()
                            lastPartialTranscript = ""
                            sendVoiceEvent(
                                mapOf(
                                    "type" to "result",
                                    "text" to fallback
                                )
                            )
                            return
                        }
                        sendVoiceEvent(
                            mapOf(
                                "type" to "error",
                                "code" to error
                            )
                        )
                    }

                    override fun onEvent(eventType: Int, params: Bundle?) {}
                })

                val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                    putExtra(
                        RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                        RecognizerIntent.LANGUAGE_MODEL_WEB_SEARCH
                    )
                    putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                    putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 5)
                    putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, packageName)
                    putExtra(
                        RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS,
                        850L
                    )
                    putExtra(
                        RecognizerIntent.EXTRA_SPEECH_INPUT_POSSIBLY_COMPLETE_SILENCE_LENGTH_MILLIS,
                        700L
                    )
                    putStringArrayListExtra(
                        "android.speech.extra.EXTRA_ADDITIONAL_LANGUAGES",
                        arrayListOf("id-ID", "en-US", "ja-JP", "ko-KR")
                    )
                    if (lang != "auto" && lang.isNotBlank()) {
                        putExtra(RecognizerIntent.EXTRA_LANGUAGE, lang)
                        putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, lang)
                    } else {
                        putExtra("android.speech.extra.ENABLE_MULTILANG", true)
                    }
                }

                recognizer.startListening(intent)
            } catch (e: Exception) {
                sendVoiceEvent(
                    mapOf(
                        "type" to "error",
                        "code" to -2,
                        "message" to (e.message ?: "Voice engine gagal dijalankan")
                    )
                )
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_APP_PERMISSIONS) {
            ZunifyFcmHelper.initAndSubscribe(this)
            val cb = pendingPermResult
            pendingPermResult = null
            cb?.success(getPermissionsStatusMap())
            return
        }
        if (requestCode == REQ_RECORD_AUDIO) {
            if (grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            ) {
                launchCustomSpeechRecognizer(pendingVoiceLang)
            } else {
                sendVoiceEvent(mapOf("type" to "permission_denied"))
            }
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_PICK_IMAGE) {
            val cb = pendingImageResult
            pendingImageResult = null
            if (cb == null) return
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                cb.success(null)
                return
            }
            val uri = data.data!!
            Thread {
                try {
                    val rawBmp = contentResolver.openInputStream(uri)?.use { stream ->
                        BitmapFactory.decodeStream(stream)
                    }
                    if (rawBmp == null) {
                        mainHandler.post { cb.success(null) }
                        return@Thread
                    }
                    val maxDim = 960
                    val scaledBmp = if (rawBmp.width > maxDim || rawBmp.height > maxDim) {
                        val ratio = maxDim.toFloat() / maxOf(rawBmp.width, rawBmp.height).toFloat()
                        val nw = (rawBmp.width * ratio).toInt().coerceAtLeast(1)
                        val nh = (rawBmp.height * ratio).toInt().coerceAtLeast(1)
                        Bitmap.createScaledBitmap(rawBmp, nw, nh, true).also {
                            if (it != rawBmp) rawBmp.recycle()
                        }
                    } else {
                        rawBmp
                    }
                    val baos = ByteArrayOutputStream()
                    scaledBmp.compress(Bitmap.CompressFormat.JPEG, 82, baos)
                    scaledBmp.recycle()
                    val jpgBytes = baos.toByteArray()
                    val outFile = File(cacheDir, "notif_picked_${System.currentTimeMillis()}.jpg")
                    outFile.writeBytes(jpgBytes)
                    val b64 = Base64.encodeToString(jpgBytes, Base64.NO_WRAP)
                    mainHandler.post {
                        cb.success(
                            mapOf(
                                "path" to outFile.absolutePath,
                                "base64" to b64
                            )
                        )
                    }
                } catch (e: Exception) {
                    mainHandler.post { cb.success(null) }
                }
            }.start()
        }
    }

    private fun detectNetworkType(): String {
        return try {
            val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
                ?: return "wifi"
            val net = cm.activeNetwork ?: return "none"
            val caps = cm.getNetworkCapabilities(net) ?: return "wifi"
            when {
                caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) ||
                caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> "wifi"
                caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> "cellular"
                else -> "wifi"
            }
        } catch (_: Exception) {
            "wifi"
        }
    }

    private fun detectNetworkQualityInfo(): Map<String, Any> {
        return try {
            val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
                ?: return mapOf(
                    "transport" to "wifi",
                    "isMetered" to false,
                    "downstreamKbps" to 25000,
                    "recommendedTier" to "high",
                    "label" to "Wi-Fi"
                )
            val net = cm.activeNetwork
                ?: return mapOf(
                    "transport" to "none",
                    "isMetered" to true,
                    "downstreamKbps" to 0,
                    "recommendedTier" to "low",
                    "label" to "Offline"
                )
            val caps = cm.getNetworkCapabilities(net)
                ?: return mapOf(
                    "transport" to "wifi",
                    "isMetered" to false,
                    "downstreamKbps" to 15000,
                    "recommendedTier" to "high",
                    "label" to "Wi-Fi"
                )
            val isWifi = caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)
            val isEthernet = caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET)
            val isCellular = caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR)
            val isMetered = !caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED)
            val kbps = try { caps.linkDownstreamBandwidthKbps } catch (_: Exception) { 0 }

            val transport = when {
                isEthernet -> "ethernet"
                isWifi -> "wifi"
                isCellular -> "cellular"
                else -> "wifi"
            }

            // Auto quality ceiling is 'high' (AAC+ 160-256k); Lossless FLAC stays manual
            val recommendedTier: String
            val label: String
            when (transport) {
                "ethernet" -> {
                    recommendedTier = "high"
                    label = "Ethernet"
                }
                "wifi" -> {
                    when {
                        kbps in 1..1499 -> {
                            recommendedTier = "low"
                            label = "Wi-Fi Lemah"
                        }
                        kbps in 1500..4499 -> {
                            recommendedTier = "standard"
                            label = "Wi-Fi Sedang"
                        }
                        else -> {
                            recommendedTier = "high"
                            label = "Wi-Fi"
                        }
                    }
                }
                "cellular" -> {
                    when {
                        kbps in 1..1799 -> {
                            recommendedTier = "low"
                            label = "Seluler Lemah"
                        }
                        kbps in 1800..6999 -> {
                            recommendedTier = "standard"
                            label = "Seluler 4G"
                        }
                        kbps >= 7000 -> {
                            recommendedTier = "high"
                            label = if (kbps >= 35000) "Seluler 5G/4G+" else "Seluler Cepat"
                        }
                        else -> {
                            recommendedTier = "standard"
                            label = "Data Seluler"
                        }
                    }
                }
                else -> {
                    recommendedTier = "standard"
                    label = "Jaringan"
                }
            }

            mapOf(
                "transport" to transport,
                "isMetered" to isMetered,
                "downstreamKbps" to kbps,
                "recommendedTier" to recommendedTier,
                "label" to label
            )
        } catch (_: Exception) {
            mapOf(
                "transport" to "wifi",
                "isMetered" to false,
                "downstreamKbps" to 15000,
                "recommendedTier" to "high",
                "label" to "Wi-Fi"
            )
        }
    }

    /**
     * Generates a 720x1280 9:16 vertical H.264 + AAC `.mp4` story video
     * combining the rendered Lyric Card PNG with the exact song audio slice.
     */
    private fun muxImageAndAudioToMp4(
        imagePath: String,
        audioPath: String,
        outputPath: String,
        startMs: Long,
        durationMs: Long
    ): Boolean {
        val rawBmp = BitmapFactory.decodeFile(imagePath) ?: return false
        val width = 720
        val height = 1280

        // Center card inside a 720x1280 9:16 story canvas
        val canvasBmp = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(canvasBmp)
        canvas.drawColor(Color.parseColor("#080B12"))

        val padH = 36f
        val maxW = width - padH * 2f
        val maxH = height - 140f
        val scale = minOf(maxW / rawBmp.width.toFloat(), maxH / rawBmp.height.toFloat())
        val drawW = rawBmp.width * scale
        val drawH = rawBmp.height * scale
        val left = (width - drawW) / 2f
        val top = (height - drawH) / 2f
        val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        canvas.drawBitmap(rawBmp, null, RectF(left, top, left + drawW, top + drawH), paint)
        rawBmp.recycle()

        // Precompute Y, U, V planes (BT.601) once for the static 720x1280 frame
        val argb = IntArray(width * height)
        canvasBmp.getPixels(argb, 0, width, 0, 0, width, height)
        canvasBmp.recycle()

        val yPlane = ByteArray(width * height)
        val uPlane = ByteArray((width / 2) * (height / 2))
        val vPlane = ByteArray((width / 2) * (height / 2))

        var yIdx = 0
        var uvIdx = 0
        for (j in 0 until height) {
            for (i in 0 until width) {
                val c = argb[yIdx]
                val r = (c shr 16) and 0xFF
                val g = (c shr 8) and 0xFF
                val b = c and 0xFF

                val y = ((66 * r + 129 * g + 25 * b + 128) shr 8) + 16
                yPlane[yIdx++] = y.coerceIn(0, 255).toByte()

                if (j % 2 == 0 && i % 2 == 0) {
                    val u = ((-38 * r - 74 * g + 112 * b + 128) shr 8) + 128
                    val v = ((112 * r - 94 * g - 18 * b + 128) shr 8) + 128
                    uPlane[uvIdx] = u.coerceIn(0, 255).toByte()
                    vPlane[uvIdx] = v.coerceIn(0, 255).toByte()
                    uvIdx++
                }
            }
        }

        val outFile = File(outputPath)
        if (outFile.exists()) outFile.delete()

        val extractor = MediaExtractor()
        var audioTrackIndex = -1
        var audioFormat: MediaFormat? = null
        try {
            extractor.setDataSource(audioPath)
            for (i in 0 until extractor.trackCount) {
                val fmt = extractor.getTrackFormat(i)
                val mime = fmt.getString(MediaFormat.KEY_MIME) ?: ""
                if (mime.startsWith("audio/")) {
                    audioTrackIndex = i
                    audioFormat = fmt
                    extractor.selectTrack(i)
                    break
                }
            }
        } catch (_: Exception) {}

        val fps = 5
        val totalFrames = ((durationMs / 1000.0) * fps).toInt().coerceAtLeast(25)
        val frameDurationUs = 1_000_000L / fps

        val videoFormat = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, width, height).apply {
            setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible)
            setInteger(MediaFormat.KEY_BIT_RATE, 1_500_000)
            setInteger(MediaFormat.KEY_FRAME_RATE, fps)
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 2)
        }

        val encoder = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
        encoder.configure(videoFormat, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        encoder.start()

        val muxer = MediaMuxer(outputPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        var muxerVideoTrack = -1
        var muxerAudioTrack = -1
        var muxerStarted = false

        val bufferInfo = MediaCodec.BufferInfo()
        var frameIdx = 0
        var inputDone = false
        var outputDone = false

        while (!outputDone) {
            if (!inputDone) {
                val inIdx = encoder.dequeueInputBuffer(10_000)
                if (inIdx >= 0) {
                    if (frameIdx >= totalFrames) {
                        encoder.queueInputBuffer(
                            inIdx,
                            0,
                            0,
                            frameIdx * frameDurationUs,
                            MediaCodec.BUFFER_FLAG_END_OF_STREAM
                        )
                        inputDone = true
                    } else {
                        val img = encoder.getInputImage(inIdx)
                        if (img != null) {
                            fillYuvImage(img, width, height, yPlane, uPlane, vPlane)
                            encoder.queueInputBuffer(
                                inIdx,
                                0,
                                (width * height * 3) / 2,
                                frameIdx * frameDurationUs,
                                0
                            )
                        } else {
                            val buf = encoder.getInputBuffer(inIdx)
                            buf?.clear()
                            buf?.put(yPlane)
                            buf?.put(uPlane)
                            buf?.put(vPlane)
                            encoder.queueInputBuffer(
                                inIdx,
                                0,
                                yPlane.size + uPlane.size + vPlane.size,
                                frameIdx * frameDurationUs,
                                0
                            )
                        }
                        frameIdx++
                    }
                }
            }

            val outIdx = encoder.dequeueOutputBuffer(bufferInfo, 10_000)
            when {
                outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                    muxerVideoTrack = muxer.addTrack(encoder.outputFormat)
                    if (audioFormat != null && audioTrackIndex >= 0) {
                        try {
                            muxerAudioTrack = muxer.addTrack(audioFormat)
                        } catch (_: Exception) {
                            muxerAudioTrack = -1
                        }
                    }
                    muxer.start()
                    muxerStarted = true
                }
                outIdx >= 0 -> {
                    val encodedData = encoder.getOutputBuffer(outIdx)
                    if (encodedData != null && bufferInfo.size > 0 && muxerStarted &&
                        (bufferInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) == 0
                    ) {
                        encodedData.position(bufferInfo.offset)
                        encodedData.limit(bufferInfo.offset + bufferInfo.size)
                        muxer.writeSampleData(muxerVideoTrack, encodedData, bufferInfo)
                    }
                    encoder.releaseOutputBuffer(outIdx, false)
                    if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                        outputDone = true
                    }
                }
            }
        }

        // Copy AAC audio stream slice from startMs for durationMs
        if (muxerStarted && muxerAudioTrack >= 0 && audioTrackIndex >= 0) {
            try {
                val startUs = startMs * 1000L
                val maxDurationUs = durationMs * 1000L
                extractor.seekTo(startUs, MediaExtractor.SEEK_TO_CLOSEST_SYNC)
                val firstSampleUs = extractor.sampleTime.coerceAtLeast(0L)
                val audioBuf = ByteBuffer.allocate(256 * 1024)
                val audioInfo = MediaCodec.BufferInfo()

                while (true) {
                    audioBuf.clear()
                    val sampleSize = extractor.readSampleData(audioBuf, 0)
                    if (sampleSize < 0) break
                    val sampleTimeUs = extractor.sampleTime
                    val relUs = (sampleTimeUs - firstSampleUs).coerceAtLeast(0L)
                    if (relUs > maxDurationUs) break

                    audioInfo.offset = 0
                    audioInfo.size = sampleSize
                    audioInfo.presentationTimeUs = relUs
                    audioInfo.flags = extractor.sampleFlags
                    muxer.writeSampleData(muxerAudioTrack, audioBuf, audioInfo)
                    if (!extractor.advance()) break
                }
            } catch (_: Exception) {}
        }

        try {
            extractor.release()
        } catch (_: Exception) {}
        try {
            encoder.stop()
            encoder.release()
        } catch (_: Exception) {}
        try {
            if (muxerStarted) muxer.stop()
            muxer.release()
        } catch (_: Exception) {}

        return outFile.exists() && outFile.length() > 1024
    }

    private fun fillYuvImage(
        img: android.media.Image,
        width: Int,
        height: Int,
        yPlane: ByteArray,
        uPlane: ByteArray,
        vPlane: ByteArray
    ) {
        val planes = img.planes
        // Y Plane
        val yBuf = planes[0].buffer
        val yRowStride = planes[0].rowStride
        if (yRowStride == width) {
            yBuf.put(yPlane, 0, width * height)
        } else {
            for (row in 0 until height) {
                yBuf.position(row * yRowStride)
                yBuf.put(yPlane, row * width, width)
            }
        }

        // U & V Planes
        val uvWidth = width / 2
        val uvHeight = height / 2
        val uBuf = planes[1].buffer
        val vBuf = planes[2].buffer
        val uRowStride = planes[1].rowStride
        val uPixelStride = planes[1].pixelStride
        val vRowStride = planes[2].rowStride
        val vPixelStride = planes[2].pixelStride

        for (row in 0 until uvHeight) {
            for (col in 0 until uvWidth) {
                val srcIdx = row * uvWidth + col
                uBuf.put(row * uRowStride + col * uPixelStride, uPlane[srcIdx])
                vBuf.put(row * vRowStride + col * vPixelStride, vPlane[srcIdx])
            }
        }
    }

    private fun broadcastAudioEffectSession(sessionId: Int, open: Boolean) {
        if (sessionId <= 0) return
        try {
            val intent = Intent(
                if (open) AudioEffect.ACTION_OPEN_AUDIO_EFFECT_CONTROL_SESSION
                else AudioEffect.ACTION_CLOSE_AUDIO_EFFECT_CONTROL_SESSION
            ).apply {
                putExtra(AudioEffect.EXTRA_AUDIO_SESSION, sessionId)
                putExtra(AudioEffect.EXTRA_PACKAGE_NAME, packageName)
                putExtra(AudioEffect.EXTRA_CONTENT_TYPE, AudioEffect.CONTENT_TYPE_MUSIC)
            }
            sendBroadcast(intent)
        } catch (_: Exception) {}
    }

    private fun ensureEffectsBound(sessionId: Int?) {
        if (sessionId != null && sessionId > 0) {
            val needInit = sessionId != currentSessionId ||
                (equalizer == null && dynamicsProcessing == null)
            if (needInit) {
                initEffects(sessionId, eqEnabledState)
            }
        }
    }

    private fun initEffects(sessionId: Int, enabled: Boolean) {
        eqEnabledState = enabled
        if (sessionId > 0 && (sessionId != currentSessionId || (equalizer == null && dynamicsProcessing == null))) {
            releaseEffects()
            currentSessionId = sessionId
            useDynamicsForEq = false
            broadcastAudioEffectSession(sessionId, open = true)

            // 1. Primary Universal Hardware 5-Band Equalizer & BassBoost (Works across ALL OEM Android HALs)
            equalizer = try {
                Equalizer(100, sessionId)
            } catch (_: Exception) {
                try {
                    Equalizer(0, sessionId)
                } catch (_: Exception) {
                    null
                }
            }
            bassBoost = try {
                BassBoost(100, sessionId)
            } catch (_: Exception) {
                try {
                    BassBoost(0, sessionId)
                } catch (_: Exception) {
                    null
                }
            }

            // 2. DynamicsProcessing (Android 9+): True L/R Stereo Balance, Soundstage Post-EQ,
            //    Limiter, and automatic Pre-EQ fallback if hardware Equalizer is unavailable.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                try {
                    val dpConfig = DynamicsProcessing.Config.Builder(
                        DynamicsProcessing.VARIANT_FAVOR_FREQUENCY_RESOLUTION,
                        2,
                        true, 5,
                        false, 0,
                        true, 5,
                        true
                    ).build()
                    val dp = try {
                        DynamicsProcessing(100, sessionId, dpConfig)
                    } catch (_: Exception) {
                        DynamicsProcessing(0, sessionId, dpConfig)
                    }
                    val limiter = DynamicsProcessing.Limiter(
                        true,
                        true,
                        0,
                        1.0f,
                        60.0f,
                        10.0f,
                        -0.5f,
                        0.0f
                    )
                    dp.setLimiterAllChannelsTo(limiter)
                    dynamicsProcessing = dp
                } catch (_: Exception) {
                    dynamicsProcessing = null
                }
            }

            // 3. Virtualizer 3D Spatial Width (isolated so deprecated OEM HAL never kills other effects!)
            virtualizer = try {
                Virtualizer(100, sessionId)
            } catch (_: Exception) {
                try {
                    Virtualizer(0, sessionId)
                } catch (_: Exception) {
                    null
                }
            }

            // 4. LoudnessEnhancer (Auto-Gain Normalization)
            loudnessEnhancer = try {
                LoudnessEnhancer(sessionId)
            } catch (_: Exception) {
                null
            }

            // 5. EnvironmentalReverb directly on sessionId (insert-mode when supported by OEM HAL)
            environmentalReverb = try {
                EnvironmentalReverb(0, sessionId)
            } catch (_: Exception) {
                null
            }
        }

        applyAllDspEffects()
    }

    private fun applyAllDspEffects() {
        applyEqualizerAndBassEffects()
        applyReverbAndSoundstageEffects()
        applyStereoBalanceSettings()
        applyVirtualizerEffect()
        applyLoudnessSettings()
        syncDynamicsProcessingMasterEnabled()
    }

    private fun interpolateBandLevelForFreq(freqHz: Float, levels: IntArray): Int {
        val anchors = floatArrayOf(60f, 230f, 910f, 3600f, 14000f)
        if (freqHz <= anchors.first()) return levels.first()
        if (freqHz >= anchors.last()) return levels.last()
        val logF = kotlin.math.ln(freqHz.toDouble())
        for (i in 0 until anchors.size - 1) {
            if (freqHz <= anchors[i + 1]) {
                val log0 = kotlin.math.ln(anchors[i].toDouble())
                val log1 = kotlin.math.ln(anchors[i + 1].toDouble())
                val t = ((logF - log0) / (log1 - log0)).coerceIn(0.0, 1.0)
                return (levels[i] + (levels[i + 1] - levels[i]) * t).toInt()
            }
        }
        return levels.last()
    }

    private fun applyEqualizerAndBassEffects() {
        val cutoffs = floatArrayOf(120f, 450f, 1800f, 6800f, 20000f)
        var hardwareEqWorking = false

        // Step A: Try native Android Equalizer + BassBoost first (universal OEM HAL compatibility)
        val eq = equalizer
        if (eq != null) {
            try {
                val bb = bassBoost
                var hardwareBassWorks = false
                if (bb != null) {
                    try {
                        val str = bassBoostStrengthState.coerceIn(0, 1000).toShort()
                        val wantBb = eqEnabledState && str > 0
                        if (bb.strengthSupported) {
                            bb.setStrength(if (wantBb) str else 0)
                            val bbRc = bb.setEnabled(wantBb)
                            hardwareBassWorks = !wantBb || (bbRc == AudioEffect.SUCCESS && bb.enabled)
                        } else {
                            bb.enabled = false
                        }
                    } catch (_: Exception) {
                        hardwareBassWorks = false
                    }
                }

                // If OEM HAL lacks BassBoost strength support, blend clean sub-bass contour into bands 0-1
                val effectiveLevels = bandLevelsMb.copyOf()
                if (!hardwareBassWorks && eqEnabledState && bassBoostStrengthState > 0) {
                    val bassNorm = bassBoostStrengthState.coerceIn(0, 1000) / 1000.0f
                    effectiveLevels[0] = (effectiveLevels[0] + (bassNorm * 520f).toInt()).coerceIn(-1500, 1500)
                    effectiveLevels[1] = (effectiveLevels[1] + (bassNorm * 240f).toInt()).coerceIn(-1500, 1500)
                }

                val rc = eq.setEnabled(eqEnabledState)
                val isReallyEnabled = !eqEnabledState || (rc == AudioEffect.SUCCESS && eq.enabled)
                if (isReallyEnabled) {
                    if (eqEnabledState) {
                        val numBands = eq.numberOfBands.toInt()
                        val range = eq.bandLevelRange
                        val minMb = range[0].toInt()
                        val maxMb = range[1].toInt()
                        for (b in 0 until numBands) {
                            val targetMb = if (numBands == 5) {
                                effectiveLevels[b]
                            } else {
                                val centerHz = (eq.getCenterFreq(b.toShort()) / 1000f).coerceAtLeast(30f)
                                interpolateBandLevelForFreq(centerHz, effectiveLevels)
                            }
                            eq.setBandLevel(b.toShort(), targetMb.coerceIn(minMb, maxMb).toShort())
                        }
                    }
                    hardwareEqWorking = true
                }
            } catch (_: Exception) {
                hardwareEqWorking = false
            }
        }

        useDynamicsForEq = !hardwareEqWorking &&
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.P &&
            dynamicsProcessing != null

        // Step B: Keep DynamicsProcessing Pre-EQ synced (either active fallback OR cleanly bypassed!)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P && dynamicsProcessing != null) {
            try {
                val dp = dynamicsProcessing!!
                val preActive = useDynamicsForEq && eqEnabledState
                if (preActive && !dp.enabled) {
                    dp.enabled = true
                }
                val preEq = DynamicsProcessing.Eq(true, preActive, 5)
                val bassNorm = (bassBoostStrengthState.coerceIn(0, 1000) / 1000.0f)
                val bassSubDb = bassNorm * 7.5f
                val bassLowDb = bassNorm * 3.5f
                for (i in 0 until 5) {
                    val baseDb = bandLevelsMb[i] / 100.0f
                    val gainDb = when (i) {
                        0 -> (baseDb + bassSubDb).coerceIn(-15.0f, 15.0f)
                        1 -> (baseDb + bassLowDb).coerceIn(-15.0f, 15.0f)
                        else -> baseDb.coerceIn(-15.0f, 15.0f)
                    }
                    val bandObj = DynamicsProcessing.EqBand(
                        preActive,
                        cutoffs[i],
                        if (preActive) gainDb else 0.0f
                    )
                    preEq.setBand(i, bandObj)
                }
                dp.setPreEqAllChannelsTo(preEq)
                if (preActive) {
                    for (i in 0 until 5) {
                        dp.setPreEqBandAllChannelsTo(i, preEq.getBand(i))
                    }
                }
            } catch (_: Exception) {}
        }

        syncDynamicsProcessingMasterEnabled()
    }

    private fun applyVirtualizerEffect() {
        val virt = virtualizer ?: return
        try {
            val reverbSpatialBonus = when (reverbPresetCode) {
                1 -> 260
                2 -> 400
                3 -> 640
                4 -> 820
                5 -> 960
                6 -> 720
                else -> 0
            }
            val eqVirt = if (eqEnabledState) virtualizerStrengthState else 0
            val effective = maxOf(eqVirt, reverbSpatialBonus).coerceIn(0, 1000)
            if (virt.strengthSupported) {
                virt.setStrength(effective.toShort())
            }
            virt.enabled = effective > 0
        } catch (_: Exception) {}
    }

    private fun applyLoudnessSettings() {
        val le = loudnessEnhancer ?: return
        try {
            le.setTargetGain(if (loudnessEnabled) loudnessGainMb else 0)
            le.enabled = loudnessEnabled
        } catch (_: Exception) {}
    }

    private fun applyReverbAndSoundstageEffects() {
        val code = reverbPresetCode.coerceIn(0, 6)

        // 1. Hardware EnvironmentalReverb insert (when OEM audio HAL supports it on sessionId)
        val env = environmentalReverb
        if (env != null) {
            try {
                if (code == 0) {
                    env.enabled = false
                } else {
                    when (code) {
                        1 -> { // Kamar
                            env.roomLevel = (-400).toShort()
                            env.roomHFLevel = (-300).toShort()
                            env.decayTime = 550
                            env.decayHFRatio = 800.toShort()
                            env.reflectionsLevel = (-600).toShort()
                            env.reflectionsDelay = 12
                            env.reverbLevel = (-300).toShort()
                            env.reverbDelay = 18
                            env.diffusion = 750.toShort()
                            env.density = 750.toShort()
                        }
                        2 -> { // Studio
                            env.roomLevel = (-250).toShort()
                            env.roomHFLevel = (-100).toShort()
                            env.decayTime = 850
                            env.decayHFRatio = 1000.toShort()
                            env.reflectionsLevel = (-350).toShort()
                            env.reflectionsDelay = 16
                            env.reverbLevel = (-100).toShort()
                            env.reverbDelay = 24
                            env.diffusion = 860.toShort()
                            env.density = 880.toShort()
                        }
                        3 -> { // Ruang Luas
                            env.roomLevel = (-150).toShort()
                            env.roomHFLevel = (-150).toShort()
                            env.decayTime = 1600
                            env.decayHFRatio = 950.toShort()
                            env.reflectionsLevel = (-200).toShort()
                            env.reflectionsDelay = 26
                            env.reverbLevel = 150.toShort()
                            env.reverbDelay = 36
                            env.diffusion = 920.toShort()
                            env.density = 920.toShort()
                        }
                        4 -> { // Konser Hall
                            env.roomLevel = 0.toShort()
                            env.roomHFLevel = (-100).toShort()
                            env.decayTime = 2700
                            env.decayHFRatio = 1050.toShort()
                            env.reflectionsLevel = (-100).toShort()
                            env.reflectionsDelay = 38
                            env.reverbLevel = 450.toShort()
                            env.reverbDelay = 54
                            env.diffusion = 1000.toShort()
                            env.density = 960.toShort()
                        }
                        5 -> { // Gedung Megah
                            env.roomLevel = 0.toShort()
                            env.roomHFLevel = (-180).toShort()
                            env.decayTime = 4200
                            env.decayHFRatio = 1100.toShort()
                            env.reflectionsLevel = 0.toShort()
                            env.reflectionsDelay = 52
                            env.reverbLevel = 750.toShort()
                            env.reverbDelay = 74
                            env.diffusion = 1000.toShort()
                            env.density = 1000.toShort()
                        }
                        6 -> { // Plate Studio
                            env.roomLevel = (-100).toShort()
                            env.roomHFLevel = 0.toShort()
                            env.decayTime = 1900
                            env.decayHFRatio = 1400.toShort()
                            env.reflectionsLevel = 150.toShort()
                            env.reflectionsDelay = 10
                            env.reverbLevel = 480.toShort()
                            env.reverbDelay = 22
                            env.diffusion = 1000.toShort()
                            env.density = 1000.toShort()
                        }
                    }
                    env.enabled = true
                }
            } catch (_: Exception) {}
        }

        // 2. Guaranteed Audible Acoustic Soundstage Contour via DynamicsProcessing Post-EQ
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P && dynamicsProcessing != null) {
            try {
                val dp = dynamicsProcessing!!
                val cutoffs = floatArrayOf(140f, 520f, 2100f, 7000f, 20000f)
                val gains = when (code) {
                    1 -> floatArrayOf(2.0f, 1.5f, 0.5f, -0.9f, -1.8f)   // Kamar (hangat intim)
                    2 -> floatArrayOf(0.9f, -0.6f, 1.4f, 2.6f, 2.2f)    // Studio (dekat & detail)
                    3 -> floatArrayOf(2.8f, 1.0f, -1.3f, 2.0f, 3.4f)    // Ruang Luas (lega)
                    4 -> floatArrayOf(4.4f, 2.2f, -2.2f, 2.8f, 4.6f)    // Konser Hall (megah & berkilau)
                    5 -> floatArrayOf(5.8f, 3.4f, -3.4f, 2.2f, 5.4f)    // Gedung Megah (dalam & atmosferik)
                    6 -> floatArrayOf(-1.6f, -0.8f, 2.4f, 4.4f, 3.8f)   // Plate Studio (vokal berkilau)
                    else -> floatArrayOf(0f, 0f, 0f, 0f, 0f)
                }
                val active = code > 0
                if (active && !dp.enabled) {
                    dp.enabled = true
                }
                val postEq = DynamicsProcessing.Eq(true, active, 5)
                for (i in 0 until 5) {
                    postEq.setBand(
                        i,
                        DynamicsProcessing.EqBand(active, cutoffs[i], gains[i])
                    )
                }
                dp.setPostEqAllChannelsTo(postEq)
            } catch (_: Exception) {}
        }
    }

    private fun applyStereoBalanceSettings() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) return
        val dp = dynamicsProcessing ?: return
        try {
            val b = stereoBalance.coerceIn(-1.0f, 1.0f)
            if (kotlin.math.abs(b) < 0.015f) {
                dp.setInputGainbyChannel(0, 0.0f)
                dp.setInputGainbyChannel(1, 0.0f)
            } else {
                if (!dp.enabled) {
                    dp.enabled = true
                }
                val leftDb = if (b > 0f) {
                    if (b >= 0.96f) -60.0f
                    else (20.0 * kotlin.math.log10((1.0 - b).coerceAtLeast(0.01))).toFloat()
                } else 0.0f
                val rightDb = if (b < 0f) {
                    if (b <= -0.96f) -60.0f
                    else (20.0 * kotlin.math.log10((1.0 + b).coerceAtLeast(0.01))).toFloat()
                } else 0.0f
                dp.setInputGainbyChannel(0, leftDb)
                dp.setInputGainbyChannel(1, rightDb)
            }
        } catch (_: Exception) {}
    }

    private fun syncDynamicsProcessingMasterEnabled() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) return
        val dp = dynamicsProcessing ?: return
        try {
            val needDp = (useDynamicsForEq && eqEnabledState) ||
                reverbPresetCode > 0 ||
                kotlin.math.abs(stereoBalance) >= 0.015f
            dp.enabled = needDp
        } catch (_: Exception) {}
    }

    private fun getDspStatusMap(): Map<String, Any> {
        val usingDp = Build.VERSION.SDK_INT >= Build.VERSION_CODES.P &&
            dynamicsProcessing != null &&
            useDynamicsForEq
        val hasDp = Build.VERSION.SDK_INT >= Build.VERSION_CODES.P && dynamicsProcessing != null
        val hwEqReady = equalizer != null
        val eqActiveNow = try {
            if (!eqEnabledState) false
            else if (hwEqReady && !useDynamicsForEq) equalizer?.enabled == true
            else if (usingDp) dynamicsProcessing?.enabled == true
            else false
        } catch (_: Exception) {
            false
        }
        return mapOf(
            "sessionBound" to (currentSessionId > 0),
            "sessionId" to currentSessionId,
            "usingDynamicsProcessing" to usingDp,
            "eqReady" to (hwEqReady || hasDp),
            "eqActive" to eqActiveNow,
            "balanceReady" to hasDp,
            "reverbReady" to (hasDp || environmentalReverb != null),
            "reverbHardwareInsert" to (environmentalReverb != null)
        )
    }

    private fun findConnectedUsbAudioDevice(am: AudioManager): AudioDeviceInfo? {
        return try {
            am.getDevices(AudioManager.GET_DEVICES_OUTPUTS).firstOrNull { dev ->
                dev.type == AudioDeviceInfo.TYPE_USB_DEVICE ||
                    dev.type == AudioDeviceInfo.TYPE_USB_HEADSET
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun queryUsbDacStatus(): Map<String, Any> {
        val apiSupported = Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE
        val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        val usbDev = am?.let { findConnectedUsbAudioDevice(it) }
        val usbConnected = usbDev != null
        val dacName = usbDev?.productName?.toString()?.trim().orEmpty()
            .ifEmpty { if (usbConnected) "USB Audio DAC" else "" }
        var bitPerfectSupported = false
        var maxSampleRate = 48000

        if (apiSupported && am != null && usbDev != null &&
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE
        ) {
            try {
                val attrsList = am.getSupportedMixerAttributes(usbDev)
                val bpList = attrsList.filter {
                    it.mixerBehavior == AudioMixerAttributes.MIXER_BEHAVIOR_BIT_PERFECT
                }
                bitPerfectSupported = bpList.isNotEmpty()
                maxSampleRate = bpList.maxOfOrNull { it.format.sampleRate }
                    ?: (usbDev.sampleRates.maxOrNull() ?: 48000)
            } catch (_: Exception) {}
        } else if (usbDev != null) {
            maxSampleRate = usbDev.sampleRates.maxOrNull() ?: 48000
        }

        return mapOf(
            "supportedApi" to apiSupported,
            "usbConnected" to usbConnected,
            "dacName" to dacName,
            "bitPerfectSupported" to bitPerfectSupported,
            "bitPerfectActive" to (bitPerfectPreferred && bitPerfectSupported),
            "maxSampleRate" to maxSampleRate,
        )
    }

    private fun applyBitPerfectUsbDac(enabled: Boolean): Map<String, Any> {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            try {
                val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                val usbDev = am?.let { findConnectedUsbAudioDevice(it) }
                if (am != null && usbDev != null) {
                    val mediaAttrs = AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build()
                    if (enabled) {
                        val supported = am.getSupportedMixerAttributes(usbDev)
                        val bestBitPerfect = supported
                            .filter {
                                it.mixerBehavior == AudioMixerAttributes.MIXER_BEHAVIOR_BIT_PERFECT
                            }
                            .maxByOrNull { it.format.sampleRate }
                        if (bestBitPerfect != null) {
                            am.setPreferredMixerAttributes(mediaAttrs, usbDev, bestBitPerfect)
                        }
                    } else {
                        am.clearPreferredMixerAttributes(mediaAttrs, usbDev)
                    }
                }
            } catch (_: Exception) {}
        }
        return queryUsbDacStatus()
    }

    private fun getEqualizerInfo(): Map<String, Any> {
        val eq = equalizer ?: return emptyMap()
        val numBands = eq.numberOfBands.toInt()
        val range = eq.bandLevelRange
        val bands = mutableListOf<Map<String, Int>>()
        for (i in 0 until numBands) {
            val b = i.toShort()
            bands.add(
                mapOf(
                    "index" to i,
                    "centerFreqHz" to (eq.getCenterFreq(b) / 1000),
                    "level" to eq.getBandLevel(b).toInt()
                )
            )
        }
        return mapOf(
            "minLevel" to range[0].toInt(),
            "maxLevel" to range[1].toInt(),
            "bands" to bands
        )
    }

    private fun releaseEffects() {
        if (currentSessionId > 0) {
            broadcastAudioEffectSession(currentSessionId, open = false)
        }
        try {
            equalizer?.release()
        } catch (_: Exception) {}
        try {
            bassBoost?.release()
        } catch (_: Exception) {}
        try {
            virtualizer?.release()
        } catch (_: Exception) {}
        try {
            loudnessEnhancer?.release()
        } catch (_: Exception) {}
        try {
            environmentalReverb?.release()
        } catch (_: Exception) {}
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                dynamicsProcessing?.release()
            }
        } catch (_: Exception) {}
        equalizer = null
        bassBoost = null
        virtualizer = null
        loudnessEnhancer = null
        environmentalReverb = null
        dynamicsProcessing = null
        useDynamicsForEq = false
    }

    private fun registerAudioDeviceWatcher() {
        try {
            val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return
            audioDeviceCallback?.let { am.unregisterAudioDeviceCallback(it) }
            val cb = object : AudioDeviceCallback() {
                override fun onAudioDevicesAdded(addedDevices: Array<out AudioDeviceInfo>?) {
                    mainHandler.post {
                        try {
                            audioOutputChannel?.invokeMethod("onAudioDevicesChanged", queryAudioOutputState())
                        } catch (_: Exception) {}
                    }
                }

                override fun onAudioDevicesRemoved(removedDevices: Array<out AudioDeviceInfo>?) {
                    mainHandler.post {
                        try {
                            audioOutputChannel?.invokeMethod("onAudioDevicesChanged", queryAudioOutputState())
                        } catch (_: Exception) {}
                    }
                }
            }
            audioDeviceCallback = cb
            am.registerAudioDeviceCallback(cb, mainHandler)
        } catch (_: Exception) {}
    }

    private fun categorizeOutputType(type: Int): String {
        return when (type) {
            AudioDeviceInfo.TYPE_BUILTIN_SPEAKER -> "speaker"
            AudioDeviceInfo.TYPE_BLUETOOTH_A2DP,
            AudioDeviceInfo.TYPE_BLUETOOTH_SCO -> "bluetooth"
            AudioDeviceInfo.TYPE_WIRED_HEADSET,
            AudioDeviceInfo.TYPE_WIRED_HEADPHONES,
            AudioDeviceInfo.TYPE_AUX_LINE -> "wired"
            AudioDeviceInfo.TYPE_USB_DEVICE,
            AudioDeviceInfo.TYPE_USB_HEADSET,
            AudioDeviceInfo.TYPE_USB_ACCESSORY -> "usb"
            else -> {
                if (Build.VERSION.SDK_INT >= 31 &&
                    (type == AudioDeviceInfo.TYPE_BLE_HEADSET ||
                     type == AudioDeviceInfo.TYPE_BLE_SPEAKER)
                ) {
                    "bluetooth"
                } else {
                    "other"
                }
            }
        }
    }

    private fun isMediaRelevantOutput(type: Int): Boolean {
        if (type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER ||
            type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP ||
            type == AudioDeviceInfo.TYPE_WIRED_HEADSET ||
            type == AudioDeviceInfo.TYPE_WIRED_HEADPHONES ||
            type == AudioDeviceInfo.TYPE_USB_DEVICE ||
            type == AudioDeviceInfo.TYPE_USB_HEADSET
        ) {
            return true
        }
        if (Build.VERSION.SDK_INT >= 31 &&
            (type == AudioDeviceInfo.TYPE_BLE_HEADSET ||
             type == AudioDeviceInfo.TYPE_BLE_SPEAKER)
        ) {
            return true
        }
        return false
    }

    private fun friendlyDeviceName(dev: AudioDeviceInfo, category: String): String {
        if (category == "speaker") return "Speaker Ponsel"
        val raw = dev.productName?.toString()?.trim() ?: ""
        val model = Build.MODEL?.trim() ?: ""
        if (raw.isNotEmpty() && !raw.equals(model, ignoreCase = true) && raw.length <= 42) {
            return raw
        }
        return when (category) {
            "bluetooth" -> "TWS / Bluetooth"
            "wired" -> "Headset Kabel"
            "usb" -> "USB-C DAC / Audio"
            else -> "Perangkat Audio"
        }
    }

    @Suppress("DEPRECATION")
    private fun queryAudioOutputState(): Map<String, Any> {
        val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        if (am == null) {
            return mapOf(
                "devices" to emptyList<Map<String, Any>>(),
                "activeDeviceId" to -1,
                "activeDeviceName" to "Speaker Ponsel",
                "activeCategory" to "speaker",
                "volume" to 0.5,
                "currentVolume" to 7,
                "maxVolume" to 15,
            )
        }

        val maxVol = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC).coerceAtLeast(1)
        val curVol = am.getStreamVolume(AudioManager.STREAM_MUSIC).coerceIn(0, maxVol)
        val volRatio = curVol.toDouble() / maxVol.toDouble()

        // 1. Determine ground-truth active media output device ID(s)
        val activeIds = mutableSetOf<Int>()
        var routerActiveCategory: String? = null
        var routerActiveName: String? = null

        if (Build.VERSION.SDK_INT >= 33) {
            try {
                val attrs = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build()
                val routed = am.getAudioDevicesForAttributes(attrs)
                for (d in routed) {
                    activeIds.add(d.id)
                }
            } catch (_: Exception) {}
        }

        if (activeIds.isEmpty() && Build.VERSION.SDK_INT >= 30) {
            try {
                val router = MediaRouter2.getInstance(this)
                val selected = router.systemController.selectedRoutes
                val first = selected.firstOrNull()
                if (first != null) {
                    routerActiveName = first.name?.toString()?.trim()
                    val rt = first.type
                    routerActiveCategory = when (rt) {
                        android.media.MediaRoute2Info.TYPE_BLUETOOTH_A2DP,
                        26 /* TYPE_BLE_HEADSET */ -> "bluetooth"
                        android.media.MediaRoute2Info.TYPE_WIRED_HEADSET,
                        android.media.MediaRoute2Info.TYPE_WIRED_HEADPHONES -> "wired"
                        android.media.MediaRoute2Info.TYPE_USB_DEVICE,
                        android.media.MediaRoute2Info.TYPE_USB_HEADSET -> "usb"
                        else -> "speaker"
                    }
                }
            } catch (_: Exception) {}
        }

        // 2. Collect connected media-relevant output devices (deduped cleanly)
        val rawDevices = am.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
        val seenKeys = mutableSetOf<String>()
        val resultList = mutableListOf<Map<String, Any>>()

        var activeDeviceId = -1
        var activeDeviceName = "Speaker Ponsel"
        var activeCategory = "speaker"

        // Sort so external devices (Bluetooth/USB/Wired) appear before Built-in Speaker
        val sortedDevices = rawDevices
            .filter { isMediaRelevantOutput(it.type) }
            .sortedBy {
                when (categorizeOutputType(it.type)) {
                    "bluetooth" -> 0
                    "usb" -> 1
                    "wired" -> 2
                    else -> 3
                }
            }

        // Fallback priority detection if neither API 33 nor MediaRouter2 reported active
        val fallbackActiveCat = when {
            sortedDevices.any { categorizeOutputType(it.type) == "usb" } -> "usb"
            sortedDevices.any { categorizeOutputType(it.type) == "wired" } -> "wired"
            am.isBluetoothA2dpOn || sortedDevices.any { categorizeOutputType(it.type) == "bluetooth" } -> "bluetooth"
            else -> "speaker"
        }

        for (dev in sortedDevices) {
            val cat = categorizeOutputType(dev.type)
            val name = friendlyDeviceName(dev, cat)
            val dedupKey = "$cat:${name.lowercase()}"
            if (!seenKeys.add(dedupKey)) continue

            val isActive = when {
                activeIds.isNotEmpty() -> activeIds.contains(dev.id)
                routerActiveCategory != null -> cat == routerActiveCategory
                else -> cat == fallbackActiveCat && activeDeviceId == -1
            }

            if (isActive && activeDeviceId == -1) {
                activeDeviceId = dev.id
                activeDeviceName = if (routerActiveName != null &&
                    routerActiveName.isNotEmpty() &&
                    cat == "bluetooth" &&
                    name == "TWS / Bluetooth"
                ) {
                    routerActiveName
                } else {
                    name
                }
                activeCategory = cat
            }

            val maxRate = try {
                dev.sampleRates?.maxOrNull() ?: 48000
            } catch (_: Exception) {
                48000
            }

            resultList.add(
                mapOf(
                    "id" to dev.id,
                    "name" to name,
                    "category" to cat,
                    "isActive" to isActive,
                    "maxSampleRate" to maxRate,
                )
            )
        }

        // Ensure Speaker Ponsel always exists in the list even on exotic ROMs
        if (resultList.none { it["category"] == "speaker" }) {
            val spkActive = activeDeviceId == -1
            if (spkActive) {
                activeDeviceName = "Speaker Ponsel"
                activeCategory = "speaker"
            }
            resultList.add(
                mapOf(
                    "id" to 0,
                    "name" to "Speaker Ponsel",
                    "category" to "speaker",
                    "isActive" to spkActive,
                    "maxSampleRate" to 48000,
                )
            )
        }

        return mapOf(
            "devices" to resultList,
            "activeDeviceId" to activeDeviceId,
            "activeDeviceName" to activeDeviceName,
            "activeCategory" to activeCategory,
            "volume" to volRatio,
            "currentVolume" to curVol,
            "maxVolume" to maxVol,
        )
    }

    private fun applyMediaVolume(volumeRatio: Double): Map<String, Any> {
        try {
            val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            if (am != null) {
                val maxVol = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC).coerceAtLeast(1)
                val target = Math.round(volumeRatio * maxVol).toInt().coerceIn(0, maxVol)
                am.setStreamVolume(AudioManager.STREAM_MUSIC, target, 0)
            }
        } catch (_: Exception) {}
        return queryAudioOutputState()
    }

    private fun launchSystemMediaOutputSwitcher(): Map<String, Any> {
        // Tier 1: Official Android 14+ (API 34+) MediaRouter2 System Output Switcher
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            try {
                val router = MediaRouter2.getInstance(this)
                if (router.showSystemOutputSwitcher()) {
                    return mapOf("opened" to true, "mode" to "system_switcher")
                }
            } catch (_: Exception) {}
        }

        // Tier 2: Official AndroidX MediaRouter SystemOutputSwitcherDialogController (Android 11-15)
        // Unlike raw SystemUI broadcasts (which OEMs silently drop), this returns true ONLY when
        // Android actually resolves & launches a working output switcher dialog!
        try {
            if (SystemOutputSwitcherDialogController.showDialog(this)) {
                return mapOf("opened" to true, "mode" to "system_switcher")
            }
        } catch (_: Exception) {}

        // Tier 3: Android 10+ Interactive System Volume & Output Panel (always shows visible UI!)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            try {
                val panelIntent = Intent(Settings.Panel.ACTION_VOLUME).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                startActivity(panelIntent)
                return mapOf("opened" to true, "mode" to "volume_panel")
            } catch (_: Exception) {}
        }

        // Tier 4: Bluetooth Settings fallback
        return try {
            startActivity(Intent(Settings.ACTION_BLUETOOTH_SETTINGS).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            })
            mapOf("opened" to true, "mode" to "bluetooth_settings")
        } catch (_: Exception) {
            mapOf("opened" to false, "mode" to "none")
        }
    }

    override fun onDestroy() {
        try {
            val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            audioDeviceCallback?.let { am?.unregisterAudioDeviceCallback(it) }
        } catch (_: Exception) {}
        audioDeviceCallback = null
        audioOutputChannel = null
        destroySpeechRecognizer()
        methodChannel = null
        releaseEffects()
        super.onDestroy()
    }
}
