import Flutter
import UIKit
import XCTest
@testable import flutter_adaptive_liquid_glass

/// XCUITest waits for UI idleness between taps. Hold the dismissal completion
/// here so a delayed selection cannot pass just because the animation ended.
final class MenuDeliveryTests: XCTestCase {
  private let items: [[String: Any]] = [
    ["id": 1, "label": "Unavailable", "enabled": false],
    ["id": 2, "label": "More", "children": [["id": 3, "label": "Cold brew"]]],
  ]

  @MainActor
  private func activeWindow() throws -> UIWindow {
    try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
      .first { $0.activationState == .foregroundActive }?.keyWindow)
  }

  @MainActor
  private func withButton(_ exercise: (UIButton, MenuMessenger, UIView) throws -> Void) throws {
    let messenger = MenuMessenger()
    let capsule = AdaptiveLiquidGlassCapsuleFactory(messenger: messenger).create(
      withFrame: CGRect(x: 0, y: 0, width: 160, height: 48), viewIdentifier: 1,
      arguments: [
        "items": [["id": "brew", "label": "Method"]], "menuEnabled": true,
        "menu": ["revision": 7, "items": items],
      ])
    let window = try activeWindow()
    let view = capsule.view()
    window.addSubview(view)
    defer { view.removeFromSuperview() }
    let stack = try XCTUnwrap(view.subviews.first { $0 is UIStackView } as? UIStackView)
    let button = try XCTUnwrap(stack.arrangedSubviews.first as? UIButton)
    try withExtendedLifetime(capsule) { try exercise(button, messenger, view) }
  }

  @MainActor
  func testButtonCommitsBeforeDismissalInEitherCallbackOrder() throws {
    try withButton { button, messenger, _ in
      let interaction = try XCTUnwrap(button.contextMenuInteraction)
      let disabled = try XCTUnwrap(button.menu?.children.first as? UIAction)
      let submenu = try XCTUnwrap(button.menu?.children.last as? UIMenu)
      let action = try XCTUnwrap(submenu.children.first as? UIAction)
      for (index, endFirst) in [true, false].enumerated() {
        let configuration = UIContextMenuConfiguration()
        let dismissal = HeldMenuDismissal()
        button.contextMenuInteraction(interaction, willDisplayMenuFor: configuration, animator: nil)
        button.sendAction(disabled)
        XCTAssertEqual(messenger.calls.count, index)
        if endFirst {
          button.contextMenuInteraction(interaction, willEndFor: configuration, animator: dismissal)
        }
        button.sendAction(action)
        // A separate Save action can read the value at this point.
        XCTAssertEqual(messenger.calls.count, index + 1)
        XCTAssertEqual(messenger.calls.last?.method, "menuSelected")
        let args = messenger.calls.last?.arguments as? [String: Any]
        XCTAssertEqual(args?["itemId"] as? Int, 3)
        XCTAssertEqual(args?["revision"] as? Int, 7)
        XCTAssertEqual(args?["sequence"] as? Int, index + 1)
        if !endFirst {
          button.contextMenuInteraction(interaction, willEndFor: configuration, animator: dismissal)
        }
        button.sendAction(action)
        dismissal.complete()
        XCTAssertEqual(messenger.calls.count, index + 1)
      }
    }
  }

  @MainActor
  func testDetachedButtonIgnoresQueuedSelectionAndDismissal() throws {
    try withButton { button, messenger, view in
      let interaction = try XCTUnwrap(button.contextMenuInteraction)
      let submenu = try XCTUnwrap(button.menu?.children.last as? UIMenu)
      let action = try XCTUnwrap(submenu.children.first as? UIAction)
      let configuration = UIContextMenuConfiguration()
      let dismissal = HeldMenuDismissal()
      button.contextMenuInteraction(interaction, willDisplayMenuFor: configuration, animator: nil)
      button.contextMenuInteraction(interaction, willEndFor: configuration, animator: dismissal)
      view.removeFromSuperview()
      XCTAssertNil(button.window)
      button.sendAction(action)
      dismissal.complete()
      XCTAssertTrue(messenger.calls.isEmpty)
    }
  }

  @MainActor
  func testOnlyCurrentUnselectedMenuCancelsAtDismissal() throws {
    try withButton { button, messenger, _ in
      let interaction = try XCTUnwrap(button.contextMenuInteraction)
      @MainActor func dismiss() -> HeldMenuDismissal {
        let configuration = UIContextMenuConfiguration()
        let dismissal = HeldMenuDismissal()
        button.contextMenuInteraction(interaction, willDisplayMenuFor: configuration, animator: nil)
        button.contextMenuInteraction(interaction, willEndFor: configuration, animator: dismissal)
        return dismissal
      }
      let first = dismiss()
      let reopened = dismiss()
      first.complete()
      XCTAssertTrue(messenger.calls.isEmpty)
      reopened.complete()
      XCTAssertEqual(messenger.calls.map(\.method), ["menuCanceled"])
    }
  }

  @MainActor
  private func withImperativeMenu(
    _ exercise: (AdaptiveLiquidGlassMenuPresenter, UIView, UIButton, UIAction, HeldMenuDismissal,
                 () -> [Int?]) throws -> Void
  ) throws {
    guard #available(iOS 17.4, *) else { throw XCTSkip("Requires UIButton.performPrimaryAction") }
    let presenter = AdaptiveLiquidGlassMenuPresenter()
    let window = try activeWindow()
    let view = UIView(frame: window.bounds)
    window.addSubview(view)
    defer { view.removeFromSuperview() }
    var results: [Int?] = []
    presenter.show(arguments: [
      "requestId": 1, "anchor": [10.0, 120.0, 160.0, 48.0], "items": items,
    ], in: view) { value in
      XCTAssertTrue(value == nil || value is Int)
      results.append(value as? Int)
    }
    let button = try XCTUnwrap(view.subviews.first as? UIButton)
    let interaction = try XCTUnwrap(button.contextMenuInteraction)
    let submenu = try XCTUnwrap(button.menu?.children.last as? UIMenu)
    let action = try XCTUnwrap(submenu.children.first as? UIAction)
    let configuration = UIContextMenuConfiguration()
    let dismissal = HeldMenuDismissal()
    button.contextMenuInteraction(interaction, willDisplayMenuFor: configuration, animator: nil)
    button.contextMenuInteraction(interaction, willEndFor: configuration, animator: dismissal)
    try exercise(presenter, view, button, action, dismissal, { results })
  }

  @MainActor
  func testImperativeMenuRepliesBeforeRemovingItsAnchor() throws {
    try withImperativeMenu { presenter, view, button, action, dismissal, results in
      button.sendAction(action)
      XCTAssertEqual(results(), [3])
      XCTAssertTrue(button.superview === view)
      XCTAssertFalse(button.point(inside: CGPoint(x: 40, y: 20), with: nil))
      button.sendAction(action)
      dismissal.complete()
      XCTAssertNil(button.superview)
      presenter.cancel(requestID: 1)
      XCTAssertEqual(results(), [3])
    }
  }

  @MainActor
  func testImperativeMenuCancelsOnlyAtDismissalWithoutAChoice() throws {
    try withImperativeMenu { presenter, _, button, action, dismissal, results in
      presenter.cancel(requestID: 2)
      XCTAssertTrue(results().isEmpty)
      XCTAssertNotNil(button.superview)
      dismissal.complete()
      XCTAssertEqual(results(), [nil])
      XCTAssertNil(button.superview)
      button.sendAction(action)
      presenter.cancel(requestID: 1)
      XCTAssertEqual(results(), [nil])
    }
  }

  @MainActor
  func testReplacingCommittedMenuIgnoresPreviousCompletion() throws {
    try withImperativeMenu { presenter, view, button, action, dismissal, results in
      button.sendAction(action)
      var cancelled = 0
      presenter.show(arguments: [
        "requestId": 2, "anchor": [10.0, 120.0, 160.0, 48.0], "items": items,
      ], in: view) { value in
        XCTAssertNil(value)
        cancelled += 1
      }
      let reopened = try XCTUnwrap(view.subviews.first as? UIButton)
      XCTAssertNil(button.superview)
      XCTAssertFalse(reopened === button)
      dismissal.complete()
      presenter.cancel(requestID: 1)
      XCTAssertTrue(reopened.superview === view)
      XCTAssertEqual(cancelled, 0)
      presenter.cancel(requestID: 2)
      XCTAssertNil(reopened.superview)
      XCTAssertEqual(cancelled, 1)
      XCTAssertEqual(results(), [3])
    }
  }
}

private final class HeldMenuDismissal: NSObject, UIContextMenuInteractionAnimating {
  var previewViewController: UIViewController? { nil }
  private var completions: [() -> Void] = []
  func addAnimations(_ animations: @escaping () -> Void) {}
  func addCompletion(_ completion: @escaping () -> Void) { completions.append(completion) }
  func complete() { completions.forEach { $0() } }
}

private final class MenuMessenger: NSObject, FlutterBinaryMessenger {
  var calls: [FlutterMethodCall] = []
  func send(onChannel channel: String, message: Data?) {
    if let message { calls.append(FlutterStandardMethodCodec.sharedInstance().decodeMethodCall(message)) }
  }
  func send(onChannel channel: String, message: Data?, binaryReply callback: FlutterBinaryReply?) {
    send(onChannel: channel, message: message)
  }
  func setMessageHandlerOnChannel(_ channel: String, binaryMessageHandler handler: FlutterBinaryMessageHandler?)
    -> FlutterBinaryMessengerConnection { 1 }
  func cleanUpConnection(_ connection: FlutterBinaryMessengerConnection) {}
}
