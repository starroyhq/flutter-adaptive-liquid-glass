# flutter_adaptive_liquid_glass 0.13.1

## Upgrade

An existing `^0.13.0` constraint includes 0.13.1. For an exact version pin,
update `pubspec.yaml` first. Run `flutter pub upgrade flutter_adaptive_liquid_glass`
and fully rebuild iOS and Android. Dart APIs, the Flutter 3.41.2 / Dart 3.11
minimum and the iOS 16 deployment target are unchanged. The Flutter SDK
remains the only production dependency.

If upgrading from 0.12.x, also check the [confirmation and tab bar changes](release-0.13.0.md).

## Native menus

On iOS 26+, a Save button tapped immediately after choosing a menu item
could read the previous value. UIKit can accept another tap while the menu's
dismissal animation is still running. The plugin now reports the choice when
UIKit runs the action. This applies to the default trigger, `triggerChild`,
navigation menu buttons and `showLiquidGlassMenu`.

Keep updating the model in `onSelected` or from the returned value. A
selection can arrive during the closing animation. Remove timers added to
wait for that animation. Dismissing the menu without a choice still triggers
`onCanceled` or resolves the future with `null`. A completed choice cannot
also produce a cancellation.

## Native date and color pickers

A newly created picker on a static page could stay blank if the first frame
containing its platform view was lost. The plugin requests one more frame
for the same visible control. It does not reopen a palette or repeat an edit.

The [first system palette presentation](native-accessibility-validation.md#first-use-skip-in-the-gate-from-050)
can still fail on hosted iOS simulators. The mandatory rendering test checks
the visible pixels and placement of both controls on two visits before any
palette is requested.

## Build compatibility

The Android plugin now uses Java for the existing capability channel. It
still reads `ActivityManager.isLowRamDevice` for automatic material quality.
The example uses JDK 17, Gradle 9.5.0 and Android Gradle plugin 9.3.1.
Consuming apps do not need to convert their Kotlin files or adopt the
example's Gradle configuration.

The example now accepts Dart 3.11.0 and uses a separate CocoaPods Profile
configuration. The package reduces deprecated framework imports. It still
uses Flutter's SDK Material and Cupertino APIs for themes, localizations and
controls. Current Flutter versions can report informational deprecations.
