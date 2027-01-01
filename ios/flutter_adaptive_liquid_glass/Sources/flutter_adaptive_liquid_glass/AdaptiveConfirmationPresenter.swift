import Flutter
import UIKit

/// Keep UIKit in charge of the entire plain-text alert.
/// Resolve a choice by its original index, never the visual order or label.
final class AdaptiveConfirmationPresenter {
  private final class Request {
    let id: Int
    let alert: UIAlertController
    var reply: FlutterResult?

    init(id: Int, alert: UIAlertController, reply: @escaping FlutterResult) {
      self.id = id
      self.alert = alert
      self.reply = reply
    }
  }

  private var active: Request?
  private func finish(_ request: Request, _ value: Int?) {
    guard active === request else { return }
    let reply = request.reply
    request.reply = nil
    active = nil
    reply?(value)
  }

  func present(_ arguments: Any?, from owner: UIViewController?, reply: @escaping FlutterResult) {
    // Only attempt a presentation in the requesting engine's foreground scene.
    // A nil result is an explicit rejection before presentation, so Dart can draw.
    guard #available(iOS 26.0, *),
          active == nil, let owner,
          let window = owner.viewIfLoaded?.window,
          window.windowScene?.activationState == .foregroundActive,
          !owner.isBeingDismissed, owner.presentedViewController == nil,
          let config = arguments as? [String: Any],
          config["highContrast"] as? Bool != true || owner.traitCollection.accessibilityContrast == .high,
          let id = config["id"] as? Int,
          let actions = config["actions"] as? [[String: Any]], !actions.isEmpty,
          actions.filter({ $0["cancel"] as? Bool == true }).count <= 1 else {
      reply(nil)
      return
    }
    let sheet = config["actionSheet"] as? Bool == true
    if sheet {
      // With the iOS 26 design an unanchored action sheet is centered on
      // both iPhone and iPad. Older iPad presentations require a source.
      let idiom = owner.traitCollection.userInterfaceIdiom
      let compatibility = Bundle.main.object(forInfoDictionaryKey:
        "UIDesignRequiresCompatibility") as? Bool == true
      guard idiom == .phone || (idiom == .pad && !compatibility),
            actions.contains(where: {
              // UIKit reports outside dismissal through this action.
              $0["cancel"] as? Bool == true && $0["enabled"] as? Bool == true
            }) else {
        reply(nil)
        return
      }
    }
    let alert = UIAlertController(
      title: config["title"] as? String, message: config["message"] as? String,
      preferredStyle: sheet ? .actionSheet : .alert)
    let request = Request(id: id, alert: alert, reply: reply)
    alert.overrideUserInterfaceStyle = config["dark"] as? Bool == true ? .dark : .light
    let preferred = config["preferred"] as? Int
    for (index, item) in actions.enumerated() {
      guard let label = item["label"] as? String, !label.isEmpty else {
        reply(nil)
        return
      }
      let cancel = item["cancel"] as? Bool == true
      let destructive = item["destructive"] as? Bool == true
      let style: UIAlertAction.Style = cancel ? .cancel : (destructive ? .destructive : .default)
      let action = UIAlertAction(title: label, style: style) { [weak self, weak request] _ in
        guard let request else { return }
        self?.finish(request, index)
      }
      action.isEnabled = item["enabled"] as? Bool == true
      alert.addAction(action)
      if !sheet, preferred == index, style == .default, action.isEnabled {
        alert.preferredAction = action
      }
    }
    active = request
    let animated = !(UIAccessibility.isReduceMotionEnabled || config["reduceMotion"] as? Bool == true)
    owner.present(alert, animated: animated)
    // UIKit owns this alert's presentation delegate. Only action callbacks
    // and the originating Flutter route are allowed to finish the request.
    if alert.presentingViewController == nil { finish(request, nil) }
  }

  func cancel(_ id: Int?) {
    guard let request = active, id == request.id else { return }
    request.alert.dismiss(animated: false)
    finish(request, -1)
  }
}
