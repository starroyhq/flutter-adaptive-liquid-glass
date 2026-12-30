import 'package:flutter/material.dart';

import 'actions.dart';
import 'controls.dart';
import 'fallback_pressable.dart';
import 'feedback.dart';
import 'native_button_layout.dart';
import 'native_capsule.dart';
import 'native_fallback_report.dart';
import 'surface.dart';
import 'native_visibility.dart';
import 'theme.dart';

/// Adjacent actions share one continuous glass capsule, including on iOS.
/// Individual actions are plain buttons, never nested glass circles.
class LiquidGlassButtonGroup extends StatelessWidget {
  LiquidGlassButtonGroup({
    super.key,
    required this.actions,
    this.size = LiquidGlassButtonSize.regular,
  }) : assert(actions.isNotEmpty),
       assert(
         actions.map((action) => action.id).toSet().length == actions.length,
       ) {
    if (size == LiquidGlassButtonSize.small) {
      throw ArgumentError.value(
        size,
        'size',
        'Button groups support regular and bar sizes.',
      );
    }
  }

  final List<LiquidGlassAction> actions;

  /// [LiquidGlassButtonSize.regular] uses 48-point targets and
  /// [LiquidGlassButtonSize.bar] uses 44-point targets. The compact
  /// [LiquidGlassButtonSize.small] is for standalone buttons only.
  final LiquidGlassButtonSize size;

  @override
  Widget build(BuildContext context) {
    final foreground = LiquidGlassTheme.of(context).colors.foreground;
    Widget icon(LiquidGlassAction action) =>
        Icon(action.icon, size: NativeButtonLayout.iconSize, color: foreground);
    Widget label(LiquidGlassAction action) => Text(
      action.label,
      style: foreground == null ? null : TextStyle(color: foreground),
    );
    final isBar = size == LiquidGlassButtonSize.bar;
    final nativeMode =
        LiquidGlassTheme.modeOf(context) == LiquidGlassMode.native;
    final largeText = !isBar && MediaQuery.textScalerOf(context).scale(17) > 24;
    if (nativeMode && largeText) {
      reportNativeFallback(
        'LiquidGlassButtonGroup',
        'the text scale is above the native capsule\'s fixed height',
        'The native capsule returns at a smaller text size.',
      );
    }
    if (nativeMode && !largeText) {
      return NativeCoverFallback(
        fallback: (_) => this,
        child: NativeCapsule(
          items: [
            for (final action in actions)
              NativeCapsuleItem(
                id: action.id,
                label: action.label,
                title:
                    action.showLabel ||
                        (action.icon == null &&
                            action.sfSymbol == null &&
                            action.iconPng == null)
                    ? action.label
                    : null,
                icon: action.icon,
                sfSymbol: action.sfSymbol,
                iconPng: action.iconPng,
                badge: action.badge,
                onPressed: action.onPressed,
                onLongPress: action.onLongPress,
                longPressSemanticLabel: action.longPressSemanticLabel,
              ),
          ],
          grouped: true,
          bar: isBar,
        ),
      );
    }
    final single = actions.length == 1;
    final radius = isBar ? 22.0 : 24.0;
    final minSide = isBar ? 44.0 : 48.0;
    return LiquidGlassSurface(
      radius: radius,
      style: LiquidGlassSurfaceStyle.control,
      padding: EdgeInsets.symmetric(horizontal: single ? 0 : 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final action in actions)
            Tooltip(
              message: action.label,
              triggerMode: action.onLongPress == null
                  ? null
                  : TooltipTriggerMode.manual,
              child: Semantics(
                button: true,
                enabled: action.onPressed != null || action.onLongPress != null,
                onTap: action.onPressed == null
                    ? null
                    : () {
                        if (!LiquidGlassFeedback.canInteract(context)) return;
                        LiquidGlassFeedback.tap(context);
                        action.onPressed!();
                      },
                onLongPress: action.onLongPress == null
                    ? null
                    : () {
                        if (!LiquidGlassFeedback.canInteract(context)) return;
                        LiquidGlassFeedback.longPress(context);
                        action.onLongPress!();
                      },
                onLongPressHint: action.longPressSemanticLabel,
                label: action.label,
                excludeSemantics: true,
                child: Material(
                  color: Colors.transparent,
                  child: FallbackPressable(
                    key: ValueKey(action.id),
                    borderRadius: BorderRadius.circular(radius),
                    onTap: action.onPressed,
                    onLongPress: action.onLongPress,
                    longPressSemanticLabel: action.longPressSemanticLabel,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minWidth: minSide,
                        minHeight: minSide,
                      ),
                      child: Opacity(
                        opacity:
                            action.onPressed == null &&
                                action.onLongPress == null
                            ? .48
                            : 1,
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal:
                                single &&
                                    ((action.icon == null &&
                                            action.iconPng == null) ||
                                        action.showLabel)
                                ? 16
                                : isBar
                                ? 10
                                : 12,
                            vertical: isBar ? 8 : 10,
                          ),
                          child: action.icon == null
                              ? label(action)
                              : action.showLabel
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    icon(action),
                                    const SizedBox(
                                      width: NativeButtonLayout.imagePadding,
                                    ),
                                    label(action),
                                  ],
                                )
                              : icon(action),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
