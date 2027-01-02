# flutter-adaptive-liquid-glass

Business-independent adaptive Liquid Glass controls for Flutter. The app owns navigation, editing,
authorization and state. The package owns bounded visual surfaces and controls.

Repository: [starroyhq/flutter-adaptive-liquid-glass](https://github.com/starroyhq/flutter-adaptive-liquid-glass).
The repository and checkout directory use hyphens. The Dart package name and
imports use `flutter_adaptive_liquid_glass`, following Dart's
[package naming rules](https://dart.dev/tools/pub/pubspec#name); hyphens are not
valid in a pubspec package name.

**0.13.1** fixes a race when saving immediately after a native menu selection
and helps native pickers appear if Flutter loses their first frame. It also
removes the Android plugin's Kotlin Gradle plugin requirement.
See [upgrading from 0.13.0](#upgrading-from-0130) and the [changelog][changelog].

**0.13.0** added [icon-only tabs and More](#tab-labels-search-and-more),
[adaptive iPad placement](#ipad-windows) and
[system confirmations](#alerts-and-action-sheets) on iOS 26+.
**Outside taps now leave an ordinary alert open by default.**
Pass `barrierDismissible: true` to restore the previous behavior.
See [upgrading from 0.12.x](#upgrading-from-012x) and the
[0.13.0 release notes][release-0.13.0].

[Setup](#usage) · [Components](#component-catalog) · [Rendering policy](#rendering-policy) ·
[Window geometry](#window-geometry) · [Known limitations](#known-limitations)

<details>
<summary>Earlier release highlights</summary>

Version **0.12.0** preserves edits and scroll positions when glass changes,
adds Android material quality controls and uses UIKit's native vertical and
horizontal [iPhone Duo bars](#iphone-duo).
See the [0.12.0 release notes][release-0.12.0].

Version **0.11.0** adds `LiquidGlassButton.expand` for full-width primary calls
to action and `LiquidGlassButtonSize.small` for compact 34-point glass capsules
that preserve a 44-point touch target. See the
[0.11.0 release notes][release-0.11.0].

Version **0.10.0** uses flat, outlined Flutter surfaces on fallback paths and
adds custom native menu triggers and programmatic menus. See the
[0.10.0 release notes][release-0.10.0].

Version **0.9.2** keeps the loading indicator inset on prominent icon buttons.
See the [0.9.2 release notes][release-0.9.2].

Version **0.9.1** applies the theme's foreground to prominent glass buttons
on iOS. You can also set `foregroundColor` on an individual button. See the
[0.9.1 release notes][release-0.9.1].

Version **0.9.0** uses UIKit's glass styles for standalone buttons, native
menus, and grouped navigation bar actions. See the
[0.9.0 release notes][release-0.9.0].

Version **0.8.0** adds an opt-in window geometry scope for adaptive layouts.
Read UIKit size classes and the recommended vertical-bar edge on supported iOS
windows, account for iPad window controls, and use Flutter display features
for layout around folds and hinges. See [Window geometry](#window-geometry)
and the [0.8.0 release notes][release-0.8.0].

Version **0.7.0** keeps the page's native glass on screen, under the barrier,
while one of the package's alerts, sheets, popovers or menus is open. Under
other popups, such as Material sheets and dialogs, the page's native controls
draw their Flutter rendering in place instead of leaving gaps. The new
`LiquidGlassOverlayGuard` protects Flutter overlay content that crosses outside
a package popup and overlaps native views. See the
[0.7.0 release notes][release-0.7.0] and the
[upgrade notes](#upgrading-from-06x).

The **0.6.1** patch makes a drag on the native slider keep the point where the
finger pressed the thumb. It introduced a temporary vertical-bar workaround
(superseded by [0.12.0](#iphone-duo)) and in debug builds prints
why a native control draws its Flutter rendering. See the
[0.6.1 release notes][release-0.6.1] and the
[upgrade notes](#upgrading-from-060-to-061).

Version **0.6.0** drops the `native_liquid_glass` dependency, so the Flutter SDK
is the only production dependency, and supports Swift Package Manager as well as
CocoaPods. The native tab bar, segmented control and icon-only buttons are now
package-owned UIKit bridges; native controls update in place, follow Flutter's
`Directionality` and fix several look and behaviour issues. It adds
`LiquidGlassTheme.maybeOf`, a popover `barrierColor` and replaceable color-sheet
text. See the [0.6.0 release notes][release-0.6.0] and the
[upgrade notes](#upgrading-from-05x).

The **0.5.2** patch sizes native SF Symbols like the fallback's Material
icons, keeps a covered sheet's material under an alert, lets the native
segmented control span its width and draws fallback thumbs white. See the
[0.5.2 release notes][release-0.5.2].

The **0.5.1** patch lets an action in a button group, a toolbar or the leading
capsule of an action bar show its label after its icon
(`LiquidGlassAction.showLabel`). See the
[0.5.1 release notes][release-0.5.1].

Version **0.5.0** adds controls for status-heavy apps: a button `detail`, a
coloured `iconColor`/`iconSize` mark and a `menuIndicator`; the iOS 26 scroll
edge effect for Flutter scrollables (`LiquidGlassScrollEdgeEffect`); a navigation
bar `subtitle`; a tab bar `trailingAction` such as search; and a search field that
docks at the bottom (`LiquidGlassSearchScaffold.searchPlacement`). Native capsule
titles end with an ellipsis, and alerts and sheets dim the page more deeply in a
dark theme. See the [0.5.0 release notes][release-0.5.0].

Version **0.4.0** draws the native `LiquidGlassSurface` material with a
package-owned UIKit view, so a sheet no longer ends short of its content or misses
its glass on first layout. It adds content-sized sheets
(`showLiquidGlassSheet(fitContent: true)`), the `LiquidGlassActionBar` action row
and an optional button `id`, and draws a disabled `prominent` button like any
other disabled button. See the [0.4.0 release notes][release-0.4.0] and the
[native surface validation][surface-validation].

Version **0.3.0** refines alert/action-sheet layouts, native content clipping,
fallback calendar and slider behavior, and out-of-range handling. Menus and
popovers gain opt-in `fitContent` sizing. Native action sheets no longer slide
through the bottom safe area, keeping the cancel group's glass full height.
See the [0.3.0 release notes][release-0.3.0] for changes and validation scope.

Version **0.2.0** expands the package to 21 UI capabilities, with package-owned
frosted fallbacks, optional long-press actions and configurable interaction feedback.
See the [release notes][release-0.2.0] and
[upgrade notes](#upgrading-from-011). The
[release validation record][release-validation] separates native system-input
checks, platform coverage and remaining physical-device acceptance.

The **0.2.1** patch fixes native navigation action labels, color-well accessibility
and presentation, queued-event cancellation and native slider editing cycles.
Fallback color wells also expose semantic activation. See its
[release notes][release-0.2.1] and
[native accessibility validation][accessibility-validation].

</details>

## Installation

```sh
flutter pub add flutter_adaptive_liquid_glass
```

Or add the version to your app's `pubspec.yaml`:

```yaml
dependencies:
  flutter_adaptive_liquid_glass: ^0.13.1
```

Requires Flutter 3.41.2 or later and Dart 3.11 or later. Supported platforms are
Android and iOS 16+. Native system glass is available on iOS 26+; older iOS and
Android use the Flutter fallback. Build native iOS glass with Xcode 26 or later.
With Swift Package Manager, set the app's iOS Deployment Target to 16.0 or later
(`flutter create` sets 15.0); otherwise Xcode reports a Target Integrity error
that the package product requires minimum platform version 16.0.
On iOS the plugin supports both Swift Package Manager and CocoaPods. Flutter uses
Swift Package Manager when it is enabled, the default from Flutter 3.44, and
CocoaPods otherwise. Development uses Flutter **3.41.9** / Dart **3.11.5**; CI
checks that pinned version and the current stable channel. The package has no
production dependency besides the Flutter SDK: every native control, including
the tab bar, the segmented control and icon buttons, is a package-owned UIKit
bridge. It does not require a global toolchain upgrade.

### Upgrading from 0.13.0

An existing `^0.13.0` constraint includes this patch. Run
`flutter pub upgrade flutter_adaptive_liquid_glass` and fully rebuild both
platforms. Keep your existing [menu callbacks](#menus-and-typed-presentations).
A native choice can now arrive while the menu is closing. If you delayed
Save to wait for that callback, remove the delay. Android apps can keep their
current Kotlin setup.

### Upgrading from 0.12.x

Change the constraint to `^0.13.1`, run `flutter pub get`, and fully rebuild
both platforms. Check any `showLiquidGlassAlert` calls that rely on outside
dismissal. Action sheets are now centered. Use `showLiquidGlassSheet` for
bottom content. Tab labels stay visible by default; keep a `Navigator` above
the bar for the More page. See the [upgrade guide][release-0.13.0].

### Upgrading from 0.11.x

Follow the 0.12.x upgrade steps above.
Android now registers a plugin and enables backdrop blur by
default. Use `blurSigma: 0` to keep solid fallback fills and ordinary shadows.
If your app exhaustively switches on `LiquidGlassButtonSize`, handle `bar` as
well as `regular` and `small`. See the [migration examples][release-0.12.0].

<details>
<summary>Earlier release-specific upgrade notes</summary>

### Upgrading from 0.9.x to 0.10.0

Change the constraint to `^0.10.0`, run `flutter pub get`, and perform a full
native rebuild. Planar fallback and the four control adjustments apply to
existing calls. See the [0.10.0 release notes][release-0.10.0] for menu
examples and the overlay guidance.

### Upgrading from 0.9.0

Run `flutter pub upgrade flutter_adaptive_liquid_glass` and perform a full
native rebuild. Existing prominent buttons pick up their theme's accent
foreground after the rebuild. Use the optional `foregroundColor` to set a
per-button foreground. See the [0.9.1 release notes][release-0.9.1].

### Upgrading from 0.8.x

Change the constraint to `^0.9.0`, run `flutter pub get`, then perform a full
native rebuild. See the [0.9.0 release notes][release-0.9.0].

### Upgrading from 0.7.x

Change the constraint to `^0.8.0`, run `flutter pub get`, then perform a full
native rebuild. Dart's `^0.7.x` constraints select only 0.7 releases. Add
`LiquidGlassWindowGeometryScope` to opt into the new layout data. See the
[0.8.0 release notes][release-0.8.0].

### Upgrading from 0.6.x

Change the constraint to `^0.7.0`; in a 0.x version `^0.6.x` does not select
0.7.0 automatically. Run `flutter pub get`, then perform a full native rebuild.
The existing APIs remain available. Visible changes that need no code: the
package's popups keep the page's native glass on screen under the barrier, and
under other popups the page's native controls draw their Flutter rendering in
place. For Flutter content above a package popup that must overlap native
views, wrap it in `LiquidGlassOverlayGuard`. See
[Native rendering and overlays](#native-rendering-and-overlays) and the
[0.7.0 release notes][release-0.7.0].

### Upgrading from 0.6.0 to 0.6.1

`^0.6.0` already includes 0.6.1. Run `flutter pub upgrade`, then rebuild the
native app. No API changes. See the [current iPhone Duo behavior](#iphone-duo)
for the replacement of the 0.6.1 vertical-bar workaround.

### Upgrading from 0.5.x

Change the constraint to `^0.7.0`; in a 0.x version `^0.5.x` does not select
0.7.0 automatically. Run `flutter pub get`, then perform a full native rebuild so
the removed `native_liquid_glass` pods and packages leave the app. With Swift
Package Manager, set the app's iOS Deployment Target to 16.0 or later. The
existing APIs remain available; read the 0.6.x notes above as well. Visible
changes from 0.6.0 that need no code:

- A tab icon given only as `IconData` is drawn at the bar's symbol size and the
  screen's pixel ratio instead of covering the selected tab.
- An icon-only native button with a long press, including the default trigger
  of an icon-only `LiquidGlassMenuButton`, looks like one without.
- Native buttons, groups, the tab bar and the segmented control follow Flutter's
  `Directionality` instead of the device language.
- A navigation bar with a disabled action keeps the system navigation bar.
- The iOS home indicator follows the system default and can appear where it
  stayed hidden before; see the [0.6.0 release notes][release-0.6.0].

The `disableAnimations` argument of `LiquidGlassThemeData.resolve` is deprecated;
it never affected the result. From 0.5.0 or 0.5.1, note also that 0.5.2 made
native symbols smaller and the segmented control wider, and fallback slider and
switch thumbs white in a dark theme; pass `iconSize` where a symbol must keep a
particular size.

### Upgrading from 0.4.x

Change the constraint to `^0.7.0`, run `flutter pub get`, and rebuild the native
app, reading the 0.6.x and 0.5.x notes above as well. The existing APIs remain available and every new parameter is optional. Two
visible changes need no code: a native capsule title that does not fit ends with
an ellipsis instead of being clipped, and in a dark theme alerts and sheets dim
the page with 48% black instead of 20%; pass `barrierColor` to keep the old scrim.

### Upgrading from 0.3.x

Change the constraint to `^0.7.0`, run `flutter pub get`, and rebuild the native
app, reading the 0.6.x, 0.5.x and 0.4.x notes above as well. The existing APIs remain available; sheet `fitContent`, `LiquidGlassActionBar`
and `LiquidGlassButton.id` are new and optional. Two visible changes need no code:
the native `LiquidGlassSurface` material is now a package-owned UIKit view with
the same radius, tint and fill, and a disabled `prominent` button is drawn like
any other disabled button instead of as a solid accent fill. Native buttons keep
the accessibility identifier `button` unless an `id` is given.

### Upgrading from 0.2.x

Change the constraint to `^0.7.0`, run `flutter pub get`, and rebuild the native
app, reading the 0.6.x, 0.5.x, 0.4.x and 0.3.x notes above as well. The existing APIs and defaults remain
available; `fitContent` is opt-in.
For the current placement of actions and outside-tap defaults, see
[Alerts and action sheets](#alerts-and-action-sheets).

### Upgrading from 0.1.1

Change `^0.1.1` to `^0.7.0`, run `flutter pub get`, then perform a full native
rebuild. Dart's `^0.1.1` constraint does not select later minor versions automatically.
Keep the existing `LiquidGlassAppearance` and `LiquidGlassNavigatorObserver`
installation. Existing surfaces, buttons, shared capsules, tabs, segments,
appearance settings and color-token APIs remain available; their controlled
selection and callback contracts are retained.

New `onLongPress` callbacks are optional. Package haptic and sound permissions
default to enabled, so existing Flutter controls can now provide the platform
feedback described [below](#interaction-feedback-and-long-press). Applications
that need silent package interactions can set
`feedback: const LiquidGlassFeedbackData(haptics: false, sound: false)`.
This does not suppress feedback owned by native controls or the Material calendar.

The new `LiquidGlassMenuButton` default trigger supports both tap and long press.
Use `trigger: LiquidGlassMenuTrigger.tap` for tap-only menus, or `.longPress`
for hold-only menus. A custom menu builder continues to own its gestures.

</details>

### Apps that use material_ui

Flutter 3.50 deprecated the framework's Material library. From Flutter 3.47
the library is also published as the standalone
[`material_ui`](https://pub.dev/packages/material_ui) package
([migration guide](https://docs.flutter.dev/release/breaking-changes/material-ui-and-cupertino-ui)).
This package still imports `package:flutter/material.dart`. The Flutter
3.50.4 starter app imports `package:material_ui/material_ui.dart`. Each
library looks up its own `Theme`, `MaterialLocalizations` and `Material`.
In a mixed app, the fallback tab tint and alert brightness can differ from
the app theme even when the page builds.

Use the framework `MaterialApp` for the simplest integration with this
release. If your app already uses `material_ui`, its compatibility bridge
can provide the framework localizations. A standalone `LiquidGlassSearchField`
also needs a framework `Material` ancestor:

```dart
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart' as legacy;
import 'package:flutter_adaptive_liquid_glass/flutter_adaptive_liquid_glass.dart';
import 'package:material_ui/material_ui.dart';

MaterialApp(
  builder: (context, child) => MaterialUiCompatibilityBridge(child: child!),
  home: Scaffold(
    body: legacy.Material(
      type: legacy.MaterialType.transparency,
      child: LiquidGlassSearchField(hintText: 'Search'),
    ),
  ),
);
```

In 0.13.0, alerts, sheets, popovers and Flutter menus can resolve
their own default labels without a framework Material delegate. Search and
pickers still need that delegate. The bridge is a deprecated migration aid.
It cannot convert types: `LiquidGlassAppearance.mode` takes the framework
`ThemeMode`, and `LiquidGlassColors.fromColorScheme` takes the framework
`ColorScheme`. Check localizations, theme overrides, form fields and messages
inside sheets and tab pages when migrating. The package still supports
Flutter 3.41.2.

### Local checkout integration

The package lives in the standalone `flutter-adaptive-liquid-glass` directory and its Dart
package name is **`flutter_adaptive_liquid_glass`**. For a local consuming app,
keep the two directories beside each other:

```text
data/
  my_app/
  flutter-adaptive-liquid-glass/
    pubspec.yaml
    lib/
    example/
```

In `my_app/pubspec.yaml`, use the sibling path:

```yaml
dependencies:
  flutter_adaptive_liquid_glass:
    path: ../flutter-adaptive-liquid-glass
```

Run `flutter pub get` from the consuming app after changing the dependency path.
The package's independent example already uses `path: ../`, relative to its own
`example/pubspec.yaml`, and can run independently.

## Usage

```dart
import 'package:flutter_adaptive_liquid_glass/flutter_adaptive_liquid_glass.dart';

// Keep this observer in the owning State; dispose it with that State.
final glassObserver = LiquidGlassNavigatorObserver();

MaterialApp(
  navigatorObservers: [glassObserver],
  themeMode: appThemeMode,
  builder: (context, child) => LiquidGlassAppearance(
    mode: appThemeMode,
    child: LiquidGlassTheme(
      data: const LiquidGlassThemeData(mode: LiquidGlassMode.auto),
      child: child!,
    ),
  ),
);
```

Use `LiquidGlassSurface`, `LiquidGlassNavigationBar`, `LiquidGlassTabBar`,
`LiquidGlassButton`, `LiquidGlassButtonGroup` and `LiquidGlassSegmentedControl<T>`. All public arguments use
Flutter or package-owned types. SF Symbol names are optional platform hints;
also supply `IconData` for fallback rendering. Icon buttons require a semantic
label. Controls are controlled: the caller updates selection after callbacks.

Install `LiquidGlassAppearance` once at the app root using the same **ThemeMode**
as `MaterialApp`. Its small iOS plugin applies public UIKit appearance overrides
to the Flutter controller and its own window, so native buttons and containers
match manually selected light/dark themes. `system` explicitly clears overrides;
never substitute the resolved `Theme.of(context).brightness` for the selected mode.
Android and Dart-only embedders need no appearance channel. Adding this plugin
requires `flutter pub get` and a native rebuild, not only hot reload.

`LiquidGlassButtonGroup(actions: [...])` accepts one or more `LiquidGlassAction`s.
Adjacent actions share **one** `UIVisualEffectView(UIGlassEffect)` capsule on
iOS 26, containing plain UIKit buttons. They are not individual glass circles.
The fallback similarly has one surface, with tooltip/semantic labels and
`ValueKey(action.id)` on each action. Do not wrap groups in another glass surface.
The default group size is `LiquidGlassButtonSize.regular` (48 points).
`LiquidGlassButtonSize.bar` uses 44-point targets. Reserve `small` for
standalone buttons; a group with `small` throws `ArgumentError`.

Standalone text and icon buttons use UIKit's `UIButton.Configuration.glass()`
or `.prominentGlass()` on iOS 26 and later. UIKit supplies press feedback,
disabled styling and the loading indicator. Text buttons grow with the
app's text scale. Flutter estimates the first-frame width, and UIKit's
intrinsic measurement can enlarge it. Icon buttons support a semibold SF
Symbol or a trimmed Material glyph bitmap. Their `id` is the native
accessibility identifier and their `semanticLabel` is the native label.
Loading, emphasis, enabled state and colors update a mounted button. Changes
to content or a long-press action can recreate its view.
Native capsules, tab bars and segmented controls follow the ambient
`Directionality`, not the device language. Every path retains native materials
and app appearance.

## Window geometry

Wrap the app's navigator in `LiquidGlassWindowGeometryScope` to read the
window's layout data and make its display features available to Flutter
layout widgets.

```dart
MaterialApp(
  builder: (context, child) => LiquidGlassWindowGeometryScope(child: child!),
  home: const ConversationPage(),
);
```

Read the geometry from a descendant of the scope with
`LiquidGlassWindowGeometry.of(context)`. Use the values to choose pane
layouts, place your app's vertical controls and keep them away from reserved
areas.

| Property | What it reports |
| --- | --- |
| `size` | The Flutter window size in logical pixels |
| `safeArea` | The window's `MediaQuery.viewPadding`, including system insets while the keyboard is open |
| `horizontalSizeClass`, `verticalSizeClass` | UIKit's `compact` or `regular` class for each axis, when available |
| `verticalBarEdge` | UIKit's recommended `leading` or `trailing` edge for vertical navigation, when available |
| `topBarFrame` | The window-space rectangle UIKit provides for a 48-point top control row on supported iPhones |
| `displayFeatures` | Flutter's display features together with active UIKit divisions, in Flutter window coordinates |
| `reservedRegions` | Rectangles with a division or occlusion kind, an `isActive` flag and the reported fold posture |
| `windowControlMargins` | UIKit guide-adjusted margins for iPad window controls, when available |
| `activeDivision`, `inactiveDivision`, `activeOcclusions` | Current layout divisions, flat folds and active system obstructions |
| `subScreens`, `subScreenFor(anchorPoint: ...)` | Panes separated by active folds or hinges, and the nearest pane to a window-space point |

The scope passes the combined `displayFeatures` to its descendants'
`MediaQuery`. Flutter's `DisplayFeatureSubScreen` can use that list to place
content within a pane. Outside a scope, `LiquidGlassWindowGeometry.of(context)`
reads the current `MediaQuery`. Android uses the features reported by Flutter.
On older iOS versions, the scope uses the information available from Flutter
and UIKit, and unavailable native properties are `null`.
[Flutter display features](https://api.flutter.dev/flutter/widgets/MediaQueryData/displayFeatures.html) ·
[Flutter sub-screen layout](https://api.flutter.dev/flutter/widgets/DisplayFeatureSubScreen-class.html) ·
[Runnable window geometry example][window-example]

On iOS 27.1 and later, builds using the iOS 27.1 or later SDK read UIKit's
vertical edge, top bar guide and reserved regions. Window control margins
are available on iPadOS 26 and later.
[UIKit reserved regions](https://developer.apple.com/documentation/uikit/uiview/reservedregion) ·
[iPad window control layout](https://developer.apple.com/videos/play/wwdc2025/282/)

### iPad windows

Use `LiquidGlassAdaptiveTabScaffold` for a top tab bar in regular-width
iPadOS 26+ windows. UIKit lays out the tabs and eligible navigation icons on
one row. The scaffold uses the system content guide for the row height and
keeps an explicit title, subtitle, text actions or custom long presses below
it. A compact window returns the tabs to the bottom. A full-width
`LiquidGlassNavigationBar` leaves room for the window controls on their
physical side, including in right-to-left layouts.

An explicit `Scaffold.bottomNavigationBar` slot stays at the bottom on iPad.
The adaptive scaffold keeps the body mounted across window size changes.

### iPhone Duo

Build with Xcode 27.1 or later. By default, UIKit stacks status items,
navigation controls and tabs along the side on the cover and in inner
landscape. In inner portrait, navigation controls appear at the top and
tabs at the bottom. The package follows `verticalBarEdge` and the window's
safe area. A camera cutout alone never requests a side bar. No hardware
identifier, hinge-angle threshold or extra side padding is needed.

`LiquidGlassTabBar` in `Scaffold.bottomNavigationBar` can follow the system
edge directly. Keep that scaffold's interactive content inside `SafeArea`.
The bars and popup routes share a window subscription, even without an
app-wide scope. Install `LiquidGlassWindowGeometryScope` above the Navigator
when your own pages also need to read native window geometry.
With a plain `Scaffold.appBar`, navigation buttons stay in its 64-point
heading when the status items are on the side. For automatic side clearance,
the full system heading height and navigation actions above the tabs, use
`LiquidGlassAdaptiveTabScaffold`:

```dart
LiquidGlassAdaptiveTabScaffold(
  appBar: LiquidGlassNavigationBar(
    title: 'Library',
    leading: [
      LiquidGlassAction(
        id: 'back',
        label: 'Back',
        icon: Icons.arrow_back,
        sfSymbol: 'chevron.backward',
        onPressed: goBack,
      ),
    ],
    actions: [
      LiquidGlassAction(
        id: 'history',
        label: 'History',
        icon: Icons.history,
        sfSymbol: 'clock.arrow.circlepath',
        onPressed: showHistory,
      ),
    ],
  ),
  body: SafeArea(child: pages[selectedIndex]),
  tabBar: LiquidGlassTabBar(
    items: const [
      LiquidGlassTabItem(label: 'Today', icon: Icons.sunny, sfSymbol: 'sun.max'),
      LiquidGlassTabItem(label: 'Saved', icon: Icons.bookmark, sfSymbol: 'bookmark'),
    ],
    selectedIndex: selectedIndex,
    onSelected: (index) => setState(() => selectedIndex = index),
    trailingAction: LiquidGlassAction(
      id: 'search',
      label: 'Search',
      onPressed: openSearch,
    ),
  ),
);
```

For a vertical bar, `UITabBarController` lays out at the full window size so
its controls line up with the status items. Only the system side inset
accepts touches. The glass can expand past it during a press. In native mode a
`UINavigationController` receives separate groups of icons and menus from
`leading` and `actions`. On the iOS 27.1 simulator,
UIKit places `leading` below the status area, then `actions`, then the tabs
near the bottom. An optional `trailingAction` appears below the tabs.
UIKit handles spacing, selection, accessibility and overflow. Text-only
actions and custom long presses stay in the heading.

Give every tab a title and an icon. While holding a destination on the
vertical bar, UIKit expands the group and shows names below the icons. It
collapses again on release. `showLabels: false` applies to horizontal bars;
the vertical bar still receives the titles.

With a vertical bar, the adaptive scaffold places the title at the leading
edge of the top row. In inner portrait, both groups return to the sides
of the title. The [UIKit bar layout guide](https://developer.apple.com/documentation/technologyoverviews/adjusting-bar-behavior-on-iphone-duo#Place-a-custom-bar)
aligns the 48-point buttons with the clock and status icon. The title stays
centered on the window when it fits. Content begins at the top safe-area
boundary. The scaffold consumes the system side inset once and preserves
the body's element as the tabs return to the bottom.

For a [horizontal toolbar on the inner display][duo-horizontal],
the app's host controller can request [horizontal bars](https://developer.apple.com/documentation/uikit/uiverticalbarbehavior/disabled).
UIKit changes the status items and the tab bar together. The
[example host][example-host] does this only at
regular width when launched with `-GlassHorizontalToolbar`. The compact
cover keeps automatic placement. The plugin leaves this policy to the host.

For an active fold, headings avoid the divider and popovers follow the
anchor's pane as it moves. Alerts and sheets accept `anchorPoint` in logical
window coordinates. With no anchor, a vertical split uses the leading pane;
sheets and action sheets use the lower pane on a horizontal split. The modal
barrier still covers the chosen Navigator. Use `LiquidGlassHinge.listenable`
for optional continuous input (`angleRadians` and `status`), and use
`LiquidGlassWindowGeometry` for layout. The listenable's value is `null`
before the first reading and when hinge data is unavailable.

[Runnable Duo example][duo-example] ·
[UIKit comparison][duo-comparison] ·
[Action groups and overflow][duo-groups] ·
[Apple: Adjusting bar behavior](https://developer.apple.com/documentation/technologyoverviews/adjusting-bar-behavior-on-iphone-duo) ·
[Apple: Designing for iPhone Duo](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo)

| Cover | Inner display, landscape | Inner display, portrait |
| --- | --- | --- |
| ![Clock, actions, tabs and search on the right][duo-cover] | ![System actions and vertical tabs in landscape][duo-landscape] | ![System tabs at the bottom in portrait][duo-portrait] |

## Component catalog

The package covers 22 UI capabilities. Icon buttons are a constructor variant;
alert and action sheet are two styles of the same helper, and
`LiquidGlassActionBar` composes the button and the shared capsule without a
rendering path of its own. See the
[component coverage matrix][coverage] for individual rendering
paths, constraints and regression sources.

| Family | Public API |
| --- | --- |
| Surfaces and actions | `LiquidGlassSurface`, `LiquidGlassButton`, `LiquidGlassButton.icon`, `LiquidGlassButtonGroup`, `LiquidGlassActionBar` |
| Navigation and grouping | `LiquidGlassNavigationBar`, `LiquidGlassTabBar`, `LiquidGlassAdaptiveTabScaffold`, `LiquidGlassSegmentedControl<T>`, `LiquidGlassToolbar`, `LiquidGlassScrollEdgeEffect` |
| Values | `LiquidGlassSlider`, `LiquidGlassSwitch`, `LiquidGlassStepper` |
| Status | `LiquidGlassActivityIndicator`, `LiquidGlassProgressView` |
| Picking | `LiquidGlassDatePicker`, `LiquidGlassColorPicker` |
| Search | `LiquidGlassSearchField`, `LiquidGlassSearchScaffold` |
| Presentations | `LiquidGlassMenuButton<T>`, `showLiquidGlassMenu<T>`, `showLiquidGlassAlert<T>`, `showLiquidGlassSheet<T>`, `showLiquidGlassPopover<T>` |

### Controlled values and search

Value controls do not own application state. Accept an edit by rebuilding with
the new value; a null `onChanged` disables the control. Programmatic updates do
not emit change callbacks. Native bridges reconcile unaccepted edits to the
value supplied by the caller.

```dart
LiquidGlassSlider(
  value: volume,
  divisions: 10,
  semanticLabel: 'Volume',
  onChanged: (value) => setState(() => volume = value),
);

LiquidGlassStepper(
  value: quantity,
  min: 1,
  max: 12,
  step: 1,
  semanticLabel: 'Quantity',
  onChanged: (value) => setState(() => quantity = value),
);
```

Sliders require a finite value in a finite, nonempty range and positive
`divisions`, when specified. Steppers require a positive `step`; passing a bound
clamps to it, or wraps to the opposite bound with `wraps: true`. The fallback
supports press-and-hold repetition. Progress is determinate, from 0 to 1.
Status indicators do not add another glass layer behind their content. On the
native path, package-owned bridges use `UIActivityIndicatorView` and
`UIProgressView`. Progress, animation and color updates retain the UIKit instance;
configuration is reapplied after creation and native visibility participates in
nested popup suppression.

`LiquidGlassToolbar(groups: [...])` takes groups of `LiquidGlassAction`. Each
group shares one capsule; distinct groups retain spacing and can scroll
horizontally when constrained. Supply stable action IDs and accessible labels.

`LiquidGlassSearchField` keeps editing in a Flutter `TextField`, including
selection and IME composing state. Supplied `TextEditingController` and
`FocusNode` objects remain caller-owned; dispose them in their owning State.
`onChanged` is immediate: debouncing, requests and results belong to the app.
Clear empties the draft and invokes `onChanged('')` and `onClear`; Cancel removes
focus and invokes `onCancelled` without clearing the draft.

`LiquidGlassSearchScaffold` accepts a caller-owned `body`, `searchResults`,
`searchController`, selected tab and controlled `searchActive` state. It retains
the body while results are shown and hides bottom tabs while the keyboard is
visible. It does not create a Navigator. Use your existing router or an
`IndexedStack` for independently retained tab pages.

### Date and color pickers

```dart
LiquidGlassDatePicker(
  value: scheduledAt,
  mode: LiquidGlassDatePickerMode.dateAndTime,
  style: LiquidGlassDatePickerStyle.compact,
  minuteInterval: 5,
  onChanged: (value) => setState(() => scheduledAt = value),
);

LiquidGlassColorPicker(
  selectedColor: accent,
  supportsAlpha: true,
  semanticLabel: 'Accent color',
  onChanged: (value) => setState(() => accent = value),
);
```

Date pickers support `date`, `time` and `dateAndTime` modes, with `compact`,
`inline` and `wheels` styles. Native rendering uses `UIDatePicker`; the compact
fallback opens a sheet containing the Material calendar and package-owned time
wheels. Wheel labels, date order and 12/24-hour formatting reuse SDK localization
resources; no Cupertino picker or theme is instantiated. Install your
app's `flutter_localizations` delegates for supported locales. A picker `locale`
override does not install localization delegates by itself.

All dates are displayed in the device's **local calendar**, including UTC input.
Callbacks preserve the input's UTC/local representation: UTC input returns UTC
output. Date-only edits preserve the existing local time, including seconds and
subseconds; time-only edits preserve the existing local date. Time modes clear
seconds and use a minute grid. Supported `minuteInterval` values are
`1, 2, 3, 4, 5, 6, 10, 12, 15, 20, 30`.

Date-only bounds compare local calendar dates. Time-mode lower bounds round up
and upper bounds round down to selectable minutes; time-only selection is also
limited to the input's local day. Empty ranges, unsupported intervals and local
years outside 1–9999 fail explicitly. Normalizing a displayed value does not emit
a callback. Calendar reconstruction follows Dart/platform local-time rules,
including daylight-saving transitions; this is not a named-time-zone API.

Colors are controlled **sRGB** values. The fallback sheet has RGB/alpha sliders
and HEX editing; native rendering uses `UIColorWell` and the system picker.
With an explicit `semanticLabel`, physical and accessibility activation share
one package-owned `UIColorPickerViewController` presentation. Unlabeled native
wells retain UIKit's default interaction and accessibility behavior.
HEX accepts `RRGGBB` or `RRGGBBAA`, optionally prefixed with `#`; alpha is last,
unlike Dart's integer `AARRGGBB` notation. Invalid HEX does not emit an edit.
The fallback sheet's English text can be replaced: `hexLabelText` and
`hexErrorText` replace the HEX field's label and error, and
`channelSemanticFormatterCallback` the values that screen readers announce for
the R, G, B and A sliders. Without `semanticLabel` or `title`, the fallback
well is labelled `Color`.
`supportsAlpha: false` hides alpha editing and emits opaque colors. Changes are
continuous; closing is not a rollback or a second commit. Maintain a separate
draft if the application needs explicit confirmation.

### Button details, subtitles and scroll edges

A button can carry a quieter detail after its label, a coloured mark and the
platform's pop-up indicator. On iOS 26 they map to the native button's title,
image and indicator, so the native press effect is kept; a native title that
does not fit ends with an ellipsis and its accessibility label stays whole.

```dart
LiquidGlassButton(
  label: 'Studio',
  detail: 'Online',
  sfSymbol: 'circle.fill',
  icon: Icons.circle,
  iconColor: Colors.green,
  iconSize: 10,
  menuIndicator: true,
  onPressed: openSwitcher,
);
```

`LiquidGlassMenuButton` passes the same options to its default trigger, and
`LiquidGlassNavigationBar(subtitle: ...)` shows a second line under the title.
Flutter lays out both lines on every platform. A button or menu trigger with
`detail` exposes one accessibility label and its available tap and long-press
actions. `semanticLabel` replaces the combined label.

iOS 26 softens content where it scrolls beneath floating bars, but only for
`UIScrollView`. `LiquidGlassScrollEdgeEffect` draws that effect for Flutter
scrollables in every mode. The `soft` style fades the page color over content.
The `hard` style uses an opaque band with a hairline and also applies when
transparency is reduced. An edge appears only while content is beneath it.

```dart
Scaffold(
  extendBodyBehindAppBar: true,
  appBar: const LiquidGlassNavigationBar(title: 'Files', subtitle: 'Workspace'),
  body: LiquidGlassScrollEdgeEffect(
    top: MediaQuery.paddingOf(context).top + 80,
    bottom: 96,
    child: ListView(padding: listPadding, children: rows),
  ),
);
```

### Tab labels, search and More

Use two to five destinations. [Apple recommends visible labels](https://developer.apple.com/design/human-interface-guidelines/tab-bars),
so `showLabels` defaults to `true`. For an icon-only horizontal bar, keep the
localized `label` for accessibility and use `showLabels: false`. On
`LiquidGlassSearchScaffold` the equivalent is `showTabLabels: false`.
When Search opens a page of its own, include it in `items`:

```dart
LiquidGlassTabBar(
  showLabels: false,
  items: const [
    LiquidGlassTabItem(label: 'Home', icon: Icons.home_outlined, selectedIcon: Icons.home),
    LiquidGlassTabItem(label: 'Search', icon: Icons.search),
    LiquidGlassTabItem(label: 'Explore', icon: Icons.explore_outlined, selectedIcon: Icons.explore),
    LiquidGlassTabItem(label: 'Notifications', icon: Icons.notifications_none, selectedIcon: Icons.notifications),
    LiquidGlassTabItem(label: 'Messages', icon: Icons.chat_bubble_outline, selectedIcon: Icons.chat_bubble),
  ],
  selectedIndex: selectedIndex,
  onSelected: (index) => setState(() => selectedIndex = index),
);
```

On iOS a valid `sfSymbol` supplies both states. Omit it to choose distinct
Flutter glyphs (`UITab.selectedImage` is available from iOS 26.1). A symbol
unavailable on the installed OS falls back to the supplied Flutter icon.

Holding an icon-only iPhone bottom tab keeps it icon-only. At accessibility
text sizes the system large content viewer can show a larger icon in the
center of the screen. Visible titles, More and an independent search command
also give that preview a name. This differs from the expanding
[Duo side bar](#iphone-duo).

`LiquidGlassTabBar(trailingAction: ...)` adds an independent command.
When space permits, UIKit displays it as a separate button.
On a bottom bar it follows the tabs: on the right in left-to-right layouts
and the left in right-to-left layouts. There is no separate side setting.
Supply `icon: Icons.add` and `sfSymbol: 'plus'` for a create action, or omit
both for the default magnifying glass. Tapping the button invokes `onPressed`
and preserves the selected tab. With
`LiquidGlassSearchScaffold(searchPlacement: LiquidGlassSearchPlacement.tabBar)`
that button starts search, and the field docks at the bottom above the keyboard
with a close button until search ends.

With five destinations **and** a command, a compact bottom bar presents the
first four destinations and **More**. More opens a Flutter route listing the
fifth destination and the command. The bar stays native on iOS 26+. UIKit
can show all six directly with regular width and height, or on a
regular-height vertical bar. A compact-height vertical bar uses More.
The Flutter fallback uses More for six controls. Keep a `Navigator` above
the bar. The order stays under app control; the list has no reordering UI.

### Menus and typed presentations

```dart
LiquidGlassMenuButton<String>(
  label: 'More',
  items: const [
    LiquidGlassMenuItem(
      value: 'copy', label: 'Copy', icon: Icons.copy, sfSymbol: 'doc.on.doc',
    ),
    LiquidGlassMenuItem(
      value: 'organize',
      label: 'Organize',
      children: [
        LiquidGlassMenuItem(value: 'archive', label: 'Archive'),
        LiquidGlassMenuItem(
          value: 'delete',
          label: 'Delete',
          destructive: true,
        ),
      ],
    ),
  ],
  onSelected: handleAction,
);

final result = await showLiquidGlassSheet<String>(
  context: context,
  initialDetent: LiquidGlassSheetDetent.medium,
  builder: (sheetContext) => ListView(
    primary: true,
    padding: const EdgeInsets.all(20),
    children: [
      const Text('Choose an option'),
      LiquidGlassButton(
        label: 'Done',
        onPressed: () => Navigator.of(sheetContext).pop('done'),
      ),
    ],
  ),
);
```

Menu values must be stable and unique across the whole item tree. Items expose
`enabled`, `destructive`, `selected`, `icon` and nested `children`. Opening takes
a snapshot of the tree; only leaf selection returns a value. Independent menu
buttons own their anchors and presentation state. `onCanceled` distinguishes a
dismissal from `onSelected`.

### Alerts and action sheets

Existing `showLiquidGlassAlert<T>` calls use the new presentation. For example:

```dart
final remove = await showLiquidGlassAlert<bool>(
  context: context,
  title: const Text('Delete this entry?'),
  content: const Text('This also removes its reminders.'),
  actions: const [
    LiquidGlassAlertAction(label: 'Cancel', value: false, cancel: true),
    LiquidGlassAlertAction(label: 'Delete', value: true, destructive: true),
  ],
);
```

`showLiquidGlassAlert<T>` takes a nonempty list of `LiquidGlassAlertAction<T>` with
`label`, `value`, `enabled`, `destructive`, `cancel` and optional `icon`. Choose
`LiquidGlassAlertStyle.alert` or `.actionSheet`. Cancel actions return null,
regardless of their supplied value. `preferredIndex` highlights an enabled
ordinary action by its original index. A cancel, disabled or destructive
action cannot be preferred.

| Style | Outside tap when `barrierDismissible` is omitted |
| --- | --- |
| `.alert` with an enabled action | Stays open |
| `.actionSheet` or all actions disabled | Dismisses with `null` |

Use `true` to allow outside dismissal or `false` to block it and disable the
Flutter Escape shortcut. The default Flutter panel allows Escape. UIKit owns
keyboard behavior in system presentations. System back and programmatic
Navigator pops are separate from the barrier.

On iOS 26+ in native mode, a root presentation with plain `Text` and
supported actions uses `UIAlertController`. UIKit owns the entire alert,
including its colors, dimming and motion. A system action sheet requires
outside dismissal, an enabled cancel action and no preferred action.
[Apple's source-less action sheet](https://developer.apple.com/videos/play/wwdc2025/284/?time=886)
is centered. This helper supplies no UIKit source view: `anchorPoint` only
selects a fold-separated pane. Use `showLiquidGlassSheet` for bottom content
or `showLiquidGlassPopover` for content attached to a widget.

Custom widgets, styled or keyed text, action icons, custom `semanticLabel`
or `barrierColor`, `useRootNavigator: false`, explicit pane placement,
active folds and unsupported dismissal or action combinations use a Flutter
panel. The panel also handles native presentation refusal, older iOS and
Android. A single heading or message is centered; a pair aligns to the
reading edge. Two actions share a row when their text and icons fit. Cancel
comes first in a row and last in a stack. Scrolling or dragging out of an
editor cannot commit an action. Flutter confirmations and bottom sheets dim
the page with 20% black in light mode and 48% in dark mode by default.

All presentation helpers return `Future<T?>`; cancellation returns null, and
`Navigator.of(popupContext).pop(value)` returns a typed result. Each helper
keeps its Flutter `PopupRoute`, including during system alerts. They default to the root
Navigator; use `useRootNavigator: false` for the nearest Navigator, and install a
`LiquidGlassNavigatorObserver` on the chosen Navigator.

### Sheets and popovers

Sheets accept an ordinary `WidgetBuilder`, medium/large `detents`, an
`initialDetent` included in that list, `enableDrag`, `showDragHandle` and
`barrierDismissible`. For coordinated content scrolling and detent dragging,
the builder's **one primary vertical scroll view** must use `primary: true` or
`PrimaryScrollController.of(sheetContext)`. An unrelated scroll controller cannot
coordinate sheet expansion. Non-scrolling content can still use the drag handle.
The route applies keyboard and safe-area constraints.

Pass `fitContent: true` for a sheet that is only as tall as its content, up to
the large detent, instead of one that opens at a detent; `detents` and
`initialDetent` do not apply. As in a modal bottom sheet, the content is laid out
with a bounded height and decides its own size, so use a `Column` with
`mainAxisSize: MainAxisSize.min` and give anything that can outgrow the sheet its
own scrolling (`ListView(shrinkWrap: true)`, or a `SingleChildScrollView` in a
`Flexible`). The builder still receives a `PrimaryScrollController`. There are no
intermediate stops: the handle pulls the whole sheet down, and releasing it a
quarter of the way down, or with a quick downward flick, dismisses the sheet.

```dart
final saved = await showLiquidGlassSheet<String>(
  context: context,
  fitContent: true,
  builder: (sheetContext) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Rename session'),
        const TextField(),
        LiquidGlassActionBar(
          actions: [
            LiquidGlassAction(
              id: 'cancel',
              label: 'Cancel',
              onPressed: () => Navigator.of(sheetContext).pop(),
            ),
            LiquidGlassAction(
              id: 'save',
              label: 'Save',
              onPressed: () => Navigator.of(sheetContext).pop('saved'),
            ),
          ],
        ),
      ],
    ),
  ),
);
```

`LiquidGlassActionBar(actions: [...])` is the action row of a sheet or form. The
last `LiquidGlassAction` is the one the form exists for, so it becomes a
prominent button at the trailing edge; any earlier actions share one glass
capsule at the leading edge. When both do not fit on one line, as with large text
on a narrow screen, they stack at the trailing edge, and the capsule scrolls
sideways if it still cannot fit. A disabled `prominent` button, including the
bar's last action, is drawn like any other disabled button until it can be
pressed, rather than as a solid accent fill under a faded label. Action IDs
become widget keys and the accessibility identifiers of the native buttons, which
are platform views that Flutter finders cannot press; UI tests find them by
identifier. `padding` is the space around the buttons; the bar always keeps 8
points above, below and before the capsule for its shadow.

`showLiquidGlassPopover<T>` requires `anchorContext` and `builder`, and accepts
`width`, `maxHeight`, `gap`, `fitContent` and `barrierColor`, which replaces its
8% black scrim. Keep the anchor mounted while presented. The popover is exactly `width` wide unless `fitContent` is set; it then
takes the content's intrinsic width between 160 and `width` (`LiquidGlassMenuButton`
accepts the same flag). It scales from the anchor edge it is attached to. The
popover follows layout changes, flips/clamps within available keyboard-safe
space and dismisses when its anchor is removed. The package's alerts, sheets
and popovers leave the native glass of the page below them on screen, dimmed by
the barrier; other popups and nested combinations isolate the routes below
them until the outgoing route's transition finishes (see
[Native rendering and overlays](#native-rendering-and-overlays)). Locally scoped themes are captured when opening; place a
live application-wide theme above the Navigator for global appearance updates.

## Interaction feedback and long press

The fallback slider, switch, stepper buttons, date wheels and activity indicator
are package-owned implementations. They use Flutter drawing, gestures, focus,
semantics and scrolling rather than Cupertino control widgets. Date wheels still
reuse the SDK's localized labels and date order. The inline Material calendar and
Flutter text editors remain in use; native iOS controls keep their system behavior.

```dart
LiquidGlassTheme(
  data: const LiquidGlassThemeData(
    feedback: LiquidGlassFeedbackData(haptics: true, sound: false),
  ),
  child: LiquidGlassButton(
    label: 'Preview',
    onPressed: openPreview,
    onLongPress: showDetails,
    longPressSemanticLabel: 'Show details',
  ),
);
```

Both feedback permissions default to `true`, following platform conventions;
they do not mean that every click vibrates. Android button activation uses its
system click sound, while ordinary iOS button clicks add no haptic or sound.
Recognized long presses use platform long-press feedback. Package-owned discrete
selections provide selection feedback; continuous sliders only give haptics at
endpoints. Date-wheel changes use selection feedback and an iOS system tick.
Stepper holds confirm once and then repeat silently every 100 ms. Programmatic
updates, unchanged selections and cancelled gestures do not generate new feedback.

`LiquidGlassFeedbackData.copyWith` independently changes haptic and sound
permissions. Use a nested theme to override a subtree. The flags govern only
feedback explicitly sent by this package: native system controls and the retained
Material calendar may provide feedback of their own. No custom audio assets,
private sound identifiers or device-setting overrides are used. Reduced motion
controls visual animation independently of these permissions.

Buttons, icon buttons and `LiquidGlassAction` accept `onLongPress` and an optional
`longPressSemanticLabel`. A long-only action is enabled; loading or two null
callbacks disables both interactions. Holding activates once, and releasing the
same gesture does not also click. Shared capsules keep independent action targets.
Only the stepper repeats. Scroll takeover, leaving the target, route coverage,
backgrounding and disposal cancel applicable pending gestures.

On iOS 26+ in native mode, the default menu trigger uses `UIButton.menu`.
Set `triggerChild` to give the button a custom Flutter appearance and keep
UIKit in charge of the menu. The child supplies the appearance and size.
The menu button owns pointer input and accessibility. UIKit delivers a choice
to `onSelected` when the action is committed, before the dismissal animation
finishes. Update the value there so a subsequent Save action sees it.
`onCanceled` runs only when the menu closes without a choice. In a scrolling
layout, start the scroll outside the trigger or place it in a fixed header.
[UIKit menu activation](https://developer.apple.com/documentation/uikit/uicontrol/showsmenuasprimaryaction)

Use `sfSymbol` to prefer an iOS symbol, `iconPng` for a bitmap, and `icon` as a
portable glyph. Both paths can display the supplied PNG. The custom
`builder(context, open)` and explicit `LiquidGlassMenuTrigger.tap` and
`.longPress` modes keep the Flutter popover. Its layout uses `width`,
`fitContent`, and `useRootNavigator`.

Use `showLiquidGlassMenu<T>` to open the same kind of menu from an existing
control. Pass the control's mounted `BuildContext` as `anchorContext`.
Menu data supports `subtitle`, `selected`, `enabled`, and `destructive`.
Use a parent with `children` and `displayInline: true` for a section.
The future returns the selected value when the action runs, or `null` if the
menu closes without a choice. In native mode on iOS 26+, the plugin gives a
transparent UIKit button the anchor's bounds and calls `performPrimaryAction()`.
An active editor keeps its keyboard focus.
Fallback modes and other targets open the Flutter menu.
[UIKit primary action](https://developer.apple.com/documentation/uikit/uicontrol/performprimaryaction%28%29)

Native icon buttons with long-press actions use the same UIKit glass style.
Navigation bars combine a Flutter heading with native capsules. Haptic strength,
audibility and assistive-technology experience still need physical-device
acceptance; test channel counts and simulator gestures are not substitutes.

## Custom colors

`LiquidGlassThemeData.colors` accepts a `LiquidGlassColors` object. Every color
field is optional: omitted values retain the package's current theme-derived
defaults. This is an arbitrary-color API, not a fixed collection of palettes.
Override only the tokens your app needs:

```dart
LiquidGlassTheme(
  data: const LiquidGlassThemeData(
    colors: LiquidGlassColors(
      accent: Color(0xff2459b7),
      onAccent: Colors.white,
      selection: Color(0xffe4edff),
      selectedForeground: Color(0xff152c56),
    ),
  ),
  child: controls,
);
```

| Token | Purpose |
| --- | --- |
| `surfaceTint` | Native material tint and opaque fallback fill |
| `foreground` | Ordinary control text and icons |
| `accent` / `onAccent` | Emphasized controls and their content |
| `selection` / `selectedForeground` | Selected capsule fill and selected content |
| `border` | Thin fallback outline color |
| `shadow` | Contact shadow color |

For a complete palette, derive colors from any Flutter `ColorScheme`. Use the
resolved light or dark scheme in the widget tree, so changing appearance also
updates the glass palette:

```dart
final scheme = Theme.of(context).colorScheme;
final glassData = LiquidGlassThemeData(
  colors: LiquidGlassColors.fromColorScheme(scheme),
);
```

The host can create its scheme with `ColorScheme.fromSeed`, use a hand-built
scheme or supply individual color tokens. The component catalog's optional teal
palette and the material probe's Neutral, Blue and Green choices are demonstration
presets only. Neutral keeps the original unbranded appearance; seed examples
generate separate light and dark schemes.

Both theme data and colors support `copyWith`, preserving fields not supplied.
Use this for a local override without dropping accessibility preferences or the
rest of the palette:

```dart
final inherited = LiquidGlassTheme.of(context);
final local = inherited.copyWith(
  mode: LiquidGlassMode.fallback,
  colors: inherited.colors.copyWith(
    border: const Color(0x6654719d),
  ),
);
```

Fallback `selection`, `border`, and `shadow` colors retain the alpha you
supply. Flutter fallback materials combine a bounded `BackdropFilter`, a
protective tint, a rim highlight and a contact shadow when the embedder reports
backdrop support. `blurSigma` controls the rich fallback blur. Set it to zero
to skip the filter and keep the fill solid with an ordinary outline and shadow.
`LiquidGlassMaterialQuality.simplified` halves the requested sigma, capped at
12, and `opaque` removes the blur, highlight and shadow.
On older iOS the bounded tab bar and confirmation panel enable backdrop
filtering by default. An explicit capability override takes precedence.

Android reports backdrop support and the public low-memory-device signal through
the package plugin. `auto` chooses the simplified material on a low-memory
device, and `reduceTransparency` or high contrast always chooses the opaque
surface. The first frame is conservative until the Android capability query
returns. An embedder or test can provide an explicit capability override with
`LiquidGlassMaterialCapabilitiesScope`. The low-memory signal is a hint, not a
GPU measurement. The native view, blur and decoration are behind the clipped
Flutter content. Changing the background keeps a `LiquidGlassSurface` child's
editing value, focus and scroll position intact.

On iOS 26+, colors are forwarded through the available public native tint,
foreground and selected-item APIs. UIKit keeps its native material and
accessibility behavior. Custom selection fills, outlines and shadows apply to
fallback drawing. The native bottom tab bar
does not accept a custom glass background. Native and fallback rendering are
therefore not expected to produce identical pixels for a custom palette.

## Rendering policy

| Preference | iOS 26+ | Other platforms |
| --- | --- | --- |
| `auto` / `native` | System Liquid Glass | Flutter approximation |
| `fallback` | Flutter approximation | Flutter approximation |
| `opaque` | Solid accessible surfaces | Solid accessible surfaces |

The table applies to adaptive surfaces and controls. Search fields and custom
popup contents retain Flutter editing, layout and routing; their backgrounds
follow the material policy. [System alerts](#alerts-and-action-sheets) use
UIKit for the complete presentation. Value controls use the applicable UIKit,
SwiftUI or package-owned Flutter control instead of adding a glass wrapper to
every element.
**Tabs use the system `UITabBarController` / `UITabBar` on iOS 26+,**
including `fallback` and `opaque`. They retain UIKit selection, hit testing and
system accessibility materials. `opaque` or `reduceTransparency` places a solid
backdrop behind the native bar; no private accessibility APIs are called. Reduced
motion, high contrast and large text do not replace native tabs with painted tabs.
On older iOS and Android, bottom tabs follow the table. On [iPhone Duo](#iphone-duo)
the same native controller type handles both placements.

`native` never forces an unsupported UIKit view. For the other controls,
`reduceTransparency` and `MediaQuery.highContrast` override the rendering preference
with opaque rendering. Reduced motion is separate: `reduceMotion` or
`MediaQuery.disableAnimations` stops fallback movement while retaining the chosen
material. Native controls continue to use system motion behavior. Large text
switches regular button groups and segmented controls to Flutter. The caller can
forward an explicit OS/application reduced-transparency preference through
`LiquidGlassThemeData`.

The Flutter fallback uses a bounded blur where available, a tint that mixes with
the backdrop, a thin outline with a light edge highlight, rounded corners, and
one soft shadow. Simplified fallback keeps the same material shape with a lower
blur budget. Opaque and high-contrast modes remove the blur and shadow.
The segmented track is 36 logical pixels at standard text sizes and grows for
large text. Fallback navigation centers the title on iOS and aligns it to the
leading edge elsewhere. Switches and sliders use the same explicit accent on
both paths and match the default system green and blue on iOS.

Fallback segments keep their 220ms selection animation. The Flutter bottom bar
sizes its capsule to the items, uses inline icons in compact landscape and
keeps captions on one line. Its selection lifts on press and tracks a drag
across tabs, including in right-to-left layouts. On a quick tap the callback
runs on release, while the lens finishes lifting and settles over the tab.
Dragging back to the active tab cancels the change. At accessibility sizes, holding
for about 200ms opens a centered preview. Native tabs and segments reject
late selections when their route is covered or the application is inactive.
Standard buttons retain a 48-point minimum touch target. Press feedback uses a
120 ms scale and neutral highlight even when Material splashes are disabled.
Reduced motion disables selection travel and press scale.

This Flutter material is an approximation. It uses a lightweight edge highlight
instead of a refraction shader and does not claim to reproduce UIKit's physical
glass rendering. iOS 26 native surfaces, shared button capsules and system tabs
retain their existing implementation.
Keep glass on toolbars/floating controls; use solid reading surfaces for code,
messages and forms. Text fields remain Flutter widgets inside a surface.

## Native rendering and overlays

Every native control is a package-owned UIKit bridge; no third-party native
package is involved. The tab bar is a system `UITabBarController` built with
`UITab`, with text and dot badges. A directly visible `trailingAction` uses
`UISearchTab`, the prominent tab on iOS 27. See [More](#tab-labels-search-and-more)
for compact layouts. When UIKit requests a vertical bar, the platform view receives the
height of the window. The segmented control is a
`UISegmentedControl` exactly as wide as the control. Icon buttons use the same
glass capsule as text buttons. The native
material behind `LiquidGlassSurface` is a UIKit view too, because a SwiftUI glass
container does not keep its shape in step with the safe area while a sheet slides
in. `liquidGlassNativeAvailable` is synchronous and valid on the first frame: it
is true when the target platform is iOS and the iOS major version is 26 or later.
It does not read `UIDesignRequiresCompatibility`.

Install a separate `LiquidGlassNavigatorObserver` on every Navigator that presents
popup routes. Dispose it when discarding a Navigator. The observer treats popups
in two ways:

- The package's own alerts, sheets and popovers (`showLiquidGlassAlert`,
  `showLiquidGlassSheet`, `showLiquidGlassPopover`, and `LiquidGlassMenu`, the
  menu buttons and the picker editors built on them) keep the native views of
  the page below them on screen when backed by native glass. System alerts
  present above the Flutter view. If UIKit declines an alert, the route
  restores its own scrim and isolates the page before showing the Flutter
  panel. The page's controls stay out of reach while a popup is open.
- Other popup routes (Material or Cupertino sheets, dialogs and menus, custom
  `PopupRoute`s) isolate the routes below them. Their native widgets keep their
  layout and state but leave Flutter painting, hit testing and semantics until
  the popup's exit transition completes, and each native control paints its
  Flutter rendering in its place, so the page does not show gaps. Merely making
  a UIKit view transparent is insufficient: its platform-view rectangle can
  still participate in composition and clip the Flutter content of a mixed
  native/Flutter popup.

A package popup also isolates the routes below it while a text field,
selectable text or `SelectionArea` in it has focus, because the selection
toolbar, its handles and the magnifier can extend past the popup, where the
page's native views would clip them. When the focus leaves, the page's native
views return in the frame after the toolbar has gone. A package popup whose
content resolves to fallback or opaque glass, for example under a local
`LiquidGlassTheme`, always isolates. A popup above an isolating popup isolates
everything below it; a package popup above an isolating one leaves the page
isolated. The observer tracks coverage across navigator boundaries and balances
removal, replacement and disposal. Flutter children of `LiquidGlassSurface`
remain painted while only its native material is excluded. As an additional
occlusion guard, the observer tells the plugin when the first isolating popup
appears and the last one leaves, over the package's own lifecycle channel, and
native views beneath it hide in UIKit. A Navigator without an observer hides
the native views of every route that is not current, the package's popups
included, and draws nothing in their place.

Use `LiquidGlassOverlayGuard` when a Flutter `OverlayEntry` above an open
package popup must draw over native views outside the popup's bounds. While
the guard is mounted, the popup isolates the page and the page's native
controls use their Flutter drawing until the guard is removed. Place passive
toasts outside the native bars' bounds and omit the guard to keep those bars
visible. Without a package popup, the guard has no effect. For other custom
overlays that must cover a native control, hide that control while the overlay
is on screen. Verify overlapping layouts on iOS hardware.

On ordinary iPhones `LiquidGlassNavigationBar` lays out a centered title and
optional subtitle between 44-point native Liquid Glass buttons and shared
capsules (`LiquidGlassButtonSize.bar`). Flutter keeps the 16- or 20-point
iOS side margins during transitions and back swipes. See [iPhone Duo](#iphone-duo)
for the shared status row and the vertical layout.

Use distinct action IDs across the bar. An action can use an SF Symbol,
a PNG (`iconPng`), or a Flutter glyph rasterized
for UIKit; `badge` renders inside the button's bounds (with `""` showing a dot
and `null` clearing it), `LiquidGlassNavigationMenu` opens a per-item UIKit
menu, and long-press actions and disabled items update or trigger natively
without falling back. Each side scrolls independently when crowded: drag
horizontally, then tap the revealed menu. Trays that fit keep UIKit's immediate
press-and-drag menu selection. While a dialog isolates the page, the inert
Flutter rendering fits the native tray's bounds.

## Performance

On iOS 26 each native control is its own platform view (`UiKitView`): every
button or button-group capsule, segmented control, slider, switch, stepper, date
picker, color well, progress or activity indicator and native
`LiquidGlassSurface` material, as well as each navigation tray and the tab bar.
Flutter composites each platform view separately, so many of them cost more GPU
time and memory than the same number of Flutter widgets. A list or settings page
with a switch on every row creates a UIKit switch for every row that is built.
Fallback surfaces use Flutter drawing and may allocate a bounded backdrop blur
when the capability policy selects the rich material. Apart from the popup
check in [doc/fallback-validation.md][fallback-validation], no hardware
GPU, frame-time or memory profile has been recorded for either path.

Keep glass on navigation and floating controls. Give a long list, a form or a
settings page the Flutter controls, keeping the app's colors and feedback:

```dart
LiquidGlassTheme(
  data: LiquidGlassTheme.of(context).copyWith(
    mode: LiquidGlassMode.fallback,
    materialQuality: LiquidGlassMaterialQuality.simplified,
  ),
  child: ListView(children: settingsRows),
)
```

`LiquidGlassMode.opaque` also removes the surface shadow. The tab bar stays
native on iOS 26 and later in every mode (see
[Rendering policy](#rendering-policy)). Profile pages that combine many native
controls in profile mode on a device.

## Known limitations

- Native glass needs iOS 26 or later; older iOS versions and Android use the
  Flutter approximation. The package declares only Android and iOS: web and
  desktop should take the fallback path but are neither declared nor tested.
- Search and pickers use the framework's `MaterialLocalizations`. Use a
  framework `MaterialApp` or install the appropriate delegates. See
  [apps that use material_ui](#apps-that-use-material_ui). Alerts use
  Material or Cupertino labels when available. Without Material localizations
  the generated More label is English. Keep `uses-material-design: true` in
  the app's pubspec for fallback icons.
- A few defaults are English: the fallback color sheet's HEX label, HEX error
  and channel values (see [Date and color pickers](#date-and-color-pickers)) and
  the slider's percentage value, which `semanticFormatterCallback` replaces.
- Regular button groups and segmented controls switch to Flutter at large
  text sizes. In native mode on iOS the navigation heading and bar buttons
  keep their fixed text size, including for long presses.
  Debug builds print each such reason
  once with `debugPrint`, naming the control and what to change; release
  builds print nothing. Native sliders, switches and steppers stay native at
  every text size.
- iPadOS 26.5 and 27.0 simulator checks cover full and resized windows on
  iPad Pro 11-inch (M5). Split View and physical devices need further testing.
  The tab bar has no customizable sidebar. Bottom sheets are at most 640
  points wide. iPad apps declaring `UIDesignRequiresCompatibility: true` use
  the Flutter panel for a source-less action sheet.
- iPhone Duo's vertical controls require the iOS 27.1 SDK and runtime. The
  system decides when to condense items. Physical Duo testing remains separate
  from [simulator checks][duo-example].
- The native bottom tab bar reserves its 92-point layout band while icons are
  prepared. Its first frame can still be empty.
- `liquidGlassNativeAvailable` reads only the iOS major version and ignores
  `UIDesignRequiresCompatibility`. Custom `OverlayEntry` presentations do not
  hide native views; overlay content above the package's popups needs
  `LiquidGlassOverlayGuard`, and a package popup's own Flutter overlays other
  than the text selection toolbar, such as a `Tooltip` or a `MenuAnchor` that
  extends past it, can be clipped where the page's native glass is (see
  [Native rendering and overlays](#native-rendering-and-overlays)). This
  depends on Flutter's iOS platform view composition and is rechecked when the
  Flutter version changes.
- Some hosted iOS 26.5 and 27.2 simulator runs do not show the system color
  palette after its first real tap. A standalone UIKit app also reproduced this
  on iOS 26.5. See the [first-use validation rule][first-use].
  Physical haptics and sound, full
  VoiceOver/TalkBack and keyboard/IME acceptance, and hardware rendering and
  performance have not been verified (see [Validation](#validation)).

## Validation

Run these commands from the `flutter-adaptive-liquid-glass` package root:

```sh
flutter pub get
flutter analyze
flutter test
cd example
flutter pub get
flutter run
```

To build the example with Swift Package Manager (the default from Flutter
3.44), name the checkout directory `flutter_adaptive_liquid_glass`, for example
`git clone https://github.com/starroyhq/flutter-adaptive-liquid-glass flutter_adaptive_liquid_glass`.
Flutter adds the plugin's Swift package to the example's Xcode project as a
local override, and the two package identities must match; CI checks out the
repository the same way. Apps that use the package from pub.dev or through a
path dependency are not affected.

The independent example contains iOS/Android host projects and opens
`ComponentCatalogApp` by default, with Controls, Pickers, Popups and Search pages.
Its Appearance action changes rendering mode, system/light/dark appearance,
custom color, reduced motion and reduced transparency. The original material and
mixed-modal probes remain available through compile-time flags. See
[example acceptance steps][example], the
[coverage matrix][coverage], the
[component validation record][component-validation] and
[interaction validation record][interaction-validation].
The recorded local checks include Android 15, iOS 18.6 and iOS 27 simulator
integration runs; they are separate from release CI and publication status.
Normal-duration native slider input is covered by the dedicated XCTest scheme.
The iOS 26 CI gate runs that scenario on an actual iOS 26 simulator; it does not
represent a complete interactive sweep of every control on that OS. Physical
haptic and sound behavior, full VoiceOver/TalkBack and keyboard/IME acceptance,
and hardware rendering/performance remain outside simulator validation. See the
[release validation record][release-validation] for the executed scope.

## License

Released under the [MIT License][license]. Attribution for adapted code is in
[THIRD_PARTY_NOTICES.md][notices].

## Continuous integration

The `Component checks` workflow runs for pull requests, pushes to `main` or
`release/**`, tag pushes and manual dispatch. See the
[CI guide][ci] for the macOS job selection on pull requests.
Its main jobs pin Flutter 3.41.9, enforce the root/example lockfiles, format and
analyze both, validate API documentation links and run both test suites.
After quality passes, separate jobs build the
example Debug APK (Java 17) and an arm64 iOS simulator application (macOS 26).
The iOS job generates Flutter configuration, enforces `Podfile.lock`, then invokes
`xcodebuild` directly to avoid the toolchain's combined-architecture parsing issue;
it builds the plugin through CocoaPods.
The arm64 interaction jobs run the controls and palette suites separately
with Xcode 26.6 on an iOS 26 simulator (`macos-26` image) and with Xcode 27.1
on an iOS 27 simulator (`xcode-27` image). Each boots its own iPhone 17 Pro
simulator and runs its part of the
`NativeSliderAcceptance` XCTest scheme. The controls suite includes hosted
menu tests that hold the dismissal animation open and UI tests that exercise
system input. Each job uses the newest installed runtime for its iOS major
version that supports iPhone 17 Pro.
Two more jobs follow the current stable channel. `quality-stable` analyzes and
tests both packages and builds the example Debug APK with Java 17. It resolves
dependencies without `--enforce-lockfile`
because the SDK packages that `flutter_test` pins change with every Flutter
release. `ios-simulator-stable` then builds the same arm64 simulator application
with Swift Package Manager, the default from Flutter 3.44, and Xcode 27.1
(`xcode-27` image), so the native code compiles against both the iOS 26 and the
iOS 27 SDK. It fails unless the plugin and its privacy manifest come from the
Swift package. These jobs upload
no artifacts and, like the others, must pass for a release run.
The APK, archived simulator `.app` and native XCTest result bundles are retained
for 14 days. Build success does not establish native animation, IME,
accessibility or GPU performance. The separate Flutter integration scenarios
are runnable locally; CI formats/analyzes those sources but does not run that
suite on a device. Configuration is not evidence of a successful run for a
release commit. See the
[component validation record][component-validation] and
[interaction validation record][interaction-validation] for executed checks;
[fallback validation][fallback-validation] preserves the earlier release's
validation record.

## GitHub releases

Prepare a version tag and a draft GitHub Release with reviewed notes, then run
`Publish release assets` manually with that tag and a successful `Component checks`
run ID for the same commit. The workflow verifies the package version, source
commit, workflow identity and artifact SHA256 digests before uploading the example
APK, simulator archive and `SHA256SUMS`, then publishing the draft.

Artifact transfer happens entirely on a GitHub runner; no local download or rebuild
is needed. The regular CI remains read-only. Only the manually dispatched publish
job has release write access. Existing release assets are not overwritten; if a
partial upload needs recovery, inspect the draft before retrying.

For 0.3.0 only, the maintainer accepted the recorded native first-use failure.
Its example artifacts are transferred manually from the successful build jobs
with the same identity and digest checks, plus published provenance. The normal
workflow and test assertions are unchanged. See the
[explicit release decision][decision-0.3.0].

[changelog]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/main/CHANGELOG.md
[release-0.13.0]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/v0.13.0/doc/release-0.13.0.md
[release-0.12.0]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/v0.12.0/doc/release-0.12.0.md
[release-0.11.0]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/v0.11.0/doc/release-0.11.0.md
[release-0.10.0]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/v0.10.0/doc/release-0.10.0.md
[release-0.9.2]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/v0.9.2/doc/release-0.9.2.md
[release-0.9.1]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/v0.9.1/doc/release-0.9.1.md
[release-0.9.0]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/v0.9.0/doc/release-0.9.0.md
[release-0.8.0]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/v0.8.0/doc/release-0.8.0.md
[release-0.7.0]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/v0.7.0/doc/release-0.7.0.md
[release-0.6.1]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/v0.6.1/doc/release-0.6.1.md
[release-0.6.0]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/v0.6.0/doc/release-0.6.0.md
[release-0.5.2]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/v0.5.2/doc/release-0.5.2.md
[release-0.5.1]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/v0.5.1/doc/release-0.5.1.md
[release-0.5.0]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/v0.5.0/doc/release-0.5.0.md
[release-0.4.0]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/v0.4.0/doc/release-0.4.0.md
[release-0.3.0]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/v0.3.0/doc/release-0.3.0.md
[release-0.2.1]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/v0.2.1/doc/release-0.2.1.md
[release-0.2.0]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/v0.2.0/doc/release-0.2.0.md
[decision-0.3.0]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/v0.3.0/doc/release-0.3.0.md#validation-and-accepted-release-limitation
[example]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/main/example/README.md
[example-host]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/main/example/ios/Runner/SceneDelegate.swift
[window-example]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/main/example/README.md#window-geometry-example
[duo-example]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/main/example/README.md#iphone-duo-example
[duo-horizontal]: https://raw.githubusercontent.com/starroyhq/flutter-adaptive-liquid-glass/v0.13.0/doc/images/duo-landscape-horizontal.webp
[duo-comparison]: https://raw.githubusercontent.com/starroyhq/flutter-adaptive-liquid-glass/v0.13.0/doc/images/duo-uikit-comparison.webp
[duo-groups]: https://raw.githubusercontent.com/starroyhq/flutter-adaptive-liquid-glass/v0.13.0/doc/images/duo-action-groups.webp
[duo-cover]: https://raw.githubusercontent.com/starroyhq/flutter-adaptive-liquid-glass/v0.13.0/doc/images/duo-cover.webp
[duo-landscape]: https://raw.githubusercontent.com/starroyhq/flutter-adaptive-liquid-glass/v0.13.0/doc/images/duo-inner-landscape.webp
[duo-portrait]: https://raw.githubusercontent.com/starroyhq/flutter-adaptive-liquid-glass/v0.13.0/doc/images/duo-inner-portrait.webp
[coverage]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/main/doc/component-coverage.md
[component-validation]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/main/doc/component-validation.md
[interaction-validation]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/main/doc/interaction-validation.md
[surface-validation]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/main/doc/native-surface-validation.md
[accessibility-validation]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/main/doc/native-accessibility-validation.md
[first-use]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/main/doc/native-accessibility-validation.md#first-use-skip-in-the-gate-from-050
[fallback-validation]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/main/doc/fallback-validation.md
[release-validation]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/main/doc/release-validation.md
[ci]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/main/doc/development/ci.md
[license]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/main/LICENSE
[notices]: https://github.com/starroyhq/flutter-adaptive-liquid-glass/blob/main/THIRD_PARTY_NOTICES.md
