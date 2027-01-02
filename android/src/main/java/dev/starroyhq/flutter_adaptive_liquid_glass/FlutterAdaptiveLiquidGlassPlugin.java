package dev.starroyhq.flutter_adaptive_liquid_glass;

import android.app.ActivityManager;
import android.content.Context;
import androidx.annotation.NonNull;
import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import java.util.HashMap;
import java.util.Map;

/** Exposes the public Android low-memory signal to Flutter's glass fallback. */
public final class FlutterAdaptiveLiquidGlassPlugin
    implements FlutterPlugin, MethodChannel.MethodCallHandler {
  private MethodChannel channel;
  private Context context;

  @Override
  public void onAttachedToEngine(@NonNull FlutterPluginBinding binding) {
    context = binding.getApplicationContext();
    channel = new MethodChannel(
        binding.getBinaryMessenger(), "flutter_adaptive_liquid_glass/capabilities");
    channel.setMethodCallHandler(this);
  }

  @Override
  public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
    if (!"getCapabilities".equals(call.method)) {
      result.notImplemented();
      return;
    }
    Object service = context == null ? null : context.getSystemService(Context.ACTIVITY_SERVICE);
    Map<String, Boolean> capabilities = new HashMap<>();
    capabilities.put("supportsBackdropFilter", true);
    capabilities.put("isLowEndDevice", service instanceof ActivityManager
        && ((ActivityManager) service).isLowRamDevice());
    result.success(capabilities);
  }

  @Override
  public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {
    if (channel != null) {
      channel.setMethodCallHandler(null);
      channel = null;
    }
    context = null;
  }
}
