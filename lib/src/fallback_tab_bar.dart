part of 'navigation.dart';

// The system bar uses a single line of fixed-size captions. Its large content
// viewer only adds text for items with a visual title.
TextStyle _caption(bool inline, bool bold) => TextStyle(
  inherit: false,
  fontSize: inline ? 12 : 10,
  height: 1.2,
  letterSpacing: inline ? 0 : .04,
  fontWeight: bold ? FontWeight.w600 : FontWeight.w500,
  decoration: TextDecoration.none,
  leadingDistribution: TextLeadingDistribution.even,
);

/// Geometry for the *bottom* bar only. UIKit's selection rectangles overlap;
/// a row of Expanded widgets cannot place either the icons or the indicator.
class _BottomLayout {
  _BottomLayout(this.group, this.tabs, this.action, this.inline);

  final Rect group;
  final List<Rect> tabs;
  final Rect? action;
  final bool inline;

  static bool isInline(BuildContext context, double width) {
    final height = MediaQuery.sizeOf(context).height;
    return width >= 520 && height > 0 && height < 500;
  }

  factory _BottomLayout.measure(
    BuildContext context,
    LiquidGlassTabBar bar,
    double width,
    List<TabSymbolImage?>? symbols,
  ) {
    final padding = MediaQuery.paddingOf(context);
    final direction = Directionality.of(context);
    final rtl = direction == TextDirection.rtl;
    final inline = isInline(context, width);
    final n = bar.items.length;
    final separate = bar.trailingAction != null;
    final height = inline ? 44.0 : 62.0;
    // In compact height the camera cutout on iPhone is beside the body
    // rather than the bottom bar. Other platforms can have a side system bar.
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    final safeLeft = inline && ios ? 0.0 : padding.left;
    final safeRight = inline && ios ? 0.0 : padding.right;
    final budget = math.max(0.0, width - safeLeft - safeRight);
    final margin = math.min(
      inline ? 38.0 : 21.0,
      math.max(0.0, (budget - n * 48 - 8 - (separate ? height + 8 : 0)) / 2),
    );
    final left = math.max(safeLeft, margin);
    final right = math.max(safeRight, margin);
    final usable = math.max(0.0, width - left - right);
    final diameter = math.min(height, usable / 2);
    final room = math.max(0.0, usable - (separate ? diameter + 8 : 0));
    final labels = List.filled(n, 0.0);
    if (bar.items.any(bar._showsTitle)) {
      final painter = TextPainter(
        textDirection: direction,
        locale: Localizations.maybeLocaleOf(context),
        maxLines: 1,
      );
      final style = _caption(inline, true);
      for (final (i, item) in bar.items.indexed) {
        if (!bar._showsTitle(item)) continue;
        painter.text = TextSpan(text: item.label, style: style);
        painter.layout();
        labels[i] = painter.width;
      }
      painter.dispose();
    }

    final (extent, cells) = inline
        ? _horizontal(labels, symbols, room, height)
        : _stacked(labels, separate, room, height);
    final x = separate
        ? (rtl ? width - right - extent : left)
        : left + (usable - extent) / 2;
    final group = Rect.fromLTWH(x, 0, extent, height);
    return _BottomLayout(
      group,
      [
        for (final cell in cells)
          cell.shift(
            Offset(x + (rtl ? extent - cell.right - cell.left : 0), 0),
          ),
      ],
      separate
          ? Rect.fromLTWH(
              rtl ? left : width - right - diameter,
              (height - diameter) / 2,
              diameter,
              diameter,
            )
          : null,
      inline,
    );
  }

  static (double, List<Rect>) _horizontal(
    List<double> labels,
    List<TabSymbolImage?>? symbols,
    double room,
    double height,
  ) {
    // Inline tabs have 6pt before the glyph, 8pt before the title and
    // 12pt at the trailing edge. Icon-only cells are a uniform 66pt even
    // for symbols of different widths.
    final desired = [
      for (final (i, width) in labels.indexed)
        symbols == null || width == 0
            ? 66.0
            : 26 + (symbols[i]?.width ?? 22) + math.min(140.0, width),
    ];
    final gaps = (desired.length + 1) * 4.0;
    final minimum = math.min(
      48.0,
      math.max(0.0, (room - gaps) / labels.length),
    );
    final total = desired.reduce((a, b) => a + b);
    final spare = minimum * labels.length;
    final factor = total > room - gaps && total > spare
        ? math.max(0.0, room - gaps - spare) / (total - spare)
        : 1.0;
    final cells = <Rect>[];
    var x = 4.0;
    for (final width in desired) {
      final w = minimum + (width - minimum) * factor;
      cells.add(Rect.fromLTWH(x, 4, w, height - 8));
      x += w + 4;
    }
    return (x, cells);
  }

  static (double, List<Rect>) _stacked(
    List<double> labels,
    bool separate,
    double room,
    double height,
  ) {
    final n = labels.length;
    final count = n + (separate ? 1 : 0);
    // Two or three controls size to content, with 4pt of glass around the
    // selection and 8pt of overlap. Larger sets share the available width.
    final widest = labels.reduce(math.max);
    final natural = math.max(86.0, widest + 32) * n + 16;
    final width = math.min(room, count < 4 ? natural : n * 120.0 + 8);
    final inner = math.max(0.0, width - 8);
    final dense = count >= 5;
    final shared = switch ((n, separate)) {
      (3, true) => 20.0,
      (4, false) => 40.0,
      (4, true) => 22.0,
      (5, false) => 33.0,
      _ => (n - 1) * 8.0,
    };
    final even = math.max(dense ? 74.0 : 94.0, (inner + shared) / n);
    // Split by measured caption width only when uniform cells would crowd
    // a long label. The portion in common never consumes a whole hit target.
    final unequal = widest + 40 > even && n > 2;
    final widths = [
      for (final label in labels) unequal ? math.max(74.0, label + 40) : even,
    ];
    final total = widths.reduce((a, b) => a + b);
    final limit =
        inner + (n - 1) * math.min(20.0, math.max(0.0, inner / n - 48));
    if (total > limit) {
      // Share any remaining space after reserving a target for every item.
      final minimum = math.min(48.0, limit / n);
      final factor = (limit - n * minimum) / (total - n * minimum);
      for (var i = 0; i < n; i++) {
        widths[i] = minimum + (widths[i] - minimum) * factor;
      }
    }
    final step = (inner - widths.reduce((a, b) => a + b)) / (n - 1);
    final cells = <Rect>[];
    var x = 4.0;
    for (final w in widths) {
      cells.add(Rect.fromLTWH(x, 4, w, height - 8));
      x += w + step;
    }
    return (width, cells);
  }

  int hit(double x, int current) {
    bool contains(Rect r) => r.left <= x && x < r.right;
    // UIKit gives the selected item first refusal in the overlapping area,
    // followed by the remaining items in their original order.
    if (current >= 0 && current < tabs.length && contains(tabs[current])) {
      return current;
    }
    final inside = tabs.indexWhere(contains);
    if (inside != -1) return inside;
    // A press that started on a tab keeps tracking outside the capsule.
    var index = 0;
    for (var i = 1; i < tabs.length; i++) {
      if ((x - tabs[i].center.dx).abs() <= (x - tabs[index].center.dx).abs()) {
        index = i;
      }
    }
    return index;
  }
}

class _FallbackTabBar extends StatelessWidget {
  const _FallbackTabBar({required this.bar});
  final LiquidGlassTabBar bar;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.hasBoundedWidth
          ? constraints.maxWidth
          : MediaQuery.sizeOf(context).width;
      if (!_BottomLayout.isInline(context, width) ||
          !bar.items.any(bar._showsTitle)) {
        return _build(context, width, null);
      }
      final symbols = [
        for (final item in bar.items)
          TabSymbolImage.resolve(context, item.sfSymbol, inline: true),
      ];
      return ListenableBuilder(
        listenable: Listenable.merge(symbols),
        builder: (context, _) => _build(context, width, symbols),
      );
    },
  );

  Widget _build(
    BuildContext context,
    double width,
    List<TabSymbolImage?>? symbols,
  ) {
    final layout = _BottomLayout.measure(context, bar, width, symbols);
    final inset = MediaQuery.paddingOf(context).bottom;
    final gap = layout.inline ? 20.0 : 21.0;
    // On iPhone the glass sits partly inside the home-indicator inset.
    // Do not also apply SafeArea here. Keep system navigation clear on
    // Android, and respect any larger inset supplied by a parent.
    final bottom = defaultTargetPlatform == TargetPlatform.iOS && inset <= 34
        ? gap
        : math.max(gap, inset);
    return Padding(
      padding: EdgeInsets.only(top: 9, bottom: bottom),
      child: SizedBox(
        width: width,
        height: layout.group.height,
        // A collapsing pane can briefly be narrower than the two glass
        // insets. Zero-width tabs leave an invalid, empty tabBar node.
        child: layout.group.width > 8
            ? _BottomControls(layout: layout, bar: bar)
            : null,
      ),
    );
  }
}

class _BottomControls extends StatefulWidget {
  const _BottomControls({required this.layout, required this.bar});
  final _BottomLayout layout;
  final LiquidGlassTabBar bar;

  @override
  State<_BottomControls> createState() => _BottomControlsState();
}

class _BottomControlsState extends State<_BottomControls>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _pointers = <int>{};
  final _viewer = OverlayPortalController();
  static const _rise = Duration(milliseconds: 200);
  late final _lift = AnimationController(vsync: this, duration: _rise);
  Timer? _delay;
  bool _action = false;
  int? _pointer, _held;
  double? _drag;
  Offset _start = Offset.zero;
  _BottomLayout get layout => widget.layout;
  LiquidGlassTabBar get bar => widget.bar;
  bool get _quiet =>
      MediaQuery.disableAnimationsOf(context) ||
      LiquidGlassTheme.of(context).reduceMotion;
  // The last regular iPhone body size is 23pt, the first accessibility
  // size is 28pt. The Flutter scaler can fall between these values.
  bool get _largeContent => MediaQuery.textScalerOf(context).scale(17) >= 27;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    nativeRouteCoverage.addListener(_checkRoute);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _checkRoute();
    if (_quiet && !_lift.isDismissed) _lift.reset();
    if (_delay != null && !_largeContent) _reset();
  }

  @override
  void didUpdateWidget(_BottomControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.layout.group != layout.group ||
        oldWidget.layout.action != layout.action ||
        !listEquals(oldWidget.layout.tabs, layout.tabs) ||
        oldWidget.bar.trailingAction?.id != bar.trailingAction?.id ||
        oldWidget.bar.showLabels != bar.showLabels ||
        oldWidget.bar.selectedIndex != bar.selectedIndex ||
        (_pointer != null &&
            !listEquals(
              oldWidget.bar.items
                  .map((e) => (e.label, e.icon, e.sfSymbol))
                  .toList(),
              bar.items.map((e) => (e.label, e.icon, e.sfSymbol)).toList(),
            )) ||
        (bar.trailingAction?.onPressed == null && _action)) {
      _reset();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _reset();
  }

  void _checkRoute() {
    if (!LiquidGlassFeedback.canInteract(context)) _reset();
  }

  @override
  void dispose() {
    _lift.dispose();
    _delay?.cancel();
    nativeRouteCoverage.removeListener(_checkRoute);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _lower() {
    _lift.animateBack(
      0,
      duration: const Duration(milliseconds: 320),
      curve: const Cubic(.24, .63, .22, 1),
    );
  }

  void _releaseLift(bool tap) {
    if (_lift.isDismissed) return;
    // Even a brief tap lifts the lens through the crossing. Submit the
    // selection on pointer up; only the visual return waits for the crest.
    final elapsed = _lift.lastElapsedDuration ?? Duration.zero;
    if (!tap || !_lift.isAnimating || elapsed >= _rise) {
      _lower();
      return;
    }
    // A new press cancels this ticker future and starts at the current lift.
    final crest = _lift.animateTo(
      .72 + .28 * _lift.value,
      duration: _rise - elapsed,
      curve: Curves.easeOutCubic,
    );
    unawaited(
      crest.then<void>((_) {
        if (mounted && (_pointer == null || _action)) _lower();
      }),
    );
  }

  void _reset({bool interrupted = true, bool tap = false}) {
    if (interrupted) _pointers.clear();
    _delay?.cancel();
    _delay = null;
    if (_viewer.isShowing) {
      final binding = WidgetsBinding.instance;
      if (binding.schedulerPhase == SchedulerPhase.persistentCallbacks) {
        // A route or window change can interrupt a press during build.
        binding.addPostFrameCallback((_) {
          if (mounted && _viewer.isShowing && _pointer == null) _viewer.hide();
        });
      } else {
        // Another finger can go down before the next frame. It has its
        // own delay and must not inherit the previous finger's preview.
        _viewer.hide();
      }
    }
    if (_pointer == null) return;
    if (!_action) _releaseLift(tap);
    setState(() {
      _pointer = _held = null;
      _drag = null;
      _action = false;
    });
  }

  void _down(PointerDownEvent event) {
    if (event.buttons != kPrimaryButton ||
        !LiquidGlassFeedback.canInteract(context)) {
      return;
    }
    _pointers.add(event.pointer);
    if (_pointers.length > 1) {
      _reset(interrupted: false);
      return;
    }
    _start = event.localPosition;
    final action = layout.action?.contains(_start) == true;
    if (action
        ? bar.trailingAction?.onPressed == null
        : !layout.group.contains(_start) ||
              _start.dx < layout.group.left + 4 ||
              _start.dx >= layout.group.right - 4) {
      return;
    }
    setState(() {
      _pointer = event.pointer;
      _action = action;
      _held = action
          ? bar.items.length
          : layout.hit(_start.dx, bar.selectedIndex);
    });
    if (!action && !_quiet) {
      _lift.animateTo(1, curve: Curves.easeOutCubic);
    }
    if (_largeContent && Overlay.maybeOf(context) != null) {
      // The iPhone viewer appears about 200ms into a press. A quick tap
      // should select without flashing a large preview.
      _delay = Timer(const Duration(milliseconds: 200), () {
        if (mounted && _held != null) _viewer.show();
      });
    }
  }

  // Once pressed, UIKit continues to track a button for about 70 points
  // outside its bounds. A drag from Search cannot turn into a tab selection.
  bool _tracksAction(Offset position) =>
      layout.action!.inflate(70).contains(position);

  void _move(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    final position = event.localPosition;
    if (_action) {
      final inside = _tracksAction(position);
      if (inside != (_held != null)) {
        setState(() => _held = inside ? bar.items.length : null);
      }
      return;
    }
    if (_drag == null && (position.dx - _start.dx).abs() < 4) return;
    setState(() {
      _held = layout.hit(position.dx, bar.selectedIndex);
      _drag = position.dx;
    });
  }

  void _up(PointerUpEvent event) {
    _pointers.remove(event.pointer);
    if (event.pointer != _pointer) return;
    final position = event.localPosition;
    final index = _action
        ? (_tracksAction(position) ? bar.items.length : null)
        : layout.hit(position.dx, bar.selectedIndex);
    // A tap can reselect the current tab. Scrubbing back to the original
    // selection cancels the change and must not trigger a second navigation.
    final unchanged = _drag != null && index == bar.selectedIndex;
    _reset(interrupted: false, tap: _drag == null);
    if (index != null && !unchanged) _activate(index);
  }

  void _activate(int index) {
    if (!LiquidGlassFeedback.canInteract(context)) return;
    if (index == bar.items.length) {
      final press = bar.trailingAction?.onPressed;
      if (press == null) return;
      LiquidGlassFeedback.tap(context);
      press();
    } else {
      if (index != bar.selectedIndex) LiquidGlassFeedback.selection(context);
      bar.onSelected(index);
    }
  }

  Widget _preview(BuildContext context) {
    final i = _held;
    if (i == null) return const SizedBox.shrink();
    final item = _action ? null : bar.items[i];
    final action = bar.trailingAction;
    final label = item?.label ?? action!.label;
    final caption = item == null || bar._showsTitle(item);
    final body = MediaQuery.textScalerOf(context).scale(17);
    final titleSize = (35 + (body - 28) * .75).clamp(35.0, 53.0);
    final dark = Theme.brightnessOf(context) == Brightness.dark;
    final color = MediaQuery.highContrastOf(context)
        ? Colors.black
        : dark
        ? const Color(0xff565657)
        : const Color(0xff686a69);
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Center(
          child: Container(
            key: const ValueKey('glass-tab-preview'),
            width: 220,
            height: 220,
            padding: caption
                ? const EdgeInsets.fromLTRB(10, 36, 10, 20)
                : EdgeInsets.zero,
            decoration: BoxDecoration(
              color: dark ? const Color(0xffc7c8c7) : const Color(0xfff2f3f2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                children: [
                  SizedBox(
                    height: 80,
                    child: TabSymbol(
                      icon:
                          item?.selectedIcon ??
                          item?.icon ??
                          action?.icon ??
                          Icons.search,
                      symbol:
                          item?.sfSymbol ??
                          (_action ? _actionSymbol(action!) : null),
                      color: color,
                      action: _action,
                      preview: true,
                    ),
                  ),
                  if (caption) const SizedBox(height: 18),
                  if (caption)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 200),
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        textScaler: TextScaler.noScaling,
                        style: _caption(false, false).copyWith(
                          fontSize: titleSize,
                          fontWeight: FontWeight.w400,
                          color: color,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final active = _action ? null : _held;
    final action = bar.trailingAction;
    final controls = Listener(
      onPointerDown: _down,
      onPointerMove: _move,
      onPointerUp: _up,
      onPointerCancel: (e) {
        _pointers.remove(e.pointer);
        if (_pointer == e.pointer) _reset(interrupted: false);
      },
      child: RawGestureDetector(
        behavior: HitTestBehavior.deferToChild,
        gestures: {
          EagerGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                EagerGestureRecognizer.new,
                (_) {},
              ),
        },
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fromRect(
              rect: layout.group,
              child: Semantics(
                role: ui.SemanticsRole.tabBar,
                container: true,
                explicitChildNodes: true,
                child: _TabTrack(
                  bar: bar,
                  layout: layout,
                  active: active,
                  drag: _drag,
                  quiet: _quiet,
                  lift: _lift,
                  activate: _activate,
                ),
              ),
            ),
            if (action != null)
              Positioned.fromRect(
                rect: layout.action!,
                child: _TabAction(
                  action: action,
                  held: _action && _held != null,
                  inline: layout.inline,
                  quiet: _quiet,
                  activate: () => _activate(bar.items.length),
                ),
              ),
          ],
        ),
      ),
    );
    if (Overlay.maybeOf(context) == null) return controls;
    return OverlayPortal(
      controller: _viewer,
      overlayChildBuilder: _preview,
      child: controls,
    );
  }
}

String? _actionSymbol(LiquidGlassAction action) =>
    action.sfSymbol ??
    (action.icon == null || action.icon == Icons.search
        ? 'magnifyingglass'
        : null);

Color _tabInk(BuildContext context) =>
    LiquidGlassTheme.of(context).colors.foreground ??
    (Theme.brightnessOf(context) == Brightness.dark
        ? const Color(0xfff3f3f3)
        : const Color(0xff191919));

class _TabTrack extends StatefulWidget {
  const _TabTrack({
    required this.bar,
    required this.layout,
    required this.active,
    required this.drag,
    required this.quiet,
    required this.lift,
    required this.activate,
  });

  final LiquidGlassTabBar bar;
  final _BottomLayout layout;
  final int? active;
  final double? drag;
  final bool quiet;
  final Animation<double> lift;
  final ValueChanged<int> activate;

  int get selected =>
      active ?? bar.selectedIndex.clamp(0, bar.items.length - 1);

  Rect get target {
    final tiles = layout.tabs;
    final tile = tiles[selected];
    if (drag == null || quiet) return tile;
    final start = tiles.first.center.dx, end = tiles.last.center.dx;
    final x = drag!.clamp(math.min(start, end), math.max(start, end));
    return tile.shift(Offset(x - tile.center.dx, 0));
  }

  @override
  State<_TabTrack> createState() => _TabTrackState();
}

class _TabTrackState extends State<_TabTrack>
    with SingleTickerProviderStateMixin {
  late final _travel = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: 1,
  );
  Rect? _from;
  Curve _curve = Curves.easeOutCubic;

  Rect _position(Rect end) => _from == null || _travel.isCompleted
      ? end
      : Rect.lerp(_from, end, _curve.transform(_travel.value))!;

  @override
  void didUpdateWidget(_TabTrack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.quiet ||
        widget.drag != null ||
        !listEquals(oldWidget.layout.tabs, widget.layout.tabs)) {
      _travel.stop();
      _from = null;
    } else if (widget.target != oldWidget.target) {
      // Interruption, release and a rejected selection all start at the
      // current lens position, including between two overlapping cells.
      _from = _position(oldWidget.target);
      _curve = oldWidget.drag != null
          ? const Cubic(.19, .85, .38, 1.12)
          : widget.active != null || widget.lift.isAnimating
          ? const Cubic(.37, .14, .37, 1)
          : Curves.easeOutCubic;
      _travel.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _travel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([_travel, widget.lift]),
    builder: (context, _) => _buildTrack(
      context,
      widget.quiet ? (widget.active == null ? 0 : 1) : widget.lift.value,
    ),
  );

  Widget _buildTrack(BuildContext context, double value) {
    final layout = widget.layout, bar = widget.bar;
    final glass = LiquidGlassTheme.of(context);
    final colors = glass.colors;
    final selected = widget.selected;
    final tiles = layout.tabs;
    final group = layout.group;
    final ink = _tabInk(context);
    final accent =
        colors.selectedForeground ??
        colors.accent ??
        colors.foreground ??
        Theme.of(context).colorScheme.primary;
    final dark = Theme.brightnessOf(context) == Brightness.dark;
    final contrast = MediaQuery.highContrastOf(context);
    final opaque =
        LiquidGlassTheme.modeOf(context) == LiquidGlassMode.opaque ||
        glass.materialQuality == LiquidGlassMaterialQuality.opaque;
    final rest =
        colors.selection ??
        (dark ? const Color(0xff393939) : const Color(0xffeaeaea));
    final raised = dark ? const Color(0xff353535) : const Color(0xfff7f7f7);
    final shadow = colors.shadow ?? Colors.black.withValues(alpha: .18);
    final lift = widget.quiet ? 0.0 : value;
    // Only the painted glass and glyphs expand. The semantic and pointer
    // rectangles stay at their resting positions.
    final enlargement = group.width > 0
        ? math.min(.075, 14 / group.width)
        : 0.0;
    final expand = lift * enlargement;
    final surface = Rect.fromCenter(
      center: group.center,
      width: group.width * (1 + expand),
      height: group.height + 4 * lift,
    );
    double move(double x) => (x - group.center.dx) * expand;
    final position = _position(widget.target);
    // The raised rim extends 8pt on either side, before the whole bar
    // expands. A two-item selection grows from 94 to 118pt; five-item
    // selections on the 402pt phone grow from 77 to 97pt.
    final extraWidth = (16 + (position.width + 16) * enlargement).round();
    final lens = Rect.fromCenter(
      center: position.center.translate(move(position.center.dx), 0),
      width: position.width + extraWidth * lift,
      height: position.height + (layout.inline ? 18 : 20) * lift,
    );
    final moving =
        !widget.quiet && (widget.drag != null || _travel.isAnimating);
    Widget contents(int index) {
      final tile = tiles[index];
      final dx = move(tile.center.dx);
      final limit = _labelWidth(index);
      final showLabel = bar._showsTitle(bar.items[index]);
      var pull = 0.0;
      if (moving && lift > 0 && !showLabel && !layout.inline && !opaque) {
        // Pull the selected glyph toward the nearest rim. Scale about the
        // opposite edge: a perspective transform can tear font glyphs on
        // Android. Keep badges, captions and hit boxes out of this stretch.
        final offset = lens.center.dx - (tile.center.dx + dx);
        final inset = lens.width / 2 - offset.abs();
        final distance = (inset - 11) / 14;
        final stretch = math.max(0.0, 1 - distance * distance);
        pull = (offset / 16).clamp(-1.0, 1.0) * lift * stretch;
      }
      Widget glyph(bool inside) => Transform.translate(
        offset: Offset(dx, 0),
        child: Transform.scale(
          scale: 1 + expand + (inside ? .175 * lift : 0),
          child: _TabContent(
            item: bar.items[index],
            showLabel: showLabel,
            inline: layout.inline,
            selected: inside,
            color: inside ? accent : ink,
            labelWidth: limit,
            rimPull: inside ? pull : 0,
          ),
        ),
      );
      if (!moving) return glyph(index == selected);
      if (!lens.overlaps(tile.shift(Offset(dx, 0)))) return glyph(false);
      // At a boundary the tinted, magnified glyph is visible only through
      // the lens. Keep a single focus target even when both versions paint.
      final local = lens.shift(-tile.topLeft);
      return Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          for (final inside in [false, true])
            ClipPath(
              clipper: _TabLensClip(local, inside),
              child: glyph(inside),
            ),
        ],
      );
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: Transform.scale(
              scaleX: surface.width / group.width,
              scaleY: surface.height / group.height,
              transformHitTests: false,
              child: _TabSurface(press: value),
            ),
          ),
        ),
        // The full height accepts a touch. The outer 4pt on each
        // horizontal edge are glass only, even for a lifted selection.
        if (group.width > 8)
          const Positioned.fill(
            left: 4,
            right: 4,
            child: Listener(behavior: HitTestBehavior.opaque),
          ),
        Positioned.fromRect(
          rect: lens.translate(-group.left, 0),
          child: IgnorePointer(
            child: DecoratedBox(
              key: const ValueKey('glass-tab-selection'),
              decoration: BoxDecoration(
                color: Color.lerp(rest, raised, value),
                border: contrast ? Border.all(color: ink, width: 1.25) : null,
                borderRadius: BorderRadius.circular(lens.height / 2),
                boxShadow: opaque || value == 0
                    ? null
                    : [
                        BoxShadow(
                          color: shadow.withValues(alpha: shadow.a * value),
                          offset: const Offset(0, 5),
                          blurRadius: 14,
                        ),
                      ],
              ),
              child: opaque || lift == 0
                  ? null
                  : CustomPaint(
                      painter: _LiftedRim(
                        lift,
                        dark,
                        surface.shift(-lens.topLeft),
                      ),
                    ),
            ),
          ),
        ),
        for (final (i, tile) in tiles.indexed)
          Positioned.fromRect(
            rect: tile.shift(Offset(-group.left, 0)),
            child: _TabTarget(
              label: bar.items[i].label,
              badge: bar.items[i].badge,
              selected: i == bar.selectedIndex,
              activate: () => widget.activate(i),
              child: contents(i),
            ),
          ),
      ],
    );
  }

  double _labelWidth(int index) {
    final cells = widget.layout.tabs;
    final cell = cells[index];
    double limit = cell.width - 8;
    for (final neighbor in [index - 1, index + 1]) {
      if (neighbor >= 0 && neighbor < cells.length) {
        final other = cells[neighbor];
        final space = (cell.center.dx - other.center.dx).abs();
        limit = math.min(limit, space + (cell.width - other.width) / 2 - 4);
      }
    }
    return math.max(0, limit);
  }
}

class _TabLensClip extends CustomClipper<Path> {
  const _TabLensClip(this.rect, this.inside);
  final Rect rect;
  final bool inside;

  @override
  Path getClip(Size size) {
    final path = Path()..fillType = PathFillType.evenOdd;
    if (!inside) path.addRect((Offset.zero & size).inflate(20));
    path.addRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(rect.height / 2)),
    );
    return path;
  }

  @override
  bool shouldReclip(_TabLensClip oldClipper) =>
      rect != oldClipper.rect || inside != oldClipper.inside;
}

/// The lifted rim shows through above and below the track. At either end it
/// wraps around the exposed side, following the curve of the whole bar.
/// No filter or offscreen copy of the page is needed for the moving lens.
class _LiftedRim extends CustomPainter {
  const _LiftedRim(this.amount, this.dark, this.surface);
  final double amount;
  final bool dark;
  final Rect surface;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final edge = RRect.fromRectAndRadius(
      rect,
      Radius.circular(size.height / 2),
    );
    final track = RRect.fromRectAndRadius(
      surface,
      Radius.circular(surface.height / 2),
    ).deflate(3 * amount);
    final exposed = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(rect)
      ..addRRect(track);
    final shade = dark ? const Color(0xff121212) : const Color(0xffe4e4e4);
    final paint = Paint()..color = shade.withValues(alpha: amount);
    canvas.save();
    canvas.clipRRect(edge.deflate(.8));
    canvas.drawPath(exposed, paint);
    canvas.restore();
    final bright = Colors.white.withValues(alpha: (dark ? .5 : .9) * amount);
    paint
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = .75
      ..shader = SweepGradient(
        colors: [
          bright,
          const Color(0xff8dd3e3).withValues(alpha: .25 * amount),
          Colors.transparent,
          bright,
          const Color(0xfff5c694).withValues(alpha: .25 * amount),
          Colors.transparent,
          bright,
        ],
      ).createShader(rect);
    canvas.drawRRect(edge.deflate(.375), paint);
  }

  @override
  bool shouldRepaint(_LiftedRim oldDelegate) =>
      oldDelegate.amount != amount ||
      oldDelegate.dark != dark ||
      oldDelegate.surface != surface;
}

class _TabSurface extends StatelessWidget {
  const _TabSurface({required this.press, this.action = false});
  final double press;
  final bool action;

  @override
  Widget build(BuildContext context) => withControlMaterial(context, (caps) {
    final dark = Theme.brightnessOf(context) == Brightness.dark;
    final glass = LiquidGlassTheme.of(context);
    final colors = glass.colors;
    final contrast = MediaQuery.highContrastOf(context);
    final solid =
        LiquidGlassTheme.modeOf(context) == LiquidGlassMode.opaque ||
        glass.materialQuality == LiquidGlassMaterialQuality.opaque;
    final simple =
        glass.materialQuality == LiquidGlassMaterialQuality.simplified ||
        (caps.isLowEndDevice &&
            glass.materialQuality == LiquidGlassMaterialQuality.auto);
    final blur = !solid && caps.supportsBackdropFilter && glass.blurSigma > 0;
    final sigma = simple
        ? math.min(12.0, glass.blurSigma * .5)
        : glass.blurSigma;
    final neutral = blur
        ? dark
              ? const Color(0xff191919)
              : Colors.white
        : dark
        ? const Color(0xff181818)
        : const Color(0xfffcfcfc);
    final alpha = simple
        ? .91
        : dark
        ? .80
        : .86;
    final base = (colors.surfaceTint ?? neutral).withValues(
      alpha: blur ? alpha : 1,
    );
    final down = dark
        ? action
              ? const Color(0xff797979)
              : const Color(0xff282828)
        : Colors.white;
    final border = contrast
        ? _tabInk(context).withValues(alpha: .65)
        : colors.border ?? (dark ? const Color(0x19ffffff) : Colors.white);
    final shadow =
        colors.shadow ?? (dark ? Colors.transparent : const Color(0x13000000));
    const radius = BorderRadius.all(Radius.circular(31));
    // The floating bar has a uniform face and a fine edge. Only the lifted
    // selection refracts the content; a diagonal sheen would shade the labels.
    final face = DecoratedBox(
      decoration: BoxDecoration(
        color: Color.lerp(base, down, press),
        borderRadius: radius,
        border: Border.all(color: border, width: contrast ? 1.25 : .8),
      ),
    );
    return DecoratedBox(
      key: ValueKey(action ? 'glass-tab-action' : 'glass-tab-group'),
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: solid || shadow.a == 0
            ? null
            : [
                BoxShadow(
                  color: shadow,
                  blurRadius: 30,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: blur
          ? ClipRRect(
              borderRadius: radius,
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                child: face,
              ),
            )
          : face,
    );
  });
}

class _TabContent extends StatelessWidget {
  const _TabContent({
    required this.item,
    required this.showLabel,
    required this.inline,
    required this.selected,
    required this.color,
    required this.labelWidth,
    required this.rimPull,
  });

  final LiquidGlassTabItem item;
  final bool showLabel;
  final bool inline;
  final bool selected;
  final Color color;
  final double labelWidth;
  final double rimPull;

  @override
  Widget build(BuildContext context) {
    final badge = item.badge;
    final icon = TabSymbol(
      icon: selected ? item.selectedIcon ?? item.icon : item.icon,
      symbol: item.sfSymbol,
      color: color,
      inline: inline,
    );
    final caption = !showLabel
        ? null
        : Text(
            item.label,
            maxLines: 1,
            softWrap: false,
            textScaler: TextScaler.noScaling,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: _caption(
              inline,
              selected || MediaQuery.boldTextOf(context),
            ).copyWith(color: color),
          );
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        if (caption == null)
          Center(
            child: inline
                ? Padding(
                    padding: const EdgeInsetsDirectional.only(start: 6),
                    child: icon,
                  )
                : rimPull == 0
                ? icon
                : Transform.scale(
                    alignment: Alignment(rimPull.sign, 0),
                    scaleX: 1 + .24 * rimPull.abs(),
                    scaleY: 1 + .19 * rimPull.abs(),
                    transformHitTests: false,
                    child: icon,
                  ),
          )
        else if (inline)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 6, end: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 26),
                  child: icon,
                ),
                const SizedBox(width: 8),
                Flexible(child: caption),
              ],
            ),
          )
        else
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(height: 30, child: Center(child: icon)),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: labelWidth),
                child: caption,
              ),
              const SizedBox(height: 2),
            ],
          ),
        if (badge != null) _TabBadge(text: badge, inline: inline),
      ],
    );
  }
}

class _TabBadge extends StatelessWidget {
  const _TabBadge({required this.text, required this.inline});
  final String text;
  final bool inline;

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: Align(
      alignment: AlignmentDirectional.topEnd,
      child: FractionallySizedBox(
        widthFactor: .5,
        child: Padding(
          padding: EdgeInsetsDirectional.only(
            start: inline ? 1 : 8,
            end: 3,
            top: inline ? 0 : 2,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.topStart,
            child: Container(
              constraints: const BoxConstraints(minWidth: 18),
              height: 18,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: const ShapeDecoration(
                color: Color(0xffff383c),
                shape: StadiumBorder(),
              ),
              alignment: Alignment.center,
              child: text.isEmpty
                  ? null
                  : Text(
                      text,
                      maxLines: 1,
                      textScaler: TextScaler.noScaling,
                      style: _caption(
                        false,
                        true,
                      ).copyWith(color: Colors.white, fontSize: 12),
                    ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _TabAction extends StatelessWidget {
  const _TabAction({
    required this.action,
    required this.held,
    required this.inline,
    required this.quiet,
    required this.activate,
  });
  final LiquidGlassAction action;
  final bool held;
  final bool inline;
  final bool quiet;
  final VoidCallback activate;

  @override
  Widget build(BuildContext context) {
    final enabled = action.onPressed != null;
    final dark = Theme.brightnessOf(context) == Brightness.dark;
    final ink = _tabInk(context);
    return _TabTarget(
      label: action.label,
      badge: action.badge,
      activate: enabled ? activate : null,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: held ? 1 : 0),
        duration: quiet ? Duration.zero : const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) => Transform.scale(
          scale: quiet ? 1 : 1 + value * .25,
          transformHitTests: false,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(child: _TabSurface(press: value, action: true)),
              Opacity(
                opacity: enabled ? 1 : .48,
                child: TabSymbol(
                  icon: action.icon ?? Icons.search,
                  symbol: _actionSymbol(action),
                  color: Color.lerp(
                    ink,
                    dark ? const Color(0xffb3b3b3) : const Color(0xffeaeaea),
                    value,
                  )!,
                  inline: inline,
                  action: true,
                ),
              ),
              if (action.badge case final badge?)
                _TabBadge(text: badge, inline: inline),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabTarget extends StatefulWidget {
  const _TabTarget({
    required this.label,
    required this.badge,
    required this.activate,
    required this.child,
    this.selected,
  });
  final String label;
  final String? badge;
  final VoidCallback? activate;
  final bool? selected;
  final Widget child;

  @override
  State<_TabTarget> createState() => _TabTargetState();
}

class _TabTargetState extends State<_TabTarget> {
  bool _focus = false, _hover = false;

  @override
  Widget build(BuildContext context) {
    final badge = widget.badge;
    final ink = _tabInk(context);
    return Semantics(
      container: true,
      excludeSemantics: true,
      role: widget.selected == null ? null : ui.SemanticsRole.tab,
      button: true,
      enabled: widget.activate != null,
      selected: widget.selected,
      label: badge == null || badge.isEmpty
          ? widget.label
          : '${widget.label}, $badge',
      onTap: widget.activate,
      child: FocusableActionDetector(
        enabled: widget.activate != null,
        mouseCursor: widget.activate == null
            ? SystemMouseCursors.basic
            : SystemMouseCursors.click,
        onShowFocusHighlight: (value) => setState(() => _focus = value),
        onShowHoverHighlight: (value) => setState(() => _hover = value),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.activate?.call();
              return null;
            },
          ),
        },
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            color: _hover ? ink.withValues(alpha: .05) : null,
            border: _focus ? Border.all(width: 2, color: ink) : null,
            borderRadius: BorderRadius.circular(31),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}
