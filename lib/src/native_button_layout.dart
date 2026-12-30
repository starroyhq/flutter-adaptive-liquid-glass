import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Flutter measures the native button's content before the view is created.
/// A smaller native intrinsic width cannot clip the measured label.
@immutable
class NativeButtonLayout {
  const NativeButtonLayout(this.width, this.labelStyle, this.contentHeight);
  final double width;
  final TextStyle labelStyle;
  final double contentHeight;
  static const height = 48.0;
  static const barHeight = 44.0;
  static const smallHeight = 34.0;
  static const minimumHit = 44.0;
  static const padding = EdgeInsets.symmetric(horizontal: 16, vertical: 10);
  static const barPadding = EdgeInsets.symmetric(horizontal: 14, vertical: 8);
  static const smallPadding = EdgeInsets.symmetric(horizontal: 12, vertical: 6);
  static const iconSize = 22.0;
  static const smallIconSize = 18.0;
  static const imagePadding = 8.0;
  static const smallImagePadding = 6.0;

  /// The point size of an SF Symbol whose glyph is about as large as a
  /// Material icon of one point: a symbol's point size is a font size.
  static const symbolScale = 0.75;

  factory NativeButtonLayout.measure({
    required String? label,
    required bool hasIcon,
    required bool usesSfSymbol,
    required TextScaler textScaler,
    required TextDirection direction,
    String? detail,
    double? iconSize,
    bool menuIndicator = false,
    bool small = false,
    bool bar = false,
  }) {
    final baseHeight = bar
        ? barHeight
        : small
        ? smallHeight
        : height;
    final baseFont = small ? 15.0 : 17.0;
    final insets = bar
        ? barPadding
        : small
        ? smallPadding
        : padding;
    final defaultIcon = small ? smallIconSize : NativeButtonLayout.iconSize;
    final imgPad = small ? smallImagePadding : imagePadding;
    final effectiveScaler = bar ? TextScaler.noScaling : textScaler;
    final style = TextStyle(
      fontSize: effectiveScaler.scale(baseFont),
      fontWeight: FontWeight.w600,
    );
    if (label == null) return NativeButtonLayout(baseHeight, style, baseHeight);
    final painter = TextPainter(
      text: TextSpan(text: label, style: style),
      textDirection: direction,
      maxLines: 1,
    )..layout();
    // A symbol beside a title takes the title's font, otherwise the font size
    // matching the icon size; wide symbols are about 1.25 times that size.
    final glyph = iconSize ?? defaultIcon;
    final symbolFont = iconSize == null ? style.fontSize! : glyph * symbolScale;
    final iconWidth = hasIcon
        ? (usesSfSymbol ? symbolFont * 1.25 : glyph) + imgPad
        : 0.0;
    var detailWidth = 0.0;
    if (detail != null) {
      final detailPainter = TextPainter(
        text: TextSpan(
          text: ' $detail',
          style: style.copyWith(fontWeight: FontWeight.w400),
        ),
        textDirection: direction,
        maxLines: 1,
      )..layout();
      detailWidth = detailPainter.width;
      detailPainter.dispose();
    }
    // UIKit's pop-up indicator: a small chevron pair and its padding.
    final indicatorWidth = menuIndicator
        ? effectiveScaler.scale(baseFont) + 6
        : 0.0;
    final width = math.max(
      baseHeight,
      (painter.width +
              detailWidth +
              indicatorWidth +
              insets.horizontal +
              iconWidth +
              4)
          .ceilToDouble(),
    );
    final contentHeight = bar
        ? barHeight
        : math.max(
            baseHeight,
            (math.max(painter.height, hasIcon ? glyph : 0) + insets.vertical)
                .ceilToDouble(),
          );
    painter.dispose();
    return NativeButtonLayout(width, style, contentHeight);
  }
}
