import 'dart:async';

import 'package:flutter/material.dart';

import 'controls.dart';
import 'actions.dart';
import 'button_group.dart';
import 'fallback_pressable.dart';
import 'fallback_selection_track.dart';
import 'feedback.dart';
import 'menu.dart';
import 'menu_data.dart';
import 'native_button_layout.dart';
import 'native_capsule.dart';
import 'native_fallback_report.dart';
import 'native_tab_bar.dart';
import 'native_tab_item.dart';
import 'surface.dart';
import 'theme.dart';
import 'native_visibility.dart';

@immutable
class LiquidGlassTabItem {
  const LiquidGlassTabItem({
    required this.label,
    required this.icon,
    this.selectedIcon,
    this.sfSymbol,
    this.badge,
  });
  final String label;
  final IconData icon;
  final IconData? selectedIcon;
  final String? sfSymbol;
  final String? badge;
}

class LiquidGlassTabBar extends StatelessWidget {
  const LiquidGlassTabBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    this.trailingAction,
  }) : assert(items.length >= 2 && items.length <= 5),
       assert(selectedIndex >= 0 && selectedIndex < items.length);

  final List<LiquidGlassTabItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// A separate round button after the tabs, such as search. It never
  /// changes the selected tab. On iOS 26 it is the tab bar's own search-style
  /// item; its icon defaults to a magnifying glass.
  final LiquidGlassAction? trailingAction;

  @override
  Widget build(BuildContext context) {
    final glassTheme = LiquidGlassTheme.of(context);
    if (glassTheme.resolveTabBar(nativeAvailable: liquidGlassNativeAvailable) !=
        LiquidGlassMode.native) {
      return _buildFallback(context);
    }
    return ValueListenableBuilder<bool>(
      valueListenable: nativeTabBarInVerticalBar,
      builder: (context, inVerticalBar, _) {
        if (!inVerticalBar) return _buildNative(context, glassTheme);
        reportNativeFallback(
          'LiquidGlassTabBar',
          'UIKit puts the system tab bar in the vertical bar at the screen '
              'edge, where only the selected tab shows',
          'To keep the native bar, return .disabled from '
              'preferredVerticalBarBehavior in the app\'s root view '
              'controller (iOS 27.1 SDK).',
        );
        return _buildFallback(context);
      },
    );
  }

  Widget _buildNative(BuildContext context, LiquidGlassThemeData glassTheme) {
    final tabBar = NativeCoverFallback(
      fallback: _buildFallback,
      alignment: Alignment.bottomCenter,
      child: NativeVisibility(
        child: NativeTabBar(
          items: [
            for (final item in items)
              nativeTabItem(
                label: item.label,
                icon: item.icon,
                selectedIcon: item.selectedIcon,
                sfSymbol: item.sfSymbol,
                badge: item.badge,
              ),
          ],
          // Debug builds assert the range; keep the native bar valid in release.
          currentIndex: selectedIndex.clamp(0, items.length - 1),
          action: trailingAction == null
              ? null
              : nativeTabItem(
                  label: trailingAction!.label,
                  icon: trailingAction!.icon ?? Icons.search,
                  sfSymbol: trailingAction!.sfSymbol ?? 'magnifyingglass',
                ),
          onActionPressed: trailingAction?.onPressed == null
              ? null
              : () {
                  if (!LiquidGlassFeedback.canInteract(context)) return;
                  LiquidGlassFeedback.tap(context);
                  trailingAction!.onPressed!();
                },
          selectedItemColor:
              glassTheme.colors.selectedForeground ??
              glassTheme.colors.accent ??
              Theme.of(context).colorScheme.primary,
          onTabSelected: (index) {
            if (!LiquidGlassFeedback.canInteract(context)) return;
            if (index >= 0 && index < items.length) onSelected(index);
          },
        ),
      ),
    );
    // UIKit keeps its native Liquid Glass shape, selection, hit testing and
    // system accessibility behavior. An app-specific transparency preference
    // only removes the content behind it; no private accessibility API is used.
    return glassTheme.reduceTransparency ||
            glassTheme.mode == LiquidGlassMode.opaque
        ? ColoredBox(
            color:
                (glassTheme.colors.surfaceTint ??
                        Theme.of(context).colorScheme.surface)
                    .withValues(alpha: 1),
            child: tabBar,
          )
        : tabBar;
  }

  Widget _buildFallback(BuildContext context) {
    final tabs = LiquidGlassSurface(
      radius: 32,
      padding: const EdgeInsets.all(6),
      child: FallbackSelectionTrack(
        selectedIndex: selectedIndex,
        children: [
          for (var index = 0; index < items.length; index++)
            _TabItem(
              item: items[index],
              selected: index == selectedIndex,
              onTap: () {
                if (!LiquidGlassFeedback.canInteract(context)) return;
                if (index != selectedIndex) {
                  LiquidGlassFeedback.selection(context);
                }
                onSelected(index);
              },
            ),
        ],
      ),
    );
    final action = trailingAction;
    if (action == null) {
      return SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: tabs,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final insets = MediaQuery.paddingOf(context);
        final left = insets.left < 12 ? 12.0 : insets.left;
        final right = insets.right < 12 ? 12.0 : insets.right;
        // Save space on the margins, gap and separate action before taking
        // it from the tabs. Five 48-point tabs and search then fit in 320.
        final needed = left + right + items.length * 48 + 2 * 6 + 10 + 64;
        final compact = constraints.maxWidth < needed;
        return SafeArea(
          top: false,
          minimum: EdgeInsets.symmetric(
            horizontal: compact ? 4 : 12,
            vertical: 8,
          ),
          child: Row(
            children: [
              Expanded(child: tabs),
              SizedBox(width: compact ? 8 : 10),
              _TrailingTab(action: action, diameter: compact ? 52 : 64),
            ],
          ),
        );
      },
    );
  }
}

/// The round button after the fallback tab capsule.
class _TrailingTab extends StatelessWidget {
  const _TrailingTab({required this.action, required this.diameter});
  final LiquidGlassAction action;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    final onPressed = action.onPressed;
    final glassColors = LiquidGlassTheme.of(context).colors;
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: action.label,
      excludeSemantics: true,
      onTap: onPressed == null
          ? null
          : () {
              if (!LiquidGlassFeedback.canInteract(context)) return;
              LiquidGlassFeedback.tap(context);
              onPressed();
            },
      child: Opacity(
        opacity: onPressed == null ? .48 : 1,
        child: LiquidGlassSurface(
          radius: 32,
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            child: FallbackPressable(
              borderRadius: BorderRadius.circular(32),
              onTap: onPressed == null
                  ? null
                  : () {
                      if (!LiquidGlassFeedback.canInteract(context)) return;
                      onPressed();
                    },
              child: SizedBox.square(
                dimension: diameter,
                child: Icon(
                  action.icon ?? Icons.search,
                  size: 24,
                  color:
                      glassColors.foreground ??
                      Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({
    required this.item,
    required this.selected,
    required this.onTap,
  });
  final LiquidGlassTabItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final glassColors = LiquidGlassTheme.of(context).colors;
    final color = selected
        ? glassColors.selectedForeground ??
              glassColors.foreground ??
              colors.onSurface
        : glassColors.foreground ?? colors.onSurface;
    const iconSize = 20.0;
    final icon = Icon(
      selected ? item.selectedIcon ?? item.icon : item.icon,
      size: iconSize,
      color: color,
    );
    final badge = item.badge;
    return Semantics(
      selected: selected,
      button: true,
      label: badge == null || badge.isEmpty
          ? item.label
          : '${item.label}, $badge',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(26),
        child: FallbackPressable(
          borderRadius: BorderRadius.circular(26),
          onTap: onTap,
          scaleOnPress: false,
          feedbackOnTap: false,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52, minWidth: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (badge == null)
                    icon
                  else
                    SizedBox(
                      width: double.infinity,
                      height: iconSize,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          icon,
                          // Keep the badge beside the glyph and inside its own
                          // tab, including in RTL and on narrow bars.
                          Positioned.fill(
                            child: Align(
                              alignment: AlignmentDirectional.topEnd,
                              child: FractionallySizedBox(
                                widthFactor: .5,
                                child: Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    start: iconSize / 2 + 2,
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: AlignmentDirectional.topStart,
                                    child: Badge(
                                      label: badge.isEmpty
                                          ? null
                                          : Text(badge, maxLines: 1),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 2),
                  Text(
                    item.label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: color,
                      fontSize: 11,
                      height: 1.1,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Use as Scaffold.appBar. Flutter owns navigation; actions are explicit.
class LiquidGlassNavigationBar extends StatelessWidget
    implements PreferredSizeWidget {
  const LiquidGlassNavigationBar({
    super.key,
    required this.title,
    this.subtitle,
    this.leading = const [],
    this.actions = const [],
  });
  final String title;

  /// A second line under the title, such as the context of the page.
  final String? subtitle;
  final List<LiquidGlassAction> leading;
  final List<LiquidGlassAction> actions;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final glassColors = LiquidGlassTheme.of(context).colors;
    final foreground = glassColors.foreground ?? theme.colorScheme.onSurface;
    final all = [...leading, ...actions];
    assert(
      all.map((action) => action.id).toSet().length == all.length,
      'Navigation bar action IDs must be unique across both sides.',
    );
    final ios = theme.platform == TargetPlatform.iOS;
    final nativeMode =
        LiquidGlassTheme.modeOf(context) == LiquidGlassMode.native;
    final margin = ios
        ? (MediaQuery.sizeOf(context).width >= 414 ? 20.0 : 16.0)
        : 12.0;
    if (nativeMode) {
      // Flutter lays the bar out inside system margins while UIKit renders each
      // 44-point bar button or grouped capsule, avoiding UINavigationBar's
      // iOS 27.2 window-edge leading margin regression during slide transitions.
      final heading = _nativeHeading(context, foreground, centered: ios);
      return SafeArea(
        bottom: false,
        child: SizedBox(
          height: preferredSize.height,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: margin),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final available = (constraints.maxWidth - 48).clamp(
                  0.0,
                  double.infinity,
                );
                final sideWidth =
                    ios || (leading.isNotEmpty && actions.isNotEmpty)
                    ? available / 2
                    : available.toDouble();
                Widget sideTray(List<LiquidGlassAction> items) => items.isEmpty
                    ? const SizedBox.shrink()
                    : ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: sideWidth),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          primary: false,
                          child: _NativeNavigationTray(
                            actions: items,
                            foregroundColor: foreground,
                            viewportWidth: sideWidth,
                          ),
                        ),
                      );
                if (ios) {
                  return CustomMultiChildLayout(
                    delegate: _CenteredNavigationLayout(
                      Directionality.of(context),
                    ),
                    children: [
                      LayoutId(
                        id: _NavigationSlot.leading,
                        child: sideTray(leading),
                      ),
                      LayoutId(id: _NavigationSlot.title, child: heading),
                      LayoutId(
                        id: _NavigationSlot.trailing,
                        child: sideTray(actions),
                      ),
                    ],
                  );
                }
                return Row(
                  children: [
                    sideTray(leading),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: heading,
                      ),
                    ),
                    sideTray(actions),
                  ],
                );
              },
            ),
          ),
        ),
      );
    }
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Leave room for the title. Inline groups keep their own width
            // when they fit and scroll independently on crowded bars.
            final available = (constraints.maxWidth - 48).clamp(
              0.0,
              double.infinity,
            );
            final sideWidth = ios || (leading.isNotEmpty && actions.isNotEmpty)
                ? available / 2
                : available.toDouble();
            Widget tray(List<LiquidGlassAction> items) => items.isEmpty
                ? const SizedBox.shrink()
                : ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: sideWidth),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      primary: false,
                      child: _FallbackNavigationTray(items: items),
                    ),
                  );
            final heading = _fallbackTitle(
              context,
              glassColors.foreground,
              centered: ios,
            );
            if (ios) {
              return SizedBox(
                height: preferredSize.height - 16,
                child: CustomMultiChildLayout(
                  delegate: _CenteredNavigationLayout(
                    Directionality.of(context),
                  ),
                  children: [
                    LayoutId(id: _NavigationSlot.leading, child: tray(leading)),
                    LayoutId(id: _NavigationSlot.title, child: heading),
                    LayoutId(
                      id: _NavigationSlot.trailing,
                      child: tray(actions),
                    ),
                  ],
                ),
              );
            }
            return Row(
              children: [
                tray(leading),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: heading,
                  ),
                ),
                tray(actions),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _nativeHeading(
    BuildContext context,
    Color foreground, {
    required bool centered,
  }) {
    final titleStyle = TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w600,
      color: foreground,
    );
    Widget heading = Semantics(
      header: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: centered
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: centered ? TextAlign.center : TextAlign.start,
            style: titleStyle,
          ),
          if (subtitle != null)
            Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: centered ? TextAlign.center : TextAlign.start,
              style: TextStyle(
                fontSize: 12,
                color: foreground.withValues(alpha: .6),
              ),
            ),
        ],
      ),
    );
    if (centered) {
      heading = MediaQuery.withNoTextScaling(child: heading);
    } else if (subtitle != null) {
      heading = FittedBox(fit: BoxFit.scaleDown, child: heading);
    }
    return heading;
  }

  Widget _fallbackTitle(
    BuildContext context,
    Color? foreground, {
    required bool centered,
  }) {
    final theme = Theme.of(context);
    if (subtitle == null) {
      return Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: centered ? TextAlign.center : TextAlign.start,
        style: theme.textTheme.titleLarge?.copyWith(color: foreground),
      );
    }
    // Large text scales the two lines down to fit the bar's fixed height.
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: centered ? Alignment.center : AlignmentDirectional.centerStart,
      child: Column(
        crossAxisAlignment: centered
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            maxLines: 1,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: foreground,
            ),
          ),
          Text(
            subtitle!,
            maxLines: 1,
            style: theme.textTheme.bodySmall?.copyWith(
              color: (foreground ?? theme.colorScheme.onSurface).withValues(
                alpha: .6,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _NavigationSlot { leading, title, trailing }

class _CenteredNavigationLayout extends MultiChildLayoutDelegate {
  _CenteredNavigationLayout(this.direction);

  final TextDirection direction;

  @override
  void performLayout(Size size) {
    final constraints = BoxConstraints.loose(size);
    final start = layoutChild(_NavigationSlot.leading, constraints);
    final end = layoutChild(_NavigationSlot.trailing, constraints);
    final ltr = direction == TextDirection.ltr;
    positionChild(
      _NavigationSlot.leading,
      Offset(
        ltr ? 0 : size.width - start.width,
        (size.height - start.height) / 2,
      ),
    );
    positionChild(
      _NavigationSlot.trailing,
      Offset(ltr ? size.width - end.width : 0, (size.height - end.height) / 2),
    );
    // Reserve the larger tray's width on both sides so a long title truncates
    // before it reaches either tray, without shifting away from screen center.
    final exclusion = (start.width > end.width ? start.width : end.width) + 8;
    final title = layoutChild(
      _NavigationSlot.title,
      BoxConstraints(
        maxWidth: (size.width - 2 * exclusion).clamp(0, size.width),
        maxHeight: size.height,
      ),
    );
    positionChild(
      _NavigationSlot.title,
      Offset((size.width - title.width) / 2, (size.height - title.height) / 2),
    );
  }

  @override
  bool shouldRelayout(_CenteredNavigationLayout oldDelegate) =>
      direction != oldDelegate.direction;
}

/// Renders a navigation bar side tray using Flutter fallback surfaces and buttons.
class _FallbackNavigationTray extends StatelessWidget {
  const _FallbackNavigationTray({required this.items});

  final List<LiquidGlassAction> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    if (items.any(
      (action) =>
          action.menu != null || action.badge != null || action.iconPng != null,
    )) {
      return LiquidGlassSurface(
        radius: 24,
        style: LiquidGlassSurfaceStyle.control,
        padding: EdgeInsets.symmetric(horizontal: items.length > 1 ? 4 : 0),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final item in items)
              _NavigationAction(key: ValueKey(item.id), action: item),
          ],
        ),
      );
    }
    if (items.length > 1) {
      return LiquidGlassButtonGroup(
        actions: [
          for (final action in items)
            action.showLabel
                ? LiquidGlassAction(
                    id: action.id,
                    label: action.label,
                    icon: action.icon,
                    sfSymbol: action.sfSymbol,
                    onPressed: action.onPressed,
                    onLongPress: action.onLongPress,
                    longPressSemanticLabel: action.longPressSemanticLabel,
                  )
                : action,
        ],
      );
    }
    final action = items.single;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: LiquidGlassButton(
        label: action.icon == null ? action.label : null,
        semanticLabel: action.label,
        icon: action.icon,
        sfSymbol: action.sfSymbol,
        onPressed: action.onPressed,
        onLongPress: action.onLongPress,
        longPressSemanticLabel: action.longPressSemanticLabel,
      ),
    );
  }
}

class _NativeNavigationMenuEntry {
  _NativeNavigationMenuEntry(this.items, this.revision);

  final List<LiquidGlassMenuItem<String>> items;
  int revision;
  NativeMenuPayload<String>? payload;
}

/// Renders one side of a native navigation bar as a 44-point glass button or
/// shared capsule, preparing any per-item UIKit menus and badges.
class _NativeNavigationTray extends StatefulWidget {
  const _NativeNavigationTray({
    required this.actions,
    required this.foregroundColor,
    required this.viewportWidth,
  });

  final List<LiquidGlassAction> actions;
  final Color foregroundColor;
  final double viewportWidth;

  @override
  State<_NativeNavigationTray> createState() => _NativeNavigationTrayState();
}

class _NativeNavigationTrayState extends State<_NativeNavigationTray> {
  final _menus = <String, _NativeNavigationMenuEntry>{};
  int _menuRevision = 0;

  static bool _showsTitle(LiquidGlassAction action) =>
      action.icon == null && action.sfSymbol == null && action.iconPng == null;

  @override
  void initState() {
    super.initState();
    _prepareMenus();
  }

  @override
  void didUpdateWidget(covariant _NativeNavigationTray oldWidget) {
    super.didUpdateWidget(oldWidget);
    _prepareMenus();
  }

  void _prepareMenus() {
    final menus = {
      for (final action in widget.actions)
        if (action.menu != null) action.id: action.menu!.items,
    };
    _menus.removeWhere((id, _) => !menus.containsKey(id));
    for (final entry in menus.entries) {
      final previous = _menus[entry.key];
      if (previous != null && sameMenuItems(previous.items, entry.value)) {
        continue;
      }
      final menu = _NativeNavigationMenuEntry(
        snapshotMenuItems(entry.value, <String>{}),
        ++_menuRevision,
      );
      _menus[entry.key] = menu;
      if (menu.items.isNotEmpty) unawaited(_prepareMenu(entry.key, menu));
    }
  }

  Future<void> _prepareMenu(String id, _NativeNavigationMenuEntry menu) async {
    final payload = await prepareNativeMenu(menu.items);
    if (!mounted || _menus[id] != menu) return;
    setState(() {
      menu.payload = payload;
      menu.revision = ++_menuRevision;
    });
  }

  @override
  Widget build(BuildContext context) {
    final single = widget.actions.length == 1;
    final standaloneIcon = single && !_showsTitle(widget.actions.single);
    return NativeCoverFallback(
      // The inert stand-in is drawn inside a 44-point native tray. Its
      // interactive Flutter counterpart normally uses 48-point targets.
      fallback: (_) => SizedBox(
        height: NativeButtonLayout.barHeight,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: MediaQuery.withNoTextScaling(
            child: _FallbackNavigationTray(items: widget.actions),
          ),
        ),
      ),
      child: NativeCapsule(
        bar: true,
        scrollViewportWidth: widget.viewportWidth,
        grouped: !single,
        standaloneIcon: standaloneIcon,
        foregroundColor: widget.foregroundColor,
        items: [
          for (final action in widget.actions)
            NativeCapsuleItem(
              id: action.id,
              label: action.label,
              title: _showsTitle(action) ? action.label : null,
              icon: action.icon,
              sfSymbol: action.sfSymbol,
              iconPng: action.iconPng,
              badge: action.badge,
              menu: action.menu == null ? null : _itemMenu(context, action),
              onPressed: action.onPressed,
              onLongPress: action.onLongPress,
              longPressSemanticLabel: action.longPressSemanticLabel,
            ),
        ],
      ),
    );
  }

  NativeCapsuleMenu? _itemMenu(BuildContext context, LiquidGlassAction action) {
    final model = action.menu;
    final entry = _menus[action.id];
    if (model == null || entry == null) return null;
    final enabled = model.enabled && entry.payload != null;
    return NativeCapsuleMenu(
      revision: entry.revision,
      items: entry.payload?.items ?? const <Map<String, Object?>>[],
      enabled: enabled,
      onSelected: (itemId) {
        if (!mounted ||
            !model.enabled ||
            !LiquidGlassFeedback.canInteract(context)) {
          return;
        }
        final value = entry.payload?.values[itemId];
        if (value != null) model.onSelected(value);
      },
      onCanceled: () {},
    );
  }
}

/// A plain Flutter action inside the navigation tray's shared surface.
class _NavigationAction extends StatelessWidget {
  const _NavigationAction({super.key, required this.action});

  final LiquidGlassAction action;

  @override
  Widget build(BuildContext context) {
    final menu = action.menu;
    if (menu == null) return _button(context, action.onPressed);
    return LiquidGlassMenuButton<String>(
      id: action.id,
      semanticLabel: action.label,
      items: menu.items,
      enabled: menu.enabled,
      onSelected: menu.onSelected,
      builder: _button,
    );
  }

  Widget _button(BuildContext context, VoidCallback? onTap) {
    final foreground =
        LiquidGlassTheme.of(context).colors.foreground ??
        Theme.of(context).colorScheme.onSurface;
    final label = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(action.label, style: TextStyle(color: foreground)),
    );
    final icon = action.icon;
    final png = action.iconPng;
    final glyph = icon == null
        ? label
        : Icon(icon, size: 22, color: foreground);
    Widget content = png == null
        ? glyph
        : Image.memory(
            png,
            width: 22,
            height: 22,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => glyph,
          );
    final badge = action.badge;
    if (badge != null) {
      content = Badge(
        label: badge.isEmpty ? null : Text(badge),
        child: content,
      );
    }
    final onLongPress = action.onLongPress;
    final enabled = onTap != null || onLongPress != null;
    return Tooltip(
      message: action.label,
      triggerMode: onLongPress == null ? null : TooltipTriggerMode.manual,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: action.label,
        value: badge == null || badge.isEmpty ? null : badge,
        onTap: onTap == null
            ? null
            : () {
                if (!LiquidGlassFeedback.canInteract(context)) return;
                LiquidGlassFeedback.tap(context);
                onTap();
              },
        onLongPress: onLongPress == null
            ? null
            : () {
                if (!LiquidGlassFeedback.canInteract(context)) return;
                LiquidGlassFeedback.longPress(context);
                onLongPress();
              },
        onLongPressHint: action.longPressSemanticLabel,
        excludeSemantics: true,
        child: Material(
          color: Colors.transparent,
          child: FallbackPressable(
            borderRadius: BorderRadius.circular(24),
            onTap: onTap,
            onLongPress: onLongPress,
            longPressSemanticLabel: action.longPressSemanticLabel,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: Opacity(
                opacity: enabled ? 1 : .48,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Center(widthFactor: 1, child: content),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
