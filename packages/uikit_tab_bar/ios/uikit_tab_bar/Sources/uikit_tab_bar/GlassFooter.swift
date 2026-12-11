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
  /// Each tab's outline in white: what the pill shows before it fills in.
  @Published var outline: [UIImage] = []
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
    if let i = a["outline"] as? [Any] { outline = i.compactMap(Self.image) }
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
  /// The tab whose icon the pill carries. It changes only once the pill has
  /// landed on a new tab, so the pill never shows two icons on the way.
  @State private var landed: Int?
  /// How far the landed icon has filled in, 0 (outline) to 1 (solid).
  @State private var fill: CGFloat = 1
  /// A small swell as the fill completes.
  @State private var settle = false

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

      GlassEffectContainer(spacing: 24) {
        VStack(spacing: 12) {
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
  /// along the row and the pill lifts into a clear glass lens that follows
  /// the finger, then drops on the tab you let go of.
  private var tabs: some View {
    GeometryReader { geo in
      let n = max(model.labels.count, 1)
      let cell = geo.size.width / CGFloat(n)
      let index: (CGFloat) -> Int = { x in min(n - 1, max(0, Int(x / cell))) }
      let dragging = dragX != nil
      let shown = hover ?? model.selected
      // the icon in the pill: the one under the finger while dragging, else
      // the tab it has landed on (none while it is still travelling)
      let carried = dragging ? hover : (landed == model.selected ? landed : nil)
      let centre = dragX ?? (CGFloat(max(model.selected, 0)) + 0.5) * cell
      let pill = dragging || model.selected >= 0
      let mid = rowHeight / 2

      ZStack(alignment: .topLeading) {
        HStack(spacing: 0) {
          ForEach(0..<model.labels.count, id: \.self) { i in
            // The pill carries the open tab's icon (glass covers what is
            // drawn behind it), so that tab's own icon steps aside.
            icon(i, on: false)
              .opacity(i == carried && pill ? 0 : 1)
              .frame(width: cell, height: rowHeight)
              .accessibilityElement()
              .accessibilityLabel(model.labels[i])
              .accessibilityAddTraits(model.selected == i ? [.isButton, .isSelected] : .isButton)
              .accessibilityAction { choose(i) }
          }
        }

        pillIcon(carried ?? shown, dragging: dragging)
          .opacity(carried == nil ? 0 : 1)
          .scaleEffect(dragging ? 1.15 : (settle ? 1.12 : 1))
          .frame(width: dragging ? 88 : 76, height: dragging ? 58 : 48)
          .glassEffect(
            dragging ? .clear.interactive() : .regular.tint(model.tint.opacity(0.9)).interactive(),
            in: .capsule
          )
          .position(x: min(max(centre, 44), geo.size.width - 44), y: mid)
          .opacity(pill ? 1 : 0)
          .accessibilityHidden(true)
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
    .frame(height: rowHeight)
    .onAppear { landed = model.selected }
    .onChange(of: model.selected) { _, now in land(now) }
  }

  /// Puts the new tab's icon into the pill once the pill has arrived: its
  /// outline appears, fills up from the bottom like liquid rising, then
  /// swells a touch and settles.
  private func land(_ i: Int) {
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
      guard model.selected == i else { return }
      var t = Transaction()
      t.disablesAnimations = true
      withTransaction(t) { fill = 0 }
      withAnimation(.easeOut(duration: 0.14)) { landed = i }
      withAnimation(.easeInOut(duration: 0.46).delay(0.06)) { fill = 1 }
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.44) {
        guard model.selected == i else { return }
        withAnimation(.spring(response: 0.22, dampingFraction: 0.55)) { settle = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
          withAnimation(.spring(response: 0.34, dampingFraction: 0.6)) { settle = false }
        }
      }
    }
  }

  /// The icon on the pill: while dragging, the tab under the finger in ink;
  /// otherwise the white outline with the solid icon rising inside it.
  @ViewBuilder
  private func pillIcon(_ i: Int, dragging: Bool) -> some View {
    if dragging || i == model.actionIndex || i < 0 || i >= model.outline.count || i >= model.active.count {
      icon(i, on: !dragging)
    } else {
      ZStack {
        Image(uiImage: model.outline[i]).resizable()
        Image(uiImage: model.active[i]).resizable()
          .mask(LiquidFill(level: fill))
      }
      .frame(width: 26, height: 26)
    }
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

/// The mask for an icon filling up: a level rising from the bottom with a
/// gentle wave on its surface that flattens as it reaches the top.
@available(iOS 26.0, *)
struct LiquidFill: Shape {
  var level: CGFloat

  var animatableData: CGFloat {
    get { level }
    set { level = newValue }
  }

  func path(in rect: CGRect) -> Path {
    var p = Path()
    if level >= 1 { p.addRect(rect); return p }
    if level <= 0 { return p }
    let y = rect.maxY - rect.height * level
    let amp = rect.height * 0.07 * (1 - level)
    let phase = level * .pi * 3
    p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
    p.addLine(to: CGPoint(x: rect.minX, y: y))
    let steps = 16
    for s in 0...steps {
      let x = rect.minX + rect.width * CGFloat(s) / CGFloat(steps)
      let w = sin(CGFloat(s) / CGFloat(steps) * .pi * 2 + phase) * amp
      p.addLine(to: CGPoint(x: x, y: y + w))
    }
    p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
    p.closeSubpath()
    return p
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
