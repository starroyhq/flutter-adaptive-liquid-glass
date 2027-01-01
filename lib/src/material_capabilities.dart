import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';

/// The rendering quality used by Flutter-drawn glass materials.
enum LiquidGlassMaterialQuality {
  /// Use the simplified material on low-memory devices.
  auto,

  /// Use the requested blur when the embedder supports it.
  rich,

  /// Use half the requested blur, capped at 12 logical pixels.
  simplified,

  /// Use a solid surface without a shadow or edge highlight.
  opaque,
}

/// Public capabilities used by the Flutter material fallback.
@immutable
class LiquidGlassMaterialCapabilities {
  const LiquidGlassMaterialCapabilities({
    required this.supportsBackdropFilter,
    this.isLowEndDevice = false,
  });

  /// Whether the current embedder can use a backdrop blur for this material.
  final bool supportsBackdropFilter;

  /// A public platform signal that the device should avoid expensive effects.
  final bool isLowEndDevice;

  /// The first frame and embedders without a capability provider use no blur.
  static const defaults = LiquidGlassMaterialCapabilities(
    supportsBackdropFilter: false,
  );

  LiquidGlassMaterialCapabilities copyWith({
    bool? supportsBackdropFilter,
    bool? isLowEndDevice,
  }) => LiquidGlassMaterialCapabilities(
    supportsBackdropFilter:
        supportsBackdropFilter ?? this.supportsBackdropFilter,
    isLowEndDevice: isLowEndDevice ?? this.isLowEndDevice,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LiquidGlassMaterialCapabilities &&
          supportsBackdropFilter == other.supportsBackdropFilter &&
          isLowEndDevice == other.isLowEndDevice;

  @override
  int get hashCode => Object.hash(supportsBackdropFilter, isLowEndDevice);
}

/// Optional capability override for embedders and tests.
class LiquidGlassMaterialCapabilitiesScope extends InheritedWidget {
  const LiquidGlassMaterialCapabilitiesScope({
    super.key,
    required this.capabilities,
    required super.child,
  });

  final LiquidGlassMaterialCapabilities capabilities;

  static LiquidGlassMaterialCapabilities? maybeOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<
            LiquidGlassMaterialCapabilitiesScope
          >()
          ?.capabilities;

  @override
  bool updateShouldNotify(LiquidGlassMaterialCapabilitiesScope oldWidget) =>
      capabilities != oldWidget.capabilities;
}

/// Loads the platform capability signal once and notifies existing surfaces.
///
/// Android uses only the public `ActivityManager.isLowRamDevice` API. Missing
/// plugins and non-Android embedders retain the conservative Dart defaults.
class LiquidGlassMaterialCapabilitiesStore {
  LiquidGlassMaterialCapabilitiesStore._();

  static const _channel = MethodChannel(
    'flutter_adaptive_liquid_glass/capabilities',
  );
  static final _android = ValueNotifier(
    LiquidGlassMaterialCapabilities.defaults,
  );
  static Future<void>? _load;

  // A late Android reply must not affect other platforms in the same isolate.
  static ValueListenable<LiquidGlassMaterialCapabilities>? get notifier =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? _android
      : null;

  static Future<void> ensureLoaded() {
    if (notifier == null) return Future<void>.value();
    return _load ??= _readPlatformCapabilities();
  }

  static Future<void> _readPlatformCapabilities() async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'getCapabilities',
      );
      if (raw == null) return;
      _android.value = LiquidGlassMaterialCapabilities(
        supportsBackdropFilter: raw['supportsBackdropFilter'] == true,
        isLowEndDevice: raw['isLowEndDevice'] == true,
      );
    } on MissingPluginException {
      // Dart-only embedders use the defaults.
    } on PlatformException catch (error) {
      debugPrint(
        'flutter_adaptive_liquid_glass capabilities unavailable: ${error.code}',
      );
    }
  }
}

/// Only the small, bounded tab and confirmation surfaces opt in to blur
/// on older iOS. An explicit host policy wins, including a ban on filtering.
Widget withControlMaterial(
  BuildContext context,
  Widget Function(LiquidGlassMaterialCapabilities) build,
) {
  final override = LiquidGlassMaterialCapabilitiesScope.maybeOf(context);
  if (override != null) return build(override);
  final platform = LiquidGlassMaterialCapabilitiesStore.notifier;
  if (platform == null) {
    return build(
      LiquidGlassMaterialCapabilities(
        supportsBackdropFilter:
            !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS,
      ),
    );
  }
  unawaited(LiquidGlassMaterialCapabilitiesStore.ensureLoaded());
  return ValueListenableBuilder(
    valueListenable: platform,
    builder: (_, capabilities, _) => build(capabilities),
  );
}
