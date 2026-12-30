import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_adaptive_liquid_glass/flutter_adaptive_liquid_glass.dart';

void main() {
  testWidgets('changing quality, transparency or contrast retains the editor', (
    tester,
  ) async {
    Widget host({
      LiquidGlassMaterialQuality quality = LiquidGlassMaterialQuality.auto,
      bool reduceTransparency = false,
      bool highContrast = false,
      bool backdrop = true,
    }) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(highContrast: highContrast),
        child: LiquidGlassMaterialCapabilitiesScope(
          capabilities: LiquidGlassMaterialCapabilities(
            supportsBackdropFilter: backdrop,
          ),
          child: LiquidGlassTheme(
            data: LiquidGlassThemeData(
              materialQuality: quality,
              reduceTransparency: reduceTransparency,
            ),
            child: const Scaffold(body: LiquidGlassSurface(child: TextField())),
          ),
        ),
      ),
    );
    await tester.pumpWidget(host());
    final field = find.byType(TextField);
    await tester.enterText(field, 'Draft 42');
    final editor = tester.state<EditableTextState>(find.byType(EditableText));
    final initial = editor.widget.controller.value;
    for (final (app, blur) in [
      (host(reduceTransparency: true), false),
      (host(quality: LiquidGlassMaterialQuality.simplified), true),
      (host(highContrast: true), false),
      (host(quality: LiquidGlassMaterialQuality.rich), true),
      (host(quality: LiquidGlassMaterialQuality.opaque), false),
      (host(backdrop: false), false),
      (host(), true),
    ]) {
      await tester.pumpWidget(app);
      await tester.pump();
      expect(find.byType(BackdropFilter), blur ? findsOneWidget : findsNothing);
      expect(tester.state(find.byType(EditableText)), same(editor));
      expect(editor.widget.controller.value, initial);
      expect(editor.widget.focusNode.hasFocus, isTrue);
    }
  });

  testWidgets('zero sigma keeps a solid fill and allocates no filter', (
    tester,
  ) async {
    for (final lowMemory in [false, true]) {
      for (final quality in LiquidGlassMaterialQuality.values) {
        await tester.pumpWidget(
          _host(
            LiquidGlassMaterialCapabilities(
              supportsBackdropFilter: true,
              isLowEndDevice: lowMemory,
            ),
            data: LiquidGlassThemeData(blurSigma: 0, materialQuality: quality),
          ),
        );
        expect(find.byType(BackdropFilter), findsNothing);
        final box = tester.widget<DecoratedBox>(
          find.descendant(
            of: find.byType(LiquidGlassSurface),
            matching: find.byType(DecoratedBox),
          ),
        );
        expect((box.decoration as BoxDecoration).color!.a, 1);
      }
    }
  });

  testWidgets('simplified blur never increases a small requested sigma', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const LiquidGlassMaterialCapabilities(
          supportsBackdropFilter: true,
          isLowEndDevice: true,
        ),
        data: const LiquidGlassThemeData(blurSigma: 2),
      ),
    );
    final filter = tester.widget<BackdropFilter>(find.byType(BackdropFilter));
    expect(filter.filter, ui.ImageFilter.blur(sigmaX: 1, sigmaY: 1));
  });

  testWidgets('rich fallback uses the public backdrop filter capability', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const LiquidGlassMaterialCapabilities(supportsBackdropFilter: true),
        data: const LiquidGlassThemeData(
          mode: LiquidGlassMode.fallback,
          materialQuality: LiquidGlassMaterialQuality.rich,
        ),
      ),
    );

    expect(find.byType(BackdropFilter), findsOneWidget);
  });

  testWidgets('low-end capability selects simplified blur', (tester) async {
    await tester.pumpWidget(
      _host(
        const LiquidGlassMaterialCapabilities(
          supportsBackdropFilter: true,
          isLowEndDevice: true,
        ),
      ),
    );

    final filter = tester.widget<BackdropFilter>(find.byType(BackdropFilter));
    expect(filter.filter, ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10));
  });

  testWidgets('reduced transparency and opaque mode avoid blur', (
    tester,
  ) async {
    for (final data in [
      const LiquidGlassThemeData(
        mode: LiquidGlassMode.fallback,
        reduceTransparency: true,
      ),
      const LiquidGlassThemeData(mode: LiquidGlassMode.opaque),
    ]) {
      await tester.pumpWidget(
        _host(
          const LiquidGlassMaterialCapabilities(supportsBackdropFilter: true),
          data: data,
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
    }
  });
}

Widget _host(
  LiquidGlassMaterialCapabilities capabilities, {
  LiquidGlassThemeData data = const LiquidGlassThemeData(
    mode: LiquidGlassMode.fallback,
  ),
}) => MaterialApp(
  home: LiquidGlassMaterialCapabilitiesScope(
    capabilities: capabilities,
    child: LiquidGlassTheme(
      data: data,
      child: const Scaffold(
        body: Center(
          child: LiquidGlassSurface(child: SizedBox(width: 120, height: 60)),
        ),
      ),
    ),
  ),
);
