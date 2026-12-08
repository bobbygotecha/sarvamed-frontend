import Flutter
import SwiftUI
import UIKit

/// A footer on Apple's Liquid Glass (iOS 26+), drawn in SwiftUI: a glass
/// search bar (search icon, a centred hint, a trailing scan button) and,
/// below it, a row of tab icons with no bar around them, where the open tab
/// sits in a tinted glass pill that flows from tab to tab.
///
/// Dart sends: `idle` and `active` (PNG bytes per icon), `labels`,
/// `selected`, `hint`, `searchLabel`, `scanLabel`, `showScan`, `showSwara`,
/// `swaraLabel`, `swaraImage`, `tint`, `ink`, `muted` (ARGB), `fontAsset`.
/// The view calls back `search`, `scan`, `swara` and `select` (index).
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
  @Published var showSwara = false
  @Published var swaraLabel = "Ask Swara"
  @Published var swaraImage: UIImage?
  @Published var tint = Color(red: 16 / 255, green: 36 / 255, blue: 62 / 255)
  @Published var ink = Color(red: 51 / 255, green: 68 / 255, blue: 92 / 255)
  @Published var muted = Color(red: 122 / 255, green: 139 / 255, blue: 163 / 255)
  @Published var font: UIFont?
  @Published var scanImage: UIImage?
  @Published var searchImage: UIImage?

  var onSearch: () -> Void = {}
  var onScan: () -> Void = {}
  var onSwara: () -> Void = {}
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
    if let b = a["showSwara"] as? Bool { showSwara = b }
    if let s = a["swaraLabel"] as? String { swaraLabel = s }
    if let i = Self.image(a["swaraImage"]) { swaraImage = i }
    if let c = Self.color(a["tint"]) { tint = c }
    if let c = Self.color(a["ink"]) { ink = c }
    if let c = Self.color(a["muted"]) { muted = c }
    if let i = a["idle"] as? [Any] { idle = i.compactMap(Self.image) }
    if let i = a["active"] as? [Any] { active = i.compactMap(Self.image) }
    if let i = Self.image(a["scanImage"]) { scanImage = i }
    if let i = Self.image(a["searchImage"]) { searchImage = i }
    if let f = a["fontAsset"] as? String { font = FontRegistry.shared.font(asset: f, size: 17) }
  }
}

@available(iOS 26.0, *)
struct GlassFooterView: View {
  @ObservedObject var model: GlassFooterModel

  /// Where the finger is while it drags along the tabs (nil when not).
  @State private var dragX: CGFloat?
  /// The tab under the finger while dragging.
  @State private var hover: Int?

  /// Light glass, whatever is behind it: without a tint the glass turns
  /// dark over dark content (the navy cards), which reads as out of theme.
  private var light: Glass { .regular.tint(Color.white.opacity(0.62)) }

  var body: some View {
    VStack(spacing: 12) {
      // Separate containers, so the search row and the tab pill never
      // melt into each other.
      GlassEffectContainer(spacing: 10) { searchRow }
      GlassEffectContainer(spacing: 10) { tabs }
    }
    .padding(.top, 8)
  }

  // MARK: search row

  private var searchRow: some View {
    HStack(spacing: 10) {
      searchBar
      if model.showSwara { swaraButton }
    }
    .padding(.horizontal, 16)
  }

  private var searchBar: some View {
    HStack(spacing: 0) {
      Button(action: model.onSearch) {
        HStack(spacing: 0) {
          icon(model.searchImage, fallback: "magnifyingglass")
            .frame(width: 44)
          Spacer(minLength: 6)
          Text(model.hint)
            .font(model.font.map { Font($0 as CTFont) } ?? .system(size: 17, weight: .medium))
            .foregroundStyle(model.muted)
            .lineLimit(1)
            // Each tab searches its own things; the words cross-fade.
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
          icon(model.scanImage, fallback: "doc.viewfinder")
            .frame(width: 48, height: 58)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(model.scanLabel)
      } else {
        // Keeps the words centred where the button would be.
        Color.clear.frame(width: 48, height: 58)
      }
    }
    .padding(.horizontal, 8)
    .frame(height: 58)
    .glassEffect(light.interactive(), in: .capsule)
  }

  private var swaraButton: some View {
    Button(action: model.onSwara) {
      ZStack(alignment: .bottomTrailing) {
        if let image = model.swaraImage {
          Image(uiImage: image).resizable().frame(width: 44, height: 44)
        } else {
          Image(systemName: "sparkles").font(.system(size: 22, weight: .semibold)).foregroundStyle(model.tint)
        }
        Circle()
          .fill(Color(red: 52 / 255, green: 199 / 255, blue: 89 / 255))
          .frame(width: 11, height: 11)
          .overlay(Circle().stroke(.white, lineWidth: 2))
          .offset(x: 1, y: 1)
      }
      .frame(width: 58, height: 58)
      .contentShape(Circle())
    }
    .buttonStyle(.plain)
    .glassEffect(light.interactive(), in: .circle)
    .accessibilityLabel(model.swaraLabel)
  }

  @ViewBuilder
  private func icon(_ image: UIImage?, fallback: String) -> some View {
    if let image {
      Image(uiImage: image).frame(width: 24, height: 24)
    } else {
      Image(systemName: fallback).font(.system(size: 20, weight: .semibold)).foregroundStyle(model.ink)
    }
  }

  // MARK: tabs

  /// The icons, with a navy glass pill under the open one. Tap a tab, or
  /// press and drag along the row: the pill lifts into a clear glass lens
  /// that follows the finger and settles on the tab you let go of, like
  /// the iOS 26 tab bar.
  private var tabs: some View {
    GeometryReader { geo in
      let n = max(model.labels.count, 1)
      let cell = geo.size.width / CGFloat(n)
      let index: (CGFloat) -> Int = { x in min(n - 1, max(0, Int(x / cell))) }
      let shown = hover ?? model.selected
      let centre = dragX ?? (CGFloat(model.selected) + 0.5) * cell
      let dragging = dragX != nil

      ZStack(alignment: .leading) {
        HStack(spacing: 0) {
          ForEach(0..<model.labels.count, id: \.self) { i in
            // The pill carries the open tab's icon (glass covers whatever
            // is drawn behind it), so that tab's own icon steps aside.
            tabIcon(model.idle, i, lifted: false)
              .opacity(i == shown ? 0 : 1)
              .frame(width: cell, height: 52)
              .accessibilityElement()
              .accessibilityLabel(model.labels[i])
              .accessibilityAddTraits(model.selected == i ? [.isButton, .isSelected] : .isButton)
              .accessibilityAction { choose(i) }
          }
        }

        tabIcon(dragging ? model.idle : model.active, shown, lifted: dragging)
          .frame(width: dragging ? 86 : 74, height: dragging ? 56 : 48)
          .glassEffect(
            dragging ? .regular.interactive() : .regular.tint(model.tint.opacity(0.88)).interactive(),
            in: .capsule
          )
          .position(x: min(max(centre, 43), geo.size.width - 43), y: 26)
          .accessibilityHidden(true)
      }
      .contentShape(Rectangle())
      .gesture(
        DragGesture(minimumDistance: 0)
          .onChanged { v in
            let moved = abs(v.translation.width) > 6
            guard moved || dragX != nil else { return }
            let i = index(v.location.x)
            if i != hover { UISelectionFeedbackGenerator().selectionChanged() }
            withAnimation(.interactiveSpring(response: 0.28, dampingFraction: 0.8)) {
              dragX = min(max(v.location.x, 0), geo.size.width)
              hover = i
            }
          }
          .onEnded { v in
            choose(index(v.location.x))
          }
      )
    }
    .frame(height: 52)
    .padding(.horizontal, 12)
  }

  private func choose(_ i: Int) {
    withAnimation(.bouncy(duration: 0.5, extraBounce: 0.12)) {
      model.selected = i
      dragX = nil
      hover = nil
    }
    model.onSelect(i)
  }

  @ViewBuilder
  private func tabIcon(_ images: [UIImage], _ i: Int, lifted: Bool) -> some View {
    if i < images.count {
      Image(uiImage: images[i])
        .frame(width: 26, height: 26)
        .scaleEffect(lifted ? 1.18 : 1)
    } else {
      Image(systemName: "circle").foregroundStyle(model.ink)
    }
  }
}

@available(iOS 26.0, *)
final class GlassFooterPlatformView: NSObject, FlutterPlatformView {
  private let host = UIView()
  private let model = GlassFooterModel()
  private let hosting: UIHostingController<GlassFooterView>
  private let channel: FlutterMethodChannel

  init(frame: CGRect, channel: FlutterMethodChannel, args: [String: Any]) {
    self.channel = channel
    model.apply(args)
    hosting = UIHostingController(rootView: GlassFooterView(model: model))
    super.init()
    host.frame = frame
    host.backgroundColor = .clear
    hosting.view.backgroundColor = .clear
    hosting.safeAreaRegions = []
    hosting.view.translatesAutoresizingMaskIntoConstraints = false
    host.addSubview(hosting.view)
    NSLayoutConstraint.activate([
      hosting.view.leadingAnchor.constraint(equalTo: host.leadingAnchor),
      hosting.view.trailingAnchor.constraint(equalTo: host.trailingAnchor),
      hosting.view.topAnchor.constraint(equalTo: host.topAnchor),
      hosting.view.bottomAnchor.constraint(equalTo: host.bottomAnchor),
    ])
    model.onSearch = { [weak self] in self?.channel.invokeMethod("search", arguments: nil) }
    model.onScan = { [weak self] in self?.channel.invokeMethod("scan", arguments: nil) }
    model.onSwara = { [weak self] in self?.channel.invokeMethod("swara", arguments: nil) }
    model.onSelect = { [weak self] i in self?.channel.invokeMethod("select", arguments: i) }
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      if call.method == "update", let a = call.arguments as? [String: Any] {
        // A new tab: the pill flows over and the search words change with it.
        withAnimation(.bouncy(duration: 0.5, extraBounce: 0.12)) { self.model.apply(a) }
        result(nil)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
  }

  func view() -> UIView { host }
}
