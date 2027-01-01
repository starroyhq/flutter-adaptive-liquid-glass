import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/material.dart';
import 'package:flutter_adaptive_liquid_glass/flutter_adaptive_liquid_glass.dart';
import 'package:flutter_test/flutter_test.dart';

const _window = Size(951, 669);
const _division = Rect.fromLTWH(455.5, 0, 40, 669);
const _anchor = ValueKey('anchor');

Widget _host({
  required Widget child,
  Rect? division = _division,
  TextDirection direction = TextDirection.ltr,
  EdgeInsets keyboard = EdgeInsets.zero,
  List<DisplayFeature> features = const [],
}) => MaterialApp(
  builder: (context, navigator) => Directionality(
    textDirection: direction,
    child: MediaQuery(
      data: MediaQuery.of(context).copyWith(
        viewInsets: keyboard,
        displayFeatures: [
          ...features,
          if (division != null)
            DisplayFeature(
              bounds: division,
              type: DisplayFeatureType.fold,
              state: DisplayFeatureState.postureHalfOpened,
            ),
        ],
      ),
      child: LiquidGlassWindowGeometryScope(child: navigator!),
    ),
  ),
  home: child,
);

void main() {
  void size(WidgetTester tester, [Size window = _window]) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = window;
    addTearDown(tester.view.reset);
  }

  testWidgets(
    'the adaptive scaffold keeps its body and overlay while the keyboard hides horizontal tabs',
    (tester) async {
      size(tester, const Size(390, 844));
      Widget app(double inset) => _host(
        division: null,
        keyboard: EdgeInsets.only(bottom: inset),
        child: LiquidGlassAdaptiveTabScaffold(
          extendBody: false,
          tabBar: LiquidGlassTabBar(
            items: const [
              LiquidGlassTabItem(label: 'One', icon: Icons.home),
              LiquidGlassTabItem(label: 'Two', icon: Icons.person),
            ],
            selectedIndex: 0,
            onSelected: (_) {},
          ),
          floatingOverlay: const Positioned(
            right: 8,
            bottom: 8,
            child: SizedBox.square(key: _anchor, dimension: 30),
          ),
          body: const Center(child: TextField()),
        ),
      );
      await tester.pumpWidget(app(0));
      final editor = tester.state(find.byType(EditableText));
      expect(find.byType(LiquidGlassTabBar), findsOneWidget);
      await tester.pumpWidget(app(300));
      await tester.pumpAndSettle();
      expect(find.byType(LiquidGlassTabBar), findsNothing);
      expect(tester.getRect(find.byKey(_anchor)).bottom, lessThan(544));
      await tester.pumpWidget(app(0));
      await tester.pumpAndSettle();
      expect(find.byType(LiquidGlassTabBar), findsOneWidget);
      expect(tester.state(find.byType(EditableText)), same(editor));
    },
  );

  for (final direction in TextDirection.values) {
    testWidgets(
      'heading stays in the leading pane and actions stay reachable ($direction)',
      (tester) async {
        size(tester);
        final events = <String>[];
        await tester.pumpWidget(
          _host(
            direction: direction,
            child: Scaffold(
              appBar: LiquidGlassNavigationBar(
                title: 'A long heading for the first pane',
                leading: [
                  LiquidGlassAction(
                    id: 'back',
                    label: 'Back',
                    icon: Icons.arrow_back,
                    onPressed: () => events.add('back'),
                  ),
                ],
                actions: [
                  LiquidGlassAction(
                    id: 'add',
                    label: 'Add',
                    icon: Icons.add,
                    onPressed: () => events.add('add'),
                  ),
                ],
              ),
            ),
          ),
        );
        final title = tester.getRect(
          find.text('A long heading for the first pane'),
        );
        final action = tester.getRect(find.byIcon(Icons.add));
        if (direction == TextDirection.ltr) {
          expect(title.right, lessThanOrEqualTo(_division.left));
          expect(action.left, greaterThanOrEqualTo(_division.right));
        } else {
          expect(title.left, greaterThanOrEqualTo(_division.right));
          expect(action.right, lessThanOrEqualTo(_division.left));
        }
        await tester.tap(find.byIcon(Icons.arrow_back));
        await tester.tap(find.byIcon(Icons.add));
        expect(events, ['back', 'add']);
      },
    );
  }

  testWidgets(
    'a corner obstruction only reserves space in the intersecting header',
    (tester) async {
      size(tester, const Size(466, 678));
      await tester.pumpWidget(
        _host(
          division: null,
          features: const [
            DisplayFeature(
              bounds: Rect.fromLTWH(406, 0, 60, 52),
              type: DisplayFeatureType.cutout,
              state: DisplayFeatureState.unknown,
            ),
          ],
          child: Scaffold(
            appBar: LiquidGlassNavigationBar(
              title: 'Notes',
              actions: [
                LiquidGlassAction(
                  id: 'add',
                  label: 'Add',
                  icon: Icons.add,
                  onPressed: () {},
                ),
              ],
            ),
            body: const SizedBox.expand(key: _anchor),
          ),
        ),
      );
      expect(
        tester.getRect(find.byIcon(Icons.add)).right,
        lessThanOrEqualTo(406),
      );
      expect(tester.getSize(find.byKey(_anchor)).width, 466);
    },
  );

  testWidgets(
    'a live popover follows its own anchor across the hinge and unfolding',
    (tester) async {
      size(tester);
      Widget page(double x, {Rect? division = _division}) => _host(
        division: division,
        child: Scaffold(
          body: Stack(
            children: [
              Positioned(
                left: x,
                top: 80,
                child: const SizedBox.square(key: _anchor, dimension: 44),
              ),
            ],
          ),
        ),
      );
      await tester.pumpWidget(page(400));
      final context = tester.element(find.byType(Scaffold));
      showLiquidGlassPopover<void>(
        context: context,
        anchorContext: tester.element(find.byKey(_anchor)),
        builder: (_) => const SizedBox(height: 100, child: TextField()),
      );
      await tester.pumpAndSettle();
      final surface = find.byKey(
        const ValueKey('liquid-glass-popover-surface'),
      );
      expect(
        tester.getRect(surface).right,
        lessThanOrEqualTo(_division.left - 12),
      );
      await tester.enterText(find.byType(TextField), 'Keep this draft');
      final editor = tester.state(find.byType(EditableText));
      await tester.pumpWidget(page(520));
      await tester.pumpAndSettle();
      expect(tester.getRect(surface).left, closeTo(520, .1));
      await tester.pumpWidget(page(400, division: null));
      await tester.pumpAndSettle();
      expect(tester.getRect(surface).left, closeTo(400, .1));
      expect(tester.state(find.byType(EditableText)), same(editor));
      expect(find.text('Keep this draft'), findsOneWidget);
    },
  );

  testWidgets(
    'alerts and sheets honor window anchors; the barrier spans both panes',
    (tester) async {
      size(tester);
      await tester.pumpWidget(
        _host(child: const Scaffold(body: SizedBox.expand())),
      );
      final context = tester.element(find.byType(Scaffold));
      final result = showLiquidGlassAlert<String>(
        context: context,
        anchorPoint: const Offset(700, 80),
        barrierDismissible: true,
        actions: const [LiquidGlassAlertAction(label: 'Save', value: 'save')],
      );
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byType(ClipRSuperellipse)).left,
        greaterThanOrEqualTo(_division.right),
      );
      await tester.tapAt(const Offset(50, 170));
      await tester.pumpAndSettle();
      expect(await result, isNull);
      showLiquidGlassSheet<void>(
        context: context,
        anchorPoint: const Offset(150, 80),
        builder: (_) => const Text('Left pane'),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byType(LiquidGlassSurface)).right,
        lessThanOrEqualTo(_division.left),
      );
    },
  );

  testWidgets(
    'a sheet uses the lower pane and correctly offsets the keyboard',
    (tester) async {
      size(tester, const Size(669, 951));
      await tester.pumpWidget(
        _host(
          division: const Rect.fromLTWH(0, 455.5, 669, 40),
          keyboard: const EdgeInsets.only(bottom: 160),
          child: const Scaffold(body: SizedBox.expand()),
        ),
      );
      final context = tester.element(find.byType(Scaffold));
      showLiquidGlassSheet<void>(
        context: context,
        fitContent: true,
        builder: (_) => const SizedBox(height: 150, width: double.infinity),
      );
      await tester.pumpAndSettle();
      final rect = tester.getRect(find.byType(LiquidGlassSurface));
      expect(rect.top, greaterThanOrEqualTo(495.5));
      expect(rect.bottom, lessThanOrEqualTo(951 - 160));
    },
  );

  testWidgets(
    'an offset nested Navigator is constrained in its own coordinates',
    (tester) async {
      size(tester);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        _host(
          child: Stack(
            children: [
              Positioned(
                left: 500,
                right: 10,
                top: 25,
                bottom: 20,
                child: Navigator(
                  key: navigator,
                  onGenerateRoute: (_) => MaterialPageRoute<void>(
                    builder: (_) => const Scaffold(
                      body: Center(
                        child: SizedBox.square(key: _anchor, dimension: 36),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      final context = tester.element(find.byKey(_anchor));
      showLiquidGlassPopover<void>(
        context: context,
        anchorContext: context,
        useRootNavigator: false,
        builder: (_) => const SizedBox(height: 150),
      );
      await tester.pumpAndSettle();
      final rect = tester.getRect(find.byType(LiquidGlassSurface));
      expect(navigator.currentState!.canPop(), isTrue);
      expect(rect.left, greaterThanOrEqualTo(512));
      expect(rect.right, lessThanOrEqualTo(929));
      expect(rect.width, 320);
    },
  );
}
