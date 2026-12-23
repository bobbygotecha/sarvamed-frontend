import Flutter
import UIKit
import VisionKit

/// Apple's own alerts, action sheets and pull-down menus, opened from Dart.
/// Each opens in its own window above the app, so none of them moves with a
/// page transition.
///
/// Channel `uikit_tab_bar/dialogs`:
/// - `alert` {title, message, actions:[{t, style}]} -> index tapped
/// - `sheet` {title?, message?, actions:[{t, style}], cancel, x, y} -> index, or -1 for cancel
/// - `menu`  {title?, items:[{t, on?, destructive?}], x, y} -> index, -1 when
///   closed without a choice, -2 when the menu could not be shown (Dart then
///   falls back to its own sheet)
/// - `scan`  {max} -> [{path, size}] pages from Apple's document scanner,
///   [] when cancelled, nil when the phone can't scan
/// `style` is "default", "cancel" or "destructive".
enum NativeDialogs {
  static var channel: FlutterMethodChannel?

  static func register(messenger: FlutterBinaryMessenger) {
    let ch = FlutterMethodChannel(name: "uikit_tab_bar/dialogs", binaryMessenger: messenger)
    ch.setMethodCallHandler { call, result in
      let a = call.arguments as? [String: Any] ?? [:]
      DispatchQueue.main.async {
        switch call.method {
        case "alert": alert(a, result)
        case "sheet": sheet(a, result)
        case "menu": menu(a, result)
        case "scan": scan(a, result)
        default: result(FlutterMethodNotImplemented)
        }
      }
    }
    channel = ch
  }

  // MARK: - helpers

  private static func window() -> UIWindow? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let wins = scenes.flatMap { $0.windows }
    return wins.first(where: { $0.isKeyWindow }) ?? wins.first
  }

  private static func top() -> UIViewController? {
    var vc = window()?.rootViewController
    while let p = vc?.presentedViewController, !p.isBeingDismissed { vc = p }
    return vc
  }

  private static func style(_ s: Any?) -> UIAlertAction.Style {
    switch s as? String {
    case "cancel": return .cancel
    case "destructive": return .destructive
    default: return .default
    }
  }

  private static func point(_ a: [String: Any], in view: UIView) -> CGRect {
    let x = (a["x"] as? Double).map { CGFloat($0) } ?? view.bounds.midX
    let y = (a["y"] as? Double).map { CGFloat($0) } ?? view.bounds.maxY - 120
    return CGRect(x: x - 22, y: y - 22, width: 44, height: 44)
  }

  // MARK: - alert

  private static func alert(_ a: [String: Any], _ result: @escaping FlutterResult) {
    guard let vc = top() else { return result(-1) }
    let ac = UIAlertController(
      title: a["title"] as? String, message: a["message"] as? String, preferredStyle: .alert)
    let list = a["actions"] as? [[String: Any]] ?? []
    var done = false
    for (i, item) in list.enumerated() {
      let act = UIAlertAction(title: item["t"] as? String, style: style(item["style"])) { _ in
        if done { return }
        done = true
        result(i)
      }
      ac.addAction(act)
      if (item["preferred"] as? Bool) == true { ac.preferredAction = act }
    }
    vc.present(ac, animated: true)
  }

  // MARK: - action sheet

  private static func sheet(_ a: [String: Any], _ result: @escaping FlutterResult) {
    guard let vc = top() else { return result(-2) }
    let title = a["title"] as? String
    let message = a["message"] as? String
    let ac = UIAlertController(
      title: (title?.isEmpty ?? true) ? nil : title,
      message: (message?.isEmpty ?? true) ? nil : message,
      preferredStyle: .actionSheet)
    var done = false
    func finish(_ i: Int) {
      if done { return }
      done = true
      result(i)
    }
    for (i, item) in (a["actions"] as? [[String: Any]] ?? []).enumerated() {
      ac.addAction(UIAlertAction(title: item["t"] as? String, style: style(item["style"])) { _ in finish(i) })
    }
    ac.addAction(UIAlertAction(title: a["cancel"] as? String ?? "Cancel", style: .cancel) { _ in finish(-1) })
    if let pop = ac.popoverPresentationController, let v = vc.view {
      pop.sourceView = v
      pop.sourceRect = point(a, in: v)
    }
    vc.present(ac, animated: true)
  }

  // MARK: - pull-down menu

  private static var live: MenuAnchor?

  private static func menu(_ a: [String: Any], _ result: @escaping FlutterResult) {
    guard #available(iOS 17.4, *), let root = window()?.rootViewController?.view else {
      return result(-2)
    }
    live?.removeFromSuperview()
    var done = false
    let b = MenuAnchor(frame: point(a, in: root))
    func finish(_ i: Int) {
      if done { return }
      done = true
      b.removeFromSuperview()
      if live === b { live = nil }
      result(i)
    }
    var actions: [UIMenuElement] = []
    for (i, item) in (a["items"] as? [[String: Any]] ?? []).enumerated() {
      var attrs: UIMenuElement.Attributes = []
      if (item["destructive"] as? Bool) == true { attrs.insert(.destructive) }
      actions.append(
        UIAction(
          title: item["t"] as? String ?? "", attributes: attrs,
          state: (item["on"] as? Bool) == true ? .on : .off
        ) { _ in finish(i) })
    }
    b.menu = UIMenu(title: a["title"] as? String ?? "", options: .singleSelection, children: actions)
    b.showsMenuAsPrimaryAction = true
    b.backgroundColor = .clear
    var shown = false
    b.onShow = { shown = true }
    // The menu closes before its action runs; give the action a moment.
    b.onEnd = { DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { finish(-1) } }
    root.addSubview(b)
    live = b
    b.performPrimaryAction()
    // No menu on screen: Dart shows its own sheet instead.
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
      if !shown { finish(-2) }
    }
  }
}

extension NativeDialogs {
  // MARK: - document scanner

  private static var scanner: ScanDelegate?

  static func scan(_ a: [String: Any], _ result: @escaping FlutterResult) {
    guard VNDocumentCameraViewController.isSupported, let vc = topController() else { return result(nil) }
    let max = a["max"] as? Int ?? 10
    let d = ScanDelegate(max: max) { pages in
      scanner = nil
      result(pages)
    }
    scanner = d
    let cam = VNDocumentCameraViewController()
    cam.delegate = d
    // Over the app, not .fullScreen: a full-screen modal takes the app's view
    // out of the window, and the glass bar's buttons don't take taps again
    // when it comes back.
    cam.modalPresentationStyle = .overFullScreen
    vc.present(cam, animated: true)
  }

  static func topController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let wins = scenes.flatMap { $0.windows }
    var vc = (wins.first(where: { $0.isKeyWindow }) ?? wins.first)?.rootViewController
    while let p = vc?.presentedViewController, !p.isBeingDismissed { vc = p }
    return vc
  }
}

/// Saves each scanned page as a JPEG in the temporary folder.
final class ScanDelegate: NSObject, VNDocumentCameraViewControllerDelegate {
  private let max: Int
  private let done: (Any?) -> Void
  private var finished = false

  init(max: Int, done: @escaping (Any?) -> Void) {
    self.max = max
    self.done = done
  }

  private func finish(_ v: Any?, _ cam: VNDocumentCameraViewController) {
    if finished { return }
    finished = true
    cam.dismiss(animated: true) { self.done(v) }
  }

  func documentCameraViewController(_ cam: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
    var pages: [[String: Any]] = []
    let dir = FileManager.default.temporaryDirectory
    let stamp = UUID().uuidString.prefix(8)
    for i in 0..<min(scan.pageCount, max) {
      guard let data = scan.imageOfPage(at: i).jpegData(compressionQuality: 0.82) else { continue }
      let url = dir.appendingPathComponent("scan-\(stamp)-\(i + 1).jpg")
      do {
        try data.write(to: url)
        pages.append(["path": url.path, "size": data.count])
      } catch {}
    }
    finish(pages, cam)
  }

  func documentCameraViewControllerDidCancel(_ cam: VNDocumentCameraViewController) {
    finish([[String: Any]](), cam)
  }

  func documentCameraViewController(_ cam: VNDocumentCameraViewController, didFailWithError error: Error) {
    finish(nil, cam)
  }
}

/// An invisible button at the tapped spot that owns the menu, so the menu
/// grows from where the finger was.
final class MenuAnchor: UIButton {
  var onShow: (() -> Void)?
  var onEnd: (() -> Void)?

  override func contextMenuInteraction(
    _ interaction: UIContextMenuInteraction,
    willDisplayMenuFor configuration: UIContextMenuConfiguration,
    animator: UIContextMenuInteractionAnimating?
  ) {
    super.contextMenuInteraction(interaction, willDisplayMenuFor: configuration, animator: animator)
    onShow?()
  }

  override func contextMenuInteraction(
    _ interaction: UIContextMenuInteraction,
    willEndFor configuration: UIContextMenuConfiguration,
    animator: UIContextMenuInteractionAnimating?
  ) {
    super.contextMenuInteraction(interaction, willEndFor: configuration, animator: animator)
    onEnd?()
  }
}
