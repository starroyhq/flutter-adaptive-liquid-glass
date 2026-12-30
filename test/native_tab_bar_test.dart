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
  final views = <int, Map<Object?, Object?>>{};
  final calls = <int, List<MethodCall>>{};
  late int last;

  setUp(() {
    views.clear();
    calls.clear();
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
    // A 72-point bar below a 20-point band for its glass.
    expect(tester.getSize(find.byType(UiKitView)).height, 92);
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

  testWidgets('a tab without a symbol sends its glyphs as bitmaps', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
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
    for (var i = 0; i < 50 && find.byType(UiKitView).evaluate().isEmpty; ++i) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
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

    Future<void> measure(WidgetTester tester, Size size, String? edge) async {
      await binding.defaultBinaryMessenger.handlePlatformMessage(
        channel.name,
        const StandardMethodCodec().encodeSuccessEnvelope({
          'width': size.width,
          'height': size.height,
          'verticalBarEdge': edge,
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
          expect(views[last]!['glassOverflow'], 20);
          expect(tester.state(find.byType(EditableText)), same(editor));
          expect(find.text('Keep my draft'), findsOneWidget);
          expect(find.byType(FallbackSelectionTrack), findsNothing);
          await tester.pumpWidget(app(const EdgeInsets.only(left: 72)));
          await measure(tester, portrait, 'leading');
          expect(tester.getRect(nativeBar), const Rect.fromLTWH(0, 0, 72, 951));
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
      'the vertical controller receives native actions, badges and menus',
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
        final actions = views[id]!['barActions'] as List;
        expect(actions.map((a) => a['id']), ['history', 'theme']);
        expect(actions.first['badge'], '2');
        expect(find.byType(UiKitView), findsOneWidget);
        expect(find.byType(FallbackSelectionTrack), findsNothing);
        await send('barAction', {'id': 'history'});
        await send('barAction', {'id': 'theme', 'selection': 0});
        await send('barAction', {'id': 'theme', 'selection': 999});
        await tester.pumpWidget(app(true));
        await tester.pumpAndSettle();
        expect(last, id);
        expect(received, ['history', 'dark']);
        try {
          binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
          await send('barAction', {'id': 'history'});
          await send('barAction', {'id': 'theme', 'selection': 0});
          expect(received, ['history', 'dark']);
        } finally {
          binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        }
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
