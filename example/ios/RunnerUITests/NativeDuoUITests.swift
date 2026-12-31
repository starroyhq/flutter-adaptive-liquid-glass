// Build only for the Duo example. Xcode 27.3 provides XCUIHinge. On older
// simulator runtimes use the Device Hub pose controls at the printed steps.
#if GLASS_DUO_HINGE && targetEnvironment(simulator)
import XCTest

@MainActor
final class NativeDuoUITests: XCTestCase {
  private let app = XCUIApplication()

  private func capture(_ name: String, window: CGRect) {
    // On iOS 27.1 app.screenshot() can capture the sleeping cover. Match the
    // full-screen window even when a display reports its unrotated pixel size.
    func aspect(_ size: CGSize) -> CGFloat {
      min(size.width, size.height) / max(size.width, size.height)
    }
    let target = aspect(window.size)
    let shot = XCUIScreen.screens.map { $0.screenshot() }.min {
      abs(aspect($0.image.size) - target) < abs(aspect($1.image.size) - target)
    }
    let attachment = XCTAttachment(screenshot: shot ?? app.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }

  private func waitFor(_ predicate: @escaping () -> Bool) -> Bool {
    let ready = XCTNSPredicateExpectation(
      predicate: NSPredicate { _, _ in predicate() }, object: nil)
    return XCTWaiter.wait(for: [ready], timeout: 30) == .completed
  }

  private func checkBar(vertical: Bool, name: String) {
    let first = app.buttons["Today"]
    let last = app.buttons["Profile"]
    let history = app.buttons["duo-history"]
    let theme = app.buttons["duo-theme"]
    let search = app.buttons["Search"]
    let tabs = [first, app.buttons["Explore"], app.buttons["Library"], last]
    let controls = [history, theme] + tabs + [search]
    XCTAssertTrue(waitFor {
      guard controls.allSatisfy(\.exists) else { return false }
      let window = self.app.windows.firstMatch.frame
      // During a display change the window can resize before the tabs move.
      // XCTest cannot resolve hit points while Search overlaps the last tab.
      guard controls.allSatisfy({ !$0.frame.isEmpty && window.contains($0.frame) }) else {
        return false
      }
      if vertical {
        guard first.frame.maxY <= last.frame.minY, last.frame.maxY <= search.frame.minY
        else { return false }
      } else {
        guard first.frame.maxX <= last.frame.minX, last.frame.maxX <= search.frame.minX
        else { return false }
      }
      return controls.allSatisfy(\.isHittable)
    }, "Missing or misplaced system controls in \(name)")
    let frame = app.windows.firstMatch.frame
    // Flutter exposes the navigation tray and panes as sibling scroll views.
    // Measure the one containing the editor, independent of their tree order.
    let field = app.textFields.firstMatch.frame
    guard let content = app.scrollViews.allElementsBoundByIndex.map(\.frame)
      .first(where: { $0.intersects(field) }) else {
      return XCTFail("Missing notes page in \(name)")
    }
    print("DUO: \(name) window=\(frame) content=\(content) first=\(first.frame) last=\(last.frame) history=\(history.frame)")
    print("DUO: \(name) theme=\(theme.frame) search=\(search.frame)")
    let title = app.descendants(matching: .any).matching(identifier: "Field notes").firstMatch
    guard title.exists else { return XCTFail("Missing heading: \(app.debugDescription)") }
    let heading = title.frame
    let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    // SpringBoard lists both displays, including scaled or off-screen copies.
    func statusFrames(_ query: XCUIElementQuery) -> [CGRect] {
      query.allElementsBoundByIndex.map(\.frame).filter {
        frame.contains($0) && $0.minX > frame.midX && $0.maxY < frame.midY
      }
    }
    let clocks = statusFrames(system.statusBars.staticTexts)
    let indicators = statusFrames(system.statusBars.images)
    guard let clock = clocks.max(by: { $0.width < $1.width }),
      let indicator = indicators.max(by: { $0.width < $1.width })
    else {
      return XCTFail("Missing active status items in \(name): \(clocks), \(indicators)")
    }
    print("DUO: \(name) heading=\(heading) clock=\(clock) indicator=\(indicator)")
    XCTAssertEqual(content.minY - frame.minY, 82, accuracy: 1,
                   "Reserve a single navigation row above the page")
    XCTAssertEqual(heading.midY - frame.minY, 48, accuracy: 1)
    if vertical {
      // UIKit keeps leading and trailing navigation groups above the tabs,
      // then gives the prominent search item its own button at the bottom.
      XCTAssertEqual(clock.midX, indicator.midX, accuracy: 1)
      XCTAssertLessThan(clock.maxY, indicator.minY)
      XCTAssertLessThan(indicator.maxY, history.frame.minY)
      for control in controls {
        XCTAssertEqual(control.frame.midX, clock.midX, accuracy: 1,
                       "\(control.label) should line up with the system status items")
      }
      XCTAssertEqual(heading.minX - frame.minX, 20, accuracy: 1)
      XCTAssertLessThan(history.frame.maxY, theme.frame.minY)
      XCTAssertLessThan(theme.frame.maxY, first.frame.minY)
      for (a, b) in zip(tabs, tabs.dropFirst()) {
        XCTAssertLessThan(a.frame.midY, b.frame.midY)
      }
      XCTAssertLessThanOrEqual(last.frame.maxY, search.frame.minY)
      XCTAssertGreaterThan(search.frame.midY, frame.maxY - 110)
      XCTAssertLessThanOrEqual(content.maxX, first.frame.minX)
      if name == "book" {
        XCTAssertEqual(content.maxX, frame.midX - 20, accuracy: 1,
                       "The editor must stay clear of the fold")
        XCTAssertGreaterThan(app.staticTexts["Panes: 2"].frame.minX, frame.midX)
      } else {
        XCTAssertEqual(content.width, frame.width - 84, accuracy: 1,
                       "Avoid reserving the system side inset twice")
      }
    } else {
      XCTAssertEqual(heading.midX, frame.midX, accuracy: 1)
      XCTAssertEqual(heading.midY, clock.midY, accuracy: 1)
      XCTAssertEqual(heading.midY, indicator.midY, accuracy: 1)
      XCTAssertLessThan(clock.maxX, indicator.minX)
      XCTAssertEqual(history.frame.midX - frame.minX, 44, accuracy: 1)
      XCTAssertLessThan(history.frame.maxX, heading.minX)
      XCTAssertLessThan(heading.maxX, theme.frame.minX)
      XCTAssertLessThan(theme.frame.maxX, clock.minX)
      for control in [history, theme] {
        XCTAssertEqual(control.frame.midY, heading.midY, accuracy: 1)
        XCTAssertEqual(control.frame.width, 48, accuracy: 1)
        XCTAssertEqual(control.frame.height, 48, accuracy: 1)
      }
      XCTAssertEqual(first.frame.midY, last.frame.midY, accuracy: 2)
      XCTAssertLessThanOrEqual(last.frame.maxX, search.frame.minX)
      XCTAssertEqual(last.frame.midY, search.frame.midY, accuracy: 3)
      XCTAssertGreaterThan(first.frame.midY, frame.maxY - 110)
      XCTAssertEqual(content.width, frame.width, accuracy: 1,
                     "Horizontal bars must not reserve a side inset")
      if name == "tabletop" {
        XCTAssertEqual(content.maxY, frame.midY - 20, accuracy: 1,
                       "The editor must stay above the fold")
        XCTAssertGreaterThan(app.staticTexts["Panes: 2"].frame.minY, frame.midY)
      } else {
        XCTAssertGreaterThan(content.height, frame.height / 2, "Release the fold on unfolding")
      }
    }
    capture(name, window: frame)
  }

  private func openInLandscape(_ hinge: XCUIHinge) {
    if #available(iOS 27.3, *) {
      // The inner display's landscape axis corresponds to an upright cover.
      XCUIDevice.shared.orientation = .portrait
      hinge.angle = .pi
    } else {
      print("DUO: open in landscape")
      fflush(stdout)
    }
    XCTAssertTrue(waitFor {
      let window = self.app.windows.firstMatch
      return window.exists && window.frame.width > window.frame.height
    })
  }

  private func close(_ hinge: XCUIHinge) {
    if #available(iOS 27.3, *) {
      hinge.angle = 0
      XCUIDevice.shared.orientation = .portrait
    } else {
      print("DUO: close")
      fflush(stdout)
    }
    let closed = app.staticTexts.matching(
      NSPredicate(format: "label BEGINSWITH %@", "Hinge: closed")).firstMatch
    XCTAssertTrue(closed.waitForExistence(timeout: 30))
  }

  func testHorizontalStatusRowAcrossDisplays() throws {
    continueAfterFailure = false
    guard let hinge = XCUIDevice.shared.hinge else { throw XCTSkip("Choose an iPhone Duo simulator") }
    app.launchArguments.append("-GlassHorizontalToolbar")
    app.launch()
    XCTAssertTrue(app.staticTexts["History visits: 0"].waitForExistence(timeout: 25))
    checkBar(vertical: true, name: "cover-before-toolbar")
    app.buttons["duo-history"].tap()
    XCTAssertTrue(app.staticTexts["History visits: 1"].waitForExistence(timeout: 10))
    openInLandscape(hinge)
    checkBar(vertical: false, name: "landscape-horizontal")
    XCTAssertTrue(app.staticTexts["Placement: bottom"].exists)
    app.buttons["Library"].tap()
    XCTAssertTrue(app.staticTexts["Library"].waitForExistence(timeout: 10))
    app.buttons["duo-theme"].tap()
    let light = app.buttons["light"]
    XCTAssertTrue(light.waitForExistence(timeout: 10))
    light.tap()
    XCTAssertTrue(app.staticTexts["Appearance: light"].waitForExistence(timeout: 10))
    checkSearch(keeping: "Library")
    close(hinge)
    checkBar(vertical: true, name: "cover-after-toolbar")
    XCTAssertTrue(app.staticTexts["History visits: 1"].exists)
    XCTAssertTrue(app.staticTexts["Appearance: light"].exists)
    XCTAssertTrue(app.buttons["Library"].isSelected)
  }

  private func checkSearch(keeping tab: String) {
    app.buttons["Search"].tap()
    let cancel = app.buttons["Cancel"]
    XCTAssertTrue(cancel.waitForExistence(timeout: 10))
    // On a display switch, some Flutter accessibility ancestors still report
    // the cover bounds. Tap the actual button center in the current window.
    let window = app.windows.firstMatch
    let frame = window.frame, button = cancel.frame
    XCTAssertFalse(button.isEmpty)
    XCTAssertTrue(frame.contains(button))
    window.coordinate(withNormalizedOffset: .zero)
      .withOffset(CGVector(dx: button.midX - frame.minX, dy: button.midY - frame.minY))
      .tap()
    XCTAssertTrue(cancel.waitForNonExistence(timeout: 10))
    XCTAssertTrue(waitFor { self.app.buttons[tab].isSelected })
  }

  func testNativeTabsAcrossDisplays() throws {
    continueAfterFailure = false
    let device = XCUIDevice.shared
    guard let hinge = device.hinge else { throw XCTSkip("Choose an iPhone Duo simulator") }
    app.launch()
    XCTAssertTrue(app.staticTexts["History visits: 0"].waitForExistence(timeout: 25))
    checkBar(vertical: true, name: "cover")
    checkSearch(keeping: "Explore")
    app.buttons["duo-history"].tap()
    XCTAssertTrue(app.staticTexts["History visits: 1"].waitForExistence(timeout: 10))
    app.buttons["Profile"].tap()
    XCTAssertTrue(app.staticTexts["Profile"].waitForExistence(timeout: 10))
    let note = app.textFields.firstMatch
    note.tap()
    note.typeText("Keep this draft\n")
    XCTAssertTrue(waitFor { note.value as? String == "Keep this draft" })

    openInLandscape(hinge)
    checkBar(vertical: true, name: "inner-landscape")
    XCTAssertTrue(app.staticTexts["Profile"].exists)
    XCTAssertTrue(app.buttons["Profile"].isSelected)
    XCTAssertEqual(note.value as? String, "Keep this draft")
    app.buttons["Library"].tap()
    XCTAssertTrue(app.staticTexts["Library"].waitForExistence(timeout: 10))

    if #available(iOS 27.3, *) {
      hinge.angle = .pi * 13 / 18
    } else {
      print("DUO: fold halfway")
      fflush(stdout)
    }
    XCTAssertTrue(app.staticTexts["Panes: 2"].waitForExistence(timeout: 30))
    XCTAssertTrue(app.staticTexts.matching(
      NSPredicate(format: "label BEGINSWITH %@", "Hinge: partiallyOpen")).firstMatch.exists)
    checkBar(vertical: true, name: "book")
    app.buttons["duo-alert"].tap()
    let done = app.buttons["Done"]
    XCTAssertTrue(done.waitForExistence(timeout: 10))
    XCTAssertLessThan(done.frame.maxX, app.windows.firstMatch.frame.midX)
    done.tap()
    XCTAssertTrue(done.waitForNonExistence(timeout: 10))

    if #available(iOS 27.3, *) {
      device.orientation = .landscapeLeft
    } else {
      print("DUO: rotate to portrait")
      fflush(stdout)
    }
    XCTAssertTrue(waitFor {
      let window = self.app.windows.firstMatch
      return window.exists && window.frame.height > window.frame.width
    })
    XCTAssertTrue(app.staticTexts["Panes: 2"].waitForExistence(timeout: 15))
    checkBar(vertical: false, name: "tabletop")
    if #available(iOS 27.3, *) {
      hinge.angle = .pi
    } else {
      print("DUO: unfold in portrait")
      fflush(stdout)
    }
    XCTAssertTrue(app.staticTexts["Panes: 1"].waitForExistence(timeout: 30))
    checkBar(vertical: false, name: "inner-portrait")
    XCTAssertTrue(app.staticTexts["Library"].exists)
    XCTAssertTrue(app.buttons["Library"].isSelected)
    XCTAssertEqual(note.value as? String, "Keep this draft")
    checkSearch(keeping: "Library")
    XCTAssertEqual(note.value as? String, "Keep this draft")
    app.buttons["duo-history"].tap()
    XCTAssertTrue(app.staticTexts["History visits: 2"].waitForExistence(timeout: 10))
    app.buttons["duo-theme"].tap()
    let system = app.buttons["system"]
    XCTAssertTrue(system.waitForExistence(timeout: 10))
    system.tap()
    XCTAssertTrue(system.waitForNonExistence(timeout: 10))
    app.buttons["Explore"].tap()
    XCTAssertTrue(app.staticTexts["Explore"].waitForExistence(timeout: 10))
    close(hinge)
    checkBar(vertical: true, name: "cover-restored")
    XCTAssertTrue(app.staticTexts["Explore"].exists)
    XCTAssertTrue(app.buttons["Explore"].isSelected)
    XCTAssertEqual(note.value as? String, "Keep this draft")
    XCTAssertTrue(app.staticTexts["History visits: 2"].exists)
    let theme = app.buttons["duo-theme"]
    theme.tap()
    let light = app.buttons["light"]
    XCTAssertTrue(light.waitForExistence(timeout: 10))
    let item = light.frame
    let target = app.windows.firstMatch.coordinate(withNormalizedOffset: .zero)
      .withOffset(CGVector(dx: item.midX, dy: item.midY))
    app.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.85)).tap()
    XCTAssertTrue(light.waitForNonExistence(timeout: 10))
    XCTAssertTrue(app.staticTexts["Appearance: system"].exists)
    // Use the menu item's window coordinates after the menu has disappeared.
    theme.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
      .press(forDuration: 0.7, thenDragTo: target, withVelocity: .slow, thenHoldForDuration: 0.25)
    XCTAssertTrue(app.staticTexts["Appearance: light"].waitForExistence(timeout: 10))
    theme.tap()
    let dark = app.buttons["dark"]
    XCTAssertTrue(dark.waitForExistence(timeout: 10))
    dark.tap()
    XCTAssertTrue(app.staticTexts["Appearance: dark"].waitForExistence(timeout: 10))
    checkBar(vertical: true, name: "cover-dark")
    XCTAssertTrue(app.buttons["Explore"].isSelected)
    XCTAssertEqual(note.value as? String, "Keep this draft")

    // The search sheet hides the native tabs. Pick a filtered result, then
    // verify that the restored native selection matches the Flutter page.
    app.buttons["Search"].tap()
    let query = app.textFields["Find a section"]
    XCTAssertTrue(query.waitForExistence(timeout: 10))
    XCTAssertTrue(app.buttons["Today"].exists)
    query.tap()
    query.typeText("lib")
    XCTAssertTrue(app.buttons["Today"].waitForNonExistence(timeout: 10))
    let result = app.buttons["Library"]
    XCTAssertTrue(waitFor { result.exists && result.isHittable })
    XCTAssertFalse(result.isSelected)
    result.tap()
    XCTAssertTrue(app.buttons["Cancel"].waitForNonExistence(timeout: 10))
    XCTAssertTrue(app.staticTexts["Library"].waitForExistence(timeout: 10))
    XCTAssertTrue(waitFor { self.app.buttons["Library"].isSelected })
    XCTAssertEqual(note.value as? String, "Keep this draft")
  }
}
#endif
