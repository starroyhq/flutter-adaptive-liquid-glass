import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'material_capabilities.dart';
import 'theme.dart';
import 'native_surface.dart';
import 'native_visibility.dart';

/// Fallback materials differ by placement; native system material is unchanged.
enum LiquidGlassSurfaceStyle { floating, control }

/// A bounded glass background. Text, editing and gestures remain in Flutter.
///
/// Keep these surfaces on navigation and floating controls. Large scrolling
/// regions need a solid background to keep reading contrast and raster cost stable.
class LiquidGlassSurface extends StatelessWidget {
  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.radius = 24,
    this.padding = EdgeInsets.zero,
    this.tint,
    this.style = LiquidGlassSurfaceStyle.floating,
  }) : assert(radius >= 0);

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;

  /// Overrides the neutral material color. Custom tints must be paired with
  /// suitable foreground colors by the caller; their contrast is not inferred.
  final Color? tint;
  final LiquidGlassSurfaceStyle style;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final overrides = LiquidGlassTheme.of(context).colors;
    final mode = LiquidGlassTheme.modeOf(context);
    final dark = theme.brightness == Brightness.dark;
    final borderRadius = BorderRadius.circular(radius);
    final resolvedTint = tint ?? overrides.surfaceTint;
    // Keep the subtree shape stable when adding/removing a palette so editors
    // and other stateful content are not recreated during a color change.
    final content = DefaultTextStyle.merge(
      style: TextStyle(color: overrides.foreground),
      child: IconTheme.merge(
        data: IconThemeData(color: overrides.foreground),
        child: Padding(padding: padding, child: child),
      ),
    );
    if (mode == LiquidGlassMode.native) {
      // Flutter content remains painted; only the native material leaves the
      // compositor while its route is covered by another native/Flutter layer.
      return Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: NativeVisibility(
                // While a route above hides the native material, the content
                // keeps an opaque Flutter material instead of floating over
                // the page, as a sheet does under an alert.
                // Its tone is the system material's over a plain page: 6% of
                // the way from the surface to the foreground.
                replacement: DecoratedBox(
                  decoration: BoxDecoration(
                    color:
                        resolvedTint?.withValues(alpha: 1) ??
                        Color.lerp(
                          theme.colorScheme.surface,
                          theme.colorScheme.onSurface,
                          .06,
                        ),
                    borderRadius: borderRadius,
                  ),
                ),
                child: NativeSurface(
                  radius: radius,
                  dark: dark,
                  tint: resolvedTint,
                  backgroundColor:
                      (overrides.surfaceTint ?? theme.colorScheme.surface)
                          .withValues(alpha: .35),
                ),
              ),
            ),
          ),
          // Ink, scroll viewports and row highlights are rectangular; clip them
          // to the glass shape as the fallback paths do.
          ClipRRect(borderRadius: borderRadius, child: content),
        ],
      );
    }
    final highContrast = MediaQuery.highContrastOf(context);
    final control = style == LiquidGlassSurfaceStyle.control;
    return _LiquidGlassFallbackMaterial(
      borderRadius: borderRadius,
      radius: radius,
      dark: dark,
      control: control,
      highContrast: highContrast,
      tint: resolvedTint,
      mode: mode,
      themeData: LiquidGlassTheme.of(context),
      child: content,
    );
  }
}

class _LiquidGlassFallbackMaterial extends StatefulWidget {
  const _LiquidGlassFallbackMaterial({
    required this.borderRadius,
    required this.radius,
    required this.child,
    required this.dark,
    required this.control,
    required this.highContrast,
    required this.tint,
    required this.mode,
    required this.themeData,
  });

  final BorderRadius borderRadius;
  final double radius;
  final Widget child;
  final bool dark;
  final bool control;
  final bool highContrast;
  final Color? tint;
  final LiquidGlassMode mode;
  final LiquidGlassThemeData themeData;

  @override
  State<_LiquidGlassFallbackMaterial> createState() =>
      _LiquidGlassFallbackMaterialState();
}

class _LiquidGlassFallbackMaterialState
    extends State<_LiquidGlassFallbackMaterial> {
  @override
  void initState() {
    super.initState();
    LiquidGlassMaterialCapabilitiesStore.ensureLoaded();
  }

  @override
  Widget build(BuildContext context) {
    final scopeCapabilities = LiquidGlassMaterialCapabilitiesScope.maybeOf(
      context,
    );
    return ValueListenableBuilder<LiquidGlassMaterialCapabilities>(
      valueListenable: LiquidGlassMaterialCapabilitiesStore.notifier,
      builder: (context, storedCapabilities, _) =>
          _buildMaterial(context, scopeCapabilities ?? storedCapabilities),
    );
  }

  Widget _buildMaterial(
    BuildContext context,
    LiquidGlassMaterialCapabilities capabilities,
  ) {
    final colors = Theme.of(context).colorScheme;
    final overrides = widget.themeData.colors;
    final foreground = overrides.foreground ?? colors.onSurface;
    final quality = _resolveQuality(capabilities);
    final opaque = quality == LiquidGlassMaterialQuality.opaque;
    final fillBase =
        widget.tint ??
        (widget.dark
            ? (widget.control
                  ? const Color(0xff2c2c2e)
                  : const Color(0xff1c1c1e))
            : Colors.white);
    final fill =
        (opaque
                ? (widget.tint ??
                      (widget.dark ? colors.surfaceContainer : colors.surface))
                : fillBase)
            .withValues(
              alpha: opaque
                  ? 1
                  : (capabilities.supportsBackdropFilter
                        ? (quality == LiquidGlassMaterialQuality.rich
                              ? .66
                              : .82)
                        : 1),
            );
    final borderColor = widget.highContrast
        ? foreground.withValues(alpha: .65)
        : overrides.border ??
              (opaque
                  ? foreground.withValues(alpha: .24)
                  : (widget.dark ? Colors.white : Colors.black).withValues(
                      alpha: widget.dark ? .13 : .09,
                    ));
    final solid = opaque || widget.highContrast;
    final decoration = BoxDecoration(
      color: fill,
      borderRadius: widget.borderRadius,
      border: Border.all(
        color: borderColor,
        width: widget.highContrast ? 1.25 : (opaque ? .75 : 1),
      ),
      boxShadow: solid
          ? null
          : [
              BoxShadow(
                color:
                    overrides.shadow ??
                    Colors.black.withValues(alpha: widget.dark ? .28 : .08),
                blurRadius: widget.control ? 12 : 16,
                offset: const Offset(0, 4),
              ),
            ],
    );

    Widget material = DecoratedBox(decoration: decoration, child: widget.child);
    if (quality != LiquidGlassMaterialQuality.opaque &&
        capabilities.supportsBackdropFilter) {
      final sigma = quality == LiquidGlassMaterialQuality.rich
          ? widget.themeData.blurSigma
          : (widget.themeData.blurSigma * .5).clamp(4, 12).toDouble();
      material = BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        blendMode: BlendMode.srcOver,
        child: material,
      );
    }
    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: CustomPaint(
        foregroundPainter: opaque || widget.highContrast
            ? null
            : _LiquidGlassEdgePainter(
                radius: widget.radius,
                dark: widget.dark,
                refractive: quality == LiquidGlassMaterialQuality.rich,
              ),
        child: material,
      ),
    );
  }

  LiquidGlassMaterialQuality _resolveQuality(
    LiquidGlassMaterialCapabilities capabilities,
  ) {
    if (widget.mode == LiquidGlassMode.opaque || widget.highContrast) {
      return LiquidGlassMaterialQuality.opaque;
    }
    switch (widget.themeData.materialQuality) {
      case LiquidGlassMaterialQuality.opaque:
        return LiquidGlassMaterialQuality.opaque;
      case LiquidGlassMaterialQuality.simplified:
        return LiquidGlassMaterialQuality.simplified;
      case LiquidGlassMaterialQuality.rich:
        return capabilities.supportsBackdropFilter
            ? LiquidGlassMaterialQuality.rich
            : LiquidGlassMaterialQuality.simplified;
      case LiquidGlassMaterialQuality.auto:
        return capabilities.isLowEndDevice
            ? LiquidGlassMaterialQuality.simplified
            : (capabilities.supportsBackdropFilter
                  ? LiquidGlassMaterialQuality.rich
                  : LiquidGlassMaterialQuality.simplified);
    }
  }
}

class _LiquidGlassEdgePainter extends CustomPainter {
  const _LiquidGlassEdgePainter({
    required this.radius,
    required this.dark,
    required this.refractive,
  });

  final double radius;
  final bool dark;
  final bool refractive;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final shader = ui.Gradient.linear(
      const Offset(0, 0),
      Offset(size.width, size.height),
      [
        Colors.white.withValues(alpha: dark ? .26 : .72),
        Colors.white.withValues(alpha: dark ? .06 : .22),
        Colors.transparent,
      ],
      const [0, .35, 1],
    );
    if (refractive) {
      canvas.save();
      canvas.clipRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
      final sheen = Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(size.width, size.height),
          [
            Colors.white.withValues(alpha: dark ? .06 : .14),
            Colors.transparent,
          ],
        );
      canvas.drawRect(rect, sheen);
      canvas.restore();
    }
    final paint = Paint()
      ..shader = shader
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(.5), Radius.circular(radius)),
      paint,
    );
  }

  @override
  bool shouldRepaint(_LiquidGlassEdgePainter oldDelegate) =>
      radius != oldDelegate.radius ||
      dark != oldDelegate.dark ||
      refractive != oldDelegate.refractive;
}
