import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_adaptive_liquid_glass/flutter_adaptive_liquid_glass.dart';
import 'package:flutter_adaptive_liquid_glass/src/fallback_selection_track.dart';
import 'package:flutter_adaptive_liquid_glass/src/native_tab_bar.dart';
import 'package:flutter_test/flutter_test.dart';

// Exercise the native branch on a Dart host without pretending that its real
// operating system has native Liquid Glass support.
class _NativeTheme extends LiquidGlassThemeData {
  const _NativeTheme();

  @override
  LiquidGlassMode resolve({
    required bool nativeAvailable,
    bool highContrast = false,
    bool disableAnimations = false,
  }) => LiquidGlassMode.native;
}

const _items = [
  LiquidGlassTabItem(label: 'Alpha', icon: Icons.home, sfSymbol: 'house'),
  LiquidGlassTabItem(
    label: 'Beta',
    icon: Icons.star_border,
    selectedIcon: Icons.star,
    sfSymbol: 'star',
    badge: '3',
  ),
  LiquidGlassTabItem(label: 'Gamma', icon: Icons.settings, sfSymbol: 'gear'),
];

final _ios = TargetPlatformVariant.only(TargetPlatform.iOS);

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const symbols = MethodChannel('flutter_adaptive_liquid_glass/tab-symbol');
  final views = <int, Map<Object?, Object?>>{};
  final calls = <int, List<MethodCall>>{};
  late int last;

  setUp(() {
    views.clear();
    calls.clear();
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      symbols,
      (call) async => call.method == 'missingTabSymbols' ? <String>[] : null,
    );
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform_views,
      (call) async {
        final arguments = call.arguments;
        if (call.method != 'create' ||
            arguments is! Map ||
            arguments['viewType'] != NativeTabBar.viewType) {
          return null;
        }
        final id = last = arguments['id'] as int;
        views[id] =
            const StandardMessageCodec().decodeMessage(
                  ByteData.sublistView(arguments['params'] as Uint8List),
                )
                as Map<Object?, Object?>;
        calls[id] = [];
        binding.defaultBinaryMessenger.setMockMethodCallHandler(
          MethodChannel('${NativeTabBar.viewType}/$id'),
          (call) async {
            calls[id]!.add(call);
            return null;
          },
        );
        return null;
      },
    );
  });
  tearDown(() {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(symbols, null);
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform_views,
      null,
    );
    for (final id in calls.keys) {
      binding.defaultBinaryMessenger.setMockMethodCallHandler(
        MethodChannel('${NativeTabBar.viewType}/$id'),
        null,
      );
    }
  });

  Future<void> send(String method, [Object? arguments]) =>
      binding.defaultBinaryMessenger.handlePlatformMessage(
        '${NativeTabBar.viewType}/$last',
        const StandardMethodCodec().encodeMethodCall(
          MethodCall(method, arguments),
        ),
        (_) {},
      );

  List<Object?> sent(int id, String method) => [
    for (final call in calls[id]!)
      if (call.method == method) call.arguments,
  ];

  Widget host({
    int selected = 0,
    bool showLabels = true,
    ValueChanged<int>? onSelected,
    List<LiquidGlassTabItem> items = _items,
    LiquidGlassAction? action,
    TextDirection direction = TextDirection.ltr,
  }) => MaterialApp(
    home: LiquidGlassTheme(
      data: const _NativeTheme(),
      child: Scaffold(
        body: const SizedBox.expand(),
        bottomNavigationBar: Directionality(
          textDirection: direction,
          child: LiquidGlassTabBar(
            items: items,
            showLabels: showLabels,
            selectedIndex: selected,
            onSelected: onSelected ?? (_) {},
            trailingAction: action,
          ),
        ),
      ),
    ),
  );

  testWidgets('creates the system tab bar with its tabs and action', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        selected: 1,
        action: LiquidGlassAction(id: 'find', label: 'Find', onPressed: () {}),
      ),
    );
    // Icon preparation must not move the body on the following frame.
    expect(find.byType(UiKitView), findsNothing);
    final first = tester.getRect(find.byType(LiquidGlassTabBar));
    expect(first.height, 92);
    await tester.pump();
    expect(tester.getRect(find.byType(LiquidGlassTabBar)), first);
    final params = views[last]!;
    final tabs = [for (final tab in params['tabs'] as List) tab as Map];
    expect([for (final tab in tabs) tab['label']], ['Alpha', 'Beta', 'Gamma']);
    expect(tabs.every((t) => t['showLabel'] == true), isTrue);
    // A symbol tab keeps its symbol when selected, ignoring selectedIcon.
    expect([tabs[1]['symbol'], tabs[1]['selectedSymbol']], ['star', 'star']);
    expect(tabs[1]['png'], isNull);
    expect([for (final tab in tabs) tab['badge']], [null, '3', null]);
    final action = params['action'] as Map;
    expect(action['label'], 'Find');
    expect(action['symbol'], 'magnifyingglass');
    expect(params['currentIndex'], 1);
    final theme = Theme.of(tester.element(find.byType(Scaffold)));
    expect(params['selectedItemColor'], theme.colorScheme.primary.toARGB32());
    expect(params['brightness'], 'light');
    expect(params['glassOverflow'], NativeTabBar.glassOverflow);
    expect(params['suppressed'], isFalse);
    expect(params['popupOwner'], isFalse);
    // The glass extends into the upper 9pt, outside the 83pt controller.
    expect(params['glassOverflow'], 9);
    expect(action['enabled'], isTrue);
    expect(tester.getSize(find.byType(UiKitView)).height, 92);
  }, variant: _ios);

  testWidgets(
    'switching icon-only tabs preserves their names, index and badge',
    (tester) async {
      final selected = <int>[];
      Widget page(bool labels) => host(
        showLabels: labels,
        selected: 1,
        onSelected: selected.add,
        action: const LiquidGlassAction(id: 'search', label: 'Find'),
      );
      await tester.pumpWidget(page(true));
      await tester.pumpAndSettle();
      final original = last;
      await tester.pumpWidget(page(false));
      await send('tabSelected', 2);
      await tester.pumpAndSettle();
      expect(last, isNot(original));
      expect(selected, isEmpty);
      final hidden = last;
      final payload = views[hidden]!;
      final tabs = (payload['tabs'] as List).cast<Map>();
      expect(tabs.map((tab) => tab['showLabel']), [false, false, false]);
      expect(tabs.map((tab) => tab['label']), ['Alpha', 'Beta', 'Gamma']);
      expect(tabs[1]['badge'], '3');
      expect(payload['currentIndex'], 1);
      expect((payload['action'] as Map)['enabled'], isFalse);
      await send('actionPressed');
      await send('tabSelected', 0);
      await tester.pumpAndSettle();
      expect(selected, [0]);
      expect(sent(hidden, 'setSelectedIndex').last, 1);
      await tester.pumpWidget(page(true));
      await tester.pumpAndSettle();
      expect(last, isNot(hidden));
      expect(
        (views[last]!['tabs'] as List).every((t) => t['showLabel']),
        isTrue,
      );
      expect(selected, [0]);
    },
    variant: _ios,
  );

  testWidgets('UIKit titles More and the fifth destination stays reachable', (
    tester,
  ) async {
    final selected = <int>[];
    await tester.pumpWidget(
      host(
        showLabels: false,
        items: const [
          ..._items,
          LiquidGlassTabItem(
            label: 'Fourth',
            icon: Icons.add,
            sfSymbol: 'plus',
          ),
          LiquidGlassTabItem(
            label: 'Fifth',
            icon: Icons.list,
            sfSymbol: 'list.bullet',
          ),
        ],
        onSelected: selected.add,
        action: LiquidGlassAction(
          id: 'search',
          label: 'Find',
          onPressed: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    final params = views[last]!;
    final tabs = (params['tabs'] as List).cast<Map>();
    expect(params['action'], isNull);
    expect(tabs.map((tab) => tab['showLabel']), [
      false,
      false,
      false,
      false,
      true,
    ]);
    expect(tabs.last['label'], 'More');
    await send('tabSelected', 4);
    await tester.pumpAndSettle();
    expect(views[last]!['currentIndex'], 4);
    expect(find.text('Fifth'), findsOneWidget);
    expect(find.text('Find'), findsOneWidget);
    await tester.tap(find.text('Fifth'));
    await tester.pumpAndSettle();
    expect(selected, [4]);
  }, variant: _ios);

  testWidgets('reports a user selection and ignores an index out of range', (
    tester,
  ) async {
    var selected = 0;
    final reported = <int>[];
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) => host(
          selected: selected,
          onSelected: (value) => setState(() {
            reported.add(value);
            selected = value;
          }),
        ),
      ),
    );
    await tester.pump();
    final id = last;
    await send('tabSelected', 2);
    await tester.pump();
    expect(reported, [2]);
    // An adopted selection is not sent back to the bar that made it.
    expect(sent(id, 'setSelectedIndex'), [0]);
    await send('tabSelected', 7);
    await tester.pump();
    expect(reported, [2]);
    // The bar is put back on the current tab.
    expect(sent(id, 'setSelectedIndex'), [0, 2]);
  }, variant: _ios);

  testWidgets('reverts a selection the parent does not adopt', (tester) async {
    final reported = <int>[];
    await tester.pumpWidget(host(onSelected: reported.add));
    await tester.pump();
    final id = last;
    calls[id]!.clear();
    await send('tabSelected', 1);
    expect(reported, [1]);
    expect(sent(id, 'setSelectedIndex'), isEmpty);
    await tester.pump();
    expect(sent(id, 'setSelectedIndex'), [0]);
  }, variant: _ios);

  testWidgets('a reselected tab does not swallow a later programmatic update', (
    tester,
  ) async {
    await tester.pumpWidget(host());
    await tester.pump();
    calls[last]!.clear();
    await send('tabSelected', 0);
    await tester.pump();
    await tester.pumpWidget(host(selected: 1));
    await tester.pumpWidget(host(selected: 0));
    expect(sent(last, 'setSelectedIndex'), [1, 0]);
  }, variant: _ios);

  testWidgets('selection arriving during a dialog or inactivity is reverted', (
    tester,
  ) async {
    final values = <int>[];
    await tester.pumpWidget(host(onSelected: values.add));
    await tester.pumpAndSettle();
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    showDialog<void>(
      context: tester.element(find.byType(Scaffold)),
      builder: (_) => const AlertDialog(title: Text('Cover')),
    );
    await tester.pumpAndSettle();
    await send('tabSelected', 1);
    await tester.pump();
    expect(values, isEmpty);
    expect(sent(last, 'setSelectedIndex'), [0, 0]);
    navigator.pop();
    await tester.pumpAndSettle();
    try {
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await send('tabSelected', 2);
      await tester.pump();
      expect(values, isEmpty);
      expect(sent(last, 'setSelectedIndex'), [0, 0, 0]);
    } finally {
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    }
    await send('tabSelected', 2);
    expect(values, [2]);
  }, variant: _ios);

  testWidgets('an old bar cannot select a tab while new items are prepared', (
    tester,
  ) async {
    final values = <int>[];
    await tester.pumpWidget(host(onSelected: values.add));
    await tester.pumpAndSettle();
    final original = last;
    await tester.pumpWidget(
      host(items: _items.reversed.toList(), onSelected: values.add),
    );
    expect(last, original);
    await send('tabSelected', 2);
    expect(values, isEmpty);
    await tester.pumpAndSettle();
    expect(last, isNot(original));
    await send('tabSelected', 1);
    expect(values, [1]);
  }, variant: _ios);

  testWidgets('updates badges in place and recreates the bar for new tabs', (
    tester,
  ) async {
    List<LiquidGlassTabItem> items({String? badge, String label = 'Beta'}) => [
      _items.first,
      LiquidGlassTabItem(
        label: label,
        icon: Icons.star_border,
        sfSymbol: 'star',
        badge: badge,
      ),
    ];
    await tester.pumpWidget(host(items: items()));
    await tester.pump();
    final first = last;
    await tester.pumpWidget(host(items: items(badge: '')));
    await tester.pump();
    expect(last, first);
    expect(sent(first, 'updateBadges'), [
      [null, ''],
    ]);
    await tester.pumpWidget(
      host(
        items: items(badge: '', label: 'Starred'),
      ),
    );
    await tester.pump();
    expect(last, isNot(first));
    final tab = (views[last]!['tabs'] as List)[1] as Map;
    expect([tab['label'], tab['badge']], ['Starred', '']);
  }, variant: _ios);

  testWidgets('the trailing action reports one press, never while covered', (
    tester,
  ) async {
    var finds = 0;
    await tester.pumpWidget(
      host(
        action: LiquidGlassAction(
          id: 'find',
          label: 'Find',
          onPressed: () => finds++,
        ),
      ),
    );
    await tester.pump();
    final id = last;
    await send('actionPressed');
    expect(finds, 1);
    Navigator.of(tester.element(find.byType(Scaffold))).push(
      PageRouteBuilder<void>(
        opaque: false,
        pageBuilder: (_, _, _) => const SizedBox.shrink(),
      ),
    );
    await tester.pumpAndSettle();
    expect(sent(id, 'setSuppressed').last, {
      'suppressed': true,
      'popupOwner': false,
    });
    await send('actionPressed');
    expect(finds, 1);
    Navigator.of(tester.element(find.byType(Scaffold))).pop();
    await tester.pumpAndSettle();
    expect(sent(id, 'setSuppressed').last, {
      'suppressed': false,
      'popupOwner': false,
    });
    expect(last, id);
  }, variant: _ios);

  Future<void> waitForBar(WidgetTester tester) async {
    for (var i = 0; i < 50 && find.byType(UiKitView).evaluate().isEmpty; ++i) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(find.byType(UiKitView), findsOneWidget);
  }

  testWidgets('a missing symbol cannot leave a blank icon-only destination', (
    tester,
  ) async {
    final queries = <MethodCall>[];
    binding.defaultBinaryMessenger.setMockMethodCallHandler(symbols, (
      call,
    ) async {
      queries.add(call);
      return ['new.symbol'];
    });
    Widget bar(int index) => host(
      selected: index,
      showLabels: false,
      items: const [
        LiquidGlassTabItem(label: 'News', icon: Icons.home, sfSymbol: 'house'),
        LiquidGlassTabItem(
          label: 'Saved',
          icon: Icons.star_outline,
          selectedIcon: Icons.star,
          sfSymbol: 'new.symbol',
          badge: '2',
        ),
      ],
      action: LiquidGlassAction(
        id: 'add',
        label: 'Create',
        icon: Icons.add,
        sfSymbol: 'new.symbol',
        onPressed: () {},
      ),
    );
    await tester.pumpWidget(bar(1));
    await waitForBar(tester);
    final id = last;
    final params = views[id]!;
    final tabs = (params['tabs'] as List).cast<Map>();
    expect(tabs.first['symbol'], 'house');
    expect(tabs.first.containsKey('png'), isFalse);
    expect(tabs.last['label'], 'Saved');
    expect(tabs.last['showLabel'], isFalse);
    expect(tabs.last['badge'], '2');
    for (final item in [tabs.last, params['action'] as Map]) {
      expect(item.containsKey('symbol'), isFalse);
      expect(item.containsKey('selectedSymbol'), isFalse);
      expect(item['png'], isA<Uint8List>());
      expect(item['selectedPng'], isA<Uint8List>());
    }
    await tester.pumpWidget(bar(0));
    await tester.pumpAndSettle();
    expect(last, id);
    expect(queries.single.method, 'missingTabSymbols');
    expect(queries.single.arguments, ['house', 'new.symbol']);
  }, variant: _ios);

  testWidgets('a late symbol lookup cannot recreate a superseded bar', (
    tester,
  ) async {
    final original = Completer<List<String>>();
    var checks = 0;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(symbols, (
      call,
    ) async {
      if (++checks == 1) return original.future;
      throw PlatformException(code: 'lookup_unavailable');
    });
    await tester.pumpWidget(host());
    await tester.pumpWidget(host(items: _items.reversed.toList()));
    await tester.pumpAndSettle();
    final id = last;
    final tabs = (views[id]!['tabs'] as List).cast<Map>();
    expect(tabs.first['symbol'], 'gear');
    original.complete(['gear']);
    await tester.pumpAndSettle();
    expect(checks, 2);
    expect(views.keys, [id]);
  }, variant: _ios);

  testWidgets('tabs and independent actions can use portable glyphs', (
    tester,
  ) async {
    var presses = 0;
    await tester.pumpWidget(
      host(
        action: LiquidGlassAction(
          id: 'create',
          label: 'Create',
          icon: Icons.add,
          onPressed: () => presses++,
        ),
        items: const [
          LiquidGlassTabItem(
            label: 'Alpha',
            icon: Icons.home,
            sfSymbol: 'house',
          ),
          LiquidGlassTabItem(
            label: 'Gamma',
            icon: Icons.settings,
            selectedIcon: Icons.settings_suggest,
          ),
        ],
      ),
    );
    await waitForBar(tester);
    final tab = (views[last]!['tabs'] as List)[1] as Map;
    expect(tab['symbol'], isNull);
    // Both states are a square of the bar's 30-point icon size at the test
    // view's pixel ratio of 3, which UIKit decodes at that scale. The test
    // fonts draw every glyph alike, so their pixels are not compared.
    expect(tab['scale'], 3.0);
    for (final png in [tab['png'], tab['selectedPng']]) {
      expect(ByteData.sublistView(png as Uint8List).getUint32(16), 90);
      expect(ByteData.sublistView(png).getUint32(20), 90);
    }
    // A symbol tab needs neither.
    final symbolTab = (views[last]!['tabs'] as List)[0] as Map;
    expect(symbolTab.containsKey('scale'), isFalse);
    final action = views[last]!['action'] as Map;
    expect(action['symbol'], isNull);
    expect(action['label'], 'Create');
    expect(action['png'], isA<Uint8List>());
    await send('actionPressed');
    expect(presses, 1);
  }, variant: _ios);
  testWidgets('the bar follows the ambient text direction', (tester) async {
    Widget directed(TextDirection direction) =>
        host(selected: 1, direction: direction);
    await tester.pumpWidget(directed(TextDirection.ltr));
    await tester.pump();
    final ltr = last;
    expect(views[ltr]!['rtl'], isFalse);
    // A new direction recreates the bar, still selecting by logical index.
    await tester.pumpWidget(directed(TextDirection.rtl));
    await tester.pump();
    expect(last, isNot(ltr));
    expect(views[last]!['rtl'], isTrue);
    expect(views[last]!['currentIndex'], 1);
  }, variant: _ios);

  group('system vertical placement', () {
    const channel = MethodChannel(
      'flutter_adaptive_liquid_glass/window-geometry',
    );
    final nativeBar = find.byWidgetPredicate(
      (widget) =>
          widget is UiKitView && widget.viewType == NativeTabBar.viewType,
    );
    setUp(
      () => binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (_) async => null,
      ),
    );
    tearDown(
      () => binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );

    Future<void> measure(
      WidgetTester tester,
      Size size,
      String? edge, {
      Rect? topBar,
      Rect? fold,
      String? horizontalSizeClass,
      String? verticalSizeClass,
      bool tablet = false,
      EdgeInsets? windowMargins,
    }) async {
      await binding.defaultBinaryMessenger.handlePlatformMessage(
        channel.name,
        const StandardMethodCodec().encodeSuccessEnvelope({
          'width': size.width,
          'height': size.height,
          'verticalBarEdge': edge,
          'horizontalSizeClass': ?horizontalSizeClass,
          'verticalSizeClass': ?verticalSizeClass,
          if (tablet || windowMargins != null)
            'windowControlMargins': {
              'left': windowMargins?.left ?? 20,
              'top': windowMargins?.top ?? 0,
              'right': windowMargins?.right ?? 20,
              'bottom': windowMargins?.bottom ?? 0,
            },
          if (topBar != null)
            'topBarFrame': {
              'x': topBar.left,
              'y': topBar.top,
              'width': topBar.width,
              'height': topBar.height,
            },
          if (fold != null)
            'reservedRegions': [
              {
                'kind': 'division',
                'active': true,
                'x': fold.left,
                'y': fold.top,
                'width': fold.width,
                'height': fold.height,
              },
            ],
        }),
        (_) {},
      );
      await tester.pumpAndSettle();
    }

    Widget scoped(Widget page, EdgeInsets padding) => MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(padding: padding, viewPadding: padding),
        child: LiquidGlassWindowGeometryScope(child: child!),
      ),
      home: LiquidGlassTheme(data: const _NativeTheme(), child: page),
    );

    const five = [
      ..._items,
      LiquidGlassTabItem(
        label: 'News',
        icon: Icons.newspaper,
        sfSymbol: 'newspaper',
      ),
      LiquidGlassTabItem(label: 'Books', icon: Icons.book, sfSymbol: 'book'),
    ];

    testWidgets('capacity follows both window traits and the bar edge', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final calls = <String>[];
      final bar = LiquidGlassTabBar(
        items: five,
        selectedIndex: 4,
        showLabels: false,
        onSelected: (i) => calls.add('$i'),
        trailingAction: LiquidGlassAction(
          id: 'search',
          label: 'Find',
          onPressed: () => calls.add('search'),
        ),
      );
      final page = Scaffold(bottomNavigationBar: bar);
      for (final (size, edge, horizontal, vertical, direct) in const [
        (Size(912, 420), null, 'regular', 'compact', false),
        (Size(669, 951), null, 'regular', 'regular', true),
        (Size(561, 1055), null, 'compact', 'regular', false),
        (Size(834, 1210), null, 'regular', 'regular', true),
        (Size(678, 466), 'leading', 'compact', 'compact', false),
        (Size(466, 678), 'trailing', 'compact', 'regular', true),
        (Size(951, 669), 'trailing', 'regular', 'regular', true),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          scoped(
            page,
            EdgeInsets.only(
              left: edge == 'leading' ? 84 : 0,
              right: edge == 'trailing' ? 84 : 0,
            ),
          ),
        );
        await measure(
          tester,
          size,
          edge,
          horizontalSizeClass: horizontal,
          verticalSizeClass: vertical,
        );
        final live = tester.widget<UiKitView>(nativeBar).creationParams! as Map;
        expect(live['currentIndex'], 4);
        final tabs = (live['tabs'] as List).cast<Map>();
        expect(tabs, hasLength(5));
        expect(tabs.first['showLabel'], edge != null);
        expect(tabs.last['label'], direct ? 'Books' : 'More');
        expect(tabs.last['showLabel'], edge != null || !direct);
        expect(live.containsKey('action'), direct);
        if (direct) {
          expect((live['action'] as Map)['label'], 'Find');
          await send('actionPressed');
          await send('tabSelected', 4);
          expect(calls, ['search', '4']);
          calls.clear();
        } else {
          await send('tabSelected', 4);
          await tester.pumpAndSettle();
          expect(find.text('Books'), findsOneWidget);
          expect(find.text('Find'), findsOneWidget);
          await tester.tap(find.text('Find'));
          await tester.pumpAndSettle();
          expect(calls, ['search']);
          calls.clear();
        }
        expect(find.byType(FallbackSelectionTrack), findsNothing);
      }
    }, variant: _ios);

    testWidgets('window controls clear the correct physical navigation tray', (
      tester,
    ) async {
      const size = Size(375, 787);
      const padding = EdgeInsets.symmetric(vertical: 10);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      final bar = LiquidGlassNavigationBar(
        title: 'Shelf',
        leading: [
          LiquidGlassAction(
            id: 'back',
            label: 'Back',
            sfSymbol: 'chevron.left',
            onPressed: () {},
          ),
        ],
        actions: [
          LiquidGlassAction(
            id: 'edit',
            label: 'Edit',
            sfSymbol: 'pencil',
            onPressed: () {},
          ),
        ],
      );
      for (final rtl in [false, true]) {
        await tester.pumpWidget(
          scoped(
            Directionality(
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              child: Scaffold(appBar: bar),
            ),
            padding,
          ),
        );
        for (final left in [true, false]) {
          await measure(
            tester,
            size,
            null,
            windowMargins: EdgeInsets.fromLTRB(
              left ? 66 : 16,
              10,
              left ? 16 : 66,
              10,
            ),
          );
          final trays = find.byType(UiKitView);
          expect(trays, findsNWidgets(2));
          final start = tester.getRect(rtl ? trays.last : trays.first);
          final end = tester.getRect(rtl ? trays.first : trays.last);
          expect(start.center, Offset(left ? 100 : 32, 32));
          expect(end.center, Offset(size.width - (left ? 32 : 100), 32));
          final heading = tester.getRect(find.text('Shelf'));
          expect(heading.center, const Offset(187.5, 32));
          expect(heading.left, greaterThan(start.right));
          expect(heading.right, lessThan(end.left));
        }
      }
    }, variant: _ios);

    testWidgets('iPad top controls and page follow UIKit content height', (
      tester,
    ) async {
      const size = Size(834, 1210);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      final calls = <String>[];
      final page = LiquidGlassAdaptiveTabScaffold(
        appBar: LiquidGlassNavigationBar(
          title: '',
          leading: [
            LiquidGlassAction(
              id: 'back',
              label: 'Back',
              sfSymbol: 'chevron.left',
              onPressed: () => calls.add('back'),
            ),
          ],
          actions: [
            LiquidGlassAction(
              id: 'edit',
              label: 'Edit',
              sfSymbol: 'pencil',
              onPressed: () => calls.add('edit'),
            ),
          ],
        ),
        body: const SizedBox.expand(key: ValueKey('content')),
        tabBar: LiquidGlassTabBar(
          items: five,
          selectedIndex: 2,
          showLabels: false,
          onSelected: (index) => calls.add('$index'),
        ),
      );
      await tester.pumpWidget(scoped(page, const EdgeInsets.only(top: 32)));
      await measure(
        tester,
        size,
        null,
        horizontalSizeClass: 'regular',
        verticalSizeClass: 'regular',
        tablet: true,
      );
      expect(find.byType(UiKitView), findsOneWidget);
      expect(find.byType(LiquidGlassNavigationBar), findsNothing);
      final id = last;
      final params = views[id]!;
      expect(params['top'], isTrue);
      expect(params['glassOverflow'], 0);
      expect(params['verticalOnLeft'], isNull);
      expect((params['leadingBarActions'] as List).single['id'], 'back');
      expect((params['barActions'] as List).single['id'], 'edit');
      expect((params['tabs'] as List).first['showLabel'], isFalse);
      for (final (height, bottom) in [
        (44.0, 76.0),
        (double.nan, 76.0),
        (-1.0, 76.0),
        (45.0, 77.0),
        (64.0, 96.0),
      ]) {
        await send('topBarHeight', height);
        await tester.pumpAndSettle();
        expect(last, id);
        expect(tester.getRect(nativeBar).bottom, bottom);
        expect(
          tester.getTopLeft(find.byKey(const ValueKey('content'))).dy,
          bottom,
        );
      }
      await send('barAction', {'id': 'edit'});
      await send('tabSelected', 1);
      await send('barAction', {'id': 'back'});
      expect(calls, ['edit', '1', 'back']);
    }, variant: _ios);

    testWidgets('the adaptive iPad row leaves the heading and editor intact', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const small = Size(561, 1055), full = Size(834, 1210);
      const padding = EdgeInsets.only(top: 32, bottom: 20);
      final page = LiquidGlassAdaptiveTabScaffold(
        appBar: const LiquidGlassNavigationBar(title: 'Shelf'),
        body: const TextField(),
        tabBar: LiquidGlassTabBar(
          items: five,
          selectedIndex: 3,
          showLabels: false,
          onSelected: (_) {},
          trailingAction: LiquidGlassAction(
            id: 'search',
            label: 'Find',
            onPressed: () {},
          ),
        ),
      );
      Future<void> resize(Size size, {bool tablet = true}) async {
        tester.view.physicalSize = size;
        await tester.pumpWidget(scoped(page, padding));
        await measure(
          tester,
          size,
          null,
          horizontalSizeClass: size == small ? 'compact' : 'regular',
          verticalSizeClass: 'regular',
          tablet: tablet,
        );
      }

      await resize(small);
      expect(tester.getRect(nativeBar).bottom, small.height);
      await tester.enterText(find.byType(TextField), 'Reading list');
      final field = tester.state(find.byType(EditableText));
      await send('tabSelected', 4);
      await tester.pumpAndSettle();
      expect(find.text('Find'), findsOneWidget);
      await resize(full);
      expect(find.text('Find'), findsNothing);
      expect(tester.getRect(nativeBar), const Rect.fromLTWH(0, 0, 834, 96));
      final heading = tester.getRect(find.text('Shelf'));
      expect(heading.top, greaterThanOrEqualTo(96));
      expect(tester.getRect(find.byType(TextField)).top, 160);
      expect(views[last]!['currentIndex'], 3);
      expect(views[last]!['action'], isNotNull);
      expect(tester.state(find.byType(EditableText)), same(field));
      expect(find.text('Reading list'), findsOneWidget);
      // The keyboard hides a bottom row, never the top tabs or the heading.
      final id = last;
      tester.view.viewInsets = const FakeViewPadding(bottom: 340);
      await tester.pumpAndSettle();
      expect(last, id);
      expect(tester.getRect(nativeBar), const Rect.fromLTWH(0, 0, 834, 96));
      expect(tester.getRect(find.text('Shelf')), heading);
      await resize(small);
      expect(nativeBar, findsNothing);
      expect(find.text('Reading list'), findsOneWidget);
      await resize(full);
      expect(tester.getRect(nativeBar).top, 0);
      expect(tester.state(find.byType(EditableText)), same(field));
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      // A regular-height, regular-width phone still uses the bottom edge.
      await resize(full, tablet: false);
      expect(tester.getRect(nativeBar).bottom, full.height);
      expect(views[last]!['action'], isNotNull);
      await resize(small);
      expect(tester.getRect(nativeBar).bottom, small.height);
      expect(views[last]!['action'], isNull);
      expect(tester.state(find.byType(EditableText)), same(field));
      expect(tester.takeException(), isNull);
    }, variant: _ios);

    testWidgets('vertical placement restores system titles and closes More', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const size = Size(466, 678);
      tester.view.physicalSize = size;
      final selected = <int>[];
      final page = LiquidGlassAdaptiveTabScaffold(
        body: const Text('Page'),
        tabBar: LiquidGlassTabBar(
          items: five,
          showLabels: false,
          selectedIndex: 1,
          onSelected: selected.add,
          trailingAction: LiquidGlassAction(
            id: 'search',
            label: 'Find',
            onPressed: () {},
          ),
        ),
      );
      await tester.pumpWidget(scoped(page, const EdgeInsets.only(bottom: 34)));
      await measure(tester, size, null);
      await send('tabSelected', 4);
      await tester.pumpAndSettle();
      expect(find.text('Books'), findsOneWidget);
      await tester.pumpWidget(
        scoped(page, const EdgeInsets.only(right: 84, bottom: 34)),
      );
      await measure(tester, size, 'trailing', horizontalSizeClass: 'compact');
      expect(find.text('Books'), findsNothing);
      expect(find.byType(FallbackSelectionTrack), findsNothing);
      expect(nativeBar, findsOneWidget);
      final live = tester.widget<UiKitView>(nativeBar).creationParams! as Map;
      expect(live['currentIndex'], 1);
      expect(live['verticalOnLeft'], isFalse);
      final tabs = (live['tabs'] as List).cast<Map>();
      expect(tabs.every((tab) => tab['showLabel'] == true), isTrue);
      expect(tabs.last['label'], 'Books');
      expect((live['action'] as Map)['label'], 'Find');
      expect(selected, isEmpty);
    }, variant: _ios);

    testWidgets(
      'a host that disables vertical bars gets one shared status row',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        const content = ValueKey('page');
        const title = 'Notes';
        final page = LiquidGlassAdaptiveTabScaffold(
          appBar: LiquidGlassNavigationBar(
            title: title,
            leading: [
              LiquidGlassAction(
                id: 'history',
                label: 'History',
                sfSymbol: 'clock',
                onPressed: () {},
              ),
            ],
            actions: [
              LiquidGlassAction(
                id: 'theme',
                label: 'Theme',
                sfSymbol: 'paintpalette',
                onPressed: () {},
              ),
            ],
          ),
          body: const SafeArea(child: SizedBox.expand(key: content)),
          tabBar: LiquidGlassTabBar(
            items: _items,
            selectedIndex: 1,
            onSelected: (_) {},
          ),
        );
        final buttons = find.byWidgetPredicate(
          (widget) =>
              widget is UiKitView && widget.viewType != NativeTabBar.viewType,
        );
        // These measurements are only for an explicit host opt-out. With
        // automatic placement the same cover uses the system side bar.
        for (final (size, guide, sizeClass) in const [
          (Size(466, 678), Rect.fromLTRB(2.333, 24, 266, 72), 'compact'),
          (Size(951, 669), Rect.fromLTRB(16, 24, 807, 72), 'regular'),
        ]) {
          tester.view.physicalSize = size;
          await tester.pumpWidget(
            scoped(page, const EdgeInsets.only(top: 82, bottom: 34)),
          );
          await measure(
            tester,
            size,
            null,
            topBar: guide,
            horizontalSizeClass: sizeClass,
          );
          expect(
            tester.getRect(buttons.first),
            const Rect.fromLTWH(20, 24, 48, 48),
          );
          expect(
            tester.getRect(buttons.last),
            Rect.fromLTWH(guide.right - 48, 24, 48, 48),
          );
          final heading = tester.getRect(find.text(title));
          expect(heading.center.dy, guide.center.dy);
          if (sizeClass == 'compact') {
            expect(heading.left, 80);
          } else {
            expect(heading.center.dx, size.width / 2);
          }
          expect(
            tester.getRect(find.byKey(content)),
            Rect.fromLTRB(0, 82, size.width, size.height - 92),
          );
          expect(tester.getSize(nativeBar), Size(size.width, 92));
          expect(views[last]!['verticalOnLeft'], isNull);
          expect(views[last]!['currentIndex'], 1);
          expect(find.byType(FallbackSelectionTrack), findsNothing);
        }
        const cover = Size(466, 678);
        tester.view.physicalSize = cover;
        await tester.pumpWidget(
          scoped(page, const EdgeInsets.only(right: 84, bottom: 34)),
        );
        await measure(
          tester,
          cover,
          'trailing',
          topBar: const Rect.fromLTRB(2.333, 24, 382, 72),
          horizontalSizeClass: 'compact',
        );
        expect(buttons, findsNothing);
        expect(views[last]!['verticalOnLeft'], isFalse);
        expect(
          (views[last]!['leadingBarActions'] as List).single['id'],
          'history',
        );
        expect((views[last]!['barActions'] as List).single['id'], 'theme');
        expect(views[last]!['currentIndex'], 1);
        expect(
          tester.getRect(nativeBar),
          const Rect.fromLTRB(382, 0, 466, 678),
        );
        expect(
          tester.getRect(find.byKey(content)),
          const Rect.fromLTRB(0, 82, 382, 644),
        );
        expect(find.byType(FallbackSelectionTrack), findsNothing);
      },
      variant: _ios,
    );

    testWidgets(
      'a vertical bar leaves a leading title in the top guide and reserves the side once',
      (tester) async {
        const size = Size(951, 669);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.reset);
        const body = ValueKey('safe-page');
        for (final direction in TextDirection.values) {
          await tester.pumpWidget(
            scoped(
              Directionality(
                textDirection: direction,
                child: LiquidGlassAdaptiveTabScaffold(
                  appBar: const LiquidGlassNavigationBar(title: 'Notes'),
                  body: const SafeArea(child: SizedBox.expand(key: body)),
                  tabBar: LiquidGlassTabBar(
                    items: _items,
                    selectedIndex: 0,
                    onSelected: (_) {},
                  ),
                ),
              ),
              const EdgeInsets.only(right: 84, bottom: 34),
            ),
          );
          await measure(
            tester,
            size,
            'trailing',
            topBar: const Rect.fromLTWH(16, 24, 851, 48),
          );
          final title = tester.getRect(find.text('Notes'));
          expect(title.center.dy, 48);
          if (direction == TextDirection.ltr) {
            expect(title.left, 20);
          } else {
            expect(title.right, 867);
          }
          expect(
            tester.getRect(find.byKey(body)),
            const Rect.fromLTRB(0, 82, 867, 635),
          );
          expect(
            tester.getRect(nativeBar),
            const Rect.fromLTWH(867, 0, 84, 669),
          );
          expect(views[last]!['verticalOnLeft'], isFalse);
        }
      },
      variant: _ios,
    );

    testWidgets(
      'a guided long title and text actions stay clear of an active fold in either direction',
      (tester) async {
        const size = Size(951, 669);
        const bar = Rect.fromLTWH(16, 24, 851, 48);
        const gap = Rect.fromLTWH(455.5, 0, 40, 669);
        const title = 'Field notes from the northwestern coast on a winter day';
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.reset);
        final trays = find.byWidgetPredicate(
          (widget) =>
              widget is UiKitView && widget.viewType != NativeTabBar.viewType,
        );
        for (final direction in TextDirection.values) {
          await tester.pumpWidget(
            scoped(
              Directionality(
                textDirection: direction,
                child: LiquidGlassAdaptiveTabScaffold(
                  appBar: LiquidGlassNavigationBar(
                    title: title,
                    subtitle: 'Archive',
                    leading: [
                      LiquidGlassAction(
                        id: 'cancel',
                        label: 'Cancel',
                        onPressed: () {},
                      ),
                    ],
                    actions: [
                      LiquidGlassAction(
                        id: 'save',
                        label: 'Save',
                        onPressed: () {},
                      ),
                    ],
                  ),
                  body: const SizedBox.expand(),
                  tabBar: LiquidGlassTabBar(
                    items: _items,
                    selectedIndex: 0,
                    onSelected: (_) {},
                  ),
                ),
              ),
              const EdgeInsets.only(right: 84, bottom: 34),
            ),
          );
          await measure(tester, size, 'trailing', topBar: bar, fold: gap);
          final before = tester.getRect(trays.first);
          final after = tester.getRect(trays.last);
          final heading = tester.getRect(find.text(title));
          expect(before.height, 48);
          expect(after.height, 48);
          expect(heading.overlaps(gap), isFalse);
          expect(tester.getRect(find.text('Archive')).overlaps(gap), isFalse);
          if (direction == TextDirection.ltr) {
            expect(heading.left, greaterThan(before.right));
            expect(heading.right, lessThanOrEqualTo(gap.left));
            expect(after.left, greaterThanOrEqualTo(gap.right));
          } else {
            expect(heading.right, lessThan(before.left));
            expect(heading.left, greaterThanOrEqualTo(gap.right));
            expect(after.right, lessThanOrEqualTo(gap.left));
          }
          await measure(tester, size, 'trailing', topBar: bar);
          expect(
            tester.getRect(find.text(title)).width,
            greaterThan(heading.width),
          );
          expect(tester.takeException(), isNull);
        }
      },
      variant: _ios,
    );

    for (final adaptive in [false, true]) {
      testWidgets(
        'native tabs move bottom → side → bottom with live geometry (adaptive: $adaptive)',
        (tester) async {
          const cover = Size(466, 678);
          const portrait = Size(669, 951);
          addTearDown(tester.view.reset);
          tester.view.devicePixelRatio = 1;
          var selected = 0;
          final choices = <int>[];
          const field = TextField();
          const bodyKey = ValueKey('content');
          Widget app(EdgeInsets padding) => scoped(
            StatefulBuilder(
              builder: (context, setState) {
                final tabs = LiquidGlassTabBar(
                  items: _items,
                  selectedIndex: selected,
                  onSelected: (index) => setState(() {
                    choices.add(index);
                    selected = index;
                  }),
                );
                const body = SafeArea(
                  child: Center(key: bodyKey, child: field),
                );
                return adaptive
                    ? LiquidGlassAdaptiveTabScaffold(body: body, tabBar: tabs)
                    : Scaffold(body: body, bottomNavigationBar: tabs);
              },
            ),
            padding,
          );
          tester.view.physicalSize = cover;
          await tester.pumpWidget(
            app(const EdgeInsets.only(right: 84, bottom: 34)),
          );
          await measure(tester, cover, 'trailing');
          expect(
            tester.getRect(nativeBar),
            const Rect.fromLTWH(382, 0, 84, 678),
          );
          expect(
            tester.getRect(find.byKey(bodyKey)),
            const Rect.fromLTWH(0, 0, 382, 644),
          );
          expect(views[last]!['glassOverflow'], 0);
          expect(views[last]!['verticalOnLeft'], isFalse);
          expect(find.byType(FallbackSelectionTrack), findsNothing);
          final viewer = last;
          final context = tester.element(find.byKey(bodyKey));
          showDialog<void>(
            context: context,
            builder: (_) => const AlertDialog(title: Text('Cover')),
          );
          await tester.pumpAndSettle();
          expect(
            (sent(viewer, 'setSuppressed').last as Map)['suppressed'],
            isTrue,
          );
          await send('tabSelected', 2);
          await tester.pump();
          expect(choices, isEmpty);
          expect(find.byType(FallbackSelectionTrack), findsNothing);
          Navigator.of(context).pop();
          await tester.pumpAndSettle();
          expect(last, viewer);
          expect(
            (sent(viewer, 'setSuppressed').last as Map)['suppressed'],
            isFalse,
          );
          await tester.enterText(find.byType(TextField), 'Keep my draft');
          final editor = tester.state(find.byType(EditableText));
          for (final index in [1, 2, 0, 2]) {
            await send('tabSelected', index);
            await tester.pump();
          }
          expect(choices, [1, 2, 0, 2]);
          tester.view.physicalSize = portrait;
          await tester.pumpWidget(app(EdgeInsets.zero));
          await measure(tester, portrait, null);
          expect(
            tester.getRect(nativeBar),
            const Rect.fromLTWH(0, 859, 669, 92),
          );
          expect(tester.getSize(find.byKey(bodyKey)).width, 669);
          expect(views[last]!['currentIndex'], 2);
          expect(views[last]!['glassOverflow'], NativeTabBar.glassOverflow);
          expect(views[last]!.containsKey('verticalOnLeft'), isFalse);
          expect(tester.state(find.byType(EditableText)), same(editor));
          expect(find.text('Keep my draft'), findsOneWidget);
          expect(find.byType(FallbackSelectionTrack), findsNothing);
          await tester.pumpWidget(app(const EdgeInsets.only(left: 72)));
          await measure(tester, portrait, 'leading');
          expect(tester.getRect(nativeBar), const Rect.fromLTWH(0, 0, 72, 951));
          expect(views[last]!['verticalOnLeft'], isTrue);
          await measure(tester, portrait, null);
          expect(tester.getSize(nativeBar).height, 92);
          expect(find.byType(FallbackSelectionTrack), findsNothing);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
          expect(nativeBar, findsNothing);
        },
        variant: _ios,
      );
    }

    testWidgets(
      'both navigation groups reach the vertical controller with their own menus',
      (tester) async {
        const size = Size(951, 669);
        addTearDown(tester.view.reset);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        const padding = EdgeInsets.only(right: 84);
        final received = <String>[];
        Widget app(bool show) => scoped(
          LiquidGlassAdaptiveTabScaffold(
            appBar: show
                ? LiquidGlassNavigationBar(
                    title: 'Notes',
                    leading: [
                      LiquidGlassAction(
                        id: 'back',
                        label: 'Back',
                        sfSymbol: 'chevron.backward',
                        onPressed: () => received.add('back'),
                      ),
                      LiquidGlassAction(
                        id: 'folder',
                        label: 'Folder',
                        sfSymbol: 'folder',
                        menu: LiquidGlassNavigationMenu(
                          items: const [
                            LiquidGlassMenuItem(label: 'All', value: 'all'),
                          ],
                          onSelected: received.add,
                        ),
                      ),
                    ],
                    actions: [
                      LiquidGlassAction(
                        id: 'history',
                        label: 'History',
                        sfSymbol: 'clock',
                        badge: '2',
                        onPressed: () => received.add('history'),
                      ),
                      LiquidGlassAction(
                        id: 'theme',
                        label: 'Theme',
                        sfSymbol: 'paintpalette',
                        menu: LiquidGlassNavigationMenu(
                          items: const [
                            LiquidGlassMenuItem(label: 'Dark', value: 'dark'),
                          ],
                          onSelected: received.add,
                        ),
                      ),
                    ],
                  )
                : null,
            tabBar: LiquidGlassTabBar(
              items: _items,
              selectedIndex: 0,
              onSelected: (_) {},
            ),
            body: const SizedBox.expand(),
          ),
          padding,
        );
        await tester.pumpWidget(app(false));
        await measure(tester, size, 'trailing');
        await tester.pumpWidget(app(true));
        await tester.pumpAndSettle();
        final id = last;
        final leading = views[id]!['leadingBarActions'] as List;
        expect(leading.map((a) => a['id']), ['back', 'folder']);
        final actions = views[id]!['barActions'] as List;
        expect(actions.map((a) => a['id']), ['history', 'theme']);
        expect(actions.first['badge'], '2');
        expect(find.byType(UiKitView), findsOneWidget);
        expect(find.byType(FallbackSelectionTrack), findsNothing);
        await send('barAction', {'id': 'back'});
        await send('barAction', {'id': 'folder', 'selection': 0});
        await send('barAction', {'id': 'history'});
        await send('barAction', {'id': 'theme', 'selection': 0});
        await send('barAction', {'id': 'theme', 'selection': 999});
        await tester.pumpWidget(app(true));
        await tester.pumpAndSettle();
        expect(last, id);
        expect(received, ['back', 'all', 'history', 'dark']);
        try {
          binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
          await send('barAction', {'id': 'back'});
          await send('barAction', {'id': 'folder', 'selection': 0});
          await send('barAction', {'id': 'history'});
          await send('barAction', {'id': 'theme', 'selection': 0});
          expect(received, ['back', 'all', 'history', 'dark']);
        } finally {
          binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        }
      },
      variant: _ios,
    );

    testWidgets(
      'a leading-only group moves with the bar and leaves text in the heading',
      (tester) async {
        const size = Size(466, 678);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.reset);
        final calls = <String>[];
        Widget app({bool text = false, String badge = '1'}) => scoped(
          LiquidGlassAdaptiveTabScaffold(
            appBar: LiquidGlassNavigationBar(
              title: '',
              leading: [
                LiquidGlassAction(
                  id: 'back',
                  label: 'Back',
                  sfSymbol: 'chevron.backward',
                  badge: badge,
                  onPressed: () => calls.add('back $text'),
                ),
                if (text)
                  LiquidGlassAction(
                    id: 'cancel',
                    label: 'Cancel',
                    onPressed: () => calls.add('cancel'),
                  ),
              ],
            ),
            body: const TextField(),
            tabBar: LiquidGlassTabBar(
              items: _items,
              selectedIndex: 1,
              onSelected: (_) {},
            ),
          ),
          const EdgeInsets.only(right: 84),
        );
        final heading = find.byType(LiquidGlassNavigationBar);
        await tester.pumpWidget(app());
        await measure(tester, size, 'trailing');
        final initial = last;
        expect(heading, findsNothing);
        expect(views[initial]!['barActions'], isEmpty);
        expect(
          (views[initial]!['leadingBarActions'] as List).single['id'],
          'back',
        );
        await send('barAction', {'id': 'back'});
        await tester.pumpWidget(app(text: true));
        await tester.pumpAndSettle();
        expect(last, initial);
        expect(
          tester.widget<LiquidGlassNavigationBar>(heading).leading.single.id,
          'cancel',
        );
        await send('barAction', {'id': 'cancel'});
        await send('barAction', {'id': 'back'});
        expect(calls, ['back false', 'back true']);
        await tester.pumpWidget(app(text: true, badge: '2'));
        await tester.pumpAndSettle();
        expect(last, isNot(initial));
        expect(
          (views[last]!['leadingBarActions'] as List).single['badge'],
          '2',
        );
        await measure(tester, size, null);
        expect(
          tester
              .widget<LiquidGlassNavigationBar>(heading)
              .leading
              .map((a) => a.id),
          ['back', 'cancel'],
        );
        expect(views[last]!.containsKey('leadingBarActions'), isFalse);
        expect(views[last]!.containsKey('barActions'), isFalse);
        expect(views[last]!['currentIndex'], 1);
      },
      variant: _ios,
    );

    testWidgets(
      'icon actions leave an empty heading; text and custom holds keep it',
      (tester) async {
        const size = Size(466, 678);
        addTearDown(tester.view.reset);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        final received = <String>[];
        Widget page({required bool mixed}) => scoped(
          LiquidGlassAdaptiveTabScaffold(
            appBar: LiquidGlassNavigationBar(
              title: '',
              actions: [
                if (mixed) ...[
                  LiquidGlassAction(
                    id: 'edit',
                    label: 'Edit',
                    onPressed: () {},
                  ),
                  LiquidGlassAction(
                    id: 'hold',
                    label: 'Hold',
                    sfSymbol: 'star',
                    onLongPress: () {},
                  ),
                ],
                LiquidGlassAction(
                  id: 'save',
                  label: 'Save',
                  sfSymbol: 'tray',
                  onPressed: () => received.add(mixed ? 'new' : 'old'),
                ),
              ],
            ),
            tabBar: LiquidGlassTabBar(
              items: _items,
              selectedIndex: 0,
              onSelected: (_) {},
              trailingAction: LiquidGlassAction(
                id: 'find',
                label: 'Find',
                onPressed: () => received.add('find'),
              ),
            ),
            body: const TextField(),
          ),
          const EdgeInsets.only(right: 84),
        );
        await tester.pumpWidget(page(mixed: false));
        await measure(tester, size, 'trailing');
        final id = last;
        final editor = tester.state(find.byType(EditableText));
        expect(find.byType(LiquidGlassNavigationBar), findsNothing);
        expect(views[id]!['action'], containsPair('symbol', 'magnifyingglass'));
        await send('barAction', {'id': 'save'});
        await tester.pumpWidget(page(mixed: true));
        await tester.pumpAndSettle();
        final bar = tester.widget<LiquidGlassNavigationBar>(
          find.byType(LiquidGlassNavigationBar),
        );
        expect(bar.actions.map((a) => a.id), ['edit', 'hold']);
        expect((views[last]!['barActions'] as List).single['id'], 'save');
        expect(last, id);
        expect(tester.state(find.byType(EditableText)), same(editor));
        await send('barAction', {'id': 'hold'});
        await send('barAction', {'id': 'save'});
        await send('actionPressed');
        expect(received, ['old', 'new', 'find']);
      },
      variant: _ios,
    );
  });
}
