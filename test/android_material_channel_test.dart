import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_adaptive_liquid_glass/flutter_adaptive_liquid_glass.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'a delayed Android capability reply upgrades backgrounds without resetting content',
    (tester) async {
      const channel = MethodChannel(
        'flutter_adaptive_liquid_glass/capabilities',
      );
      final messenger = tester.binding.defaultBinaryMessenger;
      final reply = Completer<Map<String, bool>>();
      final requests = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) {
        requests.add(call.method);
        return reply.future;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await tester.pumpWidget(
        MaterialApp(
          home: LiquidGlassAppearance(
            mode: ThemeMode.system,
            child: Scaffold(
              body: Column(
                children: [
                  const LiquidGlassSurface(child: TextField()),
                  Expanded(
                    child: LiquidGlassSurface(
                      child: ListView.builder(
                        itemExtent: 60,
                        itemCount: 40,
                        itemBuilder: (_, index) => Text('Row $index'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(requests, ['getCapabilities']);
      expect(find.byType(BackdropFilter), findsNothing);
      final field = find.byType(TextField);
      final editor = find.byType(EditableText);
      final list = find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      );
      final position = tester.state<ScrollableState>(list).position;
      position.jumpTo(180);
      await tester.enterText(field, '草稿 draft');
      const value = TextEditingValue(
        text: '草稿 draft',
        selection: TextSelection.collapsed(offset: 1),
        composing: TextRange(start: 0, end: 2),
      );
      tester.testTextInput.updateEditingValue(value);
      await tester.pump();
      final state = tester.state<EditableTextState>(editor);
      expect(state.widget.controller.value, value);
      expect(state.widget.focusNode.hasFocus, isTrue);

      reply.complete({'supportsBackdropFilter': true, 'isLowEndDevice': true});
      await tester.pump();
      await tester.pump();
      final filters = tester.widgetList<BackdropFilter>(
        find.byType(BackdropFilter),
      );
      expect(filters, hasLength(2));
      for (final filter in filters) {
        expect(filter.filter, ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10));
      }
      expect(tester.state(editor), same(state));
      expect(state.widget.controller.value, value);
      expect(state.widget.focusNode.hasFocus, isTrue);
      expect(tester.state<ScrollableState>(list).position, same(position));
      expect(position.pixels, 180);
      expect(requests, ['getCapabilities']);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
