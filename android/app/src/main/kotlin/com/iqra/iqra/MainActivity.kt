package com.iqra.iqra

import android.os.Bundle
import android.os.Build
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import com.qmdeve.liquidglass.widget.LiquidGlassView
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.android.FlutterView
import io.flutter.embedding.android.RenderMode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private data class GlassRegion(
        val left: Float,
        val top: Float,
        val width: Float,
        val height: Float,
        val radius: Float,
    )

    private companion object {
        const val CHANNEL = "iqra/liquid_glass"
        const val BAR_TAG = "iqra-liquid-glass-bar"
        const val LENS_TAG = "iqra-liquid-glass-selection-lens"
        const val REGION_TAG = "iqra-liquid-glass-region"
    }

    private var glassBar: LiquidGlassView? = null
    private var selectionLens: LiquidGlassView? = null
    private var selectedIndex = 0
    private var itemCount = 5
    private var isRtl = false
    private var lensDragging = false
    private var dragFraction: Float? = null
    private var navigationVisible = true
    private val glassRegions = linkedMapOf<String, GlassRegion>()

    /**
     * AndroidLiquidGlassView records its source with View.draw(Canvas).
     * Texture mode makes Flutter's rendered frame available to that capture;
     * SurfaceView mode would sit outside the Android view canvas.
     */
    override fun getRenderMode(): RenderMode = RenderMode.texture

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        AdhanPlugin.unregister()
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.decorView.post { installLiquidGlassOverlay() }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        AdhanPlugin.register(this, flutterEngine) // Adhan, alarmas y seguimiento de oraciones
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setSelectedIndex" -> {
                        selectedIndex = call.argument<Int>("index") ?: 0
                        itemCount = (call.argument<Int>("count") ?: 5).coerceAtLeast(1)
                        isRtl = call.argument<Boolean>("rtl") ?: false
                        if (!lensDragging) updateSelectionLens()
                        result.success(null)
                    }
                    "setLensDrag" -> {
                        lensDragging = call.argument<Boolean>("active") ?: false
                        itemCount = (call.argument<Int>("count") ?: itemCount).coerceAtLeast(1)
                        isRtl = call.argument<Boolean>("rtl") ?: isRtl
                        dragFraction = call.argument<Double>("position")?.toFloat()?.coerceIn(0f, 1f)
                        selectionLens?.animate()
                            ?.scaleX(if (lensDragging) 1.04f else 1.0f)
                            ?.scaleY(if (lensDragging) 1.04f else 1.0f)
                            ?.setDuration(if (lensDragging) 110L else 180L)
                            ?.start()
                        updateSelectionLens()
                        result.success(null)
                    }
                    "setNavigationVisible" -> {
                        navigationVisible = call.argument<Boolean>("visible") ?: true
                        updateNavigationVisibility()
                        result.success(null)
                    }
                    "registerGlassRegion" -> {
                        val id = call.argument<String>("id")
                        if (id == null) {
                            result.error("INVALID_REGION", "Missing region id", null)
                        } else {
                            glassRegions[id] = GlassRegion(
                                left = call.argument<Double>("left")?.toFloat() ?: 0f,
                                top = call.argument<Double>("top")?.toFloat() ?: 0f,
                                width = call.argument<Double>("width")?.toFloat() ?: 0f,
                                height = call.argument<Double>("height")?.toFloat() ?: 0f,
                                radius = call.argument<Double>("radius")?.toFloat() ?: 24f,
                            )
                            syncGlassRegion(id)
                            result.success(null)
                        }
                    }
                    "unregisterGlassRegion" -> {
                        val id = call.argument<String>("id")
                        if (id != null) {
                            glassRegions.remove(id)
                            val root = findViewById<ViewGroup>(android.R.id.content)
                            root?.findViewWithTag<View>("$REGION_TAG:$id")?.let { glass ->
                                // No retirar el RenderNode mientras AndroidLiquidGlassView puede
                                // estar capturando Flutter. Mantenerlo oculto permite reutilizarlo
                                // y evita el cierre nativo observado al cambiar de mes o de rama.
                                glass.visibility = View.GONE
                            }
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun installLiquidGlassOverlay() {
        val root = findViewById<ViewGroup>(android.R.id.content) ?: return
        val flutterView = findFlutterView(root) ?: return
        if (root.findViewWithTag<View>(BAR_TAG) != null) {
            updateSelectionLens()
            return
        }

        val glass = LiquidGlassView(this).apply {
            tag = BAR_TAG
            isClickable = false
            isFocusable = false
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
            // Valores base del ejemplo oficial de AndroidLiquidGlassView.
            setCornerRadius(dp(30f))
            setRefractionHeight(dp(10f))
            setRefractionOffset(dp(18f))
            // El fondo queda algo más desenfocado; los iconos siguen siendo
            // widgets Flutter independientes por encima de esta capa.
            setBlurRadius(4.0f)
            setDispersion(0.10f)
            setTintColorRed(0.82f)
            setTintColorGreen(0.90f)
            setTintColorBlue(1.0f)
            setTintAlpha(0.055f)
            setTouchEffectEnabled(false)
            bind(flutterView)
        }

        val barParams = FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            dp(60f).toInt(),
            Gravity.BOTTOM
        ).apply {
            leftMargin = dp(24f).toInt()
            rightMargin = dp(24f).toInt()
            bottomMargin = dp(12f).toInt() + systemBottomInset(root)
        }
        root.addView(glass, barParams)
        glassBar = glass

        val lens = LiquidGlassView(this).apply {
            tag = LENS_TAG
            isClickable = false
            isFocusable = false
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
            setCornerRadius(dp(24f))
            setRefractionHeight(dp(8f))
            setRefractionOffset(dp(16f))
            setBlurRadius(2.0f)
            setDispersion(0.08f)
            setTintColorRed(0.86f)
            setTintColorGreen(0.93f)
            setTintColorBlue(1.0f)
            setTintAlpha(0.045f)
            setTouchEffectEnabled(false)
            bind(flutterView)
        }
        root.addView(lens, FrameLayout.LayoutParams(dp(62f).toInt(), dp(48f).toInt()))
        selectionLens = lens
        updateNavigationVisibility()
        root.addOnLayoutChangeListener { _, _, _, _, _, _, _, _, _ ->
            updateSelectionLens()
            glassRegions.keys.forEach(::syncGlassRegion)
        }
        updateSelectionLens()
        glassRegions.keys.forEach(::syncGlassRegion)
    }

    private fun syncGlassRegion(id: String) {
        val root = findViewById<ViewGroup>(android.R.id.content) ?: return
        val flutterView = findFlutterView(root) ?: return
        val region = glassRegions[id] ?: return
        if (region.width <= 0f || region.height <= 0f) return

        val tag = "$REGION_TAG:$id"
        val glass = root.findViewWithTag<LiquidGlassView>(tag) ?: LiquidGlassView(this).apply {
            this.tag = tag
            isClickable = false
            isFocusable = false
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
            setRefractionHeight(dp(10f))
            setRefractionOffset(dp(18f))
            setBlurRadius(2.0f)
            setDispersion(0.10f)
            setTintColorRed(0.82f)
            setTintColorGreen(0.90f)
            setTintColorBlue(1.0f)
            setTintAlpha(0.055f)
            setTouchEffectEnabled(false)
            bind(flutterView)
        }.also { root.addView(it) }

        // Una región puede haber sido ocultada durante el cambio de página y volver
        // a registrarse antes de que se ejecute la retirada diferida.
        glass.visibility = View.VISIBLE

        val density = resources.displayMetrics.density
        val params = (glass.layoutParams as? FrameLayout.LayoutParams)
            ?: FrameLayout.LayoutParams(0, 0)
        params.width = (region.width * density).toInt()
        params.height = (region.height * density).toInt()
        params.leftMargin = (region.left * density).toInt()
        params.topMargin = (region.top * density).toInt()
        glass.setCornerRadius(dp(region.radius))
        glass.layoutParams = params
    }

    private fun updateSelectionLens() {
        val root = findViewById<ViewGroup>(android.R.id.content) ?: return
        val lens = selectionLens ?: root.findViewWithTag(LENS_TAG) ?: return
        val bar = glassBar ?: root.findViewWithTag(BAR_TAG) ?: return
        val barWidth = bar.width
        if (barWidth <= 0) return

        val slotWidth = barWidth.toFloat() / itemCount
        val lensWidth = dp(62f)
        val lensHeight = dp(48f)
        val lp = (lens.layoutParams as? FrameLayout.LayoutParams)
            ?: FrameLayout.LayoutParams(lensWidth.toInt(), lensHeight.toInt())
        lp.width = lensWidth.toInt()
        lp.height = lensHeight.toInt()
        val center = if (lensDragging && dragFraction != null) {
            // Drag position is already a visual left-to-right coordinate.
            bar.left + barWidth * dragFraction!!
        } else {
            // Selected indices are logical; mirror their slot in RTL.
            val visualIndex = if (isRtl) itemCount - 1 - selectedIndex else selectedIndex
            bar.left + slotWidth * (visualIndex + 0.5f)
        }
        lp.leftMargin = (center - lensWidth / 2f).toInt()
        lp.topMargin = bar.top + dp(6f).toInt()
        lens.layoutParams = lp
        lens.bringToFront()
    }

    private fun updateNavigationVisibility() {
        val visibility = if (navigationVisible) View.VISIBLE else View.GONE
        glassBar?.visibility = visibility
        selectionLens?.visibility = visibility
    }

    private fun systemBottomInset(root: View): Int {
        val insets = root.rootWindowInsets ?: return 0
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            insets.getInsets(android.view.WindowInsets.Type.navigationBars()).bottom
        } else {
            @Suppress("DEPRECATION")
            insets.systemWindowInsetBottom
        }
    }

    private fun findFlutterView(view: View): FlutterView? {
        if (view is FlutterView) return view
        if (view !is ViewGroup) return null
        for (index in 0 until view.childCount) {
            findFlutterView(view.getChildAt(index))?.let { return it }
        }
        return null
    }

    private fun dp(value: Float): Float = value * resources.displayMetrics.density
}
