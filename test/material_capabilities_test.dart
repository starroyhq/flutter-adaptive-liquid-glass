import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_adaptive_liquid_glass/flutter_adaptive_liquid_glass.dart';

void main() {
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
    expect(filter.filter.toString(), contains('10.0'));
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
