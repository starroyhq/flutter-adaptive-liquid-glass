import 'package:flutter/material.dart';

import 'surface.dart';
import 'fallback_pressable.dart';
import 'fallback_selection_track.dart';
import 'feedback.dart';
import 'theme.dart';
import 'native_visibility.dart';
import 'native_capsule.dart';
import 'native_fallback_report.dart';
import 'native_segmented_control.dart';

/// The size of a [LiquidGlassButton].
///
/// A [regular] button is 48 points tall at the default text size. A [small]
/// button uses a compact 34-point capsule at the default text size while
/// keeping a 44-point touch target, and both grow with Dynamic Type. A [bar]
/// button is 44 points tall at every text size, as UIKit draws navigation bar
/// buttons.
enum LiquidGlassButtonSize { regular, small, bar }

class LiquidGlassButton extends StatelessWidget {
  /// An icon-only button with a required accessibility label.
  const LiquidGlassButton.icon({
    super.key,
    required IconData this.icon,
    required String this.semanticLabel,
    this.sfSymbol,
    this.onPressed,
    this.onLongPress,
    this.longPressSemanticLabel,
    this.prominent = false,
    this.foregroundColor,
    this.loading = false,
    this.id,
    this.size = LiquidGlassButtonSize.regular,
  }) : label = null,
       detail = null,
       iconColor = null,
       iconSize = null,
       menuIndicator = false,
       expand = false;

  const LiquidGlassButton({
    super.key,
    this.label,
    this.icon,
    this.sfSymbol,
    this.semanticLabel,
    this.onPressed,
    this.onLongPress,
    this.longPressSemanticLabel,
    this.prominent = false,
    this.foregroundColor,
    this.loading = false,
    this.id,
    this.detail,
    this.iconColor,
    this.iconSize,
    this.menuIndicator = false,
    this.expand = false,
    this.size = LiquidGlassButtonSize.regular,
  }) : assert(label != null || icon != null),
       assert(detail == null || label != null, 'A detail follows a label.'),
       assert(iconSize == null || iconSize > 0),
       assert(
         label != null || semanticLabel != null,
         'Icon buttons require a semantic label.',
       );

  final String? label;
  final IconData? icon;
  final String? sfSymbol;
  final String? semanticLabel;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final String? longPressSemanticLabel;

  /// Fills the button with the accent color. A disabled button is drawn without
  /// the fill, like any other disabled button, until it can be pressed.
  final bool prominent;

  /// Text, inherited icon tint, and loading indicator color on the prominent
  /// fill. Defaults to [LiquidGlassColors.onAccent] or [ColorScheme.onPrimary].
  /// A disabled button gives up its fill and uses the ordinary foreground.
  /// An explicit [iconColor] still takes precedence for the icon.
  final Color? foregroundColor;

  final bool loading;

  /// Names the button to UI tests and accessibility tooling: it becomes the
  /// accessibility identifier of the native button, `button` when null. Flutter
  /// finders use [key] instead.
  final String? id;

  /// Secondary text after [label] on the same line, in a quieter colour, such
  /// as a state ("Online") or the current choice of a picker.
  final String? detail;

  /// Colours the icon instead of the foreground, for example a status dot.
  /// Pick a colour that stays legible on the glass in both brightnesses.
  final Color? iconColor;

  /// Icon size in logical pixels; 22 by default. Smaller sizes suit marks such
  /// as a status dot.
  final double? iconSize;

  /// Shows the platform's pop-up indicator after the label, marking a button
  /// that opens a menu or a picker.
  final bool menuIndicator;

  /// Expands the button horizontally to fill a bounded width while keeping its
  /// label and icon centred, for primary calls to action in cards and sheets.
  final bool expand;

  final LiquidGlassButtonSize size;

  String? get _accessibleLabel =>
      semanticLabel ?? (detail == null ? label : '$label, $detail');

  @override
  Widget build(BuildContext context) {
    final callback = loading ? null : onPressed;
    final longCallback = loading ? null : onLongPress;
    final enabled = callback != null || longCallback != null;
    // A solid accent fill under a faded label reads as broken, so a disabled
    // button gives up its emphasis. A loading one keeps it: the fill is what
    // shows that work is under way.
    final emphasized = prominent && (enabled || loading);
    final colors = Theme.of(context).colorScheme;
    final glassColors = LiquidGlassTheme.of(context).colors;
    final textColor = emphasized
        ? foregroundColor ?? glassColors.onAccent ?? colors.onPrimary
        : glassColors.foreground ?? colors.onSurface;
    final accent = glassColors.accent ?? colors.primary;
    final isSmall = size == LiquidGlassButtonSize.small;
    final isBar = size == LiquidGlassButtonSize.bar;
    final nativeMode =
        LiquidGlassTheme.modeOf(context) == LiquidGlassMode.native;
    if (nativeMode) {
      return NativeCoverFallback(
        fallback: (_) => this,
        child: NativeCapsule(
          standaloneIcon: label == null && !expand,
          prominent: emphasized,
          foregroundColor: textColor,
          loading: loading,
          small: isSmall,
          bar: isBar,
          expand: expand,
          items: [
            NativeCapsuleItem(
              id: id ?? 'button',
              label: _accessibleLabel ?? label!,
              title: label,
              detail: detail,
              icon: icon,
              sfSymbol: sfSymbol,
              iconColor: iconColor,
              iconSize: iconSize,
              menuIndicator: menuIndicator,
              onPressed: onPressed,
              onLongPress: onLongPress,
              longPressSemanticLabel: longPressSemanticLabel,
            ),
          ],
        ),
      );
    }
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (loading)
          SizedBox.square(
            dimension: isSmall ? 16 : 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: textColor),
          )
        else if (icon != null)
          Icon(icon, size: iconSize ?? (isSmall ? 18 : 22), color: iconColor),
        if ((icon != null || loading) && label != null)
          SizedBox(width: isSmall ? 6 : 8),
        if (label != null)
          Flexible(child: Text(label!, textAlign: TextAlign.center)),
        if (detail != null) ...[
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              detail!,
              style: TextStyle(
                color: textColor.withValues(alpha: textColor.a * .6),
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
        ],
        if (menuIndicator) ...[
          const SizedBox(width: 4),
          Icon(Icons.unfold_more, size: isSmall ? 16 : 18),
        ],
      ],
    );
    final radius = isSmall
        ? 20.0
        : isBar
        ? 22.0
        : 24.0;
    final compactBox = isSmall || isBar;
    final button = Material(
      color: emphasized ? accent : Colors.transparent,
      borderRadius: BorderRadius.circular(radius),
      child: FallbackPressable(
        borderRadius: BorderRadius.circular(radius),
        onTap: callback,
        onLongPress: longCallback,
        longPressSemanticLabel: longPressSemanticLabel,
        child: ConstrainedBox(
          // A small or bar button keeps a 44-point touch target.
          constraints: compactBox
              ? const BoxConstraints(minHeight: 44, minWidth: 44)
              : const BoxConstraints(minHeight: 48, minWidth: 48),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: label == null
                  ? (compactBox ? 10 : 12)
                  : (isSmall
                        ? 14
                        : isBar
                        ? 16
                        : 18),
              vertical: isSmall
                  ? 6
                  : isBar
                  ? 8
                  : 10,
            ),
            child: Center(
              widthFactor: expand ? null : 1,
              heightFactor: 1,
              child: IconTheme.merge(
                data: IconThemeData(color: textColor),
                child: DefaultTextStyle.merge(
                  style: TextStyle(
                    color: textColor,
                    fontSize: isSmall ? 15 : null,
                    fontWeight: FontWeight.w600,
                  ),
                  // A combined or custom label replaces the visual labels,
                  // but the pressable still owns both accessibility actions.
                  child: ExcludeSemantics(
                    excluding: detail != null || semanticLabel != null,
                    child: content,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: detail == null ? semanticLabel : _accessibleLabel,
      child: Opacity(
        opacity: !enabled && !loading ? .48 : 1,
        child: emphasized
            ? button
            : LiquidGlassSurface(
                radius: radius,
                style: LiquidGlassSurfaceStyle.control,
                child: button,
              ),
      ),
    );
  }
}

@immutable
class LiquidGlassSegment<T> {
  const LiquidGlassSegment({required this.value, required this.label});
  final T value;
  final String label;
}

class LiquidGlassSegmentedControl<T> extends StatelessWidget {
  LiquidGlassSegmentedControl({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
  }) : assert(segments.isNotEmpty),
       assert(
         segments.map((segment) => segment.value).toSet().length ==
             segments.length,
       ),
       assert(segments.any((segment) => segment.value == selected));

  final List<LiquidGlassSegment<T>> segments;
  final T selected;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    final glassColors = LiquidGlassTheme.of(context).colors;
    final nativeMode =
        LiquidGlassTheme.modeOf(context) == LiquidGlassMode.native;
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 20;
    if (nativeMode && largeText) {
      reportNativeFallback(
        'LiquidGlassSegmentedControl',
        'the text scale is above the native control\'s fixed height',
        'The native control returns at a smaller text size.',
      );
    }
    if (nativeMode && !largeText) {
      return NativeCoverFallback(
        fallback: (_) => this,
        child: NativeVisibility(
          child: NativeSegmentedControl(
            labels: [for (final segment in segments) segment.label],
            selectedIndex: segments.indexWhere(
              (segment) => segment.value == selected,
            ),
            enabled: onChanged != null,
            color: glassColors.accent ?? Theme.of(context).colorScheme.primary,
            onValueChanged: (index) {
              // A queued UIKit choice can arrive after the route lost focus.
              // The bridge still reconciles it to the controlled selection.
              if (!LiquidGlassFeedback.canInteract(context)) return;
              if (index >= 0 && index < segments.length) {
                onChanged?.call(segments[index].value);
              }
            },
          ),
        ),
      );
    }
    final colors = Theme.of(context).colorScheme;
    void select(T value) {
      if (onChanged == null || !LiquidGlassFeedback.canInteract(context)) {
        return;
      }
      if (value != selected) LiquidGlassFeedback.selection(context);
      onChanged!(value);
    }

    return Opacity(
      opacity: onChanged == null ? .5 : 1,
      child: LiquidGlassSurface(
        radius: 20,
        style: LiquidGlassSurfaceStyle.control,
        padding: const EdgeInsets.all(3),
        child: FallbackSelectionTrack(
          selectedIndex: segments.indexWhere(
            (segment) => segment.value == selected,
          ),
          radius: 17,
          children: [
            for (final segment in segments)
              Semantics(
                selected: segment.value == selected,
                button: true,
                enabled: onChanged != null,
                label: segment.label,
                excludeSemantics: true,
                onTap: onChanged == null ? null : () => select(segment.value),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(17),
                  child: FallbackPressable(
                    borderRadius: BorderRadius.circular(17),
                    scaleOnPress: false,
                    feedbackOnTap: false,
                    onTap: onChanged == null
                        ? null
                        : () => select(segment.value),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: largeText ? 48 : 30,
                        minWidth: 48,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        child: Center(
                          child: Text(
                            segment.label,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  color: segment.value == selected
                                      ? glassColors.selectedForeground ??
                                            glassColors.foreground ??
                                            colors.onSurface
                                      : glassColors.foreground ??
                                            colors.onSurface,
                                  fontWeight: segment.value == selected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
