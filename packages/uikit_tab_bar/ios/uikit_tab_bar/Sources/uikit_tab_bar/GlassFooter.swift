import Flutter
import SwiftUI
import UIKit

/// A footer on Apple's Liquid Glass (iOS 26+), drawn in SwiftUI: a glass
/// search bar (search icon, a centred hint, a trailing scan button) and,
/// below it, a row of tab icons with no bar around them, where the open tab
/// sits in a tinted glass pill that flows from tab to tab.
///
/// Dart sends: `idle` and `active` (PNG bytes per icon), `labels`,
/// `symbols` (an SF Symbol name per tab, "" for none), `selected` (-1: none), `actionIndex`, `hint`, `searchLabel`, `scanLabel`,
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
  /// Apple's SF Symbol per tab (outline name; the open tab uses ".fill").
  /// Empty or unknown: the tab keeps its PNG.
  @Published var symbols: [String] = []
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
    if let l = a["symbols"] as? [String] { symbols = l }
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
  /// The tab whose icon the pill carries. It changes only once the pill has
  /// landed on a new tab, so the pill never shows two icons on the way.
  @State private var landed: Int?
  /// Bumped each time the finger passes onto a tab, so that icon bounces.
  @State private var passes: [Int: Int] = [:]

  private let rowHeight: CGFloat = 52

  var body: some View {
    // The search bar and the tab pill are separate glass: in one container
    // Apple's glass blends shapes that come close, which turned the navy
    // pill grey while it moved under the bar.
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

      VStack(spacing: 12) {
        GlassEffectContainer(spacing: 0) {
          searchBar.padding(.horizontal, 16)
        }
        GlassEffectContainer(spacing: 0) {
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
            rowIcon(i)
              .opacity(i == carried && pill ? 0 : 1)
              .frame(width: cell, height: rowHeight)
              .accessibilityElement()
              .accessibilityLabel(model.labels[i])
              .accessibilityAddTraits(model.selected == i ? [.isButton, .isSelected] : .isButton)
              .accessibilityAction { choose(i) }
          }
        }

        ZStack {
          if let c = carried {
            pillIcon(c, dragging: dragging).id(c)
          }
        }
          .scaleEffect(dragging ? 1.15 : 1)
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
            if i != hover {
              UISelectionFeedbackGenerator().selectionChanged()
              passes[i, default: 0] += 1
            }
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

  /// Puts the new tab's icon into the pill once the pill has arrived.
  private func land(_ i: Int) {
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
      guard model.selected == i else { return }
      withAnimation(.snappy(duration: 0.22)) { landed = i }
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

  /// The SF Symbol for a tab, when it has one this iPhone knows.
  private func symbol(_ i: Int) -> String? {
    guard i >= 0, i < model.symbols.count, i != model.actionIndex else { return nil }
    let name = model.symbols[i]
    guard !name.isEmpty, UIImage(systemName: name) != nil else { return nil }
    return name
  }

  /// A tab's icon in the row: Apple's outline symbol in the app's ink,
  /// bouncing when the finger passes onto it.
  @ViewBuilder
  private func rowIcon(_ i: Int) -> some View {
    if let name = symbol(i) {
      Image(systemName: name)
        .font(.system(size: 21, weight: .medium))
        .foregroundStyle(model.ink)
        .symbolEffect(.bounce.down, options: .speed(1.4), value: passes[i, default: 0])
        .frame(width: 30, height: 30)
    } else {
      icon(i, on: false)
    }
  }

  /// The icon the pill carries. When the pill lands on a tab, its filled
  /// symbol draws itself in and settles with a bounce; while dragging, the
  /// clear lens shows the outline in ink.
  @ViewBuilder
  private func pillIcon(_ i: Int, dragging: Bool) -> some View {
    if let name = symbol(i) {
      let filled = UIImage(systemName: name + ".fill") != nil ? name + ".fill" : name
      Image(systemName: dragging ? name : filled)
        .font(.system(size: 21, weight: .semibold))
        .foregroundStyle(dragging ? model.ink : Color.white)
        .symbolEffect(.bounce, options: .speed(1.2), value: landed)
        .frame(width: 30, height: 30)
        .transition(.symbolEffect(.drawOn))
    } else {
      icon(i, on: !dragging)
        .transition(.opacity)
    }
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
