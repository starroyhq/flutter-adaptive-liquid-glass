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
      first.exists && last.exists && history.exists &&
        first.isHittable && last.isHittable && history.isHittable &&
        (vertical ? first.frame.maxY <= last.frame.minY : first.frame.maxX <= last.frame.minX)
    }, "Missing or misplaced system controls in \(name)")
    let frame = app.windows.firstMatch.frame
    let content = app.scrollViews.firstMatch.frame
    print("DUO: \(name) window=\(frame) first=\(first.frame) last=\(last.frame) history=\(history.frame)")
    if vertical {
      XCTAssertEqual(first.frame.midX, last.frame.midX, accuracy: 2)
      XCTAssertEqual(first.frame.midX, history.frame.midX, accuracy: 6)
      XCTAssertLessThan(history.frame.maxY, first.frame.minY)
      XCTAssertGreaterThan(last.frame.midY, frame.maxY - 110)
      XCTAssertLessThanOrEqual(content.maxX, first.frame.minX)
      if name == "book" {
        XCTAssertLessThan(content.maxX, frame.midX, "The editor must stay clear of the fold")
      } else {
        XCTAssertGreaterThan(content.width, frame.width - 120,
                             "Avoid reserving the system side inset twice")
      }
    } else {
      XCTAssertEqual(first.frame.midY, last.frame.midY, accuracy: 2)
      XCTAssertGreaterThan(first.frame.midY, frame.maxY - 110)
      XCTAssertEqual(content.width, frame.width, accuracy: 1,
                     "A portrait window must not retain the side inset")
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
      hinge.angle = .pi
      device.orientation = .landscapeLeft
    } else {
      print("DUO: rotate to portrait")
      fflush(stdout)
    }
    XCTAssertTrue(waitFor {
      let window = self.app.windows.firstMatch
      return window.exists && window.frame.height > window.frame.width
    })
    checkBar(vertical: false, name: "inner-portrait")
    XCTAssertTrue(app.staticTexts["Library"].exists)
    app.buttons["Explore"].tap()
    XCTAssertTrue(app.staticTexts["Explore"].waitForExistence(timeout: 10))
    if #available(iOS 27.3, *) {
      hinge.angle = 0
      device.orientation = .portrait
    } else {
      print("DUO: close")
      fflush(stdout)
    }
    checkBar(vertical: true, name: "cover-restored")
    XCTAssertTrue(app.staticTexts["Explore"].exists)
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
