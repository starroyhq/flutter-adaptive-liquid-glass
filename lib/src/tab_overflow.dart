part of 'navigation.dart';

/// The page behind a compact bar's fifth slot when there are six controls.
/// The system More controller's rows fall outside the embedded bar's viewport.
class _TabOverflow extends StatefulWidget {
  const _TabOverflow({required this.bar});
  final LiquidGlassTabBar bar;

  @override
  State<_TabOverflow> createState() => _TabOverflowState();
}

class _TabOverflowState extends State<_TabOverflow> {
  PageRoute<int>? _page;
  late final _contents = ValueNotifier(widget.bar);
  final _returnFocus = FocusNode(skipTraversal: true);

  void _close() {
    final page = _page;
    _page = null;
    if (page == null) return;
    // A rotation to a system side bar or a change in destinations can
    // remove this slot while the Navigator is in the middle of a build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (page.isActive) page.navigator?.removeRoute(page);
    });
  }

  @override
  void didUpdateWidget(_TabOverflow oldWidget) {
    super.didUpdateWidget(oldWidget);
    final page = _page;
    if (page == null) return;
    final before = oldWidget.bar, after = widget.bar;
    if (before.selectedIndex != after.selectedIndex ||
        before.trailingAction?.id != after.trailingAction?.id ||
        before.trailingAction?.label != after.trailingAction?.label ||
        !listEquals(
          before.items.map((e) => e.label).toList(),
          after.items.map((e) => e.label).toList(),
        )) {
      _close();
    } else {
      // This page lives in another overlay entry. Publish badge, icon and
      // enabled-state changes after the originating route has finished build.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _page == page) _contents.value = widget.bar;
      });
    }
  }

  @override
  void dispose() {
    _close();
    _contents.dispose();
    _returnFocus.dispose();
    super.dispose();
  }

  Future<void> _more() async {
    if (_page != null || !LiquidGlassFeedback.canInteract(context)) return;
    final navigator = Navigator.of(context);
    // Unfocusing a route's entire scope can leave the previous editor in its
    // focus history. Returning from More would reopen the keyboard and hide
    // the tabs. Clear only dormant history, before the Navigator saves it.
    // Leaving focus on this temporary slot would restore the editor when a
    // wider layout removes More.
    final scope = FocusScope.of(context);
    if (!scope.hasFocus && scope.focusedChild != null) {
      _returnFocus
        ..requestFocus()
        ..unfocus();
    }
    final themes = InheritedTheme.capture(from: context, to: navigator.context);
    final theme = LiquidGlassTheme.of(context);
    final direction = Directionality.of(context);
    final contents = _contents..value = widget.bar;
    final page = _page = PageRouteBuilder<int>(
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (context, _, _) => themes.wrap(
        LiquidGlassTheme(
          data: theme,
          child: Directionality(
            textDirection: direction,
            child: ValueListenableBuilder(
              valueListenable: contents,
              builder: (context, bar, _) => _MorePage(
                visible: _visible(context, bar),
                last: bar.items.last,
                action: bar.trailingAction!,
                showLabels: bar.showLabels,
              ),
            ),
          ),
        ),
      ),
    );
    final result = await navigator.push(page);
    if (!mounted || _page != page) return;
    _page = null;
    if (result == null || !LiquidGlassFeedback.canInteract(context)) return;
    if (result == widget.bar.items.length) {
      final press = widget.bar.trailingAction?.onPressed;
      if (press == null) return;
      LiquidGlassFeedback.tap(context);
      press();
    } else if (result >= 0 && result < widget.bar.items.length) {
      widget.bar.onSelected(result);
    }
  }

  static List<LiquidGlassTabItem> _visible(
    BuildContext context,
    LiquidGlassTabBar bar,
  ) {
    final material = Localizations.of<MaterialLocalizations>(
      context,
      MaterialLocalizations,
    );
    return [
      ...bar.items.take(4),
      LiquidGlassTabItem._more(material?.moreButtonTooltip ?? 'More'),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final bar = widget.bar;
    return Focus(
      focusNode: _returnFocus,
      includeSemantics: false,
      child: LiquidGlassTabBar(
        items: _visible(context, bar),
        showLabels: bar.showLabels,
        selectedIndex: bar.selectedIndex,
        onSelected: (index) {
          if (index == 4) {
            unawaited(_more());
          } else {
            bar.onSelected(index);
          }
        },
      ),
    );
  }
}

class _MorePage extends StatelessWidget {
  const _MorePage({
    required this.visible,
    required this.last,
    required this.action,
    required this.showLabels,
  });
  final List<LiquidGlassTabItem> visible;
  final LiquidGlassTabItem last;
  final LiquidGlassAction action;
  final bool showLabels;

  @override
  Widget build(BuildContext context) {
    final colors = LiquidGlassTheme.of(context).colors;
    final dark = Theme.brightnessOf(context) == Brightness.dark;
    final accent =
        colors.selectedForeground ??
        colors.accent ??
        Theme.of(context).colorScheme.primary;
    final ink = dark ? Colors.white : Colors.black;
    final divider = Divider(
      color: ink.withValues(alpha: .16),
      thickness: .5,
      height: .5,
      indent: 53,
    );
    void close([int? value]) {
      if (ModalRoute.isCurrentOf(context) == true) {
        Navigator.pop(context, value);
      }
    }

    Widget row(LiquidGlassTabItem item, int index, bool enabled) {
      final color = enabled ? ink : ink.withValues(alpha: .38);
      final name = Text(
        item.label,
        style: TextStyle(inherit: false, color: color, fontSize: 17),
      );
      final badge = item.badge;
      final count = badge == null
          ? null
          : ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 54),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Badge(
                  label: badge.isEmpty
                      ? null
                      : Text(badge, textScaler: TextScaler.noScaling),
                ),
              ),
            );
      return Semantics(
        button: true,
        enabled: enabled,
        child: InkWell(
          onTap: enabled ? () => close(index) : null,
          enableFeedback: false,
          splashFactory: NoSplash.splashFactory,
          highlightColor: ink.withValues(alpha: .12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 53),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
              child: LayoutBuilder(
                builder: (context, box) {
                  // Give large labels the full line before shrinking them
                  // to a sliver between fixed-size accessories.
                  if (box.maxWidth <
                      62 + MediaQuery.textScalerOf(context).scale(68)) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [name, ?count],
                    );
                  }
                  return Row(
                    children: [
                      SizedBox(
                        width: 24,
                        child: TabSymbol(
                          icon: item.icon,
                          symbol: item.sfSymbol,
                          inline: true,
                          color: enabled ? accent : color,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(child: name),
                      ?count,
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 24,
                        applyTextScaling: false,
                        color: ink.withValues(alpha: .35),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: dark ? Colors.black : Colors.white,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Semantics(
              header: true,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  visible.last.label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    inherit: false,
                    color: ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            divider,
            row(last, 4, true),
            divider,
            row(
              LiquidGlassTabItem(
                label: action.label,
                icon: action.icon ?? Icons.search,
                sfSymbol: _actionSymbol(action),
                badge: action.badge,
              ),
              5,
              action.onPressed != null,
            ),
            divider,
          ],
        ),
      ),
      bottomNavigationBar: LiquidGlassTabBar(
        items: visible,
        showLabels: showLabels,
        selectedIndex: 4,
        onSelected: (index) => close(index == 4 ? null : index),
      ),
    );
  }
}
