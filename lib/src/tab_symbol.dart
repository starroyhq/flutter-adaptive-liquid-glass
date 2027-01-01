import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _channel = MethodChannel('flutter_adaptive_liquid_glass/tab-symbol');

/// Check the whole bar in one round trip. Only missing symbols need Dart
/// rasterization; valid symbols keep UIKit sizing, variants and rendering.
Future<Set<String>> missingTabSymbols(Set<String> names) async {
  if (names.isEmpty) return const {};
  try {
    final missing = await _channel.invokeListMethod<String>(
      'missingTabSymbols',
      names.toList(),
    );
    return missing?.toSet() ?? const {};
  } on MissingPluginException {
    // An older plugin still accepts the original SF Symbol payload.
    return const {};
  } on PlatformException {
    return const {};
  }
}

/// A device-generated SF Symbol mask. Both the horizontal layout and the
/// glyph listen to the same result. Neither tint nor selection needs a reload.
class TabSymbolImage extends ChangeNotifier {
  TabSymbolImage._(this.scale);
  final double scale;
  double? width;
  Uint8List? bytes;
  static final _cache = <Object, TabSymbolImage>{};

  static TabSymbolImage? resolve(
    BuildContext context,
    String? name, {
    required bool inline,
    bool action = false,
    bool preview = false,
  }) {
    if (name == null ||
        name.isEmpty ||
        kIsWeb ||
        defaultTargetPlatform != TargetPlatform.iOS) {
      return null;
    }
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final bold = MediaQuery.boldTextOf(context);
    final key = (name, inline, action, preview, ratio, rtl, bold);
    final previous = _cache[key];
    if (previous != null) return previous;
    if (_cache.length >= 64) _cache.remove(_cache.keys.first);
    final image = _cache[key] = TabSymbolImage._(ratio);
    unawaited(
      image._load({
        'name': name,
        'scale': ratio,
        'inline': inline,
        'action': action,
        'preview': preview,
        'rtl': rtl,
        'bold': bold,
      }),
    );
    return image;
  }

  Future<void> _load(Map<String, Object> arguments) async {
    try {
      final result = await _channel.invokeMapMethod<String, Object?>(
        'tabSymbol',
        arguments,
      );
      final data = result?['png'];
      final size = result?['width'];
      if (data is! Uint8List || data.isEmpty) return;
      if (size is num && size.isFinite && size > 0) width = size.toDouble();
      bytes = data;
      notifyListeners();
    } on MissingPluginException {
      // The host can embed the Dart package without the optional plugin.
    } on PlatformException {
      // Keep the portable icon.
    }
  }
}

/// The bottom bar is Flutter-rendered on older iOS, but the device can
/// still supply its own symbols. Only cache untinted masks in this process.
class TabSymbol extends StatelessWidget {
  const TabSymbol({
    super.key,
    required this.icon,
    required this.symbol,
    required this.color,
    this.inline = false,
    this.action = false,
    this.preview = false,
  });

  final IconData icon;
  final String? symbol;
  final Color color;
  final bool inline;
  final bool action;
  final bool preview;

  @override
  Widget build(BuildContext context) {
    final fallback = Icon(
      icon,
      size: preview
          ? 80
          : inline
          ? 22
          : action && icon == Icons.search
          ? 32
          : 30,
      color: color,
      applyTextScaling: false,
    );
    final mask = TabSymbolImage.resolve(
      context,
      symbol,
      inline: inline,
      action: action,
      preview: preview,
    );
    if (mask == null) return fallback;
    return ListenableBuilder(
      listenable: mask,
      builder: (context, _) {
        final bytes = mask.bytes;
        if (bytes == null) return fallback;
        return Image.memory(
          bytes,
          scale: mask.scale,
          color: color,
          excludeFromSemantics: true,
          frameBuilder: (_, child, frame, _) =>
              frame == null ? fallback : child,
          errorBuilder: (_, _, _) => fallback,
        );
      },
    );
  }
}
