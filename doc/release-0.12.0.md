# flutter_adaptive_liquid_glass 0.12.0

## Upgrade from 0.11.x

```yaml
dependencies:
  flutter_adaptive_liquid_glass: ^0.12.0
```

Run `flutter pub get` and fully rebuild **both Android and iOS**. A `^0.11.0`
constraint excludes 0.12.0. Android now registers a capability plugin and iOS
uses updated native capsules. The minimum Flutter version stays at 3.41.2,
Dart at 3.11 and iOS at 16. Native glass requires iOS 26+ and Xcode 26+.
The Flutter SDK is still the only production dependency.

### Button sizes

Code that exhaustively switches on the two sizes from 0.11.0 needs a `bar`
case. For example, the minimum touch heights at the default text size are:

```dart
double minimumTouchHeight(LiquidGlassButtonSize size) => switch (size) {
  LiquidGlassButtonSize.regular => 48,
  LiquidGlassButtonSize.small => 44,
  LiquidGlassButtonSize.bar => 44,
};
```

`small` is a standalone button with a compact 34-point native capsule.
`bar` is a 44-point navigation control. `LiquidGlassButtonGroup` accepts
`regular` or `bar`; `small` throws `ArgumentError` in debug and release.
If you used the development checkout's mutable capability store, switch to
`LiquidGlassMaterialCapabilitiesScope` for a subtree override.

### Flutter material on Android

The first frame uses a solid fill. The plugin reports support for Flutter's
backdrop filter and reads `ActivityManager.isLowRamDevice`. This is a memory
hint, not a GPU benchmark. In `auto` quality a low-memory device gets simplified
blur; other supported devices get rich blur. Without a provider the default is
a solid fill, including on older iOS. An explicit capability scope takes
precedence over platform data.

| Setting | Flutter surface |
| --- | --- |
| `rich` | Requested `blurSigma` when supported; default 20 |
| `simplified` | Half the requested sigma, capped at 12 |
| `blurSigma: 0` | Solid fill with ordinary edge and shadow, no backdrop filter |
| `opaque` quality, opaque mode, high contrast or reduced transparency | Solid fill, no blur, edge highlight or shadow |

`materialQuality` affects Flutter backgrounds only. To keep a list on the
flat rendering path even when Android blur is available, scope the change:

```dart
LiquidGlassTheme(
  data: LiquidGlassTheme.of(context).copyWith(
    mode: LiquidGlassMode.fallback,
    blurSigma: 0,
  ),
  child: settingsList,
);
```

Changing material keeps `LiquidGlassSurface` content mounted. A `TextField`
without an external controller keeps its editing value and focus across the
Android capability reply and native/fallback transitions. The app still owns
any controller or focus node it supplies.

### Navigation and interaction

- Flutter lays out the heading and per-side UIKit capsules. On ordinary
  iPhones the title stays centered between 44-point controls. An overflowing tray
  gives a horizontal drag to Flutter so the last action remains reachable.
  Scroll to a menu and tap to open it. When the tray fits, UIKit receives the
  initial touch for press-and-drag selection. Standalone native menu triggers
  keep their existing gesture behavior.
- Flutter stand-ins shown during an isolating popup fit the native tray.
  Tab and segment selections received while the route is covered or the app
  inactive do not trigger application callbacks. An unaccepted selection is
  reconciled to the value supplied by the app.
- The horizontal system tab bar reserves its 92-point layout band while icon
  data is prepared. Flutter tabs compact the surrounding space when the
  separate search action would squeeze their touch targets.
- Flutter buttons and menu triggers with `detail` retain semantic tap and
  long-press actions. An explicit `semanticLabel` replaces the combined label.

### iPhone Duo and folds

On iOS 27.1+ with the iOS 27.1+ SDK, `LiquidGlassTabBar` uses UIKit's
`UITabBarController` on the vertical edge and at the bottom. In vertical
layouts the controller uses the full window size to align controls with the
status items. Its platform view consumes only the side inset. Remove the
old `preferredVerticalBarBehavior` workaround to get automatic placement on
the cover and in inner landscape. With a plain `Scaffold`, keep
interactive content inside `SafeArea`. The tab slot retains the home
indicator inset while the system tabs occupy the vertical edge.

For upper navigation actions on the same edge, pass a
`LiquidGlassNavigationBar` as the `appBar` of `LiquidGlassAdaptiveTabScaffold`.
Pass the existing controlled `tabBar` and `body`. Remove manual rail widths
and orientation checks. The `leading` and `actions` icons and menus move as
separate navigation groups above the tabs. Put a custom Back icon in
`leading` and keep routing in its `onPressed` callback. Text-only and custom
long-press actions remain in the heading. The tab bar's `trailingAction`
follows the tabs: below them in a vertical bar, on the right in a left-to-right
bottom bar, and on the left in a right-to-left bottom bar. See the
[example](../example/lib/duo_example.dart) and [setup](../README.md#iphone-duo).

`LiquidGlassWindowGeometry.topBarFrame` exposes UIKit's 48-point control row.
The adaptive scaffold aligns the title to the leading edge when the tabs
are vertical. In inner portrait, the heading and its buttons share the top
inset with the status items. Use the actual body constraints when translating
window coordinates to a pane: adding the app bar's preferred height to the
top inset would count the same row twice.

For a horizontal toolbar on a wide display, the [example host](../example/ios/Runner/SceneDelegate.swift)
opts out of vertical bars at regular width only. This also puts the tabs at
the bottom. The compact cover keeps its automatic vertical layout. The
plugin never changes the host's `preferredVerticalBarBehavior`.

`LiquidGlassWindowGeometry.subScreens` reports the panes split by active
divisions. `showLiquidGlassAlert` and `showLiquidGlassSheet` accept an
optional window-space `anchorPoint`. Popovers track their anchor as it moves
between panes. Flat folds and camera cutouts do not split a page.
`LiquidGlassHinge.listenable` reports optional angle and status changes
separately from layout updates.

## Verify an upgrade

Use the [example catalog](../example/README.md). Change the fallback material
in **Appearance** with a search draft present. On iOS, open **Search → Open
native navigation probe → Add actions**, scroll the trailing tray and choose
**Move bookmark → Archive bookmark**. Check dark mode, reduced transparency,
RTL, large text and a screen reader in the consuming app.

The package still reads the framework's Material classes. Applications using
standalone `material_ui` need the
[compatibility setup](../README.md#apps-that-use-material_ui).
