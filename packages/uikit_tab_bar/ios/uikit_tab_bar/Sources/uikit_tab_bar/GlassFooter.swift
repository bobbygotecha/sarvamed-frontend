import Flutter
import SwiftUI
import UIKit

/// A footer on Apple's Liquid Glass (iOS 26+): a SwiftUI glass search bar
/// (search icon, centred hint, upload button) over a fading blur, and below
/// it the system tab bar in the app's icons, font and navy.
///
/// Dart sends: `idle` and `active` (PNG bytes per icon), `labels`,
/// `selected` (-1: none), `actionIndex`, `hint`, `searchLabel`, `scanLabel`,
/// `showScan`, `tint`, `ink`, `muted` (ARGB), `fontAsset`. The view calls
/// back `search`, `scan` and `select` (index).
final class GlassFooterFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
  }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?)
    -> FlutterPlatformView
  {
    let channel = FlutterMethodChannel(
      name: "uikit_tab_bar/glass_footer_\(viewId)", binaryMessenger: messenger)
    if #available(iOS 26.0, *) {
      return GlassFooterPlatformView(frame: frame, channel: channel, args: args as? [String: Any] ?? [:])
    }
    return EmptyPlatformView()
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }
}

@available(iOS 26.0, *)
final class GlassFooterModel: ObservableObject {
  @Published var selected = 0
  @Published var idle: [UIImage] = []
  @Published var active: [UIImage] = []
  @Published var labels: [String] = []
  @Published var hint = "Search"
  @Published var searchLabel = "Search"
  @Published var scanLabel = "Scan"
  @Published var showScan = true
  /// A slot in the tab row that is a button, not a tab (Swara): tapping
  /// it calls back `select` with its index but the pill stays put. -1: none.
  @Published var actionIndex = -1
  @Published var tint = Color(red: 16 / 255, green: 36 / 255, blue: 62 / 255)
  @Published var ink = Color(red: 51 / 255, green: 68 / 255, blue: 92 / 255)
  @Published var bg = Color(red: 243 / 255, green: 246 / 255, blue: 250 / 255)
  @Published var muted = Color(red: 122 / 255, green: 139 / 255, blue: 163 / 255)
  @Published var font: UIFont?
  var fontAsset: String?
  @Published var scanImage: UIImage?
  @Published var searchImage: UIImage?

  var onSearch: () -> Void = {}
  var onScan: () -> Void = {}
  var onSelect: (Int) -> Void = { _ in }

  static func color(_ v: Any?) -> Color? {
    guard let n = (v as? NSNumber)?.uint32Value else { return nil }
    return Color(
      red: Double((n >> 16) & 0xFF) / 255, green: Double((n >> 8) & 0xFF) / 255,
      blue: Double(n & 0xFF) / 255, opacity: Double((n >> 24) & 0xFF) / 255)
  }

  static func image(_ v: Any?) -> UIImage? {
    guard let data = (v as? FlutterStandardTypedData)?.data else { return nil }
    return UIImage(data: data, scale: 3)?.withRenderingMode(.alwaysOriginal)
  }

  func apply(_ a: [String: Any]) {
    if let s = a["selected"] as? Int { selected = s }
    if let l = a["labels"] as? [String] { labels = l }
    if let h = a["hint"] as? String { hint = h }
    if let s = a["searchLabel"] as? String { searchLabel = s }
    if let s = a["scanLabel"] as? String { scanLabel = s }
    if let b = a["showScan"] as? Bool { showScan = b }
    if let i = a["actionIndex"] as? Int { actionIndex = i }
    if let c = Self.color(a["tint"]) { tint = c }
    if let c = Self.color(a["ink"]) { ink = c }
    if let c = Self.color(a["muted"]) { muted = c }
    if let c = Self.color(a["bg"]) { bg = c }
    if let i = a["idle"] as? [Any] { idle = i.compactMap(Self.image) }
    if let i = a["active"] as? [Any] { active = i.compactMap(Self.image) }
    if let i = Self.image(a["scanImage"]) { scanImage = i }
    if let i = Self.image(a["searchImage"]) { searchImage = i }
    if let f = a["fontAsset"] as? String {
      fontAsset = f
      font = FontRegistry.shared.font(asset: f, size: 17)
    }
  }
}

/// A system blur that fades in from nothing at the top to full strength
/// lower down, through a smooth gradient mask.
@available(iOS 26.0, *)
struct FadingBlur: UIViewRepresentable {
  func makeUIView(context: Context) -> FadingBlurView { FadingBlurView() }
  func updateUIView(_ view: FadingBlurView, context: Context) {}
}

@available(iOS 26.0, *)
final class FadingBlurView: UIVisualEffectView {
  private let fade = UIView()
  private let gradient = CAGradientLayer()

  init() {
    super.init(effect: UIBlurEffect(style: .systemThinMaterialLight))
    isUserInteractionEnabled = false
    gradient.colors = [
      UIColor.black.withAlphaComponent(0).cgColor,
      UIColor.black.withAlphaComponent(0.25).cgColor,
      UIColor.black.withAlphaComponent(0.7).cgColor,
      UIColor.black.cgColor,
    ]
    gradient.locations = [0, 0.14, 0.32, 0.55]
    fade.layer.addSublayer(gradient)
    mask = fade
  }

  required init?(coder: NSCoder) { fatalError() }

  override func layoutSubviews() {
    super.layoutSubviews()
    fade.frame = bounds
    gradient.frame = bounds
  }
}

@available(iOS 26.0, *)
struct GlassFooterView: View {
  @ObservedObject var model: GlassFooterModel

  var body: some View {
    ZStack(alignment: .top) {
      // The page behind fades into a soft blur towards the bottom: one
      // blur faded in by a smooth mask (no bands, so no lines across the
      // page), with a pale wash deepening under the tabs.
      ZStack {
        FadingBlur()
        LinearGradient(
          stops: [.init(color: model.bg.opacity(0), location: 0),
                  .init(color: model.bg.opacity(0.35), location: 0.45),
                  .init(color: model.bg.opacity(0.8), location: 1)],
          startPoint: .top, endPoint: .bottom)
      }
      .allowsHitTesting(false)

      searchBar
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    .environment(\.colorScheme, .light)
  }

  // MARK: search

  private var searchBar: some View {
    HStack(spacing: 0) {
      Button(action: model.onSearch) {
        HStack(spacing: 0) {
          glyph(model.searchImage, fallback: "magnifyingglass")
            .frame(width: 44)
          Spacer(minLength: 6)
          Text(model.hint)
            .font(model.font.map { Font($0 as CTFont) } ?? .system(size: 17, weight: .medium))
            .foregroundStyle(model.muted)
            .lineLimit(1)
            .contentTransition(.opacity)
          Spacer(minLength: 6)
        }
        .frame(maxWidth: .infinity, minHeight: 58)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel(model.searchLabel)

      if model.showScan {
        Button(action: model.onScan) {
          glyph(model.scanImage, fallback: "doc.viewfinder")
            .frame(width: 48, height: 58)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(model.scanLabel)
      } else {
        Color.clear.frame(width: 48, height: 58)
      }
    }
    .padding(.horizontal, 8)
    .frame(height: 58)
    .glassEffect(.regular.interactive(), in: .capsule)
  }

  @ViewBuilder
  private func glyph(_ image: UIImage?, fallback: String) -> some View {
    if let image {
      Image(uiImage: image).resizable().frame(width: 24, height: 24)
    } else {
      Image(systemName: fallback).font(.system(size: 20, weight: .semibold)).foregroundStyle(model.ink)
    }
  }

}

/// The footer: the SwiftUI search bar on its fading blur, and under it the
/// system's own tab bar (a `UITabBarController`'s), so the tabs get iOS 26's
/// real Liquid Glass: the platter, and the magnifying lens that lifts out
/// when you press and slide along it. Styled with the app's icons, font
/// and navy.
@available(iOS 26.0, *)
final class GlassFooterPlatformView: NSObject, FlutterPlatformView, UITabBarControllerDelegate {
  private let host = HostView()
  private let model = GlassFooterModel()
  private let hosting: UIHostingController<GlassFooterView>
  private let channel: FlutterMethodChannel
  private let tabs = UITabBarController()
  /// The search row above the tab bar (top padding + bar + gap).
  private let searchArea: CGFloat = 8 + 58 + 4

  init(frame: CGRect, channel: FlutterMethodChannel, args: [String: Any]) {
    self.channel = channel
    model.apply(args)
    hosting = UIHostingController(rootView: GlassFooterView(model: model))
    super.init()
    host.frame = frame
    host.backgroundColor = .clear
    hosting.view.backgroundColor = .clear
    hosting.safeAreaRegions = []
    hosting.view.frame = host.bounds
    hosting.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    host.addSubview(hosting.view)

    tabs.delegate = self
    tabs.view.backgroundColor = .clear
    host.addSubview(tabs.view)
    buildTabs()
    host.onLayout = { [weak self] in self?.layoutTabs() }
    host.onWindow = { [weak self] window in self?.windowChanged(window) }

    model.onSearch = { [weak self] in self?.channel.invokeMethod("search", arguments: nil) }
    model.onScan = { [weak self] in self?.channel.invokeMethod("scan", arguments: nil) }
    model.onSelect = { [weak self] i in self?.channel.invokeMethod("select", arguments: i) }
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      if call.method == "update", let a = call.arguments as? [String: Any] {
        let labels = self.model.labels
        withAnimation(.smooth(duration: 0.3)) { self.model.apply(a) }
        if self.model.labels != labels || a["idle"] != nil { self.buildTabs() }
        self.select(self.model.selected)
        result(nil)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
  }

  func view() -> UIView { host }

  private func windowChanged(_ window: UIWindow?) {
    if window != nil {
      if tabs.parent == nil, let parent = host.nearestViewController {
        parent.addChild(tabs)
        tabs.didMove(toParent: parent)
      }
    } else if tabs.parent != nil {
      tabs.willMove(toParent: nil)
      tabs.removeFromParent()
    }
    layoutTabs()
  }

  private func layoutTabs() {
    tabs.view.frame = CGRect(
      x: 0, y: searchArea, width: host.bounds.width, height: max(0, host.bounds.height - searchArea))
  }

  private func select(_ i: Int) {
    guard let count = tabs.viewControllers?.count, i >= 0, i < count, i != tabs.selectedIndex else { return }
    tabs.selectedIndex = i
  }

  private func buildTabs() {
    var controllers: [UIViewController] = []
    for (i, label) in model.labels.enumerated() {
      let vc = UIViewController()
      vc.view.backgroundColor = .clear
      vc.view.isUserInteractionEnabled = false
      vc.tabBarItem = UITabBarItem(
        title: label,
        image: i < model.idle.count ? model.idle[i] : nil,
        selectedImage: i < model.active.count ? model.active[i] : nil)
      controllers.append(vc)
    }
    tabs.setViewControllers(controllers, animated: false)
    if model.selected >= 0, model.selected < controllers.count { tabs.selectedIndex = model.selected }
    style()
  }

  /// The app's navy for the open tab, its ink for the rest, its font.
  private func style() {
    let bar = tabs.tabBar
    let navy = UIColor(model.tint)
    let ink = UIColor(model.ink)
    bar.tintColor = navy
    bar.unselectedItemTintColor = ink
    let item = UITabBarItemAppearance(style: .stacked)
    let font = model.fontAsset.flatMap { FontRegistry.shared.font(asset: $0, size: 10) }
    var normal: [NSAttributedString.Key: Any] = [.foregroundColor: ink]
    var selected: [NSAttributedString.Key: Any] = [.foregroundColor: navy]
    if let font {
      normal[.font] = font
      selected[.font] = font
    }
    item.normal.iconColor = ink
    item.selected.iconColor = navy
    item.normal.titleTextAttributes = normal
    item.selected.titleTextAttributes = selected
    let appearance = UITabBarAppearance()
    appearance.configureWithDefaultBackground()
    appearance.stackedLayoutAppearance = item
    appearance.inlineLayoutAppearance = item
    appearance.compactInlineLayoutAppearance = item
    bar.standardAppearance = appearance
    bar.scrollEdgeAppearance = appearance
  }

  // MARK: UITabBarControllerDelegate

  func tabBarController(_ c: UITabBarController, shouldSelect vc: UIViewController) -> Bool {
    guard let i = c.viewControllers?.firstIndex(of: vc) else { return true }
    // Swara's slot is a button: it opens her and the open tab stays.
    if i == model.actionIndex {
      model.onSelect(i)
      return false
    }
    return true
  }

  func tabBarController(_ c: UITabBarController, didSelect vc: UIViewController) {
    guard let i = c.viewControllers?.firstIndex(of: vc) else { return }
    model.selected = i
    model.onSelect(i)
  }
}
