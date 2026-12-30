import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/material.dart';
import 'package:flutter_adaptive_liquid_glass/flutter_adaptive_liquid_glass.dart';
import 'package:flutter_adaptive_liquid_glass_example/duo_example.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
}
