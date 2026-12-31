import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_adaptive_liquid_glass/flutter_adaptive_liquid_glass.dart';
import 'package:flutter_adaptive_liquid_glass_example/duo_example.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'a shared status row keeps the same fold boundary with the keyboard open',
    (tester) async {
      const geometry = MethodChannel(
        'flutter_adaptive_liquid_glass/window-geometry',
      );
      const hinge = MethodChannel('flutter_adaptive_liquid_glass/hinge');
      final messenger = tester.binding.defaultBinaryMessenger;
      for (final channel in [geometry, hinge]) {
        messenger.setMockMethodCallHandler(channel, (_) async => null);
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      }
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(669, 951);
      tester.view.padding = tester.view.viewPadding = const FakeViewPadding(
        top: 82,
        bottom: 34,
      );
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const DuoExample());
      await tester.pumpAndSettle();
      final page = find.byType(ListView);
      expect(tester.getRect(page).top, 146);
      await messenger.handlePlatformMessage(
        geometry.name,
        const StandardMethodCodec().encodeSuccessEnvelope({
          'width': 669,
          'height': 951,
          'topBarFrame': {'x': 16, 'y': 24, 'width': 509, 'height': 48},
          'reservedRegions': [
            {
              'x': 0,
              'y': 455.5,
              'width': 669,
              'height': 40,
              'kind': 'division',
              'active': true,
            },
          ],
        }),
        (_) {},
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(page), const Rect.fromLTRB(0, 82, 669, 455.5));
      await tester.enterText(find.byType(TextField), 'Folded note');
      tester.view.padding = const FakeViewPadding(top: 82);
      tester.view.viewInsets = const FakeViewPadding(bottom: 315);
      await tester.pumpAndSettle();
      expect(tester.getRect(page), const Rect.fromLTRB(0, 82, 669, 455.5));
      expect(
        tester.getRect(find.text('History visits: 0')).top,
        greaterThan(495.5),
      );
      expect(find.text('Folded note'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('the editor keeps its draft clear of either fold axis', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(951, 669);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const DuoExample());
    await tester.enterText(find.byType(TextField), 'Field notes');
    final editor = tester.state(find.byType(EditableText));
    final page = find.byType(ListView);
    Future<void> fold(Rect bounds) async {
      tester.view.displayFeatures = [
        DisplayFeature(
          bounds: bounds,
          type: DisplayFeatureType.fold,
          state: DisplayFeatureState.postureHalfOpened,
        ),
      ];
      await tester.pumpAndSettle();
      expect(find.text('Panes: 2'), findsOneWidget);
      expect(find.bySemanticsLabel('Panes: 2'), findsOneWidget);
      expect(tester.getRect(page).overlaps(bounds), isFalse);
      expect(tester.state(find.byType(EditableText)), same(editor));
    }

    await fold(const Rect.fromLTWH(455.5, 0, 40, 669));
    expect(tester.getRect(page).right, 455.5);
    expect(tester.getRect(find.text('Panes: 2')).left, greaterThan(495.5));
    tester.view.physicalSize = const Size(669, 951);
    tester.view.padding = tester.view.viewPadding = const FakeViewPadding(
      top: 82,
      bottom: 34,
    );
    await fold(const Rect.fromLTWH(0, 455.5, 669, 40));
    expect(tester.getRect(page).bottom, 455.5);
    expect(tester.getRect(find.text('Panes: 2')).top, greaterThan(495.5));
    expect(tester.getRect(find.text('Review notes')).bottom, lessThan(455.5));
    tester.view.displayFeatures = [];
    await tester.pumpAndSettle();
    expect(find.text('Panes: 1'), findsOneWidget);
    expect(tester.getRect(page).bottom, greaterThan(800));
    expect(tester.state(find.byType(EditableText)), same(editor));
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      'Field notes',
    );
  });

  testWidgets('the Duo example keeps a horizontal bar on ordinary windows', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(466, 678);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const DuoExample());
    await tester.pumpAndSettle();
    expect(find.text('Placement: bottom'), findsOneWidget);
    final heading = tester.widget<LiquidGlassNavigationBar>(
      find.byType(LiquidGlassNavigationBar),
    );
    expect(heading.leading.single.id, 'duo-history');
    expect(heading.actions.single.id, 'duo-theme');
    expect(find.bySemanticsLabel('History visits: 0'), findsOneWidget);
    expect(find.byType(LiquidGlassAdaptiveTabScaffold), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('History'));
    await tester.pumpAndSettle();
    expect(find.text('History visits: 1'), findsOneWidget);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Profile'), findsNWidgets(2));
    await tester.enterText(find.byType(TextField), 'A note');
    final editor = tester.state(find.byType(EditableText));
    tester.view.physicalSize = const Size(951, 669);
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(EditableText)), same(editor));
    expect(find.text('A note'), findsOneWidget);
    expect(find.text('Placement: bottom'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('dark'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );
    expect(find.text('A note'), findsOneWidget);
  });

  testWidgets('section search only changes tabs when a result is chosen', (
    tester,
  ) async {
    await tester.pumpWidget(const DuoExample());
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Keep this draft');
    final search = find.bySemanticsLabel('Search');
    expect(
      tester.getRect(search).left,
      greaterThan(tester.getRect(find.bySemanticsLabel('Profile')).right),
    );
    await tester.tap(search);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Explore'), findsNWidgets(2));
    await tester.tap(search);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(LiquidGlassSearchField), 'lib');
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsOneWidget);
    await tester.tap(find.byType(ListTile));
    await tester.pumpAndSettle();
    expect(find.text('Library'), findsNWidgets(2));
    expect(find.text('Keep this draft'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
