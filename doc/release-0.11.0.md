# 0.11.0 release notes

## Summary

- `LiquidGlassButton.expand` stretches a button horizontally across bounded
  constraints while keeping its icon and label centered, suitable for primary
  calls to action at the foot of cards and sheets.
- `LiquidGlassButtonSize` (`regular` and `small`) adds compact 34-point glass
  capsules (`UIButton.Configuration.ButtonSize.medium` on iOS 26+) that retain
  a 44-point touch target and scale with Dynamic Type.

## Upgrading from 0.10.0

Change the dependency constraint to `^0.11.0`, run `flutter pub get`, and
perform a full native rebuild on iOS so the updated Swift plugin builds.
Existing `LiquidGlassButton` calls keep `LiquidGlassButtonSize.regular` and
`expand: false` by default.
