part of 'navigation.dart';

/// The portion of the window that UIKit already reserved for the vertical bar.
/// A corner occlusion by itself does not move the tab bar or shrink the page.
class _SidePlacement {
  const _SidePlacement(this.left, this.width);

  final bool left;
  final double width;

  static _SidePlacement? of(BuildContext context) {
    final geometry = LiquidGlassWindowGeometry.maybeOf(context);
    final edge = geometry?.verticalBarEdge;
    if (geometry == null || edge == null) return null;
    var padding = geometry.safeArea;
    if (padding.horizontal == 0 && mayHaveVerticalSystemBars) {
      // The tab slot may be wrapped in a SafeArea that has already removed
      // its MediaQuery padding. The route overlay still spans the Flutter view.
      final view = View.of(context);
      padding = EdgeInsets.fromViewPadding(
        view.viewPadding,
        view.devicePixelRatio,
      );
    }
    // Flutter's text direction can be overridden independently of UIKit.
    // The physical safe area locates the system bar even in that case.
    final left = padding.left != padding.right
        ? padding.left > padding.right
        : (edge == LiquidGlassVerticalBarEdge.leading) ==
              (Directionality.of(context) == TextDirection.ltr);
    final width = left ? padding.left : padding.right;
    if (width <= 0 || width >= geometry.size.width) return null;
    return _SidePlacement(left, width);
  }

  Widget position(Widget child) => Positioned(
    top: 0,
    bottom: 0,
    left: left ? 0 : null,
    right: left ? null : 0,
    width: width,
    child: child,
  );
}

/// Uses a system tab bar at the bottom or the window's vertical edge.
///
/// The app keeps ownership of [body], tab selection, and routing. On a window
/// with a vertical bar, UIKit arranges the leading and trailing [appBar] icon
/// groups above the tabs. Text actions and custom long presses stay in the heading.
/// The side inset is consumed once; the body can use [SafeArea] normally.
/// The horizontal bar is hidden while the software keyboard is visible.
class LiquidGlassAdaptiveTabScaffold extends StatelessWidget {
  const LiquidGlassAdaptiveTabScaffold({
    super.key,
    required this.body,
    required this.tabBar,
    this.appBar,
    this.backgroundColor,
    this.extendBody = true,
    this.floatingOverlay,
  });

  final Widget body;
  final LiquidGlassTabBar tabBar;
  final LiquidGlassNavigationBar? appBar;
  final Color? backgroundColor;
  final bool extendBody;
  final Widget? floatingOverlay;

  @override
  Widget build(BuildContext context) => withWindowGeometry(context, _build);

  static bool _supportsVerticalAction(LiquidGlassAction action) =>
      action.onLongPress == null &&
      (action.icon != null ||
          action.sfSymbol != null ||
          action.iconPng != null);

  Widget _build(BuildContext context) {
    final native =
        LiquidGlassTheme.of(
          context,
        ).resolveTabBar(nativeAvailable: liquidGlassNativeAvailable) ==
        LiquidGlassMode.native;
    final side = native ? _SidePlacement.of(context) : null;
    var heading = appBar;
    var leading = const <LiquidGlassAction>[];
    var actions = const <LiquidGlassAction>[];
    if (side != null &&
        heading != null &&
        LiquidGlassTheme.modeOf(context) == LiquidGlassMode.native) {
      assert(
        heading._hasUniqueActionIds,
        'Navigation bar action IDs must be unique across both sides.',
      );
      leading = heading.leading.where(_supportsVerticalAction).toList();
      actions = heading.actions.where(_supportsVerticalAction).toList();
      if (leading.isNotEmpty || actions.isNotEmpty) {
        List<LiquidGlassAction> remaining(List<LiquidGlassAction> items) =>
            items.where((a) => !_supportsVerticalAction(a)).toList();
        final start = remaining(heading.leading);
        final end = remaining(heading.actions);
        heading =
            heading.title.isEmpty &&
                heading.subtitle == null &&
                start.isEmpty &&
                end.isEmpty
            ? null
            : LiquidGlassNavigationBar(
                key: heading.key,
                title: heading.title,
                subtitle: heading.subtitle,
                leading: start,
                actions: end,
              );
      }
    }
    // Scaffold caps the app bar at preferredSize + the top inset. With a
    // vertical status bar the inset is zero, yet UIKit's top row starts below
    // the rounded corners. Allow the heading to use that full row.
    final frame = LiquidGlassWindowGeometry.of(context).topBarFrame;
    PreferredSizeWidget? appBarSlot = heading;
    if (side != null && heading != null && frame != null) {
      appBarSlot = PreferredSize(
        preferredSize: Size.fromHeight(
          frame.bottom + LiquidGlassNavigationBar._bottomGap,
        ),
        child: heading,
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        Scaffold(
          backgroundColor: backgroundColor,
          extendBody: extendBody,
          appBar: appBarSlot,
          bottomNavigationBar:
              side == null && MediaQuery.viewInsetsOf(context).bottom == 0
              ? tabBar
              : null,
          body: SafeArea(
            top: false,
            bottom: false,
            left: side?.left == true,
            right: side?.left == false,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Positioned.fill(child: body),
                ?floatingOverlay,
              ],
            ),
          ),
        ),
        if (side != null)
          side.position(
            _SideTabSlot(
              placement: side,
              leading: leading,
              actions: actions,
              child: tabBar,
            ),
          ),
      ],
    );
  }
}

class _SideTabSlot extends InheritedWidget {
  const _SideTabSlot({
    required this.placement,
    required this.leading,
    required this.actions,
    required super.child,
  });

  final _SidePlacement placement;
  final List<LiquidGlassAction> leading;
  final List<LiquidGlassAction> actions;

  static _SideTabSlot? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SideTabSlot>();

  @override
  bool updateShouldNotify(_SideTabSlot oldWidget) =>
      placement.left != oldWidget.placement.left ||
      placement.width != oldWidget.placement.width ||
      leading != oldWidget.leading ||
      actions != oldWidget.actions;
}

/// A conventional Scaffold.bottomNavigationBar cannot give UIKit the window
/// height. The portal follows its owning route without reserving a tab row.
class _SideTabPortal extends StatefulWidget {
  const _SideTabPortal({required this.placement, required this.child});

  final _SidePlacement placement;
  final Widget child;

  @override
  State<_SideTabPortal> createState() => _SideTabPortalState();
}

class _SideTabPortalState extends State<_SideTabPortal> {
  final _controller = OverlayPortalController()..show();

  @override
  Widget build(BuildContext context) => OverlayPortal(
    controller: _controller,
    overlayChildBuilder: (_) => widget.placement.position(widget.child),
    // Scaffold removes the body's bottom padding whenever this slot exists.
    // Keep only the home indicator inset, even when the tabs are at the side.
    child: SizedBox(height: MediaQuery.paddingOf(context).bottom),
  );
}
