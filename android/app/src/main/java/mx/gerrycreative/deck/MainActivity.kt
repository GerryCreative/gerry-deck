package mx.gerrycreative.deck

import android.Manifest
import android.app.Activity
import android.app.ActivityManager
import android.app.role.RoleManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.os.PowerManager
import org.json.JSONObject
import android.content.pm.ActivityInfo
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.util.Base64
import java.io.File
import java.io.FileOutputStream
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.View
import android.view.WindowManager
import android.webkit.PermissionRequest
import android.webkit.WebChromeClient
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import android.webkit.JavascriptInterface
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.speech.tts.Voice
import java.util.Locale

class MainActivity : Activity(), TextToSpeech.OnInitListener {
    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var ttsLastError = ""
    private var audioFocusRequest: AudioFocusRequest? = null
    private var kokoroPlayer: MediaPlayer? = null
    private var kokoroPlaying = false
    private var kokoroLastError = ""
    inner class MuseTTS {
        @JavascriptInterface fun speak(text: String, rate: Double, pitch: Double) { speak(text, rate, pitch, 0.8) }
        @JavascriptInterface fun speak(text: String, rate: Double, pitch: Double, volume: Double) {
            runOnUiThread {
                pauseNativeSpeechForTts()
                ensureMediaVolumeAndFocus()
                val engine = tts
                if (engine == null || !ttsReady) {
                    ttsLastError = if (engine == null) "motor Android no creado" else "motor Android no listo"
                    notifySpeech("window.onNativeTtsError && window.onNativeTtsError('" + ttsLastError + "')")
                    return@runOnUiThread
                }
                engine.setSpeechRate(rate.toFloat().coerceIn(0.7f, 1.3f))
                engine.setPitch(pitch.toFloat().coerceIn(0.8f, 1.4f))
                val params = android.os.Bundle()
                params.putFloat(TextToSpeech.Engine.KEY_PARAM_VOLUME, volume.toFloat().coerceIn(0.3f, 1.0f))
                params.putInt(TextToSpeech.Engine.KEY_PARAM_STREAM, AudioManager.STREAM_MUSIC)
                val result = engine.speak(text, TextToSpeech.QUEUE_FLUSH, params, "muse")
                if (result == TextToSpeech.ERROR) {
                    ttsLastError = "Android rechazó hablar (speak ERROR)"
                    notifySpeech("window.onNativeTtsError && window.onNativeTtsError('" + ttsLastError + "')")
                } else ttsLastError = ""
            }
        }
        @JavascriptInterface fun playWavBase64(base64: String, volume: Double): Boolean {
            runOnUiThread {
                pauseNativeSpeechForTts()
                ensureMediaVolumeAndFocus()
                try {
                    stopKokoroPlayer()
                    val bytes = Base64.decode(base64, Base64.DEFAULT)
                    if (bytes.size < 1000) throw IllegalArgumentException("WAV Kokoro demasiado corto: " + bytes.size + " bytes")
                    val file = File(cacheDir, "kokoro-voice.wav")
                    FileOutputStream(file).use { it.write(bytes) }
                    val player = MediaPlayer()
                    kokoroPlayer = player
                    player.setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_MEDIA)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                            .build()
                    )
                    val v = volume.toFloat().coerceIn(0.3f, 1.0f)
                    player.setVolume(v, v)
                    player.setDataSource(file.absolutePath)
                    player.setOnPreparedListener {
                        try {
                            it.start()
                            kokoroPlaying = true
                            kokoroLastError = ""
                            notifySpeech("window.onKokoroAudioStarted && window.onKokoroAudioStarted()")
                        } catch (e: Exception) {
                            kokoroPlaying = false
                            kokoroLastError = "Kokoro no arranco en el telefono: " + (e.message ?: "error")
                            notifySpeech("window.onKokoroAudioError && window.onKokoroAudioError(" + jsQuote(kokoroLastError) + ")")
                        }
                    }
                    player.setOnCompletionListener {
                        kokoroPlaying = false
                        speechHandler.postDelayed({ speechPausedForTts = false }, 1000)
                        notifySpeech("window.onKokoroAudioDone && window.onKokoroAudioDone()")
                        stopKokoroPlayer()
                    }
                    player.setOnErrorListener { _, what, extra ->
                        kokoroPlaying = false
                        kokoroLastError = "MediaPlayer Kokoro error what=" + what + " extra=" + extra
                        speechHandler.postDelayed({ speechPausedForTts = false }, 1000)
                        notifySpeech("window.onKokoroAudioError && window.onKokoroAudioError(" + jsQuote(kokoroLastError) + ")")
                        stopKokoroPlayer()
                        true
                    }
                    player.prepareAsync()
                } catch (e: Exception) {
                    kokoroPlaying = false
                    kokoroLastError = "Kokoro WAV no sono en el telefono: " + (e.message ?: "error")
                    notifySpeech("window.onKokoroAudioError && window.onKokoroAudioError(" + jsQuote(kokoroLastError) + ")")
                }
            }
            return true
        }
        @JavascriptInterface fun stop() { runOnUiThread { try { tts?.stop() } catch (_: Exception) { }; stopKokoroPlayer() } }
        @JavascriptInterface fun ready(): Boolean = ttsReady
        @JavascriptInterface fun status(): String {
            val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            val max = am?.getStreamMaxVolume(AudioManager.STREAM_MUSIC) ?: 0
            val vol = am?.getStreamVolume(AudioManager.STREAM_MUSIC) ?: 0
            return JSONObject().put("ready", ttsReady).put("error", ttsLastError)
                .put("mediaVolume", vol).put("mediaMax", max)
                .put("muted", vol == 0).put("ringerMode", am?.ringerMode ?: -1)
                .put("speakerphone", am?.isSpeakerphoneOn ?: false)
                .put("wiredHeadset", am?.isWiredHeadsetOn ?: false)
                .put("bluetooth", am?.isBluetoothA2dpOn ?: false)
                .put("engine", try { tts?.defaultEngine ?: "" } catch (e: Exception) { "" })
                .put("kokoroPlaying", kokoroPlaying).put("kokoroError", kokoroLastError)
                .put("route", when {
                    am?.isBluetoothA2dpOn == true -> "Bluetooth"
                    am?.isWiredHeadsetOn == true -> "audifonos con cable"
                    else -> "altavoz del telefono"
                }).toString()
        }
        @JavascriptInterface fun ensureVolume(): String { ensureMediaVolumeAndFocus(); return status() }
    }
    private fun stopKokoroPlayer() {
        try { kokoroPlayer?.stop() } catch (_: Exception) { }
        try { kokoroPlayer?.release() } catch (_: Exception) { }
        kokoroPlayer = null
        kokoroPlaying = false
    }
    private fun ensureMediaVolumeAndFocus() {
        try {
            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val max = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
            val vol = am.getStreamVolume(AudioManager.STREAM_MUSIC)
            if (max > 0 && vol < max * 0.4) {
                am.setStreamVolume(AudioManager.STREAM_MUSIC, kotlin.math.ceil(max * 0.6).toInt().coerceAtLeast(1), 0)
            }
            try {
                am.mode = AudioManager.MODE_NORMAL
                if (!am.isWiredHeadsetOn && !am.isBluetoothA2dpOn) am.isSpeakerphoneOn = true
            } catch (e: Exception) { }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val attrs = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build()
                val req = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
                    .setAudioAttributes(attrs).build()
                audioFocusRequest = req
                am.requestAudioFocus(req)
            } else {
                @Suppress("DEPRECATION")
                am.requestAudioFocus(null, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
            }
        } catch (e: Exception) { ttsLastError = "volumen/foco audio: " + (e.message ?: "error") }
    }

    inner class MuseCamera {
        @JavascriptInterface fun requestPermission() {
            runOnUiThread {
                if (checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) {
                    notifyCameraPermission(true)
                } else {
                    // Solo CAMERA, sola: salir temporalmente del lock task y pausar el
                    // watchdog para que Android sí pueda mostrar el diálogo.
                    DeckLauncher.permissionFlowUntil = System.currentTimeMillis() + 60000
                    try { stopLockTask() } catch (e: Exception) { }
                    pinAttempted = false
                    Handler(Looper.getMainLooper()).postDelayed({
                        try { requestPermissions(arrayOf(Manifest.permission.CAMERA), 22) }
                        catch (e: Exception) { notifyCameraPermission(false) }
                    }, 700)
                }
            }
        }
        @JavascriptInterface fun requestMicPermission() {
            runOnUiThread {
                if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
                    DeckLauncher.permissionFlowUntil = System.currentTimeMillis() + 60000
                    try { stopLockTask() } catch (e: Exception) { }
                    pinAttempted = false
                    Handler(Looper.getMainLooper()).postDelayed({
                        try { requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 23) } catch (e: Exception) { }
                    }, 700)
                }
            }
        }
        @JavascriptInterface fun hasPermission(): Boolean =
            checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED
        @JavascriptInterface fun openAppSettings() {
            runOnUiThread {
                DeckLauncher.permissionFlowUntil = System.currentTimeMillis() + 120000
                try { stopLockTask() } catch (e: Exception) { }
                pinAttempted = false
                try {
                    val i = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + packageName))
                    i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    startActivity(i)
                } catch (e: Exception) {
                    try { startActivity(Intent(Settings.ACTION_SETTINGS)) } catch (_: Exception) { }
                }
            }
        }
    }


    // ===== Reconocimiento nativo Android v4.4 (wake sin WebView) =====
    private var speechRecognizer: SpeechRecognizer? = null
    private var speechMode: String = "wake"
    private var speechMaxRms: Float = -10f
    private var speechContinuous: Boolean = false
    private var speechWanted: Boolean = false
    private var speechPausedForTts: Boolean = false
    private var speechRestart: Runnable? = null
    private var speechDeadline: Runnable? = null
    private val speechHandler = Handler(Looper.getMainLooper())
    private var lastPartialText: String = ""
    private var lastPartialAt: Long = 0L
    private var lastFinalText: String = ""
    private var lastFinalAt: Long = 0L

    inner class MuseSpeech {
        @JavascriptInterface fun isAvailable(): Boolean = SpeechRecognizer.isRecognitionAvailable(this@MainActivity)
        @JavascriptInterface fun hasPermission(): Boolean =
            checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
        @JavascriptInterface fun requestPermission() { requestMicPermissionNative() }
        @JavascriptInterface fun start(mode: String, continuous: Boolean): Boolean {
            runOnUiThread { startNativeSpeech(mode, continuous) }
            return true
        }
        @JavascriptInterface fun stop() { runOnUiThread { stopNativeSpeech() } }
        @JavascriptInterface fun pauseForTts() { runOnUiThread { pauseNativeSpeechForTts() } }
        @JavascriptInterface fun resumeAfterTts() { runOnUiThread { speechPausedForTts = false; if (speechWanted) scheduleSpeechRestart(1000) } }
        @JavascriptInterface fun version(): String = "4.8"
    }

    private fun jsQuote(v: String): String = JSONObject.quote(v)
    private fun notifySpeech(js: String) {
        runOnUiThread {
            try { if (::web.isInitialized) web.evaluateJavascript(js, null) } catch (e: Exception) { }
        }
    }
    private fun requestMicPermissionNative() {
        runOnUiThread {
            if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) {
                notifySpeech("window.onNativeSpeechPermission && window.onNativeSpeechPermission(true)")
            } else {
                DeckLauncher.permissionFlowUntil = System.currentTimeMillis() + 60000
                try { stopLockTask() } catch (e: Exception) { }
                pinAttempted = false
                Handler(Looper.getMainLooper()).postDelayed({
                    try { requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 23) }
                    catch (e: Exception) { notifySpeech("window.onNativeSpeechPermission && window.onNativeSpeechPermission(false)") }
                }, 700)
            }
        }
    }
    private fun pauseNativeSpeechForTts() {
        speechDeadline?.let { speechHandler.removeCallbacks(it) }
        speechPausedForTts = true
        speechRestart?.let { speechHandler.removeCallbacks(it) }
        try { speechRecognizer?.cancel() } catch (e: Exception) { }
        try { speechRecognizer?.destroy() } catch (e: Exception) { }
        speechRecognizer = null
    }
    private fun scheduleSpeechRestart(delayMs: Long) {
        speechRestart?.let { speechHandler.removeCallbacks(it) }
        if (!speechWanted || !speechContinuous || speechPausedForTts) return
        val r = Runnable { if (speechWanted && speechContinuous && !speechPausedForTts) startNativeSpeech(speechMode, true) }
        speechRestart = r
        speechHandler.postDelayed(r, delayMs)
    }
    private fun stopNativeSpeech() {
        speechDeadline?.let { speechHandler.removeCallbacks(it) }
        speechWanted = false
        speechContinuous = false
        speechRestart?.let { speechHandler.removeCallbacks(it) }
        try { speechRecognizer?.cancel() } catch (e: Exception) { }
        try { speechRecognizer?.destroy() } catch (e: Exception) { }
        speechRecognizer = null
    }
    private fun startNativeSpeech(mode: String, continuous: Boolean) {
        if (speechPausedForTts) return
        speechMode = mode
        speechMaxRms = -10f
        speechContinuous = continuous
        speechWanted = true
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            notifySpeech("window.onNativeSpeechError && window.onNativeSpeechError('sin_permiso_microfono',${jsQuote(mode)})")
            requestMicPermissionNative()
            return
        }
        if (!SpeechRecognizer.isRecognitionAvailable(this)) {
            notifySpeech("window.onNativeSpeechError && window.onNativeSpeechError('reconocimiento_no_disponible',${jsQuote(mode)})")
            return
        }
        try { speechRecognizer?.destroy() } catch (e: Exception) { }
        val rec = SpeechRecognizer.createSpeechRecognizer(this)
        speechRecognizer = rec
        rec.setRecognitionListener(object : RecognitionListener {
            override fun onReadyForSpeech(params: Bundle?) {
                notifySpeech("window.onNativeSpeechStatus && window.onNativeSpeechStatus('escuchando',${jsQuote(speechMode)})")
            }
            override fun onBeginningOfSpeech() {
                notifySpeech("window.onNativeSpeechStatus && window.onNativeSpeechStatus('hablando',${jsQuote(speechMode)})")
            }
            override fun onRmsChanged(rmsdB: Float) { if(rmsdB>speechMaxRms)speechMaxRms=rmsdB }
            override fun onBufferReceived(buffer: ByteArray?) { }
            override fun onEndOfSpeech() { }
            override fun onError(error: Int) {
                speechDeadline?.let { speechHandler.removeCallbacks(it) }
                val name = when (error) {
                    SpeechRecognizer.ERROR_NO_MATCH -> "sin_coincidencia"
                    SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "silencio"
                    SpeechRecognizer.ERROR_RECOGNIZER_BUSY -> "ocupado"
                    SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "sin_permiso_microfono"
                    SpeechRecognizer.ERROR_NETWORK, SpeechRecognizer.ERROR_NETWORK_TIMEOUT -> "red"
                    SpeechRecognizer.ERROR_AUDIO -> "audio"
                    else -> "error_" + error
                }
                notifySpeech("window.onNativeSpeechError && window.onNativeSpeechError(${jsQuote(name)},${jsQuote(speechMode)})")
                if (speechContinuous && speechWanted) {
                    scheduleSpeechRestart(if (error == SpeechRecognizer.ERROR_RECOGNIZER_BUSY) 1400 else 700)
                }
            }
            override fun onResults(results: Bundle?) {
                speechDeadline?.let { speechHandler.removeCallbacks(it) }
                val texts = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                val text = texts?.firstOrNull { it.lowercase().contains("muse") } ?: texts?.firstOrNull() ?: ""
                val now = System.currentTimeMillis()
                if (text.isNotBlank() && !(text.equals(lastFinalText, true) && now - lastFinalAt < 4000)) {
                    lastFinalText = text; lastFinalAt = now; lastPartialText = ""
                    notifySpeech("window.onNativeSpeechResult && window.onNativeSpeechResult(${jsQuote(text)},${jsQuote(speechMode)},false,$speechMaxRms)")
                }
                if (speechContinuous && speechWanted) scheduleSpeechRestart(450)
            }
            override fun onPartialResults(partialResults: Bundle?) {
                val texts = partialResults?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                val text = texts?.firstOrNull { it.lowercase().contains("muse") } ?: texts?.firstOrNull() ?: ""
                val now = System.currentTimeMillis()
                if (text.isNotBlank() && !text.equals(lastPartialText, true) && now - lastPartialAt >= 350) {
                    lastPartialText = text; lastPartialAt = now
                    notifySpeech("window.onNativeSpeechResult && window.onNativeSpeechResult(${jsQuote(text)},${jsQuote(speechMode)},true)")
                }
            }
            override fun onEvent(eventType: Int, params: Bundle?) { }
        })
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "es-MX")
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, "es-MX")
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 3)
            putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, packageName)
            putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS, 1800L)
            putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_POSSIBLY_COMPLETE_SILENCE_LENGTH_MILLIS, 1200L)
            putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_MINIMUM_LENGTH_MILLIS, 800L)
        }
        speechDeadline?.let { speechHandler.removeCallbacks(it) }
        val deadline = Runnable {
            if (speechWanted && !speechPausedForTts) {
                val partial = lastPartialText
                try { speechRecognizer?.cancel() } catch (e: Exception) { }
                if (partial.isNotBlank()) {
                    lastPartialText = ""
                    notifySpeech("window.onNativeSpeechResult && window.onNativeSpeechResult(${jsQuote(partial)},${jsQuote(speechMode)},false,$speechMaxRms)")
                } else {
                    notifySpeech("window.onNativeSpeechError && window.onNativeSpeechError('tiempo_maximo_8s',${jsQuote(speechMode)})")
                }
            }
        }
        speechDeadline = deadline
        speechHandler.postDelayed(deadline, 8000)
        try { rec.startListening(intent) }
        catch (e: Exception) {
            notifySpeech("window.onNativeSpeechError && window.onNativeSpeechError('no_pudo_iniciar',${jsQuote(speechMode)})")
            if (speechContinuous && speechWanted) scheduleSpeechRestart(1200)
        }
    }

    private fun notifyCameraPermission(granted: Boolean) {
        runOnUiThread {
            try {
                if (::web.isInitialized) {
                    web.evaluateJavascript("window.onCameraPermissionResult && window.onCameraPermissionResult($granted)", null)
                }
            } catch (e: Exception) { }
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 22 || requestCode == 2) {
            DeckLauncher.permissionFlowUntil = 0L
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            notifyCameraPermission(granted)
            Handler(Looper.getMainLooper()).postDelayed({ applyPinning() }, 900)
        }
        if (requestCode == 23) {
            DeckLauncher.permissionFlowUntil = 0L
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            notifySpeech("window.onNativeSpeechPermission && window.onNativeSpeechPermission($granted)")
            if (granted && speechWanted) Handler(Looper.getMainLooper()).postDelayed({ startNativeSpeech(speechMode, speechContinuous) }, 500)
            Handler(Looper.getMainLooper()).postDelayed({ applyPinning() }, 900)
        }
    }

    inner class MuseKiosk {
        @JavascriptInterface fun isEnabled(): Boolean = KioskPrefs.enabled(this@MainActivity)
        @JavascriptInterface fun setEnabled(on: Boolean) {
            runOnUiThread {
                KioskPrefs.setEnabled(this@MainActivity, on)
                if (on) {
                    if (Build.VERSION.SDK_INT >= 33 &&
                        checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 3)
                    }
                    DeckLauncher.startService(this@MainActivity)
                    pinAttempted = false
                    applyPinning()
                } else {
                    try { stopLockTask() } catch (e: Exception) { }
                    try { stopService(Intent(this@MainActivity, DeckForegroundService::class.java)) } catch (e: Exception) { }
                }
            }
        }

        @JavascriptInterface fun status(): String {
            val o = JSONObject()
            try {
                o.put("version", "4.4")
                o.put("enabled", KioskPrefs.enabled(this@MainActivity))
                o.put("service", DeckLauncher.serviceRunning)
                val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
                o.put("lockTask", am.lockTaskModeState != ActivityManager.LOCK_TASK_MODE_NONE)
                val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                o.put("batteryExempt", pm.isIgnoringBatteryOptimizations(packageName))
                var home = false
                if (Build.VERSION.SDK_INT >= 29) {
                    val rm = getSystemService(RoleManager::class.java)
                    home = rm != null && rm.isRoleHeld(RoleManager.ROLE_HOME)
                }
                o.put("home", home)
                o.put("notifications", Build.VERSION.SDK_INT < 33 ||
                    checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED)
                val prefs = getSharedPreferences("deck_kiosk", Context.MODE_PRIVATE)
                o.put("lastCrash", prefs.getString("last_crash", "") ?: "")
            } catch (e: Exception) { }
            return o.toString()
        }
        @JavascriptInterface fun openHomeSettings() {
            runOnUiThread {
                try {
                    if (Build.VERSION.SDK_INT >= 29) {
                        val rm = getSystemService(RoleManager::class.java)
                        if (rm != null && rm.isRoleAvailable(RoleManager.ROLE_HOME) && !rm.isRoleHeld(RoleManager.ROLE_HOME)) {
                            startActivityForResult(rm.createRequestRoleIntent(RoleManager.ROLE_HOME), 4)
                            return@runOnUiThread
                        }
                    }
                    startActivity(Intent(Settings.ACTION_HOME_SETTINGS))
                } catch (e: Exception) {
                    try { startActivity(Intent(Settings.ACTION_SETTINGS)) } catch (_: Exception) { }
                }
            }
        }
        @JavascriptInterface fun requestBatteryExemption() {
            runOnUiThread {
                try {
                    val i = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:" + packageName))
                    startActivity(i)
                } catch (e: Exception) { }
            }
        }
    }
    private var pinAttempted = false
    private fun applyPinning() {
        if (!KioskPrefs.enabled(this) || pinAttempted) return
        pinAttempted = true
        try {
            val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
            // Sin device owner esto es screen pinning: Android pide confirmacion una vez.
            if (am.lockTaskModeState == ActivityManager.LOCK_TASK_MODE_NONE) startLockTask()
        } catch (e: Exception) { }
    }
    override fun onInit(status: Int) {
        if (status != TextToSpeech.SUCCESS) { ttsReady = false; ttsLastError = "Android TTS no inicializó ($status)"; notifySpeech("window.onNativeTtsError && window.onNativeTtsError('" + ttsLastError + "')"); return }
        val engine = tts ?: return
        val mx = Locale("es", "MX")
        var result = engine.setLanguage(mx)
        if (result == TextToSpeech.LANG_MISSING_DATA || result == TextToSpeech.LANG_NOT_SUPPORTED) {
            result = engine.setLanguage(Locale("es", "ES"))
            if (result == TextToSpeech.LANG_MISSING_DATA || result == TextToSpeech.LANG_NOT_SUPPORTED) {
                result = engine.setLanguage(Locale.getDefault())
                ttsLastError = "voz español no instalada; uso idioma del teléfono"
            }
        }
        try {
            val femaleNames = listOf("female", "paulina", "sabina", "helena", "laura", "monica", "lucia", "sofia", "elena", "carmen")
            val voice: Voice? = engine.voices?.filter { it.locale.language == "es" }
                ?.sortedByDescending { v ->
                    var score = 0
                    if (v.locale.country == "MX") score += 40
                    if (femaleNames.any { v.name.lowercase().contains(it) }) score += 50
                    if (!v.isNetworkConnectionRequired) score += 5
                    score
                }?.firstOrNull()
            if (voice != null) engine.voice = voice
        } catch (e: Exception) { }
        engine.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(utteranceId: String?) { pauseNativeSpeechForTts(); notifySpeech("window.onNativeTtsStarted && window.onNativeTtsStarted()") }
            override fun onDone(utteranceId: String?) {
                speechHandler.postDelayed({ speechPausedForTts = false }, 1000)
                notifySpeech("window.onNativeTtsDone && window.onNativeTtsDone()")
            }
            @Deprecated("deprecated")
            override fun onError(utteranceId: String?) {
                speechHandler.postDelayed({ speechPausedForTts = false }, 1000)
                ttsLastError = "Android TTS error al hablar"
                notifySpeech("window.onNativeTtsError && window.onNativeTtsError('" + ttsLastError + "')")
            }
            override fun onError(utteranceId: String?, errorCode: Int) {
                speechHandler.postDelayed({ speechPausedForTts = false }, 1000)
                ttsLastError = "Android TTS error $errorCode"
                notifySpeech("window.onNativeTtsError && window.onNativeTtsError('" + ttsLastError + "')")
            }
        })
        ttsReady = true
    }
    override fun onResume() {
        super.onResume()
        DeckLauncher.activityForeground = true
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        if (KioskPrefs.enabled(this)) { DeckLauncher.startService(this); if (!DeckLauncher.permissionFlowActive()) applyPinning() }
    }
    override fun onPause() {
        DeckLauncher.activityForeground = false
        super.onPause()
    }
    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (KioskPrefs.enabled(this) && !DeckLauncher.permissionFlowActive()) {
            Handler(Looper.getMainLooper()).postDelayed({ if (!DeckLauncher.activityForeground && !DeckLauncher.permissionFlowActive()) DeckLauncher.launch(this) }, 800)
        }
    }
    override fun onDestroy() { DeckLauncher.activityForeground = false; stopNativeSpeech(); stopKokoroPlayer(); tts?.stop(); tts?.shutdown(); super.onDestroy() }

    private lateinit var web: WebView
    private var fellBack = false
    private val localUrl = "http://127.0.0.1:8766/"
    private val fallbackUrl = "https://gerrycreative.github.io/phonebox-muse/deck.html?sim=1"

    inner class MuseDeck {
        @JavascriptInterface
        fun saveWifi(ip: String, token: String) {
            if (ip.matches(Regex("""\d{1,3}(\.\d{1,3}){3}""")) && token.length >= 32) {
                getSharedPreferences("deck_wifi", Context.MODE_PRIVATE).edit()
                    .putString("ip", ip).putString("token", token).apply()
            }
        }
    }

    private fun wifiUrl(): String? {
        val prefs = getSharedPreferences("deck_wifi", Context.MODE_PRIVATE)
        val ip = prefs.getString("ip", null) ?: return null
        val token = prefs.getString("token", null) ?: return null
        return "http://$ip:8766/?token=$token"
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val model=(Build.MODEL+" "+Build.DEVICE).lowercase()
        val smallest=resources.configuration.smallestScreenWidthDp
        if(model.contains("d115")||smallest>=600){
            startActivity(Intent(this,TabletActivity::class.java));finish();return
        }

        // Crash recovery: guardar el error y relanzar servicio+deck.
        val prevHandler = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { t, e ->
            try {
                getSharedPreferences("deck_kiosk", Context.MODE_PRIVATE).edit()
                    .putString("last_crash", e.toString()).apply()
                if (KioskPrefs.enabled(this)) DeckLauncher.startService(this)
            } catch (_: Exception) { }
            prevHandler?.uncaughtException(t, e)
        }
        requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        if (android.os.Build.VERSION.SDK_INT >= 28) {
            window.attributes.layoutInDisplayCutoutMode =
                WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
        }
        window.setFlags(WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS, WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS)
        @Suppress("DEPRECATION")
        window.decorView.systemUiVisibility = (View.SYSTEM_UI_FLAG_FULLSCREEN
            or View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY)

        // Sin pedir permisos al arrancar: el lote micrófono/notificaciones tapaba
        // el diálogo de cámara. Cada permiso se pide solo, desde su botón.

        tts = TextToSpeech(this, this)
        web = WebView(this)
        web.addJavascriptInterface(MuseTTS(), "MuseTTS")
        web.addJavascriptInterface(MuseCamera(), "MuseCamera")
        web.addJavascriptInterface(MuseKiosk(), "MuseKiosk")
        web.addJavascriptInterface(MuseSpeech(), "MuseSpeech")
        web.addJavascriptInterface(MuseDeck(), "MuseDeck")
        web.settings.javaScriptEnabled = true
        web.settings.domStorageEnabled = true
        web.settings.mediaPlaybackRequiresUserGesture = false
        web.settings.cacheMode = WebSettings.LOAD_NO_CACHE
        web.settings.allowFileAccess = true
        web.webChromeClient = object : WebChromeClient() {
            override fun onPermissionRequest(request: PermissionRequest) {
                runOnUiThread {
                    // Cámara/micrófono solo para la página local del deck servida por el agente.
                    val origin = request.origin?.toString() ?: ""
                    if (origin.startsWith("http://127.0.0.1:8766") || origin.contains(":8766")) {
                        val allowed = request.resources.filter { res ->
                            when (res) {
                                PermissionRequest.RESOURCE_VIDEO_CAPTURE ->
                                    checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED
                                PermissionRequest.RESOURCE_AUDIO_CAPTURE ->
                                    checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
                                else -> false
                            }
                        }.toTypedArray()
                        if (allowed.isNotEmpty()) request.grant(allowed) else request.deny()
                    } else {
                        request.deny()
                    }
                }
            }
        }
        web.webViewClient = object : WebViewClient() {
            override fun onReceivedError(view: WebView, request: WebResourceRequest, error: WebResourceError) {
                if (request.isForMainFrame && !fellBack) {
                    fellBack = true
                    view.loadUrl(wifiUrl() ?: fallbackUrl)
                }
            }
            @Deprecated("deprecated")
            override fun onReceivedError(view: WebView, errorCode: Int, description: String?, failingUrl: String?) {
                if (!fellBack && failingUrl != null && failingUrl.startsWith(localUrl)) {
                    fellBack = true
                    view.loadUrl(wifiUrl() ?: fallbackUrl)
                }
            }
        }
        setContentView(web)
        if (KioskPrefs.enabled(this)) DeckLauncher.startService(this)
        web.loadUrl(localUrl)
        // Si el agente no responde en 6s y la pagina sigue en blanco, cae a simulacion
        Handler(Looper.getMainLooper()).postDelayed({
            if (!fellBack && (web.url == null || web.progress < 30)) {
                fellBack = true
                web.loadUrl(wifiUrl() ?: fallbackUrl)
            }
        }, 6000)
    }

    override fun onBackPressed() {
        if (web.canGoBack()) web.goBack() else web.loadUrl(if (fellBack) fallbackUrl else localUrl)
    }
}
