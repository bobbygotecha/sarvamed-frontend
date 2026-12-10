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
  @Published var bg = Color(red: 243 / 255, green: 246 / 255, blue: 250 / 255)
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
    if let c = Self.color(a["bg"]) { bg = c }
    if let i = a["idle"] as? [Any] { idle = i.compactMap(Self.image) }
    if let i = a["active"] as? [Any] { active = i.compactMap(Self.image) }
    if let i = Self.image(a["scanImage"]) { scanImage = i }
    if let i = Self.image(a["searchImage"]) { searchImage = i }
    if let f = a["fontAsset"] as? String { font = FontRegistry.shared.font(asset: f, size: 17) }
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

  /// Where the finger is while it drags along the tabs (nil when not).
  @State private var dragX: CGFloat?
  /// The tab under the finger while dragging.
  @State private var hover: Int?
  /// How much the pill stretches from the speed of the drag (0 at rest).
  @State private var stretch: CGFloat = 0
  /// Counts drag moves, so the stretch relaxes once the finger pauses.
  @State private var moves = 0

  private let rowHeight: CGFloat = 52

  var body: some View {
    // One liquid: the navy pill and the search bar above it are drops of
    // the same glass, so they reach for each other and merge as the pill
    // moves or is dragged beneath the bar.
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

      // Glass shapes closer than `spacing` flow into each other. At rest the
      // pill sits further from the search bar than that, so they are apart;
      // while dragging the pill lifts into the bar and they merge.
      GlassEffectContainer(spacing: 6) {
        VStack(spacing: 6) {
          searchBar.padding(.horizontal, 16)
          tabs.padding(.horizontal, 12)
        }
      }
      .padding(.top, 8)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    // Apple's own glass, untinted, so it refracts the page as system bars
    // do; the words and icons keep the app's own colours.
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

  // MARK: tabs

  /// The app's own tab row: icons with no bar around them, and the open tab
  /// on a navy pill of real glass that slides with a bounce. Press and drag
  /// along the row and the pill follows the finger, stretching like liquid
  /// with the speed and lifting up into the search bar's glass, with the
  /// name of the tab under the finger in a bubble above it; it drops on the
  /// tab you let go of.
  private var tabs: some View {
    GeometryReader { geo in
      let n = max(model.labels.count, 1)
      let cell = geo.size.width / CGFloat(n)
      let index: (CGFloat) -> Int = { x in min(n - 1, max(0, Int(x / cell))) }
      let dragging = dragX != nil
      let shown = hover ?? model.selected
      let centre = dragX ?? (CGFloat(max(model.selected, 0)) + 0.5) * cell
      let pill = dragging || model.selected >= 0
      let mid = rowHeight / 2

      ZStack(alignment: .topLeading) {
        HStack(spacing: 0) {
          ForEach(0..<model.labels.count, id: \.self) { i in
            // The pill carries the open tab's icon (glass covers what is
            // drawn behind it), so that tab's own icon steps aside.
            icon(i, on: false)
              .opacity(i == shown && pill ? 0 : 1)
              .frame(width: cell, height: rowHeight)
              .accessibilityElement()
              .accessibilityLabel(model.labels[i])
              .accessibilityAddTraits(model.selected == i ? [.isButton, .isSelected] : .isButton)
              .accessibilityAction { choose(i) }
          }
        }

        let w = (dragging ? 84 : 76) * (1 + stretch)
        let h = (dragging ? 56 : 48) * (1 - stretch * 0.3)
        let x = min(max(centre, w / 2), geo.size.width - w / 2)
        // Lifted while dragging, so its glass reaches the search bar's.
        let y = dragging ? mid - 10 : mid

        icon(shown, on: true)
          .scaleEffect(dragging ? 1.1 : 1)
          .frame(width: w, height: h)
          .glassEffect(.regular.tint(model.tint.opacity(0.9)).interactive(), in: .capsule)
          .position(x: x, y: y)
          .opacity(pill ? 1 : 0)
          .accessibilityHidden(true)

        // The name of the tab under the finger, floating above the pill.
        if dragging, let i = hover, i >= 0, i < model.labels.count {
          Text(model.labels[i])
            .font(model.font.map { Font($0.withSize(13) as CTFont) } ?? .system(size: 13, weight: .semibold))
            .foregroundStyle(model.ink)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 12)
            .frame(height: 28)
            .background(Capsule().fill(Color.white).shadow(color: .black.opacity(0.12), radius: 8, y: 2))
            .position(x: min(max(x, 48), geo.size.width - 48), y: y - h / 2 - 22)
            .transition(.scale(scale: 0.6, anchor: .bottom).combined(with: .opacity))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
      }
      .contentShape(Rectangle())
      .gesture(
        DragGesture(minimumDistance: 0)
          .onChanged { v in
            guard abs(v.translation.width) > 6 || dragX != nil else { return }
            let i = index(v.location.x)
            if i != hover { UISelectionFeedbackGenerator().selectionChanged() }
            // Faster drags stretch the pill more; it relaxes as it slows.
            let speed = abs(v.velocity.width)
            withAnimation(.interactiveSpring(response: 0.18, dampingFraction: 0.72)) {
              dragX = min(max(v.location.x, 0), geo.size.width)
              hover = i
              stretch = min(0.45, speed / 2400)
            }
            moves += 1
            let tick = moves
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
              guard tick == moves, dragX != nil else { return }
              withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { stretch = 0 }
            }
          }
          .onEnded { v in choose(index(v.location.x)) }
      )
    }
    .frame(height: rowHeight)
  }

  private func choose(_ i: Int) {
    withAnimation(.bouncy(duration: 0.5, extraBounce: 0.14)) {
      // Letting go on the Swara slot opens her; the pill stays where it was.
      if i != model.actionIndex { model.selected = i }
      dragX = nil
      hover = nil
      stretch = 0
    }
    model.onSelect(i)
  }

  /// One tab's icon: white and filled on the pill, otherwise the app's ink.
  /// Swara's face keeps its own colours.
  @ViewBuilder
  private func icon(_ i: Int, on: Bool) -> some View {
    if i == model.actionIndex, i >= 0, i < model.idle.count {
      Image(uiImage: model.idle[i]).resizable().frame(width: 36, height: 36)
    } else if on, i >= 0, i < model.active.count {
      Image(uiImage: model.active[i]).resizable().frame(width: 26, height: 26)
    } else if i >= 0, i < model.idle.count {
      Image(uiImage: model.idle[i]).resizable().frame(width: 26, height: 26)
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
