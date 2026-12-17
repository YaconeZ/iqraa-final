package com.iqra.iqra

import android.app.Activity
import android.app.KeyguardManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ColorFilter
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PixelFormat
import android.graphics.RadialGradient
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.RenderEffect
import android.graphics.Shader
import android.graphics.Typeface
import android.graphics.drawable.ColorDrawable
import android.graphics.drawable.Drawable
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.os.SystemClock
import android.provider.Settings
import android.util.DisplayMetrics
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.Window
import android.view.WindowInsets
import android.view.WindowInsetsController
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import java.text.DateFormat
import java.util.Date
import java.util.Random
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin

/**
 * Pantallas a pantalla completa que se abren sobre el bloqueo (como la alarma del teléfono) o, con
 * el teléfono en uso, como ventana superpuesta:
 *  - [AdhanAlarmActivity]: suena el Adhan. Un arco de mihrab de cristal con ondas de sonido detrás.
 *  - [PrayerCheckActivity]: 10 minutos después, «¿has rezado?». Medallón de estrella, brasas y botones pequeños.
 * Los textos llegan ya traducidos desde Flutter; el árabe solo se muestra si ese es el idioma elegido.
 * Este archivo solo cambia el DISEÑO: cuándo y cómo se abren no se toca.
 */
internal object Ui {
    val GOLD: Int = Color.parseColor("#BFDDF4") // el acento de la app (azul claro)
    val GOLD_LIGHT: Int = Color.parseColor("#E8F3FC")
    val TEXT2: Int = Color.parseColor("#A9BDD0")
    val DARK: Int = Color.parseColor("#2A1405")
    val AMBER: Int = Color.parseColor("#FFD9A0")

    fun dp(c: Context, v: Float): Float = v * c.resources.displayMetrics.density
    fun dpi(c: Context, v: Float): Int = dp(c, v).toInt()

    /** Mostrar sobre la pantalla de bloqueo y encender la pantalla. */
    @Suppress("DEPRECATION")
    fun showOverLock(a: Activity) {
        if (Build.VERSION.SDK_INT >= 27) {
            a.setShowWhenLocked(true)
            a.setTurnScreenOn(true)
        } else {
            a.window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                    WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD,
            )
        }
        a.window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        a.window.statusBarColor = Color.TRANSPARENT
        a.window.navigationBarColor = Color.TRANSPARENT
    }

    /**
     * Pantalla COMPLETA de verdad: la ventana se extiende bajo la barra de estado y la de navegación
     * (que se ocultan), incluida la zona de la cámara; si algo asomara, se ve oscuro, nunca el fondo de
     * pantalla ni las apps de detrás. Llamar DESPUÉS de `setContentView`.
     */
    @Suppress("DEPRECATION")
    fun immersive(w: Window) {
        w.addFlags(
            WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
                WindowManager.LayoutParams.FLAG_FULLSCREEN or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON,
        )
        w.setBackgroundDrawable(ColorDrawable(Color.parseColor("#05080F")))
        w.statusBarColor = Color.TRANSPARENT
        w.navigationBarColor = Color.TRANSPARENT
        if (Build.VERSION.SDK_INT >= 29) {
            w.isNavigationBarContrastEnforced = false
            w.isStatusBarContrastEnforced = false
        }
        if (Build.VERSION.SDK_INT >= 28) {
            val lp = w.attributes
            lp.layoutInDisplayCutoutMode = if (Build.VERSION.SDK_INT >= 30) {
                WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
            } else {
                WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            }
            w.attributes = lp
        }
        if (Build.VERSION.SDK_INT >= 30) {
            w.setDecorFitsSystemWindows(false)
            w.insetsController?.let {
                it.hide(WindowInsets.Type.systemBars())
                it.systemBarsBehavior = WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
            }
        } else {
            w.decorView.systemUiVisibility = View.SYSTEM_UI_FLAG_LAYOUT_STABLE or
                View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN or
                View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION or
                View.SYSTEM_UI_FLAG_FULLSCREEN or
                View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or
                View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
        }
    }

    fun text(c: Context, s: String, sp: Float, color: Int, bold: Boolean = false, face: Typeface? = null): TextView {
        val t = TextView(c)
        t.text = s
        t.setTextSize(TypedValue.COMPLEX_UNIT_SP, sp)
        t.setTextColor(color)
        t.gravity = Gravity.CENTER
        if (face != null) t.typeface = face else if (bold) t.typeface = Typeface.DEFAULT_BOLD
        return t
    }

    fun space(c: Context, weight: Float): View {
        val v = View(c)
        v.layoutParams = LinearLayout.LayoutParams(1, 0, weight)
        return v
    }
}

private fun hasArabic(s: String): Boolean = s.any { it.code in 0x0600..0x06FF }
private fun timeText(ms: Long): String = DateFormat.getTimeInstance(DateFormat.SHORT).format(Date(ms))
private fun match() = ViewGroup.LayoutParams.MATCH_PARENT
private fun argb(hex: String): Int = Color.parseColor(hex)

// ============================================================ cristal

/** Contorno del cristal. kind 0 = arco apuntado (mihrab); kind 1 = tarjeta de esquinas muy redondeadas. */
private fun glassPath(kind: Int, w: Float, h: Float, d: Float): Path {
    val p = Path()
    if (kind == 0) {
        val rb = 34f * d
        val spring = w * 0.50f // altura a la que el arco deja de ser recto
        p.moveTo(0f, h - rb)
        p.lineTo(0f, spring)
        p.cubicTo(0f, spring * 0.35f, w * 0.28f, spring * 0.16f, w / 2f, 0f)
        p.cubicTo(w * 0.72f, spring * 0.16f, w, spring * 0.35f, w, spring)
        p.lineTo(w, h - rb)
        p.quadTo(w, h, w - rb, h)
        p.lineTo(rb, h)
        p.quadTo(0f, h, 0f, h - rb)
        p.close()
    } else {
        val r = 36f * d
        p.addRoundRect(RectF(0f, 0f, w, h), r, r, Path.Direction.CW)
    }
    return p
}

/** Fondo de cristal esmerilado: relleno translúcido, brillo superior y borde con reflejo en diagonal. */
internal class GlassDrawable(private val kind: Int, private val d: Float, private val frosted: Boolean) : Drawable() {
    private val path = Path()
    private val fill = Paint(Paint.ANTI_ALIAS_FLAG)
    private val sheen = Paint(Paint.ANTI_ALIAS_FLAG)
    private val edge = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE }
    private val halo = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE }

    override fun onBoundsChange(b: Rect) {
        val w = b.width().toFloat()
        val h = b.height().toFloat()
        path.set(glassPath(kind, w, h, d))
        val topA = if (frosted) 0x26 else 0x3A
        fill.shader = LinearGradient(0f, 0f, 0f, h, Color.argb(topA, 255, 255, 255), Color.argb(0x0E, 255, 255, 255), Shader.TileMode.CLAMP)
        sheen.shader = LinearGradient(0f, 0f, 0f, h * 0.42f, Color.argb(64, 255, 255, 255), Color.TRANSPARENT, Shader.TileMode.CLAMP)
        edge.strokeWidth = 1.4f * d
        edge.shader = LinearGradient(
            0f, 0f, w, h,
            intArrayOf(Color.argb(190, 255, 255, 255), Color.argb(28, 255, 255, 255), Color.argb(110, 255, 255, 255)),
            floatArrayOf(0f, 0.55f, 1f), Shader.TileMode.CLAMP,
        )
        halo.strokeWidth = 6f * d
        halo.color = Color.argb(22, 255, 255, 255)
    }

    override fun draw(canvas: Canvas) {
        val w = bounds.width().toFloat()
        val h = bounds.height().toFloat()
        canvas.drawPath(path, halo)
        canvas.drawPath(path, fill)
        canvas.save()
        canvas.clipPath(path)
        canvas.drawRect(0f, 0f, w, h * 0.42f, sheen)
        canvas.restore()
        canvas.drawPath(path, edge)
    }

    override fun setAlpha(alpha: Int) {}
    override fun setColorFilter(colorFilter: ColorFilter?) {}
    @Suppress("OVERRIDE_DEPRECATION")
    override fun getOpacity(): Int = PixelFormat.TRANSLUCENT
}

/** Capa que solo dibuja dentro del contorno del cristal: ahí va la copia desenfocada del fondo. */
internal class FrostedClip(c: Context) : FrameLayout(c) {
    private var clip: Path? = null

    fun setClip(p: Path?) {
        clip = p
        invalidate()
    }

    override fun dispatchDraw(canvas: Canvas) {
        val p = clip ?: return
        canvas.save()
        canvas.clipPath(p)
        super.dispatchDraw(canvas)
        canvas.restore()
    }
}

// ============================================================ escenas animadas de fondo

internal abstract class SceneView(c: Context, protected val translucent: Boolean) : View(c) {
    protected val d: Float = c.resources.displayMetrics.density
    private val bg = Paint()
    protected val p = Paint(Paint.ANTI_ALIAS_FLAG)

    /** Segundos (con bucle largo) para las animaciones. */
    protected fun t(): Float = (SystemClock.uptimeMillis() % 240000L) / 1000f

    protected fun background(canvas: Canvas, w: Float, h: Float, top: String, mid: String, bot: String) {
        bg.shader = LinearGradient(0f, 0f, 0f, h, intArrayOf(argb(top), argb(mid), argb(bot)), floatArrayOf(0f, 0.55f, 1f), Shader.TileMode.CLAMP)
        // Sobre otra app (ventana con desenfoque) el fondo es translúcido para que se vea difuminada detrás.
        bg.alpha = if (translucent) 150 else 255
        canvas.drawRect(0f, 0f, w, h, bg)
    }

    protected fun glow(canvas: Canvas, cx: Float, cy: Float, r: Float, color: Int, alpha: Float) {
        p.style = Paint.Style.FILL
        p.shader = RadialGradient(cx, cy, r, Color.argb((255 * alpha).toInt(), Color.red(color), Color.green(color), Color.blue(color)), Color.TRANSPARENT, Shader.TileMode.CLAMP)
        canvas.drawCircle(cx, cy, r, p)
        p.shader = null
    }

    abstract fun scene(canvas: Canvas, w: Float, h: Float, t: Float)

    override fun onDraw(canvas: Canvas) {
        scene(canvas, width.toFloat(), height.toFloat(), t())
        postInvalidateDelayed(33) // ~30 fps: suficiente y gasta la mitad
    }
}

/** Adhan: noche azul con brillos que derivan y ondas de sonido que salen del centro del arco. */
internal class AdhanScene(c: Context, translucent: Boolean) : SceneView(c, translucent) {
    private val ring = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE }
    private val stars: Array<FloatArray> = run {
        val r = Random(7)
        Array(38) { floatArrayOf(r.nextFloat(), r.nextFloat(), r.nextFloat(), r.nextFloat(), 0.4f + r.nextFloat() * 0.6f) }
    }

    override fun scene(canvas: Canvas, w: Float, h: Float, t: Float) {
        background(canvas, w, h, "#030712", "#091A33", "#0D2B47")
        glow(canvas, w * (0.22f + 0.06f * sin(t * 0.26f)), h * (0.22f + 0.04f * cos(t * 0.21f)), w * 0.75f, argb("#2A8FA8"), 0.34f)
        glow(canvas, w * (0.86f + 0.05f * cos(t * 0.19f)), h * (0.64f + 0.05f * sin(t * 0.23f)), w * 0.80f, argb("#4B5BD7"), 0.30f)
        glow(canvas, w * 0.5f, h * 0.95f, w * 0.90f, argb("#BFDDF4"), 0.14f)
        // Ondas de sonido: cuatro anillos que se expanden y se desvanecen.
        val cx = w / 2f
        val cy = h * 0.46f
        val minR = 90f * d
        val maxR = hypot(w, h) * 0.55f
        for (i in 0 until 4) {
            val ph = ((t / 7f) + i * 0.25f) % 1f
            val a = (1f - ph).pow(1.7f) * 0.34f
            ring.color = Color.argb((255 * a).toInt(), 191, 221, 244)
            ring.strokeWidth = 1.6f * d
            canvas.drawCircle(cx, cy, minR + ph * (maxR - minR), ring)
        }
        p.style = Paint.Style.FILL
        for (s in stars) {
            val tw = 0.5f + 0.5f * sin(t * (1f + s[3] * 2f) + s[2] * 6f)
            p.color = Color.argb((255 * 0.85f * tw * s[4]).toInt(), 240, 248, 255)
            canvas.drawCircle(s[0] * w, s[1] * h * 0.8f, (0.6f + s[3]) * d, p)
        }
    }
}

/** «¿Has rezado?»: noche ciruela con brillos ámbar, una estrella enorme que gira muy despacio y brasas que suben. */
internal class CheckScene(c: Context, translucent: Boolean) : SceneView(c, translucent) {
    private val line = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE }
    private val embers: Array<FloatArray> = run {
        val r = Random(11)
        Array(24) { floatArrayOf(r.nextFloat(), r.nextFloat(), 0.012f + r.nextFloat() * 0.03f, 1f + r.nextFloat() * 2.4f, r.nextFloat() * 6.28f) }
    }

    override fun scene(canvas: Canvas, w: Float, h: Float, t: Float) {
        background(canvas, w, h, "#0A0612", "#1B0F2E", "#2D1A38")
        glow(canvas, w * (0.18f + 0.05f * sin(t * 0.22f)), h * 0.20f, w * 0.80f, argb("#FFB86B"), 0.26f)
        glow(canvas, w * (0.88f + 0.05f * cos(t * 0.17f)), h * 0.55f, w * 0.80f, argb("#7A5CFF"), 0.26f)
        glow(canvas, w * 0.45f, h * 0.98f, w * 0.95f, argb("#FF6F91"), 0.22f)
        // Estrella de ocho puntas gigante y muy tenue (una vuelta por minuto).
        val r = min(w, h) * 0.46f
        line.strokeWidth = 1.2f * d
        line.color = Color.argb(36, 255, 214, 160)
        canvas.save()
        canvas.translate(w / 2f, h * 0.42f)
        canvas.rotate(t * 6f)
        canvas.drawRect(-r * 0.7f, -r * 0.7f, r * 0.7f, r * 0.7f, line)
        canvas.rotate(45f)
        canvas.drawRect(-r * 0.7f, -r * 0.7f, r * 0.7f, r * 0.7f, line)
        canvas.restore()
        // Brasas que suben y se apagan.
        p.style = Paint.Style.FILL
        for (e in embers) {
            val q = (t * e[2] + e[1]) % 1f
            val y = h * 1.04f - q * h * 1.10f
            val x = e[0] * w + sin(t * 0.6f + e[4]) * 14f * d
            val a = sin(PI.toFloat() * q) * 0.85f
            p.color = Color.argb((255 * a).toInt(), 255, 196, 120)
            canvas.drawCircle(x, y, e[3] * d, p)
        }
    }
}

// ============================================================ ornamentos

/** Media luna con una pequeña estrella (cabecera de la pantalla del Adhan). */
internal class CrescentStarView(c: Context) : View(c) {
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.FILL; color = Ui.AMBER }

    override fun onDraw(canvas: Canvas) {
        val w = width.toFloat()
        val r = w * 0.34f
        val cx = w * 0.44f
        val cy = height / 2f
        val moon = Path().apply { addCircle(cx, cy, r, Path.Direction.CW) }
        val cut = Path().apply { addCircle(cx + r * 0.42f, cy - r * 0.12f, r * 0.85f, Path.Direction.CW) }
        moon.op(cut, Path.Op.DIFFERENCE)
        canvas.drawPath(moon, paint)
        val sx = w * 0.74f
        val sy = height * 0.34f
        val s = w * 0.10f
        val star = Path().apply {
            moveTo(sx, sy - s); quadTo(sx, sy, sx + s, sy); quadTo(sx, sy, sx, sy + s); quadTo(sx, sy, sx - s, sy); quadTo(sx, sy, sx, sy - s)
        }
        canvas.drawPath(star, paint)
    }
}

/** Línea que se desvanece por los dos lados con una estrella de ocho puntas en el centro. */
internal class OrnamentDivider(c: Context, private val color: Int) : View(c) {
    private val d = c.resources.displayMetrics.density
    private val line = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = 1.2f * d }

    override fun onDraw(canvas: Canvas) {
        val w = width.toFloat()
        val cy = height / 2f
        val c = w / 2f
        val gap = 12f * d
        val faded = Color.argb(0, Color.red(color), Color.green(color), Color.blue(color))
        line.shader = LinearGradient(0f, cy, c - gap, cy, faded, color, Shader.TileMode.CLAMP)
        canvas.drawLine(0f, cy, c - gap, cy, line)
        line.shader = LinearGradient(c + gap, cy, w, cy, color, faded, Shader.TileMode.CLAMP)
        canvas.drawLine(c + gap, cy, w, cy, line)
        line.shader = null
        line.color = color
        val r = 4.6f * d
        canvas.save()
        canvas.translate(c, cy)
        canvas.drawRect(-r, -r, r, r, line)
        canvas.rotate(45f)
        canvas.drawRect(-r, -r, r, r, line)
        canvas.restore()
    }
}

/** Medallón de cristal con una estrella de ocho puntas y un resplandor ámbar (pantalla «¿has rezado?»). */
internal class StarMedallionView(c: Context) : View(c) {
    private val d = c.resources.displayMetrics.density
    private val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.FILL; color = Color.argb(46, 255, 255, 255) }
    private val ring = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = 1.4f * d; color = Color.argb(170, 255, 255, 255) }
    private val star = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = 1.5f * d; color = Ui.AMBER }
    private val dot = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.FILL; color = Ui.AMBER }
    private val glowP = Paint(Paint.ANTI_ALIAS_FLAG)

    override fun onDraw(canvas: Canvas) {
        val w = width.toFloat()
        val cx = w / 2f
        val cy = height / 2f
        glowP.shader = RadialGradient(cx, cy, w * 0.75f, Color.argb(120, 255, 184, 107), Color.TRANSPARENT, Shader.TileMode.CLAMP)
        canvas.drawCircle(cx, cy, w * 0.75f, glowP)
        val r = w / 2f - 3f * d
        canvas.drawCircle(cx, cy, r, fill)
        canvas.drawCircle(cx, cy, r, ring)
        val s = r * 0.52f
        canvas.save()
        canvas.translate(cx, cy)
        canvas.drawRect(-s, -s, s, s, star)
        canvas.rotate(45f)
        canvas.drawRect(-s, -s, s, s, star)
        canvas.restore()
        canvas.drawCircle(cx, cy, 2.4f * d, dot)
    }
}

/** Botón redondo de cristal: auriculares con una línea cruzada (silenciar el Adhan). */
internal class MuteButtonView(c: Context) : View(c) {
    private val d = c.resources.displayMetrics.density
    private val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.FILL; color = Color.argb(40, 255, 255, 255) }
    private val ring = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; color = Color.argb(170, 255, 255, 255); strokeWidth = 1.4f * d }
    private val band = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; color = Ui.GOLD_LIGHT; strokeCap = Paint.Cap.ROUND }
    private val cup = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.FILL; color = Ui.GOLD_LIGHT }
    private val cut = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; color = Color.argb(255, 12, 28, 48); strokeCap = Paint.Cap.ROUND }
    private val slash = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; color = Ui.AMBER; strokeCap = Paint.Cap.ROUND }

    override fun onDraw(canvas: Canvas) {
        val w = width.toFloat()
        val cx = w / 2f
        val cy = height / 2f
        val s = w / 96f
        canvas.drawCircle(cx, cy, w / 2f - 2f * d, fill)
        canvas.drawCircle(cx, cy, w / 2f - 2f * d, ring)
        band.strokeWidth = 3.6f * s
        val r = 22f * s
        canvas.drawArc(RectF(cx - r, cy - r - 4f * s, cx + r, cy + r - 4f * s), 180f, 180f, false, band)
        canvas.drawRoundRect(RectF(cx - 27f * s, cy - 6f * s, cx - 16f * s, cy + 14f * s), 5f * s, 5f * s, cup)
        canvas.drawRoundRect(RectF(cx + 16f * s, cy - 6f * s, cx + 27f * s, cy + 14f * s), 5f * s, 5f * s, cup)
        cut.strokeWidth = 10f * s
        slash.strokeWidth = 4.5f * s
        canvas.drawLine(cx - 28f * s, cy - 28f * s, cx + 28f * s, cy + 28f * s, cut)
        canvas.drawLine(cx - 28f * s, cy - 28f * s, cx + 28f * s, cy + 28f * s, slash)
    }
}

/** Botón en píldora, pequeño: el principal es ámbar; el secundario, de cristal. */
private fun pill(c: Context, label: String, primary: Boolean, onClick: () -> Unit): TextView {
    val t = Ui.text(c, label, 15f, if (primary) Ui.DARK else Color.WHITE, bold = true)
    val bg = GradientDrawable()
    bg.cornerRadius = Ui.dp(c, 26f)
    if (primary) {
        bg.orientation = GradientDrawable.Orientation.LEFT_RIGHT
        bg.colors = intArrayOf(argb("#FFD58A"), argb("#FF9F6B"))
    } else {
        bg.setColor(Color.argb(30, 255, 255, 255))
        bg.setStroke(Ui.dpi(c, 1.2f), Color.argb(140, 255, 255, 255))
    }
    t.background = bg
    t.setPadding(Ui.dpi(c, 12f), Ui.dpi(c, 13f), Ui.dpi(c, 12f), Ui.dpi(c, 13f))
    t.maxLines = 2
    t.isClickable = true
    t.setOnClickListener { onClick() }
    return t
}

// ============================================================ montaje

internal object ScreenViews {
    /**
     * Ensambla una pantalla: escena nítida al fondo, encima (Android 12+) una copia DESENFOCADA de la escena
     * recortada con la forma del cristal —así el cristal desenfoca de verdad lo que tiene detrás— y por
     * último el contenido con el borde y los reflejos del cristal.
     */
    private fun glassScreen(c: Context, scene: () -> SceneView, kind: Int, card: View, wrapper: ViewGroup): FrameLayout {
        val d = c.resources.displayMetrics.density
        val root = FrameLayout(c)
        root.clipChildren = false
        root.addView(scene(), FrameLayout.LayoutParams(match(), match()))
        if (Build.VERSION.SDK_INT >= 31) {
            val frost = FrostedClip(c)
            val blurred = scene()
            blurred.setRenderEffect(RenderEffect.createBlurEffect(26f, 26f, Shader.TileMode.CLAMP))
            frost.addView(blurred, FrameLayout.LayoutParams(match(), match()))
            root.addView(frost, FrameLayout.LayoutParams(match(), match()))
            card.addOnLayoutChangeListener { v, _, _, _, _, _, _, _, _ ->
                val a = IntArray(2)
                val b = IntArray(2)
                v.getLocationInWindow(a)
                frost.getLocationInWindow(b)
                val path = glassPath(kind, v.width.toFloat(), v.height.toFloat(), d)
                path.offset((a[0] - b[0]).toFloat(), (a[1] - b[1]).toFloat())
                frost.setClip(path)
            }
        }
        wrapper.clipChildren = false
        root.addView(wrapper, FrameLayout.LayoutParams(match(), match()))
        return root
    }

    /** Pantalla del Adhan: arco de mihrab de cristal con la oración, la hora y un botón de silencio pequeño. */
    fun adhan(c: Context, a: AdhanAlarm, translucent: Boolean = false, onMute: () -> Unit): View {
        val dm = c.resources.displayMetrics
        val d = dm.density
        val k = if (dm.heightPixels / d < 700f) 0.86f else 1f
        val pw = min(dm.widthPixels * 0.80f, 330f * d).toInt()
        val ph = min(dm.heightPixels * 0.64f, 560f * d).toInt()

        val arch = LinearLayout(c)
        arch.orientation = LinearLayout.VERTICAL
        arch.gravity = Gravity.CENTER_HORIZONTAL
        arch.background = GlassDrawable(0, d, Build.VERSION.SDK_INT >= 31)
        arch.setPadding(Ui.dpi(c, 24f), Ui.dpi(c, 50f * k), Ui.dpi(c, 24f), Ui.dpi(c, 28f))

        arch.addView(CrescentStarView(c), LinearLayout.LayoutParams(Ui.dpi(c, 40f), Ui.dpi(c, 30f)))
        val label = Ui.text(c, a.text, 12.5f, Ui.AMBER)
        label.letterSpacing = 0.22f
        label.setPadding(0, Ui.dpi(c, 8f), 0, 0)
        arch.addView(label)
        arch.addView(Ui.space(c, 0.5f))
        val big = a.subAr.ifEmpty { a.sub }
        arch.addView(Ui.text(c, big, (if (hasArabic(big)) 58f else 40f) * k, Ui.GOLD_LIGHT, face = Typeface.create("sans-serif-medium", Typeface.NORMAL)))
        if (a.subAr.isNotEmpty() && a.sub != a.subAr) arch.addView(Ui.text(c, a.sub, 18f, Ui.TEXT2))
        val div = OrnamentDivider(c, Color.argb(190, 255, 217, 160))
        arch.addView(div, LinearLayout.LayoutParams(Ui.dpi(c, 170f), Ui.dpi(c, 22f)).apply { topMargin = Ui.dpi(c, 12f); bottomMargin = Ui.dpi(c, 6f) })
        arch.addView(Ui.text(c, timeText(a.scheduledAt), 42f * k, Color.WHITE, face = Typeface.create("sans-serif-thin", Typeface.NORMAL)))
        arch.addView(Ui.space(c, 1f))

        val mute = MuteButtonView(c)
        val size = Ui.dpi(c, 62f)
        mute.layoutParams = LinearLayout.LayoutParams(size, size)
        mute.isClickable = true
        mute.contentDescription = a.stop
        mute.setOnClickListener { onMute() }
        arch.addView(mute)
        val stop = Ui.text(c, a.stop, 12.5f, Ui.TEXT2)
        stop.setPadding(0, Ui.dpi(c, 6f), 0, 0)
        arch.addView(stop)

        val wrapper = FrameLayout(c)
        wrapper.addView(arch, FrameLayout.LayoutParams(pw, ph, Gravity.CENTER).apply { bottomMargin = Ui.dpi(c, 8f) })
        return glassScreen(c, { AdhanScene(c, translucent) }, 0, arch, wrapper)
    }

    /** Pantalla de «¿has rezado?»: tarjeta de cristal con medallón de estrella y dos botones pequeños y centrados. */
    fun check(c: Context, a: AdhanAlarm, translucent: Boolean = false, onAnswer: (String) -> Unit): View {
        val dm = c.resources.displayMetrics
        val d = dm.density
        val k = if (dm.heightPixels / d < 700f) 0.88f else 1f
        val cw = min(dm.widthPixels * 0.86f, 360f * d).toInt()

        val card = LinearLayout(c)
        card.orientation = LinearLayout.VERTICAL
        card.gravity = Gravity.CENTER_HORIZONTAL
        card.clipChildren = false
        card.background = GlassDrawable(1, d, Build.VERSION.SDK_INT >= 31)
        card.setPadding(Ui.dpi(c, 22f), Ui.dpi(c, 48f), Ui.dpi(c, 22f), Ui.dpi(c, 24f))

        // El medallón sobresale por encima del borde superior de la tarjeta.
        card.addView(StarMedallionView(c), LinearLayout.LayoutParams(Ui.dpi(c, 76f), Ui.dpi(c, 76f)).apply { topMargin = -Ui.dpi(c, 86f) })
        val title = Ui.text(c, a.title, 12.5f, Ui.AMBER)
        title.letterSpacing = 0.18f
        title.setPadding(0, Ui.dpi(c, 10f), 0, 0)
        card.addView(title)

        // Oración, en una pastilla de cristal.
        val prayer = if (a.subAr.isNotEmpty() && a.sub != a.subAr) "${a.sub} · ${a.subAr}" else a.sub
        val chip = Ui.text(c, prayer, 15f, Ui.GOLD_LIGHT)
        val chipBg = GradientDrawable()
        chipBg.cornerRadius = Ui.dp(c, 20f)
        chipBg.setColor(Color.argb(34, 255, 255, 255))
        chipBg.setStroke(Ui.dpi(c, 1f), Color.argb(90, 255, 255, 255))
        chip.background = chipBg
        chip.setPadding(Ui.dpi(c, 16f), Ui.dpi(c, 6f), Ui.dpi(c, 16f), Ui.dpi(c, 6f))
        card.addView(chip, LinearLayout.LayoutParams(ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply { topMargin = Ui.dpi(c, 10f) })

        // La pregunta (en el idioma elegido; en árabe solo si ese es el idioma).
        val lines = a.text.split('\n')
        val q = Ui.text(c, lines.first(), (if (hasArabic(lines.first())) 40f else 26f) * k, Color.WHITE, face = Typeface.create("sans-serif-light", Typeface.NORMAL))
        q.setPadding(0, Ui.dpi(c, 18f), 0, 0)
        card.addView(q)
        if (lines.size > 1) card.addView(Ui.text(c, lines[1], 16f, Ui.TEXT2))

        // Dos botones pequeños, centrados, lado a lado.
        val row = LinearLayout(c)
        row.orientation = LinearLayout.HORIZONTAL
        row.gravity = Gravity.CENTER
        row.addView(pill(c, a.notYet, false) { onAnswer("notYet") }, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f).apply { marginEnd = Ui.dpi(c, 5f) })
        row.addView(pill(c, a.yes, true) { onAnswer("yes") }, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f).apply { marginStart = Ui.dpi(c, 5f) })
        card.addView(row, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply { topMargin = Ui.dpi(c, 24f) })

        val wrapper = FrameLayout(c)
        wrapper.addView(card, FrameLayout.LayoutParams(cw, ViewGroup.LayoutParams.WRAP_CONTENT, Gravity.CENTER).apply { topMargin = Ui.dpi(c, 36f) })
        return glassScreen(c, { CheckScene(c, translucent) }, 1, card, wrapper)
    }
}

/**
 * Ventana a pantalla completa SUPERPUESTA a cualquier app (permiso «Mostrar sobre otras apps»).
 * Se usa cuando el teléfono está encendido y desbloqueado, donde Android solo mostraría una
 * notificación emergente. Con el teléfono bloqueado o con la pantalla apagada se abre la Activity
 * mediante la notificación de pantalla completa. En Android 12+ la app de detrás se ve desenfocada.
 */
object OverlayScreens {
    private var view: View? = null

    fun canShow(c: Context): Boolean {
        if (Build.VERSION.SDK_INT >= 23 && !Settings.canDrawOverlays(c)) return false
        val pm = c.getSystemService(Context.POWER_SERVICE) as PowerManager
        val km = c.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        return pm.isInteractive && !km.isKeyguardLocked
    }

    @Suppress("DEPRECATION")
    private fun realSize(wm: WindowManager): Pair<Int, Int> {
        if (Build.VERSION.SDK_INT >= 30) {
            val b = wm.maximumWindowMetrics.bounds
            return Pair(b.width(), b.height())
        }
        val dm = DisplayMetrics()
        wm.defaultDisplay.getRealMetrics(dm)
        return Pair(dm.widthPixels, dm.heightPixels)
    }

    private fun blurSupported(c: Context): Boolean {
        if (Build.VERSION.SDK_INT < 31) return false
        return (c.applicationContext.getSystemService(Context.WINDOW_SERVICE) as WindowManager).isCrossWindowBlurEnabled
    }

    @Suppress("DEPRECATION")
    private fun add(c: Context, v: View, blur: Boolean): Boolean {
        dismiss(c)
        val wm = c.applicationContext.getSystemService(Context.WINDOW_SERVICE) as WindowManager
        val type = if (Build.VERSION.SDK_INT >= 26) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY else WindowManager.LayoutParams.TYPE_PHONE
        var flags = WindowManager.LayoutParams.FLAG_FULLSCREEN or
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
            WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
            WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or
            WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED
        if (blur) flags = flags or WindowManager.LayoutParams.FLAG_BLUR_BEHIND
        // Tamaño REAL de la pantalla (con las barras): MATCH_PARENT deja fuera la barra de navegación.
        val (sw, sh) = realSize(wm)
        val lp = WindowManager.LayoutParams(sw, sh, type, flags, PixelFormat.TRANSLUCENT)
        lp.gravity = Gravity.TOP or Gravity.START
        lp.x = 0
        lp.y = 0
        if (Build.VERSION.SDK_INT >= 28) {
            lp.layoutInDisplayCutoutMode = if (Build.VERSION.SDK_INT >= 30) {
                WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
            } else {
                WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            }
        }
        if (!blur) v.setBackgroundColor(Color.parseColor("#05080F")) // sin desenfoque: nunca se ve lo de detrás
        if (blur && Build.VERSION.SDK_INT >= 31) lp.blurBehindRadius = 45
        return try {
            wm.addView(v, lp)
            view = v
            true
        } catch (e: Exception) {
            false
        }
    }

    fun showAdhan(c: Context, a: AdhanAlarm): Boolean {
        if (!canShow(c)) return false
        val app = c.applicationContext
        val blur = blurSupported(app)
        return add(app, ScreenViews.adhan(app, a, blur) {
            app.startService(Intent(app, AdhanService::class.java).setAction(AdhanService.ACTION_STOP))
            dismiss(app)
        }, blur)
    }

    fun showCheck(c: Context, a: AdhanAlarm): Boolean {
        if (!canShow(c)) return false
        val app = c.applicationContext
        val blur = blurSupported(app)
        return add(app, ScreenViews.check(app, a, blur) { ans ->
            PrayerAnswers.record(app, a, ans)
            dismiss(app)
        }, blur)
    }

    fun dismiss(c: Context) {
        val v = view ?: return
        view = null
        try {
            (c.applicationContext.getSystemService(Context.WINDOW_SERVICE) as WindowManager).removeView(v)
        } catch (e: Exception) {
        }
    }
}

/** Se abre al llegar la hora de la oración, mientras suena el Adhan (teléfono bloqueado o pantalla apagada). */
class AdhanAlarmActivity : Activity() {
    private var ended: BroadcastReceiver? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        Ui.showOverLock(this)
        val a = AdhanStore.find(this, intent.getIntExtra("id", Int.MIN_VALUE))
        if (a == null) {
            finish()
            return
        }
        setContentView(ScreenViews.adhan(this, a) {
            startService(Intent(this, AdhanService::class.java).setAction(AdhanService.ACTION_STOP))
            finish()
        })
        Ui.immersive(window)
        // Cuando termina el Adhan, la pantalla se cierra sola.
        val rx = object : BroadcastReceiver() {
            override fun onReceive(context: Context, i: Intent) { finish() }
        }
        ended = rx
        val f = IntentFilter(AdhanService.ACTION_ENDED)
        if (Build.VERSION.SDK_INT >= 33) registerReceiver(rx, f, Context.RECEIVER_NOT_EXPORTED) else registerReceiver(rx, f)
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) Ui.immersive(window) // si el usuario descubre una barra, vuelve a ocultarse
    }

    override fun onDestroy() {
        ended?.let { try { unregisterReceiver(it) } catch (e: Exception) { } }
        super.onDestroy()
    }
}

/** Se abre 10 minutos después (teléfono bloqueado o pantalla apagada): ¿has realizado tu oración? */
class PrayerCheckActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        Ui.showOverLock(this)
        val a = AdhanStore.find(this, intent.getIntExtra("id", Int.MIN_VALUE))
        if (a == null) {
            finish()
            return
        }
        setContentView(ScreenViews.check(this, a) { ans ->
            PrayerAnswers.record(this, a, ans)
            finish()
        })
        Ui.immersive(window)
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) Ui.immersive(window)
    }
}
