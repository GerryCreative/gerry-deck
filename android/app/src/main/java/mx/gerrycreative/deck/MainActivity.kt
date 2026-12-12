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

class MainActivity : Activity() {
    private lateinit var web: WebView
    private var fellBack = false
    private val localUrl = "http://127.0.0.1:8766/"
    private val fallbackUrl = "https://gerrycreative.github.io/phonebox-muse/deck.html?sim=1"

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        @Suppress("DEPRECATION")
        window.decorView.systemUiVisibility = (View.SYSTEM_UI_FLAG_FULLSCREEN
            or View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY)

        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 1)
        }

        web = WebView(this)
        web.settings.javaScriptEnabled = true
        web.settings.domStorageEnabled = true
        web.settings.mediaPlaybackRequiresUserGesture = false
        web.settings.cacheMode = WebSettings.LOAD_NO_CACHE
        web.settings.allowFileAccess = true
        web.webChromeClient = object : WebChromeClient() {
            override fun onPermissionRequest(request: PermissionRequest) {
                runOnUiThread { request.grant(request.resources) }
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
