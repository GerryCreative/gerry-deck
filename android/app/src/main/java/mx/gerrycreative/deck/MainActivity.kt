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
                o.put("version", "3.8")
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
    override fun onDestroy() { DeckLauncher.activityForeground = false; tts?.stop(); tts?.shutdown(); super.onDestroy() }

    private lateinit var web: WebView
    private var fellBack = false
    private val localUrl = "http://127.0.0.1:8766/"
    private val fallbackUrl = "https://gerrycreative.github.io/phonebox-muse/deck.html?sim=1"

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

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
        if (KioskPrefs.enabled(this)) DeckLauncher.startService(this)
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
