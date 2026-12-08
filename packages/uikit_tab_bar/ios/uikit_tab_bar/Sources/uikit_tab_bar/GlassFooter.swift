import Flutter
import SwiftUI
import UIKit

/// A footer on Apple's Liquid Glass (iOS 26+), drawn in SwiftUI: a glass
/// search bar (search icon, a centred hint, a trailing scan button) and,
/// below it, a row of tab icons with no bar around them, where the open tab
/// sits in a tinted glass pill that flows from tab to tab.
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
  @Published var muted = Color(red: 122 / 255, green: 139 / 255, blue: 163 / 255)
  @Published var font: UIFont?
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

  private let barHeight: CGFloat = 62

  var body: some View {
    // One liquid: at rest the search bar and the tab bar sit apart; the
    // lens you drag along the tabs swells into the search bar above it.
    GlassEffectContainer(spacing: 10) {
      VStack(spacing: 12) {
        searchBar
        tabs
      }
      .padding(.horizontal, 16)
    }
    .padding(.top, 8)
    // Apple's own glass, untinted: it refracts the page and adapts its
    // light and shade to what's behind; the words and icons use the
    // system's vibrant label colours so they stay readable on it.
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
            .foregroundStyle(.secondary)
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

  /// A one-colour icon drawn in the label colour, as system bars do.
  @ViewBuilder
  private func glyph(_ image: UIImage?, fallback: String) -> some View {
    if let image {
      Image(uiImage: image).renderingMode(.template).resizable().frame(width: 24, height: 24).foregroundStyle(.primary)
    } else {
      Image(systemName: fallback).font(.system(size: 20, weight: .semibold)).foregroundStyle(.primary)
    }
  }

  // MARK: tabs

  /// A glass tab bar like the system's: the icons on one capsule of glass,
  /// the open tab on a navy pill that slides with a bounce. Press and drag
  /// along it and a clear glass lens lifts out of the bar, follows the
  /// finger, and drops the pill on the tab you let go of.
  private var tabs: some View {
    GeometryReader { geo in
      let n = max(model.labels.count, 1)
      let inset: CGFloat = 4
      let cell = (geo.size.width - inset * 2) / CGFloat(n)
      let index: (CGFloat) -> Int = { x in min(n - 1, max(0, Int((x - inset) / cell))) }
      let dragging = dragX != nil
      let shown = hover ?? model.selected
      let pillX = inset + (CGFloat(max(model.selected, 0)) + 0.5) * cell
      let mid = barHeight / 2

      ZStack(alignment: .topLeading) {
        // The bar: glass behind, pill and icons on it.
        ZStack(alignment: .topLeading) {
          Capsule()
            .fill(LinearGradient(colors: [model.tint.opacity(0.92), model.tint], startPoint: .top, endPoint: .bottom))
            .overlay(Capsule().strokeBorder(.white.opacity(0.22), lineWidth: 1))
            .frame(width: cell - 4, height: barHeight - 8)
            .position(x: pillX, y: mid)
            .opacity(model.selected >= 0 && !dragging ? 1 : 0)

          HStack(spacing: 0) {
            ForEach(0..<model.labels.count, id: \.self) { i in
              icon(i, on: i == model.selected && !dragging)
                .opacity(dragging && i == shown ? 0 : 1)
                .frame(width: cell, height: barHeight)
                .accessibilityElement()
                .accessibilityLabel(model.labels[i])
                .accessibilityAddTraits(model.selected == i ? [.isButton, .isSelected] : .isButton)
                .accessibilityAction { choose(i) }
            }
          }
          .padding(.horizontal, inset)
        }
        .frame(width: geo.size.width, height: barHeight)
        .glassEffect(.regular.interactive(), in: .capsule)

        // The lens while dragging: clear glass a size bigger than the bar.
        if dragging, let x = dragX {
          icon(shown, on: false)
            .scaleEffect(1.15)
            .frame(width: cell + 18, height: barHeight + 10)
            .glassEffect(.clear.interactive(), in: .capsule)
            .position(x: min(max(x, cell / 2 + 9), geo.size.width - cell / 2 - 9), y: mid)
            .transition(.scale(scale: 0.7).combined(with: .opacity))
        }
      }
      .contentShape(Rectangle())
      .gesture(
        DragGesture(minimumDistance: 0)
          .onChanged { v in
            guard abs(v.translation.width) > 6 || dragX != nil else { return }
            let i = index(v.location.x)
            if i != hover { UISelectionFeedbackGenerator().selectionChanged() }
            withAnimation(.interactiveSpring(response: 0.28, dampingFraction: 0.78)) {
              dragX = min(max(v.location.x, 0), geo.size.width)
              hover = i
            }
          }
          .onEnded { v in choose(index(v.location.x)) }
      )
    }
    .frame(height: barHeight)
  }

  private func choose(_ i: Int) {
    withAnimation(.bouncy(duration: 0.5, extraBounce: 0.14)) {
      // Letting go on the Swara slot opens her; the pill stays where it was.
      if i != model.actionIndex { model.selected = i }
      dragX = nil
      hover = nil
    }
    model.onSelect(i)
  }

  /// One tab's icon: white and filled on the pill, otherwise in the label
  /// colour. Swara's face keeps its own colours.
  @ViewBuilder
  private func icon(_ i: Int, on: Bool) -> some View {
    if i == model.actionIndex, i >= 0, i < model.idle.count {
      Image(uiImage: model.idle[i]).resizable().frame(width: 38, height: 38)
    } else if on, i >= 0, i < model.active.count {
      Image(uiImage: model.active[i]).resizable().frame(width: 26, height: 26)
    } else if i >= 0, i < model.idle.count {
      Image(uiImage: model.idle[i]).renderingMode(.template).resizable().frame(width: 26, height: 26).foregroundStyle(.primary)
    } else {
      Color.clear.frame(width: 26, height: 26)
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
