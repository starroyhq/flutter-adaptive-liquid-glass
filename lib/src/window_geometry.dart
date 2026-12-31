import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

part 'hinge.dart';

/// A size class reported by UIKit for an axis of the current window.
enum LiquidGlassWindowSizeClass { compact, regular }

/// The edge UIKit recommends for vertical navigation in this window.
enum LiquidGlassVerticalBarEdge { leading, trailing }

/// How a region affects layout in the current Flutter view.
enum LiquidGlassReservedRegionKind {
  /// A fold or hinge that may divide the view into panes.
  division,

  /// An area reserved for system UI or a hardware obstruction.
  occlusion,
}

/// A system region in the same logical coordinates as [DisplayFeature.bounds].
@immutable
class LiquidGlassReservedRegion {
  const LiquidGlassReservedRegion({
    required this.bounds,
    required this.kind,
    required this.isActive,
    this.posture = DisplayFeatureState.unknown,
  });

  final Rect bounds;
  final LiquidGlassReservedRegionKind kind;

  /// Whether the region currently affects layout. A flat fold can be inactive.
  final bool isActive;

  /// The observed fold posture, when the system reports it.
  final DisplayFeatureState posture;

  @override
  bool operator ==(Object other) =>
      other is LiquidGlassReservedRegion &&
      bounds == other.bounds &&
      kind == other.kind &&
      isActive == other.isActive &&
      posture == other.posture;

  @override
  int get hashCode => Object.hash(bounds, kind, isActive, posture);
}

/// Geometry for arranging navigation and content in the current Flutter view.
@immutable
class LiquidGlassWindowGeometry {
  const LiquidGlassWindowGeometry._({
    required this.size,
    required this.safeArea,
    required this.horizontalSizeClass,
    required this.verticalSizeClass,
    required this.verticalBarEdge,
    required this.topBarFrame,
    required this.displayFeatures,
    required this.reservedRegions,
    required this.windowControlMargins,
  });

  /// The window size in logical pixels.
  final Size size;

  /// The persistent safe-area insets from [MediaQueryData.viewPadding].
  final EdgeInsets safeArea;

  /// UIKit's size class for the horizontal axis, when available.
  final LiquidGlassWindowSizeClass? horizontalSizeClass;

  /// UIKit's size class for the vertical axis, when available.
  final LiquidGlassWindowSizeClass? verticalSizeClass;

  /// UIKit's recommended vertical navigation edge, when available.
  final LiquidGlassVerticalBarEdge? verticalBarEdge;

  /// UIKit's layout guide for a 48-point top bar, in window coordinates.
  ///
  /// On supported iPhones this row can share the top inset with the status
  /// items. [safeArea] still describes where page content can begin.
  final Rect? topBarFrame;

  /// Flutter display features supplemented by active UIKit divisions.
  final List<DisplayFeature> displayFeatures;

  /// System obstructions and divisions, including inactive UIKit regions.
  final List<LiquidGlassReservedRegion> reservedRegions;

  /// UIKit's window-control-aware content margins, when available on iPad.
  ///
  /// These are measured from the view's edges and can include standard
  /// margins. Use them as content margins for controls near window corners.
  final EdgeInsets? windowControlMargins;

  Iterable<LiquidGlassReservedRegion> get _divisions => reservedRegions.where(
    (r) => r.kind == LiquidGlassReservedRegionKind.division,
  );

  /// The first active fold or hinge. Use [subScreens] for multiple divisions.
  LiquidGlassReservedRegion? get activeDivision =>
      _divisions.where((r) => r.isActive).firstOrNull;

  /// The first inactive division, for example a fully open, flat fold.
  LiquidGlassReservedRegion? get inactiveDivision =>
      _divisions.where((r) => !r.isActive).firstOrNull;

  /// Active system or hardware obstructions, in window coordinates.
  List<LiquidGlassReservedRegion> get activeOcclusions => List.unmodifiable(
    reservedRegions.where(
      (r) => r.isActive && r.kind == LiquidGlassReservedRegionKind.occlusion,
    ),
  );

  /// Whether an active division separates left and right panes.
  bool get hasVerticalDivision => _divisions.any(
    (r) => r.isActive && r.bounds.top <= 0 && r.bounds.bottom >= size.height,
  );

  /// Whether an active division separates upper and lower panes.
  bool get hasHorizontalDivision => _divisions.any(
    (r) => r.isActive && r.bounds.left <= 0 && r.bounds.right >= size.width,
  );

  /// Panes created by active, spanning divisions. A corner camera or an
  /// inactive fold never narrows a whole page.
  List<Rect> get subScreens {
    final window = Offset.zero & size;
    final avoid = _divisions
        .where((r) => r.isActive)
        .map((r) => r.bounds)
        .where(
          (r) =>
              r.right > 0 &&
              r.bottom > 0 &&
              r.left < size.width &&
              r.top < size.height,
        );
    final panes = DisplayFeatureSubScreen.subScreensInBounds(window, avoid);
    return List.unmodifiable(panes.isEmpty ? [window] : panes);
  }

  /// Returns the pane closest to a window-space [anchorPoint]. Without one,
  /// use the reading-order start, optionally preferring the lower pane.
  Rect subScreenFor({
    Offset? anchorPoint,
    TextDirection textDirection = TextDirection.ltr,
    bool preferSecondaryOnHorizontalDivision = false,
  }) {
    final target =
        anchorPoint ??
        Offset(
          textDirection == TextDirection.rtl ? size.width : 0,
          preferSecondaryOnHorizontalDivision ? size.height : 0,
        );
    final panes = subScreens;
    double distance(Rect rect) =>
        (target -
                Offset(
                  target.dx.clamp(rect.left, rect.right).toDouble(),
                  target.dy.clamp(rect.top, rect.bottom).toDouble(),
                ))
            .distanceSquared;
    return panes.reduce((a, b) => distance(a) <= distance(b) ? a : b);
  }

  /// Edge clearances for a band in window coordinates. Use the component's
  /// actual band, e.g. the navigation heading, to avoid reserving a camera's
  /// entire column. Combine these with safe-area insets using the maximum.
  EdgeInsets occlusionSafeInsets([Rect? region]) {
    final target = region ?? (Offset.zero & size);
    if (target.isEmpty) return EdgeInsets.zero;
    var left = 0.0, right = 0.0, top = 0.0, bottom = 0.0;
    for (final item in activeOcclusions) {
      final overlap = target.intersect(item.bounds);
      if (overlap.isEmpty) continue;
      final atLeft = overlap.left == target.left;
      final atRight = overlap.right == target.right;
      final atTop = overlap.top == target.top;
      final atBottom = overlap.bottom == target.bottom;
      // A corner only affects controls in its band. Do not subtract the
      // status area a second time from a page or a complete pane.
      if (atLeft != atRight &&
          (atTop && atBottom ||
              region != null && target.width > target.height)) {
        if (atLeft) left = math.max(left, overlap.width);
        if (atRight) right = math.max(right, overlap.width);
      } else if (atTop != atBottom &&
          (atLeft && atRight ||
              region != null && target.height > target.width)) {
        if (atTop) top = math.max(top, overlap.height);
        if (atBottom) bottom = math.max(bottom, overlap.height);
      }
    }
    return EdgeInsets.fromLTRB(left, top, right, bottom);
  }

  /// Reads and subscribes to changes in the nearest geometry scope.
  ///
  /// Outside a scope this uses the current [MediaQuery].
  static LiquidGlassWindowGeometry of(BuildContext context) =>
      maybeOf(context) ?? _resolve(MediaQuery.of(context));

  /// The nearest scoped window geometry, or null without a scope.
  static LiquidGlassWindowGeometry? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_WindowGeometryData>()
      ?.geometry;

  static LiquidGlassWindowGeometry _resolve(
    MediaQueryData media, [
    _NativeWindowGeometry? snapshot,
  ]) {
    // View size and UIKit events travel through different channels. Apply a
    // snapshot only to the Flutter view size it was measured for.
    final native = snapshot?.matches(media.size) == true ? snapshot : null;
    final features = [...media.displayFeatures];
    final regions = media.displayFeatures.map(_flutterRegion).nonNulls.toList();
    for (final region
        in native?.regions ?? const <LiquidGlassReservedRegion>[]) {
      if (!regions.any(
        (existing) =>
            existing.bounds == region.bounds && existing.kind == region.kind,
      )) {
        regions.add(region);
      }
      if (region.kind == LiquidGlassReservedRegionKind.division &&
          region.isActive &&
          !features.any(
            (feature) =>
                feature.bounds == region.bounds &&
                (feature.type == DisplayFeatureType.fold ||
                    feature.type == DisplayFeatureType.hinge),
          )) {
        features.add(
          DisplayFeature(
            bounds: region.bounds,
            type: DisplayFeatureType.fold,
            state: region.posture,
          ),
        );
      }
    }
    return LiquidGlassWindowGeometry._(
      size: media.size,
      safeArea: media.viewPadding,
      horizontalSizeClass: native?.horizontalSizeClass,
      verticalSizeClass: native?.verticalSizeClass,
      verticalBarEdge: native?.verticalBarEdge,
      topBarFrame: native?.topBarFrame,
      displayFeatures: List.unmodifiable(features),
      reservedRegions: List.unmodifiable(regions),
      windowControlMargins: native?.windowControlMargins,
    );
  }

  static LiquidGlassReservedRegion? _flutterRegion(DisplayFeature feature) {
    final kind = switch (feature.type) {
      DisplayFeatureType.fold ||
      DisplayFeatureType.hinge => LiquidGlassReservedRegionKind.division,
      DisplayFeatureType.cutout => LiquidGlassReservedRegionKind.occlusion,
      _ => null,
    };
    if (kind == null) return null;
    return LiquidGlassReservedRegion(
      bounds: feature.bounds,
      kind: kind,
      isActive:
          feature.type != DisplayFeatureType.fold ||
          feature.state != DisplayFeatureState.postureFlat,
      posture: feature.state,
    );
  }

  bool _matches(LiquidGlassWindowGeometry other) =>
      size == other.size &&
      safeArea == other.safeArea &&
      horizontalSizeClass == other.horizontalSizeClass &&
      verticalSizeClass == other.verticalSizeClass &&
      verticalBarEdge == other.verticalBarEdge &&
      topBarFrame == other.topBarFrame &&
      windowControlMargins == other.windowControlMargins &&
      listEquals(displayFeatures, other.displayFeatures) &&
      listEquals(reservedRegions, other.reservedRegions);
}

/// Exposes window geometry to descendants and adds active UIKit divisions
/// to their [MediaQuery.displayFeaturesOf].
///
/// Place this in `MaterialApp.builder` or [WidgetsApp.builder] so the
/// Navigator, dialogs, and the rest of the app share the same view geometry.
class LiquidGlassWindowGeometryScope extends StatefulWidget {
  const LiquidGlassWindowGeometryScope({super.key, required this.child});

  final Widget child;

  @override
  State<LiquidGlassWindowGeometryScope> createState() =>
      _WindowGeometryScopeState();
}

// The plugin reports the current window once on subscription and thereafter
// only on changes. Share that subscription and replay the latest measurement
// to a page inserted above another page without an app-wide scope.
final _nativeGeometry = _WindowEvents(
  const EventChannel('flutter_adaptive_liquid_glass/window-geometry'),
  _NativeWindowGeometry.fromMessage,
);

class _WindowEvents<T> extends ValueNotifier<T?> {
  _WindowEvents(this._channel, this._decode) : super(null);

  final EventChannel _channel;
  final T? Function(Object?) _decode;
  StreamSubscription<Object?>? _subscription;

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return;
    _subscription ??= _channel.receiveBroadcastStream().listen(
      (event) => value = _decode(event),
      onError: (Object _) => value = null,
    );
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (hasListeners) return;
    unawaited(_subscription?.cancel());
    _subscription = null;
    value = null;
  }
}

class _WindowGeometryScopeState extends State<LiquidGlassWindowGeometryScope> {
  final _listen = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  @override
  void initState() {
    super.initState();
    if (_listen) _nativeGeometry.addListener(_changed);
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    if (_listen) _nativeGeometry.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final geometry = LiquidGlassWindowGeometry._resolve(
      media,
      _listen ? _nativeGeometry.value : null,
    );
    return _WindowGeometryData(
      geometry: geometry,
      // Keep the Navigator and other descendants mounted as folds appear and disappear.
      child: MediaQuery(
        data: media.copyWith(displayFeatures: geometry.displayFeatures),
        child: widget.child,
      ),
    );
  }
}

class _WindowGeometryData extends InheritedWidget {
  const _WindowGeometryData({required this.geometry, required super.child});

  final LiquidGlassWindowGeometry geometry;

  @override
  bool updateShouldNotify(_WindowGeometryData oldWidget) =>
      !geometry._matches(oldWidget.geometry);
}

class _NativeWindowGeometry {
  const _NativeWindowGeometry({
    required this.size,
    required this.horizontalSizeClass,
    required this.verticalSizeClass,
    required this.verticalBarEdge,
    required this.topBarFrame,
    required this.regions,
    required this.windowControlMargins,
  });

  final Size size;
  final LiquidGlassWindowSizeClass? horizontalSizeClass;
  final LiquidGlassWindowSizeClass? verticalSizeClass;
  final LiquidGlassVerticalBarEdge? verticalBarEdge;
  final Rect? topBarFrame;
  final List<LiquidGlassReservedRegion> regions;
  final EdgeInsets? windowControlMargins;

  bool matches(Size other) =>
      (size.width - other.width).abs() <= 1 &&
      (size.height - other.height).abs() <= 1;

  static _NativeWindowGeometry? fromMessage(Object? value) {
    if (value is! Map<Object?, Object?>) return null;
    final width = _finite(value['width']);
    final height = _finite(value['height']);
    if (width == null || height == null || width <= 0 || height <= 0) {
      return null;
    }
    final regions = value['reservedRegions'];
    final bar = _rect(value['topBarFrame']);
    return _NativeWindowGeometry(
      size: Size(width, height),
      horizontalSizeClass: _sizeClass(value['horizontalSizeClass']),
      verticalSizeClass: _sizeClass(value['verticalSizeClass']),
      verticalBarEdge: switch (value['verticalBarEdge']) {
        'leading' => LiquidGlassVerticalBarEdge.leading,
        'trailing' => LiquidGlassVerticalBarEdge.trailing,
        _ => null,
      },
      topBarFrame:
          bar != null &&
              !bar.isEmpty &&
              bar.left >= 0 &&
              bar.top >= 0 &&
              bar.right <= width &&
              bar.bottom <= height
          ? bar
          : null,
      regions: regions is List<Object?>
          ? regions.map(_reservedRegion).nonNulls.toList()
          : const [],
      windowControlMargins: _insets(value['windowControlMargins']),
    );
  }

  static LiquidGlassWindowSizeClass? _sizeClass(Object? value) =>
      switch (value) {
        'compact' => LiquidGlassWindowSizeClass.compact,
        'regular' => LiquidGlassWindowSizeClass.regular,
        _ => null,
      };

  static LiquidGlassReservedRegion? _reservedRegion(Object? value) {
    if (value is! Map<Object?, Object?>) return null;
    final kind = switch (value['kind']) {
      'division' => LiquidGlassReservedRegionKind.division,
      'occlusion' => LiquidGlassReservedRegionKind.occlusion,
      _ => null,
    };
    final active = value['active'];
    final bounds = _rect(value);
    if (kind == null || active is! bool || bounds == null) return null;
    return LiquidGlassReservedRegion(
      bounds: bounds,
      kind: kind,
      isActive: active,
      posture: switch (value['posture']) {
        'flat' => DisplayFeatureState.postureFlat,
        'halfOpened' => DisplayFeatureState.postureHalfOpened,
        _ => DisplayFeatureState.unknown,
      },
    );
  }

  static Rect? _rect(Object? value) {
    if (value is! Map<Object?, Object?>) return null;
    final x = _finite(value['x']);
    final y = _finite(value['y']);
    final width = _finite(value['width']);
    final height = _finite(value['height']);
    if (x == null ||
        y == null ||
        width == null ||
        height == null ||
        width < 0 ||
        height < 0 ||
        (width == 0 && height == 0)) {
      return null;
    }
    return Rect.fromLTWH(x, y, width, height);
  }

  static EdgeInsets? _insets(Object? value) {
    if (value is! Map<Object?, Object?>) return null;
    final left = _finite(value['left']);
    final top = _finite(value['top']);
    final right = _finite(value['right']);
    final bottom = _finite(value['bottom']);
    if (left == null ||
        top == null ||
        right == null ||
        bottom == null ||
        left < 0 ||
        top < 0 ||
        right < 0 ||
        bottom < 0) {
      return null;
    }
    return EdgeInsets.fromLTRB(left, top, right, bottom);
  }

  static double? _finite(Object? value) =>
      value is num && value.isFinite ? value.toDouble() : null;
}
