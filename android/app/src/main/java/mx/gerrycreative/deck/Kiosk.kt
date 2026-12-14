package mx.gerrycreative.deck

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.app.AlarmManager
import android.os.SystemClock

object KioskPrefs {
    private const val PREFS = "deck_kiosk"
    private const val KEY = "anchored"
    // Anclado por defecto: Gerry quiere que el deck quede fijo en el cel viejo.
    fun enabled(ctx: Context): Boolean =
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getBoolean(KEY, true)
    fun setEnabled(ctx: Context, on: Boolean) {
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putBoolean(KEY, on).apply()
    }
}

object DeckLauncher {
    @Volatile var serviceRunning = false
    @Volatile var activityForeground = false
    @Volatile var permissionFlowUntil = 0L
    fun permissionFlowActive(): Boolean = System.currentTimeMillis() < permissionFlowUntil
    fun launch(ctx: Context) {
        try {
            val i = Intent(ctx, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)
            }
            ctx.startActivity(i)
        } catch (e: Exception) { }
    }
    fun startService(ctx: Context) {
        try {
            val i = Intent(ctx, DeckForegroundService::class.java)
            if (Build.VERSION.SDK_INT >= 26) ctx.startForegroundService(i) else ctx.startService(i)
        } catch (e: Exception) { }
    }
}

class DeckForegroundService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private var wakeLock: PowerManager.WakeLock? = null
    private var unlockReceiver: BroadcastReceiver? = null
    private val watchdog = object : Runnable {
        override fun run() {
            if (!KioskPrefs.enabled(this@DeckForegroundService)) { stopSelf(); return }
            if (!DeckLauncher.activityForeground && !DeckLauncher.permissionFlowActive()) {
                // Relanza el deck si PhoneBox u otra app quedo al frente o si se cerro.
                DeckLauncher.launch(this@DeckForegroundService)
                notifyFullScreen()
            }
            handler.postDelayed(this, 3000)
        }
    }
    override fun onBind(intent: Intent?): IBinder? = null
    override fun onCreate() {
        super.onCreate()
        DeckLauncher.serviceRunning = true
        startForeground(41, buildNotification(false))
        try {
            val pm = getSystemService(POWER_SERVICE) as PowerManager
            wakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "GerryDeck:anchored")
            wakeLock?.setReferenceCounted(false)
            wakeLock?.acquire()
        } catch (e: Exception) { }
        // Al desbloquear / encender pantalla, volver al frente.
        unlockReceiver = object : BroadcastReceiver() {
            override fun onReceive(c: Context, i: Intent) {
                if (KioskPrefs.enabled(c) && !DeckLauncher.permissionFlowActive()) handler.postDelayed({ DeckLauncher.launch(c) }, 600)
            }
        }
        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_USER_PRESENT)
            addAction(Intent.ACTION_SCREEN_ON)
        }
        try {
            if (Build.VERSION.SDK_INT >= 33) registerReceiver(unlockReceiver, filter, RECEIVER_NOT_EXPORTED)
            else registerReceiver(unlockReceiver, filter)
        } catch (e: Exception) { }
        handler.postDelayed(watchdog, 3000)
    }
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (!KioskPrefs.enabled(this)) { stopSelf(); return START_NOT_STICKY }
        return START_STICKY
    }
    override fun onTaskRemoved(rootIntent: Intent?) {
        super.onTaskRemoved(rootIntent)
        if (KioskPrefs.enabled(this)) scheduleRestart()
    }
    private fun scheduleRestart() {
        try {
            val am = getSystemService(ALARM_SERVICE) as AlarmManager
            val pi = PendingIntent.getService(this, 42, Intent(this, DeckForegroundService::class.java),
                PendingIntent.FLAG_UPDATE_CURRENT or if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0)
            am.set(AlarmManager.ELAPSED_REALTIME_WAKEUP, SystemClock.elapsedRealtime() + 2000, pi)
        } catch (e: Exception) { }
    }
    override fun onDestroy() {
        DeckLauncher.serviceRunning = false
        if (KioskPrefs.enabled(this)) scheduleRestart()
        handler.removeCallbacks(watchdog)
        try { unlockReceiver?.let { unregisterReceiver(it) } } catch (e: Exception) { }
        try { if (wakeLock?.isHeld == true) wakeLock?.release() } catch (e: Exception) { }
        super.onDestroy()
        // Si el sistema lo mata y sigue anclado, reprogramar arranque.
        if (KioskPrefs.enabled(this)) handler.postDelayed({ DeckLauncher.startService(this) }, 2000)
    }
    private fun pendingLaunch(): PendingIntent {
        val i = Intent(this, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0
        return PendingIntent.getActivity(this, 41, i, flags)
    }
    private fun buildNotification(fullScreen: Boolean): Notification {
        val nm = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 26) {
            nm.createNotificationChannel(NotificationChannel("deck_anchored", "Gerry Deck anclado", NotificationManager.IMPORTANCE_LOW))
        }
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, "deck_anchored") else Notification.Builder(this)
        b.setContentTitle("Gerry Deck anclado")
            .setContentText("El deck se mantiene al frente en este telefono.")
            .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .setContentIntent(pendingLaunch())
            .setOngoing(true)
        if (fullScreen) b.setFullScreenIntent(pendingLaunch(), true)
        return b.build()
    }
    private fun notifyFullScreen() {
        try {
            val nm = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
            nm.notify(41, buildNotification(true))
        } catch (e: Exception) { }
    }
}

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        if (!KioskPrefs.enabled(ctx)) return
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_USER_PRESENT, "android.intent.action.QUICKBOOT_POWERON" -> {
                DeckLauncher.startService(ctx)
                DeckLauncher.launch(ctx)
            }
        }
    }
}
