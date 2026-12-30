package dev.starroyhq.flutter_adaptive_liquid_glass

import android.app.ActivityManager
import android.content.Context
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Exposes public Android device capability information to the Flutter
 * material fallback. No vendor or private rendering API is used here.
 */
class FlutterAdaptiveLiquidGlassPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private var channel: MethodChannel? = null
    private var context: Context? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(
            binding.binaryMessenger,
            "flutter_adaptive_liquid_glass/capabilities",
        ).also { it.setMethodCallHandler(this) }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "getCapabilities") {
            result.notImplemented()
            return
        }
        val activityManager = context?.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager
        result.success(
            mapOf(
                "supportsBackdropFilter" to true,
                "isLowEndDevice" to (activityManager?.isLowRamDevice ?: false),
            ),
        )
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
        context = null
    }
}
