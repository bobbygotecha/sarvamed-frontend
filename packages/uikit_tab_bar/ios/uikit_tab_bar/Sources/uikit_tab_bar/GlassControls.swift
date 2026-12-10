import Flutter
import SwiftUI
import UIKit

/// Small controls on Apple's real Liquid Glass (iOS 26+), for pages drawn by
/// Flutter: a glass button (round or capsule, clear or tinted), the system
/// segmented control, and a row of glass chips. Flutter sizes the view; the
/// control fills it.
///
/// Arguments (`kind` picks the control):
/// - button: `label`, `image` (PNG), `iconSize`, `shape` ("circle" or
///   "capsule"), `tint` (ARGB, optional), `ink` (ARGB), `dark`, `fontAsset`,
///   `fontSize`. Calls `tap`.
/// - segmented: `labels`, `selected`, `ink`, `muted`, `fontAsset`,
///   `fontSize`. Calls `select` with the index; `update` sets `selected`.
/// - chips: `labels`, `initials` (empty for none), `selected`, `ink`,
///   `muted`, `avatar` (ARGB), `dark`, `fontAsset`, `fontSize`. Calls
///   `select`; `update` sets `selected`.
final class GlassControlFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
  }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?)
    -> FlutterPlatformView
  {
    let channel = FlutterMethodChannel(
      name: "uikit_tab_bar/glass_control_\(viewId)", binaryMessenger: messenger)
    let a = args as? [String: Any] ?? [:]
    if #available(iOS 26.0, *) {
      if a["kind"] as? String == "segmented" {
        return GlassSegmentedPlatformView(frame: frame, channel: channel, args: a)
      }
      return GlassControlPlatformView(frame: frame, channel: channel, args: a)
    }
    // Dart only creates the view on iOS 26+; stay harmless otherwise.
    return EmptyPlatformView()
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }
}

func colorFromARGB(_ any: Any?, _ fallback: UIColor) -> UIColor {
  guard let n = any as? Int else { return fallback }
  let v = UInt32(truncatingIfNeeded: n)
  return UIColor(
    red: CGFloat((v >> 16) & 0xFF) / 255,
    green: CGFloat((v >> 8) & 0xFF) / 255,
    blue: CGFloat(v & 0xFF) / 255,
    alpha: CGFloat((v >> 24) & 0xFF) / 255)
}

@available(iOS 26.0, *)
final class GlassControlModel: ObservableObject {
  @Published var kind = "button"
  @Published var label = ""
  @Published var image: UIImage?
  @Published var iconSize: CGFloat = 20
  @Published var circle = false
  @Published var tint: Color?
  @Published var ink = Color.primary
  @Published var muted = Color.secondary
  @Published var avatar = Color.blue
  @Published var dark = false
  @Published var font: UIFont?
  @Published var labels: [String] = []
  @Published var initials: [String] = []
  @Published var selected = 0
  @Published var enabled = true
  @Published var arrow = false

  var onTap: () -> Void = {}
  var onSelect: (Int) -> Void = { _ in }

  func apply(_ a: [String: Any]) {
    if let v = a["kind"] as? String { kind = v }
    if let v = a["label"] as? String { label = v }
    if let d = a["image"] as? FlutterStandardTypedData { image = UIImage(data: d.data, scale: 3) }
    if let v = a["iconSize"] as? Double { iconSize = CGFloat(v) }
    if let v = a["shape"] as? String { circle = v == "circle" }
    if a["tint"] != nil { tint = Color(colorFromARGB(a["tint"], .white)) }
    if a["ink"] != nil { ink = Color(colorFromARGB(a["ink"], .label)) }
    if a["muted"] != nil { muted = Color(colorFromARGB(a["muted"], .secondaryLabel)) }
    if a["avatar"] != nil { avatar = Color(colorFromARGB(a["avatar"], .systemBlue)) }
    if let v = a["dark"] as? Bool { dark = v }
    if let v = a["labels"] as? [String] { labels = v }
    if let v = a["initials"] as? [String] { initials = v }
    if let v = a["selected"] as? Int { selected = v }
    if let v = a["enabled"] as? Bool { enabled = v }
    if let v = a["arrow"] as? Bool { arrow = v }
    if a["image"] is NSNull { image = nil }
    if let f = a["fontAsset"] as? String {
      font = FontRegistry.shared.font(asset: f, size: CGFloat((a["fontSize"] as? Double) ?? 15))
    }
  }

  func text(_ size: CGFloat? = nil) -> Font {
    guard let font else { return .system(size: size ?? 15, weight: .bold) }
    return Font((size.map { font.withSize($0) } ?? font) as CTFont)
  }
}

@available(iOS 26.0, *)
struct GlassControlView: View {
  @ObservedObject var m: GlassControlModel
  @Namespace private var ns

  var body: some View {
    Group {
      if m.kind == "chips" { chips } else { button }
    }
    .environment(\.colorScheme, m.dark ? .dark : .light)
  }

  private var glass: Glass {
    if let t = m.tint { return .regular.tint(t).interactive() }
    return .regular.interactive()
  }

  private var button: some View {
    Button(action: m.onTap) {
      HStack(spacing: 8) {
        if let image = m.image {
          Image(uiImage: image).resizable().frame(width: m.iconSize, height: m.iconSize)
        }
        if !m.label.isEmpty {
          Text(m.label).font(m.text()).foregroundStyle(m.ink).lineLimit(1).minimumScaleFactor(0.8)
            .contentTransition(.opacity)
        }
        if m.arrow {
          Image(systemName: "arrow.right")
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(m.ink)
            .frame(width: 26, height: 26)
            .background(Circle().fill(m.ink.opacity(0.16)))
            .padding(.leading, 4)
        }
      }
      .padding(.horizontal, m.circle ? 0 : 16)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .disabled(!m.enabled)
    .glassEffect(glass, in: m.circle ? AnyShape(Circle()) : AnyShape(Capsule()))
    .accessibilityLabel(m.label.isEmpty ? "Back" : m.label)
  }

  /// One row of glass capsules; the chosen one is lit white and the glass
  /// flows from chip to chip as the choice moves.
  private var chips: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      GlassEffectContainer(spacing: 6) {
        HStack(spacing: 6) {
          ForEach(0..<m.labels.count, id: \.self) { i in
            let on = i == m.selected
            Button {
              UISelectionFeedbackGenerator().selectionChanged()
              withAnimation(.bouncy(duration: 0.35)) { m.selected = i }
              m.onSelect(i)
            } label: {
              HStack(spacing: 8) {
                if i < m.initials.count, !m.initials[i].isEmpty {
                  Text(m.initials[i])
                    .font(m.text(10))
                    .foregroundStyle(.white)
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(m.avatar))
                }
                Text(m.labels[i]).font(m.text()).foregroundStyle(on ? m.ink : m.muted).lineLimit(1)
              }
              .padding(.leading, i < m.initials.count && !m.initials[i].isEmpty ? 6 : 14)
              .padding(.trailing, 12)
              .frame(maxHeight: .infinity)
              .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .glassEffect(
              on ? .regular.tint(.white.opacity(0.95)).interactive() : .regular.interactive(), in: .capsule
            )
            .glassEffectID(i, in: ns)
            .accessibilityAddTraits(on ? [.isSelected] : [])
          }
        }
        .padding(.vertical, 1)
      }
    }
    .scrollClipDisabled()
  }
}

@available(iOS 26.0, *)
final class GlassControlPlatformView: NSObject, FlutterPlatformView {
  private let host = UIView()
  private let model = GlassControlModel()
  private let hosting: UIHostingController<GlassControlView>

  init(frame: CGRect, channel: FlutterMethodChannel, args: [String: Any]) {
    hosting = UIHostingController(rootView: GlassControlView(m: model))
    super.init()
    model.apply(args)
    model.onTap = { channel.invokeMethod("tap", arguments: nil) }
    model.onSelect = { channel.invokeMethod("select", arguments: $0) }
    host.frame = frame
    host.backgroundColor = .clear
    hosting.view.backgroundColor = .clear
    // Near the top of the screen the safe area must not push the glass down.
    hosting.safeAreaRegions = []
    hosting.view.translatesAutoresizingMaskIntoConstraints = false
    host.addSubview(hosting.view)
    NSLayoutConstraint.activate([
      hosting.view.leadingAnchor.constraint(equalTo: host.leadingAnchor),
      hosting.view.trailingAnchor.constraint(equalTo: host.trailingAnchor),
      hosting.view.topAnchor.constraint(equalTo: host.topAnchor),
      hosting.view.bottomAnchor.constraint(equalTo: host.bottomAnchor),
    ])
    channel.setMethodCallHandler { [weak self] call, result in
      if call.method == "update", let a = call.arguments as? [String: Any] {
        withAnimation(.bouncy(duration: 0.35)) { self?.model.apply(a) }
      }
      result(nil)
    }
  }

  func view() -> UIView { host }
}

/// The system segmented control; on iOS 26 its selection is a sliding piece
/// of Liquid Glass.
@available(iOS 26.0, *)
final class GlassSegmentedPlatformView: NSObject, FlutterPlatformView {
  private let control: UISegmentedControl
  private let channel: FlutterMethodChannel

  init(frame: CGRect, channel: FlutterMethodChannel, args: [String: Any]) {
    self.channel = channel
    control = UISegmentedControl(items: args["labels"] as? [String] ?? [])
    super.init()
    control.frame = frame
    control.selectedSegmentIndex = args["selected"] as? Int ?? 0
    let size = CGFloat((args["fontSize"] as? Double) ?? 13)
    let font = (args["fontAsset"] as? String).flatMap { FontRegistry.shared.font(asset: $0, size: size) }
      ?? .systemFont(ofSize: size, weight: .bold)
    control.setTitleTextAttributes(
      [.font: font, .foregroundColor: colorFromARGB(args["muted"], .secondaryLabel)], for: .normal)
    control.setTitleTextAttributes(
      [.font: font, .foregroundColor: colorFromARGB(args["ink"], .label)], for: .selected)
    control.addTarget(self, action: #selector(changed), for: .valueChanged)
    channel.setMethodCallHandler { [weak self] call, result in
      if call.method == "update", let a = call.arguments as? [String: Any], let i = a["selected"] as? Int {
        self?.control.selectedSegmentIndex = i
      }
      result(nil)
    }
  }

  @objc private func changed() {
    channel.invokeMethod("select", arguments: control.selectedSegmentIndex)
  }

  func view() -> UIView { control }
}
