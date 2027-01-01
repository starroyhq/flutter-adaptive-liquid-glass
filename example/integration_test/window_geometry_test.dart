import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_adaptive_liquid_glass/flutter_adaptive_liquid_glass.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const expectDuoOuterScreen = bool.fromEnvironment('GLASS_EXPECT_DUO_OUTER');

  testWidgets(
    'subscribed Flutter view receives native UIKit geometry',
    (tester) async {
      LiquidGlassWindowGeometry? observed;
      Size? mediaSize;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFF000000),
          builder: (context, _) => LiquidGlassWindowGeometryScope(
            child: Builder(
              builder: (context) {
                observed = LiquidGlassWindowGeometry.of(context);
                mediaSize = MediaQuery.sizeOf(context);
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      );
      for (var attempt = 0; attempt < 80; attempt++) {
        if (observed?.horizontalSizeClass != null &&
            observed?.verticalSizeClass != null &&
            (!expectDuoOuterScreen ||
                observed?.verticalBarEdge != null &&
                    observed?.topBarFrame != null)) {
          break;
        }
        await tester.pump(const Duration(milliseconds: 100));
      }

      final geometry = observed!;
      expect(geometry.horizontalSizeClass, isNotNull);
      expect(geometry.verticalSizeClass, isNotNull);
      expect(geometry.size, mediaSize);
      expect(geometry.size.isEmpty, isFalse);
      if (expectDuoOuterScreen) {
        expect(
          geometry.horizontalSizeClass,
          LiquidGlassWindowSizeClass.compact,
        );
        expect(geometry.verticalBarEdge, isNotNull);
        final guide = geometry.topBarFrame!;
        expect(guide.height, 48);
        expect(guide.left, greaterThanOrEqualTo(geometry.safeArea.left));
        expect(
          guide.right,
          lessThanOrEqualTo(geometry.size.width - geometry.safeArea.right),
        );
        for (final obstruction in geometry.activeOcclusions) {
          expect(guide.overlaps(obstruction.bounds), isFalse);
        }
      }
      debugPrint(
        'UIKit geometry: ${geometry.size.width}×${geometry.size.height}, '
        '${geometry.horizontalSizeClass?.name}/'
        '${geometry.verticalSizeClass?.name}, '
        'vertical edge ${geometry.verticalBarEdge?.name}, '
        'top bar ${geometry.topBarFrame}, '
        'reserved regions ${geometry.reservedRegions.length}',
      );
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
    skip: defaultTargetPlatform != TargetPlatform.iOS,
  );

  testWidgets(
    'a plain Scaffold gives the cover tab controller the system side inset',
    (tester) async {
      const body = ValueKey('safe-content');
      // No app-wide geometry scope: the tab slot subscribes on its own.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: const LiquidGlassNavigationBar(title: 'Collection'),
            body: const SafeArea(child: SizedBox.expand(key: body)),
            bottomNavigationBar: LiquidGlassTabBar(
              selectedIndex: 0,
              onSelected: (_) {},
              items: const [
                LiquidGlassTabItem(
                  label: 'Home',
                  icon: Icons.home,
                  sfSymbol: 'house',
                ),
                LiquidGlassTabItem(
                  label: 'Saved',
                  icon: Icons.bookmark,
                  sfSymbol: 'bookmark',
                ),
              ],
            ),
          ),
        ),
      );
      final window = tester.getRect(find.byType(Scaffold));
      final nativeBar = find.byType(UiKitView);
      for (var attempt = 0; attempt < 80; attempt++) {
        await tester.pump(const Duration(milliseconds: 100));
        if (nativeBar.evaluate().length == 1 &&
            tester.getSize(nativeBar).height == window.height) {
          break;
        }
      }
      expect(nativeBar, findsOneWidget);
      final headingGeometry = LiquidGlassWindowGeometry.of(
        tester.element(find.text('Collection')),
      );
      expect(headingGeometry.verticalBarEdge, isNotNull);
      final heading = tester.getRect(find.text('Collection'));
      expect(
        heading.center.dy,
        closeTo(headingGeometry.topBarFrame!.center.dy, 0.5),
      );
      final bar = tester.getRect(nativeBar);
      final content = tester.getRect(find.byKey(body));
      expect(heading.overlaps(bar), isFalse);
      expect(heading.bottom, lessThanOrEqualTo(content.top));
      final padding = MediaQuery.viewPaddingOf(
        tester.element(find.byType(Scaffold)),
      );
      expect(bar.height, window.height);
      expect(bar.width, greaterThan(0));
      if (bar.left == window.left) {
        expect(bar.width, padding.left);
        expect(content.left, bar.right);
      } else {
        expect(bar.right, window.right);
        expect(bar.width, padding.right);
        expect(content.right, bar.left);
      }
      expect(content.bottom, window.bottom - padding.bottom);
      final pending = showLiquidGlassAlert<void>(
        context: tester.element(find.byKey(body)),
        // Keep the title in the Flutter tree to inspect the popup geometry.
        title: const Text('Saved notes', key: ValueKey('geometry-title')),
        actions: const [LiquidGlassAlertAction(label: 'OK', value: null)],
      );
      await tester.pumpAndSettle();
      final title = tester.element(find.text('Saved notes'));
      expect(
        LiquidGlassWindowGeometry.of(title).verticalBarEdge,
        headingGeometry.verticalBarEdge,
      );
      Navigator.of(title).pop();
      await tester.pumpAndSettle();
      await pending;
      expect(tester.getRect(nativeBar), bar);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(nativeBar, findsNothing);
      expect(tester.takeException(), isNull);
    },
    skip: !expectDuoOuterScreen || defaultTargetPlatform != TargetPlatform.iOS,
  );
}
