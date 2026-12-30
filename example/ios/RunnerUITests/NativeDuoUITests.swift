// Build only for the Duo example. Xcode 27.3 provides XCUIHinge. On older
// simulator runtimes use the Device Hub pose controls at the printed steps.
#if GLASS_DUO_HINGE && targetEnvironment(simulator)
import XCTest

@MainActor
final class NativeDuoUITests: XCTestCase {
  private let app = XCUIApplication()

  private func capture(_ name: String) {
    let attachment = XCTAttachment(screenshot: app.screenshot())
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
    XCTAssertTrue(waitFor {
      guard first.exists, last.exists, history.exists else { return false }
      let window = self.app.windows.firstMatch.frame
      let controls = [first, last, history]
      guard controls.allSatisfy({ !$0.frame.isEmpty && window.intersects($0.frame) }),
        vertical ? first.frame.maxY <= last.frame.minY : first.frame.maxX <= last.frame.minX
      else { return false }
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
    if vertical {
      XCTAssertEqual(first.frame.midX, last.frame.midX, accuracy: 2)
      XCTAssertEqual(first.frame.midX, history.frame.midX, accuracy: 6)
      XCTAssertLessThan(history.frame.maxY, first.frame.minY)
      XCTAssertGreaterThan(last.frame.midY, frame.maxY - 110)
      XCTAssertLessThanOrEqual(content.maxX, first.frame.minX)
      if name == "book" {
        XCTAssertLessThan(content.maxX, frame.midX, "The editor must stay clear of the fold")
        XCTAssertGreaterThan(app.staticTexts["Panes: 2"].frame.minX, frame.midX)
      } else {
        XCTAssertGreaterThan(content.width, frame.width - 120,
                             "Avoid reserving the system side inset twice")
      }
    } else {
      XCTAssertEqual(first.frame.midY, last.frame.midY, accuracy: 2)
      XCTAssertGreaterThan(first.frame.midY, frame.maxY - 110)
      XCTAssertEqual(content.width, frame.width, accuracy: 1,
                     "A portrait window must not retain the side inset")
      if name == "tabletop" {
        XCTAssertLessThan(content.maxY, frame.midY, "The editor must stay above the fold")
        XCTAssertGreaterThan(app.staticTexts["Panes: 2"].frame.minY, frame.midY)
      } else {
        XCTAssertGreaterThan(content.height, frame.height / 2, "Release the fold on unfolding")
      }
    }
    capture(name)
  }

  func testNativeTabsAcrossDisplays() throws {
    continueAfterFailure = false
    let device = XCUIDevice.shared
    guard let hinge = device.hinge else { throw XCTSkip("Choose an iPhone Duo simulator") }
    app.launch()
    XCTAssertTrue(app.staticTexts["History visits: 0"].waitForExistence(timeout: 25))
    checkBar(vertical: true, name: "cover")
    app.buttons["duo-history"].tap()
    XCTAssertTrue(app.staticTexts["History visits: 1"].waitForExistence(timeout: 10))
    app.buttons["Profile"].tap()
    XCTAssertTrue(app.staticTexts["Profile"].waitForExistence(timeout: 10))
    let note = app.textFields.firstMatch
    note.tap()
    note.typeText("Keep this draft\n")
    XCTAssertTrue(waitFor { note.value as? String == "Keep this draft" })

    if #available(iOS 27.3, *) {
      // The inner display's landscape axis corresponds to an upright cover.
      device.orientation = .portrait
      hinge.angle = .pi
    } else {
      print("DUO: open in landscape")
      fflush(stdout)
    }
    let landscape = waitFor {
      let window = self.app.windows.firstMatch
      return window.exists && window.frame.width > window.frame.height
    }
    XCTAssertTrue(landscape)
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
    app.buttons["Explore"].tap()
    XCTAssertTrue(app.staticTexts["Explore"].waitForExistence(timeout: 10))
    if #available(iOS 27.3, *) {
      hinge.angle = 0
      device.orientation = .portrait
    } else {
      print("DUO: close")
      fflush(stdout)
    }
    let closed = app.staticTexts.matching(
      NSPredicate(format: "label BEGINSWITH %@", "Hinge: closed")).firstMatch
    XCTAssertTrue(closed.waitForExistence(timeout: 30))
    checkBar(vertical: true, name: "cover-restored")
    XCTAssertTrue(app.staticTexts["Explore"].exists)
    XCTAssertTrue(app.buttons["Explore"].isSelected)
    XCTAssertEqual(note.value as? String, "Keep this draft")
    XCTAssertTrue(app.staticTexts["History visits: 1"].exists)
    app.buttons["duo-theme"].tap()
    let dark = app.buttons["dark"]
    XCTAssertTrue(dark.waitForExistence(timeout: 10))
    dark.tap()
    XCTAssertTrue(app.staticTexts["Appearance: dark"].waitForExistence(timeout: 10))
    checkBar(vertical: true, name: "cover-dark")
  }
}
#endif
