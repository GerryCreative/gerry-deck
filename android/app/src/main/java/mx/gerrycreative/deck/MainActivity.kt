package mx.gerrycreative.deck

import android.Manifest
import android.app.Activity
import android.content.pm.ActivityInfo
import android.content.pm.PackageManager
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
import android.speech.tts.TextToSpeech
import android.speech.tts.Voice
import java.util.Locale

class MainActivity : Activity(), TextToSpeech.OnInitListener {
    private var tts: TextToSpeech? = null
    private var ttsReady = false
    inner class MuseTTS {
        @JavascriptInterface fun speak(text: String, rate: Double, pitch: Double) {
            runOnUiThread {
                val engine = tts ?: return@runOnUiThread
                engine.setSpeechRate(rate.toFloat().coerceIn(0.7f, 1.3f))
                engine.setPitch(pitch.toFloat().coerceIn(0.8f, 1.4f))
                engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, "muse")
            }
        }
        @JavascriptInterface fun stop() { runOnUiThread { tts?.stop() } }
        @JavascriptInterface fun ready(): Boolean = ttsReady
    }

    inner class MuseCamera {
        @JavascriptInterface fun requestPermission() {
            runOnUiThread {
                if (checkSelfPermission(Manifest.permission.CAMERA) != PackageManager.PERMISSION_GRANTED) {
                    requestPermissions(arrayOf(Manifest.permission.CAMERA), 2)
                }
            }
        }
        @JavascriptInterface fun hasPermission(): Boolean =
            checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED
    }
    override fun onInit(status: Int) {
        if (status != TextToSpeech.SUCCESS) return
        val engine = tts ?: return
        val mx = Locale("es", "MX")
        var result = engine.setLanguage(mx)
        if (result == TextToSpeech.LANG_MISSING_DATA || result == TextToSpeech.LANG_NOT_SUPPORTED) {
            engine.setLanguage(Locale("es", "ES"))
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
        ttsReady = true
    }
    override fun onDestroy() { tts?.stop(); tts?.shutdown(); super.onDestroy() }

    private lateinit var web: WebView
    private var fellBack = false
    private val localUrl = "http://127.0.0.1:8766/"
    private val fallbackUrl = "https://gerrycreative.github.io/phonebox-muse/deck.html?sim=1"

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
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

        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 1)
        }

        tts = TextToSpeech(this, this)
        web = WebView(this)
        web.addJavascriptInterface(MuseTTS(), "MuseTTS")
        web.addJavascriptInterface(MuseCamera(), "MuseCamera")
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
                    if (origin.startsWith("http://127.0.0.1:8766")) {
                        request.grant(request.resources)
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
                    view.loadUrl(fallbackUrl)
                }
            }
            @Deprecated("deprecated")
            override fun onReceivedError(view: WebView, errorCode: Int, description: String?, failingUrl: String?) {
                if (!fellBack && failingUrl != null && failingUrl.startsWith(localUrl)) {
                    fellBack = true
                    view.loadUrl(fallbackUrl)
                }
            }
        }
        setContentView(web)
        web.loadUrl(localUrl)
        // Si el agente no responde en 6s y la pagina sigue en blanco, cae a simulacion
        Handler(Looper.getMainLooper()).postDelayed({
            if (!fellBack && (web.url == null || web.progress < 30)) {
                fellBack = true
                web.loadUrl(fallbackUrl)
            }
        }, 6000)
    }

    override fun onBackPressed() {
        if (web.canGoBack()) web.goBack() else web.loadUrl(if (fellBack) fallbackUrl else localUrl)
    }
}
