import CoreGraphics
import XCTest

final class NativeAccessibilityUITests: XCTestCase {
  private let app = XCUIApplication()
  private var paletteHasAppeared = false

  override func setUpWithError() throws {
    continueAfterFailure = false
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: 30),
                  "Native test fixture did not reach the foreground")
    let probe = app.buttons["Open accessibility probe"]
    XCTAssertTrue(waitForStableFrame(probe), "Native test fixture did not load the catalog")
    let renderer = app.staticTexts["Accessibility renderer: native"]
    probe.tap()
    if renderer.waitForExistence(timeout: 30) { return }
    // A delayed or missed first tap can leave the app on the catalog. Retry
    // navigation only while that source page is still visible.
    if app.staticTexts["Surface and buttons"].exists && waitForStableFrame(probe) {
      probe.tap()
    }
    XCTAssertTrue(renderer.waitForExistence(timeout: 30), "Native test fixture did not open the accessibility probe")
  }

  func testNativeLabelsUpdateWithoutExtraCallbacks() throws {
    let theme = app.buttons["theme"]
    XCTAssertTrue(theme.waitForExistence(timeout: 10))
    XCTAssertEqual(theme.label, "Toggle theme")
    XCTAssertEqual(app.buttons["back"].label, "Back to catalog")
    XCTAssertTrue(app.buttons["Sample color"].exists)
    let initialColorName = app.buttons["Sample color"].value as? String ?? ""
    XCTAssertFalse(initialColorName.isEmpty)

    theme.tap()
    expectText("Navigation calls: 1")
    expectText("Appearance: dark")
    XCTAssertEqual(theme.label, "Toggle theme")
    XCTAssertTrue(app.buttons["Sample color"].exists)

    app.buttons["Rename controls"].tap()
    XCTAssertEqual(theme.label, "Switch appearance")
    XCTAssertFalse(app.buttons["Sample color"].exists)
    XCTAssertTrue(app.buttons["Accent color"].exists)
    theme.tap()
    expectText("Navigation calls: 2")
    expectText("Appearance: light")

    app.buttons["Set red programmatically"].tap()
    expectText("Color calls: 0")
    expectText("Color value: ffff0000")
    let redColorName = app.buttons["Accent color"].value as? String ?? ""
    XCTAssertFalse(redColorName.isEmpty)
    XCTAssertNotEqual(redColorName, initialColorName)
    app.buttons["Disable color"].tap()
    XCTAssertFalse(app.buttons["Accent color"].isEnabled)
    app.buttons["Activate color accessibility"].tap()
    expectText("Accessibility activation: false")
    XCTAssertFalse(app.otherElements["UIColorPicker"].exists)
    expectText("Color calls: 0")
    app.buttons["Enable color"].tap()
    XCTAssertTrue(app.buttons["Accent color"].isEnabled)
    attachHierarchy("Labels after native configuration updates")
  }

  func testColorWellKeepsSystemPickerAndAccessibilityActivation() throws {
    let well = app.buttons["Sample color"]
    XCTAssertTrue(well.waitForExistence(timeout: 10))
    well.tap()
    // The system palette must appear after a real touch, not a direct callback.
    let palette = try waitForPalette(title: "Sample palette")
    attachHierarchy("Native color palette after physical touch")
    // System service labels follow the device language, independently of the
    // app's launch locale. Target the grid's accessible black swatch.
    let blackSwatch = app.otherElements.matching(
      NSPredicate(format: "label MATCHES[c] %@", "(black|黑色) 0")
    ).firstMatch
    XCTAssertTrue(blackSwatch.waitForExistence(timeout: 10))
    blackSwatch.tap()
    closePalette(palette)
    expectText("Color calls: 1")
    expectText("Color value: ff000000")
    app.buttons["Activate color accessibility"].tap()
    _ = try waitForPalette(title: "Sample palette")
    attachHierarchy("Native color palette after accessibility activation")
    let whiteSwatch = app.otherElements.matching(
      NSPredicate(format: "label MATCHES[c] %@", "(white|白色) 100")
    ).firstMatch
    XCTAssertTrue(whiteSwatch.waitForExistence(timeout: 10))
    whiteSwatch.tap()
    closePalette(palette)
    expectText("Accessibility activation: true")
    expectText("Color calls: 2")
    expectText("Color value: ffffffff")
    app.buttons["Activate color accessibility"].tap()
    _ = try waitForPalette(title: "Sample palette")
    closePalette(palette)
    expectText("Color calls: 2")
  }

  // Keep rendering in the mandatory controls suite, independent of whether
  // the system color service can present its first palette.
  func testCatalogPickersRenderAfterNativeTabRecreation() throws {
    returnToCatalog()
    let pickers = app.buttons["Pickers"]
    let controls = app.buttons["Controls"]
    let date = app.datePickers.firstMatch
    let well = app.buttons["Preview color"]
    for visit in 1...2 {
      tapSelection(pickers, from: app.staticTexts["Surface and buttons"], to: "Date picker")
      guard let dateFrame = stableFrame(date), let wellFrame = stableFrame(well) else {
        attachHierarchy("Missing picker on visit \(visit)")
        return XCTFail("Expected stable, nonempty date and color picker frames")
      }
      let frames = ["color": wellFrame, "date": dateFrame]
      attachFrames("Picker frames on visit \(visit)", frames)
      XCTAssertTrue(date.isEnabled)
      XCTAssertTrue(well.isEnabled)
      let screenshot = app.screenshot()
      let attachment = XCTAttachment(screenshot: screenshot)
      attachment.name = "Rendered pickers on visit \(visit)"
      attachment.lifetime = .keepAlways
      add(attachment)
      let image = try XCTUnwrap(screenshot.image.cgImage)
      let viewport = app.frame
      let barTop = pickers.frame.minY
      for (name, frame) in frames {
        XCTAssertTrue(viewport.contains(frame) && frame.maxY <= barTop, name)
        XCTAssertGreaterThanOrEqual(frame.width, 44, name)
        XCTAssertGreaterThanOrEqual(frame.height, 44, name)
        let pixels = try luminance(in: image, frame: frame.insetBy(dx: 2, dy: 2),
                                   name: name, viewport: viewport).values
        // A blank platform view leaves only the catalog's flat background.
        let range = (pixels.max() ?? 0) - (pixels.min() ?? 0)
        XCTAssertGreaterThan(range, 40, "The \(name) picker must draw visible content")
      }
      if visit == 1 {
        tapSelection(controls, from: well, to: "Surface and buttons")
        XCTAssertTrue(date.waitForNonExistence(timeout: 10))
        XCTAssertTrue(well.waitForNonExistence(timeout: 10))
      }
    }
  }

  func testCatalogColorPickerReopensAfterNativeTabRecreation() throws {
    returnToCatalog()
    let pickersTab = app.buttons["Pickers"]
    let controlsPage = app.staticTexts["Surface and buttons"]
    tapSelection(pickersTab, from: controlsPage, to: "Date picker")
    try openCatalogColorPicker()
    closePalette(app.otherElements["UIColorPicker"])
    let controlsTab = app.buttons["Controls"]
    tapSelection(controlsTab, from: app.buttons["Preview color"], to: "Surface and buttons")
    tapSelection(pickersTab, from: controlsPage, to: "Date picker")
    try openCatalogColorPicker()
    closePalette(app.otherElements["UIColorPicker"])
  }

  func testDuplicateActivationAndBackgroundCancelOnlyOwnedPalette() throws {
    app.buttons["Activate color accessibility twice"].tap()
    let palette = try waitForPalette(title: "Sample palette")
    XCTAssertEqual(app.otherElements.matching(identifier: "UIColorPicker").count, 1)
    closePalette(palette)
    expectText("Accessibility activation: true,false")
    expectText("Color calls: 0")

    app.buttons["Sample color"].tap()
    _ = try waitForPalette(title: "Sample palette")
    backgroundAndReturn()
    XCTAssertTrue(palette.waitForNonExistence(timeout: 10))
    expectText("Color calls: 0")
    app.buttons["Sample color"].tap()
    _ = try waitForPalette(title: "Sample palette")
    closePalette(palette)
    expectText("Color calls: 0")
  }

  func testClearingLabelDuringPresentationRestoresSystemActivation() throws {
    app.buttons["Open then clear color label"].tap()
    expectText("Color label: system")
    let defaultWell = app.buttons.matching(
      NSPredicate(format: "label IN %@", ["Color", "颜色", "顏色"])
    ).firstMatch
    XCTAssertTrue(defaultWell.waitForExistence(timeout: 15))
    XCTAssertTrue(app.otherElements["UIColorPicker"].waitForNonExistence(timeout: 10))
    expectText("Color calls: 0")
    defaultWell.tap()
    let palette = try waitForPalette(title: "Sample palette")
    closePalette(palette)
    expectText("Color calls: 0")
    app.buttons["Restore custom color label"].tap()
    XCTAssertTrue(app.buttons["Sample color"].waitForExistence(timeout: 10))
    app.buttons["Sample color"].tap()
    let restoredPalette = try waitForPalette(title: "Sample palette")
    closePalette(restoredPalette)
    expectText("Color calls: 0")
  }

  func testRemovingSourceDuringPresentationCancelsOwnedPalette() throws {
    app.buttons["Open then remove color well"].tap()
    expectText("Accessibility activation: true")
    expectText("Color source: removed")
    XCTAssertFalse(app.buttons["Sample color"].exists)
    XCTAssertTrue(app.otherElements["UIColorPicker"].waitForNonExistence(timeout: 10))
    expectText("Color calls: 0")
    app.buttons["Restore color well"].tap()
    expectText("Color source: mounted")
    app.buttons["Sample color"].tap()
    let palette = try waitForPalette(title: "Sample palette 1")
    XCTAssertEqual(app.otherElements.matching(identifier: "UIColorPicker").count, 1)
    closePalette(palette)
    expectText("Color calls: 0")
  }

  func testProgrammaticDismissalReleasesOnlyTheDepartingPalette() throws {
    let enable = app.buttons["Enable native lifecycle controls"]
    for _ in 0..<4 {
      if enable.exists && enable.isHittable { break }
      app.swipeUp()
    }
    XCTAssertTrue(enable.exists && enable.isHittable)
    enable.tap()
    expectText("Native lifecycle controls ready")
    let well = app.buttons["Sample color"]
    for _ in 0..<4 {
      if well.exists && well.isHittable { break }
      app.swipeDown()
    }
    XCTAssertTrue(well.exists && well.isHittable)
    well.tap()
    let palette = try waitForPalette(title: "Sample palette")

    // A full-screen child removes the palette from view without dismissing it.
    // Return to the same controller and verify its real delegate still works.
    app.buttons["Cover palette"].tap()
    expectText("Nested native cover")
    expectText("Native palette covered")
    app.buttons["Return to palette"].tap()
    expectText("Original native palette restored")
    _ = try waitForPalette(title: "Sample palette")
    let blackSwatch = app.otherElements.matching(
      NSPredicate(format: "label MATCHES[c] %@", "(black|黑色) 0")
    ).firstMatch
    XCTAssertTrue(blackSwatch.waitForExistence(timeout: 10))
    blackSwatch.tap()
    closePalette(palette)
    expectText("Color calls: 1")
    expectText("Color value: ff000000")

    well.tap()
    _ = try waitForPalette(title: "Sample palette")
    app.buttons["Dismiss palette"].tap()
    expectText("Native palette programmatically dismissed")
    XCTAssertTrue(palette.waitForNonExistence(timeout: 10))
    // This is a new physical activation, without remounting the source well.
    well.tap()
    _ = try waitForPalette(title: "Sample palette")
    app.buttons["Cover palette"].tap()
    expectText("Nested native cover")
    expectText("Native palette covered")
    app.buttons["Close lifecycle controls"].tap()
    XCTAssertTrue(app.buttons["Dismiss palette"].waitForNonExistence(timeout: 10))
    XCTAssertTrue(app.staticTexts["Nested native cover"].waitForNonExistence(timeout: 10))
    _ = try waitForPalette(title: "Sample palette")
    let whiteSwatch = app.otherElements.matching(
      NSPredicate(format: "label MATCHES[c] %@", "(white|白色) 100")
    ).firstMatch
    XCTAssertTrue(whiteSwatch.waitForExistence(timeout: 10))
    whiteSwatch.tap()
    closePalette(palette)
    expectText("Color calls: 2")
    expectText("Color value: ffffffff")
  }

  func testBackgroundCancelsPaletteWhileItsFullScreenChildIsPresented() throws {
    let enable = app.buttons["Enable native lifecycle controls"]
    for _ in 0..<4 {
      if enable.exists && enable.isHittable { break }
      app.swipeUp()
    }
    XCTAssertTrue(enable.exists && enable.isHittable)
    enable.tap()
    expectText("Native lifecycle controls ready")
    let well = app.buttons["Sample color"]
    for _ in 0..<4 {
      if well.exists && well.isHittable { break }
      app.swipeDown()
    }
    XCTAssertTrue(well.exists && well.isHittable)
    well.tap()
    let palette = try waitForPalette(title: "Sample palette")
    app.buttons["Cover palette"].tap()
    expectText("Nested native cover")
    expectText("Native palette covered")

    // Keep the child presented when cancellation starts. Dismissing only that
    // child must not be mistaken for completion of the owned palette's exit.
    backgroundAndReturn()
    XCTAssertTrue(app.staticTexts["Nested native cover"].waitForNonExistence(timeout: 10))
    XCTAssertTrue(palette.waitForNonExistence(timeout: 10))
    expectText("Color calls: 0")
    XCTAssertTrue(well.exists && well.isHittable)

    // The original source remains mounted. A new physical activation must own
    // a fresh palette with its delegate intact, without replaying old events.
    well.tap()
    _ = try waitForPalette(title: "Sample palette")
    XCTAssertEqual(app.otherElements.matching(identifier: "UIColorPicker").count, 1)
    let blackSwatch = app.otherElements.matching(
      NSPredicate(format: "label MATCHES[c] %@", "(black|黑色) 0")
    ).firstMatch
    XCTAssertTrue(blackSwatch.waitForExistence(timeout: 10))
    blackSwatch.tap()
    closePalette(palette)
    expectText("Color calls: 1")
    expectText("Color value: ff000000")
  }

  func testExternalDismissalReleasesPaletteWhileFullScreenChildIsPresented() throws {
    let enable = app.buttons["Enable native lifecycle controls"]
    for _ in 0..<4 {
      if enable.exists && enable.isHittable { break }
      app.swipeUp()
    }
    XCTAssertTrue(enable.exists && enable.isHittable)
    enable.tap()
    expectText("Native lifecycle controls ready")
    let well = app.buttons["Sample color"]
    for _ in 0..<4 {
      if well.exists && well.isHittable { break }
      app.swipeDown()
    }
    XCTAssertTrue(well.exists && well.isHittable)
    well.tap()
    let palette = try waitForPalette(title: "Sample palette")
    app.buttons["Cover palette"].tap()
    expectText("Nested native cover")
    expectText("Native palette covered")

    // This fixture calls the original palette's verified presenter directly.
    // The source stays mounted and active; there is no package cancellation.
    app.buttons["Dismiss covered stack"].tap()
    expectText("Covered native stack externally dismissed")
    XCTAssertTrue(app.staticTexts["Nested native cover"].waitForNonExistence(timeout: 10))
    XCTAssertTrue(palette.waitForNonExistence(timeout: 10))
    expectText("Color calls: 0")
    XCTAssertTrue(well.exists && well.isHittable)

    well.tap()
    _ = try waitForPalette(title: "Sample palette")
    XCTAssertEqual(app.otherElements.matching(identifier: "UIColorPicker").count, 1)
    let blackSwatch = app.otherElements.matching(
      NSPredicate(format: "label MATCHES[c] %@", "(black|黑色) 0")
    ).firstMatch
    XCTAssertTrue(blackSwatch.waitForExistence(timeout: 10))
    blackSwatch.tap()
    closePalette(palette)
    expectText("Color calls: 1")
    expectText("Color value: ff000000")
  }

  func testNativeControlsReachFlutterCallbacks() throws {
    let openProbe = openCatalogSearchEntry("Open native controls probe")
    let searchTab = app.buttons["Search"]
    expectText("Tab: 2")

    // The system tab bar: a tab, then its separate search-style button.
    let alpha = app.buttons["Alpha"]
    XCTAssertTrue(alpha.waitForExistence(timeout: 10))
    alpha.tap()
    expectText("Tab: 0")
    app.buttons["Find"].tap()
    expectText("Find presses: 1")
    expectText("Tab: 0")

    // The system segmented control.
    tapSelection(app.buttons["Two"], from: app.staticTexts["Segment: 0"], to: "Segment: 1")

    // Standalone icon buttons carry their id and semantic label natively.
    let add = app.buttons["probe-add"]
    XCTAssertTrue(add.waitForExistence(timeout: 10))
    XCTAssertEqual(add.label, "Add item")
    add.tap()
    expectText("Icon presses: 1")
    app.buttons["probe-close"].tap()
    expectText("Icon presses: 2")
    XCTAssertFalse(app.buttons["probe-disabled"].isEnabled)
    attachHierarchy("Native controls probe after its callbacks")

    // The covered catalog tab bar takes taps again once the probe has left.
    app.buttons["Back"].tap()
    XCTAssertTrue(add.waitForNonExistence(timeout: 10), "The native controls probe must leave")
    XCTAssertTrue(openProbe.waitForExistence(timeout: 10), "The catalog Search page must return")
    // A route transition can return an empty accessibility snapshot. Check
    // the restored page before asking XCTest for the tab's activation point.
    XCTAssertTrue(searchTab.wait(for: \.isHittable, toEqual: true, timeout: 10),
                  "The restored Search tab must take taps")
    app.buttons["Controls"].tap()
    expectText("Surface and buttons")
    XCTAssertTrue(openProbe.waitForNonExistence(timeout: 10))
    revealCatalogSearchEntry("Open native controls probe")
  }

  func testIconOnlyTabsKeepTheirNamesAndSelectOnRelease() throws {
    openCatalogSearchEntry("Open native controls probe")
    expectText("Tab: 2")
    let toggle = app.buttons["Five icon tabs"]
    var reachedToggle = false
    for _ in 0..<3 {
      if toggle.exists && toggle.isHittable {
        reachedToggle = true
        break
      }
      app.swipeUp()
    }
    XCTAssertTrue(reachedToggle || waitUntilHittable(toggle))
    toggle.tap()
    let names = ["Home", "Search", "Explore", "Notifications", "Messages"]
    var previous: CGFloat = 0
    for name in names {
      let tab = app.buttons[name]
      XCTAssertTrue(waitUntilHittable(tab))
      let frame = tab.frame
      XCTAssertGreaterThan(frame.midX, previous)
      XCTAssertGreaterThanOrEqual(frame.width, 44)
      previous = frame.midX
    }
    XCTAssertFalse(app.buttons["Find"].exists)
    expectText("Tab selections: 0")
    attachScreen("Five icon tabs")
    for (count, index) in [3, 2, 3, 2, 1].enumerated() {
      app.buttons[names[index]].press(forDuration: 0.85)
      expectText("Tab: \(index)")
      expectText("Tab selections: \(count + 1)")
    }
    app.buttons["Restore labeled tabs"].tap()
    XCTAssertTrue(waitUntilHittable(app.buttons["Find"]))
    app.buttons["Find"].tap()
    expectText("Find presses: 1")
    expectText("Tab: 1")
    expectText("Tab selections: 5")
  }

  func testUnanchoredActionSheetReturnsCancelAndDestructiveResults() throws {
    returnToCatalog()
    let popups = app.buttons["Popups"]
    XCTAssertTrue(waitForStableFrame(popups))
    popups.tap()
    let trigger = button(labelled: "Action sheet")
    let remove = app.buttons["Delete preview"]
    let cancel = app.buttons["Cancel"]
    let outside = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.23))
    // The source-less sheet is centered and shows its own cancel action.
    // The second presentation also verifies that outside dismissal released
    // the native request and the first Flutter route.
    for choice in ["outside", "delete", "cancel"] {
      XCTAssertTrue(waitForStableFrame(trigger))
      trigger.tap()
      XCTAssertTrue(waitUntilHittable(remove))
      XCTAssertTrue(waitUntilHittable(cancel))
      XCTAssertTrue(app.sheets.firstMatch.exists, "Expected a system action sheet")
      XCTAssertLessThan(abs(remove.frame.midY - app.frame.midY), app.frame.height / 5)
      if choice == "outside" {
        attachScreen("Unanchored action sheet")
        outside.tap()
      } else {
        (choice == "delete" ? remove : cancel).tap()
      }
      XCTAssertTrue(remove.waitForNonExistence(timeout: 10))
      expectText(choice == "delete" ? "delete" : "Cancelled")
    }
  }

  func testCapsuleButtonsUpdateInPlace() throws {
    openCatalogSearchEntry("Open native controls probe")
    expectText("Tab: 2")
    // A standalone icon, a prominent standalone icon and a prominent text
    // button, whose enabled state the probe's toggles change.
    let delete = app.buttons["probe-disabled"]
    let up = app.buttons["probe-up"]
    let send = app.buttons["probe-send"]
    XCTAssertTrue(send.waitForExistence(timeout: 10))
    XCTAssertFalse(delete.isEnabled)
    XCTAssertTrue(up.isEnabled)
    XCTAssertTrue(send.isEnabled)
    let buttons = ["probe-disabled": delete, "probe-up": up, "probe-send": send]
    attachFrames("r2-update-frames", buttons)
    attachScreen("r2-update-0-initial")

    app.buttons["Toggle Delete"].tap()
    app.buttons["Toggle Move up"].tap()
    expectText("Delete enabled: true")
    expectText("Move up enabled: false")
    // The same native buttons, updated rather than replaced.
    XCTAssertTrue(delete.exists && up.exists && send.exists)
    XCTAssertTrue(waitUntil(delete, "enabled == true"))
    XCTAssertTrue(waitUntil(up, "enabled == false"))
    XCTAssertTrue(waitUntil(send, "enabled == false"))
    Thread.sleep(forTimeInterval: 1.5)
    attachScreen("r2-update-1-toggled")

    delete.tap()
    expectText("Icon presses: 1")
    tapCenter(of: up)
    XCTAssertFalse(app.staticTexts["Icon presses: 2"].waitForExistence(timeout: 2))
    tapCenter(of: send)
    XCTAssertFalse(app.staticTexts["Send presses: 1"].waitForExistence(timeout: 2))

    app.buttons["Toggle Delete"].tap()
    app.buttons["Toggle Move up"].tap()
    expectText("Delete enabled: false")
    expectText("Move up enabled: true")
    XCTAssertTrue(waitUntil(delete, "enabled == false"))
    XCTAssertTrue(waitUntil(up, "enabled == true"))
    XCTAssertTrue(waitUntil(send, "enabled == true"))
    Thread.sleep(forTimeInterval: 1.5)
    attachScreen("r2-update-2-restored")

    up.tap()
    expectText("Icon presses: 2")
    send.tap()
    expectText("Send presses: 1")
    tapCenter(of: delete)
    XCTAssertFalse(app.staticTexts["Icon presses: 3"].waitForExistence(timeout: 2))
  }

  func testSegmentedControlRestoresRefusedChoice() throws {
    openCatalogSearchEntry("Open native controls probe")
    expectText("Tab: 2")
    let publicSegment = app.buttons["Public"]
    let locked = app.buttons["Locked"]
    XCTAssertTrue(publicSegment.waitForExistence(timeout: 10))
    XCTAssertTrue(publicSegment.isSelected)
    // The probe refuses Locked without rebuilding the control.
    locked.tap()
    expectText("Locked attempts: 1")
    XCTAssertTrue(waitUntil(publicSegment, "selected == true", timeout: 30))
    XCTAssertTrue(waitUntil(locked, "selected == false", timeout: 30))
    expectText("Access: public")
    attachScreen("r2-segment-refused")
  }

  func testOfficialGlassButtonOpensUIKitMenu() throws {
    openCatalogSearchEntry("Open glass button probe")
    let regular = app.buttons["glass-probe-regular"]
    let prominent = app.buttons["glass-probe-prominent"]
    let large = app.buttons["glass-probe-large"]
    let loading = app.buttons["glass-probe-loading"]
    expectTappable(["regular": regular, "prominent": prominent, "large text": large])
    XCTAssertTrue(loading.waitForExistence(timeout: 10))
    XCTAssertGreaterThan(large.frame.height, regular.frame.height)
    tapCenter(of: loading)
    expectText("Button presses: 0")
    regular.press(forDuration: 0.35)
    expectText("Button presses: 1")
    prominent.tap()
    expectText("Button presses: 2")
    large.tap()
    expectText("Button presses: 3")
    app.buttons["glass-probe-group-cut"].tap()
    expectText("Group choice: cut")
    attachScreen("official-glass-buttons")

    app.buttons["Attach UIKit menus"].tap()
    expectText("UIKit menu: attached")
    for (button, title) in [(regular, "Regular menu choice"), (prominent, "Prominent menu choice")] {
      button.tap()
      let action = app.descendants(matching: .any).matching(identifier: title).firstMatch
      XCTAssertTrue(action.waitForExistence(timeout: 10))
      attachScreen(title)
      action.tap()
      expectText("UIKit menu: \(title)")
      expectText("Button presses: 3")
    }
  }

  func testProminentGlassForegroundContrast() throws {
    openCatalogSearchEntry("Open prominent contrast probe")
    expectText("Contrast renderer: native")

    let title = app.buttons["contrast-title"]
    let symbol = app.buttons["contrast-symbol"]
    let bitmap = app.buttons["contrast-bitmap"]
    let highlighted = app.buttons["contrast-highlighted"]
    let loading = app.buttons["contrast-loading"]
    let disabled = app.buttons["contrast-disabled"]
    let custom = app.buttons["contrast-custom"]
    let contrastButtons = [title, symbol, bitmap, highlighted, custom]
    let spinnerButtons = [loading] + [16, 22, 30].map { app.buttons["contrast-loading-\($0)"] }
    var samples: [
      (image: CGImage, frames: [(name: String, frame: CGRect)],
       spinners: [(name: String, frame: CGRect)], lightFill: Bool)
    ] = []

    for lightFill in [true, false] {
      expectText(lightFill ? "Light fill #F5F5F7 · Dark theme" : "Dark fill #26376A · Light theme")
      expectTappable(["title": title, "SF Symbol": symbol, "bitmap": bitmap,
                      "highlighted": highlighted, "explicit foreground": custom])
      for button in [loading, disabled] {
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        XCTAssertFalse(button.isEnabled)
        tapCenter(of: button)
      }
      let iconFrame = symbol.frame
      for spinner in spinnerButtons {
        XCTAssertTrue(spinner.waitForExistence(timeout: 10))
        XCTAssertFalse(spinner.isEnabled)
        XCTAssertEqual(spinner.frame.width, iconFrame.width, accuracy: 0.5)
        XCTAssertEqual(spinner.frame.height, iconFrame.height, accuracy: 0.5)
      }
      expectText("Button presses: 0")

      app.buttons["Highlight sample"].tap()
      expectText("Press state: highlighted")
      let screenshot = XCUIScreen.main.screenshot()
      let attachment = XCTAttachment(screenshot: screenshot)
      attachment.name = lightFill ? "prominent-contrast-light-fill" : "prominent-contrast-dark-fill"
      attachment.lifetime = .keepAlways
      add(attachment)

      samples.append((
        image: try XCTUnwrap(screenshot.image.cgImage),
        frames: contrastButtons.map { (name: $0.identifier, frame: $0.frame) },
        spinners: spinnerButtons.map { (name: $0.identifier, frame: $0.frame) },
        lightFill: lightFill
      ))
      if lightFill {
        app.buttons["Switch background"].tap()
        expectText("Press state: normal")
      }
    }
    title.tap()
    expectText("Button presses: 1")
    app.buttons["Use Flutter fallback"].tap()
    expectText("Contrast renderer: fallback")
    attachScreen("prominent-spinner-fallback-dark-fill")
    app.buttons["Switch background"].tap()
    expectText("Light fill #F5F5F7 · Dark theme")
    attachScreen("prominent-spinner-fallback-light-fill")
    // Keep both artifacts even when a contrast assertion stops the test.
    for sample in samples {
      for button in sample.frames {
        try assertProminentContrast(in: sample.image, frame: button.frame,
                                    name: button.name, lightFill: sample.lightFill)
      }
      for spinner in sample.spinners {
        try assertCompactSpinner(in: sample.image, frame: spinner.frame,
                                 name: spinner.name, lightFill: sample.lightFill)
      }
    }
  }

  /// Checks broad luminance bands inside the button; the exact pixels depend
  /// on the system's glass treatment, antialiasing, and display scale.
  private func assertProminentContrast(in image: CGImage, frame: CGRect,
                                       name: String, lightFill: Bool) throws {
    let inner = frame.insetBy(dx: frame.width * 0.22, dy: frame.height * 0.22)
    let sample = try luminance(in: image, frame: inner, name: name)
    let foreground = sample.values.filter { lightFill ? $0 <= 80 : $0 >= 185 }.count
    let background = sample.values.filter { lightFill ? $0 >= 175 : $0 <= 130 }.count
    XCTAssertGreaterThan(foreground, sample.values.count / 100,
                         "\(name) foreground must contrast with its fill")
    XCTAssertGreaterThan(background, sample.values.count / 4,
                         "\(name) must render the expected prominent fill")
  }

  private func assertCompactSpinner(in image: CGImage, frame: CGRect, name: String,
                                    lightFill: Bool) throws {
    let sample = try luminance(in: image, frame: frame, name: name)
    var spinnerPixels = 0
    var outerPixels = 0
    var outerInk = 0
    for y in 0..<sample.height {
      for x in 0..<sample.width {
        let dx = (Double(x) + 0.5) / Double(sample.width) - 0.5
        let dy = (Double(y) + 0.5) / Double(sample.height) - 0.5
        let radiusSquared = dx * dx + dy * dy
        let value = sample.values[y * sample.width + x]
        let ink = lightFill ? value <= 120 : value >= 150
        if radiusSquared <= 0.28 * 0.28 && ink { spinnerPixels += 1 }
        // Read only the fill between the compact spinner and the glass rim.
        // Both brightest and dimmest spokes move, so ignore exact pixel shapes.
        if radiusSquared >= 0.30 * 0.30 && radiusSquared <= 0.41 * 0.41 {
          outerPixels += 1
          if ink { outerInk += 1 }
        }
      }
    }
    XCTAssertGreaterThan(spinnerPixels, sample.values.count / 400,
                         "\(name) must draw a centered loading indicator")
    XCTAssertLessThan(outerInk * 100, outerPixels * 3,
                      "\(name) must leave clear space around the loading indicator")
  }

  private func luminance(in image: CGImage, frame: CGRect, name: String, viewport: CGRect? = nil)
    throws -> (width: Int, height: Int, values: [Int]) {
    let viewport = viewport ?? app.frame
    let scaleX = CGFloat(image.width) / viewport.width
    let scaleY = CGFloat(image.height) / viewport.height
    let area = CGRect(x: (frame.minX - viewport.minX) * scaleX,
                      y: (frame.minY - viewport.minY) * scaleY,
                      width: frame.width * scaleX, height: frame.height * scaleY)
    let crop = try XCTUnwrap(image.cropping(to: area.integral), name)
    let colorSpace = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
    let count = crop.width * crop.height
    var pixels = [UInt8](repeating: 0, count: count * 4)
    try pixels.withUnsafeMutableBytes { buffer in
      let context = try XCTUnwrap(CGContext(
        data: buffer.baseAddress, width: crop.width, height: crop.height,
        bitsPerComponent: 8, bytesPerRow: crop.width * 4, space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
      ))
      context.draw(crop, in: CGRect(x: 0, y: 0, width: crop.width, height: crop.height))
    }
    let values = stride(from: 0, to: pixels.count, by: 4).map { offset in
      let red = Int(pixels[offset])
      let green = Int(pixels[offset + 1])
      let blue = Int(pixels[offset + 2])
      return (54 * red + 183 * green + 19 * blue) / 256
    }
    return (crop.width, crop.height, values)
  }

  func testDefaultGlassMenuSelectionAndCancellation() throws {
    openCatalogSearchEntry("Open native menu probe")
    let trigger = app.buttons["native-menu-probe"]
    XCTAssertTrue(waitUntilHittable(trigger))
    let rename = app.buttons["Rename"]
    let archive = app.buttons["Archive folder"]
    let outsideMenu = app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.75))

    trigger.tap()
    XCTAssertTrue(waitUntilHittable(rename))
    XCTAssertTrue(app.buttons["Favorite"].exists)
    let disabled = app.buttons["Delete"]
    XCTAssertTrue(disabled.exists)
    XCTAssertFalse(disabled.isEnabled)
    attachScreen("default-glass-menu")
    outsideMenu.tap()
    XCTAssertTrue(rename.waitForNonExistence(timeout: 10))
    expectText("Menu cancellations: 1")
    expectText("Menu selections: 0")

    trigger.tap()
    XCTAssertTrue(waitUntilHittable(rename))
    rename.tap()
    expectText("Last selection: rename")
    expectText("Menu selections: 1")
    expectText("Menu cancellations: 1")

    trigger.tap()
    let submenu = app.buttons["Move to"]
    XCTAssertTrue(waitUntilHittable(submenu))
    submenu.tap()
    XCTAssertTrue(waitUntilHittable(archive))
    attachScreen("default-glass-submenu")
    archive.tap()
    expectText("Last selection: archive")
    expectText("Menu selections: 2")
    expectText("Menu cancellations: 1")
  }

  func testDefaultGlassMenuPressDrag() throws {
    openCatalogSearchEntry("Open native menu probe")
    let trigger = app.buttons["native-menu-probe"]
    XCTAssertTrue(waitUntilHittable(trigger))

    // Read the system's placement before synthesizing the continuous gesture.
    trigger.tap()
    let favorite = app.buttons["Favorite"]
    if !favorite.waitForExistence(timeout: 5) {
      trigger.tap()
    }
    XCTAssertTrue(waitUntilHittable(favorite, timeout: 15))
    // An element-relative coordinate resolves again when XCTest synthesizes
    // the drag. The menu is gone by then, so capture its point in the app now.
    let target = favorite.frame
    XCTAssertFalse(target.isEmpty || target.isInfinite || target.isNull)
    let origin = app.frame.origin
    let destination = app.coordinate(withNormalizedOffset: .zero).withOffset(
      CGVector(dx: target.midX - origin.x, dy: target.midY - origin.y))
    app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.75)).tap()
    expectText("Menu cancellations: 1")
    XCTAssertTrue(waitUntilHittable(trigger))

    trigger.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
      .press(forDuration: 0.7, thenDragTo: destination, withVelocity: .slow, thenHoldForDuration: 0.25)
    expectText("Last selection: favorite")
    expectText("Menu selections: 1")
    expectText("Menu cancellations: 1")
  }

  func testCustomAndImperativeNativeMenus() throws {
    openCatalogSearchEntry("Open native menu probe")
    let custom = app.buttons["native-menu-custom-trigger"]
    let quiet = app.buttons["Quiet mode"]
    let reset = app.buttons["Reset modes"]
    let remove = app.buttons["Remove modes"]
    XCTAssertTrue(waitUntilHittable(custom))
    custom.tap()
    XCTAssertTrue(waitUntilHittable(quiet))
    XCTAssertTrue(reset.exists)
    XCTAssertFalse(reset.isEnabled)
    XCTAssertTrue(remove.exists)
    XCTAssertTrue(remove.isEnabled)
    attachScreen("custom-trigger-uimenu")
    quiet.tap()
    expectText("Last selection: quiet")
    XCTAssertTrue(quiet.waitForNonExistence(timeout: 10))

    let editor = app.textFields["Menu editor"]
    XCTAssertTrue(waitUntilHittable(editor))
    editor.tap()
    // A clean simulator may display the first-use keyboard tutorial.
    let keyboardTutorial = app.buttons["Continue"].firstMatch
    if keyboardTutorial.waitForExistence(timeout: 3) {
      let frame = keyboardTutorial.frame
      if !frame.isNull && !frame.isInfinite && !frame.isEmpty {
        keyboardTutorial.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
      }
    }
    expectText("Editor focus: true")
    let openMenu = app.buttons["Editor modes"]
    XCTAssertTrue(waitUntilHittable(openMenu))
    openMenu.tap()
    // Resolving all descendants while the keyboard is up can exhaust the
    // waiter before the simulator returns a single accessibility snapshot.
    XCTAssertTrue(waitUntilHittable(quiet, timeout: 60))
    XCTAssertTrue(reset.exists)
    XCTAssertFalse(reset.isEnabled)
    XCTAssertTrue(remove.exists)
    XCTAssertTrue(remove.isEnabled)
    attachScreen("imperative-uimenu-with-editor-focused")
    quiet.tap()
    expectText("Editor selection: quiet")
    expectText("Editor focus: true")
    editor.typeText("Still focused")
    // Flutter publishes the edited value to accessibility on a later frame.
    // Do not tap the field again: the menu must have preserved input focus.
    XCTAssertTrue(waitUntil(editor, "value == 'Still focused'"),
                  "Expected the focused editor to receive the full text, got \(editor.value ?? "nil")")
  }

  func testNativeNavigationGroupsMenusAndBadges() throws {
    openCatalogSearchEntry("Open native navigation probe")
    let back = app.buttons["nav-probe-back"]
    let edit = app.buttons["nav-probe-edit"]
    let display = app.buttons["nav-probe-display"]
    let bookmark = app.buttons["nav-probe-bookmark"]
    let actions = ["back": back, "edit": edit, "display": display, "bookmark": bookmark]
    expectTappable(actions)
    attachScreen("native-navigation-ltr-badge-3")
    attachFrames("native-navigation-ltr-item-frames", actions)
    XCTAssertLessThan(back.frame.midX, edit.frame.midX)
    XCTAssertLessThan(edit.frame.midX, display.frame.midX)
    XCTAssertLessThan(display.frame.midX, bookmark.frame.midX)
    edit.tap()
    expectText("Edits: 1")

    display.tap()
    let grid = app.buttons["Grid layout"]
    XCTAssertTrue(waitUntilHittable(grid))
    XCTAssertFalse(app.buttons["Move bookmark"].exists)
    attachScreen("native-navigation-display-menu")
    grid.tap()
    expectText("Layout: grid")
    expectText("Bookmark: none")

    bookmark.tap()
    let move = app.buttons["Move bookmark"]
    XCTAssertTrue(waitUntilHittable(move))
    XCTAssertFalse(app.buttons["Grid layout"].exists)
    let remove = app.buttons["Remove bookmark"]
    XCTAssertTrue(remove.exists)
    XCTAssertFalse(remove.isEnabled)
    move.tap()
    let archive = app.buttons["Archive bookmark"]
    XCTAssertTrue(waitUntilHittable(archive))
    attachScreen("native-navigation-bookmark-submenu")
    archive.tap()
    expectText("Bookmark: archive")
    expectText("Layout: grid")

    let badgeToggle = app.buttons["Cycle badge"]
    badgeToggle.tap()
    expectText("Badge: 8")
    XCTAssertTrue(waitUntilHittable(bookmark))
    attachScreen("native-navigation-ltr-badge-8")
    badgeToggle.tap()
    expectText("Badge: none")
    XCTAssertTrue(waitUntilHittable(bookmark))
    attachScreen("native-navigation-ltr-badge-cleared")

    app.buttons["Switch direction"].tap()
    expectTappable(actions)
    attachScreen("native-navigation-rtl")
    attachFrames("native-navigation-rtl-item-frames", actions)
    XCTAssertGreaterThan(back.frame.midX, edit.frame.midX)
    XCTAssertGreaterThan(edit.frame.midX, display.frame.midX)
    XCTAssertGreaterThan(display.frame.midX, bookmark.frame.midX)
  }

  func testScrollingNavigationTrayReachesTheLastMenu() throws {
    openCatalogSearchEntry("Open native navigation probe")
    let expand = app.buttons["Add actions"]
    XCTAssertTrue(waitUntilHittable(expand))
    expand.tap()
    let duplicate = app.buttons["nav-probe-duplicate"]
    let bookmark = app.buttons["nav-probe-bookmark"]
    XCTAssertTrue(waitForStableFrame(duplicate))
    XCTAssertTrue(duplicate.isHittable)
    XCTAssertFalse(bookmark.exists && bookmark.isHittable,
                   "The last item must start outside the phone's tray")

    // Start on another button in this same UIKit view, not in its margins.
    let start = duplicate.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
    start.press(forDuration: 0.08, thenDragTo: start.withOffset(CGVector(dx: -120, dy: 0)),
                withVelocity: .slow, thenHoldForDuration: 0.25)
    XCTAssertTrue(waitUntilHittable(bookmark))
    XCTAssertTrue(waitForStableFrame(bookmark))
    bookmark.tap()
    let move = app.buttons["Move bookmark"]
    XCTAssertTrue(waitUntilHittable(move))
    move.tap()
    let archive = app.buttons["Archive bookmark"]
    XCTAssertTrue(waitUntilHittable(archive))
    archive.tap()
    expectText("Bookmark: archive")
    expectText("Edits: 0")
  }

  func testPopupsKeepNativeControlsBeneathThemOutOfReach() throws {
    openCatalogSearchEntry("Open native layout probe")
    expectText("Popup result: none")
    // A tab, a segment, a text capsule and a standalone icon on the page.
    let beneath = [
      "Saved": app.buttons["Saved"],
      "Grid": app.buttons["Grid"],
      "layout-alert": app.buttons["layout-alert"],
      "layout-plus-tap": app.buttons["layout-plus-tap"],
    ]
    expectTappable(beneath)
    // Screen points, read now: under a popup the elements are not found.
    let origin = app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
    let centers = beneath.mapValues { element in
      origin.withOffset(CGVector(dx: element.frame.midX, dy: element.frame.midY))
    }
    attachFrames("r2-popups-frames", beneath)
    attachScreen("r2-popup-0-initial")
    // The same kind of native button outside a popup, for comparison with
    // the sheet's below.
    attachHierarchy("Layout probe hierarchy")

    // The package's popups leave the page's native glass on screen under
    // their barrier. VoiceOver and taps must not reach underlying controls.
    func expectUnchanged() {
      expectLabel(containing: "Icon taps: 0")
      expectLabel(containing: "Layout: 0")
      expectLabel(containing: "Tab: 0")
    }

    let menu = app.buttons["layout-menu"]
    XCTAssertEqual(menu.label, "Menu")
    menu.tap()
    let first = app.buttons["First choice"]
    XCTAssertTrue(first.waitForExistence(timeout: 10))
    expectHidden(beneath)
    Thread.sleep(forTimeInterval: 1)
    attachScreen("r2-popup-1-menu-open")
    attachHierarchy("Layout probe hierarchy under the menu")
    centers["layout-plus-tap"]!.tap()
    expectText("Popup result: menu cancelled")
    expectUnchanged()
    expectTappable(beneath)

    XCTAssertTrue(waitUntilHittable(menu))
    menu.tap()
    XCTAssertTrue(first.waitForExistence(timeout: 10))
    first.tap()
    expectText("Popup result: menu first")
    expectTappable(beneath)
    attachScreen("r2-popup-2-menu-closed")

    app.buttons["layout-alert"].tap()
    let ok = app.buttons["OK"]
    XCTAssertTrue(ok.waitForExistence(timeout: 10))
    if #available(iOS 26.0, *) {
      XCTAssertTrue(app.alerts.firstMatch.exists, "Expected a system alert")
    }
    expectHidden(beneath)
    Thread.sleep(forTimeInterval: 1)
    attachScreen("r2-popup-3-alert-open")
    centers["Grid"]!.tap()
    XCTAssertTrue(ok.exists)
    centers["Saved"]!.tap()
    XCTAssertTrue(ok.exists)
    app.buttons["Cancel"].tap()
    expectText("Popup result: alert dismissed")
    expectUnchanged()
    app.buttons["layout-alert"].tap()
    XCTAssertTrue(ok.waitForExistence(timeout: 10))
    ok.tap()
    expectText("Popup result: alert ok")
    expectTappable(beneath)
    attachScreen("r2-popup-4-alert-closed")

    // Native buttons inside the sheet stay visible and take taps. XCUITest
    // does not report these platform views as hittable inside the sheet,
    // where Flutter's full-screen "Dismiss" barrier comes after the sheet in
    // the accessibility tree, so they are tapped where they are, and the
    // press count shows the tap.
    app.buttons["layout-sheet"].tap()
    let sheetAction = app.buttons["layout-sheet-action"]
    let sheetClose = app.buttons["layout-sheet-close"]
    XCTAssertTrue(sheetAction.waitForExistence(timeout: 10))
    XCTAssertTrue(sheetClose.waitForExistence(timeout: 10))
    expectHidden(beneath)
    Thread.sleep(forTimeInterval: 1)
    attachFrames("r2-sheet-frames", ["layout-sheet-action": sheetAction, "layout-sheet-close": sheetClose])
    attachScreen("r2-popup-5-sheet-open")
    attachHierarchy("Layout sheet hierarchy")
    tapCenter(of: sheetAction)
    expectLabel(containing: "Sheet presses: 1")
    tapCenter(of: sheetClose)
    expectText("Popup result: sheet closed")
    expectTappable(beneath)
    attachScreen("r2-popup-6-sheet-closed")
    app.buttons["layout-sheet"].tap()
    XCTAssertTrue(sheetAction.waitForExistence(timeout: 10))
    centers["layout-plus-tap"]!.tap()
    expectText("Popup result: sheet dismissed")
    expectUnchanged()
    expectTappable(beneath)
  }

  func testStandaloneIconLongPressStillFires() throws {
    // Both halves run, so a failure shows whether only the standalone icon or
    // also the capsule control lost its long press.
    continueAfterFailure = true
    openCatalogSearchEntry("Open native layout probe")
    let hold = app.buttons["layout-plus-hold"]
    XCTAssertTrue(waitUntilHittable(hold))
    hold.press(forDuration: 1.2)
    expectLabel(containing: "Icon holds: 1")
    expectLabel(containing: "Icon taps: 0")
    hold.tap()
    expectLabel(containing: "Icon taps: 1")
    expectLabel(containing: "Icon holds: 1")

    // The control: a long press on a text capsule, which is not standalone.
    app.buttons["layout-menu"].press(forDuration: 1.2)
    let second = app.buttons["Second choice"]
    XCTAssertTrue(second.waitForExistence(timeout: 10))
    second.tap()
    expectText("Popup result: menu second")
    attachScreen("r2-hold")
  }

  func testButtonGroupActionUpdatesInPlace() throws {
    openCatalogSearchEntry("Open native RTL probe")
    expectText("Paste enabled: true")
    // Three actions of one native capsule; Toggle Paste changes the middle
    // one's enabled state.
    let copy = app.buttons["rtl-group-copy"]
    let paste = app.buttons["rtl-group-paste"]
    let cut = app.buttons["rtl-group-cut"]
    XCTAssertTrue(waitUntilHittable(paste))
    XCTAssertTrue(copy.isEnabled && paste.isEnabled && cut.isEnabled)
    attachFrames("r3-group-frames", ["rtl-group-copy": copy, "rtl-group-paste": paste, "rtl-group-cut": cut])
    paste.tap()
    expectText("Paste presses: 1")

    let togglePaste = app.buttons["Toggle Paste"]
    XCTAssertTrue(waitUntilHittable(togglePaste))
    togglePaste.tap()
    expectText("Paste enabled: false")
    // The same native buttons, updated rather than replaced.
    XCTAssertTrue(copy.exists && paste.exists && cut.exists)
    XCTAssertTrue(waitUntil(paste, "enabled == false"))
    XCTAssertTrue(copy.isEnabled && cut.isEnabled)
    attachScreen("r3-group-1-disabled")
    tapCenter(of: paste)
    XCTAssertFalse(app.staticTexts["Paste presses: 2"].waitForExistence(timeout: 2))
    copy.tap()
    expectText("Last action: copy")

    XCTAssertTrue(waitUntilHittable(togglePaste))
    togglePaste.tap()
    expectText("Paste enabled: true")
    let restoredPaste = app.buttons["rtl-group-paste"]
    XCTAssertTrue(restoredPaste.waitForExistence(timeout: 10))
    XCTAssertTrue(waitUntil(restoredPaste, "enabled == true"))
    attachScreen("r3-group-2-enabled")
    restoredPaste.tap()
    expectText("Paste presses: 2")
    cut.tap()
    expectText("Last action: cut")
  }

  func testTabBarAndSegmentsFollowFlutterDirection() throws {
    openCatalogSearchEntry("Open native RTL probe")
    expectText("Tab: 0")
    let alpha = app.buttons["Alpha"], beta = app.buttons["Beta"], gamma = app.buttons["Gamma"]
    let find = app.buttons["Find"]
    let day = app.buttons["Day"], week = app.buttons["Week"], month = app.buttons["Month"]
    for element in [alpha, beta, gamma, find, day, week, month] {
      XCTAssertTrue(waitUntilHittable(element, timeout: 30), element.description)
    }
    attachFrames("r3-rtl-frames", [
      "Alpha": alpha, "Beta": beta, "Gamma": gamma, "Find": find,
      "Day": day, "Week": week, "Month": month,
    ])
    attachScreen("r3-rtl-initial")
    // Right to left: the first tab and segment are at the right, and the
    // trailing action at the left.
    XCTAssertGreaterThan(alpha.frame.midX, beta.frame.midX)
    XCTAssertGreaterThan(beta.frame.midX, gamma.frame.midX)
    XCTAssertGreaterThan(gamma.frame.midX, find.frame.midX)
    XCTAssertGreaterThan(day.frame.midX, week.frame.midX)
    XCTAssertGreaterThan(week.frame.midX, month.frame.midX)

    // Indexes stay logical: the leftmost tab is the last, the rightmost the first.
    tapSelection(gamma, from: app.staticTexts["Tab: 0"], to: "Tab: 2")
    let tabs = [alpha, beta, gamma].sorted { $0.frame.midX < $1.frame.midX }
    tabs.last!.tap()
    expectText("Tab: 0")
    find.tap()
    expectText("Find presses: 1")
    expectText("Tab: 0")

    month.tap()
    expectText("Segment: 2")
    let segments = [day, week, month].sorted { $0.frame.midX < $1.frame.midX }
    segments.last!.tap()
    expectText("Segment: 0")
  }

  /// Leaves the accessibility probe and opens an entry of the catalog's
  /// Search page.
  @discardableResult
  private func openCatalogSearchEntry(_ title: String, file: StaticString = #filePath,
                                      line: UInt = #line) -> XCUIElement {
    returnToCatalog(file: file, line: line)
    let entry = revealCatalogSearchEntry(title, file: file, line: line)
    entry.tap()
    return entry
  }

  /// Selects the catalog's Search tab and scrolls its page until an entry
  /// can be tapped. On hosted CI the entry once did not appear within 10 s:
  /// the tab may not have switched yet, or the entry may be below the visible
  /// part of the page. The page hierarchy is attached when it never appears.
  @discardableResult
  private func revealCatalogSearchEntry(_ title: String, file: StaticString = #filePath,
                                        line: UInt = #line) -> XCUIElement {
    let searchTab = app.buttons["Search"]
    XCTAssertTrue(waitForStableFrame(searchTab), file: file, line: line)
    searchTab.tap()
    let entry = app.buttons[title]
    for _ in 0..<3 {
      if waitUntilHittable(entry, timeout: 10) { return entry }
      if entry.exists {
        // Scroll the page above the tab bar.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
          .press(forDuration: 0.05,
                 thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)),
                 withVelocity: .slow, thenHoldForDuration: 0.2)
      } else {
        searchTab.tap()
      }
    }
    let reachable = entry.exists && entry.isHittable
    if !reachable { attachHierarchy("Catalog Search page without \(title)") }
    XCTAssertTrue(reachable, "\(title) must be reachable", file: file, line: line)
    return entry
  }

  private func returnToCatalog(file: StaticString = #filePath, line: UInt = #line) {
    app.buttons["back"].tap()
    let probe = app.staticTexts["Accessibility renderer: native"]
    XCTAssertTrue(probe.waitForNonExistence(timeout: 30), file: file, line: line)
  }

  private func backgroundAndReturn(file: StaticString = #filePath, line: UInt = #line) {
    XCUIDevice.shared.press(.home)
    let backgrounded = NSPredicate { [app] _, _ in
      let state = app.state
      return state == .runningBackground || state == .runningBackgroundSuspended
    }
    let transition = XCTNSPredicateExpectation(predicate: backgrounded, object: nil)
    XCTAssertEqual(XCTWaiter.wait(for: [transition], timeout: 30), .completed,
                   "The app must enter the background before reactivation", file: file, line: line)
    app.activate()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: 30),
                  "The app must return to the foreground", file: file, line: line)
  }

  /// A button found by its label, for native buttons whose identifier is the
  /// default `button`.
  private func button(labelled label: String) -> XCUIElement {
    app.buttons.matching(NSPredicate(format: "label == %@", label)).firstMatch
  }

  private func waitUntil(_ element: XCUIElement, _ format: String, timeout: TimeInterval = 10) -> Bool {
    let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: format), object: element)
    return XCTWaiter.wait(for: [expectation], timeout: timeout) == .completed
  }

  private func waitUntilNotHittable(_ element: XCUIElement, timeout: TimeInterval = 10) -> Bool {
    waitUntil(element, "exists == false OR hittable == false", timeout: timeout)
  }

  private func expectHidden(_ elements: [String: XCUIElement], file: StaticString = #filePath, line: UInt = #line) {
    for (name, element) in elements.sorted(by: { $0.key < $1.key }) {
      XCTAssertTrue(waitUntilNotHittable(element), "\(name) must not take taps beneath a popup", file: file, line: line)
    }
  }

  private func expectTappable(_ elements: [String: XCUIElement], file: StaticString = #filePath, line: UInt = #line) {
    for (name, element) in elements.sorted(by: { $0.key < $1.key }) {
      XCTAssertTrue(waitUntilHittable(element), "\(name) must take taps", file: file, line: line)
    }
  }

  /// Taps where an element is: a disabled one, which an element tap may
  /// refuse, or one that XCUITest does not report as hittable.
  private func tapCenter(of element: XCUIElement) {
    element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
  }

  private func attachScreen(_ name: String) {
    let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    screenshot.name = name
    screenshot.lifetime = .keepAlways
    add(screenshot)
  }

  /// Element frames in points, one `name x,y,width,height` line each.
  private func attachFrames(_ name: String, _ elements: [String: XCUIElement]) {
    attachFrames(name, elements.mapValues(\.frame))
  }

  private func attachFrames(_ name: String, _ measured: [String: CGRect]) {
    let lines = measured.sorted(by: { $0.key < $1.key }).map { id, frame in
      return "\(id) \(frame.minX),\(frame.minY),\(frame.width),\(frame.height)"
    }
    let frames = XCTAttachment(string: lines.joined(separator: "\n"))
    frames.name = name
    frames.lifetime = .keepAlways
    add(frames)
  }

  // A hosted simulator can take more than 10 seconds to answer one hit-point
  // query. Expiring the outer waiter mid-query gives XCTest a null AX frame.
  private func waitUntilHittable(_ element: XCUIElement, timeout: TimeInterval = 30) -> Bool {
    let hittable = XCTNSPredicateExpectation(
      predicate: NSPredicate(format: "exists == true AND hittable == true"), object: element)
    return XCTWaiter.wait(for: [hittable], timeout: timeout) == .completed
  }

  private func waitForStableFrame(_ element: XCUIElement) -> Bool {
    stableFrame(element) != nil
  }

  private func stableFrame(_ element: XCUIElement) -> CGRect? {
    guard element.waitForExistence(timeout: 30) else { return nil }
    // A platform view can be in the AX tree before UIKit has placed it. Do
    // not ask XCTest for an activation point while the frame is still moving.
    var previousFrame = CGRect.null
    let settled = NSPredicate { _, _ in
      let frame = element.frame
      defer { previousFrame = frame }
      return !frame.isEmpty && !frame.isInfinite && frame == previousFrame
    }
    // Allow two observations even when a hosted simulator takes a minute to
    // return the first accessibility frame.
    let result = XCTWaiter.wait(
      for: [XCTNSPredicateExpectation(predicate: settled, object: nil)], timeout: 90)
    return result == .completed ? previousFrame : nil
  }

  /// Retries only an idempotent selection while the previous state is still visible.
  private func tapSelection(_ element: XCUIElement, from previous: XCUIElement, to next: String,
                            file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertTrue(waitForStableFrame(element), file: file, line: line)
    element.tap()
    if app.staticTexts[next].waitForExistence(timeout: 15) { return }
    if previous.exists {
      XCTAssertTrue(waitForStableFrame(element), file: file, line: line)
      element.tap()
    }
    expectText(next, file: file, line: line)
  }

  private func openCatalogColorPicker() throws {
    let well = app.buttons["Preview color"]
    let appFrame = app.frame
    let tab = app.buttons["Pickers"]
    let tabFrame = try XCTUnwrap(stableFrame(tab), "The catalog tab bar must be laid out")
    // The tab bar overlays the scroll view. Use rendered geometry here because
    // XCTest can fail the test while resolving .isHittable for the native well.
    let viewport = CGRect(x: appFrame.minX, y: appFrame.minY, width: appFrame.width,
                          height: tabFrame.minY - appFrame.minY)
    XCTAssertFalse(viewport.isEmpty)
    func isVisible(_ frame: CGRect) -> Bool {
      !frame.isEmpty && !frame.isInfinite && viewport.contains(frame)
    }
    let visible = NSPredicate { _, _ in
      well.exists && isVisible(well.frame)
    }
    for _ in 0..<4 {
      let shown = XCTNSPredicateExpectation(predicate: visible, object: nil)
      if XCTWaiter.wait(for: [shown], timeout: 3) == .completed { break }
      app.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.76))
        .press(forDuration: 0.05,
               thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.46)),
               withVelocity: .slow, thenHoldForDuration: 0.2)
    }
    // Flutter's scroll/layout tickers do not participate in XCTest idleness.
    // Resolve one measured-center system tap after three stable AX frames.
    // The probe deliberately retains element.tap() as an independent control.
    var previousFrame = CGRect.null
    var stableSamples = 0
    var samples: [String] = []
    let settled = NSPredicate { _, _ in
      let frame = well.exists ? well.frame : .null
      samples.append("t=\(ProcessInfo.processInfo.systemUptime) frame=\(frame)")
      stableSamples = isVisible(frame) && frame == previousFrame ? stableSamples + 1 : 0
      previousFrame = frame
      return stableSamples >= 2
    }
    let result = XCTWaiter.wait(
      for: [XCTNSPredicateExpectation(predicate: settled, object: nil)], timeout: 45)
    let frames = XCTAttachment(string: (["Visible viewport: \(viewport)"] + samples).joined(separator: "\n"))
    frames.name = "Catalog color well frame samples"
    frames.lifetime = .keepAlways
    add(frames)
    if result != .completed { attachHierarchy("Catalog before color well activation") }
    XCTAssertEqual(result, .completed)
    XCTAssertTrue(well.exists && isVisible(previousFrame), "The color well must be visible above the tab bar")
    XCTAssertTrue(well.isEnabled, "The visible color well must accept input")
    app.coordinate(withNormalizedOffset: .zero)
      .withOffset(CGVector(dx: previousFrame.midX - appFrame.minX, dy: previousFrame.midY - appFrame.minY))
      .tap()
    _ = try waitForPalette(title: "Preview color")
  }

  private func waitForPalette(title: String, file: StaticString = #filePath, line: UInt = #line) throws -> XCUIElement {
    // iOS 26 exposes a plain title in its floating palette; iOS 27 wraps that
    // title in a navigation bar. Both expose this named system container.
    let palette = app.otherElements["UIColorPicker"]
    if !palette.waitForExistence(timeout: 15) {
      attachHierarchy("Missing \(title) (\(paletteHasAppeared ? "subsequent" : "first") presentation)")
      // The first palette of a fresh app process sometimes never appears on
      // hosted iOS 26.5 and 27.2, also seen in a pure UIKit app on 26.5 (see
      // doc/native-accessibility-validation.md). Only that first presentation
      // is skipped; a later one that does not appear fails the test, and the
      // CI job fails when every palette case was skipped.
      if !paletteHasAppeared {
        throw XCTSkip("Known first-use limitation: the first system palette did not appear", file: file, line: line)
      }
      XCTFail("The system palette must appear", file: file, line: line)
    }
    paletteHasAppeared = true
    XCTAssertTrue(palette.staticTexts[title].waitForExistence(timeout: 10), "The caller's palette title must be present", file: file, line: line)
    return palette
  }

  private func closePalette(_ palette: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
    let labels = ["close", "Close", "Done", "Cancel", "Dismiss", "关闭", "關閉"]
    var close = palette.buttons.matching(
      NSPredicate(format: "label IN %@", labels)
    ).firstMatch
    // iOS 27 can expose the remote color picker's navigation button outside
    // the UIColorPicker accessibility container. Keep the scoped query first,
    // then search the app-level system buttons before declaring it absent.
    if !close.waitForExistence(timeout: 3) {
      let navigationClose = app.navigationBars.buttons.matching(
        NSPredicate(format: "label IN %@", labels)
      ).firstMatch
      close = navigationClose.waitForExistence(timeout: 3)
        ? navigationClose
        : app.buttons.matching(NSPredicate(format: "label IN %@", labels)).firstMatch
    }
    XCTAssertTrue(close.waitForExistence(timeout: 10), file: file, line: line)
    // Match Close in the active remote picker, then send a physical tap
    // once XCTest reports that the button can receive it.
    XCTAssertTrue(close.wait(for: \.isHittable, toEqual: true, timeout: 10),
                  "The system palette close button must take taps", file: file, line: line)
    tapCenter(of: close)
    let dismissed = palette.waitForNonExistence(timeout: 10)
    if !dismissed { attachHierarchy("System color palette after tapping Close") }
    XCTAssertTrue(dismissed, "The system palette must dismiss after one tap", file: file, line: line)
  }

  private func expectText(_ text: String, file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertTrue(app.staticTexts[text].waitForExistence(timeout: 15), text, file: file, line: line)
  }

  /// Flutter reports adjacent texts without semantics of their own as one
  /// label, such as the layout probe's two counters on one line.
  private func expectLabel(containing text: String, file: StaticString = #filePath, line: UInt = #line) {
    let match = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    XCTAssertTrue(match.waitForExistence(timeout: 15), text, file: file, line: line)
  }

  private func attachHierarchy(_ name: String) {
    let tree = XCTAttachment(string: app.debugDescription)
    tree.name = name
    tree.lifetime = .keepAlways
    add(tree)
    let screenshot = XCTAttachment(screenshot: app.screenshot())
    screenshot.name = name
    screenshot.lifetime = .keepAlways
    add(screenshot)
  }
}
