import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';

/// The rendering quality used by Flutter-drawn glass materials.
enum LiquidGlassMaterialQuality { auto, rich, simplified, opaque }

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

  static LiquidGlassMaterialCapabilities get defaults =>
      LiquidGlassMaterialCapabilities(
        // The first frame is intentionally conservative. The Android plugin
        // upgrades this to true after querying the public platform capability.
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
  static final ValueNotifier<LiquidGlassMaterialCapabilities> notifier =
      ValueNotifier<LiquidGlassMaterialCapabilities>(
        LiquidGlassMaterialCapabilities.defaults,
      );
  static Future<void>? _load;

  static Future<void> ensureLoaded() {
    if (defaultTargetPlatform != TargetPlatform.android || kIsWeb) {
      // Widget tests can change [defaultTargetPlatform] between variants.
      // Restore the platform-local default instead of leaking an Android
      // capability into an iOS or desktop variant.
      notifier.value = LiquidGlassMaterialCapabilities.defaults;
      return Future<void>.value();
    }
    if (_load != null) return _load!;
    _load = _readPlatformCapabilities();
    return _load!;
  }

  static Future<void> _readPlatformCapabilities() async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'getCapabilities',
      );
      if (raw == null) return;
      notifier.value = notifier.value.copyWith(
        supportsBackdropFilter:
            raw['supportsBackdropFilter'] as bool? ??
            notifier.value.supportsBackdropFilter,
        isLowEndDevice: raw['isLowEndDevice'] as bool? ?? false,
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
