import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_adaptive_liquid_glass/flutter_adaptive_liquid_glass.dart';
import 'package:flutter_adaptive_liquid_glass/src/native_capsule.dart';
import 'package:flutter_adaptive_liquid_glass/src/native_visibility.dart';
import 'package:flutter_test/flutter_test.dart';

class _NativeTheme extends LiquidGlassThemeData {
  const _NativeTheme();

  @override
  LiquidGlassMode resolve({
    required bool nativeAvailable,
    bool highContrast = false,
    bool disableAnimations = false,
  }) => LiquidGlassMode.native;
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <int, List<MethodCall>>{};
  final params = <int, Map>{};
  final viewIds = <int>[];
  var intrinsicWidth = 44.0;

  setUp(() {
    calls.clear();
    params.clear();
    viewIds.clear();
    intrinsicWidth = 44;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform_views,
      (call) async {
        if (call.method == 'create') {
          final args = call.arguments as Map;
          final viewId = args['id'] as int;
          viewIds.add(viewId);
          params[viewId] =
              const StandardMessageCodec().decodeMessage(
                    ByteData.sublistView(args['params'] as Uint8List),
                  )
                  as Map;
          calls[viewId] = [];
          binding.defaultBinaryMessenger.setMockMethodCallHandler(
            MethodChannel('flutter_adaptive_liquid_glass/capsule/$viewId'),
            (call) async {
              calls[viewId]!.add(call);
              return call.method == 'intrinsicSize'
                  ? {'width': intrinsicWidth}
                  : null;
            },
          );
        }
        return null;
      },
    );
  });

  tearDown(() {
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform_views,
      null,
    );
    for (final viewId in calls.keys) {
      binding.defaultBinaryMessenger.setMockMethodCallHandler(
        MethodChannel('flutter_adaptive_liquid_glass/capsule/$viewId'),
        null,
      );
    }
  });

  int epoch(int viewId) =>
      (calls[viewId]!
                  .lastWhere(
                    (call) =>
                        call.method == 'setSuppressed' ||
                        call.method == 'update',
                  )
                  .arguments
              as Map)['epoch']
          as int;

  List<Map> updates(int viewId) => [
    for (final call in calls[viewId]!)
      if (call.method == 'update') call.arguments as Map,
  ];

  Map lastSuppressed(int viewId) =>
      calls[viewId]!
              .lastWhere((call) => call.method == 'setSuppressed')
              .arguments
          as Map;

  Future<void> event(
    String method,
    String action, {
    required int viewId,
    int? eventEpoch,
    int sequence = 1,
    int? menuRevision,
    int? itemId,
  }) async {
    await binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter_adaptive_liquid_glass/capsule/$viewId',
      const StandardMethodCodec().encodeMethodCall(
        MethodCall(method, {
          'id': action,
          'epoch': eventEpoch ?? epoch(viewId),
          'sequence': sequence,
          'revision': ?menuRevision,
          'itemId': ?itemId,
        }),
      ),
      (_) {},
    );
  }

  Widget bar({
    String title = 'Components',
    String? subtitle,
    List<LiquidGlassAction>? leading,
    List<LiquidGlassAction>? actions,
    double width = 420,
    double textScale = 1,
    Brightness brightness = Brightness.light,
    Color tint = Colors.blue,
    TextDirection direction = TextDirection.ltr,
    TargetPlatform platform = TargetPlatform.iOS,
  }) => MediaQuery(
    data: MediaQueryData(
      size: Size(width, 844),
      textScaler: TextScaler.linear(textScale),
    ),
    child: MaterialApp(
      theme: ThemeData(
        brightness: brightness,
        platform: platform,
        colorSchemeSeed: tint,
      ),
      home: Directionality(
        textDirection: direction,
        child: LiquidGlassTheme(
          data: const _NativeTheme(),
          child: Scaffold(
            appBar: LiquidGlassNavigationBar(
              title: title,
              subtitle: subtitle,
              leading:
                  leading ??
                  [
                    LiquidGlassAction(
                      id: 'back',
                      label: 'Back',
                      sfSymbol: 'chevron.backward',
                      onPressed: () {},
                    ),
                  ],
              actions:
                  actions ??
                  [
                    LiquidGlassAction(
                      id: 'theme',
                      label: 'Toggle theme',
                      icon: Icons.brightness_6,
                      sfSymbol: 'circle.lefthalf.filled',
                      onPressed: () {},
                    ),
                  ],
            ),
          ),
        ),
      ),
    ),
  );

  testWidgets(
    'Flutter lays the bar out inside system margins around 44pt native glass capsules',
    (tester) async {
      addTearDown(tester.view.reset);
      for (final (width, expectedMargin) in [(420.0, 20.0), (390.0, 16.0)]) {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(
          bar(
            width: width,
            subtitle: 'Synthetic workspace',
            actions: [
              LiquidGlassAction(
                id: 'theme',
                label: 'Toggle theme',
                sfSymbol: 'circle.lefthalf.filled',
                onPressed: () {},
              ),
              LiquidGlassAction(
                id: 'more',
                label: 'More',
                sfSymbol: 'ellipsis',
                onPressed: () {},
              ),
            ],
          ),
        );
        await tester.pump();
        final views = tester.widgetList<UiKitView>(find.byType(UiKitView));
        expect(views, hasLength(2));
        for (final view in views) {
          expect(view.viewType, 'flutter_adaptive_liquid_glass/capsule');
        }
        expect(viewIds, hasLength(2));
        final capsules = viewIds.map((id) => params[id]!).toList();
        expect(capsules.first['bar'], isTrue);
        expect(capsules.first['grouped'], isFalse);
        expect(capsules.first['standaloneIcon'], isTrue);
        expect(capsules.last['bar'], isTrue);
        expect(capsules.last['grouped'], isTrue);
        expect(capsules.last['standaloneIcon'], isFalse);

        final leadingRect = tester.getRect(find.byType(NativeCapsule).first);
        final trailingRect = tester.getRect(find.byType(NativeCapsule).last);
        expect(leadingRect.left, expectedMargin);
        expect(leadingRect.size, const Size(44, 44));
        expect(width - trailingRect.right, expectedMargin);
        expect(trailingRect.height, 44);
        expect(tester.getCenter(find.text('Components')).dx, width / 2);
        expect(
          tester.getCenter(find.text('Synthetic workspace')).dx,
          width / 2,
        );
        expect(
          tester.getRect(find.byType(LiquidGlassNavigationBar)).height,
          64,
        );
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  for (final direction in TextDirection.values) {
    testWidgets(
      'a plain Scaffold aligns its cover title and keeps both trays inside the app bar ($direction)',
      (tester) async {
        const channel = MethodChannel(
          'flutter_adaptive_liquid_glass/window-geometry',
        );
        final messenger = binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(channel, (_) async => null);
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(466, 678);
        tester.view.padding = tester.view.viewPadding = const FakeViewPadding(
          right: 84,
          bottom: 34,
        );
        addTearDown(tester.view.reset);
        Widget page({bool buttons = false}) => MaterialApp(
          builder: (_, child) => LiquidGlassWindowGeometryScope(child: child!),
          home: Directionality(
            textDirection: direction,
            child: LiquidGlassTheme(
              data: const _NativeTheme(),
              child: Scaffold(
                appBar: LiquidGlassNavigationBar(
                  title: 'Notes',
                  leading: [
                    if (buttons)
                      const LiquidGlassAction(
                        id: 'back',
                        label: 'Back',
                        sfSymbol: 'chevron.backward',
                      ),
                  ],
                  actions: [
                    if (buttons)
                      const LiquidGlassAction(
                        id: 'more',
                        label: 'More',
                        sfSymbol: 'ellipsis',
                      ),
                  ],
                ),
                body: const Text('Page'),
              ),
            ),
          ),
        );
        await tester.pumpWidget(page());
        await messenger.handlePlatformMessage(
          channel.name,
          const StandardMethodCodec().encodeSuccessEnvelope({
            'width': 466,
            'height': 678,
            'verticalBarEdge': 'trailing',
            'topBarFrame': {
              'x': 2.333,
              'y': 24,
              'width': 379.667,
              'height': 48,
            },
          }),
          (_) {},
        );
        await tester.pumpAndSettle();
        final title = find.text('Notes');
        final heading = tester.getRect(title);
        expect(heading.center.dy, 48);
        if (direction == TextDirection.ltr) {
          expect(heading.left, 20);
        } else {
          expect(heading.right, 382);
        }
        expect(tester.getTopLeft(find.text('Page')).dy, 64);
        await tester.pumpWidget(page(buttons: true));
        await tester.pumpAndSettle();
        final trays = find.byType(UiKitView);
        expect(trays, findsNWidgets(2));
        for (final tray in [trays.first, trays.last]) {
          final rect = tester.getRect(tray);
          expect(rect.size, const Size.square(48));
          expect(rect.center.dy, tester.getCenter(title).dy);
          expect(rect.bottom, lessThanOrEqualTo(64));
          expect(rect.right, lessThanOrEqualTo(382));
          expect(rect.overlaps(tester.getRect(title)), isFalse);
        }
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'the top guide shares the status row without displacing the title ($direction)',
      (tester) async {
        const channel = MethodChannel(
          'flutter_adaptive_liquid_glass/window-geometry',
        );
        final messenger = binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(channel, (_) async => null);
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(669, 951);
        tester.view.padding = tester.view.viewPadding = const FakeViewPadding(
          top: 82,
        );
        addTearDown(tester.view.reset);
        const bodyKey = ValueKey('notes-body');
        final taps = <String>[];
        LiquidGlassAction item(String id) => LiquidGlassAction(
          id: id,
          label: id,
          sfSymbol: 'star',
          onPressed: () => taps.add(id),
        );
        Widget page(String title) => MaterialApp(
          builder: (_, child) => LiquidGlassWindowGeometryScope(child: child!),
          home: Directionality(
            textDirection: direction,
            child: LiquidGlassTheme(
              data: const _NativeTheme(),
              child: Scaffold(
                appBar: LiquidGlassNavigationBar(
                  title: title,
                  leading: [item('history')],
                  actions: [item('theme')],
                ),
                body: const SizedBox.expand(key: bodyKey),
              ),
            ),
          ),
        );
        Future<void> guide(double y, double width) async {
          await messenger.handlePlatformMessage(
            channel.name,
            const StandardMethodCodec().encodeSuccessEnvelope({
              'width': 669,
              'height': 951,
              'topBarFrame': {'x': 16, 'y': y, 'width': width, 'height': 48},
            }),
            (_) {},
          );
          await tester.pumpAndSettle();
        }

        await tester.pumpWidget(page('Notes'));
        await guide(82, 637);
        final buttons = find.byType(UiKitView);
        final body = find.byKey(bodyKey);
        expect(tester.getRect(body).top, 146);
        expect(tester.getSize(buttons.first), const Size.square(44));
        await guide(24, 509);
        final ltr = direction == TextDirection.ltr;
        final left = ltr ? buttons.first : buttons.last;
        final right = ltr ? buttons.last : buttons.first;
        expect(tester.getRect(left), const Rect.fromLTWH(20, 24, 48, 48));
        expect(tester.getRect(right), const Rect.fromLTWH(477, 24, 48, 48));
        expect(tester.getCenter(find.text('Notes')), const Offset(334.5, 48));
        expect(tester.getRect(body).top, 82);
        expect(tester.getSize(body).width, 669);
        for (final id in viewIds.reversed.take(2)) {
          expect(params[id]!['barHeight'], 48);
          final action = (params[id]!['items'] as List).single['id'] as String;
          await event('pressed', action, viewId: id);
        }
        expect(taps, unorderedEquals(['history', 'theme']));
        // A status change can move just the guide, without resizing the view.
        await guide(24, 480);
        expect(tester.getRect(right).right, 496);
        expect(tester.getCenter(find.text('Notes')).dx, 334.5);
        const longTitle =
            'A very long title that cannot fit between both action groups';
        await tester.pumpWidget(page(longTitle));
        final title = tester.getRect(find.text(longTitle));
        expect(title.left, greaterThan(tester.getRect(left).right));
        expect(title.right, lessThan(tester.getRect(right).left));
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'a menu tray scrolls when crowded and restores native drag selection when it fits ($direction)',
      (tester) async {
        addTearDown(tester.view.reset);
        tester.view.devicePixelRatio = 1;
        final items = [
          for (var i = 0; i < 4; i++)
            LiquidGlassAction(
              id: 'item-$i',
              label: 'Item $i',
              sfSymbol: 'plus',
              onPressed: () {},
            ),
          LiquidGlassAction(
            id: 'menu',
            label: 'More',
            sfSymbol: 'ellipsis',
            menu: LiquidGlassNavigationMenu(
              items: const [LiquidGlassMenuItem(value: 'save', label: 'Save')],
              onSelected: (_) {},
            ),
          ),
        ];
        Future<void> resize(double width) async {
          tester.view.physicalSize = Size(width, 844);
          await tester.pumpWidget(
            bar(
              leading: const [],
              actions: items,
              width: width,
              direction: direction,
            ),
          );
          await tester.pumpAndSettle();
        }

        Iterable<Type> recognizers() => tester
            .widget<UiKitView>(find.byType(UiKitView))
            .gestureRecognizers!
            .map((factory) => factory.type);
        await resize(600);
        expect(recognizers(), [EagerGestureRecognizer]);
        await resize(390);
        expect(recognizers(), contains(TapGestureRecognizer));
        expect(recognizers(), isNot(contains(EagerGestureRecognizer)));
        final scroll = find.descendant(
          of: find.byType(LiquidGlassNavigationBar),
          matching: find.byType(Scrollable),
        );
        final position = tester.state<ScrollableState>(scroll).position;
        expect(position.maxScrollExtent, greaterThan(44));
        final sign = direction == TextDirection.ltr ? 1.0 : -1.0;
        await tester.dragFrom(
          tester.getCenter(scroll) + Offset(50 * sign, 0),
          Offset(-130 * sign, 0),
        );
        await tester.pumpAndSettle();
        expect(position.pixels, closeTo(position.maxScrollExtent, .5));
        await resize(600);
        expect(recognizers(), [EagerGestureRecognizer]);
        expect(viewIds, hasLength(1));
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  }

  testWidgets(
    'the measured native menu width also participates in scroll arbitration',
    (tester) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      intrinsicWidth = 236;
      await tester.pumpWidget(
        bar(
          width: 390,
          leading: const [],
          actions: [
            LiquidGlassAction(
              id: 'menu',
              label: 'Sort',
              menu: LiquidGlassNavigationMenu(
                items: const [
                  LiquidGlassMenuItem(value: 'date', label: 'Date'),
                ],
                onSelected: (_) {},
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      final view = tester.widget<UiKitView>(find.byType(UiKitView));
      expect(tester.getSize(find.byType(UiKitView)).width, 236);
      expect(
        view.gestureRecognizers!.map((factory) => factory.type),
        contains(TapGestureRecognizer),
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'the stand-in for a covered 44-point action group fits the native bounds',
    (tester) async {
      for (final badge in <String?>[null, '8']) {
        await tester.pumpWidget(
          bar(
            leading: const [],
            actions: [
              for (var i = 0; i < 2; i++)
                LiquidGlassAction(
                  id: 'a$i',
                  label: 'Action $i',
                  icon: Icons.edit,
                  sfSymbol: 'pencil',
                  badge: badge,
                  onPressed: () {},
                ),
            ],
          ),
        );
        await tester.pumpAndSettle();
        final native = tester.getRect(find.byType(UiKitView));
        expect(native.size, const Size(96, 44));
        final route = ModalRoute.of(
          tester.element(find.byType(LiquidGlassNavigationBar)),
        )!;
        final token = Object();
        try {
          nativeRouteCoverage.retain(token, [route]);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final surface = find.byType(LiquidGlassSurface);
          expect(surface, findsOneWidget);
          expect(
            tester.getTopLeft(surface).dx,
            greaterThanOrEqualTo(native.left - .1),
          );
          expect(
            tester.getBottomRight(surface).dx,
            lessThanOrEqualTo(native.right + .1),
          );
          expect(
            tester.getBottomRight(surface).dy,
            lessThanOrEqualTo(native.bottom + .1),
          );
        } finally {
          nativeRouteCoverage.release(token);
          await tester.pumpAndSettle();
        }
        expect(find.byType(LiquidGlassSurface), findsNothing);
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'ordered sides, in-place badge updates and per-item menus use native bar capsules',
    (tester) async {
      final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+a42sAAAAASUVORK5CYII=',
      );
      final selections = <String>[];
      Widget grouped({String? badge, String itemLabel = 'Rename'}) => bar(
        leading: [
          LiquidGlassAction(
            id: 'inbox',
            label: 'Inbox',
            iconPng: png,
            badge: badge,
            onPressed: () {},
          ),
          LiquidGlassAction(
            id: 'edit',
            label: 'Edit',
            menu: LiquidGlassNavigationMenu(
              items: [
                LiquidGlassMenuItem(
                  value: 'rename',
                  label: itemLabel,
                  sfSymbol: 'pencil',
                ),
              ],
              onSelected: (value) => selections.add('edit/$value'),
            ),
          ),
        ],
        actions: [
          LiquidGlassAction(
            id: 'share',
            label: 'Share',
            menu: LiquidGlassNavigationMenu(
              items: const [LiquidGlassMenuItem(value: 'copy', label: 'Copy')],
              onSelected: (value) => selections.add('share/$value'),
            ),
          ),
          const LiquidGlassAction(id: 'sync', label: 'Sync'),
        ],
      );

      await tester.pumpWidget(grouped(badge: '3'));
      await tester.pumpAndSettle();
      expect(viewIds, hasLength(2));
      final leadingView = viewIds.first;
      final trailingView = viewIds.last;
      final originalLeadingEpoch = epoch(leadingView);

      Map initialItem(int viewId, int index) =>
          (params[viewId]!['items'] as List)[index] as Map;
      Map updatedItem(int viewId, int index) =>
          (updates(viewId).last['items'] as List)[index] as Map;
      Map menuOf(int viewId, int index) =>
          ((updates(viewId).last['items'] as List)[index] as Map)['menu']
              as Map;

      expect((params[leadingView]!['items'] as List).map((row) => row['id']), [
        'inbox',
        'edit',
      ]);
      expect((params[trailingView]!['items'] as List).map((row) => row['id']), [
        'share',
        'sync',
      ]);
      expect(initialItem(leadingView, 0)['badge'], '3');
      expect(initialItem(leadingView, 0)['png'], png);
      expect(initialItem(leadingView, 0)['template'], false);
      expect(
        (menuOf(leadingView, 1)['items'] as List).single['symbol'],
        'pencil',
      );
      final editRevision = menuOf(leadingView, 1)['revision'] as int;
      final shareRevision = menuOf(trailingView, 0)['revision'] as int;

      await tester.pumpWidget(grouped(badge: '8'));
      await tester.pumpAndSettle();
      expect(viewIds, [leadingView, trailingView]);
      expect(updatedItem(leadingView, 0)['badge'], '8');
      expect(epoch(leadingView), originalLeadingEpoch);

      await event(
        'menuSelected',
        'edit',
        viewId: leadingView,
        menuRevision: editRevision,
        itemId: 0,
      );
      await event(
        'menuSelected',
        'edit',
        viewId: leadingView,
        menuRevision: editRevision,
        itemId: 0,
      );
      await event(
        'menuSelected',
        'share',
        viewId: trailingView,
        menuRevision: shareRevision,
        itemId: 0,
        sequence: 1,
      );
      expect(selections, ['edit/rename', 'share/copy']);

      await tester.pumpWidget(grouped(itemLabel: 'Rename file'));
      await tester.pumpAndSettle();
      expect(viewIds, [leadingView, trailingView]);
      expect(updatedItem(leadingView, 0)['badge'], isNull);
      expect(epoch(leadingView), greaterThan(originalLeadingEpoch));
      expect(menuOf(leadingView, 1)['revision'], isNot(editRevision));
      await event(
        'menuSelected',
        'edit',
        viewId: leadingView,
        eventEpoch: epoch(leadingView),
        menuRevision: editRevision,
        itemId: 0,
        sequence: 2,
      );
      await event(
        'menuSelected',
        'share',
        viewId: trailingView,
        menuRevision: shareRevision,
        itemId: 0,
        sequence: 2,
      );
      expect(selections, ['edit/rename', 'share/copy', 'share/copy']);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'long press and large text stay native and iOS title ignores text scale',
    (tester) async {
      var holds = 0;
      await tester.pumpWidget(
        bar(
          textScale: 2,
          actions: [
            LiquidGlassAction(
              id: 'more',
              label: 'More',
              sfSymbol: 'ellipsis',
              onPressed: () {},
              onLongPress: () => holds++,
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      final trailingView = viewIds.last;
      expect(
        tester
            .widget<UiKitView>(find.byType(UiKitView).last)
            .gestureRecognizers!
            .map((factory) => factory.type),
        [TapGestureRecognizer, LongPressGestureRecognizer],
      );
      expect(params[trailingView]!['bar'], isTrue);
      expect(params[trailingView]!['fontSize'], 17.0);
      final titleText = tester.widget<RichText>(
        find.descendant(
          of: find.text('Components'),
          matching: find.byType(RichText),
        ),
      );
      expect(titleText.textScaler, TextScaler.noScaling);
      await event('longPressed', 'more', viewId: trailingView);
      expect(holds, 1);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'disabling, route coverage, and lifecycle changes reject stale native bar events',
    (tester) async {
      var presses = 0;
      Widget build({VoidCallback? onPressed, String actionId = 'theme'}) => bar(
        leading: const [],
        actions: [
          LiquidGlassAction(
            id: actionId,
            label: 'Toggle theme',
            sfSymbol: 'circle.lefthalf.filled',
            onPressed: onPressed,
          ),
        ],
      );

      await tester.pumpWidget(build(onPressed: () => presses++));
      await tester.pumpAndSettle();
      final view = viewIds.single;
      final initialEpoch = epoch(view);

      // Disabling keeps the view and rejects pre-disable epoch events.
      await tester.pumpWidget(build());
      await tester.pumpAndSettle();
      expect(viewIds, [view]);
      expect(
        ((updates(view).last['items'] as List).single as Map)['enabled'],
        false,
      );
      await event('pressed', 'theme', viewId: view, eventEpoch: initialEpoch);
      await event('pressed', 'theme', viewId: view, sequence: 2);
      expect(presses, 0);

      // Re-enabling advances epoch and restores delivery.
      await tester.pumpWidget(build(onPressed: () => presses++));
      await tester.pumpAndSettle();
      final reenabledEpoch = epoch(view);
      await event(
        'pressed',
        'theme',
        viewId: view,
        eventEpoch: initialEpoch,
        sequence: 3,
      );
      expect(presses, 0);
      await event('pressed', 'theme', viewId: view, sequence: 4);
      expect(presses, 1);

      // Route coverage rejects events even within the same frame.
      final route = ModalRoute.of(
        tester.element(find.byType(LiquidGlassNavigationBar)),
      )!;
      final token = Object();
      addTearDown(() => nativeRouteCoverage.release(token));
      nativeRouteCoverage.retain(token, [route]);
      await tester.pumpAndSettle();
      expect(lastSuppressed(view)['suppressed'], true);
      await event(
        'pressed',
        'theme',
        viewId: view,
        eventEpoch: reenabledEpoch,
        sequence: 5,
      );
      expect(presses, 1);
      nativeRouteCoverage.release(token);
      await tester.pumpAndSettle();
      expect(lastSuppressed(view)['suppressed'], false);
      await event(
        'pressed',
        'theme',
        viewId: view,
        eventEpoch: reenabledEpoch,
        sequence: 6,
      );
      expect(presses, 1);
      await event('pressed', 'theme', viewId: view, sequence: 7);
      expect(presses, 2);

      // App lifecycle backgrounding invalidates current epoch.
      final activeEpoch = epoch(view);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(lastSuppressed(view)['interactionEnabled'], false);
      await event('pressed', 'theme', viewId: view, sequence: 8);
      expect(presses, 2);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await event(
        'pressed',
        'theme',
        viewId: view,
        eventEpoch: activeEpoch,
        sequence: 9,
      );
      expect(presses, 2);
      await event('pressed', 'theme', viewId: view, sequence: 10);
      expect(presses, 3);

      // Replacing action ID creates a new view and rejects events from the old one.
      final oldEpoch = epoch(view);
      await tester.pumpWidget(
        build(actionId: 'appearance', onPressed: () => presses++),
      );
      await tester.pumpAndSettle();
      expect(viewIds, hasLength(2));
      final nextView = viewIds.last;
      await event(
        'pressed',
        'theme',
        viewId: view,
        eventEpoch: oldEpoch,
        sequence: 11,
      );
      await event('pressed', 'appearance', viewId: nextView, sequence: 1);
      expect(presses, 4);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}
