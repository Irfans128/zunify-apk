package com.fannz.zunify.system

import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

/**
 * Pure Native Android SpeechRecognizer controller with live RMS waveform feedback
 * and multilingual Indonesian/English/Japanese/Korean recognition.
 */
class VoiceSearchManager(private val context: Context) {

    data class VoiceState(
        val isListening: Boolean = false,
        val isProcessing: Boolean = false,
        val rmsDb: Float = 0f,
        val partialText: String = "",
        val finalResult: String? = null,
        val errorMessage: String? = null
    )

    private val mainHandler = Handler(Looper.getMainLooper())
    private var recognizer: SpeechRecognizer? = null
    private var lastPartial = ""

    private val _state = MutableStateFlow(VoiceState())
    val state: StateFlow<VoiceState> = _state.asStateFlow()

    fun start(languageTag: String = "auto") {
        mainHandler.post {
            stopInternal()
            lastPartial = ""
            if (!SpeechRecognizer.isRecognitionAvailable(context)) {
                _state.value = VoiceState(errorMessage = "Layanan suara belum tersedia di perangkat ini.")
                return@post
            }
            _state.value = VoiceState(isListening = true)
            try {
                val sr = SpeechRecognizer.createSpeechRecognizer(context)
                recognizer = sr
                sr.setRecognitionListener(object : RecognitionListener {
                    override fun onReadyForSpeech(params: Bundle?) {
                        _state.value = _state.value.copy(isListening = true, errorMessage = null)
                    }

                    override fun onBeginningOfSpeech() {}

                    override fun onRmsChanged(rmsdB: Float) {
                        _state.value = _state.value.copy(rmsDb = rmsdB.coerceIn(0f, 12f))
                    }

                    override fun onBufferReceived(buffer: ByteArray?) {}

                    override fun onEndOfSpeech() {
                        _state.value = _state.value.copy(isListening = false, isProcessing = true)
                    }

                    override fun onPartialResults(partialResults: Bundle?) {
                        val txt = partialResults?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                            ?.firstOrNull { it.isNotBlank() }?.trim().orEmpty()
                        if (txt.isNotEmpty()) {
                            lastPartial = txt
                            _state.value = _state.value.copy(partialText = txt)
                        }
                    }

                    override fun onResults(results: Bundle?) {
                        val best = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                            ?.firstOrNull { it.isNotBlank() }?.trim()
                            ?: lastPartial.trim()
                        _state.value = if (best.isNotEmpty()) {
                            VoiceState(finalResult = best)
                        } else {
                            VoiceState(errorMessage = "Suara kurang jelas, coba ucapkan lagi.")
                        }
                    }

                    override fun onError(error: Int) {
                        if ((error == SpeechRecognizer.ERROR_NO_MATCH || error == SpeechRecognizer.ERROR_SPEECH_TIMEOUT) &&
                            lastPartial.isNotBlank()
                        ) {
                            val fb = lastPartial.trim()
                            lastPartial = ""
                            _state.value = VoiceState(finalResult = fb)
                        } else {
                            _state.value = VoiceState(errorMessage = "Tidak dapat mengenali suara, coba lagi.")
                        }
                    }

                    override fun onEvent(eventType: Int, params: Bundle?) {}
                })

                val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                    putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_WEB_SEARCH)
                    putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                    putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 5)
                    putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, context.packageName)
                    putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS, 850L)
                    putStringArrayListExtra(
                        "android.speech.extra.EXTRA_ADDITIONAL_LANGUAGES",
                        arrayListOf("id-ID", "en-US", "ja-JP", "ko-KR")
                    )
                    if (languageTag != "auto" && languageTag.isNotBlank()) {
                        putExtra(RecognizerIntent.EXTRA_LANGUAGE, languageTag)
                        putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, languageTag)
                    } else {
                        putExtra("android.speech.extra.ENABLE_MULTILANG", true)
                    }
                }
                sr.startListening(intent)
            } catch (e: Exception) {
                _state.value = VoiceState(errorMessage = e.message ?: "Voice search gagal dimulai.")
            }
        }
    }

    fun stop() {
        mainHandler.post {
            stopInternal()
            _state.value = VoiceState()
        }
    }

    fun consumeResult() {
        _state.value = VoiceState()
    }

    private fun stopInternal() {
        runCatching { recognizer?.cancel() }
        runCatching { recognizer?.destroy() }
        recognizer = null
    }
}
