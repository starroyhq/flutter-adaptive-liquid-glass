import 'dart:async';
import 'dart:ui'
    show
        DisplayFeature,
        DisplayFeatureState,
        DisplayFeatureType,
        SemanticsAction;

import 'package:flutter/cupertino.dart' show CupertinoApp;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_adaptive_liquid_glass/flutter_adaptive_liquid_glass.dart';
import 'package:flutter_test/flutter_test.dart';

const _channel = MethodChannel('flutter_adaptive_liquid_glass/confirmation');
const _keep = LiquidGlassAlertAction(label: 'Keep', value: 5, cancel: true);
const _erase = LiquidGlassAlertAction(
  label: 'Erase',
  value: 7,
  destructive: true,
);
const _save = LiquidGlassAlertAction(label: 'Save', value: 6);
const _off = LiquidGlassAlertAction(label: 'Later', value: 8, enabled: false);
const _normalTint = Color(0x1e000000);
const _pressedTint = Color(0x0b000000);

class _System extends LiquidGlassThemeData {
  const _System();

  @override
  LiquidGlassMode resolve({
    required bool nativeAvailable,
    bool highContrast = false,
    bool disableAnimations = false,
  }) => LiquidGlassMode.native;
}

Future<BuildContext> _host(
  WidgetTester t, {
  bool native = false,
  bool rtl = false,
  bool solid = false,
  bool quiet = false,
  bool contrast = false,
  bool dark = false,
  double factor = 1,
  bool filter = true,
  LiquidGlassColors colors = const LiquidGlassColors(),
  Size size = const Size(402, 874),
  double keyboard = 0,
  EdgeInsets padding = const EdgeInsets.only(top: 62, bottom: 34),
  List<DisplayFeature> features = const [],
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  late BuildContext source;
  final theme = ThemeData(
    brightness: dark ? Brightness.dark : Brightness.light,
  );
  await t.pumpWidget(
    MaterialApp(
      theme: theme.copyWith(
        textTheme: theme.textTheme.copyWith(
          titleLarge: const TextStyle(fontSize: 52),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            backgroundColor: Colors.purple,
            foregroundColor: Colors.yellow,
          ),
        ),
      ),
      builder: (context, child) => Directionality(
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(
            displayFeatures: features,
            padding: padding,
            viewInsets: EdgeInsets.only(bottom: keyboard),
            textScaler: TextScaler.linear(factor),
            highContrast: contrast,
          ),
          child: LiquidGlassMaterialCapabilitiesScope(
            capabilities: LiquidGlassMaterialCapabilities(
              supportsBackdropFilter: filter,
            ),
            child: LiquidGlassTheme(
              data: native
                  ? const _System()
                  : LiquidGlassThemeData(
                      colors: colors,
                      reduceTransparency: solid,
                      reduceMotion: quiet,
                    ),
              child: child!,
            ),
          ),
        ),
      ),
      home: Builder(
        builder: (context) {
          source = context;
          return const SizedBox.expand();
        },
      ),
    ),
  );
  await t.pumpAndSettle();
  return source;
}

Future<int?> _open(
  BuildContext context, {
  List<LiquidGlassAlertAction<int>> choices = const [_erase, _keep],
  String? message = 'Remove also?',
  int? preferred,
  Offset? anchor,
}) => showLiquidGlassAlert<int>(
  context: context,
  title: const Text('Delete?'),
  content: message == null ? null : Text(message),
  actions: choices,
  preferredIndex: preferred,
  anchorPoint: anchor,
);

Rect _box(WidgetTester t, String label) =>
    t.getRect(find.widgetWithText(AnimatedContainer, label));
Color? _fill(WidgetTester t, String label) =>
    (t
                .widget<AnimatedContainer>(
                  find.widgetWithText(AnimatedContainer, label),
                )
                .decoration
            as ShapeDecoration)
        .color;

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messages = binding.defaultBinaryMessenger;
  tearDown(() {
    messages.setMockMethodCallHandler(_channel, null);
    messages.setMockMethodCallHandler(SystemChannels.platform_views, null);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  for (final host in ['WidgetsApp', 'CupertinoApp']) {
    testWidgets(
      '$host can show and dismiss an alert without Material delegates',
      (t) async {
        const source = Text('Main');
        await t.pumpWidget(
          host == 'CupertinoApp'
              ? const CupertinoApp(home: source)
              : WidgetsApp(
                  color: const Color(0xffeeeeee),
                  onGenerateRoute: (settings) => PageRouteBuilder<void>(
                    settings: settings,
                    pageBuilder: (_, _, _) => source,
                  ),
                ),
        );
        final c = t.element(find.text('Main'));
        expect(
          Localizations.of<MaterialLocalizations>(c, MaterialLocalizations),
          isNull,
        );
        final result = showLiquidGlassAlert<int>(
          context: c,
          title: const Text('Keep a copy?'),
          actions: const [_keep, _save],
        );
        await t.pumpAndSettle();
        final popup = ModalRoute.of(t.element(find.text('Save')))!;
        expect(popup.barrierLabel, 'Dismiss');
        expect(popup.barrierDismissible, isFalse);
        expect(find.bySemanticsLabel('Alert'), findsOneWidget);
        await t.tap(find.text('Save'));
        await t.pumpAndSettle();
        expect(await result, 6);
      },
    );
  }

  testWidgets(
    'single title or message centers; actions alone have no blank header',
    (t) async {
      final c = await _host(t);
      for (final kind in ['title', 'body', 'empty', 'blank']) {
        final result = showLiquidGlassAlert<int>(
          context: c,
          title: kind == 'title' ? const Text('Keep a copy?') : null,
          content: kind == 'body'
              ? const Text('Keep a copy?')
              : kind == 'blank'
              ? const Text('')
              : null,
          actions: const [_save, _keep],
        );
        await t.pumpAndSettle();
        final hasText = kind == 'title' || kind == 'body';
        final frame = t.getRect(find.byType(ClipRSuperellipse));
        expect(frame.size, Size(320, hasText ? 126 : 80));
        if (hasText) {
          final text = t.element(find.text('Keep a copy?'));
          expect(DefaultTextStyle.of(text).textAlign, TextAlign.center);
        }
        expect(_box(t, 'Keep').left, frame.left + 16);
        expect(_box(t, 'Save').right, frame.right - 16);
        await t.tap(find.text('Keep'));
        await t.pumpAndSettle();
        expect(await result, isNull);
      }
    },
  );

  testWidgets('a completely disabled alert remains dismissible by default', (
    t,
  ) async {
    final c = await _host(t);
    final results = <int?>[];
    _open(c, choices: const [_off]).then(results.add);
    await t.pumpAndSettle();
    final popup = ModalRoute.of(t.element(find.text('Later')))!;
    expect(popup.barrierDismissible, isTrue);
    await t.tap(find.text('Later'));
    await t.pumpAndSettle();
    expect(results, isEmpty);
    await t.tapAt(const Offset(6, 6));
    await t.pumpAndSettle();
    expect(results, [null]);
  });

  testWidgets(
    'a styled label, custom icon and route description reach Flutter',
    (t) async {
      final c = await _host(t, native: true);
      var calls = 0;
      messages.setMockMethodCallHandler(_channel, (call) async {
        calls++;
        return 0;
      });
      messages.setMockMethodCallHandler(
        SystemChannels.platform_views,
        (_) async => null,
      );
      const color = Color(0xff7300ff);
      const scrim = Color(0x73334455);
      const custom = LiquidGlassAlertAction(
        label: 'Open',
        value: 47,
        icon: Icons.folder_open,
      );
      for (final kind in [
        'styled',
        'rich',
        'key',
        'semantics',
        'icon',
        'barrier',
        'anchor',
        'local',
        'two cancels',
        'mixed roles',
        'disabled',
        'dismissible',
      ]) {
        final result = showLiquidGlassAlert<int>(
          context: c,
          routeSettings: RouteSettings(name: kind),
          title: switch (kind) {
            'styled' => const Text('Title', style: TextStyle(color: color)),
            'rich' => const Text.rich(TextSpan(text: 'Title')),
            'key' => const Text('Title', key: ValueKey('title')),
            _ => const Text('Title'),
          },
          content: const Text('Explanation'),
          actions: switch (kind) {
            'icon' => const [custom, _keep],
            'two cancels' => const [
              _keep,
              LiquidGlassAlertAction(label: 'Back', value: 9, cancel: true),
            ],
            'mixed roles' => const [
              LiquidGlassAlertAction(
                label: 'Cancel',
                value: 9,
                cancel: true,
                destructive: true,
              ),
            ],
            'disabled' => const [_off],
            _ => const [_save, _keep],
          },
          semanticLabel: kind == 'semantics' ? 'Export file' : null,
          barrierColor: kind == 'barrier' ? scrim : null,
          barrierDismissible: kind == 'dismissible' ? true : null,
          anchorPoint: kind == 'anchor' ? const Offset(10, 10) : null,
          useRootNavigator: kind != 'local',
        );
        await t.pumpAndSettle();
        expect(calls, 0, reason: kind);
        expect(find.byType(LiquidGlassSurface), findsOneWidget);
        final route = ModalRoute.of(t.element(find.text('Explanation')))!;
        expect(route.settings.name, kind);
        if (kind == 'styled') {
          expect(t.widget<Text>(find.text('Title')).style!.color, color);
        }
        if (kind == 'key') {
          expect(find.byKey(const ValueKey('title')), findsOneWidget);
        }
        if (kind == 'barrier') expect(route.barrierColor, scrim);
        if (kind == 'semantics') {
          expect(find.bySemanticsLabel('Export file'), findsOneWidget);
        }
        if (kind == 'icon') {
          expect(find.byIcon(Icons.folder_open), findsOneWidget);
          await t.tap(find.byIcon(Icons.folder_open));
        } else if (kind == 'disabled' || kind == 'dismissible') {
          await t.tapAt(const Offset(7, 7));
        } else {
          Navigator.of(c).pop();
        }
        await t.pumpAndSettle();
        expect(await result, kind == 'icon' ? 47 : null);
      }
    },
  );

  testWidgets(
    'scroll layout changes preserve an editor and its composing range',
    (t) async {
      final c = await _host(t, padding: EdgeInsets.zero);
      final results = <int?>[];
      showLiquidGlassAlert<int>(
        context: c,
        title: const Text('Rename'),
        content: const TextField(),
        actions: const [_erase, _keep],
      ).then(results.add);
      await t.pumpAndSettle();
      final field = find.byType(EditableText);
      await t.showKeyboard(field);
      const draft = TextEditingValue(
        text: '草稿 pin',
        selection: TextSelection.collapsed(offset: 6),
        composing: TextRange(start: 3, end: 6),
      );
      t.testTextInput.updateEditingValue(draft);
      await t.pump();
      final state = t.state<EditableTextState>(field);
      for (final height in [205.0, 874.0]) {
        t.view.physicalSize = Size(402, height);
        await t.pumpAndSettle();
        expect(t.state(field), same(state));
        expect(state.widget.controller.value, draft);
        expect(state.widget.focusNode.hasFocus, isTrue);
      }
      final gesture = await t.startGesture(t.getCenter(field));
      await gesture.moveTo(_box(t, 'Erase').center);
      await gesture.up();
      await t.pumpAndSettle();
      expect(results, isEmpty);
      await t.tap(find.text('Keep'));
      await t.pumpAndSettle();
      expect(results, [null]);
    },
  );

  testWidgets(
    'Flutter confirmation respects explicit palette and action roles',
    (t) async {
      const colors = LiquidGlassColors(
        surfaceTint: Color(0xfff8f2fa),
        foreground: Color(0xff271932),
        accent: Color(0xff5b1261),
        onAccent: Color(0xfffaf0ff),
      );
      for (final contrast in [false, true]) {
        final c = await _host(
          t,
          colors: colors,
          contrast: contrast,
          solid: true,
        );
        final result = _open(
          c,
          choices: const [_keep, _save, _erase],
          preferred: 1,
        );
        await t.pumpAndSettle();
        final title = DefaultTextStyle.of(t.element(find.text('Delete?')));
        final foreground = contrast ? Colors.black : colors.foreground;
        expect(title.style.color, foreground);
        expect(t.widget<Text>(find.text('Keep')).style!.color, foreground);
        expect(
          t.widget<Text>(find.text('Save')).style!.color,
          contrast ? Colors.white : colors.onAccent,
        );
        expect(
          _fill(t, 'Save'),
          contrast ? const Color(0xff005ebc) : colors.accent,
        );
        expect(
          t.widget<Text>(find.text('Erase')).style!.color,
          contrast ? const Color(0xffae001c) : const Color(0xffff383c),
        );
        expect(
          find.byWidgetPredicate(
            (w) => w is ColoredBox && w.color == colors.surfaceTint,
          ),
          contrast ? findsNothing : findsOneWidget,
        );
        await t.tap(find.text('Save'));
        await t.pumpAndSettle();
        expect(await result, 6);
      }
    },
  );

  testWidgets('two actions in a safe area; no host control chrome', (t) async {
    final c = await _host(t);
    final response = _open(c);
    await t.pumpAndSettle();
    expect(
      t.getRect(find.byType(ClipRSuperellipse)),
      const Rect.fromLTWH(41, 375, 320, 152),
    );
    expect(_box(t, 'Keep'), const Rect.fromLTWH(57, 463, 140, 48));
    expect(_box(t, 'Erase'), const Rect.fromLTWH(205, 463, 140, 48));
    expect(t.getTopLeft(find.text('Delete?')), const Offset(71, 397));
    final title = DefaultTextStyle.of(t.element(find.text('Delete?')));
    expect(title.style.fontSize, 17);
    expect(title.textAlign, TextAlign.start);
    expect(title.style.color, Colors.black);
    expect(
      t.widget<Text>(find.text('Erase')).style?.color,
      const Color(0xffff383c),
    );
    expect(_fill(t, 'Erase'), _normalTint);
    expect(
      Color.alphaBlend(_normalTint, const Color(0xffededed)).toARGB32(),
      0xffd1d1d1,
    );
    expect(find.byType(TextButton), findsNothing);
    expect(find.byType(Divider), findsNothing);
    expect(find.byType(VerticalDivider), findsNothing);
    expect(find.byType(BackdropFilter), findsOneWidget);
    await t.tap(find.text('Keep'));
    await t.pumpAndSettle();
    expect(await response, isNull);
  });

  testWidgets('RTL puts cancel at the beginning of the reading order', (
    t,
  ) async {
    final c = await _host(t, rtl: true);
    final response = _open(c, choices: const [_keep, _erase]);
    await t.pumpAndSettle();
    expect(_box(t, 'Keep').left - _box(t, 'Erase').right, 8);
    await t.tap(find.text('Erase'));
    await t.pumpAndSettle();
    expect(await response, 7);
  });

  testWidgets('no message, single action and explicit preferred action', (
    t,
  ) async {
    final c = await _host(t);
    for (final preferred in [null, 0]) {
      final result = _open(
        c,
        message: null,
        choices: const [_save],
        preferred: preferred,
      );
      await t.pumpAndSettle();
      expect(t.getSize(find.byType(ClipRSuperellipse)), const Size(320, 126));
      expect(_box(t, 'Save').size, const Size(288, 48));
      expect(
        _fill(t, 'Save'),
        preferred == null ? _normalTint : const Color(0xff007ff6),
      );
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(await result, 6);
    }
  });

  testWidgets('three actions keep relative order; cancel last', (t) async {
    final c = await _host(t);
    final result = _open(c, choices: const [_keep, _save, _erase]);
    await t.pumpAndSettle();
    expect(t.getSize(find.byType(ClipRSuperellipse)), const Size(320, 264));
    expect(_box(t, 'Save').size, const Size(288, 48));
    expect(_box(t, 'Erase').top - _box(t, 'Save').bottom, 8);
    expect(_box(t, 'Keep').top - _box(t, 'Erase').bottom, 8);
    await t.tap(find.text('Erase'));
    await t.pumpAndSettle();
    expect(await result, 7);
  });

  testWidgets('wrap long labels; preserve the full hit target', (t) async {
    final c = await _host(t);
    const label = 'Delete the entire history on all devices';
    final response = _open(
      c,
      choices: const [
        _keep,
        LiquidGlassAlertAction(label: label, value: 9),
      ],
    );
    await t.pumpAndSettle();
    final long = _box(t, label);
    expect(long.height, greaterThan(48));
    expect(long.width, 288);
    expect(_box(t, 'Keep').top - long.bottom, 8);
    await t.tapAt(long.centerLeft + const Offset(10, 0));
    await t.pumpAndSettle();
    expect(await response, 9);
  });

  testWidgets('short actions still fit side by side at large type', (t) async {
    final c = await _host(t, factor: 2);
    final result = _open(
      c,
      choices: const [
        LiquidGlassAlertAction(label: 'No', value: 0, cancel: true),
        LiquidGlassAlertAction(label: 'OK', value: 1),
      ],
    );
    await t.pumpAndSettle();
    expect(_box(t, 'OK').width, 163);
    expect(_box(t, 'OK').height, greaterThanOrEqualTo(80));
    expect(_box(t, 'OK').top, _box(t, 'No').top);
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    expect(await result, 1);
  });

  for (final rtl in [false, true]) {
    testWidgets('inline actions use the available label width; rtl=$rtl', (
      t,
    ) async {
      // The six test glyphs measure more than 108 and less than 118.
      final c = await _host(t, factor: 19 / 17, rtl: rtl);
      const label = 'ABCDEF';
      final result = _open(
        c,
        choices: const [
          LiquidGlassAlertAction(label: label, value: 9),
          _keep,
        ],
      );
      await t.pumpAndSettle();
      final action = _box(t, label);
      final cancel = _box(t, 'Keep');
      expect(action.size, const Size(140, 48));
      expect(action.top, cancel.top);
      expect(action.center.dx < cancel.center.dx, rtl);
      expect(t.getSize(find.text(label)).width, inExclusiveRange(108, 118));
      expect(t.getSize(find.text(label)).height, lessThan(24));
      expect(
        t.getSize(find.byType(ClipRSuperellipse)).height,
        closeTo(164, .1),
      );
      await t.tapAt(action.center);
      await t.pumpAndSettle();
      expect(await result, 9);
    });

    testWidgets('stack actions once either label exceeds one line; rtl=$rtl', (
      t,
    ) async {
      final c = await _host(t, rtl: rtl, factor: 19 / 17);
      for (final label in ['ABCDEFG', 'A\nB']) {
        final result = _open(
          c,
          choices: [
            LiquidGlassAlertAction(label: label, cancel: true, value: 5),
            _erase,
          ],
        );
        await t.pumpAndSettle();
        final cancel = _box(t, label);
        expect(cancel.width, 288);
        expect(cancel.top - _box(t, 'Erase').bottom, 8);
        await t.tapAt(cancel.center);
        await t.pumpAndSettle();
        expect(await result, isNull);
      }
    });
  }

  testWidgets('keyboard focus does not reflow a close-fitting label', (
    t,
  ) async {
    final c = await _host(t, factor: 1.16);
    const label = 'ABCDEF';
    final result = _open(
      c,
      choices: const [
        LiquidGlassAlertAction(label: label, value: 9),
        _off,
      ],
    );
    await t.pumpAndSettle();
    final action = _box(t, label);
    final text = t.getRect(find.text(label));
    expect(text.width, inExclusiveRange(114, 118));
    expect(action.width, 140);
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pumpAndSettle();
    expect(
      t
          .widget<AnimatedContainer>(
            find.widgetWithText(AnimatedContainer, label),
          )
          .foregroundDecoration,
      isNotNull,
    );
    expect(_box(t, label), action);
    expect(t.getRect(find.text(label)), text);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(await result, 9);
  });

  testWidgets('narrow view and keyboard allow scrolling without committing', (
    t,
  ) async {
    final c = await _host(
      t,
      size: const Size(320, 568),
      factor: 2,
      keyboard: 215,
    );
    var done = false;
    final result =
        _open(
          c,
          message: 'A long explanation. ' * 15,
          choices: const [_save, _erase, _keep],
        )..then((_) {
          done = true;
        });
    await t.pumpAndSettle();
    expect(
      t.getBottomRight(find.byType(ClipRSuperellipse)).dy,
      lessThanOrEqualTo(568 - 215),
    );
    final scroll = t.state<ScrollableState>(find.byType(Scrollable));
    expect(scroll.position.maxScrollExtent, greaterThan(300));
    scroll.position.jumpTo(scroll.position.maxScrollExtent);
    await t.pumpAndSettle();
    expect(_box(t, 'Erase').center.dy, greaterThan(62));
    expect(_box(t, 'Erase').center.dy, lessThan(568 - 215 - 34));
    final gesture = await t.startGesture(_box(t, 'Erase').center);
    await gesture.moveBy(const Offset(0, 45));
    await t.pump();
    await gesture.moveBy(const Offset(0, 20));
    await t.pump();
    await gesture.up();
    await t.pumpAndSettle();
    expect(done, isFalse);
    expect(scroll.position.pixels, lessThan(scroll.position.maxScrollExtent));
    scroll.position.jumpTo(scroll.position.maxScrollExtent);
    await t.pumpAndSettle();
    expect(_box(t, 'Keep').center.dy, lessThan(568 - 215 - 34));
    await t.tap(find.text('Keep'));
    await t.pumpAndSettle();
    expect(done, isTrue);
    expect(await result, isNull);
  });

  testWidgets('centre the sheet inside a safe area with no bottom inset', (
    t,
  ) async {
    final c = await _host(
      t,
      size: const Size(375, 667),
      padding: const EdgeInsets.only(top: 20),
    );
    final result = _open(c);
    await t.pumpAndSettle();
    expect(
      t.getRect(find.byType(ClipRSuperellipse)),
      const Rect.fromLTWH(27.5, 267.5, 320, 152),
    );
    expect(_box(t, 'Keep'), const Rect.fromLTWH(43.5, 355.5, 140, 48));
    await t.tap(find.text('Keep'));
    await t.pumpAndSettle();
    expect(await result, isNull);
  });

  const explanation = 'This explanation needs to be readable. ';
  const longChoice = LiquidGlassAlertAction(
    label: 'Delete the entire set of items including archived copies',
    value: 9,
    destructive: true,
  );
  ScrollPosition scrollFor(WidgetTester t, String text) =>
      Scrollable.of(t.element(find.text(text))).position;

  testWidgets('wide action does not spend a spare line on horizontal insets', (
    t,
  ) async {
    final c = await _host(t, size: const Size(425, 956), factor: 53 / 17);
    const label = '删除手记和所有冲煮记录';
    final answer = _open(
      c,
      message: explanation * 7,
      choices: const [
        _keep,
        LiquidGlassAlertAction(label: label, value: 9, destructive: true),
      ],
    );
    await t.pumpAndSettle();
    final cancel = _box(t, 'Keep');
    final panel = t.getRect(find.byType(ClipRSuperellipse));
    expect(scrollFor(t, label).maxScrollExtent, 0);
    expect(cancel.bottom, closeTo(panel.bottom - 16, .1));
    expect(_box(t, label).height, inInclusiveRange(180, 196));
    await t.tapAt(cancel.center);
    await t.pumpAndSettle();
    expect(await answer, isNull);
  });

  for (final rtl in [false, true]) {
    testWidgets('short message can use the trailing margin; rtl=$rtl', (
      t,
    ) async {
      final c = await _host(
        t,
        size: const Size(368, 667),
        factor: 33 / 17,
        rtl: rtl,
      );
      const message = '同时移除关联的提醒。';
      final answer = _open(c, message: message);
      await t.pumpAndSettle();
      final title = t.getRect(find.text('Delete?'));
      final explanation = t.getRect(find.text(message));
      expect(explanation.height, inInclusiveRange(34, 37));
      expect(explanation.width - title.width, 6);
      expect(
        rtl ? explanation.right : explanation.left,
        rtl ? title.right : title.left,
      );
      expect(t.widget<Text>(find.text(message)).textScaler, isNull);
      await t.tapAt(_box(t, 'Keep').center);
      await t.pumpAndSettle();
      expect(await answer, isNull);
    });
  }

  testWidgets('long explanations keep short actions in place', (t) async {
    final c = await _host(t, size: const Size(375, 667), factor: 2);
    final msg = explanation * 23;
    final answers = <int?>[];
    _open(c, message: msg).then(answers.add);
    await t.pumpAndSettle();
    final text = scrollFor(t, msg);
    final actions = scrollFor(t, 'Keep');
    expect(text.maxScrollExtent, greaterThan(100));
    expect(actions.maxScrollExtent, 0);
    final before = _box(t, 'Keep');
    final pane = t.getRect(find.byType(ClipRSuperellipse));
    expect(before.bottom, closeTo(pane.bottom - 16, .1));
    await t.dragFrom(pane.center, const Offset(0, -120));
    await t.pumpAndSettle();
    expect(text.pixels, greaterThan(0));
    expect(_box(t, 'Keep'), before);
    expect(answers, isEmpty);
    await t.tapAt(before.center);
    await t.pumpAndSettle();
    expect(answers, [null]);
  });

  for (final rtl in [false, true]) {
    testWidgets('large type: independent text and action scrolls; rtl=$rtl', (
      t,
    ) async {
      final c = await _host(
        t,
        size: const Size(375, 667),
        factor: 53 / 17,
        padding: const EdgeInsets.only(top: 20),
        rtl: rtl,
      );
      final answers = <int?>[];
      final msg = explanation * 13;
      _open(
        c,
        message: msg,
        choices: const [_keep, longChoice],
      ).then(answers.add);
      await t.pumpAndSettle();
      final rect = t.getRect(find.byType(ClipRSuperellipse));
      expect(rect, const Rect.fromLTWH(18, 34, 339, 619));
      final text = scrollFor(t, msg);
      final actions = scrollFor(t, 'Keep');
      expect(text, isNot(same(actions)));
      expect(text.maxScrollExtent, greaterThan(300));
      expect(actions.maxScrollExtent, greaterThan(0));
      expect(_box(t, longChoice.label).top, closeTo(rect.center.dy + 16, .1));
      final messageTop = t.getTopLeft(find.text(msg));
      await t.dragFrom(
        rect.center + const Offset(0, 180),
        const Offset(0, -125),
      );
      await t.pumpAndSettle();
      expect(actions.pixels, greaterThan(0));
      expect(t.getTopLeft(find.text(msg)), messageTop);
      expect(answers, isEmpty);
      actions.jumpTo(actions.maxScrollExtent);
      await t.pumpAndSettle();
      final cancel = _box(t, 'Keep');
      expect(cancel.bottom, closeTo(rect.bottom - 16, .1));
      await t.tapAt(cancel.center);
      await t.pumpAndSettle();
      expect(answers, [null]);
    });
  }

  testWidgets('a clipped destructive action cannot activate through the text', (
    t,
  ) async {
    final c = await _host(t, size: const Size(375, 667), factor: 2.4);
    final answers = <int?>[];
    _open(
      c,
      message: explanation * 12,
      choices: const [_keep, longChoice],
    ).then(answers.add);
    await t.pumpAndSettle();
    final actions = scrollFor(t, 'Keep');
    actions.jumpTo(actions.maxScrollExtent);
    await t.pumpAndSettle();
    final pane = t.getRect(find.byType(ClipRSuperellipse));
    final covered = pane.center - const Offset(0, 35);
    expect(_box(t, longChoice.label).contains(covered), isTrue);
    await t.tapAt(covered);
    await t.pumpAndSettle();
    expect(answers, isEmpty);
    final visible = pane.center + const Offset(0, 46);
    expect(_box(t, longChoice.label).contains(visible), isTrue);
    await t.tapAt(visible);
    await t.pumpAndSettle();
    expect(answers, [9]);
  });

  testWidgets('scrolling the explanation into an action does not select it', (
    t,
  ) async {
    final c = await _host(t, size: const Size(375, 667), factor: 1.8);
    final answers = <int?>[];
    final msg = explanation * 14;
    _open(c, message: msg).then(answers.add);
    await t.pumpAndSettle();
    final text = scrollFor(t, msg);
    text.jumpTo(text.maxScrollExtent * .7);
    await t.pumpAndSettle();
    final target = _box(t, 'Erase').center;
    final drag = await t.startGesture(target - const Offset(0, 180));
    await drag.moveBy(const Offset(0, 50));
    await t.pump();
    await drag.moveTo(target);
    await t.pump();
    await drag.up();
    await t.pumpAndSettle();
    expect(answers, isEmpty);
    await t.tapAt(_box(t, 'Keep').center);
    await t.pumpAndSettle();
    expect(answers, [null]);
  });

  testWidgets('a resized route remains cancellable in both scroll layouts', (
    t,
  ) async {
    final c = await _host(t, size: const Size(375, 667), factor: 2);
    final result = _open(c, message: explanation * 20);
    await t.pumpAndSettle();
    expect(find.byType(Scrollable), findsNWidgets(2));
    t.view.physicalSize = const Size(667, 375);
    await t.pumpAndSettle();
    expect(find.byType(Scrollable), findsOneWidget);
    final single = scrollFor(t, 'Keep');
    single.jumpTo(single.maxScrollExtent);
    await t.pumpAndSettle();
    t.view.physicalSize = const Size(375, 667);
    await t.pumpAndSettle();
    expect(find.byType(Scrollable), findsNWidgets(2));
    expect(t.takeException(), isNull);
    await t.tapAt(_box(t, 'Keep').center);
    await t.pumpAndSettle();
    expect(await result, isNull);
  });

  testWidgets('fold-aware constrained route stays within the chosen pane', (
    t,
  ) async {
    var calls = 0;
    messages.setMockMethodCallHandler(_channel, (call) async {
      calls++;
      return null;
    });
    final c = await _host(
      t,
      native: true,
      size: const Size(840, 680),
      features: const [
        DisplayFeature(
          bounds: Rect.fromLTWH(412, 0, 16, 680),
          type: DisplayFeatureType.hinge,
          state: DisplayFeatureState.postureHalfOpened,
        ),
      ],
    );
    for (final right in [false, true]) {
      final event = _open(c, anchor: right ? const Offset(740, 200) : null);
      await t.pumpAndSettle();
      final rect = t.getRect(find.byType(ClipRSuperellipse));
      expect(right ? rect.left > 428 : rect.right < 412, isTrue);
      await t.tap(find.text('Keep'));
      await t.pumpAndSettle();
      expect(await event, isNull);
    }
    expect(calls, 0);
  });

  testWidgets(
    'outside, gaps, pointer cancellation and drag-out keep alert open',
    (t) async {
      final c = await _host(t);
      final result = _open(c);
      await t.pumpAndSettle();
      await t.tapAt(const Offset(10, 70));
      await t.tapAt(const Offset(201, 487));
      final start = _box(t, 'Erase').center;
      final touch = await t.startGesture(start);
      await t.pumpAndSettle();
      expect(_fill(t, 'Erase'), _pressedTint);
      await touch.cancel();
      await t.pumpAndSettle();
      final outside = await t.startGesture(start);
      await outside.moveBy(const Offset(0, 125));
      await outside.up();
      await t.pumpAndSettle();
      expect(_fill(t, 'Erase'), _normalTint);
      await t.tap(find.text('Keep'));
      await t.pumpAndSettle();
      expect(await result, isNull);
    },
  );

  testWidgets(
    'press visuals do not shift the two active rectangles or capture the gap',
    (t) async {
      final c = await _host(t);
      final result = _open(c);
      await t.pumpAndSettle();
      final erase = _box(t, 'Erase');
      final touch = await t.startGesture(erase.center);
      await t.pumpAndSettle();
      expect(_box(t, 'Erase'), erase);
      await touch.moveTo(erase.centerLeft - const Offset(.1, 0));
      await touch.up();
      await t.pumpAndSettle();
      expect(find.text('Keep'), findsOneWidget);
      await t.tap(find.text('Keep'));
      await t.pumpAndSettle();
      expect(await result, isNull);
    },
  );

  testWidgets('horizontal drags track the release target in both directions', (
    t,
  ) async {
    final c = await _host(t);
    for (final erase in [true, false]) {
      final result = _open(c);
      await t.pumpAndSettle();
      final first = erase ? 'Keep' : 'Erase';
      final last = erase ? 'Erase' : 'Keep';
      final touch = await t.startGesture(_box(t, first).center);
      await t.pumpAndSettle();
      await touch.moveTo(_box(t, last).center);
      await t.pumpAndSettle();
      expect(_fill(t, last), _pressedTint);
      expect(_fill(t, first), _normalTint);
      await touch.up();
      await t.pumpAndSettle();
      expect(await result, erase ? 7 : null);
    }
  });

  testWidgets(
    'release can enter from within the panel but not from the scrim',
    (t) async {
      final c = await _host(t);
      for (final start in const [
        Offset(201, 407),
        Offset(201, 487),
        Offset(48, 487),
        Offset(21, 313),
        Offset(275, 618),
      ]) {
        final answers = <int?>[];
        _open(c).then(answers.add);
        await t.pumpAndSettle();
        final inside = t
            .getRect(find.byType(ClipRSuperellipse))
            .contains(start);
        final drag = await t.startGesture(start);
        await t.pumpAndSettle();
        expect(_fill(t, 'Erase'), _normalTint);
        await drag.moveTo(_box(t, 'Erase').center);
        await t.pumpAndSettle();
        expect(_fill(t, 'Erase'), inside ? _pressedTint : _normalTint);
        await drag.up();
        await t.pumpAndSettle();
        expect(answers, inside ? [7] : isEmpty, reason: start.toString());
        if (!inside) {
          await t.tap(find.text('Keep'));
          await t.pumpAndSettle();
          expect(answers, [null]);
        }
      }
    },
  );

  testWidgets('disabled targets never commit, including both drag directions', (
    t,
  ) async {
    final c = await _host(t);
    final answers = <int?>[];
    _open(c, choices: const [_off, _keep]).then(answers.add);
    await t.pumpAndSettle();
    for (final disabledFirst in [false, true]) {
      final source = _box(t, disabledFirst ? 'Later' : 'Keep').center;
      final target = _box(t, disabledFirst ? 'Keep' : 'Later').center;
      final drag = await t.startGesture(source);
      await drag.moveTo(target);
      await t.pumpAndSettle();
      await drag.up();
      await t.pumpAndSettle();
      expect(answers, disabledFirst ? [null] : isEmpty);
    }
  });

  testWidgets('a vertical stack tracks release by original action index', (
    t,
  ) async {
    final c = await _host(t);
    for (final (first, last, want) in [
      ('Save', 'Keep', null),
      ('Keep', 'Erase', 7),
      ('Erase', 'Save', 6),
    ]) {
      final answers = <int?>[];
      _open(c, choices: const [_keep, _save, _erase]).then(answers.add);
      await t.pumpAndSettle();
      final g = await t.startGesture(_box(t, first).center);
      await g.moveTo(_box(t, last).center);
      await t.pumpAndSettle();
      await g.up();
      await t.pumpAndSettle();
      expect(answers, [want]);
    }
  });

  testWidgets(
    'two simultaneous pointers give the first active press priority',
    (t) async {
      final c = await _host(t);
      final answers = <int?>[];
      _open(c).then(answers.add);
      await t.pumpAndSettle();
      final first = await t.startGesture(_box(t, 'Keep').center);
      final second = await t.startGesture(_box(t, 'Erase').center);
      await second.up();
      await t.pumpAndSettle();
      expect(answers, isEmpty);
      await first.up();
      await t.pumpAndSettle();
      expect(answers, [null]);
    },
  );

  testWidgets('a disabled action is visible, announced, and cannot activate', (
    t,
  ) async {
    final c = await _host(t);
    final result = _open(c, choices: const [_keep, _off]);
    await t.pumpAndSettle();
    final later = t.getSemantics(find.bySemanticsLabel('Later'));
    expect(later.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    expect(later.rect.size, const Size(140, 48));
    final keep = t.getSemantics(find.bySemanticsLabel('Keep'));
    expect(keep.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    await t.tap(find.text('Later'));
    await t.pumpAndSettle();
    expect(find.text('Later'), findsOneWidget);
    t.semantics.tap(find.semantics.byLabel('Keep'));
    await t.pumpAndSettle();
    expect(await result, isNull);
  });

  testWidgets('an interruption clears the tracked touch', (t) async {
    final c = await _host(t);
    final result = _open(c);
    await t.pumpAndSettle();
    final g = await t.startGesture(_box(t, 'Erase').center);
    await t.pumpAndSettle();
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await g.up();
    await t.pumpAndSettle();
    expect(find.text('Erase'), findsOneWidget);
    await t.tap(find.text('Keep'));
    await t.pumpAndSettle();
    expect(await result, isNull);
  });

  testWidgets('no second submission or click through on two rapid taps', (
    t,
  ) async {
    final c = await _host(t);
    final answers = <int?>[];
    _open(c).then(answers.add);
    await t.pumpAndSettle();
    final pos = _box(t, 'Erase').center;
    await t.tapAt(pos);
    await t.tapAt(pos);
    await t.pumpAndSettle();
    expect(answers, [7]);
    expect(Navigator.of(c).canPop(), isFalse);
  });

  testWidgets(
    'glass samples the page during entry and exit; scrim follows it',
    (t) async {
      final c = await _host(t);
      final answers = <int?>[];
      _open(c).then(answers.add);
      await t.pump();
      await t.pump(const Duration(milliseconds: 85));
      final backdrop = find.byType(BackdropFilter);
      final pane = find.byType(ClipRSuperellipse);
      double fraction() {
        final foreground = find.descendant(
          of: backdrop,
          matching: find.byType(Opacity),
        );
        final alpha = t.widget<Opacity>(foreground.first).opacity;
        final scrim = t
            .widget<AnimatedModalBarrier>(find.byType(AnimatedModalBarrier))
            .color
            .value!;
        expect(scrim.a, closeTo(alpha * .2, .001));
        expect(t.widget<BackdropFilter>(backdrop).enabled, isTrue);
        expect(
          find.ancestor(of: backdrop, matching: find.byType(Opacity)),
          findsNothing,
        );
        return alpha;
      }

      expect(fraction(), inExclusiveRange(.2, .95));
      expect(t.getTopLeft(pane).dx, lessThan(41));
      await t.tapAt(const Offset(275, 487));
      await t.pumpAndSettle();
      expect(answers, isEmpty);
      expect(fraction(), 1);
      final settled = t.widget<BackdropFilter>(backdrop).filter;
      expect(t.getTopLeft(pane).dx, 41);
      await t.tap(find.text('Erase'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 105));
      expect(fraction(), inExclusiveRange(.05, .7));
      expect(t.getTopLeft(pane).dx, 41);
      expect(t.widget<BackdropFilter>(backdrop).filter, isNot(settled));
      await t.pumpAndSettle();
      expect(answers, [7]);
      expect(backdrop, findsNothing);
    },
  );

  testWidgets('programmatic dismissal during entry leaves no active surface', (
    t,
  ) async {
    final c = await _host(t);
    final answers = <int?>[];
    _open(c).then(answers.add);
    await t.pump();
    await t.pump(const Duration(milliseconds: 54));
    Navigator.of(c).pop(16);
    await t.pumpAndSettle();
    expect(answers, [16]);
    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.byType(AnimatedModalBarrier), findsNothing);
    expect(Navigator.of(c).canPop(), isFalse);
    expect(t.takeException(), isNull);
  });

  testWidgets('Escape, back, and programmatic Navigator.pop', (t) async {
    final c = await _host(t);
    for (final key in ['escape', 'back', 'pop']) {
      final answers = <int?>[];
      _open(c).then(answers.add);
      await t.pumpAndSettle();
      switch (key) {
        case 'escape':
          await t.sendKeyEvent(LogicalKeyboardKey.escape);
        case 'back':
          await t.binding.handlePopRoute();
        default:
          Navigator.of(c).pop(11);
      }
      await t.pumpAndSettle();
      expect(answers, [key == 'pop' ? 11 : null], reason: key);
    }
  });

  testWidgets('keyboard focus activates an enabled action only', (t) async {
    final c = await _host(t);
    final answers = <int?>[];
    _open(c, choices: const [_off, _save]).then(answers.add);
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(answers, [6]);
  });

  for (final kind in ['opaque', 'quiet', 'noFilter', 'contrast']) {
    testWidgets('material and motion policy: $kind', (t) async {
      final c = await _host(
        t,
        dark: true,
        solid: kind == 'opaque',
        quiet: kind == 'quiet',
        filter: kind != 'noFilter',
        contrast: kind == 'contrast',
      );
      final result = _open(c);
      await t.pumpAndSettle();
      expect(
        find.byType(BackdropFilter),
        kind == 'quiet' ? findsOneWidget : findsNothing,
      );
      final action = find.widgetWithText(AnimatedContainer, 'Erase');
      if (kind == 'quiet') {
        expect(t.widget<AnimatedContainer>(action).duration, Duration.zero);
        expect(
          ModalRoute.of(t.element(action))!.transitionDuration,
          Duration.zero,
        );
      }
      if (kind == 'contrast') {
        final color = t.widget<Text>(find.text('Erase')).style!.color!;
        final ratio =
            (color.computeLuminance() + .05) /
            (_fill(t, 'Erase')!.computeLuminance() + .05);
        expect(ratio, greaterThanOrEqualTo(4.5));
      }
      await t.tap(find.text('Keep'));
      await t.pumpAndSettle();
      expect(await result, isNull);
    });
  }

  testWidgets('invalid preferred actions fail before presentation', (t) async {
    final c = await _host(t);
    expect(() => _open(c, choices: const []), throwsArgumentError);
    expect(
      () => _open(c, choices: const [_off], preferred: 0),
      throwsArgumentError,
    );
    for (final index in [-1, 0, 1, 2]) {
      expect(() => _open(c, preferred: index), throwsArgumentError);
    }
    expect(Navigator.of(c).canPop(), isFalse);
  });

  testWidgets(
    'UIKit receives no Dart value; a stable index maps back to its object',
    (t) async {
      final c = await _host(t, native: true, dark: true);
      final token = Object();
      final items = [
        LiquidGlassAlertAction(label: 'Run', value: token),
        LiquidGlassAlertAction(label: 'Keep', value: Object(), cancel: true),
      ];
      final sent = <MethodCall>[];
      messages.setMockMethodCallHandler(_channel, (call) async {
        sent.add(call);
        return 0;
      });
      final result = showLiquidGlassAlert<Object>(
        context: c,
        title: const Text('Go?'),
        preferredIndex: 0,
        actions: items,
      );
      items.clear();
      await t.pumpAndSettle();
      expect(sent.single.method, 'presentConfirmation');
      final config = sent.single.arguments as Map;
      expect(config['preferred'], 0);
      expect(config['dark'], isTrue);
      expect(config['actions'], [
        {
          'label': 'Run',
          'enabled': true,
          'cancel': false,
          'destructive': false,
        },
        {
          'label': 'Keep',
          'enabled': true,
          'cancel': true,
          'destructive': false,
        },
      ]);
      expect(await result, same(token));
      expect(find.byType(ClipRSuperellipse), findsNothing);
    },
  );

  testWidgets('UIKit cancellation, disabled or unknown index yield null', (
    t,
  ) async {
    final c = await _host(t, native: true);
    for (final index in [1, 2, -1, 99]) {
      messages.setMockMethodCallHandler(_channel, (call) async => index);
      final result = _open(c, choices: const [_erase, _keep, _off]);
      await t.pumpAndSettle();
      expect(await result, isNull);
      expect(Navigator.of(c).canPop(), isFalse);
    }
  });

  testWidgets(
    'UIKit receives nil for absent text and the requested presentation',
    (t) async {
      final c = await _host(t, native: true);
      final payloads = <Map>[];
      messages.setMockMethodCallHandler(_channel, (call) async {
        payloads.add(call.arguments as Map);
        return 0;
      });
      for (final style in LiquidGlassAlertStyle.values) {
        for (final message in [null, 'Message']) {
          final result = showLiquidGlassAlert<int>(
            context: c,
            style: style,
            content: message == null ? null : Text(message),
            actions: const [_erase, _keep],
          );
          await t.pumpAndSettle();
          final config = payloads.last;
          expect(config['title'], isNull);
          expect(config['message'], message);
          expect(
            config['actionSheet'],
            style == LiquidGlassAlertStyle.actionSheet,
          );
          expect(config['actions'][0]['destructive'], isTrue);
          expect(config['actions'][1]['cancel'], isTrue);
          expect(await result, 7);
        }
      }
      expect(payloads, hasLength(4));
    },
  );

  testWidgets(
    'sheet dismissal requirements cannot silently change it to a native alert',
    (t) async {
      final c = await _host(t, native: true);
      final requests = <MethodCall>[];
      messages.setMockMethodCallHandler(_channel, (call) async {
        requests.add(call);
        return null;
      });
      messages.setMockMethodCallHandler(
        SystemChannels.platform_views,
        (_) async => null,
      );
      for (final kind in [
        'locked',
        'no cancel',
        'disabled cancel',
        'preferred',
      ]) {
        final result = showLiquidGlassAlert<int>(
          context: c,
          title: const Text('Review'),
          style: LiquidGlassAlertStyle.actionSheet,
          barrierDismissible: kind == 'locked' ? false : null,
          preferredIndex: kind == 'preferred' ? 0 : null,
          actions: [
            _save,
            if (kind != 'no cancel')
              LiquidGlassAlertAction(
                label: 'Cancel',
                value: 4,
                cancel: true,
                enabled: kind != 'disabled cancel',
              ),
          ],
        );
        await t.pumpAndSettle();
        expect(requests, isEmpty);
        final route = ModalRoute.of(t.element(find.text('Review')))!;
        expect(route.barrierDismissible, kind != 'locked');
        await t.tapAt(const Offset(6, 6));
        await t.pumpAndSettle();
        if (kind == 'locked') {
          await t.sendKeyEvent(LogicalKeyboardKey.escape);
          await t.pumpAndSettle();
          expect(find.text('Review'), findsOneWidget);
          await t.tap(find.text('Save'));
          await t.pumpAndSettle();
        }
        expect(await result, kind == 'locked' ? 6 : null);
      }
    },
  );

  for (final failure in ['missing', 'rejected', 'exception']) {
    testWidgets('native $failure keeps an operable Flutter confirmation', (
      t,
    ) async {
      final c = await _host(t, native: true);
      var requests = 0;
      messages.setMockMethodCallHandler(_channel, (call) async {
        requests++;
        if (failure == 'missing') throw MissingPluginException();
        if (failure == 'exception') throw PlatformException(code: 'noWindow');
        return null;
      });
      final result = _open(c);
      await t.pumpAndSettle();
      expect(requests, 1);
      expect(find.byType(ClipRSuperellipse), findsOneWidget);
      final route = ModalRoute.of(t.element(find.text('Erase')))!;
      expect(route.barrierColor, Colors.black.withValues(alpha: .2));
      expect(find.byType(UiKitView), findsNothing);
      await t.tap(find.text('Erase'));
      await t.pumpAndSettle();
      expect(await result, 7);
    });
  }

  testWidgets(
    'programmatic pop withdraws one native alert; late reply cannot pop another',
    (t) async {
      final c = await _host(t, native: true);
      final pending = Completer<int>();
      final calls = <MethodCall>[];
      messages.setMockMethodCallHandler(_channel, (call) async {
        calls.add(call);
        return call.method == 'presentConfirmation' ? pending.future : null;
      });
      final response = _open(c);
      await t.pumpAndSettle();
      expect(calls.single.method, 'presentConfirmation');
      Navigator.of(c).pop(12);
      await t.pumpAndSettle();
      expect(await response, 12);
      expect(calls.map((e) => e.method), [
        'presentConfirmation',
        'dismissConfirmation',
      ]);
      expect(calls.last.arguments, (calls.first.arguments as Map)['id']);
      Navigator.of(
        c,
      ).push(MaterialPageRoute<void>(builder: (_) => const Text('Other')));
      await t.pumpAndSettle();
      pending.complete(0);
      await t.pumpAndSettle();
      expect(find.text('Other'), findsOneWidget);
      Navigator.of(c).pop();
      await t.pumpAndSettle();
    },
  );

  testWidgets(
    'a covering route withdraws the alert; returning creates a fresh request',
    (t) async {
      final c = await _host(t, native: true);
      final pending = <int, Completer<int>>{};
      final withdrawn = <int>[];
      messages.setMockMethodCallHandler(_channel, (call) async {
        if (call.method == 'dismissConfirmation') {
          withdrawn.add(call.arguments as int);
          return null;
        }
        final id = (call.arguments as Map)['id'] as int;
        pending[id] = Completer<int>();
        return pending[id]!.future;
      });
      final results = <int?>[];
      _open(c).then(results.add);
      await t.pumpAndSettle();
      final first = pending.keys.single;
      Navigator.of(
        c,
      ).push(MaterialPageRoute<void>(builder: (_) => const Text('Other')));
      await t.pumpAndSettle();
      expect(withdrawn, [first]);
      Navigator.of(c).pop();
      await t.pumpAndSettle();
      expect(pending, hasLength(2));
      pending[first]!.complete(0);
      await t.pumpAndSettle();
      expect(results, isEmpty);
      pending.values.last.complete(1);
      await t.pumpAndSettle();
      expect(results, [null]);
    },
  );

  testWidgets('destruction of the Navigator withdraws the native request', (
    t,
  ) async {
    final c = await _host(t, native: true);
    final pending = Completer<int>();
    final calls = <MethodCall>[];
    messages.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call);
      return call.method == 'presentConfirmation' ? pending.future : null;
    });
    final answers = <int?>[];
    _open(c).then(answers.add);
    await t.pumpAndSettle();
    expect(calls.single.method, 'presentConfirmation');
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpAndSettle();
    expect(calls.last.method, 'dismissConfirmation');
    expect(calls.last.arguments, (calls.first.arguments as Map)['id']);
    pending.complete(0);
    await t.pumpAndSettle();
    expect(answers, isNot(contains(7)));
    expect(t.takeException(), isNull);
  });
}
