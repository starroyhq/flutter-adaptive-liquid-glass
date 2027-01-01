part of 'presentation.dart';

// Passing a string to UIKit must not discard a key, formatting, semantics,
// a text span's recognizer, or the build method of a Text subclass.
bool _plainLabel(Widget? widget) =>
    widget == null ||
    (widget is Text &&
        widget.runtimeType == Text &&
        widget.data != null &&
        widget.key == null &&
        widget.style == null &&
        widget.strutStyle == null &&
        widget.textAlign == null &&
        widget.textDirection == null &&
        widget.locale == null &&
        widget.softWrap == null &&
        widget.overflow == null &&
        // ignore: deprecated_member_use
        widget.textScaleFactor == null &&
        widget.textScaler == null &&
        widget.maxLines == null &&
        widget.semanticsLabel == null &&
        widget.semanticsIdentifier == null &&
        widget.textWidthBasis == null &&
        widget.textHeightBehavior == null &&
        widget.selectionColor == null);

bool _supportsSystemAlert(BuildContext context) {
  final glass = LiquidGlassTheme.of(context);
  // The system already observes the device's own contrast setting. An
  // explicit app-only contrast override is checked by the native presenter.
  final systemEligible =
      LiquidGlassTheme.modeOf(context) == LiquidGlassMode.native ||
      (MediaQuery.highContrastOf(context) &&
          glass.resolve(nativeAvailable: liquidGlassNativeAvailable) ==
              LiquidGlassMode.native);
  return systemEligible &&
      LiquidGlassWindowGeometry.of(context).activeDivision == null;
}

int _nextConfirmation = 0;
const _confirmationChannel = MethodChannel(
  'flutter_adaptive_liquid_glass/confirmation',
);

class _Confirmation<T> extends StatefulWidget {
  const _Confirmation({
    required this.title,
    required this.content,
    required this.actions,
    required this.preferred,
    required this.requestSystem,
    required this.escape,
    required this.actionSheet,
    required this.semanticLabel,
  });
  final Widget? title;
  final Widget? content;
  final List<LiquidGlassAlertAction<T>> actions;
  final int? preferred;
  final bool requestSystem;
  final bool escape;
  final bool actionSheet;
  final String? semanticLabel;

  @override
  State<_Confirmation<T>> createState() => _ConfirmationState<T>();
}

class _ConfirmationState<T> extends State<_Confirmation<T>> {
  bool submitted = false;
  bool rejected = false;
  int? active;

  bool get current =>
      mounted && !submitted && ModalRoute.of(context)!.isCurrent;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.requestSystem && !rejected) {
      // A navigation change can cover this route before UIKit responds.
      ModalRoute.isCurrentOf(context);
      final eligible = _supportsSystemAlert(context);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || submitted || rejected) return;
        if (!current) {
          unawaited(withdraw());
        } else if (!eligible) {
          unawaited(withdraw());
          useFlutter();
        } else if (active == null) {
          unawaited(present());
        }
      });
    }
  }

  void useFlutter() {
    final route = ModalRoute.of(context);
    if (route is _GlassPopupRoute<T>) route.useFlutterSurface();
    setState(() => rejected = true);
  }

  Future<void> present() async {
    final id = ++_nextConfirmation;
    active = id;
    int? index;
    try {
      index = await _confirmationChannel.invokeMethod<int>(
        'presentConfirmation',
        {
          'id': id,
          'title': (widget.title as Text?)?.data,
          'message': (widget.content as Text?)?.data,
          'actionSheet': widget.actionSheet,
          'preferred': widget.preferred,
          'dark': Theme.brightnessOf(context) == Brightness.dark,
          'highContrast': MediaQuery.highContrastOf(context),
          'reduceMotion':
              LiquidGlassTheme.of(context).reduceMotion ||
              MediaQuery.disableAnimationsOf(context),
          'actions': [
            for (final a in widget.actions)
              {
                'label': a.label,
                'enabled': a.enabled,
                'cancel': a.cancel,
                'destructive': a.destructive,
              },
          ],
        },
      );
    } on MissingPluginException {
      // A Dart-only embedder may report a supported platform.
    } on PlatformException catch (e) {
      debugPrint('Confirmation unavailable: ${e.code}');
    }
    if (active != id || !mounted) return;
    active = null;
    if (!current) return;
    if (index == null) {
      useFlutter();
    } else if (index >= 0 &&
        index < widget.actions.length &&
        widget.actions[index].enabled) {
      select(index, fromSystem: true);
    } else {
      submitted = true;
      Navigator.pop<T>(context);
    }
  }

  Future<void> withdraw() async {
    final id = active;
    active = null;
    if (id == null) return;
    try {
      await _confirmationChannel.invokeMethod<void>('dismissConfirmation', id);
    } on MissingPluginException {
      // The engine may already have detached.
    } on PlatformException catch (e) {
      debugPrint('Confirmation dismissal failed: ${e.code}');
    }
  }

  void select(int index, {bool fromSystem = false}) {
    if (!current) return;
    if (!fromSystem && !LiquidGlassFeedback.canInteract(context)) return;
    final action = widget.actions[index];
    if (!action.enabled) return;
    submitted = true;
    if (!fromSystem) LiquidGlassFeedback.tap(context);
    Navigator.pop<T>(context, action.cancel ? null : action.value);
  }

  @override
  void dispose() {
    unawaited(withdraw());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.requestSystem && !rejected) return const SizedBox.expand();
    return CallbackShortcuts(
      bindings: {
        if (widget.escape)
          const SingleActivator(LogicalKeyboardKey.escape): () {
            if (current) Navigator.maybePop<T>(context);
          },
      },
      child: Focus(
        autofocus: true,
        child: _ConfirmationPanel<T>(
          spec: widget,
          select: select,
          rejected: rejected,
        ),
      ),
    );
  }
}

class _ConfirmationPanel<T> extends StatefulWidget {
  const _ConfirmationPanel({
    required this.spec,
    required this.select,
    required this.rejected,
  });
  final _Confirmation<T> spec;
  final ValueChanged<int> select;
  final bool rejected;
  @override
  State<_ConfirmationPanel<T>> createState() => _ConfirmationPanelState<T>();
}

class _ConfirmationPanelState<T> extends State<_ConfirmationPanel<T>>
    with WidgetsBindingObserver {
  final panel = GlobalKey();
  // Reparent the content when rotation or the keyboard changes the scroll
  // layout. A caller's field must keep its focus, controller and selection.
  final textBox = GlobalKey();
  final actionWindow = GlobalKey();
  late final keys = List.generate(
    widget.spec.actions.length,
    (_) => GlobalKey(),
  );
  int? held, focused, pointer;
  bool scrolling = false;
  Alignment contact = Alignment.center;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) reset();
  }

  void reset() {
    pointer = null;
    if (held != null) setState(() => held = null);
  }

  int? at(Offset position) {
    // A scrolled action may have a layout rectangle behind the heading.
    // Its clipped part cannot accept a release in the text region.
    final clip = actionWindow.currentContext?.findRenderObject();
    if (clip is! RenderBox ||
        !clip.attached ||
        !clip.size.contains(clip.globalToLocal(position))) {
      return null;
    }
    for (final (i, key) in keys.indexed) {
      if (!widget.spec.actions[i].enabled) continue;
      final box = key.currentContext?.findRenderObject();
      if (box is RenderBox &&
          box.attached &&
          box.size.contains(box.globalToLocal(position))) {
        return i;
      }
    }
    return null;
  }

  void track(int? index, Offset global) {
    final box = panel.currentContext?.findRenderObject();
    if (box is! RenderBox || box.size.isEmpty) return;
    final local = box.globalToLocal(global);
    final center = Alignment(
      2 * local.dx / box.size.width - 1,
      2 * local.dy / box.size.height - 1,
    );
    if (index == held && (index == null || center == contact)) return;
    setState(() {
      held = index;
      if (index != null) contact = center;
    });
  }

  void down(PointerDownEvent e) {
    if (pointer != null || scrolling || e.buttons != kPrimaryButton) return;
    if (!_plainLabel(widget.spec.title) || !_plainLabel(widget.spec.content)) {
      // A drag in a caller's editor, slider or selectable text belongs to it.
      final box = textBox.currentContext?.findRenderObject();
      if (box is RenderBox &&
          box.attached &&
          box.size.contains(box.globalToLocal(e.position))) {
        return;
      }
    }
    // A touch can enter an action from the text or space between actions.
    // Only a release over an enabled action commits. Scrolling cancels below.
    pointer = e.pointer;
    track(at(e.position), e.position);
  }

  void move(PointerMoveEvent e) {
    if (pointer != e.pointer) return;
    track(at(e.position), e.position);
  }

  void up(PointerUpEvent e) {
    if (pointer != e.pointer) return;
    final index = at(e.position);
    reset();
    if (index != null) widget.select(index);
  }

  bool get dark => Theme.brightnessOf(context) == Brightness.dark;
  bool get contrast => MediaQuery.highContrastOf(context);
  // UIKit owns the colors of a system alert. Flutter panels accept the
  // package's explicit palette without inheriting a host button/text theme.
  LiquidGlassColors get palette => contrast
      ? const LiquidGlassColors()
      : LiquidGlassTheme.of(context).colors;

  bool get quiet =>
      MediaQuery.disableAnimationsOf(context) ||
      LiquidGlassTheme.of(context).reduceMotion;

  TextStyle type(
    double size,
    Color color,
    FontWeight weight, {
    double line = 20,
  }) {
    // At larger sizes the alert uses a slightly smaller type style than a
    // generic body label. Keep the user's scaler and the full line box.
    final factor = MediaQuery.textScalerOf(context).scale(17) / 17;
    final adjustment = ((factor - 1) / .5).clamp(0.0, 1.0);
    final em = size - adjustment * (size == 17 ? 1 : .72);
    return TextStyle(
      inherit: false,
      fontSize: em,
      height: line / em,
      fontWeight: MediaQuery.boldTextOf(context) ? FontWeight.w700 : weight,
      color: color,
      decoration: TextDecoration.none,
      letterSpacing: -.18,
      leadingDistribution: TextLeadingDistribution.even,
    );
  }

  TextStyle get actionStyle => type(
    17,
    palette.foreground ?? (dark ? Colors.white : Colors.black),
    FontWeight.w500,
  );

  // Inline labels have less horizontal padding than full-width rows. Use
  // exactly the same space for measuring and painting the shaped text.
  static const _inlineInset = 11.0;
  static const _iconSize = 20.0;
  static const _iconSpacing = 6.0;

  bool fits(int index, double width) {
    final item = widget.spec.actions[index];
    final available =
        width -
        2 * _inlineInset -
        (item.icon == null ? 0 : _iconSize + _iconSpacing);
    if (available <= 0) return false;
    final painter = TextPainter(
      text: TextSpan(text: item.label, style: actionStyle),
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: Directionality.of(context),
      locale: Localizations.maybeLocaleOf(context),
      maxLines: 1,
    )..layout(maxWidth: available);
    final fits =
        painter.maxIntrinsicWidth <= available && !painter.didExceedMaxLines;
    painter.dispose();
    return fits;
  }

  double buttonHeight(double scale) =>
      scale < 1.5 ? 48 : math.max(48, 40 * scale + 2);

  double labelInset(String label, double width, double scale) {
    const minimum = 16.0;
    if (scale < 1.5 || width <= 2 * minimum) return minimum;
    final painter = TextPainter(
      text: TextSpan(text: label, style: actionStyle),
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: Directionality.of(context),
      locale: Localizations.maybeLocaleOf(context),
    )..layout(maxWidth: width - 2 * minimum);
    final height = painter.height;
    // Give a multi-line label more breathing room only if this won't
    // create another line or strand a single character on its own.
    final proposed = math.min(36.0, 11 * scale);
    var inset = minimum;
    if (width > 2 * proposed) {
      painter.layout(maxWidth: width - 2 * proposed);
      final lines = painter.computeLineMetrics();
      if (painter.height <= height &&
          (lines.length <= 1 || lines.last.width > 24 * scale)) {
        inset = proposed;
      }
    }
    painter.dispose();
    return inset;
  }

  Widget button(int index, double scale, {double? stackWidth}) {
    final action = widget.spec.actions[index];
    final pressed = held == index;
    final primary = widget.spec.preferred == index;
    final enabled = action.enabled;
    final base = actionStyle;
    var foreground = primary ? palette.onAccent ?? Colors.white : base.color!;
    if (!enabled) {
      foreground = dark ? const Color(0xff5c5c5c) : const Color(0xffadadad);
    } else if (action.destructive) {
      foreground = switch ((contrast, pressed)) {
        (true, _) => dark ? const Color(0xffff989b) : const Color(0xffae001c),
        (false, true) =>
          dark ? const Color(0xffff5154) : const Color(0xffff484b),
        (false, false) =>
          dark ? const Color(0xffff4245) : const Color(0xffff383c),
      };
    }
    // Tint the already-filtered panel, including the light under a press.
    // This keeps the background continuous without blurring once per action.
    final normal = contrast
        ? (dark ? const Color(0xff282828) : const Color(0xffd7d7d7))
        : (dark ? const Color(0x1cffffff) : const Color(0x1e000000));
    final accent =
        palette.accent ??
        (contrast
            ? const Color(0xff005ebc)
            : dark
            ? const Color(0xff0b9cff)
            : const Color(0xff007ff6));
    var fill = normal;
    if (primary) {
      fill = pressed
          ? Color.lerp(accent, contrast ? Colors.black : Colors.white, .22)!
          : accent;
    } else if (pressed) {
      fill = contrast
          ? (dark ? const Color(0xff313131) : const Color(0xffe5e5e5))
          : (dark ? const Color(0x0affffff) : const Color(0x0b000000));
    }
    void activate() => widget.select(index);
    final border = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(scale < 1.5 ? 24 : 32),
    );
    final label = Text(
      action.label,
      textAlign: TextAlign.center,
      style: base.copyWith(color: foreground),
    );
    final icon = action.icon;
    return Semantics(
      key: keys[index],
      container: true,
      button: true,
      enabled: enabled,
      onTap: enabled ? activate : null,
      child: FocusableActionDetector(
        enabled: enabled,
        onShowFocusHighlight: (value) {
          if (mounted) {
            setState(
              () => focused = value
                  ? index
                  : focused == index
                  ? null
                  : focused,
            );
          }
        },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              activate();
              return null;
            },
          ),
        },
        mouseCursor: enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        child: AnimatedContainer(
          duration: quiet ? Duration.zero : const Duration(milliseconds: 90),
          curve: Curves.easeOut,
          constraints: BoxConstraints(minHeight: buttonHeight(scale)),
          alignment: Alignment.center,
          padding: EdgeInsets.symmetric(
            horizontal: stackWidth == null
                ? _inlineInset
                : labelInset(
                    action.label,
                    stackWidth - (icon == null ? 0 : _iconSize + _iconSpacing),
                    scale,
                  ),
            vertical: scale < 1.5 ? 9 : 10 * scale + 1,
          ),
          decoration: ShapeDecoration(color: fill, shape: border),
          // A focus ring must not narrow the label or move either action.
          foregroundDecoration: focused == index
              ? ShapeDecoration(
                  shape: border.copyWith(
                    side: BorderSide(color: foreground, width: 2),
                  ),
                )
              : null,
          child: icon == null
              ? label
              : Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: _iconSpacing,
                  children: [
                    Icon(
                      icon,
                      color: foreground,
                      size: _iconSize,
                      applyTextScaling: false,
                    ),
                    label,
                  ],
                ),
        ),
      ),
    );
  }

  // Reference insets at increasing Dynamic Type sizes. Interpolate using
  // the host's scaled body size: Android and custom scalers can fall between
  // stops. The insets are expendable when the viewport needs the space.
  (double, double) textInsets(double space) {
    const stops = [
      (17.0, 22.0, 7.0),
      (19.0, 26.5, 10.0),
      (23.0, 38.0, 17.5),
      (28.0, 53.0, 28.0),
      (33.0, 73.0, 42.0),
      (40.0, 105.5, 65.5),
      (47.0, 127.0, 94.0),
      (53.0, 178.5, 133.5),
    ];
    final size = 17 * space;
    for (var i = 1; i < stops.length; i++) {
      final a = stops[i - 1], b = stops[i];
      if (size <= b.$1) {
        final t = (size - a.$1) / (b.$1 - a.$1);
        return (ui.lerpDouble(a.$2, b.$2, t)!, ui.lerpDouble(a.$3, b.$3, t)!);
      }
    }
    return (stops.last.$2, stops.last.$3);
  }

  Widget textRegion(double width, double space, double limit) {
    Widget? nonempty(Widget? child) =>
        child is Text && _plainLabel(child) && child.data!.isEmpty
        ? null
        : child;
    final title = nonempty(widget.spec.title);
    final content = nonempty(widget.spec.content);
    final first = title ?? content;
    if (first == null) return const SizedBox.shrink();
    final paired = title != null && content != null;
    // UIKit centers a single title or message. A title with an explanation
    // uses the leading edge and a quieter second line.
    final heading = type(
      17,
      palette.foreground ?? (dark ? const Color(0xfff3f3f3) : Colors.black),
      paired ? FontWeight.w600 : FontWeight.w500,
    );
    final body = type(
      15,
      palette.foreground?.withValues(alpha: .72) ??
          (dark ? const Color(0xffa1a1a1) : const Color(0xff6b6b6b)),
      FontWeight.w400,
      line: math.max(18.25, 20 - 4 * (space - 1)),
    );
    final scaler = MediaQuery.textScalerOf(context);
    final available = math.max(1.0, width - 60);
    var inset = 0.0;
    double measure(Widget child, TextStyle style, {bool balance = false}) {
      if (child is! Text || !_plainLabel(child)) return 0;
      final value = child.data!;
      final painter = TextPainter(
        text: TextSpan(text: value, style: style),
        textScaler: scaler,
        textDirection: Directionality.of(context),
        locale: Localizations.maybeLocaleOf(context),
      )..layout(maxWidth: available);
      var height = painter.height;
      final em = scaler.scale(style.fontSize!);
      if (balance &&
          space >= 1.5 &&
          !value.contains('\n') &&
          available > 6 * em) {
        final lines = painter.computeLineMetrics();
        if (lines.length > 1 && lines.last.width < 2.25 * em) {
          // A trailing punctuation mark can force a second line even
          // with ample room on the outside. Use up to six points of the
          // trailing margin before redistributing the last two lines.
          const extra = 6.0;
          painter.layout(maxWidth: available + extra);
          if (painter.computeLineMetrics().length < lines.length) {
            inset = -extra;
            height = painter.height;
          } else {
            painter.layout(maxWidth: available - em);
            if (painter.computeLineMetrics().length == lines.length) {
              inset = em;
              height = painter.height;
            }
          }
        }
      }
      painter.dispose();
      return height;
    }

    // Let the type grow independently of the decorative space. Compress
    // the latter first, then allow the text to scroll within its own region.
    final (top, standardGap) = textInsets(space);
    final gap = paired ? standardGap : 0.0;
    final end = (paired ? 3.0 : 4.0) + 4 * (space - 1);
    var topSpace = top, gapSpace = gap;
    if (limit.isFinite) {
      final textHeight =
          measure(first, heading) +
          (paired ? measure(content, body, balance: true) : 0);
      final availableSpace = math.max(12.0, limit - textHeight - end);
      topSpace = math.min(
        top,
        math.max(12.0, availableSpace - math.min(gap, 7.0)),
      );
      gapSpace = math.min(gap, availableSpace - topSpace);
    }
    return Padding(
      key: textBox,
      padding: EdgeInsetsDirectional.fromSTEB(30, topSpace, 24, end),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: Semantics(
                header: title != null,
                child: DefaultTextStyle(
                  textAlign: paired ? TextAlign.start : TextAlign.center,
                  style: heading,
                  child: first,
                ),
              ),
            ),
            if (paired) ...[
              SizedBox(height: gapSpace),
              Padding(
                padding: EdgeInsetsDirectional.only(end: 6 + inset),
                child: DefaultTextStyle(
                  textAlign: TextAlign.start,
                  style: body,
                  child: content,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget contents(BoxConstraints bounds, double scale) {
    final spec = widget.spec;
    final width = bounds.maxWidth;
    final indices = List.generate(spec.actions.length, (i) => i);
    final pair =
        indices.length == 2 && indices.every((i) => fits(i, (width - 40) / 2));
    final order = [
      for (final i in indices)
        if (spec.actions[i].cancel == pair) i,
      for (final i in indices)
        if (spec.actions[i].cancel != pair) i,
    ];
    final space = math.max(1.0, scale);
    final actions = Padding(
      padding: const EdgeInsets.all(16),
      child: pair
          ? Row(
              children: [
                Expanded(child: button(order.first, scale)),
                const SizedBox(width: 8),
                Expanded(child: button(order.last, scale)),
              ],
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                for (final i in order) button(i, scale, stackWidth: width - 32),
              ],
            ),
    );
    // Each viewport should fit at least one complete single-line action,
    // plus some of its neighbours. With a keyboard or a short pane prefer
    // one readable scroll area over two tiny ones.
    final half = bounds.maxHeight / 2;
    final split = half >= buttonHeight(scale) + 32 + 20 * space;
    Widget scroll(Widget child, {Key? key}) => SingleChildScrollView(
      key: key,
      primary: false,
      physics: const ClampingScrollPhysics(),
      child: child,
    );
    return Listener(
      onPointerDown: down,
      onPointerUp: up,
      onPointerMove: move,
      onPointerCancel: (e) {
        if (e.pointer == pointer) reset();
      },
      behavior: HitTestBehavior.opaque,
      child: NotificationListener<ScrollNotification>(
        onNotification: (event) {
          // A scrollable with no competing tap recognizer can announce a
          // scroll start even for a stationary finger. A real update or an
          // overscroll invalidates the tracked press, including at the edge.
          if (event is ScrollStartNotification) scrolling = true;
          if (event is ScrollUpdateNotification ||
              event is OverscrollNotification) {
            reset();
          }
          if (event is ScrollEndNotification) scrolling = false;
          return false;
        },
        child: split
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Flexible(
                    child: LayoutBuilder(
                      builder: (context, box) =>
                          scroll(textRegion(width, space, box.maxHeight)),
                    ),
                  ),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: half),
                    child: scroll(actions, key: actionWindow),
                  ),
                ],
              )
            : scroll(
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [textRegion(width, space, 0), actions],
                ),
                key: actionWindow,
              ),
      ),
    );
  }

  Widget surface(Widget child, LiquidGlassMaterialCapabilities caps) {
    final theme = LiquidGlassTheme.of(context);
    final mode = LiquidGlassTheme.modeOf(context);
    // A Flutter editor or custom action can be composited over native glass.
    // After a channel rejection do not require another platform view.
    final native = mode == LiquidGlassMode.native && !widget.rejected;
    final solid =
        mode == LiquidGlassMode.opaque ||
        contrast ||
        theme.materialQuality == LiquidGlassMaterialQuality.opaque;
    final simple =
        theme.materialQuality == LiquidGlassMaterialQuality.simplified ||
        (caps.isLowEndDevice &&
            theme.materialQuality == LiquidGlassMaterialQuality.auto);
    final blur =
        !native && !solid && caps.supportsBackdropFilter && theme.blurSigma > 0;
    final sigma = math.min(simple ? 8.0 : 12.0, theme.blurSigma * .5);
    final neutral = contrast
        ? (dark ? const Color(0xff0d0d0d) : const Color(0xfff4f4f4))
        : !blur
        ? (dark ? const Color(0xff151515) : const Color(0xffededed))
        : (dark ? const Color(0xc0191919) : const Color(0xc3ffffff));
    final color = palette.surfaceTint?.withValues(alpha: neutral.a) ?? neutral;
    const radii = BorderRadius.all(Radius.circular(34));
    final card = ColoredBox(
      color: native ? Colors.transparent : color,
      child: solid
          ? child
          : TweenAnimationBuilder<double>(
              tween: Tween(end: held == null ? 0 : 1),
              duration: quiet
                  ? Duration.zero
                  : const Duration(milliseconds: 110),
              curve: Curves.easeOut,
              builder: (context, value, child) => DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: contact,
                    radius: 1.55,
                    colors: [
                      Colors.white.withValues(
                        alpha: (dark ? .093 : .14) * value,
                      ),
                      Colors.white.withValues(alpha: 0),
                    ],
                  ),
                ),
                child: child,
              ),
              child: child,
            ),
    );
    final route = ModalRoute.of(context);
    final progress = !quiet && route is _GlassPopupRoute<T>
        ? route._confirmationProgress
        : null;
    final filter = blur
        ? ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma)
        : null;
    final shadow =
        palette.shadow ?? Colors.black.withValues(alpha: dark ? .22 : .095);
    final framed = native
        ? LiquidGlassSurface(radius: 34, child: card)
        : DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: ShapeDecoration(
              shape: RoundedSuperellipseBorder(
                borderRadius: radii,
                side: solid
                    ? BorderSide.none
                    : BorderSide(
                        color:
                            palette.border ??
                            Colors.white.withValues(alpha: dark ? .085 : .65),
                        width: .67,
                      ),
              ),
            ),
            child: card,
          );
    return AnimatedBuilder(
      animation: progress ?? kAlwaysCompleteAnimation,
      child: framed,
      builder: (context, content) {
        final value = progress?.value ?? 1;
        final entering = progress?.status == AnimationStatus.forward;
        Widget layer = Opacity(opacity: value, child: content);
        if (filter != null) {
          // Fade in the filtered sample on top of the unfiltered page.
          // An opacity layer around the filter would leave sharp text
          // visible through the glass until the last frame.
          layer = BackdropFilter(
            enabled: value > 0,
            filter: value == 1
                ? filter
                : ui.ImageFilter.compose(
                    inner: filter,
                    outer: ui.ColorFilter.mode(
                      Colors.white.withValues(alpha: value * value),
                      BlendMode.dstIn,
                    ),
                  ),
            child: layer,
          );
        }
        return Transform.scale(
          scale: entering ? 1 + .18 * (1 - value) : 1,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              shape: const RoundedSuperellipseBorder(borderRadius: radii),
              shadows: solid
                  ? const []
                  : [
                      BoxShadow(
                        color: shadow.withValues(alpha: shadow.a * value),
                        offset: const Offset(0, 5),
                        blurRadius: 32,
                      ),
                    ],
            ),
            child: ClipRSuperellipse(
              key: panel,
              borderRadius: radii,
              child: layer,
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(17) / 17;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        minimum: const EdgeInsets.symmetric(horizontal: 18),
        child: Padding(
          // Keep the panel centred in the actual safe rectangle, including
          // devices with a status bar and no bottom system inset.
          padding: EdgeInsets.symmetric(
            vertical: MediaQuery.paddingOf(context).bottom == 0 ? 14 : 26,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: scale < 1.5 ? 320 : 420),
              child: Semantics(
                scopesRoute: true,
                namesRoute: true,
                explicitChildNodes: true,
                label:
                    widget.spec.semanticLabel ??
                    _materialLabels(context)?.alertDialogLabel ??
                    _cupertinoLabels(context)?.alertDialogLabel ??
                    const DefaultMaterialLocalizations().alertDialogLabel,
                child: TweenAnimationBuilder<double>(
                  duration: quiet
                      ? Duration.zero
                      : const Duration(milliseconds: 150),
                  tween: Tween(end: quiet || held == null ? 1 : 1.015),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, child) =>
                      _PressScale(value: value, child: child!),
                  child: LayoutBuilder(
                    builder: (context, bounds) {
                      final child = contents(bounds, scale);
                      return withControlMaterial(
                        context,
                        (caps) => surface(child, caps),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The press response is painted above fixed hit and accessibility bounds.
/// Normal Transform.scale also changes localToGlobal and semantics, even with
/// transformHitTests: false.
class _PressScale extends SingleChildRenderObjectWidget {
  const _PressScale({required this.value, required super.child});
  final double value;
  @override
  _RenderPressScale createRenderObject(BuildContext context) =>
      _RenderPressScale(value);
  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPressScale renderObject,
  ) {
    renderObject.value = value;
  }
}

class _RenderPressScale extends RenderProxyBox {
  _RenderPressScale(this._value);
  double _value;
  set value(double value) {
    if (value == _value) return;
    _value = value;
    markNeedsPaint();
  }

  @override
  Rect get paintBounds => (Offset.zero & size).inflate(4);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_value == 1) {
      layer = null;
      super.paint(context, offset);
      return;
    }
    final center = size.center(Offset.zero);
    final matrix = Matrix4.translationValues(
      center.dx * (1 - _value),
      center.dy * (1 - _value),
      0,
    )..scaleByDouble(_value, _value, 1, 1);
    layer = context.pushTransform(
      needsCompositing,
      offset,
      matrix,
      super.paint,
      oldLayer: layer is TransformLayer ? layer as TransformLayer : null,
    );
  }
}
