import 'package:flutter/material.dart';
import 'package:flutter_adaptive_liquid_glass/flutter_adaptive_liquid_glass.dart';
import 'package:flutter_adaptive_liquid_glass_example/duo_example.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the Duo example keeps a horizontal bar on ordinary windows', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(466, 678);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const DuoExample());
    await tester.pumpAndSettle();
    expect(find.text('Placement: bottom'), findsOneWidget);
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
