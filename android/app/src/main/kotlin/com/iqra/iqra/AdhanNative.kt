package com.iqra.iqra

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject

/**
 * Núcleo nativo del Adhan y del seguimiento de oraciones.
 *
 * Flutter calcula los horarios (paquete `adhan`) y envía a Android una lista de alarmas
 * absolutas (epoch ms). A partir de ahí TODO lo hace Android sin necesitar la app abierta:
 *  - AlarmManager dispara la alarma a la hora exacta,
 *  - un servicio en primer plano reproduce el Adhan,
 *  - 10 minutos después una notificación pregunta «¿has rezado?» con dos botones,
 *  - las respuestas se guardan aquí y Flutter las recoge al abrirse (o al instante si está abierta).
 */
data class AdhanAlarm(
    val id: Int,
    val at: Long,
    val kind: String, // "adhan" | "check"
    val prayer: Int,
    val day: String,
    val scheduledAt: Long,
    val title: String,
    val text: String,
    val sub: String,
    val subAr: String, // nombre de la oración en árabe (siempre)
    val source: String, // "file:/ruta" | "url:https://…" | ""
    val stream: String, // "alarm" | "media" | "notification"
    val yes: String,
    val notYet: String,
    val stop: String,
    val channelAdhan: String,
    val channelFollow: String,
    val channelTime: String,
) {
    fun toJson(): JSONObject = JSONObject()
        .put("id", id).put("at", at).put("kind", kind).put("prayer", prayer).put("day", day)
        .put("scheduledAt", scheduledAt).put("title", title).put("text", text).put("sub", sub).put("subAr", subAr)
        .put("source", source).put("stream", stream).put("yes", yes).put("notYet", notYet)
        .put("stop", stop).put("channelAdhan", channelAdhan).put("channelFollow", channelFollow)
        .put("channelTime", channelTime)

    companion object {
        fun fromJson(j: JSONObject) = AdhanAlarm(
            id = j.getInt("id"), at = j.getLong("at"), kind = j.getString("kind"),
            prayer = j.getInt("prayer"), day = j.getString("day"), scheduledAt = j.getLong("scheduledAt"),
            title = j.optString("title"), text = j.optString("text"), sub = j.optString("sub"), subAr = j.optString("subAr"),
            source = j.optString("source"), stream = j.optString("stream", "alarm"),
            yes = j.optString("yes"), notYet = j.optString("notYet"), stop = j.optString("stop"),
            channelAdhan = j.optString("channelAdhan", "Adhan"),
            channelFollow = j.optString("channelFollow", "Prayer"),
            channelTime = j.optString("channelTime", "Prayer time"),
        )

        fun fromMap(m: Map<*, *>) = AdhanAlarm(
            id = (m["id"] as Number).toInt(), at = (m["at"] as Number).toLong(),
            kind = m["kind"] as String, prayer = (m["prayer"] as Number).toInt(),
            day = m["day"] as String, scheduledAt = (m["scheduledAt"] as Number).toLong(),
            title = m["title"] as? String ?: "", text = m["text"] as? String ?: "",
            sub = m["sub"] as? String ?: "", subAr = m["subAr"] as? String ?: "", source = m["source"] as? String ?: "",
            stream = m["stream"] as? String ?: "alarm", yes = m["yes"] as? String ?: "",
            notYet = m["notYet"] as? String ?: "", stop = m["stop"] as? String ?: "",
            channelAdhan = m["channelAdhan"] as? String ?: "Adhan",
            channelFollow = m["channelFollow"] as? String ?: "Prayer",
            channelTime = m["channelTime"] as? String ?: "Prayer time",
        )
    }
}

/** Persistencia nativa: alarmas programadas (para reprogramar tras reiniciar) y respuestas pendientes. */
object AdhanStore {
    private const val PREFS = "iqra_adhan_native"
    private fun prefs(c: Context) = c.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    @Synchronized
    fun saveAlarms(c: Context, list: List<AdhanAlarm>) {
        val arr = JSONArray()
        list.forEach { arr.put(it.toJson()) }
        prefs(c).edit().putString("alarms", arr.toString()).commit()
    }

    @Synchronized
    fun alarms(c: Context): List<AdhanAlarm> {
        val raw = prefs(c).getString("alarms", null) ?: return emptyList()
        return try {
            val arr = JSONArray(raw)
            (0 until arr.length()).map { AdhanAlarm.fromJson(arr.getJSONObject(it)) }
        } catch (e: Exception) {
            emptyList()
        }
    }

    /** Alarmas de prueba («Probar el Adhan ahora»): aparte de las reales, no se reprograman ni se borran con ellas. */
    @Synchronized
    fun saveTests(c: Context, list: List<AdhanAlarm>) {
        val arr = JSONArray()
        list.forEach { arr.put(it.toJson()) }
        prefs(c).edit().putString("tests", arr.toString()).commit()
    }

    private fun tests(c: Context): List<AdhanAlarm> {
        val raw = prefs(c).getString("tests", null) ?: return emptyList()
        return try {
            val arr = JSONArray(raw)
            (0 until arr.length()).map { AdhanAlarm.fromJson(arr.getJSONObject(it)) }
        } catch (e: Exception) {
            emptyList()
        }
    }

    fun find(c: Context, id: Int): AdhanAlarm? =
        alarms(c).firstOrNull { it.id == id } ?: tests(c).firstOrNull { it.id == id }

    /** true la primera vez que se marca [key]; false si ya se había marcado (evita duplicados). */
    @Synchronized
    fun markFired(c: Context, key: String): Boolean {
        val p = prefs(c)
        val arr = try { JSONArray(p.getString("fired", "[]")) } catch (e: Exception) { JSONArray() }
        for (i in 0 until arr.length()) if (arr.optString(i) == key) return false
        arr.put(key)
        val trimmed = JSONArray()
        for (i in maxOf(0, arr.length() - 80) until arr.length()) trimmed.put(arr.get(i))
        p.edit().putString("fired", trimmed.toString()).commit()
        return true
    }

    @Synchronized
    fun addEvent(c: Context, e: JSONObject) {
        val p = prefs(c)
        val arr = try { JSONArray(p.getString("events", "[]")) } catch (x: Exception) { JSONArray() }
        arr.put(e)
        p.edit().putString("events", arr.toString()).commit()
    }

    @Synchronized
    fun drainEvents(c: Context): List<Map<String, Any?>> {
        val p = prefs(c)
        val arr = try { JSONArray(p.getString("events", "[]")) } catch (e: Exception) { JSONArray() }
        p.edit().remove("events").commit()
        return (0 until arr.length()).map { i ->
            val o = arr.getJSONObject(i)
            mapOf(
                "day" to o.getString("day"),
                "prayer" to o.getInt("prayer"),
                "scheduledAt" to o.getLong("scheduledAt"),
                "answer" to o.getString("answer"),
                "answeredAt" to o.getLong("answeredAt"),
            )
        }
    }
}

object AdhanScheduler {
    const val ACTION_FIRE = "com.iqra.iqra.ADHAN_ALARM"
    /** Si una alarma se entrega con más retraso que esto (p. ej. tras reiniciar), el Adhan no suena. */
    const val ADHAN_MAX_LATE_MS = 5 * 60_000L
    /** El «¿has rezado?» aún tiene sentido un rato después de su hora. */
    const val CHECK_MAX_LATE_MS = 45 * 60_000L

    private fun am(c: Context) = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    private fun intentFor(c: Context, id: Int) =
        Intent(c, AdhanAlarmReceiver::class.java).setAction(ACTION_FIRE).putExtra("id", id)

    fun canExact(c: Context): Boolean = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || am(c).canScheduleExactAlarms()

    fun setOne(c: Context, a: AdhanAlarm): Boolean {
        val pi = PendingIntent.getBroadcast(c, a.id, intentFor(c, a.id), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        return try {
            if (canExact(c)) am(c).setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, a.at, pi)
            else am(c).setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, a.at, pi) // sin permiso: aproximada
            true
        } catch (e: SecurityException) {
            try { am(c).setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, a.at, pi); true } catch (x: Exception) { false }
        } catch (e: Exception) {
            false
        }
    }

    private fun cancelPending(c: Context, id: Int) {
        val pi = PendingIntent.getBroadcast(c, id, intentFor(c, id), PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE)
        if (pi != null) {
            am(c).cancel(pi)
            pi.cancel()
        }
    }

    /** Sustituye todas las alarmas por [alarms]. Mismo id = misma alarma, así no se duplican. */
    fun schedule(c: Context, alarms: List<AdhanAlarm>): Int {
        AdhanStore.alarms(c).forEach { cancelPending(c, it.id) }
        AdhanStore.saveAlarms(c, alarms)
        return alarms.count { setOne(c, it) }
    }

    fun cancelAll(c: Context) {
        AdhanStore.alarms(c).forEach { cancelPending(c, it.id) }
        AdhanStore.saveAlarms(c, emptyList())
    }

    fun cancel(c: Context, id: Int) {
        cancelPending(c, id)
        AdhanStore.saveAlarms(c, AdhanStore.alarms(c).filter { it.id != id })
        (c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(id)
    }

    /** Tras reiniciar, cambiar la hora/zona o conceder el permiso de alarmas exactas. */
    fun rearm(c: Context) {
        val now = System.currentTimeMillis()
        for (a in AdhanStore.alarms(c)) {
            if (a.at > now) {
                setOne(c, a)
            } else if (a.kind == "check" && now - a.at <= CHECK_MAX_LATE_MS && AdhanStore.markFired(c, "${a.id}@${a.at}")) {
                AdhanNotifications.postFollowUp(c, a)
            }
        }
    }
}

/** Respuesta del usuario a «¿has rezado?» (desde la pantalla, el botón de la notificación, etc.). */
object PrayerAnswers {
    fun record(c: Context, a: AdhanAlarm, answer: String) {
        AdhanStore.addEvent(
            c,
            JSONObject()
                .put("day", a.day)
                .put("prayer", a.prayer)
                .put("scheduledAt", a.scheduledAt)
                .put("answer", answer)
                .put("answeredAt", System.currentTimeMillis()),
        )
        (c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(a.id)
        AdhanPlugin.notifyEventsAvailable() // si la app está abierta, se entera al instante
    }
}

object AdhanNotifications {
    // Canales de importancia ALTA (necesario para que Android abra la pantalla completa).
    const val CH_ALERT = "iqra_adhan_alert"
    const val CH_FOLLOW = "iqra_prayer_follow_v2"
    const val CH_TIME = "iqra_prayer_time"
    const val ACTION_ANSWER = "com.iqra.iqra.PRAYER_ANSWER"
    const val PLAYING_ID = 41001

    private fun nm(c: Context) = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    private fun ensureChannels(c: Context, a: AdhanAlarm) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val m = nm(c)
        // El audio lo reproduce el servicio: el canal del aviso del Adhan no suena ni vibra.
        m.createNotificationChannel(NotificationChannel(CH_ALERT, a.channelAdhan, NotificationManager.IMPORTANCE_HIGH).apply {
            setSound(null, null)
            enableVibration(false)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        })
        m.createNotificationChannel(NotificationChannel(CH_FOLLOW, a.channelFollow, NotificationManager.IMPORTANCE_HIGH).apply {
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        })
        m.createNotificationChannel(NotificationChannel(CH_TIME, a.channelTime, NotificationManager.IMPORTANCE_HIGH))
    }

    @Suppress("DEPRECATION")
    private fun builder(c: Context, channel: String): Notification.Builder =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) Notification.Builder(c, channel) else Notification.Builder(c)

    private fun openAppIntent(c: Context, code: Int): PendingIntent? {
        val launch = c.packageManager.getLaunchIntentForPackage(c.packageName) ?: return null
        return PendingIntent.getActivity(c, code, launch, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }

    /** Pantalla completa (sobre el bloqueo, como la alarma del teléfono). */
    private fun screenIntent(c: Context, a: AdhanAlarm, cls: Class<*>): PendingIntent {
        val i = Intent(c, cls).putExtra("id", a.id).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        return PendingIntent.getActivity(c, a.id, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }

    /** «¿Has realizado tu oración?»: pantalla completa + botones «Sí, he rezado» y «Todavía no» en la notificación. */
    @Suppress("DEPRECATION")
    fun postFollowUp(c: Context, a: AdhanAlarm) {
        ensureChannels(c, a)
        fun answer(ans: String, code: Int): PendingIntent {
            val i = Intent(c, PrayerActionReceiver::class.java).setAction(ACTION_ANSWER)
                .putExtra("id", a.id).putExtra("day", a.day).putExtra("prayer", a.prayer)
                .putExtra("scheduledAt", a.scheduledAt).putExtra("answer", ans)
            return PendingIntent.getBroadcast(c, code, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }
        val screen = screenIntent(c, a, PrayerCheckActivity::class.java)
        val n = builder(c, CH_FOLLOW)
            .setSmallIcon(R.drawable.ic_stat_adhan)
            .setContentTitle(a.title)
            .setContentText(a.text.replace('\n', ' '))
            .setStyle(Notification.BigTextStyle().bigText(a.text))
            .setSubText(a.sub)
            .setAutoCancel(true)
            .setCategory(Notification.CATEGORY_REMINDER)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setContentIntent(screen)
            .setFullScreenIntent(screen, true)
            // Los botones son BroadcastReceiver: no abren la app.
            .addAction(0, a.yes, answer("yes", a.id * 2 + 1))
            .addAction(0, a.notYet, answer("notYet", a.id * 2))
            .build()
        try { nm(c).notify(a.id, n) } catch (e: Exception) { /* sin permiso de notificaciones */ }
        wakeScreen(c)
        OverlayScreens.showCheck(c, a) // si el teléfono está en uso: pantalla completa sobre cualquier app
    }

    /** Enciende la pantalla un momento para que la alarma se vea aunque el teléfono esté en reposo. */
    @Suppress("DEPRECATION")
    fun wakeScreen(c: Context) {
        try {
            val pm = c.getSystemService(Context.POWER_SERVICE) as android.os.PowerManager
            pm.newWakeLock(
                android.os.PowerManager.SCREEN_BRIGHT_WAKE_LOCK or android.os.PowerManager.ACQUIRE_CAUSES_WAKEUP,
                "iqra:alarm",
            ).acquire(10_000L)
        } catch (e: Exception) {
        }
    }

    /** Aviso simple (sonido de notificación del teléfono) cuando no hay audio del Adhan que reproducir. */
    fun postPrayerTime(c: Context, a: AdhanAlarm) {
        ensureChannels(c, a)
        val n = builder(c, CH_TIME)
            .setSmallIcon(R.drawable.ic_stat_adhan)
            .setContentTitle(a.title)
            .setContentText(a.text)
            .setAutoCancel(true)
            .setCategory(Notification.CATEGORY_REMINDER)
            .setContentIntent(openAppIntent(c, a.id))
            .build()
        try { nm(c).notify(a.id, n) } catch (e: Exception) { }
    }

    /** Notificación del servicio mientras suena el Adhan: pantalla completa con el botón de silencio. */
    @Suppress("DEPRECATION")
    fun playing(c: Context, a: AdhanAlarm): Notification {
        ensureChannels(c, a)
        val stop = PendingIntent.getService(
            c, 9, Intent(c, AdhanService::class.java).setAction(AdhanService.ACTION_STOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val screen = screenIntent(c, a, AdhanAlarmActivity::class.java)
        val b = builder(c, CH_ALERT)
            .setSmallIcon(R.drawable.ic_stat_adhan)
            .setContentTitle(a.title)
            .setContentText(a.text)
            .setOngoing(true)
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setContentIntent(screen)
            .setFullScreenIntent(screen, true)
            .addAction(0, a.stop, stop)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) b.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
        return b.build()
    }
}

object AudioUtil {
    fun usage(stream: String): Int = when (stream) {
        "media" -> AudioAttributes.USAGE_MEDIA
        "notification" -> AudioAttributes.USAGE_NOTIFICATION
        else -> AudioAttributes.USAGE_ALARM
    }

    fun attrs(usage: Int): AudioAttributes =
        AudioAttributes.Builder().setUsage(usage).setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build()

    @Suppress("DEPRECATION")
    fun requestFocus(c: Context, attrs: AudioAttributes, l: AudioManager.OnAudioFocusChangeListener): AudioFocusRequest? {
        val am = c.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val r = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                .setAudioAttributes(attrs).setOnAudioFocusChangeListener(l).build()
            am.requestAudioFocus(r)
            r
        } else {
            am.requestAudioFocus(l, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
            null
        }
    }

    @Suppress("DEPRECATION")
    fun abandonFocus(c: Context, r: AudioFocusRequest?, l: AudioManager.OnAudioFocusChangeListener) {
        val am = c.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) { if (r != null) am.abandonAudioFocusRequest(r) } else am.abandonAudioFocus(l)
    }
}
