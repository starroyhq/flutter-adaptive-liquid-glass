import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'feedback.dart';
import 'native_platform.dart';
import 'native_visibility.dart';
import 'surface.dart';
import 'theme.dart';
import 'window_geometry.dart';

/// A centered alert or an action sheet presented near the bottom safe area.
enum LiquidGlassAlertStyle { alert, actionSheet }

/// The initial and resting heights of a glass sheet.
enum LiquidGlassSheetDetent {
  medium(.5),
  large(.92);

  const LiquidGlassSheetDetent(this.fraction);
  final double fraction;
}

/// A typed alert action. Cancel actions always complete the result with null.
@immutable
class LiquidGlassAlertAction<T> {
  const LiquidGlassAlertAction({
    required this.label,
    required this.value,
    this.enabled = true,
    this.destructive = false,
    this.cancel = false,
    this.icon,
  });

  final String label;
  final T value;
  final bool enabled;
  final bool destructive;
  final bool cancel;
  final IconData? icon;
}

/// Shows a glass alert using Flutter navigation, focus and text rendering.
///
/// Attach a LiquidGlassNavigatorObserver to the selected Navigator when native
/// glass is in use. Like a dialog, local inherited themes are captured on open.
/// Barrier, back, escape and cancel actions return null. Programmatic
/// `Navigator.pop<T>(context, result)` has the usual Navigator behavior.
/// [barrierColor] replaces the default scrim: 20% black in a light theme,
/// 48% in a dark one.
/// [anchorPoint] selects the nearest fold-separated pane in window coordinates.
Future<T?> showLiquidGlassAlert<T>({
  required BuildContext context,
  required List<LiquidGlassAlertAction<T>> actions,
  Widget? title,
  Widget? content,
  LiquidGlassAlertStyle style = LiquidGlassAlertStyle.alert,
  bool barrierDismissible = true,
  bool useRootNavigator = true,
  RouteSettings? routeSettings,
  String? semanticLabel,
  Color? barrierColor,
  Offset? anchorPoint,
}) {
  if (actions.isEmpty) {
    throw ArgumentError.value(actions, 'actions', 'Must not be empty.');
  }
  final stableActions = List<LiquidGlassAlertAction<T>>.unmodifiable(actions);
  return _showPopup<T>(
    context: context,
    useRootNavigator: useRootNavigator,
    barrierDismissible: barrierDismissible,
    settings: routeSettings,
    // A native glass view reads the bottom safe-area inset once, from where it
    // first lays out. Sliding up from below would place the cancel group over
    // the home-indicator inset and leave its glass short for the whole
    // presentation, so native action sheets only fade.
    slide:
        style == LiquidGlassAlertStyle.actionSheet &&
        LiquidGlassTheme.modeOf(context) != LiquidGlassMode.native,
    barrierColor: barrierColor ?? _modalBarrier(context),
    anchorPoint: anchorPoint,
    preferLowerPane: style == LiquidGlassAlertStyle.actionSheet,
    builder: (context) => _Alert<T>(
      title: title,
      content: content,
      actions: stableActions,
      style: style,
      semanticLabel: semanticLabel,
    ),
  );
}

/// Shows arbitrary Flutter content in a sheet with medium and large detents.
///
/// The builder receives a [PrimaryScrollController]. Set `primary: true` on a
/// single scroll view (or use `PrimaryScrollController.of(context)`) to hand
/// scrolling to the sheet until its largest detent is reached. Non-scrollable
/// content can still resize and dismiss the sheet using the drag handle.
/// Keyboard space and system safe areas are removed from the available height.
///
/// With [fitContent] the sheet is only as tall as its content, up to the large
/// detent, instead of opening at a detent; [detents] and [initialDetent] do not
/// apply. As in a modal bottom sheet, the content is laid out with a bounded
/// height and decides its own size: use a column with
/// `mainAxisSize: MainAxisSize.min`, and give anything that can outgrow the
/// sheet its own scrolling (a `ListView(shrinkWrap: true)`, or a
/// `SingleChildScrollView` in a `Flexible`). The builder still receives a
/// [PrimaryScrollController]. There are no intermediate stops, so the drag
/// handle only drags the whole sheet down to dismiss it.
///
/// [barrierColor] replaces the default scrim: 20% black in a light theme, 48%
/// in a dark one.
/// [anchorPoint] selects a pane in window coordinates. A horizontal fold
/// defaults to the lower pane; a vertical fold defaults to the leading pane.
Future<T?> showLiquidGlassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool useRootNavigator = true,
  List<LiquidGlassSheetDetent> detents = const [
    LiquidGlassSheetDetent.medium,
    LiquidGlassSheetDetent.large,
  ],
  LiquidGlassSheetDetent initialDetent = LiquidGlassSheetDetent.medium,
  bool fitContent = false,
  bool barrierDismissible = true,
  bool enableDrag = true,
  bool showDragHandle = true,
  RouteSettings? routeSettings,
  String? semanticLabel,
  Color? barrierColor,
  Offset? anchorPoint,
}) {
  if (!fitContent && (detents.isEmpty || !detents.contains(initialDetent))) {
    throw ArgumentError('detents must contain the initialDetent.');
  }
  final heights = detents.map((value) => value.fraction).toSet().toList()
    ..sort();
  return _showPopup<T>(
    context: context,
    useRootNavigator: useRootNavigator,
    barrierDismissible: barrierDismissible,
    settings: routeSettings,
    slide: true,
    anchorPoint: anchorPoint,
    preferLowerPane: true,
    barrierColor: barrierColor ?? _modalBarrier(context),
    builder: (context) => fitContent
        ? _FitSheet(
            builder: builder,
            enableDrag: enableDrag,
            showDragHandle: showDragHandle,
            semanticLabel: semanticLabel,
          )
        : _Sheet(
            builder: builder,
            heights: heights,
            initial: initialDetent.fraction,
            enableDrag: enableDrag,
            showDragHandle: showDragHandle,
            semanticLabel: semanticLabel,
          ),
  );
}

/// Shows content anchored to a mounted widget, following its layout and scroll.
///
/// The popover prefers the space below its anchor, flips above when necessary,
/// and clamps within the keyboard and safe-area bounds. Removing the anchor
/// dismisses only this route, including when another popup is above it.
/// It scales from the anchor edge it is attached to.
///
/// By default the popover is exactly [width] wide. With [fitContent] it takes
/// the content's intrinsic width, between 160 and [width]; the content must
/// then support intrinsic sizing (no lazy lists or unbounded flex).
///
/// [barrierColor] replaces the default scrim, 8% black in both themes.
Future<T?> showLiquidGlassPopover<T>({
  required BuildContext context,
  required BuildContext anchorContext,
  required WidgetBuilder builder,
  bool useRootNavigator = true,
  bool barrierDismissible = true,
  double width = 320,
  double maxHeight = 480,
  double gap = 8,
  bool fitContent = false,
  bool? requestFocus,
  RouteSettings? routeSettings,
  String? semanticLabel,
  Color? barrierColor,
}) {
  if (!width.isFinite ||
      width <= 0 ||
      !maxHeight.isFinite ||
      maxHeight <= 0 ||
      !gap.isFinite ||
      gap < 0) {
    throw ArgumentError('Popover dimensions must be finite and positive.');
  }
  if (!anchorContext.mounted) return Future<T?>.value();
  return _showPopup<T>(
    context: context,
    useRootNavigator: useRootNavigator,
    barrierDismissible: barrierDismissible,
    settings: routeSettings,
    requestFocus: requestFocus,
    barrierColor: barrierColor ?? Colors.black.withValues(alpha: .08),
    // The popover scales itself from its anchor edge; the route only fades.
    scale: false,
    followsAnchor: true,
    builder: (context) => _Popover(
      anchorContext: anchorContext,
      builder: builder,
      width: width,
      maxHeight: maxHeight,
      gap: gap,
      fitContent: fitContent,
      semanticLabel: semanticLabel,
    ),
  );
}

/// The default dimming behind alerts and sheets. A dark page needs a deeper
/// scrim for the modal layer to read as separate, as on iOS.
Color _modalBarrier(BuildContext context) => Colors.black.withValues(
  alpha: Theme.of(context).brightness == Brightness.dark ? .48 : .2,
);

Future<T?> _showPopup<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  required bool useRootNavigator,
  required bool barrierDismissible,
  required RouteSettings? settings,
  bool? requestFocus,
  bool slide = false,
  bool scale = true,
  Offset? anchorPoint,
  bool preferLowerPane = false,
  bool followsAnchor = false,
  required Color barrierColor,
}) {
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  final localGlass = LiquidGlassTheme.of(context);
  return navigator.push<T>(
    _GlassPopupRoute<T>(
      builder: (context) {
        // An anchored popover chooses its own pane on every anchor move.
        final page = followsAnchor
            ? Builder(builder: builder)
            : _PopupPane(
                anchorPoint: anchorPoint,
                preferLower: preferLowerPane,
                builder: (context, _) => builder(context),
              );
        if (mayHaveVerticalSystemBars &&
            LiquidGlassWindowGeometry.maybeOf(context) == null) {
          return LiquidGlassWindowGeometryScope(child: page);
        }
        return page;
      },
      dismissible: barrierDismissible,
      label: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      // Global themes remain live. A locally scoped theme is captured, matching
      // Flutter's dialog behavior for a theme below the selected Navigator.
      localGlass: localGlass == LiquidGlassTheme.of(navigator.context)
          ? null
          : localGlass,
      reduceMotion:
          localGlass.reduceMotion || MediaQuery.disableAnimationsOf(context),
      slide: slide,
      scale: scale,
      barrierColor: barrierColor,
      // A popup whose own content is not on native glass would paint Flutter
      // material over the page's native views, so it isolates them, as other
      // popups do.
      nativeContent: LiquidGlassTheme.modeOf(context) == LiquidGlassMode.native,
      settings: settings,
      requestFocus: requestFocus,
    ),
  );
}

/// Only the popup content is confined. The barrier still covers the chosen
/// Navigator. Preserve this subtree as the window folds, unfolds or resizes.
class _PopupPane extends StatelessWidget {
  const _PopupPane({
    required this.builder,
    this.anchorPoint,
    this.overlayAnchor,
    this.preferLower = false,
  });

  final Widget Function(BuildContext, Offset) builder;
  final Offset? anchorPoint;
  final Offset? overlayAnchor;
  final bool preferLower;

  @override
  Widget build(BuildContext context) {
    final geometry = LiquidGlassWindowGeometry.of(context);
    final media = MediaQuery.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = Offset.zero & constraints.biggest;
        var pane = viewport;
        var localMedia = media;
        if (geometry.activeDivision != null) {
          // An inner Navigator's overlay may itself be offset or already lie
          // entirely in one pane. Geometry is measured in the Flutter window.
          final render = Navigator.of(
            context,
          ).overlay?.context.findRenderObject();
          final overlay = render is RenderBox && render.attached
              ? render
              : null;
          Offset global(Offset point) => overlay?.localToGlobal(point) ?? point;
          Offset local(Offset point) => overlay?.globalToLocal(point) ?? point;
          final visible = Rect.fromPoints(
            global(viewport.topLeft),
            global(viewport.bottomRight),
          );
          final target = overlayAnchor == null
              ? anchorPoint
              : global(overlayAnchor!);
          var selected = geometry
              .subScreenFor(
                anchorPoint: target,
                textDirection: Directionality.of(context),
                preferSecondaryOnHorizontalDivision: preferLower,
              )
              .intersect(visible);
          if (selected.isEmpty) {
            selected = geometry
                .subScreenFor(anchorPoint: visible.center)
                .intersect(visible);
          }
          if (!selected.isEmpty && selected.isFinite) {
            final clipped = Rect.fromPoints(
              local(selected.topLeft),
              local(selected.bottomRight),
            ).intersect(viewport);
            if (clipped.isFinite && !clipped.isEmpty) {
              pane = clipped;
              final mediaRect = (media.size == geometry.size ? selected : pane)
                  .intersect(Offset.zero & media.size);
              if (!mediaRect.isEmpty) {
                localMedia = media
                    .removeDisplayFeatures(mediaRect)
                    .copyWith(size: pane.size);
              }
            }
          }
        }
        return Padding(
          padding: EdgeInsets.fromLTRB(
            pane.left,
            pane.top,
            viewport.right - pane.right,
            viewport.bottom - pane.bottom,
          ),
          child: MediaQuery(
            data: localMedia,
            child: Builder(
              builder: (context) => builder(context, pane.topLeft),
            ),
          ),
        );
      },
    );
  }
}

/// Lets Flutter content that an app paints above the package's alerts,
/// sheets and popovers, such as a toast in its own [OverlayEntry], extend
/// past the popup without being clipped.
///
/// Those popups leave the native glass of the page below them on screen.
/// Flutter content painted above such a popup is then only safe on the
/// popup's own surface: outside it, where the page's native views sit,
/// Flutter's iOS platform view composition can drop it. While at least one
/// guard is mounted, these popups instead isolate the page, as other popups
/// do: the page's native controls are drawn by Flutter until the guard is
/// gone. The popups' own native views are unaffected. When the guard mounts
/// while such a popup is open, [child] is painted from the frame in which the
/// page is isolated.
///
/// Keep passive overlays, such as a toast positioned clear of native bars,
/// outside this guard so they leave the page's native controls in place.
/// A guard changes nothing while none of these popups is open. Flutter
/// content overlapping native views on a page without a popup needs its own
/// occlusion handling (see the README).
class LiquidGlassOverlayGuard extends StatefulWidget {
  const LiquidGlassOverlayGuard({super.key, required this.child});

  final Widget child;

  @override
  State<LiquidGlassOverlayGuard> createState() =>
      _LiquidGlassOverlayGuardState();
}

class _LiquidGlassOverlayGuardState extends State<LiquidGlassOverlayGuard> {
  bool _counted = false;
  late bool _shown = !nativeRouteCoverage.keepsAny;

  @override
  void initState() {
    super.initState();
    // Coverage listeners rebuild, which is not allowed while this guard is
    // being built; the count changes once the frame is done.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _counted = true;
      nativeOverlayGuards.value++;
      if (!_shown) setState(() => _shown = true);
    });
  }

  @override
  void dispose() {
    if (_counted) {
      // Dispose runs within a frame, so the callback runs as it ends.
      SchedulerBinding.instance.addPostFrameCallback(
        (_) => nativeOverlayGuards.value--,
      );
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Visibility(
    visible: _shown,
    maintainState: true,
    maintainAnimation: true,
    maintainSize: true,
    child: widget.child,
  );
}

class _GlassPopupRoute<T> extends PopupRoute<T> implements NativeKeepingPopup {
  _GlassPopupRoute({
    required this.builder,
    required this.dismissible,
    required this.label,
    required this.themes,
    required this.localGlass,
    required this.reduceMotion,
    required this.slide,
    required this.scale,
    required this.barrierColor,
    required this.nativeContent,
    super.settings,
    super.requestFocus,
  }) : super(traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop);

  /// Whether the popup's content resolves to native glass.
  final bool nativeContent;
  final ValueNotifier<bool> _keeps = ValueNotifier(false);

  /// Has focus whenever the primary focus is in the popup, including in a
  /// navigator nested in it.
  final FocusNode _content = FocusNode(
    debugLabel: 'Liquid Glass popup content',
    canRequestFocus: false,
    skipTraversal: true,
  );
  bool _restoring = false;

  @override
  ValueListenable<bool> get keepsNativeBelow => _keeps;

  /// Flutter content beyond the popup's native surface would be clipped where
  /// the page's native views stay: a selection toolbar, its handles or the
  /// magnifier of a focused field in the popup, or an app's guarded overlay.
  bool get _wantsKeep =>
      nativeContent &&
      nativeOverlayGuards.value == 0 &&
      !(_content.hasFocus &&
          nativeSelectionFocus(FocusManager.instance.primaryFocus!));

  void _policyChanged() {
    if (!isActive) return;
    final next = _wantsKeep;
    if (next == _keeps.value) return;
    if (!next) {
      _keeps.value = false;
      return;
    }
    // Keep the page isolated for the frame that removes the toolbar or the
    // guarded overlay, so that the native views return only after it.
    if (_restoring) return;
    _restoring = true;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        _restoring = false;
        if (isActive && _wantsKeep) _keeps.value = true;
      })
      ..scheduleFrame();
  }

  @override
  void install() {
    super.install();
    _keeps.value = _wantsKeep;
    FocusManager.instance.addListener(_policyChanged);
    nativeOverlayGuards.addListener(_policyChanged);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_policyChanged);
    nativeOverlayGuards.removeListener(_policyChanged);
    _keeps.dispose();
    _content.dispose();
    super.dispose();
  }

  final WidgetBuilder builder;
  final bool dismissible;
  final String label;
  final CapturedThemes themes;
  final LiquidGlassThemeData? localGlass;
  final bool reduceMotion;
  final bool slide;
  final bool scale;
  @override
  final Color barrierColor;
  @override
  bool get barrierDismissible => dismissible;
  @override
  String get barrierLabel => label;
  @override
  Duration get transitionDuration =>
      reduceMotion ? Duration.zero : const Duration(milliseconds: 220);
  @override
  Duration get reverseTransitionDuration =>
      reduceMotion ? Duration.zero : const Duration(milliseconds: 180);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    Widget result = Focus(
      focusNode: _content,
      includeSemantics: false,
      child: Builder(builder: builder),
    );
    if (localGlass != null) {
      result = LiquidGlassTheme(data: localGlass!, child: result);
    }
    return themes.wrap(result);
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (reduceMotion ||
        LiquidGlassTheme.of(context).reduceMotion ||
        MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    final curve = animation.drive(CurveTween(curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: curve,
      child: slide
          ? SlideTransition(
              position: Tween(
                begin: const Offset(0, .1),
                end: Offset.zero,
              ).animate(curve),
              child: child,
            )
          : scale
          ? ScaleTransition(
              scale: Tween(begin: .96, end: 1.0).animate(curve),
              child: child,
            )
          : child,
    );
  }
}

class _Alert<T> extends StatefulWidget {
  const _Alert({
    required this.title,
    required this.content,
    required this.actions,
    required this.style,
    required this.semanticLabel,
  });

  final Widget? title;
  final Widget? content;
  final List<LiquidGlassAlertAction<T>> actions;
  final LiquidGlassAlertStyle style;
  final String? semanticLabel;

  @override
  State<_Alert<T>> createState() => _AlertState<T>();
}

class _AlertState<T> extends State<_Alert<T>> {
  bool _submitted = false;

  void _select(LiquidGlassAlertAction<T> action) {
    if (_submitted || !action.enabled || !ModalRoute.of(context)!.isCurrent) {
      return;
    }
    _submitted = true;
    LiquidGlassFeedback.tap(context);
    Navigator.of(context).pop<T>(action.cancel ? null : action.value);
  }

  Widget _button(LiquidGlassAlertAction<T> action) {
    final theme = Theme.of(context);
    return TextButton(
      onPressed: action.enabled ? () => _select(action) : null,
      style: TextButton.styleFrom(
        enableFeedback: false,
        minimumSize: const Size(48, 52),
        foregroundColor: action.destructive
            ? theme.colorScheme.error
            : LiquidGlassTheme.of(context).colors.accent ??
                  theme.colorScheme.primary,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: const RoundedRectangleBorder(),
        textStyle: theme.textTheme.titleMedium?.copyWith(
          fontWeight: action.cancel ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (action.icon != null) ...[
            Icon(action.icon),
            const SizedBox(width: 8),
          ],
          Flexible(child: Text(action.label, textAlign: TextAlign.center)),
        ],
      ),
    );
  }

  /// Two alert actions sit side by side, with the cancel action first, as in
  /// UIKit. Large text stacks them so labels keep a usable width.
  Widget _pair(List<LiquidGlassAlertAction<T>> actions) {
    final ordered = actions.first.cancel || !actions.last.cancel
        ? actions
        : actions.reversed.toList();
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _button(ordered.first)),
          const VerticalDivider(width: 1),
          Expanded(child: _button(ordered.last)),
        ],
      ),
    );
  }

  Widget _group(Widget child) => LiquidGlassSurface(
    radius: 28,
    child: Material(
      color: Colors.transparent,
      child: SingleChildScrollView(child: child),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final media = MediaQuery.of(context);
    final isSheet = widget.style == LiquidGlassAlertStyle.actionSheet;
    // An action sheet keeps its cancel actions apart from the other actions.
    final grouped = isSheet && widget.actions.any((action) => action.cancel);
    final main = grouped
        ? widget.actions.where((action) => !action.cancel).toList()
        : widget.actions;
    final cancel = grouped
        ? widget.actions.where((action) => action.cancel).toList()
        : <LiquidGlassAlertAction<T>>[];
    final sideBySide =
        !isSheet && main.length == 2 && media.textScaler.scale(17) <= 22;
    final hasText = widget.title != null || widget.content != null;
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: Align(
          alignment: isSheet ? Alignment.bottomCenter : Alignment.center,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: isSheet ? 480 : 360),
            child: Semantics(
              scopesRoute: true,
              namesRoute: true,
              label:
                  widget.semanticLabel ??
                  MaterialLocalizations.of(context).alertDialogLabel,
              explicitChildNodes: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (hasText || main.isNotEmpty)
                    Flexible(
                      child: _group(
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (hasText)
                              Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (widget.title != null)
                                      DefaultTextStyle.merge(
                                        style: theme.textTheme.titleLarge,
                                        textAlign: TextAlign.center,
                                        child: widget.title!,
                                      ),
                                    if (widget.title != null &&
                                        widget.content != null)
                                      const SizedBox(height: 12),
                                    if (widget.content != null) widget.content!,
                                  ],
                                ),
                              ),
                            if (sideBySide) ...[
                              const Divider(height: 1),
                              _pair(main),
                            ] else
                              for (final action in main) ...[
                                if (hasText || action != main.first)
                                  const Divider(height: 1),
                                _button(action),
                              ],
                          ],
                        ),
                      ),
                    ),
                  if (cancel.isNotEmpty) ...[
                    if (hasText || main.isNotEmpty) const SizedBox(height: 8),
                    _group(
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final action in cancel) ...[
                            if (action != cancel.first)
                              const Divider(height: 1),
                            _button(action),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Sheet extends StatefulWidget {
  const _Sheet({
    required this.builder,
    required this.heights,
    required this.initial,
    required this.enableDrag,
    required this.showDragHandle,
    required this.semanticLabel,
  });

  final WidgetBuilder builder;
  final List<double> heights;
  final double initial;
  final bool enableDrag;
  final bool showDragHandle;
  final String? semanticLabel;

  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> with SingleTickerProviderStateMixin {
  final _controller = DraggableScrollableController();
  bool _closing = false;
  double _availableHeight = 1;
  late double _manualSize = widget.initial;
  late final AnimationController _manualAnimation;

  @override
  void initState() {
    super.initState();
    _manualAnimation = AnimationController.unbounded(
      vsync: this,
      value: widget.initial,
    )..addListener(() => setState(() => _manualSize = _manualAnimation.value));
  }

  @override
  void dispose() {
    _controller.dispose();
    _manualAnimation.dispose();
    super.dispose();
  }

  void _dismiss() {
    if (_closing || !mounted || !ModalRoute.of(context)!.isCurrent) return;
    _closing = true;
    Navigator.of(context).pop();
  }

  void _settle(DragEndDetails details) {
    if (_closing) return;
    final size = _controller.isAttached ? _controller.size : _manualSize;
    if (size < widget.heights.first * .75 ||
        (details.primaryVelocity ?? 0) > 900 && size <= widget.heights.first) {
      _dismiss();
      return;
    }
    final target = widget.heights.reduce(
      (a, b) => (a - size).abs() < (b - size).abs() ? a : b,
    );
    if (!_controller.isAttached) {
      if (LiquidGlassTheme.of(context).reduceMotion ||
          MediaQuery.disableAnimationsOf(context)) {
        _manualAnimation.value = target;
      } else {
        _manualAnimation.animateTo(
          target,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
        );
      }
      return;
    }
    if (LiquidGlassTheme.of(context).reduceMotion ||
        MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpTo(target);
    } else {
      _controller.animateTo(
        target,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final min = widget.enableDrag ? .15 : widget.initial;
    final max = widget.enableDrag ? widget.heights.last : widget.initial;
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SafeArea(
        minimum: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: LayoutBuilder(
          builder: (context, constraints) {
            _availableHeight = constraints.maxHeight;
            return Align(
              alignment: Alignment.bottomCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: NotificationListener<DraggableScrollableNotification>(
                  onNotification: (notification) {
                    if (widget.enableDrag &&
                        notification.depth == 0 &&
                        notification.extent <= min + .005) {
                      _dismiss();
                    }
                    return false;
                  },
                  child: DraggableScrollableSheet(
                    controller: _controller,
                    initialChildSize: _manualSize,
                    minChildSize: min,
                    maxChildSize: max,
                    expand: false,
                    snap: widget.enableDrag,
                    snapSizes: widget.enableDrag ? widget.heights : null,
                    builder: (context, scrollController) => Semantics(
                      scopesRoute: true,
                      namesRoute: true,
                      label:
                          widget.semanticLabel ??
                          MaterialLocalizations.of(context).dialogLabel,
                      explicitChildNodes: true,
                      child: LiquidGlassSurface(
                        key: const ValueKey('liquid-glass-sheet-surface'),
                        radius: 28,
                        child: Material(
                          color: Colors.transparent,
                          child: Column(
                            children: [
                              if (widget.showDragHandle)
                                GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onVerticalDragUpdate: widget.enableDrag
                                      ? (details) {
                                          if (_closing) {
                                            return;
                                          }
                                          final size = _controller.isAttached
                                              ? _controller.size
                                              : _manualSize;
                                          final next =
                                              (size -
                                                      details.delta.dy /
                                                          _availableHeight)
                                                  .clamp(min, max);
                                          if (_controller.isAttached) {
                                            _controller.jumpTo(next);
                                          } else {
                                            _manualAnimation.value = next;
                                          }
                                        }
                                      : null,
                                  onVerticalDragEnd: widget.enableDrag
                                      ? _settle
                                      : null,
                                  onVerticalDragCancel: widget.enableDrag
                                      ? () => _settle(DragEndDetails())
                                      : null,
                                  child: const _SheetGrabber(),
                                ),
                              Expanded(
                                child: PrimaryScrollController(
                                  controller: scrollController,
                                  child: MediaQuery.removePadding(
                                    context: context,
                                    removeTop: true,
                                    removeBottom: true,
                                    child: MediaQuery.removeViewInsets(
                                      context: context,
                                      removeBottom: true,
                                      child: Builder(builder: widget.builder),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The grab handle shared by both sheet kinds. Gestures are attached by the
/// sheet, which knows what dragging means for it.
class _SheetGrabber extends StatelessWidget {
  const _SheetGrabber();

  @override
  Widget build(BuildContext context) => SizedBox(
    key: const ValueKey('liquid-glass-sheet-handle'),
    height: 32,
    width: double.infinity,
    child: Center(
      child: Container(
        height: 5,
        width: 36,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .25),
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    ),
  );
}

/// A sheet as tall as its content, up to the large detent. It has no
/// intermediate stops, so the handle only drags the whole sheet down to dismiss
/// it; there is no [DraggableScrollableSheet] to coordinate with.
class _FitSheet extends StatefulWidget {
  const _FitSheet({
    required this.builder,
    required this.enableDrag,
    required this.showDragHandle,
    required this.semanticLabel,
  });

  final WidgetBuilder builder;
  final bool enableDrag;
  final bool showDragHandle;
  final String? semanticLabel;

  @override
  State<_FitSheet> createState() => _FitSheetState();
}

class _FitSheetState extends State<_FitSheet>
    with SingleTickerProviderStateMixin {
  final _panel = GlobalKey();
  final _scroll = ScrollController();
  // How far the handle has pulled the panel below its resting place.
  late final AnimationController _pulled = AnimationController.unbounded(
    vsync: this,
  );
  bool _closing = false;

  @override
  void dispose() {
    _pulled.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _dismiss() {
    if (_closing || !mounted || !ModalRoute.of(context)!.isCurrent) return;
    _closing = true;
    Navigator.of(context).pop();
  }

  void _pull(DragUpdateDetails details) {
    if (_closing) return;
    _pulled.value = (_pulled.value + details.delta.dy).clamp(
      0.0,
      double.infinity,
    );
  }

  void _release(DragEndDetails details) {
    if (_closing) return;
    final height =
        (_panel.currentContext?.findRenderObject() as RenderBox?)?.size.height;
    // The same thresholds as the detent sheet: a quarter of the way down, or
    // a quick downward flick.
    if (_pulled.value > (height ?? 0) * .25 ||
        (details.primaryVelocity ?? 0) > 900) {
      _dismiss();
      return;
    }
    if (LiquidGlassTheme.of(context).reduceMotion ||
        MediaQuery.disableAnimationsOf(context)) {
      _pulled.value = 0;
    } else {
      _pulled.animateTo(
        0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        minimum: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: LayoutBuilder(
          builder: (context, constraints) => Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 640,
                maxHeight:
                    constraints.maxHeight *
                    LiquidGlassSheetDetent.large.fraction,
              ),
              child: AnimatedBuilder(
                animation: _pulled,
                builder: (context, child) => Transform.translate(
                  offset: Offset(0, _pulled.value),
                  child: child,
                ),
                child: KeyedSubtree(
                  key: _panel,
                  child: Semantics(
                    scopesRoute: true,
                    namesRoute: true,
                    label:
                        widget.semanticLabel ??
                        MaterialLocalizations.of(context).dialogLabel,
                    explicitChildNodes: true,
                    child: LiquidGlassSurface(
                      key: const ValueKey('liquid-glass-sheet-surface'),
                      radius: 28,
                      child: Material(
                        color: Colors.transparent,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (widget.showDragHandle)
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onVerticalDragUpdate: widget.enableDrag
                                    ? _pull
                                    : null,
                                onVerticalDragEnd: widget.enableDrag
                                    ? _release
                                    : null,
                                onVerticalDragCancel: widget.enableDrag
                                    ? () => _release(DragEndDetails())
                                    : null,
                                child: const _SheetGrabber(),
                              ),
                            Flexible(
                              child: PrimaryScrollController(
                                controller: _scroll,
                                child: MediaQuery.removePadding(
                                  context: context,
                                  removeTop: true,
                                  removeBottom: true,
                                  child: MediaQuery.removeViewInsets(
                                    context: context,
                                    removeBottom: true,
                                    child: Builder(builder: widget.builder),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Uses only frames the application already produces. One process-wide frame
/// hook avoids keeping a ticker (and the GPU) running while a popover is idle.
class _AnchorFrames {
  static final Set<VoidCallback> _listeners = {};
  static bool _installed = false;

  static void add(VoidCallback callback) {
    _listeners.add(callback);
    if (_installed) return;
    _installed = true;
    SchedulerBinding.instance.addPersistentFrameCallback((_) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        for (final listener in _listeners.toList()) {
          if (_listeners.contains(listener)) listener();
        }
      });
    });
  }

  static void remove(VoidCallback callback) => _listeners.remove(callback);
}

class _Popover extends StatefulWidget {
  const _Popover({
    required this.anchorContext,
    required this.builder,
    required this.width,
    required this.maxHeight,
    required this.gap,
    required this.fitContent,
    required this.semanticLabel,
  });

  final BuildContext anchorContext;
  final WidgetBuilder builder;
  final double width;
  final double maxHeight;
  final double gap;
  final bool fitContent;
  final String? semanticLabel;

  @override
  State<_Popover> createState() => _PopoverState();
}

/// Where the popover attaches to its anchor, as an alignment inside the
/// popover. The layout delegate writes it while positioning; the scale
/// transition reads it on the next animation frame.
class _PopoverOrigin {
  Alignment alignment = Alignment.topCenter;
}

class _PopoverState extends State<_Popover> {
  Rect? _anchor;
  bool _closing = false;
  final _origin = _PopoverOrigin();

  @override
  void initState() {
    super.initState();
    _AnchorFrames.add(_updateAnchor);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateAnchor());
  }

  @override
  void dispose() {
    _AnchorFrames.remove(_updateAnchor);
    super.dispose();
  }

  void _updateAnchor() {
    if (!mounted || _closing) return;
    final source = widget.anchorContext;
    final box = source.mounted ? source.findRenderObject() : null;
    final overlay = Navigator.of(context).overlay?.context.findRenderObject();
    if (box is! RenderBox ||
        !box.attached ||
        !box.hasSize ||
        overlay is! RenderBox ||
        !overlay.attached) {
      _closing = true;
      final route = ModalRoute.of(context)!;
      if (!route.isActive) return;
      final navigator = Navigator.of(context);
      if (route.isCurrent) {
        navigator.pop();
      } else {
        navigator.removeRoute(route);
      }
      return;
    }
    final rect = MatrixUtils.transformRect(
      box.getTransformTo(overlay),
      Offset.zero & box.size,
    );
    if (!rect.isFinite) return;
    if (_anchor != rect) setState(() => _anchor = rect);
  }

  @override
  Widget build(BuildContext context) =>
      _PopupPane(overlayAnchor: _anchor?.center, builder: _buildInPane);

  Widget _buildInPane(BuildContext context, Offset origin) {
    final media = MediaQuery.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final bounds = Rect.fromLTRB(
          math.min(media.padding.left + 12, constraints.maxWidth / 2),
          math.min(media.padding.top + 12, constraints.maxHeight / 2),
          math.max(
            constraints.maxWidth / 2,
            constraints.maxWidth - media.padding.right - 12,
          ),
          math.max(
            media.padding.top + 12,
            constraints.maxHeight -
                math.max(media.padding.bottom, media.viewInsets.bottom) -
                12,
          ),
        );
        final anchor = _anchor?.shift(-origin);
        if (anchor == null) return const SizedBox.expand();
        final glass = LiquidGlassTheme.of(context);
        final animation = ModalRoute.of(context)?.animation;
        final animate =
            animation != null &&
            !glass.reduceMotion &&
            !MediaQuery.disableAnimationsOf(context);
        return CustomSingleChildLayout(
          delegate: _PopoverLayout(
            anchor: anchor,
            bounds: bounds,
            width: widget.width,
            maxHeight: widget.maxHeight,
            gap: widget.gap,
            fitContent: widget.fitContent,
            direction: Directionality.of(context),
            origin: _origin,
          ),
          child: _AnchorScale(
            animation: animate ? animation : null,
            origin: _origin,
            child: Semantics(
              scopesRoute: true,
              namesRoute: true,
              label:
                  widget.semanticLabel ??
                  MaterialLocalizations.of(context).popupMenuLabel,
              explicitChildNodes: true,
              child: LiquidGlassSurface(
                key: const ValueKey('liquid-glass-popover-surface'),
                radius: 24,
                child: Material(
                  color: Colors.transparent,
                  child: Builder(builder: widget.builder),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Scales its child about the anchor attachment point recorded by the layout.
class _AnchorScale extends StatelessWidget {
  const _AnchorScale({
    required this.animation,
    required this.origin,
    required this.child,
  });

  final Animation<double>? animation;
  final _PopoverOrigin origin;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final animation = this.animation;
    if (animation == null) return child;
    final curve = animation.drive(CurveTween(curve: Curves.easeOutCubic));
    return AnimatedBuilder(
      animation: curve,
      child: child,
      builder: (context, child) => Transform.scale(
        scale: .92 + .08 * curve.value,
        alignment: origin.alignment,
        child: child,
      ),
    );
  }
}

class _PopoverLayout extends SingleChildLayoutDelegate {
  const _PopoverLayout({
    required this.anchor,
    required this.bounds,
    required this.width,
    required this.maxHeight,
    required this.gap,
    required this.fitContent,
    required this.direction,
    required this.origin,
  });

  final Rect anchor;
  final Rect bounds;
  final double width;
  final double maxHeight;
  final double gap;
  final bool fitContent;
  final TextDirection direction;
  final _PopoverOrigin origin;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final maxWidth = math.min(width, bounds.width);
    return BoxConstraints(
      minWidth: fitContent ? math.min(160, maxWidth) : maxWidth,
      maxWidth: maxWidth,
      maxHeight: math.min(maxHeight, bounds.height),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final below = bounds.bottom - anchor.bottom - gap;
    final above = anchor.top - bounds.top - gap;
    final useBelow = below >= childSize.height || below >= above;
    final x = direction == TextDirection.ltr
        ? anchor.left
        : anchor.right - childSize.width;
    final y = useBelow
        ? anchor.bottom + gap
        : anchor.top - gap - childSize.height;
    final position = Offset(
      x.clamp(
        bounds.left,
        math.max(bounds.left, bounds.right - childSize.width),
      ),
      y.clamp(
        bounds.top,
        math.max(bounds.top, bounds.bottom - childSize.height),
      ),
    );
    // Attach at the anchor's centre, kept inside the popover's own edges.
    final attachX = (anchor.center.dx - position.dx).clamp(
      0.0,
      childSize.width,
    );
    origin.alignment = Alignment(
      childSize.width == 0 ? 0 : attachX / childSize.width * 2 - 1,
      useBelow ? -1 : 1,
    );
    return position;
  }

  @override
  bool shouldRelayout(_PopoverLayout oldDelegate) =>
      anchor != oldDelegate.anchor ||
      bounds != oldDelegate.bounds ||
      width != oldDelegate.width ||
      maxHeight != oldDelegate.maxHeight ||
      gap != oldDelegate.gap ||
      fitContent != oldDelegate.fitContent ||
      direction != oldDelegate.direction;
}
