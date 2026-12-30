import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_adaptive_liquid_glass/flutter_adaptive_liquid_glass.dart';
import 'package:flutter_test/flutter_test.dart';

const _channelName = 'flutter_adaptive_liquid_glass/window-geometry';
const _channel = MethodChannel(_channelName);
const _codec = StandardMethodCodec();

const _size = Size(951, 669);
const _foldBounds = Rect.fromLTWH(470, 0, 10, 669);
const _coverBounds = Rect.fromLTWH(870, 0, 81, 40);
final _ios = TargetPlatformVariant.only(TargetPlatform.iOS);

void main() {
  testWidgets(
    'later scopes receive the current pose and release the shared subscription',
    (tester) async {
      final calls = _mockIos(tester);
      LiquidGlassWindowGeometry? second;
      Widget pair(bool showSecond) => Column(
        children: [
          _scope(_size, (_) {}),
          if (showSecond)
            _scope(
              _size,
              (context) => second = LiquidGlassWindowGeometry.of(context),
            ),
        ],
      );
      await tester.pumpWidget(pair(false));
      await _emit(tester, {..._snapshot(_size), 'verticalBarEdge': 'trailing'});
      await tester.pumpWidget(pair(true));
      expect(second?.verticalBarEdge, LiquidGlassVerticalBarEdge.trailing);
      expect(calls, ['listen']);
      await tester.pumpWidget(pair(false));
      expect(calls, ['listen']);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(calls, ['listen', 'cancel']);
      await tester.pumpWidget(pair(true));
      expect(second?.verticalBarEdge, isNull);
      expect(calls, ['listen', 'cancel', 'listen']);
    },
    variant: _ios,
  );

  testWidgets(
    'hinge angle input is lazy, shared, and independent of geometry rebuilds',
    (tester) async {
      const hinge = MethodChannel('flutter_adaptive_liquid_glass/hinge');
      _mockIos(tester);
      final calls = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(hinge, (call) async {
        calls.add(call.method);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(hinge, null));
      var builds = 0, changes = 0;
      await tester.pumpWidget(
        _scope(_size, (context) {
          LiquidGlassWindowGeometry.of(context);
          builds++;
        }),
      );
      expect(calls, isEmpty);
      final stream = LiquidGlassHinge.listenable;
      void listener() => changes++;
      void second() {}
      stream.addListener(listener);
      stream.addListener(second);
      await tester.pump();
      expect(calls, ['listen']);
      Future<void> reading(Object? payload) async {
        await messenger.handlePlatformMessage(
          hinge.name,
          _codec.encodeSuccessEnvelope(payload),
          (_) {},
        );
        await tester.pump();
      }

      try {
        await reading({'angle': 1.1, 'status': 'partiallyOpen'});
        expect(
          stream.value,
          const LiquidGlassHingeState(
            angleRadians: 1.1,
            status: LiquidGlassHingeStatus.partiallyOpen,
          ),
        );
        await reading({'angle': 1.1, 'status': 'partiallyOpen'});
        expect(changes, 1);
        await reading({'angle': 1.2, 'status': 'partiallyOpen'});
        expect(changes, 2);
        expect(builds, 1);
        await reading({'angle': double.nan, 'status': 'closed'});
        expect(stream.value?.angleRadians, isNull);
        await reading(null);
        expect(stream.value, isNull);
      } finally {
        stream.removeListener(second);
        expect(calls, ['listen']);
        stream.removeListener(listener);
      }
      await tester.pump();
      expect(calls, ['listen', 'cancel']);
      expect(stream.value, isNull);
    },
    variant: _ios,
  );

  testWidgets(
    'only spanning, active divisions separate panes, including zero-width folds',
    (tester) async {
      _mockIos(tester);
      late LiquidGlassWindowGeometry geometry;
      await tester.pumpWidget(
        _scope(_size, (context) {
          geometry = LiquidGlassWindowGeometry.of(context);
        }),
      );
      const side = Rect.fromLTWH(0, 0, 36, 669);
      const gap = Rect.fromLTWH(455.5, 0, 40, 669);
      await _emit(tester, {
        ..._snapshot(_size),
        'reservedRegions': [
          _region(gap, 'division', active: true, posture: 'halfOpened'),
          _region(side, 'occlusion', active: true),
          _region(_coverBounds, 'occlusion', active: true),
        ],
      });
      expect(geometry.activeOcclusions, hasLength(2));
      expect(geometry.occlusionSafeInsets(), const EdgeInsets.only(left: 36));
      expect(
        geometry.occlusionSafeInsets(const Rect.fromLTWH(0, 0, 951, 64)).right,
        81,
      );
      expect(geometry.hasVerticalDivision, isTrue);
      expect(geometry.subScreens, const [
        Rect.fromLTRB(0, 0, 455.5, 669),
        Rect.fromLTRB(495.5, 0, 951, 669),
      ]);
      expect(
        geometry.subScreenFor(textDirection: TextDirection.rtl),
        geometry.subScreens.last,
      );
      expect(
        geometry.subScreenFor(anchorPoint: const Offset(458, 80)),
        geometry.subScreens.first,
      );
      await _emit(tester, {
        ..._snapshot(_size),
        'reservedRegions': [
          _region(gap, 'division', active: false, posture: 'flat'),
          _region(
            const Rect.fromLTWH(405, 0, 0, 669),
            'division',
            active: true,
          ),
        ],
      });
      expect(
        geometry.inactiveDivision?.posture,
        DisplayFeatureState.postureFlat,
      );
      expect(geometry.subScreens.first.width, 405);
      await _emit(tester, {
        ..._snapshot(_size),
        'reservedRegions': [
          _region(gap, 'division', active: false, posture: 'flat'),
        ],
      });
      expect(geometry.activeDivision, isNull);
      expect(geometry.subScreens, [Offset.zero & _size]);
    },
    variant: _ios,
  );

  testWidgets('reads Flutter fold and cutout data with no UIKit traits', (
    tester,
  ) async {
    const features = [
      DisplayFeature(
        bounds: Rect.fromLTWH(450, 0, 0, 669),
        type: DisplayFeatureType.fold,
        state: DisplayFeatureState.postureHalfOpened,
      ),
      DisplayFeature(
        bounds: _coverBounds,
        type: DisplayFeatureType.cutout,
        state: DisplayFeatureState.unknown,
      ),
    ];
    const safeArea = EdgeInsets.only(top: 24, right: 20);
    late LiquidGlassWindowGeometry geometry;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: _size,
          devicePixelRatio: 3,
          viewPadding: safeArea,
          displayFeatures: features,
        ),
        child: Builder(
          builder: (context) {
            geometry = LiquidGlassWindowGeometry.of(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(geometry.size, _size);
    expect(geometry.safeArea, safeArea);
    expect(geometry.displayFeatures, features);
    expect(geometry.horizontalSizeClass, isNull);
    expect(geometry.verticalSizeClass, isNull);
    expect(geometry.verticalBarEdge, isNull);
    expect(geometry.topBarFrame, isNull);
    expect(geometry.windowControlMargins, isNull);
    expect(geometry.reservedRegions, [
      LiquidGlassReservedRegion(
        bounds: features.first.bounds,
        kind: LiquidGlassReservedRegionKind.division,
        isActive: true,
        posture: DisplayFeatureState.postureHalfOpened,
      ),
      const LiquidGlassReservedRegion(
        bounds: _coverBounds,
        kind: LiquidGlassReservedRegionKind.occlusion,
        isActive: true,
      ),
    ]);
  });

  testWidgets(
    'supplies native traits, margins, and active folds to MediaQuery',
    (tester) async {
      final calls = _mockIos(tester);
      late LiquidGlassWindowGeometry geometry;
      late List<DisplayFeature> contextFeatures;
      await tester.pumpWidget(
        _scope(_size, (context) {
          geometry = LiquidGlassWindowGeometry.of(context);
          contextFeatures = MediaQuery.displayFeaturesOf(context);
        }),
      );
      expect(geometry.verticalBarEdge, isNull);
      expect(calls, ['listen']);
      final descendant = tester.element(find.byType(Builder));
      await _emit(tester, {
        ..._snapshot(_size),
        'horizontalSizeClass': 'regular',
        'verticalSizeClass': 'compact',
        'verticalBarEdge': 'trailing',
        'windowControlMargins': {
          'left': 52,
          'top': 42,
          'right': 16,
          'bottom': 20,
        },
        'reservedRegions': [
          _region(_foldBounds, 'division', active: true, posture: 'halfOpened'),
          _region(_coverBounds, 'occlusion', active: true),
        ],
      });
      expect(geometry.horizontalSizeClass, LiquidGlassWindowSizeClass.regular);
      expect(geometry.verticalSizeClass, LiquidGlassWindowSizeClass.compact);
      expect(geometry.verticalBarEdge, LiquidGlassVerticalBarEdge.trailing);
      expect(
        geometry.windowControlMargins,
        const EdgeInsets.fromLTRB(52, 42, 16, 20),
      );
      expect(geometry.reservedRegions.map((region) => region.bounds), [
        _foldBounds,
        _coverBounds,
      ]);
      expect(contextFeatures, [
        const DisplayFeature(
          bounds: _foldBounds,
          type: DisplayFeatureType.fold,
          state: DisplayFeatureState.postureHalfOpened,
        ),
      ]);
      expect(geometry.displayFeatures, contextFeatures);
      expect(tester.element(find.byType(Builder)), same(descendant));

      await _emit(tester, {
        ..._snapshot(_size),
        'reservedRegions': [
          _region(_foldBounds, 'division', active: false, posture: 'flat'),
          {'kind': 'division', 'active': true, 'width': -1},
        ],
      });
      expect(contextFeatures, isEmpty);
      expect(tester.element(find.byType(Builder)), same(descendant));
      expect(geometry.reservedRegions, [
        const LiquidGlassReservedRegion(
          bounds: _foldBounds,
          kind: LiquidGlassReservedRegionKind.division,
          isActive: false,
          posture: DisplayFeatureState.postureFlat,
        ),
      ]);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(calls, ['listen', 'cancel']);
    },
    variant: _ios,
  );

  testWidgets('ignores snapshots measured before a window resize', (
    tester,
  ) async {
    _mockIos(tester);
    const compact = Size(466, 678);
    late LiquidGlassWindowGeometry geometry;
    void capture(BuildContext context) {
      geometry = LiquidGlassWindowGeometry.of(context);
    }

    await tester.pumpWidget(_scope(_size, capture));
    await _emit(tester, {
      ..._snapshot(_size),
      'verticalBarEdge': 'trailing',
      'topBarFrame': {'x': 16, 'y': 24, 'width': 851, 'height': 48},
      'reservedRegions': [_region(_foldBounds, 'division', active: true)],
    });
    expect(geometry.displayFeatures, hasLength(1));
    expect(geometry.topBarFrame, const Rect.fromLTWH(16, 24, 851, 48));

    await tester.pumpWidget(_scope(compact, capture));
    expect(geometry.size, compact);
    expect(geometry.displayFeatures, isEmpty);
    expect(geometry.verticalBarEdge, isNull);
    expect(geometry.topBarFrame, isNull);
    await _emit(tester, {
      ..._snapshot(compact),
      'horizontalSizeClass': 'compact',
      'verticalBarEdge': 'leading',
      'topBarFrame': {'x': 16, 'y': 24, 'width': 851, 'height': 48},
    });
    expect(geometry.displayFeatures, isEmpty);
    expect(geometry.horizontalSizeClass, LiquidGlassWindowSizeClass.compact);
    expect(geometry.verticalBarEdge, LiquidGlassVerticalBarEdge.leading);
    expect(geometry.topBarFrame, isNull);
  }, variant: _ios);

  testWidgets(
    'keeps a Flutter hinge when native geometry describes the same edge',
    (tester) async {
      _mockIos(tester);
      const hinge = DisplayFeature(
        bounds: _foldBounds,
        type: DisplayFeatureType.hinge,
        state: DisplayFeatureState.postureHalfOpened,
      );
      late LiquidGlassWindowGeometry geometry;
      await tester.pumpWidget(
        _scope(
          _size,
          (context) => geometry = LiquidGlassWindowGeometry.of(context),
          features: [hinge],
        ),
      );
      await _emit(tester, {
        ..._snapshot(_size),
        'reservedRegions': [_region(_foldBounds, 'division', active: true)],
      });
      expect(geometry.displayFeatures, [hinge]);
      expect(geometry.reservedRegions, hasLength(1));
    },
    variant: _ios,
  );
}

List<String> _mockIos(WidgetTester tester) {
  final calls = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (
    call,
  ) async {
    calls.add(call.method);
    return null;
  });
  addTearDown(() {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      _channel,
      null,
    );
  });
  return calls;
}

Widget _scope(
  Size size,
  void Function(BuildContext) capture, {
  List<DisplayFeature> features = const [],
}) => MediaQuery(
  data: MediaQueryData(size: size, displayFeatures: features),
  child: LiquidGlassWindowGeometryScope(
    child: Builder(
      builder: (context) {
        capture(context);
        return const SizedBox();
      },
    ),
  ),
);

Future<void> _emit(WidgetTester tester, Map<String, Object?> message) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    _channelName,
    _codec.encodeSuccessEnvelope(message),
    (_) {},
  );
  await tester.pump();
}

Map<String, Object?> _snapshot(Size size) => {
  'width': size.width,
  'height': size.height,
};

Map<String, Object?> _region(
  Rect bounds,
  String kind, {
  required bool active,
  String? posture,
}) => {
  'kind': kind,
  'x': bounds.left,
  'y': bounds.top,
  'width': bounds.width,
  'height': bounds.height,
  'active': active,
  'posture': ?posture,
};
