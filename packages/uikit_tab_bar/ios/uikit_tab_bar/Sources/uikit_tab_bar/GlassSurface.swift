import Flutter
import UIKit

/// A piece of Apple's real Liquid Glass (iOS 26+) with nothing in it: Dart
/// puts its own content on top. Used behind the app's buttons, search fields
/// and glass pills.
final class GlassSurfaceFactory: NSObject, FlutterPlatformViewFactory {
  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?)
    -> FlutterPlatformView
  {
    if #available(iOS 26.0, *) {
      return GlassSurfacePlatformView(frame: frame, args: args as? [String: Any] ?? [:])
    }
    // Dart only creates the view on iOS 26+; stay harmless otherwise.
    return EmptyPlatformView()
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }
}

@available(iOS 26.0, *)
final class GlassSurfaceView: UIVisualEffectView {
  /// Corner radius; larger than half the height makes a capsule.
  var radius: CGFloat = 999

  override func layoutSubviews() {
    super.layoutSubviews()
    layer.cornerRadius = min(radius, min(bounds.width, bounds.height) / 2)
    layer.cornerCurve = .continuous
    clipsToBounds = true
  }
}

@available(iOS 26.0, *)
final class GlassSurfacePlatformView: NSObject, FlutterPlatformView {
  private let glass = GlassSurfaceView(effect: nil)

  init(frame: CGRect, args: [String: Any]) {
    super.init()
    let effect = UIGlassEffect(style: .regular)
    if let argb = args["tint"] as? Int {
      let v = UInt32(truncatingIfNeeded: argb)
      effect.tintColor = UIColor(
        red: CGFloat((v >> 16) & 0xFF) / 255,
        green: CGFloat((v >> 8) & 0xFF) / 255,
        blue: CGFloat(v & 0xFF) / 255,
        alpha: CGFloat((v >> 24) & 0xFF) / 255)
    }
    effect.isInteractive = (args["interactive"] as? Bool) ?? false
    glass.effect = effect
    glass.radius = CGFloat((args["radius"] as? Double) ?? 999)
    if (args["dark"] as? Bool) == true { glass.overrideUserInterfaceStyle = .dark }
    glass.frame = frame
  }

  func view() -> UIView { glass }
}
