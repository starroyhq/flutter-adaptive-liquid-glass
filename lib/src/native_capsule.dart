import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'native_button_layout.dart';
import 'native_icon_raster.dart';
import 'theme.dart';
import 'native_visibility.dart';
import 'feedback.dart';

/// Whether a native capsule event may still invoke its action.
bool nativeCapsuleActionAllowed(BuildContext context) =>
    LiquidGlassFeedback.canInteract(context);

@immutable
class NativeCapsuleItem {
  const NativeCapsuleItem({
    required this.id,
    required this.label,
    this.title,
    this.detail,
    this.icon,
    this.sfSymbol,
    this.iconPng,
    this.iconColor,
    this.iconSize,
    this.badge,
    this.menu,
    this.menuIndicator = false,
    this.onPressed,
    this.onLongPress,
    this.longPressSemanticLabel,
  });
  final String id, label;
  final String? title, detail, sfSymbol, badge;
  final IconData? icon;
  final Uint8List? iconPng;
  final Color? iconColor;
  final double? iconSize;
  final NativeCapsuleMenu? menu;
  final bool menuIndicator;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final String? longPressSemanticLabel;
}

/// The menu data for the single button owned by a native capsule.
@immutable
class NativeCapsuleMenu {
  const NativeCapsuleMenu({
    required this.revision,
    required this.items,
    required this.enabled,
    required this.onSelected,
    required this.onCanceled,
  });

  /// Changes whenever the native item data is replaced.
  final int revision;
  final List<Map<String, Object?>> items;
  final bool enabled;
  final ValueChanged<int> onSelected;
  final VoidCallback onCanceled;
}

/// One platform view owns a native glass button or a grouped glass capsule.
///
/// Enabled state, loading, emphasis, and colors update the live view through
/// `update`. Adding, removing, or reordering actions, or changing their labels
/// or icons, creates a new view.
class NativeCapsule extends StatefulWidget {
  const NativeCapsule({
    super.key,
    required this.items,
    this.grouped = false,
    this.prominent = false,
    this.foregroundColor,
    this.loading = false,
    this.standaloneIcon = false,
    this.small = false,
    this.bar = false,
    this.barHeight = NativeButtonLayout.barHeight,
    this.expand = false,
    this.menu,
    this.menuTriggerChild,
    this.scrollViewportWidth = double.infinity,
  }) : assert(!standaloneIcon || (!grouped && items.length == 1)),
       assert(!loading || (!grouped && items.length == 1)),
       assert(!small || !grouped),
       assert(!small || !bar),
       assert(
         !expand ||
             (!grouped && !standaloneIcon && !bar && menuTriggerChild == null),
       ),
       assert(menuTriggerChild == null || (menu != null && !standaloneIcon)),
       assert(menu == null || (!grouped && items.length == 1 && !loading));
  final List<NativeCapsuleItem> items;
  final bool grouped, prominent, loading;
  final bool small, bar, expand;
  final double barHeight;
  final Color? foregroundColor;
  final NativeCapsuleMenu? menu;

  /// Flutter-painted content under a plain native menu button.
  final Widget? menuTriggerChild;

  /// A navigation tray shares horizontal drags with its viewport when the
  /// capsule's estimated or measured content width exceeds this limit.
  final double scrollViewportWidth;

  /// A single icon-only button, with or without a long press, drawn as the
  /// standalone glass icon button: a semibold symbol, or a glyph bitmap
  /// trimmed to the icon size. A bitmap icon reserves its space until drawn.
  final bool standaloneIcon;
  @override
  State<NativeCapsule> createState() => _NativeCapsuleState();
}

class _NativeCapsuleState extends State<NativeCapsule>
    with WidgetsBindingObserver {
  MethodChannel? _channel;
  Map<String, bool>? _interactionState;
  int _interactionEpoch = 0;
  int _viewGeneration = 0;
  int _lastEvent = 0;
  final _icons = <int, Uint8List>{};
  bool _iconsReady = false;
  int _generation = 0;
  double? _measuredWidth;
  int? _measurementSignature;

  /// The enabled state and colors of the actions: as the view was created
  /// with them, as last sent, and the enabled part of what was last sent.
  List<Object?>? _createdDynamic, _dynamicSent, _enabledSent;
  Map<String, Object?>? _latestDynamic;

  /// The view generation whose channel is [_channel].
  int _channelGeneration = -1;

  int get _iconSignature => Object.hash(
    widget.small,
    widget.bar,
    Object.hashAll(
      widget.items.map(
        (item) => Object.hash(
          item.icon,
          item.sfSymbol,
          item.iconPng == null ? 0 : Object.hashAll(item.iconPng!),
          item.iconSize,
        ),
      ),
    ),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _prepareIcons();
  }

  List<Route<dynamic>> _routes() {
    Route<dynamic>? route = ModalRoute.of(context);
    final visited = <Route<dynamic>>{};
    while (route != null && visited.add(route)) {
      final navigator = route.navigator;
      route = navigator == null ? null : ModalRoute.of(navigator.context);
    }
    return visited.toList();
  }

  bool get _covered => _routes().any(nativeRouteHidden);

  void _syncInteraction({bool force = false}) {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    final hasAnyMenu =
        widget.menu != null || widget.items.any((item) => item.menu != null);
    final state = {
      'suppressed': _covered,
      'interactionEnabled':
          (lifecycle == null || lifecycle == AppLifecycleState.resumed) &&
          (!hasAnyMenu || nativeCapsuleActionAllowed(context)),
    };
    final changed = !mapEquals(_interactionState, state);
    if (changed) {
      _interactionState = state;
      ++_interactionEpoch;
    }
    final channel = _channel;
    if (channel != null && (changed || force)) {
      unawaited(
        channel.invokeMethod<void>('setSuppressed', {
          ...state,
          'epoch': _interactionEpoch,
        }),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _syncInteraction(force: true);
  }

  @override
  void didUpdateWidget(covariant NativeCapsule oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = Object.hash(
      oldWidget.small,
      oldWidget.bar,
      Object.hashAll(
        oldWidget.items.map(
          (item) => Object.hash(
            item.icon,
            item.sfSymbol,
            item.iconPng == null ? 0 : Object.hashAll(item.iconPng!),
            item.iconSize,
          ),
        ),
      ),
    );
    // A standalone bitmap is a padded square, a capsule bitmap the glyph's own
    // bounds, so switching modes redraws the bitmap too.
    if (old != _iconSignature ||
        oldWidget.standaloneIcon != widget.standaloneIcon) {
      _prepareIcons();
    }
  }

  Future<void> _prepareIcons() async {
    final epoch = ++_generation;
    _icons.clear();
    _iconsReady = false;
    for (var index = 0; index < widget.items.length; ++index) {
      final item = widget.items[index], icon = widget.items[index].icon;
      if (item.iconPng != null || item.sfSymbol != null || icon == null) {
        continue;
      }
      if (widget.standaloneIcon) {
        // The standalone button trims the padded glyph square natively.
        final png = await nativeIconPng(icon);
        if (!mounted || epoch != _generation) return;
        if (png != null) _icons[index] = png;
        continue;
      }
      // Rasterize at the glyph's actual bounds, avoiding a 64-point padded
      // bitmap which makes an IconData appear too small inside UIKit.
      final painter = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: String.fromCharCode(icon.codePoint),
          style: TextStyle(
            fontFamily: icon.fontFamily,
            package: icon.fontPackage,
            fontSize: item.iconSize ?? (widget.small ? 18 : 22),
            color: Colors.white,
          ),
        ),
      )..layout();
      final recorder = ui.PictureRecorder();
      painter.paint(Canvas(recorder)..scale(3), Offset.zero);
      final picture = recorder.endRecording();
      final image = await picture.toImage(
        (painter.width * 3).ceil(),
        (painter.height * 3).ceil(),
      );
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      picture.dispose();
      painter.dispose();
      if (!mounted || epoch != _generation) return;
      if (bytes != null) _icons[index] = bytes.buffer.asUint8List();
    }
    if (mounted && epoch == _generation) setState(() => _iconsReady = true);
  }

  Future<void> _created(int id, int signature, int generation) async {
    if (!mounted ||
        signature != _measurementSignature ||
        generation != _viewGeneration) {
      return;
    }
    _channel?.setMethodCallHandler(null);
    final channel = MethodChannel('flutter_adaptive_liquid_glass/capsule/$id');
    _channel = channel;
    _channelGeneration = generation;
    _lastEvent = 0;
    channel.setMethodCallHandler((call) async {
      if (!mounted ||
          _channel != channel ||
          generation != _viewGeneration ||
          signature != _measurementSignature ||
          widget.loading ||
          !nativeCapsuleActionAllowed(context)) {
        return null;
      }
      final arguments = call.arguments;
      if (arguments is! Map || arguments['epoch'] != _interactionEpoch) {
        return null;
      }
      final sequence = arguments['sequence'];
      if (sequence is! int || sequence <= _lastEvent) return null;
      final menu = widget.menu;
      if (menu != null) {
        if (!menu.enabled ||
            arguments['id'] != widget.items.single.id ||
            arguments['revision'] != menu.revision) {
          return null;
        }
        final itemId = arguments['itemId'];
        if (call.method == 'menuSelected' && itemId is int) {
          _lastEvent = sequence;
          menu.onSelected(itemId);
        } else if (call.method == 'menuCanceled') {
          _lastEvent = sequence;
          menu.onCanceled();
        }
        return null;
      }
      if (call.method == 'menuSelected' || call.method == 'menuCanceled') {
        for (final item in widget.items) {
          if (item.id != arguments['id']) continue;
          final itemMenu = item.menu;
          if (itemMenu == null ||
              !itemMenu.enabled ||
              arguments['revision'] != itemMenu.revision) {
            return null;
          }
          final itemId = arguments['itemId'];
          if (call.method == 'menuSelected' && itemId is int) {
            _lastEvent = sequence;
            itemMenu.onSelected(itemId);
          } else if (call.method == 'menuCanceled') {
            _lastEvent = sequence;
            itemMenu.onCanceled();
          }
          break;
        }
        return null;
      }
      if (call.method != 'pressed' && call.method != 'longPressed') return null;
      _lastEvent = sequence;
      for (final item in widget.items) {
        if (item.id != arguments['id']) continue;
        final longPress = call.method == 'longPressed';
        final callback = longPress ? item.onLongPress : item.onPressed;
        if (callback == null) break;
        if (longPress) {
          LiquidGlassFeedback.longPress(context);
        } else {
          LiquidGlassFeedback.tap(context);
        }
        callback();
        break;
      }
      return null;
    });
    _syncInteraction(force: true);
    // Catch up with changes made while the view was being created.
    if (!listEquals(_createdDynamic, _dynamicSent)) {
      _createdDynamic = _dynamicSent;
      _sendUpdate();
    }
    final size = await channel.invokeMapMethod<String, Object?>(
      'intrinsicSize',
    );
    if (!mounted || _channel != channel || _measurementSignature != signature) {
      return;
    }
    final width = size?['width'];
    if (width is num && width.isFinite && width > 0) {
      setState(() => _measuredWidth = width.toDouble());
    }
  }

  /// Sends the latest enabled state and colors to the live view, with the
  /// interaction epoch that its events must carry from now on.
  void _sendUpdate() {
    final channel = _channel, state = _latestDynamic;
    if (channel == null || state == null) return;
    unawaited(
      channel
          .invokeMethod<void>('update', {...state, 'epoch': _interactionEpoch})
          .catchError((Object _) {}),
    );
  }

  @override
  void dispose() {
    ++_generation;
    ++_viewGeneration;
    WidgetsBinding.instance.removeObserver(this);
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([
      nativeRouteCoverage,
      for (final route in _routes().whereType<TransitionRoute>())
        route.secondaryAnimation,
    ]),
    builder: (context, _) => _buildCapsule(context),
  );

  Widget _buildCapsule(BuildContext context) {
    _syncInteraction();
    final theme = Theme.of(context),
        fontSize = widget.bar
            ? 17.0
            : MediaQuery.textScalerOf(context).scale(widget.small ? 15 : 17);
    final colors = theme.colorScheme;
    final glassColors = LiquidGlassTheme.of(context).colors;
    // UIKit lays out the actions, and each icon beside its title, in this
    // direction rather than the device language's.
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final menu = widget.menu;
    final menuState = {
      if (menu != null) ...{
        'menu': {'revision': menu.revision, 'items': menu.items},
        'menuEnabled': menu.enabled,
      },
    };
    final params = <String, Object?>{
      'dark': theme.brightness == Brightness.dark,
      'rtl': rtl,
      'grouped': widget.grouped,
      'standaloneIcon': widget.standaloneIcon,
      'small': widget.small,
      'bar': widget.bar,
      if (widget.bar) 'barHeight': widget.barHeight,
      'customMenuTrigger': widget.menuTriggerChild != null,
      'prominent': widget.prominent,
      'loading': widget.loading,
      'foreground':
          (widget.foregroundColor ??
                  (widget.prominent
                      ? glassColors.onAccent ?? colors.onPrimary
                      : glassColors.foreground ?? colors.onSurface))
              .toARGB32(),
      'tint': widget.prominent
          ? (glassColors.accent ?? colors.primary).toARGB32()
          : glassColors.surfaceTint?.toARGB32(),
      'fontSize': fontSize,
      ..._interactionState!,
      ...menuState,
      'epoch': _interactionEpoch,
      'popupOwner': _routes().any((route) => route is PopupRoute),
      'items': [
        for (var i = 0; i < widget.items.length; ++i)
          {
            'id': widget.items[i].id,
            'label': widget.items[i].label,
            'title': widget.items[i].title,
            'detail': widget.items[i].detail,
            'symbol': widget.items[i].sfSymbol,
            'iconColor': widget.items[i].iconColor?.toARGB32(),
            'iconSize': widget.items[i].iconSize,
            'menuIndicator': widget.items[i].menuIndicator,
            'png': widget.items[i].iconPng ?? _icons[i],
            'template': widget.items[i].iconPng == null,
            // Flutter draws the glyph left to right; the native view mirrors it.
            'mirror':
                widget.items[i].iconPng == null &&
                rtl &&
                (widget.items[i].icon?.matchTextDirection ?? false),
            if (widget.items[i].badge != null) 'badge': widget.items[i].badge,
            if (widget.items[i].menu case final itemMenu?) ...{
              'menu': {'revision': itemMenu.revision, 'items': itemMenu.items},
              'menuEnabled': itemMenu.enabled,
            },
            'enabled':
                widget.items[i].onPressed != null ||
                widget.items[i].onLongPress != null,
            'tapEnabled': widget.items[i].onPressed != null,
            'longPressEnabled': widget.items[i].onLongPress != null,
            'longPressLabel':
                widget.items[i].longPressSemanticLabel ?? widget.items[i].label,
          },
      ],
    };
    // The enabled state of each action, emphasis and colors do not affect
    // layout: they are left out of the signature and reach the live view in
    // place. A long press stays structural: it adds a native recognizer.
    final enabledState = [
      widget.loading,
      menu?.revision,
      menu?.enabled,
      for (final item in widget.items) ...[
        item.onPressed != null,
        item.onLongPress != null,
        item.menu?.revision,
        item.menu?.enabled,
      ],
    ];
    final dynamicState = [
      widget.prominent,
      params['foreground'],
      params['tint'],
      for (final item in widget.items) ...[
        item.iconColor?.toARGB32(),
        item.badge,
      ],
      ...enabledState,
    ];
    _latestDynamic = {
      'prominent': params['prominent'],
      'loading': params['loading'],
      'foreground': params['foreground'],
      'tint': params['tint'],
      ...menuState,
      'items': [
        for (final item in widget.items)
          {
            'iconColor': item.iconColor?.toARGB32(),
            if (item.badge != null) 'badge': item.badge,
            if (item.menu case final itemMenu?) ...{
              'menu': {'revision': itemMenu.revision, 'items': itemMenu.items},
              'menuEnabled': itemMenu.enabled,
            },
            'enabled': item.onPressed != null || item.onLongPress != null,
            'tapEnabled': item.onPressed != null,
            'longPressEnabled': item.onLongPress != null,
          },
      ],
    };
    final signature = Object.hash(
      theme.brightness,
      rtl,
      fontSize,
      widget.grouped,
      widget.standaloneIcon,
      widget.small,
      widget.bar,
      widget.barHeight,
      menu != null,
      widget.menuTriggerChild != null,
      Object.hashAll(
        widget.items.map(
          (item) => Object.hash(
            item.id,
            item.title,
            item.detail,
            item.label,
            item.icon,
            item.sfSymbol,
            item.iconPng == null ? 0 : Object.hashAll(item.iconPng!),
            item.iconSize,
            item.menu != null,
            item.menuIndicator,
            item.onLongPress != null,
            item.longPressSemanticLabel,
          ),
        ),
      ),
      Object.hashAll(_icons.values),
    );
    if (_measurementSignature != signature) {
      ++_viewGeneration;
      _measurementSignature = signature;
      _measuredWidth = null;
      // A new view is created with the state of this build.
      _createdDynamic = _dynamicSent = dynamicState;
      _enabledSent = enabledState;
    } else if (!listEquals(_dynamicSent, dynamicState)) {
      if (!listEquals(_enabledSent, enabledState)) {
        // A press UIKit reported before this change must not reach the new
        // callbacks, as when a disabled button is enabled again.
        ++_interactionEpoch;
        _enabledSent = enabledState;
      }
      _dynamicSent = dynamicState;
      // A view still being created catches up once its channel exists.
      if (_channelGeneration == _viewGeneration) _sendUpdate();
    }
    final generation = _viewGeneration;
    var estimate = widget.grouped && widget.items.length > 1 ? 8.0 : 0.0;
    var height = widget.bar
        ? widget.barHeight
        : widget.small
        ? NativeButtonLayout.smallHeight
        : NativeButtonLayout.height;
    for (final item in widget.items) {
      final layout = NativeButtonLayout.measure(
        label: item.title,
        detail: item.detail,
        hasIcon:
            widget.loading ||
            item.icon != null ||
            item.sfSymbol != null ||
            item.iconPng != null,
        usesSfSymbol: !widget.loading && item.sfSymbol != null,
        iconSize: widget.loading ? (widget.small ? 16 : 20) : item.iconSize,
        menuIndicator: item.menuIndicator,
        textScaler: MediaQuery.textScalerOf(context),
        direction: Directionality.of(context),
        small: widget.small,
        bar: widget.bar,
      );
      estimate += widget.bar ? math.max(layout.width, height) : layout.width;
      if (!widget.grouped && !widget.bar && layout.contentHeight > height) {
        height = layout.contentHeight;
      }
    }
    final intrinsicWidth = _measuredWidth != null && _measuredWidth! > estimate
        ? _measuredWidth!
        : estimate;
    final boxWidth = widget.small
        ? math.max(NativeButtonLayout.minimumHit, intrinsicWidth)
        : intrinsicWidth;
    final boxHeight = widget.small
        ? math.max(NativeButtonLayout.minimumHit, height)
        : height;
    if (widget.standaloneIcon && !_iconsReady) {
      final item = widget.items.single;
      // Reserve the button's space until its bitmap is drawn.
      if (item.sfSymbol == null && item.iconPng == null && item.icon != null) {
        return SizedBox(width: boxWidth, height: boxHeight);
      }
    }
    final hasAnyItemMenu = widget.items.any((item) => item.menu != null);
    final hasEnabledItemMenu = widget.items.any(
      (item) => item.menu != null && item.menu!.enabled,
    );
    final view = NativeVisibility(
      child: UiKitView(
        key: ValueKey(signature),
        viewType: 'flutter_adaptive_liquid_glass/capsule',
        creationParams: params,
        creationParamsCodec: const StandardMessageCodec(),
        onPlatformViewCreated: (id) => _created(id, signature, generation),
        gestureRecognizers: {
          if (menu != null) ...[
            // Give UIKit the initial touch for its press-and-drag gesture.
            if (menu.enabled)
              Factory<EagerGestureRecognizer>(EagerGestureRecognizer.new),
          ] else if (hasEnabledItemMenu &&
              boxWidth <= widget.scrollViewportWidth) ...[
            Factory<EagerGestureRecognizer>(EagerGestureRecognizer.new),
          ] else ...[
            // A single UIKit view hosts the whole group. An eager recognizer
            // on even one off-screen menu would trap every horizontal drag.
            if (!hasAnyItemMenu ||
                hasEnabledItemMenu ||
                widget.items.any((item) => item.onPressed != null))
              Factory<TapGestureRecognizer>(TapGestureRecognizer.new),
            if (hasEnabledItemMenu ||
                widget.items.any((item) => item.onLongPress != null))
              Factory<LongPressGestureRecognizer>(
                LongPressGestureRecognizer.new,
              ),
          ],
        },
      ),
    );
    final customTrigger = widget.menuTriggerChild;
    if (customTrigger == null) {
      if (widget.expand) {
        return LayoutBuilder(
          builder: (context, constraints) => SizedBox(
            width: constraints.hasBoundedWidth
                ? constraints.maxWidth
                : boxWidth,
            height: boxHeight,
            child: view,
          ),
        );
      }
      return SizedBox(width: boxWidth, height: boxHeight, child: view);
    }
    return Stack(
      fit: StackFit.passthrough,
      children: [
        ExcludeFocus(
          child: IgnorePointer(child: ExcludeSemantics(child: customTrigger)),
        ),
        Positioned.fill(child: view),
      ],
    );
  }
}
