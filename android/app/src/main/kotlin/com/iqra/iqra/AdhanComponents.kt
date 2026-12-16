package com.iqra.iqra

import android.app.NotificationManager
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import org.json.JSONObject

/** Salta con AlarmManager a la hora exacta de cada oración (o 10 min después, el seguimiento). */
class AdhanAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra("id", Int.MIN_VALUE)
        val a = AdhanStore.find(context, id) ?: return
        // Evita reproducciones o avisos duplicados de la misma alarma.
        if (!AdhanStore.markFired(context, "${a.id}@${a.at}")) return
        val late = System.currentTimeMillis() - a.at
        when (a.kind) {
            "adhan" -> if (late <= AdhanScheduler.ADHAN_MAX_LATE_MS) startAdhan(context, a)
            "check" -> if (late <= AdhanScheduler.CHECK_MAX_LATE_MS) AdhanNotifications.postFollowUp(context, a)
        }
    }

    private fun startAdhan(c: Context, a: AdhanAlarm) {
        if (a.source.isEmpty()) {
            // Sin grabación configurada: solo el aviso con el sonido de notificación del teléfono.
            AdhanNotifications.postPrayerTime(c, a)
            return
        }
        val i = Intent(c, AdhanService::class.java).putExtra("id", a.id)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) c.startForegroundService(i) else c.startService(i)
        } catch (e: Exception) {
            // Android puede negar el servicio en primer plano (restricciones de segundo plano).
            AdhanNotifications.postPrayerTime(c, a)
        }
    }
}

/** Botones de la notificación de seguimiento. Se ejecuta SIN abrir la app. */
class PrayerActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != AdhanNotifications.ACTION_ANSWER) return
        val day = intent.getStringExtra("day") ?: return
        val answer = intent.getStringExtra("answer") ?: return
        AdhanStore.addEvent(
            context,
            JSONObject()
                .put("day", day)
                .put("prayer", intent.getIntExtra("prayer", 0))
                .put("scheduledAt", intent.getLongExtra("scheduledAt", 0L))
                .put("answer", answer)
                .put("answeredAt", System.currentTimeMillis()),
        )
        (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
            .cancel(intent.getIntExtra("id", 0))
        AdhanPlugin.notifyEventsAvailable() // si la app está abierta, se entera al instante
    }
}

/** Reprograma las alarmas tras reiniciar el teléfono, cambiar la hora o la zona, o actualizar la app. */
class AdhanBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            "android.app.action.SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED" -> AdhanScheduler.rearm(context)
        }
    }
}

/**
 * Reproduce el Adhan en primer plano (sigue sonando con la app cerrada y la pantalla apagada).
 * Gestiona las interrupciones de audio (llamadas, otras apps) y respeta el canal de volumen elegido.
 */
class AdhanService : Service() {
    companion object {
        const val ACTION_STOP = "com.iqra.iqra.ADHAN_STOP"
        const val ACTION_ENDED = "com.iqra.iqra.ADHAN_ENDED" // la pantalla del Adhan se cierra sola
    }

    private var player: MediaPlayer? = null
    private var focus: AudioFocusRequest? = null
    private var pausedByFocus = false

    private val focusListener = AudioManager.OnAudioFocusChangeListener { change ->
        when (change) {
            AudioManager.AUDIOFOCUS_LOSS -> stopAll()
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> player?.let { if (it.isPlaying) { it.pause(); pausedByFocus = true } }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK -> player?.setVolume(0.3f, 0.3f)
            AudioManager.AUDIOFOCUS_GAIN -> {
                player?.setVolume(1f, 1f)
                if (pausedByFocus) { player?.start(); pausedByFocus = false }
            }
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopAll()
            return START_NOT_STICKY
        }
        val id = intent?.getIntExtra("id", Int.MIN_VALUE) ?: Int.MIN_VALUE
        val a = AdhanStore.find(this, id)
        if (a == null) {
            // Obligatorio tras startForegroundService: mostrar algo antes de salir.
            stopSelf()
            return START_NOT_STICKY
        }
        try {
            val n = AdhanNotifications.playing(this, a)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(AdhanNotifications.PLAYING_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
            } else {
                startForeground(AdhanNotifications.PLAYING_ID, n)
            }
        } catch (e: Exception) {
            AdhanNotifications.postPrayerTime(this, a)
            stopSelf()
            return START_NOT_STICKY
        }
        AdhanNotifications.wakeScreen(this)
        OverlayScreens.showAdhan(this, a) // si el teléfono está en uso: pantalla completa sobre cualquier app
        play(a)
        return START_NOT_STICKY
    }

    private fun play(a: AdhanAlarm) {
        releasePlayer()
        val attrs = AudioUtil.attrs(AudioUtil.usage(a.stream))
        focus = AudioUtil.requestFocus(this, attrs, focusListener)
        try {
            val mp = MediaPlayer()
            player = mp
            mp.setAudioAttributes(attrs)
            mp.setWakeMode(applicationContext, PowerManager.PARTIAL_WAKE_LOCK)
            when {
                a.source.startsWith("file:") -> mp.setDataSource(a.source.removePrefix("file:"))
                a.source.startsWith("url:") -> mp.setDataSource(a.source.removePrefix("url:"))
                else -> throw IllegalStateException("sin fuente")
            }
            mp.setOnPreparedListener { it.start() }
            mp.setOnCompletionListener { stopAll() }
            mp.setOnErrorListener { _, _, _ ->
                // Sin conexión o archivo dañado: al menos el aviso con sonido de notificación.
                AdhanNotifications.postPrayerTime(this, a)
                stopAll()
                true
            }
            mp.prepareAsync()
        } catch (e: Exception) {
            AdhanNotifications.postPrayerTime(this, a)
            stopAll()
        }
    }

    private fun releasePlayer() {
        player?.let { try { it.stop() } catch (e: Exception) { }; it.release() }
        player = null
        pausedByFocus = false
    }

    private fun stopAll() {
        OverlayScreens.dismiss(this)
        sendBroadcast(Intent(ACTION_ENDED).setPackage(packageName))
        releasePlayer()
        AudioUtil.abandonFocus(this, focus, focusListener)
        focus = null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) stopForeground(STOP_FOREGROUND_REMOVE) else @Suppress("DEPRECATION") stopForeground(true)
        stopSelf()
    }

    override fun onDestroy() {
        OverlayScreens.dismiss(this)
        releasePlayer()
        AudioUtil.abandonFocus(this, focus, focusListener)
        super.onDestroy()
    }
}
