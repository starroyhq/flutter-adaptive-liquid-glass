import 'package:flutter/widgets.dart';

import 'native_platform.dart';
import 'window_geometry.dart';

/// Reuse the app's geometry scope when available. Standalone controls and
/// popup routes can also subscribe without requiring a MaterialApp builder.
Widget withWindowGeometry(
  BuildContext context,
  WidgetBuilder builder, {
  bool readSizeClasses = false,
}) {
  // iPadOS 26 already moves tabs and changes their capacity on window resize.
  if ((readSizeClasses
          ? liquidGlassPlatformSupported
          : mayHaveVerticalSystemBars) &&
      LiquidGlassWindowGeometry.maybeOf(context) == null) {
    return LiquidGlassWindowGeometryScope(child: Builder(builder: builder));
  }
  return builder(context);
}
