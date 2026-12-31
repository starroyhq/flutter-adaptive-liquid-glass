import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_adaptive_liquid_glass/flutter_adaptive_liquid_glass.dart';

void main() => runApp(const DuoExample());

/// One controlled set of tabs, with system navigation actions on the side
/// when UIKit chooses a vertical bar. No device or orientation checks.
class DuoExample extends StatefulWidget {
  const DuoExample({super.key});

  @override
  State<DuoExample> createState() => _DuoExampleState();
}

class _DuoExampleState extends State<DuoExample> {
  static const _tabs = [
    LiquidGlassTabItem(
      label: 'Today',
      icon: Icons.sunny,
      sfSymbol: 'sun.max.fill',
    ),
    LiquidGlassTabItem(
      label: 'Explore',
      icon: Icons.auto_awesome,
      sfSymbol: 'sparkles',
    ),
    LiquidGlassTabItem(
      label: 'Library',
      icon: Icons.grid_view,
      sfSymbol: 'square.grid.2x2.fill',
    ),
    LiquidGlassTabItem(
      label: 'Profile',
      icon: Icons.account_circle,
      sfSymbol: 'person.crop.circle.fill',
    ),
  ];
  final _observer = LiquidGlassNavigatorObserver();
  int _selected = 1;
  int _visits = 0;
  ThemeMode _mode = ThemeMode.system;

  @override
  void dispose() {
    _observer.dispose();
    super.dispose();
  }

  Future<void> _search(BuildContext context) async {
    var query = '';
    final match = await showLiquidGlassSheet<int>(
      context: context,
      fitContent: true,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: [
            LiquidGlassSearchField(
              hintText: 'Find a section',
              showCancelButton: true,
              onCancelled: () => Navigator.pop(context),
              onChanged: (value) => update(() => query = value.toLowerCase()),
            ),
            for (final (index, tab) in _tabs.indexed)
              if (tab.label.toLowerCase().contains(query))
                ListTile(
                  leading: Icon(tab.icon),
                  title: Text(tab.label),
                  onTap: () => Navigator.pop(context, index),
                ),
          ],
        ),
      ),
    );
    if (mounted && match != null) setState(() => _selected = match);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    navigatorObservers: [_observer],
    themeMode: _mode,
    theme: ThemeData(colorSchemeSeed: Colors.deepPurple),
    darkTheme: ThemeData(
      colorSchemeSeed: Colors.deepPurple,
      brightness: Brightness.dark,
    ),
    builder: (_, child) => LiquidGlassAppearance(
      mode: _mode,
      child: LiquidGlassWindowGeometryScope(child: child!),
    ),
    home: Builder(
      builder: (context) {
        final geometry = LiquidGlassWindowGeometry.of(context);
        final keyboard = MediaQuery.viewInsetsOf(context).bottom;
        final appBar = LiquidGlassNavigationBar(
          title: 'Field notes',
          leading: [
            LiquidGlassAction(
              id: 'duo-history',
              label: 'History',
              icon: Icons.history,
              sfSymbol: 'clock.arrow.circlepath',
              onPressed: () => setState(() => _visits++),
            ),
          ],
          actions: [
            LiquidGlassAction(
              id: 'duo-theme',
              label: 'Appearance',
              icon: Icons.palette_outlined,
              sfSymbol: 'paintpalette',
              menu: LiquidGlassNavigationMenu(
                items: [
                  for (final mode in ThemeMode.values)
                    LiquidGlassMenuItem(
                      label: mode.name,
                      value: mode.name,
                      selected: _mode == mode,
                    ),
                ],
                onSelected: (value) =>
                    setState(() => _mode = ThemeMode.values.byName(value)),
              ),
            ),
          ],
        );
        final details = Semantics(
          container: true,
          explicitChildNodes: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('History visits: $_visits'),
              Text('Appearance: ${_mode.name}'),
              Text('Placement: ${geometry.verticalBarEdge?.name ?? 'bottom'}'),
              Text(
                'Window: ${geometry.size.width.round()} × ${geometry.size.height.round()}',
              ),
              ValueListenableBuilder<LiquidGlassHingeState?>(
                valueListenable: LiquidGlassHinge.listenable,
                builder: (_, hinge, _) {
                  final angle = hinge?.angleRadians;
                  if (angle == null) return const SizedBox.shrink();
                  return Text(
                    'Hinge: ${hinge!.status.name} · ${(angle * 180 / math.pi).round()}°',
                  );
                },
              ),
              Text('Panes: ${geometry.subScreens.length}'),
            ],
          ),
        );
        return LiquidGlassAdaptiveTabScaffold(
          appBar: appBar,
          tabBar: LiquidGlassTabBar(
            items: _tabs,
            selectedIndex: _selected,
            onSelected: (index) => setState(() => _selected = index),
            trailingAction: LiquidGlassAction(
              id: 'duo-search',
              label: 'Search',
              onPressed: () => _search(context),
            ),
          ),
          body: LayoutBuilder(
            builder: (context, constraints) {
              // The extended body ends at the window or keyboard edge.
              // Its measured height accounts for the actual heading, even
              // when the navigation controls share the status row.
              final padding = MediaQuery.paddingOf(context);
              final origin = Offset(
                geometry.safeArea.left,
                geometry.size.height -
                    keyboard -
                    constraints.maxHeight +
                    padding.top,
              );
              final viewport =
                  Offset.zero & padding.deflateSize(constraints.biggest);
              Rect local(Rect pane) => pane.shift(-origin).intersect(viewport);
              final leading = geometry.subScreenFor(
                textDirection: Directionality.of(context),
              );
              final editor = local(leading);
              final other = geometry.subScreens
                  .where((p) => p != leading)
                  .map(local)
                  .where((p) => !p.isEmpty)
                  .firstOrNull;
              return SafeArea(
                child: Stack(
                  children: [
                    Positioned.fromRect(
                      rect: editor.isEmpty ? viewport : editor,
                      child: ListView(
                        padding: const EdgeInsets.all(20),
                        children: [
                          Text(
                            _tabs[_selected].label,
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 12),
                          other == null ? details : const SizedBox.shrink(),
                          const SizedBox(height: 20),
                          const LiquidGlassSurface(
                            padding: EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 8,
                            ),
                            child: TextField(
                              decoration: InputDecoration(
                                hintText: 'Write a note',
                                border: InputBorder.none,
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: LiquidGlassButton(
                              id: 'duo-alert',
                              label: 'Review notes',
                              onPressed: () => showLiquidGlassAlert<void>(
                                context: context,
                                title: const Text('Notes saved'),
                                actions: const [
                                  LiquidGlassAlertAction(
                                    label: 'Done',
                                    value: null,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (other != null)
                      Positioned.fromRect(
                        rect: other,
                        child: SingleChildScrollView(
                          primary: false,
                          padding: const EdgeInsets.all(20),
                          child: details,
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        );
      },
    ),
  );
}
