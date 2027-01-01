import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_adaptive_liquid_glass/flutter_adaptive_liquid_glass.dart';
import 'package:flutter_adaptive_liquid_glass_example/component_catalog.dart';

import '../integration_test/components_test.dart'
    show
        dismissKeyboard,
        exerciseFallbackControls,
        exerciseOwnedInteractions,
        reveal;

void main() {
  testWidgets('hiding bottom tab titles keeps every destination accessible', (
    t,
  ) async {
    await t.pumpWidget(
      const ComponentCatalogApp(initialMode: LiquidGlassMode.fallback),
    );
    // Leave the Controls page with its continuously animating spinner.
    await t.tap(find.bySemanticsLabel('Search'));
    await t.pumpAndSettle();
    expect(find.text('Pickers'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Appearance'));
    await t.pumpAndSettle();
    final toggle = find.text('Show bottom tab labels');
    await reveal(t, toggle);
    await t.tap(toggle);
    await t.pumpAndSettle();
    await reveal(t, find.text('Done'));
    await t.tap(find.text('Done'));
    await t.pumpAndSettle();
    expect(find.text('Pickers'), findsNothing);
    await t.tap(find.bySemanticsLabel('Pickers'));
    await t.pumpAndSettle();
    expect(find.text('Date picker'), findsOneWidget);
    expect(
      t.widget<LiquidGlassTabBar>(find.byType(LiquidGlassTabBar)).selectedIndex,
      1,
    );
  });

  testWidgets(
    'the catalog can change fallback quality without losing a draft',
    (tester) async {
      await tester.pumpWidget(
        const LiquidGlassMaterialCapabilitiesScope(
          capabilities: LiquidGlassMaterialCapabilities(
            supportsBackdropFilter: true,
          ),
          child: ComponentCatalogApp(initialMode: LiquidGlassMode.fallback),
        ),
      );
      tester
          .widget<LiquidGlassTabBar>(find.byType(LiquidGlassTabBar))
          .onSelected(3);
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('catalog-search'));
      final editor = find.descendant(
        of: field,
        matching: find.byType(EditableText),
      );
      await tester.enterText(field, 'Pending draft');
      await dismissKeyboard(tester);
      final state = tester.state(editor);
      expect(
        find.descendant(of: field, matching: find.byType(BackdropFilter)),
        findsOneWidget,
      );
      await tester.tap(find.bySemanticsLabel('Appearance'));
      await tester.pumpAndSettle();
      final quality = find.byKey(const ValueKey('catalog-quality-opaque'));
      await reveal(tester, quality);
      await tester.tap(quality);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(quality).selected, isTrue);
      await reveal(tester, find.text('Done'));
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(tester.state(editor), same(state));
      expect(find.text('Pending draft'), findsOneWidget);
      expect(
        find.descendant(of: field, matching: find.byType(BackdropFilter)),
        findsNothing,
      );
    },
  );

  testWidgets(
    'owned interactions include long press, repeat and date scrolling',
    exerciseOwnedInteractions,
  );
  testWidgets('catalog exposes every component family with real contents', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(600, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const ComponentCatalogApp(initialMode: LiquidGlassMode.fallback),
    );
    await tester.pump(const Duration(milliseconds: 400));
    for (final type in [
      LiquidGlassSurface,
      LiquidGlassButton,
      LiquidGlassToolbar,
      LiquidGlassSlider,
      LiquidGlassSwitch,
      LiquidGlassStepper,
      LiquidGlassActivityIndicator,
      LiquidGlassProgressView,
      LiquidGlassNavigationBar,
      LiquidGlassTabBar,
      LiquidGlassSegmentedControl<int>,
    ]) {
      expect(find.byType(type), findsWidgets);
    }
    tester
        .widget<LiquidGlassTabBar>(find.byType(LiquidGlassTabBar))
        .onSelected(1);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(LiquidGlassDatePicker), findsOneWidget);
    expect(find.byType(LiquidGlassColorPicker), findsOneWidget);
    tester
        .widget<LiquidGlassTabBar>(find.byType(LiquidGlassTabBar))
        .onSelected(2);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(LiquidGlassMenuButton<String>), findsNWidgets(3));
    await tester.tap(find.byKey(const ValueKey('catalog-sheet')));
    await tester.pumpAndSettle();
    expect(find.text('Mixed layer 1'), findsOneWidget);
    final field = find.descendant(
      of: find.byKey(const ValueKey('popup-draft-1')),
      matching: find.byType(TextField),
    );
    await tester.enterText(field, '中文 👩🏽‍💻');
    await dismissKeyboard(tester);
    await reveal(tester, find.byKey(const ValueKey('popup-nest-1')));
    await tester.tap(find.byKey(const ValueKey('popup-nest-1')));
    await tester.pumpAndSettle();
    expect(find.text('Mixed layer 2'), findsOneWidget);
    await reveal(tester, find.byKey(const ValueKey('popup-close-2')));
    await tester.tap(find.byKey(const ValueKey('popup-close-2')));
    await tester.pumpAndSettle();
    await reveal(tester, field, delta: -150);
    expect(tester.widget<TextField>(field).controller!.text, '中文 👩🏽‍💻');
    await reveal(tester, find.byKey(const ValueKey('popup-close-1')));
    await tester.tap(find.byKey(const ValueKey('popup-close-1')));
    await tester.pumpAndSettle();
    tester
        .widget<LiquidGlassTabBar>(find.byType(LiquidGlassTabBar))
        .onSelected(3);
    await tester.pumpAndSettle();
    expect(find.byType(LiquidGlassSearchField), findsOneWidget);
    await tester.tap(find.text('Open search scaffold'));
    await tester.pumpAndSettle();
    expect(find.byType(LiquidGlassSearchScaffold), findsOneWidget);
    expect(find.text('First application page'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('a fit sheet is only as tall as its content', (tester) async {
    await tester.binding.setSurfaceSize(const Size(600, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const ComponentCatalogApp(initialMode: LiquidGlassMode.fallback),
    );
    await tester.pump(const Duration(milliseconds: 400));
    tester
        .widget<LiquidGlassTabBar>(find.byType(LiquidGlassTabBar))
        .onSelected(2);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey('catalog-fit-sheet')));
    await tester.pumpAndSettle();
    final panel = find.ancestor(
      of: find.text('Fit content'),
      matching: find.byType(LiquidGlassSurface),
    );
    // A medium sheet would be 500 high on this viewport.
    expect(tester.getSize(panel).height, lessThan(250));
    await tester.tap(find.byKey(const ValueKey('fit-done')));
    await tester.pumpAndSettle();
    expect(find.text('Fit content'), findsNothing);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('catalog-popup-result')))
          .data,
      'fit done',
    );
  });
  for (final height in [568.0, 844.0]) {
    testWidgets('fallback device scenario at a 390×$height viewport', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(390, height));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await exerciseFallbackControls(tester);
    });
  }
}
