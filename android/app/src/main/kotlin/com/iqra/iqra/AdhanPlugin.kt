package com.iqra.iqra

import android.app.Activity
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** Canal `iqra/adhan` entre Flutter y el código nativo del Adhan. */
object AdhanPlugin {
    private const val CHANNEL = "iqra/adhan"
    private var channel: MethodChannel? = null
    private val main = Handler(Looper.getMainLooper())

    /** Trabajo pesado (JSON + ~140 alarmas) fuera del hilo de la interfaz: la app no se atasca al programar. */
    private val worker = java.util.concurrent.Executors.newSingleThreadExecutor()

    private var preview: MediaPlayer? = null
    private var previewFocus: AudioFocusRequest? = null
    private val previewListener = AudioManager.OnAudioFocusChangeListener { change ->
        if (change == AudioManager.AUDIOFOCUS_LOSS) stopPreview(null, false)
    }

    fun register(activity: Activity, engine: FlutterEngine) {
        val ch = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
        channel = ch
        val app = activity.applicationContext
        ch.setMethodCallHandler { call, result -> handle(app, call, result) }
    }

    fun unregister() {
        releasePreview(null)
        channel?.setMethodCallHandler(null)
        channel = null
    }

    /** Avisa a Flutter (si está abierto) de que hay respuestas nuevas de las notificaciones. */
    fun notifyEventsAvailable() {
        main.post { try { channel?.invokeMethod("eventsAvailable", null) } catch (e: Exception) { } }
    }

    private fun handle(c: Context, call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "schedule" -> {
                    val raw = call.argument<List<Map<String, Any?>>>("alarms") ?: emptyList()
                    worker.execute {
                        try {
                            val n = AdhanScheduler.schedule(c, raw.map { AdhanAlarm.fromMap(it) })
                            main.post { result.success(n) }
                        } catch (e: Exception) {
                            main.post { result.error("adhan", e.message, null) }
                        }
                    }
                }
                "scheduleTest" -> {
                    val raw = call.argument<List<Map<String, Any?>>>("alarms") ?: emptyList()
                    val list = raw.map { AdhanAlarm.fromMap(it) }
                    AdhanStore.saveTests(c, list)
                    list.forEach { AdhanScheduler.setOne(c, it) }
                    result.success(null)
                }
                "cancelAll" -> { AdhanScheduler.cancelAll(c); result.success(null) }
                "cancel" -> { AdhanScheduler.cancel(c, call.argument<Int>("id") ?: 0); result.success(null) }
                "status" -> result.success(
                    mapOf(
                        "exact" to AdhanScheduler.canExact(c),
                        "notifications" to notificationsEnabled(c),
                        "battery" to batteryUnrestricted(c),
                        "fullScreen" to fullScreenAllowed(c),
                        "overlay" to overlayAllowed(c),
                    ),
                )
                "openExactAlarmSettings" -> { openExactAlarmSettings(c); result.success(null) }
                "openOverlaySettings" -> { openOverlaySettings(c); result.success(null) }
                "openFullScreenSettings" -> { openFullScreenSettings(c); result.success(null) }
                "openBatterySettings" -> { openBatterySettings(c); result.success(null) }
                "openNotificationSettings" -> { openNotificationSettings(c); result.success(null) }
                "drainEvents" -> result.success(AdhanStore.drainEvents(c))
                "preview" -> startPreview(c, call.argument<String>("source") ?: "", result)
                "stopPreview" -> { releasePreview(c); result.success(null) }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("adhan", e.message, null)
        }
    }

    private fun notificationsEnabled(c: Context): Boolean {
        val nm = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) nm.areNotificationsEnabled() else true
    }

    /** «Mostrar sobre otras apps»: permite la pantalla completa aunque el teléfono esté en uso. */
    private fun overlayAllowed(c: Context): Boolean = Build.VERSION.SDK_INT < 23 || Settings.canDrawOverlays(c)

    private fun openOverlaySettings(c: Context) {
        if (Build.VERSION.SDK_INT >= 23) {
            launch(c, Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:${c.packageName}")))
        }
    }

    /** Android 14+: la pantalla sobre el bloqueo es un permiso especial que el usuario puede quitar. */
    private fun fullScreenAllowed(c: Context): Boolean {
        if (Build.VERSION.SDK_INT < 34) return true
        val nm = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        return nm.canUseFullScreenIntent()
    }

    private fun openFullScreenSettings(c: Context) {
        if (Build.VERSION.SDK_INT >= 34) {
            launch(c, Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT, Uri.parse("package:${c.packageName}")))
        }
    }

    private fun batteryUnrestricted(c: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        val pm = c.getSystemService(Context.POWER_SERVICE) as PowerManager
        return pm.isIgnoringBatteryOptimizations(c.packageName)
    }

    private fun launch(c: Context, i: Intent) {
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        try { c.startActivity(i) } catch (e: Exception) {
            try {
                c.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:${c.packageName}")).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            } catch (x: Exception) { }
        }
    }

    private fun openExactAlarmSettings(c: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            launch(c, Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:${c.packageName}")))
        }
    }

    private fun openBatterySettings(c: Context) {
        // Diálogo directo «permitir sin restricciones»; si el sistema no lo admite, la lista de ajustes.
        try {
            c.startActivity(
                Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:${c.packageName}"))
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            )
        } catch (e: Exception) {
            launch(c, Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
        }
    }

    private fun openNotificationSettings(c: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            launch(c, Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, c.packageName))
        } else {
            launch(c, Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:${c.packageName}")))
        }
    }

    // ------------------------------------------------------------ demostración

    private fun startPreview(c: Context, source: String, result: MethodChannel.Result) {
        releasePreview(c) // sin avisar a Flutter: ya sabe que va a sonar otra

        if (source.isEmpty()) { result.success(false); return }
        try {
            val attrs = AudioUtil.attrs(AudioUtil.usage("media"))
            previewFocus = AudioUtil.requestFocus(c, attrs, previewListener)
            val mp = MediaPlayer()
            preview = mp
            mp.setAudioAttributes(attrs)
            when {
                source.startsWith("file:") -> mp.setDataSource(source.removePrefix("file:"))
                source.startsWith("url:") -> mp.setDataSource(source.removePrefix("url:"))
                else -> throw IllegalArgumentException("fuente no válida")
            }
            mp.setOnPreparedListener { it.start() }
            mp.setOnCompletionListener { stopPreview(c, false) }
            mp.setOnErrorListener { _, _, _ -> stopPreview(c, true); true }
            mp.prepareAsync()
            result.success(true)
        } catch (e: Exception) {
            releasePreview(c)
            result.success(false)
        }
    }

    /** Libera el reproductor de demostración sin avisar a Flutter. */
    private fun releasePreview(c: Context?) {
        preview?.let { try { it.stop() } catch (e: Exception) { }; it.release() }
        preview = null
        if (c != null) AudioUtil.abandonFocus(c, previewFocus, previewListener)
        previewFocus = null
    }

    /** Termina la demostración (fin, error o pérdida de foco) y avisa a Flutter. */
    private fun stopPreview(c: Context?, error: Boolean) {
        releasePreview(c)
        main.post {
            try { channel?.invokeMethod("previewState", mapOf("playing" to false, "error" to error)) } catch (e: Exception) { }
        }
    }
}
