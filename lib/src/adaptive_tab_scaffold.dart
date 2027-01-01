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

// UIKit supplies the window-controls guide on iPadOS. A wide phone (or the
// open inner display) can have the same size classes but uses a bottom bar.
bool _usesTabletTabs(LiquidGlassWindowGeometry geometry) =>
    geometry.windowControlMargins != null &&
    geometry.horizontalSizeClass == LiquidGlassWindowSizeClass.regular;

/// Uses a system tab bar at the bottom, top or the window's vertical edge.
///
/// The app keeps ownership of [body], tab selection, and routing. UIKit arranges
/// the [appBar] icon groups above vertical tabs or beside top tabs on iPad.
/// Text actions and custom long presses stay in the heading.
/// The side inset is consumed once; the body can use [SafeArea] normally.
/// On a regular-width iPad the tabs appear above the optional heading.
/// The bottom bar is hidden while the software keyboard is visible.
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
  Widget build(BuildContext context) =>
      withWindowGeometry(context, _build, readSizeClasses: true);

  static bool _supportsBarAction(LiquidGlassAction action) =>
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
    final geometry = LiquidGlassWindowGeometry.of(context);
    final top = native && side == null && _usesTabletTabs(geometry);
    var heading = appBar;
    var leading = const <LiquidGlassAction>[];
    var actions = const <LiquidGlassAction>[];
    if ((side != null || top) &&
        heading != null &&
        LiquidGlassTheme.modeOf(context) == LiquidGlassMode.native) {
      assert(
        heading._hasUniqueActionIds,
        'Navigation bar action IDs must be unique across both sides.',
      );
      leading = heading.leading.where(_supportsBarAction).toList();
      actions = heading.actions.where(_supportsBarAction).toList();
      if (leading.isNotEmpty || actions.isNotEmpty) {
        List<LiquidGlassAction> remaining(List<LiquidGlassAction> items) =>
            items.where((a) => !_supportsBarAction(a)).toList();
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
    final frame = geometry.topBarFrame;
    PreferredSizeWidget? appBarSlot = heading;
    if (side != null && heading != null && frame != null) {
      appBarSlot = PreferredSize(
        preferredSize: Size.fromHeight(
          frame.bottom + LiquidGlassNavigationBar._bottomGap,
        ),
        child: heading,
      );
    } else if (top) {
      // Reserve the status inset once. The tab controller sees the top of
      // the window and UIKit positions the floating tabs within that row.
      appBarSlot = PreferredSize(
        preferredSize: Size.fromHeight(
          _TabletTabRow.maxHeight + (heading?.preferredSize.height ?? 0),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _TabletTabRow(leading: leading, actions: actions, child: tabBar),
            if (heading != null)
              MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: heading,
              ),
          ],
        ),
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
              side == null &&
                  !top &&
                  MediaQuery.viewInsetsOf(context).bottom == 0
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
            _SystemTabSlot(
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

/// UIKit reserves different amounts below the same 44pt controls on iPadOS
/// 26 and 27. Match the embedded controller's own content layout guide.
class _TabletTabRow extends StatefulWidget {
  const _TabletTabRow({
    required this.leading,
    required this.actions,
    required this.child,
  });

  static const maxHeight = 64.0;
  final List<LiquidGlassAction> leading;
  final List<LiquidGlassAction> actions;
  final Widget child;

  @override
  State<_TabletTabRow> createState() => _TabletTabRowState();
}

class _TabletTabRowState extends State<_TabletTabRow> {
  double _height = _TabletTabRow.maxHeight;

  void _measured(double extent) {
    if (!mounted || !extent.isFinite || extent <= 0) return;
    final next = extent.clamp(44.0, _TabletTabRow.maxHeight);
    if (_height != next) setState(() => _height = next);
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: _height + MediaQuery.paddingOf(context).top,
    child: _SystemTabSlot(
      onTopBarHeightChanged: _measured,
      leading: widget.leading,
      actions: widget.actions,
      child: widget.child,
    ),
  );
}

class _SystemTabSlot extends InheritedWidget {
  const _SystemTabSlot({
    this.placement,
    this.onTopBarHeightChanged,
    required this.leading,
    required this.actions,
    required super.child,
  }) : assert((placement == null) != (onTopBarHeightChanged == null));

  final _SidePlacement? placement;
  final ValueChanged<double>? onTopBarHeightChanged;
  final List<LiquidGlassAction> leading;
  final List<LiquidGlassAction> actions;

  static _SystemTabSlot? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SystemTabSlot>();

  @override
  bool updateShouldNotify(_SystemTabSlot oldWidget) =>
      placement?.left != oldWidget.placement?.left ||
      placement?.width != oldWidget.placement?.width ||
      onTopBarHeightChanged != oldWidget.onTopBarHeightChanged ||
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
