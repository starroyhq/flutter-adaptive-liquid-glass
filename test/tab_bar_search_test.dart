import 'package:flutter/cupertino.dart' show CupertinoApp;
import 'package:flutter/material.dart';
import 'package:flutter_adaptive_liquid_glass/flutter_adaptive_liquid_glass.dart';
import 'package:flutter_test/flutter_test.dart';

const _tabs = [
  LiquidGlassTabItem(label: 'Inbox', icon: Icons.inbox),
  LiquidGlassTabItem(label: 'Sessions', icon: Icons.chat_bubble_outline),
  LiquidGlassTabItem(label: 'Account', icon: Icons.person_outline),
];

Widget _host(Widget child) => MaterialApp(
  home: LiquidGlassTheme(
    data: const LiquidGlassThemeData(mode: LiquidGlassMode.fallback),
    child: child,
  ),
);

void main() {
  testWidgets('both search placements pass through icon-only tabs', (t) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    for (final placement in LiquidGlassSearchPlacement.values) {
      final indices = <int>[];
      final searches = <bool>[];
      await t.pumpWidget(
        _host(
          LiquidGlassSearchScaffold(
            body: const Text('Body'),
            tabs: _tabs,
            showTabLabels: false,
            selectedIndex: 1,
            searchPlacement: placement,
            searchLabel: 'Find',
            onTabChanged: indices.add,
            searchController: controller,
            searchActive: false,
            onSearchActiveChanged: searches.add,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Sessions'), findsNothing);
      expect(find.bySemanticsLabel('Sessions'), findsOneWidget);
      await t.tap(find.bySemanticsLabel('Inbox'));
      if (placement == LiquidGlassSearchPlacement.tabBar) {
        await t.tap(find.bySemanticsLabel('Find'));
        expect(searches, [true]);
      } else {
        expect(searches, isEmpty);
        expect(find.byType(LiquidGlassSearchField), findsOneWidget);
      }
      expect(indices, [0]);
    }
  });

  testWidgets(
    'More keeps its title and reflects live badges and availability',
    (t) async {
      final choices = <int>[];
      final events = <String>[];
      Widget page({String badge = '1', bool enabled = false, int index = 0}) =>
          _host(
            Scaffold(
              bottomNavigationBar: LiquidGlassTabBar(
                items: [
                  ..._tabs,
                  const LiquidGlassTabItem(label: 'Notes', icon: Icons.notes),
                  LiquidGlassTabItem(
                    label: 'Books',
                    icon: Icons.book,
                    badge: badge,
                  ),
                ],
                showLabels: false,
                selectedIndex: index,
                onSelected: choices.add,
                trailingAction: LiquidGlassAction(
                  id: 'find',
                  label: 'Find',
                  onPressed: enabled ? () => events.add(badge) : null,
                ),
              ),
            ),
          );
      await t.pumpWidget(page());
      expect(find.text('Inbox'), findsNothing);
      expect(find.text('More'), findsOneWidget);
      await t.tap(find.bySemanticsLabel('More'));
      await t.pumpAndSettle();
      expect(find.text('More'), findsNWidgets(2));
      expect(find.text('Books'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      await t.tap(find.text('Find'));
      await t.pumpAndSettle();
      expect(events, isEmpty);
      expect(find.text('Books'), findsOneWidget);
      await t.pumpWidget(page(enabled: true, badge: '9'));
      await t.pumpAndSettle();
      expect(find.text('9'), findsOneWidget);
      expect(find.text('1'), findsNothing);
      await t.tap(find.text('Find'));
      await t.pumpAndSettle();
      expect(events, ['9']);
      expect(choices, isEmpty);
      await t.tap(find.bySemanticsLabel('More'));
      await t.pumpAndSettle();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('Books'), findsNothing);
      await t.tap(find.bySemanticsLabel('More'));
      await t.pumpAndSettle();
      await t.pumpWidget(page(index: 3));
      await t.pumpAndSettle();
      expect(find.text('Books'), findsNothing);
      expect(choices, isEmpty);
      expect(events, ['9']);
    },
  );

  testWidgets('returning from More leaves a dismissed editor unfocused', (
    tester,
  ) async {
    final selected = <int>[];
    final focus = FocusNode();
    addTearDown(focus.dispose);
    Widget host({bool action = true}) => _host(
      LiquidGlassAdaptiveTabScaffold(
        body: Column(
          children: [
            TextField(focusNode: focus),
            Builder(
              builder: (context) => GestureDetector(
                onTap: () => FocusScope.of(context).unfocus(),
                child: const Text('Done'),
              ),
            ),
          ],
        ),
        tabBar: LiquidGlassTabBar(
          selectedIndex: 0,
          onSelected: selected.add,
          items: const [
            ..._tabs,
            LiquidGlassTabItem(label: 'Notes', icon: Icons.notes),
            LiquidGlassTabItem(label: 'Books', icon: Icons.book),
          ],
          trailingAction: action
              ? LiquidGlassAction(id: 'find', label: 'Find', onPressed: () {})
              : null,
        ),
      ),
    );
    await tester.pumpWidget(host());
    await tester.enterText(find.byType(TextField), 'Draft123');
    expect(focus.hasFocus, isTrue);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isFalse);
    await tester.tap(find.bySemanticsLabel('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Books'));
    await tester.pumpAndSettle();
    expect(selected, [4]);
    expect(find.text('Draft123'), findsOneWidget);
    expect(focus.hasFocus, isFalse);
    // E.g. expanding an iPad window removes the More slot. The removed
    // control must not restore a still older focus target.
    await tester.pumpWidget(host(action: false));
    await tester.pumpAndSettle();
    expect(find.text('Draft123'), findsOneWidget);
    expect(focus.hasFocus, isFalse);
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);
    await tester.tap(find.bySemanticsLabel('More'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);
  });

  testWidgets(
    'More keeps the fifth tab and search reachable in narrow layouts',
    (tester) async {
      for (final direction in TextDirection.values) {
        for (final width in [320.0, 390.0]) {
          final selections = <int>[];
          var searches = 0;
          await tester.pumpWidget(
            _host(
              Scaffold(
                body: Center(
                  child: Directionality(
                    textDirection: direction,
                    child: SizedBox(
                      width: width,
                      child: LiquidGlassTabBar(
                        items: [
                          for (var i = 0; i < 5; i++)
                            LiquidGlassTabItem(
                              label: 'T$i',
                              icon: Icons.folder,
                            ),
                        ],
                        selectedIndex: 0,
                        onSelected: selections.add,
                        trailingAction: LiquidGlassAction(
                          id: 'find',
                          label: 'Search',
                          onPressed: () => searches++,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          for (var i = 0; i < 4; i++) {
            final item = find.bySemanticsLabel('T$i');
            expect(tester.getSize(item).width, greaterThanOrEqualTo(48));
            await tester.tap(item);
            await tester.pumpAndSettle();
          }
          final more = find.bySemanticsLabel('More');
          expect(find.text('T4'), findsNothing);
          expect(find.text('Search'), findsNothing);
          final last = tester.getRect(find.bySemanticsLabel('T3'));
          final button = tester.getRect(more);
          expect(button.width, greaterThanOrEqualTo(48));
          if (direction == TextDirection.ltr) {
            expect(button.center.dx, greaterThan(last.center.dx));
          } else {
            expect(button.center.dx, lessThan(last.center.dx));
          }
          for (final label in ['T4', 'Search']) {
            await tester.tap(more);
            await tester.pumpAndSettle();
            final row = find.text(label);
            expect(row, findsOneWidget);
            expect(
              tester.getSize(find.widgetWithText(InkWell, label)).height,
              greaterThanOrEqualTo(48),
            );
            await tester.tap(row);
            await tester.pumpAndSettle();
            expect(more, findsOneWidget);
          }
          expect(searches, 1);
          expect(selections, [0, 1, 2, 3, 4]);
          expect(tester.takeException(), isNull);
        }
      }
    },
  );

  for (final host in ['CupertinoApp', 'WidgetsApp']) {
    testWidgets('More opens without Material delegates in $host', (t) async {
      final choices = <int>[];
      var searches = 0;
      final home = Align(
        alignment: Alignment.bottomCenter,
        child: LiquidGlassTabBar(
          items: const [
            ..._tabs,
            LiquidGlassTabItem(label: 'Notes', icon: Icons.notes),
            LiquidGlassTabItem(label: 'Books', icon: Icons.book, badge: '3'),
          ],
          selectedIndex: 1,
          showLabels: false,
          onSelected: choices.add,
          trailingAction: LiquidGlassAction(
            id: 'find',
            label: 'Find',
            onPressed: () => searches++,
          ),
        ),
      );
      await t.pumpWidget(
        host == 'CupertinoApp'
            ? CupertinoApp(home: home)
            : WidgetsApp(
                color: Colors.black,
                onGenerateRoute: (settings) => PageRouteBuilder<void>(
                  settings: settings,
                  pageBuilder: (_, _, _) => home,
                ),
              ),
      );
      final more = find.bySemanticsLabel('More');
      expect(
        Localizations.of<MaterialLocalizations>(
          t.element(more),
          MaterialLocalizations,
        ),
        isNull,
      );
      for (final choice in ['Books', 'Find']) {
        await t.tap(more);
        await t.pumpAndSettle();
        expect(find.text('3'), findsOneWidget);
        await t.tap(find.text(choice));
        await t.pumpAndSettle();
      }
      expect(choices, [4]);
      expect(searches, 1);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('More follows label visibility and discards stale results', (
    t,
  ) async {
    final log = <String>[];
    final navigator = GlobalKey<NavigatorState>();
    Widget shell({
      bool labels = false,
      String id = 'find',
      bool remove = false,
    }) => MaterialApp(
      navigatorKey: navigator,
      home: Scaffold(
        bottomNavigationBar: remove
            ? null
            : LiquidGlassTabBar(
                showLabels: labels,
                selectedIndex: 0,
                items: const [
                  ..._tabs,
                  LiquidGlassTabItem(label: 'Notes', icon: Icons.notes),
                  LiquidGlassTabItem(label: 'Books', icon: Icons.book),
                ],
                onSelected: (index) => log.add('$labels:$index'),
                trailingAction: LiquidGlassAction(
                  id: id,
                  label: 'Search',
                  onPressed: () => log.add(id),
                ),
              ),
      ),
    );
    final more = find.bySemanticsLabel('More');
    await t.pumpWidget(shell());
    await t.tap(more);
    await t.pumpAndSettle();
    expect(find.text('Inbox'), findsNothing);
    await t.pumpWidget(shell(labels: true));
    await t.pumpAndSettle();
    expect(find.text('Inbox'), findsOneWidget);
    await t.tap(find.text('Books'));
    await t.pumpAndSettle();
    expect(log, ['true:4']);

    await t.tap(more);
    await t.pumpAndSettle();
    await t.pumpWidget(shell(id: 'locate'));
    await t.pumpAndSettle();
    expect(navigator.currentState!.canPop(), isFalse);
    await t.tap(more);
    await t.pumpAndSettle();
    final cover = MaterialPageRoute<void>(builder: (_) => const Text('Cover'));
    navigator.currentState!.push(cover);
    await t.pumpAndSettle();
    await t.pumpWidget(shell(remove: true));
    await t.pumpAndSettle();
    expect(cover.isCurrent, isTrue);
    navigator.currentState!.pop();
    await t.pumpAndSettle();
    expect(navigator.currentState!.canPop(), isFalse);
    expect(find.text('Books'), findsNothing);

    await t.pumpWidget(shell());
    await t.tap(more);
    await t.pumpAndSettle();
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(log, ['true:4']);
  });

  testWidgets('More fits enlarged labels and badges in a narrow window', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(230, 520);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    final choices = <int>[];
    await t.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(3)),
          child: child!,
        ),
        home: Scaffold(
          bottomNavigationBar: LiquidGlassTabBar(
            items: const [
              ..._tabs,
              LiquidGlassTabItem(label: 'Notes', icon: Icons.notes),
              LiquidGlassTabItem(
                label: 'Saved books',
                icon: Icons.book,
                badge: '9999+',
              ),
            ],
            onSelected: choices.add,
            selectedIndex: 1,
            showLabels: false,
            trailingAction: const LiquidGlassAction(id: 'find', label: 'Find'),
          ),
        ),
      ),
    );
    await t.tap(find.bySemanticsLabel('More'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.text('9999+'), findsOneWidget);
    await t.tapAt(
      t.getTopLeft(find.text('Saved books')) + const Offset(12, 12),
    );
    await t.pumpAndSettle();
    expect(choices, [4]);
  });

  testWidgets('a trailing action sits after the tabs and keeps the tab', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var selected = 0, searched = 0;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) => Scaffold(
            bottomNavigationBar: LiquidGlassTabBar(
              items: _tabs,
              selectedIndex: selected,
              onSelected: (value) => setState(() => selected = value),
              trailingAction: LiquidGlassAction(
                id: 'search',
                label: 'Search',
                onPressed: () => searched++,
              ),
            ),
          ),
        ),
      ),
    );
    final search = find.bySemanticsLabel('Search');
    expect(search, findsOneWidget);
    expect(
      tester.getCenter(search).dx,
      greaterThan(tester.getCenter(find.text('Account')).dx),
    );
    expect(tester.getSize(search).height, greaterThanOrEqualTo(48));
    await tester.tap(search);
    await tester.pump();
    expect(searched, 1);
    expect(selected, 0);
    semantics.dispose();
  });

  testWidgets('without a trailing action the tab bar is unchanged', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        Scaffold(
          bottomNavigationBar: LiquidGlassTabBar(
            items: _tabs,
            selectedIndex: 0,
            onSelected: (_) {},
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.search), findsNothing);
  });

  group('tab bar search placement', () {
    Widget scaffold(
      TextEditingController controller,
      ValueNotifier<bool> active,
    ) => _host(
      ValueListenableBuilder<bool>(
        valueListenable: active,
        builder: (_, value, _) => LiquidGlassSearchScaffold(
          searchPlacement: LiquidGlassSearchPlacement.tabBar,
          tabs: _tabs,
          selectedIndex: 1,
          onTabChanged: (_) {},
          searchController: controller,
          searchActive: value,
          onSearchActiveChanged: (next) => active.value = next,
          searchHint: 'Search conversations',
          body: const Center(child: Text('Body')),
          searchResults: const Center(child: Text('Results')),
        ),
      ),
    );

    testWidgets('the button opens a docked field that closes again', (
      tester,
    ) async {
      final controller = TextEditingController();
      final active = ValueNotifier(false);
      addTearDown(controller.dispose);
      addTearDown(active.dispose);
      await tester.pumpWidget(scaffold(controller, active));
      // At rest: no field, tabs with the search button.
      expect(find.byType(LiquidGlassSearchField), findsNothing);
      expect(find.text('Body'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Search conversations'));
      await tester.pumpAndSettle();
      expect(active.value, isTrue);
      expect(find.byType(LiquidGlassTabBar), findsNothing);
      expect(find.text('Results'), findsOneWidget);
      final field = tester.getRect(find.byType(LiquidGlassSearchField));
      final screen = tester.getSize(find.byType(Scaffold));
      // Docked at the bottom.
      expect(field.center.dy, greaterThan(screen.height / 2));
      await tester.tap(find.bySemanticsLabel('Close'));
      await tester.pumpAndSettle();
      expect(active.value, isFalse);
      expect(find.byType(LiquidGlassTabBar), findsOneWidget);
      expect(find.text('Body'), findsOneWidget);
    });

    testWidgets('the docked field rides above the keyboard', (tester) async {
      final controller = TextEditingController();
      final active = ValueNotifier(true);
      addTearDown(controller.dispose);
      addTearDown(active.dispose);
      await tester.pumpWidget(scaffold(controller, active));
      await tester.pumpAndSettle();
      final before = tester.getRect(find.byType(LiquidGlassSearchField));
      tester.view.viewInsets = const FakeViewPadding(bottom: 900);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      final after = tester.getRect(find.byType(LiquidGlassSearchField));
      expect(after.bottom, lessThan(before.bottom));
      expect(tester.takeException(), isNull);
    });
  });
}
