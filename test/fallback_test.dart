import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_adaptive_liquid_glass/flutter_adaptive_liquid_glass.dart';
import 'package:flutter_adaptive_liquid_glass/src/fallback_pressable.dart';

void main() {
  testWidgets(
    'reduced transparency keeps solid material without shadow or blur',
    (tester) async {
      await tester.pumpWidget(
        _host(
          const LiquidGlassSurface(child: Text('Readable')),
          reducedTransparency: true,
        ),
      );
      final boxes = tester
          .widgetList<DecoratedBox>(
            find.descendant(
              of: find.byType(LiquidGlassSurface),
              matching: find.byType(DecoratedBox),
            ),
          )
          .map((box) => box.decoration as BoxDecoration);
      expect(boxes.single.color!.a, 1);
      expect(boxes.single.boxShadow, isNull);
      expect(find.byType(BackdropFilter), findsNothing);
    },
  );

  testWidgets(
    'fallback segments share a compact planar track with reachable targets',
    (tester) async {
      final selections = <int>[];
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 320,
            child: LiquidGlassSegmentedControl(
              segments: const [
                LiquidGlassSegment(value: 0, label: 'System'),
                LiquidGlassSegment(value: 1, label: 'Light'),
                LiquidGlassSegment(value: 2, label: 'Dark'),
              ],
              selected: 0,
              onChanged: selections.add,
            ),
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.byType(LiquidGlassSurface), findsOneWidget);
      expect(tester.getSize(find.byType(LiquidGlassSurface)).height, 36);
      for (final pressable in find.byType(FallbackPressable).evaluate()) {
        expect(tester.getSize(find.byWidget(pressable.widget)).height, 30);
      }
      await tester.tap(find.text('Dark'));
      expect(selections, [2]);
    },
  );

  testWidgets(
    'tab density stays compact and selection has no brand-colored fill',
    (tester) async {
      for (final dark in [false, true]) {
        await tester.pumpWidget(
          _host(_tabs(const ['Hosts', 'Chats', 'Me']), dark: dark),
        );
        expect(
          tester.getSize(find.byKey(const ValueKey('glass-tab-group'))).height,
          62,
        );
        // Item backgrounds stay transparent; the shared thumb owns selection.
        final materials = tester.widgetList<Material>(
          find.descendant(
            of: find.byType(LiquidGlassTabBar),
            matching: find.byType(Material),
          ),
        );
        expect(materials.every((m) => m.color == Colors.transparent), isTrue);
        expect(tester.widget<Icon>(find.byIcon(Icons.computer)).size, 30);
        final selection =
            tester
                    .widget<DecoratedBox>(
                      find.byKey(const ValueKey('glass-tab-selection')),
                    )
                    .decoration
                as BoxDecoration;
        expect(
          selection.color,
          dark ? const Color(0xff393939) : const Color(0xffeaeaea),
        );
        expect(selection.border, isNull);
      }
    },
  );

  testWidgets('dots and counts sit at the top trailing corner in LTR and RTL', (
    tester,
  ) async {
    final selections = <int>[];
    for (final direction in TextDirection.values) {
      for (final badge in ['', '99+']) {
        await tester.pumpWidget(
          _host(
            Directionality(
              textDirection: direction,
              child: SizedBox(
                width: 220,
                child: LiquidGlassTabBar(
                  items: [
                    LiquidGlassTabItem(
                      label: 'Home',
                      icon: Icons.home,
                      badge: badge,
                    ),
                    const LiquidGlassTabItem(label: 'Chats', icon: Icons.chat),
                    const LiquidGlassTabItem(label: 'Me', icon: Icons.person),
                  ],
                  selectedIndex: 1,
                  onSelected: selections.add,
                ),
              ),
            ),
          ),
        );
        final icon = find.byIcon(Icons.home);
        final item = tester.getRect(
          find.bySemanticsLabel(badge.isEmpty ? 'Home' : 'Home, 99+'),
        );
        final glyph = tester.getRect(icon);
        final marker = tester.getRect(
          find.byWidgetPredicate(
            (w) =>
                w is Container &&
                w.decoration is ShapeDecoration &&
                (w.decoration! as ShapeDecoration).shape is StadiumBorder,
          ),
        );
        expect(marker.width, greaterThan(0));
        expect(marker.center.dy, lessThan(glyph.center.dy));
        expect(marker.contains(glyph.center), isFalse);
        expect(item.contains(marker.topLeft), isTrue);
        expect(item.contains(marker.bottomRight), isTrue);
        expect(
          marker.center.dx > glyph.center.dx,
          direction == TextDirection.ltr,
        );
        await tester.tapAt(marker.center);
        expect(selections.last, 0);
      }
    }
  });

  testWidgets(
    'four languages keep single-line captions and accessible 48 point taps',
    (tester) async {
      final selections = <int>[];
      for (final labels in [
        ['电脑', '会话', '账号'],
        ['電腦', '對話', '帳號'],
        ['Computers', 'Conversations', 'Account'],
        ['コンピューター', '会話', 'アカウント'],
      ]) {
        await tester.pumpWidget(
          _host(_tabs(labels, onSelected: selections.add), textScale: 1.8),
        );
        expect(tester.takeException(), isNull);
        for (final label in labels) {
          final text = tester.widget<Text>(find.text(label));
          expect(text.maxLines, 1);
          expect(text.overflow, TextOverflow.ellipsis);
          final target = find.bySemanticsLabel(label);
          final size = tester.getSize(target);
          expect(size.width, greaterThanOrEqualTo(48));
          expect(size.height, greaterThanOrEqualTo(48));
        }
        await tester.tap(find.text(labels[1]));
        expect(selections.last, 1);
      }
    },
  );

  testWidgets('press feedback survives NoSplash and respects reduced motion', (
    tester,
  ) async {
    var taps = 0;
    for (final reduced in [false, true]) {
      await tester.pumpWidget(
        _host(
          LiquidGlassButtonGroup(
            actions: [
              LiquidGlassAction(
                id: 'search',
                label: 'Search',
                icon: Icons.search,
                onPressed: () => taps++,
              ),
            ],
          ),
          reducedMotion: reduced,
        ),
      );
      final target = find.byKey(const ValueKey('search'));
      final restingSize = tester.getSize(target);
      final gesture = await tester.startGesture(tester.getCenter(target));
      await tester.pump(const Duration(milliseconds: 120));
      final scale = tester.widget<AnimatedScale>(find.byType(AnimatedScale));
      expect(scale.scale, reduced ? 1 : .97);
      expect(
        scale.duration,
        reduced ? Duration.zero : const Duration(milliseconds: 120),
      );
      expect(tester.getSize(target), restingSize);
      expect(restingSize, const Size(48, 48));
      final ink = tester.widget<InkWell>(find.byType(InkWell));
      expect(
        ink.overlayColor!.resolve({WidgetState.pressed})!.a,
        greaterThan(0),
      );
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale, 1);
    }
    expect(taps, 2);
  });

  testWidgets('a mouse gets the default cursor and a lighter hover highlight', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LiquidGlassButton(label: 'Enabled', onPressed: () {}),
            const LiquidGlassButton(label: 'Disabled'),
          ],
        ),
      ),
    );
    final ink = tester.widget<InkWell>(
      find.descendant(
        of: find.widgetWithText(LiquidGlassButton, 'Enabled'),
        matching: find.byType(InkWell),
      ),
    );
    // InkWell's own default: the click cursor on the web, the arrow elsewhere,
    // as on this test host.
    expect(ink.mouseCursor, isNull);
    final mouse = await tester.createGesture(
      kind: PointerDeviceKind.mouse,
      pointer: 1,
    );
    await mouse.addPointer(location: tester.getCenter(find.text('Enabled')));
    addTearDown(mouse.removePointer);
    await tester.pump();
    expect(
      tester.binding.mouseTracker.debugDeviceActiveCursor(1),
      SystemMouseCursors.basic,
    );
    await mouse.moveTo(tester.getCenter(find.text('Disabled')));
    await tester.pump();
    expect(
      tester.binding.mouseTracker.debugDeviceActiveCursor(1),
      SystemMouseCursors.basic,
    );
    final overlay = ink.overlayColor!;
    final hovered = overlay.resolve({WidgetState.hovered})!;
    expect(hovered.a, greaterThan(0));
    expect(hovered.a, lessThan(overlay.resolve({WidgetState.pressed})!.a));
    expect(overlay.resolve(<WidgetState>{}), Colors.transparent);
  });
}

Widget _tabs(List<String> labels, {ValueChanged<int>? onSelected}) => SizedBox(
  width: 320,
  child: LiquidGlassTabBar(
    items: [
      LiquidGlassTabItem(label: labels[0], icon: Icons.computer),
      LiquidGlassTabItem(label: labels[1], icon: Icons.chat),
      LiquidGlassTabItem(label: labels[2], icon: Icons.person),
    ],
    selectedIndex: 0,
    onSelected: onSelected ?? (_) {},
  ),
);

Widget _host(
  Widget child, {
  bool dark = false,
  double textScale = 1,
  bool reducedTransparency = false,
  bool reducedMotion = false,
}) {
  final colors = (dark ? const ColorScheme.dark() : const ColorScheme.light())
      .copyWith(
        primary: Colors.blue,
        surface: dark ? Colors.black : Colors.white,
        onSurface: dark ? Colors.white : Colors.black,
      );
  return MaterialApp(
    themeAnimationDuration: Duration.zero,
    theme: ThemeData(
      colorScheme: colors,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
    ),
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: LiquidGlassTheme(
        data: LiquidGlassThemeData(
          mode: LiquidGlassMode.fallback,
          reduceMotion: reducedMotion,
          reduceTransparency: reducedTransparency,
        ),
        child: Scaffold(body: Center(child: child)),
      ),
    ),
  );
}
