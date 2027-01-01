# flutter_adaptive_liquid_glass 0.13.0

## Upgrade from 0.12.x

```yaml
dependencies:
  flutter_adaptive_liquid_glass: ^0.13.0
```

Run `flutter pub get` and fully rebuild the iOS app to install the new Swift
code. A `^0.12.0` constraint excludes 0.13.0. The minimum versions remain
Flutter 3.41.2, Dart 3.11 and iOS 16. Native glass requires iOS 26+ and
Xcode 26+. The Flutter SDK remains the only runtime dependency.

## Check how users dismiss confirmations

**An ordinary `showLiquidGlassAlert` with an enabled action now stays open
when the user taps outside it.** If your app relied on outside dismissal,
add `barrierDismissible: true` to that call:

```dart
final confirmed = await showLiquidGlassAlert<bool>(
  context: context,
  title: const Text('Save changes?'),
  barrierDismissible: true,
  actions: const [
    LiquidGlassAlertAction(label: 'Cancel', value: false, cancel: true),
    LiquidGlassAlertAction(label: 'Save', value: true),
  ],
);
```

Cancel and outside dismissal return `null`. Action sheets and alerts with
all actions disabled still allow outside dismissal by default. Explicit
`false` also disables the Flutter Escape shortcut. UIKit handles keyboard
input in system presentations.

On iOS 26+, supported plain-text confirmations on the root navigator use
`UIAlertController`. Custom content, action icons, explicit scrims and
nested navigators use a Flutter panel, as do older iOS versions and Android.
`preferredIndex` refers to an enabled, ordinary action in the original list.

`LiquidGlassAlertStyle.actionSheet` now presents a centered list of choices.
Use `showLiquidGlassSheet` for bottom content or `showLiquidGlassPopover`
for content attached to a widget. `anchorPoint` selects a pane on a folded
display.

## Tabs, search and window sizes

- Horizontal tabs keep their titles by default. Use `showLabels: false` on
  `LiquidGlassTabBar` or `showTabLabels: false` on `LiquidGlassSearchScaffold`
  to show icons only. Keep each localized `label` for accessibility. The
  iPhone Duo system side bar reveals the names when held.
- For a searchable page, put Search in `items`. Use `trailingAction` for a
  separate command that preserves the selected index. Five destinations
  plus a command can produce a **More** entry on compact bars. Keep a
  `Navigator` above the bar so More can open its list.
- `LiquidGlassAdaptiveTabScaffold` moves the tabs to the top in regular-width
  iPadOS 26+ windows and back to the bottom in compact windows. An explicit
  `Scaffold.bottomNavigationBar` stays at the bottom.
- Older iOS and Android support drag selection and large content previews at
  accessibility text sizes. Quick taps report the selection on release while
  the press animation finishes.

## Integration checks

Try **Appearance → Show bottom tab labels** and **Popups → Alert / Action
sheet** in the example. Check outside taps, cancellation and reopening.

Search and pickers still require the framework's Material localizations.
Apps using standalone `material_ui` should review the
[compatibility setup](../README.md#apps-that-use-material_ui).

**Known limitation:** On iOS 26+, the native `LiquidGlassMenuButton` can
deliver `onSelected` after the menu disappears. Saving immediately can read
the old value. For operations that depend on the selection, use the value
passed to `onSelected`. Avoid a fixed delay.
