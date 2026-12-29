# flutter_adaptive_liquid_glass 0.11.1

`LiquidGlassNavigationBar` lays out its leading actions, centered title and
optional subtitle, and trailing actions inside the system side margins (`20`
points on wider iPhones, `16` points on narrower ones) around `44`-point
native Liquid Glass bar buttons and shared capsules
(`LiquidGlassButtonSize.bar` and `LiquidGlassButtonGroup.size`), removing the
hosted `UINavigationBar` bridge that pinned leading buttons against the display
edge on iOS 26 / 27.2 during and after Flutter page transitions. Per-item
`LiquidGlassNavigationMenu`s, `iconPng` bitmaps, in-bounds badges, long-press
actions, and large text sizes stay on the native capsule path.

## Upgrading from 0.11.0

Run `flutter pub upgrade flutter_adaptive_liquid_glass` and perform a full
native rebuild on iOS. A `^0.11.0` dependency constraint already admits `0.11.1`.
