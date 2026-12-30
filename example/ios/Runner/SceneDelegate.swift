import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {

}

/// Optional example of a regular-width toolbar. Leave compact windows,
/// including the cover, under UIKit's automatic placement policy.
final class ExampleFlutterViewController: FlutterViewController {
  #if canImport(UIKit, _version: 9127.0.85)  // iOS 27.1 SDK
    private let horizontalToolbar = ProcessInfo.processInfo.arguments.contains(
      "-GlassHorizontalToolbar")

    override func viewDidLoad() {
      super.viewDidLoad()
      if #available(iOS 27.1, *), horizontalToolbar {
        registerForTraitChanges([UITraitHorizontalSizeClass.self]) {
          (host: ExampleFlutterViewController, _: UITraitCollection) in
          host.setNeedsUpdateOfVerticalBarConfiguration()
        }
      }
    }

    @available(iOS 27.1, *)
    override var preferredVerticalBarBehavior: UIVerticalBarBehavior {
      if horizontalToolbar, traitCollection.userInterfaceIdiom == .phone,
        traitCollection.horizontalSizeClass == .regular
      {
        return .disabled
      }
      return super.preferredVerticalBarBehavior
    }
  #endif
}
