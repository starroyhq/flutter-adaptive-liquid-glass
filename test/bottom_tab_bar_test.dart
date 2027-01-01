import 'dart:async';
import 'dart:convert';
import 'dart:ui' show SemanticsAction, SemanticsRole, Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_adaptive_liquid_glass/flutter_adaptive_liquid_glass.dart';
import 'package:flutter_adaptive_liquid_glass/src/fallback_selection_track.dart';
import 'package:flutter_test/flutter_test.dart';

const _symbols = MethodChannel('flutter_adaptive_liquid_glass/tab-symbol');
const _size = Size(402, 874);
const _items = [
  LiquidGlassTabItem(
    label: 'A',
    icon: Icons.book_outlined,
    selectedIcon: Icons.book,
  ),
  LiquidGlassTabItem(label: 'B', icon: Icons.settings),
  LiquidGlassTabItem(label: 'C', icon: Icons.photo),
  LiquidGlassTabItem(label: 'D', icon: Icons.person),
  LiquidGlassTabItem(label: 'E', icon: Icons.star),
];
final _group = find.byKey(const ValueKey('glass-tab-group'));
final _lens = find.byKey(const ValueKey('glass-tab-selection'));
final _preview = find.byKey(const ValueKey('glass-tab-preview'));
final _action = find.byKey(const ValueKey('glass-tab-action'));
final _ios = TargetPlatformVariant.only(TargetPlatform.iOS);
final _android = TargetPlatformVariant.only(TargetPlatform.android);

Rect _target(WidgetTester tester, String name) =>
    tester.getRect(find.bySemanticsLabel(name));

void _screen(WidgetTester tester, [Size size = _size]) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _host({
  int count = 2,
  int selected = 0,
  bool search = true,
  bool labels = true,
  bool disabled = false,
  bool rtl = false,
  bool contrast = false,
  bool bold = false,
  double textScale = 1,
  EdgeInsets insets = EdgeInsets.zero,
  LiquidGlassMaterialCapabilities? caps,
  LiquidGlassThemeData theme = const LiquidGlassThemeData(),
  List<LiquidGlassTabItem>? items,
  ValueChanged<int>? select,
  VoidCallback? find,
  Widget? body,
  String searchId = 'search',
}) => MaterialApp(
  builder: (context, child) {
    Widget page = Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(
          padding: insets,
          textScaler: TextScaler.linear(textScale),
          highContrast: contrast,
          boldText: bold,
        ),
        child: LiquidGlassTheme(data: theme, child: child!),
      ),
    );
    if (caps != null) {
      page = LiquidGlassMaterialCapabilitiesScope(
        capabilities: caps,
        child: page,
      );
    }
    return page;
  },
  home: Scaffold(
    extendBody: true,
    body: body,
    bottomNavigationBar: LiquidGlassTabBar(
      items: items ?? _items.take(count).toList(),
      showLabels: labels,
      selectedIndex: selected,
      onSelected: select ?? (_) {},
      trailingAction: search
          ? LiquidGlassAction(
              id: searchId,
              label: 'Search',
              onPressed: disabled ? null : find ?? () {},
            )
          : null,
    ),
  ),
);

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  tearDown(() {
    messenger.setMockMethodCallHandler(_symbols, null);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  for (final size in [const Size(375, 667), _size, const Size(440, 956)]) {
    testWidgets('two destinations stay compact at ${size.width}pt', (t) async {
      _screen(t, size);
      final bottom = size.height - 83;
      for (final rtl in [false, true]) {
        await t.pumpWidget(
          _host(
            rtl: rtl,
            insets: EdgeInsets.only(bottom: size.width == 375 ? 0 : 34),
          ),
        );
        await t.pumpAndSettle();
        expect(
          t.getRect(_group),
          Rect.fromLTWH(rtl ? size.width - 209 : 21, bottom, 188, 62),
        );
        expect(
          _target(t, 'A'),
          Rect.fromLTWH(rtl ? size.width - 119 : 25, bottom + 4, 94, 54),
        );
        expect(
          _target(t, 'B'),
          Rect.fromLTWH(rtl ? size.width - 205 : 111, bottom + 4, 94, 54),
        );
        expect(
          _target(t, 'Search'),
          Rect.fromLTWH(rtl ? 21 : size.width - 83, bottom, 62, 62),
        );
        expect(t.getRect(_lens), _target(t, 'A'));
        expect(find.byType(FallbackSelectionTrack), findsNothing);
        await t.pumpWidget(_host(rtl: rtl, search: false));
        await t.pumpAndSettle();
        expect(t.getRect(_group).center.dx, size.width / 2);
        expect(t.getSize(_group).width, 188);
        expect(_action, findsNothing);
      }
    }, variant: _ios);
  }

  testWidgets('stacked widths and overlaps match iPhone frames', (t) async {
    _screen(t);
    for (final (n, search, width, cell, lastX) in [
      (3, false, 274.0, 94.0, 240.0),
      (3, true, 290.0, 302 / 3, 206 + 1 / 3),
      (4, false, 360.0, 98.0, 279.0),
      (4, true, 290.0, 76.0, 231.0),
      (5, false, 360.0, 77.0, 300.0),
    ]) {
      await t.pumpWidget(_host(count: n, search: search));
      await t.pumpAndSettle();
      expect(t.getRect(_group).width, width);
      final last = _target(t, _items[n - 1].label);
      expect(last.width, closeTo(cell, .01));
      expect(last.left, closeTo(lastX, .01));
      expect(t.getRect(_lens).width, closeTo(cell, .01));
    }
  });

  testWidgets('five visual icons retain all names and the original indices', (
    t,
  ) async {
    _screen(t, const Size(420, 912));
    final choices = <int>[];
    const names = ['Home', 'Search', 'Explore', 'Notifications', 'Messages'];
    const icons = [
      Icons.home,
      Icons.search,
      Icons.explore,
      Icons.notifications_none,
      Icons.chat_bubble_outline,
    ];
    Widget bar(int index, {bool labels = false}) => _host(
      items: [
        for (final (i, label) in names.indexed)
          LiquidGlassTabItem(
            label: label,
            icon: icons[i],
            selectedIcon: i == 3 ? Icons.notifications : null,
          ),
      ],
      labels: labels,
      search: false,
      selected: index,
      select: choices.add,
    );
    await t.pumpWidget(bar(3));
    expect(_action, findsNothing);
    expect(t.getRect(_group), const Rect.fromLTWH(21, 829, 378, 62));
    for (final (i, label) in names.indexed) {
      expect(find.text(label), findsNothing);
      final target = _target(t, label);
      expect(target.width, closeTo(80.6, .01));
      expect(target.center.dx, closeTo(65.3 + i * 72.35, .01));
      expect(target.center.dy, 860);
      expect(
        t.getCenter(find.byIcon(i == 3 ? Icons.notifications : icons[i])),
        target.center,
      );
      final node = t.getSemantics(find.bySemanticsLabel(label));
      expect(node.role, SemanticsRole.tab);
      expect(
        node.getSemanticsData().flagsCollection.isSelected,
        i == 3 ? Tristate.isTrue : Tristate.isFalse,
      );
    }
    for (final i in [2, 3, 2, 1]) {
      await t.tapAt(_target(t, names[i]).center);
      await t.pumpWidget(bar(i));
      await t.pumpAndSettle();
      expect(t.getRect(_lens), rectMoreOrLessEquals(_target(t, names[i])));
    }
    expect(choices, [2, 3, 2, 1]);
    await t.pumpWidget(bar(1, labels: true));
    expect(find.text('Notifications'), findsOneWidget);
    await t.pumpWidget(bar(1));
    expect(find.text('Notifications'), findsNothing);
    expect(choices, hasLength(4));
  });

  testWidgets('an invisible title never widens a tab or reserves a text row', (
    t,
  ) async {
    _screen(t);
    const name = 'Search across all of your favourite destinations';
    const items = [
      LiquidGlassTabItem(label: name, icon: Icons.folder, badge: '8'),
      LiquidGlassTabItem(label: 'B', icon: Icons.settings),
    ];
    for (final rtl in [false, true]) {
      await t.pumpWidget(
        _host(labels: false, rtl: rtl, items: items, textScale: 2),
      );
      await t.pumpAndSettle();
      expect(t.getSize(_group).width, 188);
      expect(_target(t, '$name, 8').width, 94);
      expect(find.text('8'), findsOneWidget);
      expect(find.text(name), findsNothing);
      expect(
        t.getCenter(find.byIcon(Icons.folder)),
        _target(t, '$name, 8').center,
      );
    }
    t.view.physicalSize = const Size(874, 402);
    for (final rtl in [false, true]) {
      await t.pumpWidget(_host(labels: false, rtl: rtl, items: items));
      await t.pumpAndSettle();
      final a = _target(t, '$name, 8');
      expect(a.size, const Size(66, 36));
      expect(a.left, rtl ? 766 : 42);
      expect(_target(t, 'Search').left, rtl ? 38 : 792);
      expect(t.getCenter(find.byIcon(Icons.folder)).dy, a.center.dy);
    }
  });

  testWidgets('a long press never adds a caption to an icon-only tab', (
    t,
  ) async {
    _screen(t);
    final selected = <int>[];
    for (final scale in [1.0, 23 / 17, 28 / 17, 53 / 17]) {
      await t.pumpWidget(
        _host(labels: false, select: selected.add, textScale: scale),
      );
      final gesture = await t.startGesture(_target(t, 'B').center);
      await t.pump(const Duration(seconds: 3));
      expect(_preview, scale < 1.5 ? findsNothing : findsOneWidget);
      expect(find.text('B'), findsNothing);
      expect(find.bySemanticsLabel('B'), findsOneWidget);
      if (scale >= 1.5) {
        expect(
          find.descendant(of: _preview, matching: find.byIcon(Icons.settings)),
          findsOneWidget,
        );
        await gesture.moveTo(_target(t, 'A').center);
        await t.pump();
        expect(
          find.descendant(of: _preview, matching: find.byIcon(Icons.book)),
          findsOneWidget,
        );
        expect(find.text('A'), findsNothing);
        await gesture.moveTo(_target(t, 'B').center);
      }
      expect(selected, isEmpty);
      await gesture.up();
      await t.pumpAndSettle();
      expect(selected, [1]);
      expect(_preview, findsNothing);
      selected.clear();
    }
    final action = await t.startGesture(_target(t, 'Search').center);
    await t.pump(const Duration(seconds: 1));
    expect(
      find.descendant(of: _preview, matching: find.text('Search')),
      findsOneWidget,
    );
    await action.cancel();
    await t.pumpAndSettle();
    expect(selected, isEmpty);
  });

  testWidgets(
    'large content starts around 200ms and tracks text size changes',
    (t) async {
      _screen(t);
      final choices = <int>[];
      for (final body in [28.0, 33.0, 40.0, 47.0, 53.0]) {
        await t.pumpWidget(_host(textScale: body / 17, select: choices.add));
        final at = _target(t, 'B').center;
        final gesture = await t.startGesture(at);
        await t.pump(const Duration(milliseconds: 175));
        expect(_preview, findsNothing);
        await t.pump(const Duration(milliseconds: 40));
        expect(_preview, findsOneWidget);
        final label = t.widget<Text>(
          find.descendant(of: _preview, matching: find.text('B')),
        );
        expect(label.style!.fontSize, inInclusiveRange(35, 53));
        expect(_target(t, 'B').center, at);
        await t.pumpWidget(_host(textScale: 23 / 17, select: choices.add));
        await t.pumpAndSettle();
        expect(_preview, findsNothing);
        await gesture.up();
        await t.pumpAndSettle();
        expect(choices, isEmpty);
      }
    },
  );

  testWidgets('a second press starts its own large content delay', (t) async {
    _screen(t);
    final choices = <int>[];
    await t.pumpWidget(_host(textScale: 2, select: choices.add));
    final first = await t.startGesture(_target(t, 'A').center);
    await t.pump(const Duration(milliseconds: 215));
    expect(_preview, findsOneWidget);
    await first.up();
    // The next down can arrive before Flutter paints the release.
    final next = await t.startGesture(_target(t, 'B').center);
    await t.pump(const Duration(milliseconds: 175));
    expect(_preview, findsNothing);
    await t.pump(const Duration(milliseconds: 40));
    expect(find.descendant(of: _preview, matching: find.text('B')), findsOne);
    await next.up();
    await t.pumpAndSettle();
    expect(_preview, findsNothing);
    expect(choices, [0, 1]);
  });

  testWidgets('narrow embedded bars keep icons and badge layout bounded', (
    t,
  ) async {
    _screen(t);
    for (final width in [320.0, 260.0, 190.0, 124.0, 64.0, 32.0, 8.0, 0.0]) {
      for (final captions in [false, true]) {
        await t.pumpWidget(
          MaterialApp(
            home: Center(
              child: SizedBox(
                width: width,
                child: LiquidGlassTabBar(
                  items: const [
                    LiquidGlassTabItem(
                      label: 'Drafts',
                      icon: Icons.book,
                      badge: '999+',
                    ),
                    LiquidGlassTabItem(label: 'Everything', icon: Icons.star),
                    LiquidGlassTabItem(label: 'Open', icon: Icons.folder),
                    LiquidGlassTabItem(
                      label: 'Recently read',
                      icon: Icons.history,
                    ),
                  ],
                  selectedIndex: 2,
                  showLabels: captions,
                  onSelected: (_) {},
                  trailingAction: const LiquidGlassAction(
                    id: 'search',
                    label: 'Find',
                  ),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(
          t.takeException(),
          isNull,
          reason: '${width}pt, labels=$captions',
        );
        if (width <= 32) {
          expect(_group, findsNothing);
          expect(_action, findsNothing);
          expect(find.bySemanticsLabel('Open'), findsNothing);
          continue;
        }
        expect(t.getSize(_group).width, inInclusiveRange(0, width));
        expect(t.getSize(_action).width, inInclusiveRange(0, width));
        if (width >= 190) {
          final previous = _target(t, 'Everything');
          final open = _target(t, 'Open');
          expect(open.center.dx, greaterThan(previous.center.dx));
          expect(
            _target(t, 'Recently read').right,
            lessThan(_target(t, 'Find').left),
          );
        }
      }
    }
  });

  testWidgets(
    'label changes cancel held previews without losing keyboard focus',
    (t) async {
      _screen(t);
      final choices = <int>[];
      Widget tabs(bool labels) =>
          _host(labels: labels, select: choices.add, textScale: 2);
      await t.pumpWidget(tabs(true));
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pumpAndSettle();
      final focused = FocusManager.instance.primaryFocus;
      final hold = await t.startGesture(_target(t, 'B').center);
      await t.pump(const Duration(seconds: 1));
      expect(_preview, findsOneWidget);
      await t.pumpWidget(tabs(false));
      await t.pumpAndSettle();
      await hold.up();
      expect(_preview, findsNothing);
      expect(choices, isEmpty);
      expect(FocusManager.instance.primaryFocus, same(focused));
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      expect(choices, [0]);
    },
  );

  testWidgets('tabs in a bare widget tree work without an overlay', (t) async {
    _screen(t);
    final choices = <int>[];
    await t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(
            size: _size,
            textScaler: TextScaler.linear(2),
          ),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: LiquidGlassTabBar(
              items: _items,
              selectedIndex: 1,
              onSelected: choices.add,
              showLabels: false,
            ),
          ),
        ),
      ),
    );
    final gesture = await t.startGesture(_target(t, 'D').center);
    await t.pump(const Duration(seconds: 1));
    expect(_preview, findsNothing);
    await gesture.up();
    await t.pumpAndSettle();
    expect(choices, [3]);
  });

  testWidgets('only the horizontal inset excludes a starting touch', (t) async {
    _screen(t, const Size(375, 667));
    final choices = <int>[];
    await t.pumpWidget(_host(select: choices.add));
    for (final x in [21.0, 24.9, 205.0, 208.0]) {
      await t.tapAt(Offset(x, 615));
    }
    expect(choices, isEmpty);
    for (final y in [584.0, 645.9]) {
      await t.tapAt(Offset(25, y));
      await t.tapAt(Offset(204.9, y));
    }
    final drag = await t.startGesture(const Offset(70, 615));
    await drag.moveTo(const Offset(222, 610));
    await drag.up();
    await t.pumpAndSettle();
    expect(choices, [0, 1, 0, 1, 1]);
  });

  testWidgets('a quick tap finishes lifting without delaying selection', (
    t,
  ) async {
    _screen(t);
    final choices = <int>[];
    Widget bar(int selected) => _host(
      count: 5,
      selected: selected,
      labels: false,
      search: false,
      select: choices.add,
    );
    for (final ms in [0, 40, 80, 120]) {
      await t.pumpWidget(bar(3));
      await t.pumpAndSettle();
      final from = _target(t, 'D'), to = _target(t, 'C');
      final press = await t.startGesture(to.center);
      if (ms > 0) {
        await t.pump();
        await t.pump(Duration(milliseconds: ms));
      }
      final down = t.getRect(_lens);
      expect(choices, isEmpty);
      await press.up();
      expect(choices, [2]);
      await t.pumpWidget(bar(2));
      expect(t.getRect(_lens), rectMoreOrLessEquals(down));
      if (ms <= 40) {
        await t.pump(Duration(milliseconds: 40 - ms));
        expect(t.getRect(_lens).center.dx, greaterThan(from.left));
        await t.pump(const Duration(milliseconds: 60));
        final crossing = t.getRect(_lens);
        expect(crossing.contains(to.center), isTrue);
        expect(crossing.overlaps(from), isTrue);
        expect(crossing.height, greaterThan(down.height));
        expect(_target(t, 'C'), to);
        expect(_target(t, 'D'), from);
      }
      // Tick through the crest and the start of the return animation.
      await t.pump(Duration(milliseconds: ms <= 40 ? 101 : 201 - ms));
      final raised = t.getRect(_lens);
      expect(raised.height, inInclusiveRange(68, 74));
      await t.pump(const Duration(milliseconds: 16));
      await t.pump(const Duration(milliseconds: 100));
      expect(t.getSize(_lens).height, inExclusiveRange(54, raised.height));
      await t.pumpAndSettle();
      expect(t.getRect(_lens), to);
      expect(choices, [2]);
      choices.clear();
    }
  });

  testWidgets('reversing during a quick tap keeps the next press raised', (
    t,
  ) async {
    _screen(t);
    final choices = <int>[];
    Widget bar(int selected, {bool quiet = false}) => _host(
      count: 5,
      selected: selected,
      labels: false,
      search: false,
      theme: LiquidGlassThemeData(reduceMotion: quiet),
      select: choices.add,
    );
    await t.pumpWidget(bar(3));
    final to = _target(t, 'C'), back = _target(t, 'D');
    await t.tapAt(to.center);
    await t.pumpWidget(bar(2));
    await t.pump(const Duration(milliseconds: 110));
    final crossing = t.getRect(_lens);
    final next = await t.startGesture(back.center);
    await t.pump();
    expect(t.getRect(_lens), rectMoreOrLessEquals(crossing));
    await t.pumpAndSettle();
    expect(t.getSize(_lens), const Size(97, 74));
    expect(choices, [2]);
    await next.up();
    await t.pumpWidget(bar(3));
    await t.pump(const Duration(milliseconds: 65));
    await t.tapAt(to.center);
    await t.pumpWidget(bar(2));
    await t.pump(const Duration(milliseconds: 50));
    expect(t.getSize(_lens).height, greaterThan(54));
    await t.pumpWidget(bar(2, quiet: true));
    expect(t.getRect(_lens), to);
    await t.pumpWidget(bar(2));
    expect(t.getRect(_lens), to);
    await t.pumpAndSettle();
    expect(t.getRect(_lens), to);
    expect(choices, [2, 3, 2]);
  });

  testWidgets('a rejected tap returns to the parent and can be unmounted', (
    t,
  ) async {
    _screen(t);
    final choices = <int>[];
    await t.pumpWidget(
      _host(
        count: 5,
        selected: 3,
        labels: false,
        search: false,
        select: choices.add,
      ),
    );
    final resting = _target(t, 'D'), next = _target(t, 'C');
    final press = await t.startGesture(next.center);
    await t.pump();
    await t.pump(const Duration(milliseconds: 80));
    final moving = t.getRect(_lens);
    expect(moving.center.dx, lessThan(resting.center.dx));
    await press.up();
    expect(choices, [2]);
    await t.pump();
    expect(t.getRect(_lens), rectMoreOrLessEquals(moving));
    await t.pumpAndSettle();
    expect(t.getRect(_lens), resting);
    await t.tapAt(next.center);
    await t.pump();
    await t.pump(const Duration(milliseconds: 40));
    expect(t.getSize(_lens).height, greaterThan(resting.height));
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 1));
    expect(choices, [2, 2]);
    expect(t.takeException(), isNull);
    expect(t.binding.transientCallbackCount, 0);
  });

  testWidgets('the moving rim pulls the icon without perspective', (t) async {
    _screen(t);
    for (final rtl in [false, true]) {
      for (final contrast in [false, true]) {
        await t.pumpWidget(
          _host(
            count: 5,
            selected: 3,
            labels: false,
            search: false,
            rtl: rtl,
            contrast: contrast,
          ),
        );
        final tile = _target(t, 'C');
        final press = await t.startGesture(tile.center);
        await t.pump();
        await t.pump(const Duration(milliseconds: 100));
        final glyphs = find.byIcon(Icons.photo);
        expect(glyphs, findsNWidgets(2));
        final inside = glyphs.last;
        final left = t.getBottomLeft(inside).dy - t.getTopLeft(inside).dy;
        final right = t.getBottomRight(inside).dy - t.getTopRight(inside).dy;
        expect(left, closeTo(right, .01));
        final shift = t.getCenter(inside).dx - t.getCenter(glyphs.first).dx;
        if (contrast) {
          expect(shift, closeTo(0, .01));
        } else {
          expect(rtl ? shift : -shift, greaterThan(1));
        }
        expect(t.getRect(glyphs.first).height, lessThan(32));
        expect(_target(t, 'C'), tile);
        await t.pumpAndSettle();
        expect(glyphs, findsOneWidget);
        expect(t.getRect(glyphs).height, inInclusiveRange(35, 37));
        await press.cancel();
        await t.pumpAndSettle();
        expect(t.getRect(_lens), _target(t, 'D'));
        expect(t.getRect(glyphs).height, 30);
      }
    }
  });

  testWidgets('the lens clips two adjacent glyphs and settles from release', (
    t,
  ) async {
    _screen(t);
    await t.pumpWidget(_host());
    final drag = await t.startGesture(_target(t, 'A').center);
    await t.pumpAndSettle();
    await drag.moveTo(const Offset(115, 822));
    await t.pump();
    for (final label in ['A', 'B']) {
      final target = find.bySemanticsLabel(label);
      expect(target, findsOneWidget);
      expect(
        find.descendant(of: target, matching: find.byType(ClipPath)),
        findsNWidgets(2),
      );
    }
    final left = t.getRect(_lens).center.dx;
    await drag.up();
    await t.pump();
    expect(t.getRect(_lens).center.dx, closeTo(left, .01));
    await t.pump(const Duration(milliseconds: 44));
    expect(
      t.getRect(_lens).center.dx,
      inExclusiveRange(_target(t, 'A').center.dx, left),
    );
    await t.pumpAndSettle();
    expect(t.getRect(_lens), _target(t, 'A'));
    expect(find.text('A'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
  });

  testWidgets(
    'compact height uses inline content; Android keeps system insets',
    (t) async {
      _screen(t, const Size(874, 402));
      await t.pumpWidget(
        _host(insets: const EdgeInsets.only(left: 58, bottom: 24)),
      );
      await t.pumpAndSettle();
      expect(t.getRect(_group).left, 58);
      expect(t.getRect(_group).height, 44);
      expect(_target(t, 'A').height, 36);
      expect(_target(t, 'Search'), const Rect.fromLTWH(792, 334, 44, 44));
      final icon = t.getCenter(find.byIcon(Icons.book));
      final title = t.getCenter(find.text('A'));
      expect(icon.dy, closeTo(title.dy, .1));
      expect(icon.dx, lessThan(title.dx));
    },
    variant: _android,
  );

  testWidgets('hit boxes and announced selection stay still during a scrub', (
    t,
  ) async {
    _screen(t);
    final choices = <int>[];
    await t.pumpWidget(_host(select: choices.add));
    final first = _target(t, 'A'), second = _target(t, 'B');
    final start = await t.startGesture(second.center);
    await t.pumpAndSettle();
    expect(choices, isEmpty);
    expect(_target(t, 'A'), first);
    expect(_target(t, 'B'), second);
    final node = t.getSemantics(find.bySemanticsLabel('A'));
    expect(node.role, SemanticsRole.tab);
    expect(node.parent!.role, SemanticsRole.tabBar);
    expect(node.getSemanticsData().flagsCollection.isSelected, Tristate.isTrue);
    expect(t.getRect(_lens).width, closeTo(118, .01));
    expect(t.getRect(_lens).height, closeTo(74, .01));
    expect(t.getRect(_group).width, closeTo(202, .01));
    await start.moveTo(const Offset(115, 822));
    await t.pump();
    expect(t.getRect(_lens).center.dx, closeTo(115, .5));
    await start.moveTo(const Offset(136, 822));
    await t.pump();
    expect(t.getRect(_lens).center.dx, inInclusiveRange(135, 139));
    expect(choices, isEmpty);
    await start.up();
    await t.pumpAndSettle();
    expect(choices, [1]);
    // Parent did not adopt the value.
    expect(t.getRect(_lens), first);
    await t.pumpWidget(_host(selected: 1, select: choices.add));
    await t.pumpAndSettle();
    expect(t.getRect(_lens), second);
    expect(choices, [1]);
  });

  testWidgets('overlap belongs to the selection; dragging back cancels', (
    t,
  ) async {
    _screen(t);
    final choices = <int>[];
    for (var selected = 0; selected < 2; ++selected) {
      await t.pumpWidget(_host(selected: selected, select: choices.add));
      await t.pumpAndSettle();
      for (final x in [110.0, 111.0, 118.0, 119.0]) {
        await t.tapAt(Offset(x, 822));
        await t.pumpAndSettle();
      }
      expect(choices, [0, selected, selected, 1]);
      choices.clear();
      final from = _target(t, _items[1 - selected].label).center;
      final to = _target(t, _items[selected].label).center;
      final scrub = await t.startGesture(from);
      await scrub.moveTo(to);
      await scrub.up();
      await t.pumpAndSettle();
      expect(choices, isEmpty);
      final vertical = await t.startGesture(to);
      await vertical.moveBy(const Offset(0, -200));
      await vertical.up();
      expect(choices, [selected]);
      choices.clear();
    }
  });

  testWidgets('a small movement across the overlap uses the release point', (
    t,
  ) async {
    _screen(t);
    final choices = <int>[];
    // UIKit: [25,119) and [111,205). Under 4pt is still a tap, even
    // when down and up resolve to different destinations.
    for (final (selected, from, to, expected) in [
      (0, 118, 119, 1),
      (0, 119, 118, 0),
      (0, 117, 120, 1),
      (0, 120, 117, 0),
      (0, 119, 115, null),
      (0, 114, 119, 1),
      (1, 110, 111, 1),
      (1, 111, 110, 0),
      (1, 109, 112, 1),
      (1, 112, 109, 0),
      (1, 111, 107, 0),
      (1, 106, 111, null),
    ]) {
      await t.pumpWidget(
        _host(selected: selected, labels: false, select: choices.add),
      );
      await t.pumpAndSettle();
      final touch = await t.startGesture(Offset(from.toDouble(), 822));
      await touch.moveTo(Offset(to.toDouble(), 822));
      expect(choices, isEmpty);
      await touch.up();
      await t.pumpAndSettle();
      expect(choices, [?expected], reason: '$selected: $from → $to');
      choices.clear();
    }
  });

  testWidgets('RTL drag follows physical position; search cannot select tabs', (
    t,
  ) async {
    _screen(t);
    final choices = <int>[];
    var searches = 0;
    await t.pumpWidget(
      _host(count: 3, rtl: true, select: choices.add, find: () => searches++),
    );
    final first = _target(t, 'A'), search = _target(t, 'Search');
    final scrub = await t.startGesture(first.center);
    await scrub.moveTo(search.center);
    await scrub.up();
    await t.pumpAndSettle();
    expect(choices, [2]);
    final back = await t.startGesture(search.center);
    await t.pumpAndSettle();
    expect(t.getRect(_action).width, closeTo(77.5, .1));
    expect(_target(t, 'Search'), search);
    await back.moveTo(first.center);
    await back.up();
    expect(choices, [2]);
    expect(searches, 0);
    final press = await t.startGesture(search.center);
    await press.moveBy(const Offset(0, -95));
    await press.up();
    await t.pumpAndSettle();
    expect(searches, 1);
  });

  testWidgets(
    'empty space passes through the bar; disabled search has no action',
    (t) async {
      _screen(t);
      var behind = 0;
      final choices = <int>[];
      await t.pumpWidget(
        _host(
          disabled: true,
          select: choices.add,
          body: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => behind++,
          ),
        ),
      );
      final search = find.bySemanticsLabel('Search');
      expect(
        t
            .getSemantics(search)
            .getSemanticsData()
            .hasAction(SemanticsAction.tap),
        isFalse,
      );
      await t.tap(search);
      await t.tapAt(const Offset(258, 822));
      await t.pumpAndSettle();
      expect(behind, 1);
      expect(choices, isEmpty);
    },
  );

  testWidgets('large type previews full labels and follows the gesture', (
    t,
  ) async {
    _screen(t);
    final choices = <int>[];
    await t.pumpWidget(
      _host(
        items: [
          const LiquidGlassTabItem(
            label: 'Very long localized title',
            icon: Icons.book,
          ),
          _items[1],
        ],
        textScale: 2.5,
        insets: const EdgeInsets.only(top: 62, bottom: 34),
        select: choices.add,
      ),
    );
    final start = await t.startGesture(
      _target(t, 'Very long localized title').center,
    );
    await t.pump(const Duration(milliseconds: 510));
    expect(_preview, findsOneWidget);
    expect(t.getCenter(_preview), _size.center(Offset.zero));
    expect(
      find.descendant(
        of: _preview,
        matching: find.text('Very long localized title'),
      ),
      findsOneWidget,
    );
    await start.moveTo(_target(t, 'B').center);
    await t.pump();
    expect(
      find.descendant(of: _preview, matching: find.text('B')),
      findsOneWidget,
    );
    await start.up();
    await t.pumpAndSettle();
    expect(_preview, findsNothing);
    expect(choices, [1]);
    final action = await t.startGesture(_target(t, 'Search').center);
    await t.pump(const Duration(milliseconds: 510));
    expect(find.text('Search'), findsOneWidget);
    await action.cancel();
    await t.pumpAndSettle();
    expect(_preview, findsNothing);
  });

  for (final interruption in [
    'cancel',
    'inactive',
    'route',
    'layout',
    'items',
    'multi',
  ]) {
    testWidgets('$interruption clears a press and cannot dispatch on release', (
      t,
    ) async {
      _screen(t);
      final choices = <int>[];
      await t.pumpWidget(_host(select: choices.add, textScale: 2));
      final touch = await t.startGesture(_target(t, 'B').center);
      await t.pump(const Duration(milliseconds: 600));
      expect(_preview, findsOneWidget);
      switch (interruption) {
        case 'cancel':
          await touch.cancel();
        case 'inactive':
          binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
          binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        case 'route':
          final nav = t.state<NavigatorState>(find.byType(Navigator));
          unawaited(
            nav.push(
              MaterialPageRoute<void>(builder: (_) => const Text('Cover')),
            ),
          );
          await t.pumpAndSettle();
          nav.pop();
        case 'layout':
          await t.pumpWidget(
            _host(rtl: true, select: choices.add, textScale: 2),
          );
        case 'items':
          await t.pumpWidget(
            _host(
              items: [_items[0], _items[2]],
              select: choices.add,
              textScale: 2,
            ),
          );
        case 'multi':
          final other = await t.startGesture(_target(t, 'A').center);
          await other.up();
      }
      await t.pumpAndSettle();
      expect(_preview, findsNothing);
      if (interruption != 'cancel') await touch.up();
      await t.pumpAndSettle();
      expect(choices, isEmpty);
      await t.tap(find.bySemanticsLabel('A'));
      await t.pumpAndSettle();
      expect(choices, [0]);
    });
  }

  testWidgets(
    'quiet tabs and search stay still; keyboard and semantics select',
    (t) async {
      _screen(t);
      final choices = <int>[];
      var searches = 0;
      await t.pumpWidget(
        _host(
          theme: const LiquidGlassThemeData(reduceMotion: true),
          select: choices.add,
          find: () => searches++,
        ),
      );
      final touch = await t.startGesture(_target(t, 'B').center);
      await t.pumpAndSettle();
      expect(t.getRect(_lens), _target(t, 'B'));
      await touch.up();
      await t.pumpAndSettle();
      expect(t.getRect(_lens), _target(t, 'A'));
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      t.semantics.tap(find.semantics.byLabel('Search'));
      expect(searches, 1);
      expect(choices, [1, 0]);
    },
  );

  testWidgets(
    'older iOS: two bounded filters respect capability and accessibility',
    (t) async {
      _screen(t);
      await t.pumpWidget(_host());
      expect(find.byType(BackdropFilter), findsNWidgets(2));
      final press = await t.startGesture(_target(t, 'B').center);
      await t.pumpAndSettle();
      expect(find.byType(BackdropFilter), findsNWidgets(2));
      await press.cancel();
      for (final host in [
        _host(caps: LiquidGlassMaterialCapabilities.defaults),
        _host(theme: const LiquidGlassThemeData(reduceTransparency: true)),
        _host(
          theme: const LiquidGlassThemeData(
            materialQuality: LiquidGlassMaterialQuality.opaque,
          ),
        ),
        _host(theme: const LiquidGlassThemeData(blurSigma: 0)),
        _host(contrast: true),
      ]) {
        await t.pumpWidget(host);
        await t.pumpAndSettle();
        expect(find.byType(BackdropFilter), findsNothing);
      }
    },
    variant: _ios,
  );

  testWidgets(
    'symbol masks are cached by display traits, not selection or tint',
    (t) async {
      _screen(t);
      final calls = <Map>[];
      messenger.setMockMethodCallHandler(_symbols, (call) async {
        calls.add(call.arguments as Map);
        return null;
      });
      const items = [
        LiquidGlassTabItem(
          label: 'A',
          icon: Icons.book,
          sfSymbol: 'book.circle',
        ),
        LiquidGlassTabItem(
          label: 'B',
          icon: Icons.book,
          sfSymbol: 'book.circle',
        ),
      ];
      for (final i in [0, 1, 0]) {
        await t.pumpWidget(_host(items: items, selected: i, search: false));
        await t.pumpAndSettle();
      }
      expect(calls, hasLength(1));
      expect(calls.single['scale'], 1);
      expect(calls.single['name'], 'book.circle');
      expect(find.byIcon(Icons.book), findsNWidgets(2));
      await t.pumpWidget(
        _host(items: items, search: false, rtl: true, bold: true),
      );
      await t.pumpAndSettle();
      expect(calls, hasLength(2));
      expect(calls.last['rtl'], isTrue);
      expect(calls.last['bold'], isTrue);
    },
    variant: _ios,
  );

  testWidgets(
    'a stale symbol cannot replace its successor or shift portrait tabs',
    (t) async {
      _screen(t);
      final old = Completer<Object?>();
      messenger.setMockMethodCallHandler(_symbols, (call) async {
        if ((call.arguments as Map)['name'] == 'old') return old.future;
        throw PlatformException(code: 'missing');
      });
      Widget bar(String symbol) => _host(
        search: false,
        items: [
          LiquidGlassTabItem(label: 'A', icon: Icons.book, sfSymbol: symbol),
          _items[1],
        ],
      );
      await t.pumpWidget(bar('old'));
      final first = _target(t, 'A');
      await t.pumpWidget(bar('new'));
      old.complete({
        'width': 42.0,
        'png': base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
        ),
      });
      await t.pumpAndSettle();
      expect(find.byIcon(Icons.book), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      expect(_target(t, 'A'), first);
    },
    variant: _ios,
  );
}
