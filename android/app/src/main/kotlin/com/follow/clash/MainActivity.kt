package com.follow.clash

import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.text.TextUtils
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.TextView
import com.follow.clash.plugins.AppPlugin
import com.follow.clash.plugins.BatteryPlugin
import com.follow.clash.plugins.LinkPlugin
import com.follow.clash.plugins.ServicePlugin
import com.follow.clash.plugins.WifiSsidPlugin
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.renderer.FlutterUiDisplayListener
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var nativeStatusView: TextView? = null

    @Volatile
    private var nativePhase = "Android Activity starting."

    @Volatile
    private var dartPhase = "Dart main not reported."

    private var startupChannel: MethodChannel? = null

    private val flutterUiListener = object : FlutterUiDisplayListener {
        override fun onFlutterUiDisplayed() {
            setNativePhase("Flutter renderer reports that UI pixels were displayed.")
        }

        override fun onFlutterUiNoLongerDisplayed() {
            setNativePhase("Flutter renderer stopped displaying UI pixels.")
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        requestHighestRefreshRate()
        installNativeStatusView()
        flutterEngine?.renderer?.let { renderer ->
            if (renderer.isDisplayingFlutterUi) {
                setNativePhase("Flutter first frame was already reported.")
            }
        } ?: setNativePhase("Android Activity started, but FlutterEngine is unavailable.")
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        setNativePhase("FlutterEngine created; registering generated plugins.")
        super.configureFlutterEngine(flutterEngine)
        setNativePhase("Registering application plugins.")
        flutterEngine.plugins.add(AppPlugin())
        flutterEngine.plugins.add(BatteryPlugin())
        flutterEngine.plugins.add(LinkPlugin())
        flutterEngine.plugins.add(ServicePlugin())
        flutterEngine.plugins.add(WifiSsidPlugin())
        ServiceState.attachFlutterEngine(flutterEngine)

        startupChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.follow.clash/startup_diagnostics",
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                if (call.method == "hide") {
                    runOnUiThread { nativeStatusView?.visibility = View.GONE }
                    result.success(null)
                } else if (call.method != "setStatus") {
                    result.notImplemented()
                } else {
                    val status = call.arguments as? String
                    if (status == null) {
                        result.error("INVALID_STATUS", "Expected a string status.", null)
                    } else {
                        dartPhase = status
                        refreshNativeStatus()
                        result.success(null)
                    }
                }
            }
        }

        val renderer = flutterEngine.renderer
        renderer.addIsDisplayingFlutterUiListener(flutterUiListener)
        setNativePhase(
            if (renderer.isDisplayingFlutterUi) {
                "Flutter first frame was already reported."
            } else {
                "FlutterEngine ready; waiting for the first Flutter UI frame."
            },
        )
    }

    /// 不少国产系统默认只给 Flutter 60Hz，这里请求同分辨率下刷新率最高的显示模式。
    private fun requestHighestRefreshRate() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return
        runCatching {
            val display = display ?: return
            val current = display.mode
            val best = display.supportedModes
                .filter {
                    it.physicalWidth == current.physicalWidth &&
                        it.physicalHeight == current.physicalHeight
                }
                .maxByOrNull { it.refreshRate } ?: return
            if (best.modeId != current.modeId || window.attributes.preferredDisplayModeId != best.modeId) {
                window.attributes = window.attributes.apply {
                    preferredDisplayModeId = best.modeId
                    preferredRefreshRate = best.refreshRate
                }
            }
        }
    }

    private fun installNativeStatusView() {
        val content = findViewById<ViewGroup>(android.R.id.content) ?: return
        val density = resources.displayMetrics.density
        fun dp(value: Int) = (value * density).toInt()

        nativeStatusView = TextView(this).apply {
            setBackgroundColor(Color.rgb(31, 40, 54))
            setTextColor(Color.WHITE)
            textSize = 12f
            setPadding(dp(12), dp(9), dp(12), dp(9))
            maxLines = 4
            ellipsize = TextUtils.TruncateAt.END
            elevation = dp(16).toFloat()
            importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_YES
        }
        val params = FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            ViewGroup.LayoutParams.WRAP_CONTENT,
            Gravity.TOP,
        ).apply {
            setMargins(dp(8), dp(8), dp(8), 0)
        }
        content.addView(nativeStatusView, params)
        refreshNativeStatus()
    }

    private fun setNativePhase(value: String) {
        nativePhase = value
        refreshNativeStatus()
    }

    private fun refreshNativeStatus() {
        val status = "Native: $nativePhase\nDart: $dartPhase"
        runOnUiThread { nativeStatusView?.text = status }
    }

    override fun onDestroy() {
        startupChannel?.setMethodCallHandler(null)
        flutterEngine?.renderer?.removeIsDisplayingFlutterUiListener(flutterUiListener)
        flutterEngine?.let(ServiceState::detachFlutterEngine)
        super.onDestroy()
    }
}
