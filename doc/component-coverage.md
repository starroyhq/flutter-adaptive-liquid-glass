# Component coverage

This matrix describes the current source API, its rendering paths and the
regression tests that exercise it. It is not a record of device or CI results.
The package covers 22 UI capabilities. Public APIs are package-owned; they are
not a one-to-one copy of UIKit. Icon buttons are counted separately and exposed
through `LiquidGlassButton.icon`, without another widget class.

## Rendering paths

- **Native** means a system control, through a small package-owned UIKit
  bridge, when the resolved mode permits it on iOS 26+.
- **Hybrid** means Flutter owns layout, content, editing or routing while a
  native glass background or control supplies the supported system appearance.
- **Fallback** uses package-owned Flutter controls with a solid fill or a
  bounded backdrop filter when supported. Android's low-memory signal selects
  simplified blur in auto quality. A zero `blurSigma` skips the filter.

Light, dark and system appearance are supported. Optional
`LiquidGlassThemeData.colors` overrides apply where each rendering path exposes
the relevant color role. Native materials retain UIKit's appearance; custom
fallback borders, shadows and selection fills do not replace system glass.
Reduced transparency and high contrast select opaque surfaces. Reduced motion
removes package-managed movement independently of material selection.

The native tab bar is an explicit exception to mode selection: iOS 26+ keeps
the system tab bar, including when the theme requests fallback or opaque
surfaces. Opaque mode or reduced transparency adds a solid backdrop. UIKit
lays out vertical tabs at the full window size. Their glass can expand outside
the reserved inset; only the inset accepts touches. Regular shared capsules
and segments can switch to Flutter for large text. Native navigation trays use
44 points on ordinary iPhones and 48 points in the Duo top bar guide.

## The 22 capabilities

The default example opens the **Component catalog**. Its tabs are **Controls**,
**Pickers**, **Popups** and **Search**. The **Appearance** action changes colors,
appearance and accessibility preferences. Example locations below refer to
[component_catalog.dart](../example/lib/component_catalog.dart) and
[catalog_popups.dart](../example/lib/catalog_popups.dart).

| # | Capability and public API | Native or hybrid path on iOS 26+ | Fallback and key contract | Catalog entry | Regression source |
| --- | --- | --- | --- | --- | --- |
| 1 | Surface / container: `LiquidGlassSurface` | Hybrid: package-owned UIKit glass view behind Flutter content; background ignores input | Bounded blur, protective fill, rim and shadow; quality and renderer changes retain editor and scroll state | Controls → Surface and buttons; Appearance | [surface_material_test.dart](../test/surface_material_test.dart), [material_capabilities_test.dart](../test/material_capabilities_test.dart), [android_material_channel_test.dart](../test/android_material_channel_test.dart), [native_surface_test.dart](../test/native_surface_test.dart), [color_theme_test.dart](../test/color_theme_test.dart) |
| 2 | Button: `LiquidGlassButton` | UIKit glass or prominent glass button with a native activity indicator and press feedback; follows Flutter text direction and scales for large text | Two null callbacks or loading disable activation; optional long press, `detail`, icon colour and size, and pop-up indicator; a native single-line title that does not fit ends with an ellipsis | Controls → Surface and buttons; `GLASS_NEW_CONTROLS` page | [fallback_test.dart](../test/fallback_test.dart), [button_detail_test.dart](../test/button_detail_test.dart), [prominent_button_test.dart](../test/prominent_button_test.dart) |
| 3 | Icon button: `LiquidGlassButton.icon` | UIKit glass or prominent glass button with a semibold symbol or trimmed glyph bitmap; a glyph with `matchTextDirection` is mirrored right to left, and a semantic SF Symbol such as `arrow.backward` takes its right-to-left form | Same button interaction with required `semanticLabel` and fallback `IconData` | Controls → Surface and buttons → Add; `GLASS_NATIVE_CONTROLS_PROBE` and `GLASS_NATIVE_LAYOUT_PROBE` pages | [native_capsule_test.dart](../test/native_capsule_test.dart), [native_sizing_test.dart](../test/native_sizing_test.dart) |
| 4 | Shared action capsule: `LiquidGlassButtonGroup` | One package UIKit glass capsule containing plain buttons, ordered in the Flutter text direction; an action's enabled state updates in place | One shared material, 48-point regular or 44-point bar targets, stable action IDs and per-action enabled state | Controls → Grouped toolbar | [button_group_test.dart](../test/button_group_test.dart) |
| 5 | Navigation bar: `LiquidGlassNavigationBar` | Hybrid: Flutter positions the fixed-scale iOS heading and UIKit trays using system margins or the Duo top bar guide; overflowing menu trays allow horizontal drags | Per-side scrolling, bitmap icons, menus, badges, long presses and optional subtitle; covered trays fit the original bounds | Catalog page header; Search → Native navigation probe → Add actions | [native_navigation_test.dart](../test/native_navigation_test.dart), [navigation_subtitle_test.dart](../test/navigation_subtitle_test.dart), [navigation_actions_test.dart](../test/navigation_actions_test.dart) |
| 6 | Tab bar: `LiquidGlassTabBar` | Child `UITabBarController` with fixed `UITab` order, live badges and selection, `UISearchTab` for `trailingAction` where it fits, and Flutter icons for missing SF Symbols. `showLabels: false` hides horizontal titles and keeps accessibility names. | 2–5 controlled items; optional independent command. Flutter bar sizes to its items, tracks drag selection in both directions and shows a large content preview at accessibility sizes. Compact bars put the fifth item and command under More. | Catalog tabs; Appearance → Show bottom tab labels; native controls probe → Five icon tabs | [native_tab_bar_test.dart](../test/native_tab_bar_test.dart), [bottom_tab_bar_test.dart](../test/bottom_tab_bar_test.dart), [tab_bar_search_test.dart](../test/tab_bar_search_test.dart) |
| 7 | Segmented control: `LiquidGlassSegmentedControl<T>` | Package `UISegmentedControl` bridge, as wide as the control; a choice the parent does not adopt is reverted on the next frame; segments follow the Flutter text direction | Shared moving selection capsule; unique typed values, controlled selection, nullable callback disables | Controls → Segmented control; `GLASS_NATIVE_CONTROLS_PROBE` and `GLASS_NATIVE_RTL_PROBE` pages | [native_segmented_control_test.dart](../test/native_segmented_control_test.dart), [native_sizing_test.dart](../test/native_sizing_test.dart), [fallback_selection_test.dart](../test/fallback_selection_test.dart), [color_theme_test.dart](../test/color_theme_test.dart) |
| 8 | Activity indicator: `LiquidGlassActivityIndicator` | Package `UIActivityIndicatorView` bridge with atomic configuration and retained instances | Package-painted indicator; medium/large size, stopped visibility and semantic label; reduced motion uses a static indicator | Controls → Activity and progress | [status_toolbar_test.dart](../test/status_toolbar_test.dart), [native_status_test.dart](../test/native_status_test.dart) |
| 9 | Progress view: `LiquidGlassProgressView` | Package `UIProgressView` bridge with atomic configuration and retained instances | Determinate Flutter progress from 0 to 1; configurable height, active/track colors and semantic value; no extra glass layer | Controls → Activity and progress | [status_toolbar_test.dart](../test/status_toolbar_test.dart), [native_status_test.dart](../test/native_status_test.dart) |
| 10 | Slider: `LiquidGlassSlider` | System `UISlider` through a per-instance bridge; values come from native tracking, with touch identities preventing duplicate or stale editing cycles | Package-painted slider; controlled value/range, optional divisions, start/change/end callbacks and semantic formatter | Controls → Slider | [value_controls_test.dart](../test/value_controls_test.dart), [value_interaction_test.dart](../test/value_interaction_test.dart), [native_value_control_test.dart](../test/native_value_control_test.dart) |
| 11 | Switch: `LiquidGlassSwitch` | Package `UISwitch` bridge with per-instance channel | Package-painted switch; controlled boolean, nullable callback disables, semantic label | Controls → Switch | [value_controls_test.dart](../test/value_controls_test.dart), [value_interaction_test.dart](../test/value_interaction_test.dart), [native_value_control_test.dart](../test/native_value_control_test.dart) |
| 12 | Stepper: `LiquidGlassStepper` | Package `UIStepper` bridge with per-instance channel | Shared capsule with decrement/increment buttons and hold-to-repeat; controlled value, positive step, range and optional wrapping | Controls → Stepper | [value_controls_test.dart](../test/value_controls_test.dart), [value_interaction_test.dart](../test/value_interaction_test.dart), [native_value_control_test.dart](../test/native_value_control_test.dart) |
| 13 | Date picker: `LiquidGlassDatePicker` | Package `UIDatePicker` bridge; compact, inline or wheels preferences | Compact trigger opens a package sheet; Material inline calendar and/or package-owned wheels; controlled local-calendar selection with bounds, locale and minute interval | Pickers → Date picker | [pickers_test.dart](../test/pickers_test.dart), [fallback_date_wheels_test.dart](../test/fallback_date_wheels_test.dart) |
| 14 | Color picker: `LiquidGlassColorPicker` | Native `UIColorWell` appearance and system palette; explicitly labeled wells share an owned `UIColorPickerViewController` presentation path for touch and accessibility; unlabeled wells retain UIKit defaults | Color well opens a package sheet with RGB/alpha sliders and HEX input; controlled sRGB color; continuous changes, no second commit on close | Pickers → Color picker; accessibility probe | [pickers_test.dart](../test/pickers_test.dart), native `NativeAccessibilityUITests` |
| 15 | Search field: `LiquidGlassSearchField` | Hybrid: Flutter `TextField` in an adaptive glass surface | Same editor, clear/cancel actions, external or internally owned controller/focus; change and submit callbacks | Search → Search field | [search_test.dart](../test/search_test.dart) |
| 16 | Search scaffold: `LiquidGlassSearchScaffold` | Flutter layout, adaptive search field and native tab bar | Caller-owned body, results, selected tab and search-active state; retains body state while results are displayed; hides tabs while keyboard is visible; `searchPlacement: tabBar` starts search from a button after the tabs and docks the field at the bottom with a close button | Search → Open search scaffold | [search_test.dart](../test/search_test.dart), [tab_bar_search_test.dart](../test/tab_bar_search_test.dart) |
| 17 | Toolbar: `LiquidGlassToolbar` | Flutter layout of package-native shared capsules | Explicit groups of `LiquidGlassAction`; separate groups retain spacing and scroll horizontally when constrained | Controls → Grouped toolbar | [status_toolbar_test.dart](../test/status_toolbar_test.dart) |
| 18 | Alert / action sheet: `showLiquidGlassAlert<T>` | Flutter `PopupRoute` with `UIAlertController` for supported text and actions. Custom widgets, icons, explicit scrims or pane placement use a Flutter panel. | Centered panel, independent round-ended actions, measured row or stack, `preferredIndex`, cancel returns `null`. Outside taps dismiss action sheets and all-disabled alerts by default. `barrierDismissible` overrides this. | Popups → Alert / Action sheet | [confirmation_test.dart](../test/confirmation_test.dart), [popup_coverage_test.dart](../test/popup_coverage_test.dart), [presentation_test.dart](../test/presentation_test.dart), [barrier_test.dart](../test/barrier_test.dart) |
| 19 | Menu: `LiquidGlassMenuButton<T>` with `LiquidGlassMenuItem<T>` | The default button and `triggerChild` use a UIKit menu with submenus and press-drag selection in the default gesture mode. A choice is delivered when the action commits; an unselected dismissal reports cancellation. See [menu callbacks](../README.md#menus-and-typed-presentations). | A custom `builder` or explicit single gesture uses the Flutter popover. Both paths share unique item values, nested data, selected/disabled/destructive states and selection/cancellation callbacks. | Popups → First / Second / Third menu | [menu_test.dart](../test/menu_test.dart), [native_capsule_test.dart](../test/native_capsule_test.dart), [MenuDeliveryTests](../example/ios/RunnerTests/RunnerTests.swift) |
| 20 | Sheet: `showLiquidGlassSheet<T>` | Hybrid: Flutter content and route over adaptive native glass | Medium/large detents, drag handle, optional drag/dismiss, safe-area and keyboard constraints; builder receives primary scroll controller scope; opt-in `fitContent` sizes the sheet to its content up to the large detent, the handle pulling it down to dismiss; scrim as for alerts | Popups → Mixed sheet / Nest sheet / Fit sheet | [presentation_test.dart](../test/presentation_test.dart), [barrier_test.dart](../test/barrier_test.dart) |
| 21 | Popover: `showLiquidGlassPopover<T>` | Hybrid: anchored Flutter route and content over adaptive native glass | Follows anchor during layout changes, flips/clamps to available space, dismisses when anchor disappears; typed result and optional barrier dismissal | Popups → Popover / Nest popover | [presentation_test.dart](../test/presentation_test.dart) |
| 22 | Scroll edge effect: `LiquidGlassScrollEdgeEffect` | Flutter-drawn in every mode: iOS 26 applies its scroll edge effect to `UIScrollView` only, never to Flutter scrollables | `soft` fades into the page colour, `hard` uses an opaque band with a hairline; per-edge extent; shows only while content is beneath the edge; reduced transparency and high contrast use `hard`; pointers pass through | `GLASS_NEW_CONTROLS` page | [scroll_edge_test.dart](../test/scroll_edge_test.dart) |

## Compositions

`LiquidGlassAdaptiveTabScaffold` composes a controlled tab bar and an optional
navigation bar. On iPhone Duo the same system `UITabBarController` presentation
handles both axes, with `UINavigationController` providing separate leading
and trailing icon groups. Holding a vertical destination expands the group
and reveals its labels, even with horizontal labels disabled. The body
consumes the side inset once. In regular-width iPad windows the scaffold
places the system tabs and eligible icons at the top, above any explicit
heading. Compact iPad windows use the bottom bar and leave space for window
controls. See
[the Duo fixture](../example/lib/duo_example.dart),
[native tab tests](../test/native_tab_bar_test.dart),
[pane tests](../test/duo_layout_test.dart) and
[system-input tests](../example/ios/RunnerUITests/NativeDuoUITests.swift).

Put search in `items` for a destination and in `trailingAction` for a
command. `LiquidGlassSearchScaffold.showTabLabels` controls horizontal
captions. With five destinations and a command, UIKit can display six
controls in a regular-width, regular-height window or on a regular-height
vertical bar. Other layouts use four destinations and a titled More tab.
The two overflow choices live on a Flutter route; the bar stays native on
iOS 26+. The application owns the order.

`LiquidGlassActionBar` lays out its last action as a prominent
`LiquidGlassButton` (capability 2) and the earlier ones as one
`LiquidGlassButtonGroup` (capability 4), stacking them at the trailing edge when
they do not fit on one line. It adds no rendering path of its own, so it is not
counted among the 22 capabilities. Its regression source is
[action_bar_test.dart](../test/action_bar_test.dart); the sheet entry in the
catalog (Popups → Fit sheet) uses it.

## Value and editing contracts

Value controls are controlled widgets. Update the supplied value from the
callback to accept an edit. Native value and picker bridges apply complete
configuration updates, reject stale instance events and reapply the supplied
value after an unaccepted edit. Programmatic updates do not invoke business
callbacks. A null change callback disables the control.

Slider values use the declared range and, when supplied, equally spaced
`divisions`. Stepper increments that pass a bound clamp to that bound, or wrap
to the opposite bound when `wraps` is true. Fallback repetition stops on
release, cancellation, disabling, backgrounding, covered routes and disposal.

Date selection displays the device's local calendar values. Outputs retain the
input value's UTC/local representation; an explicit named time-zone API is not
provided. Date-only changes preserve the existing local time, while time-only
changes preserve the local date. Time modes use the minute grid and clear
seconds. Date-mode bounds compare calendar dates; time-mode bounds compare
instants and snap inward to selectable minutes. Invalid intervals and empty
ranges fail explicitly. Supported minute intervals are
`1, 2, 3, 4, 5, 6, 10, 12, 15, 20, 30`. Calendar-day reconstruction follows
Dart/platform local-time rules across daylight-saving transitions; this is not
an arbitrary time-zone scheduling API.

Color values are converted to sRGB. `supportsAlpha: false` exposes opaque
colors and removes alpha editing. The fallback accepts `RRGGBB` or `RRGGBBAA`
HEX values. Changes are delivered during editing; closing the picker does not
mean cancel/revert. Applications needing a transactional choice should maintain
a draft color and apply their own confirmation action.

Search preserves Flutter's complete `TextEditingValue`, including selection
and IME composing state. It has no implicit debounce, data source or network
request. The application decides when and how to search. `SearchScaffold` does
not create a Navigator or take ownership of the application's router; pass its
body from the existing application layout or router.

## Presentation and lifecycle foundation

Lifecycle and appearance are shared infrastructure, not additional entries in
the 22 UI capabilities:

- Install `LiquidGlassAppearance` with the application's selected `ThemeMode`
  so native controls follow manual light/dark appearance as well as system mode.
- Install a distinct `LiquidGlassNavigatorObserver` on each Navigator that
  presents glass popups. Dispose it when the owning Navigator is discarded.
  Popup helpers default to the root Navigator; `useRootNavigator` can select
  the nearer Navigator instead.
- Native backgrounds and controls on covered routes leave painting, input and
  accessibility composition while retaining their Flutter state. Coverage
  remains until the outgoing transition completes, including nested popup
  routes; route replacement, removal and observer disposal balance ownership.
- UIKit owns the content, dimming and transitions of a system confirmation.
  If presentation is refused, Flutter restores the barrier and isolates
  underlying platform views. Sheets, popovers, custom confirmations and
  Flutter menus keep their content in Flutter. Native menu triggers use
  `UIMenu` on supported iOS versions. The package's own
  native-backed popup routes can keep the page's glass under their barrier;
  see the [overlay rules](../README.md#native-rendering-and-overlays).

The infrastructure regression sources are
[appearance_test.dart](../test/appearance_test.dart),
[native_visibility_test.dart](../test/native_visibility_test.dart) and
[navigator_observer_test.dart](../test/navigator_observer_test.dart).
The catalog's cross-component checks live in
[component_catalog_test.dart](../example/test/component_catalog_test.dart).
The runnable mixed-popup integration scenario is
[components_test.dart](../example/integration_test/components_test.dart).
Automated widget checks do not establish native compositing correctness,
physical-device performance or complete screen-reader/IME behavior.

## Design references and scope

Apple's [Materials guidance](https://developer.apple.com/design/human-interface-guidelines/materials)
distinguishes the floating control/navigation layer from reading content. This
package uses bounded glass surfaces and avoids adding a glass layer behind
every status indicator or content region.

Apple's [Tab bars guidance](https://developer.apple.com/design/human-interface-guidelines/tab-bars)
recommends names. The [Duo bar behavior guide](https://developer.apple.com/documentation/technologyoverviews/adjusting-bar-behavior-on-iphone-duo)
describes the two axes. The [iOS 26 action sheet demonstration](https://developer.apple.com/videos/play/wwdc2025/284/?time=886)
shows how the presence of a UIKit source view affects placement and cancel.
`anchorPoint` selects a Flutter pane only. See the
[presentation contract](../README.md#alerts-and-action-sheets).

Apple's [Pickers guidance](https://developer.apple.com/design/human-interface-guidelines/pickers)
informs the date/time modes and choice of compact, inline and wheel
presentations. The package exposes a deliberately bounded cross-platform API;
it does not cover every UIKit picker type or every platform presentation style.

Apple's [Search fields guidance](https://developer.apple.com/design/human-interface-guidelines/search-fields)
informs search, clear and placeholder affordances. Placement, suggestions,
filtering, result ranking and application navigation remain application
decisions. Search tokens, a native search-tab morph and automatic scroll-edge
effects are not part of the current API.

## Package-owned interaction follow-up

The fallback slider, switch, stepper buttons, date wheels and activity indicator
no longer instantiate Cupertino controls. SDK localization resources remain in
use for date labels and order. Feedback flags apply to package-generated events;
native controls and the Material calendar retain their system behavior.

Interaction regressions live in [feedback_test.dart](../test/feedback_test.dart),
[long_press_test.dart](../test/long_press_test.dart),
[native_capsule_test.dart](../test/native_capsule_test.dart),
[value_interaction_test.dart](../test/value_interaction_test.dart) and
[fallback_date_wheels_test.dart](../test/fallback_date_wheels_test.dart).

See [interaction validation](interaction-validation.md) for the current checks,
including long press, repeating controls, date boundaries and device limitations.
