import Flutter
import SwiftUI
import UIKit

/// One of the app's everyday controls, drawn by Apple on Liquid Glass
/// (iOS 26): the main button (`primary`, tinted glass), the second button
/// (`secondary`, clear glass), a choice pill (`chip`) and a switch.
///
/// Dart sends `kind`, `label`, `fontAsset`, `size`, `enabled`, `loading`,
/// `selected` / `on`, `tint`, `fg` (ARGB), `arrow`, `icon` (PNG bytes) and
/// `radius` (0 = capsule). The view calls back `tap`, or `toggle` with the
/// switch's new value.
final class GlassControlFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
  }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?)
    -> FlutterPlatformView
  {
    let channel = FlutterMethodChannel(
      name: "uikit_tab_bar/control_\(viewId)", binaryMessenger: messenger)
    if #available(iOS 26.0, *) {
      return GlassControlPlatformView(frame: frame, channel: channel, args: args as? [String: Any] ?? [:])
    }
    return EmptyPlatformView()
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }
}

private func argb(_ v: Any?, _ fallback: Color) -> Color {
  guard let n = v as? Int else { return fallback }
  let u = UInt32(truncatingIfNeeded: n)
  return Color(
    .sRGB,
    red: Double((u >> 16) & 0xFF) / 255, green: Double((u >> 8) & 0xFF) / 255,
    blue: Double(u & 0xFF) / 255, opacity: Double((u >> 24) & 0xFF) / 255)
}

@available(iOS 26.0, *)
final class GlassControlModel: ObservableObject {
  @Published var kind = "primary"
  @Published var label = ""
  @Published var font: UIFont?
  @Published var size: CGFloat = 16
  @Published var enabled = true
  @Published var loading = false
  @Published var selected = false
  @Published var on = false
  @Published var tint = Color(red: 0.14, green: 0.29, blue: 0.5)
  @Published var fg = Color.white
  @Published var arrow = false
  @Published var icon: UIImage?
  @Published var radius: CGFloat = 0
  private var iconData: Data?

  var onTap: () -> Void = {}
  var onToggle: (Bool) -> Void = { _ in }

  func apply(_ a: [String: Any]) {
    if let k = a["kind"] as? String { kind = k }
    if let l = a["label"] as? String { label = l }
    if let s = a["size"] as? Double { size = CGFloat(s) }
    if let f = a["fontAsset"] as? String { font = FontRegistry.shared.font(asset: f, size: size) }
    if let e = a["enabled"] as? Bool { enabled = e }
    if let l = a["loading"] as? Bool { loading = l }
    if let s = a["selected"] as? Bool { selected = s }
    if let o = a["on"] as? Bool { on = o }
    if a["tint"] != nil { tint = argb(a["tint"], tint) }
    if a["fg"] != nil { fg = argb(a["fg"], fg) }
    if let ar = a["arrow"] as? Bool { arrow = ar }
    if let r = a["radius"] as? Double { radius = CGFloat(r) }
    if let b = a["icon"] as? FlutterStandardTypedData {
      if b.data != iconData {
        iconData = b.data
        icon = UIImage(data: b.data, scale: 3)
      }
    } else if a.keys.contains("kind") {
      iconData = nil
      icon = nil
    }
  }
}

@available(iOS 26.0, *)
struct GlassControlView: View {
  @ObservedObject var model: GlassControlModel

  private var font: Font {
    model.font.map { Font($0 as CTFont) } ?? .system(size: model.size, weight: .bold)
  }

  var body: some View {
    Group {
      switch model.kind {
      case "switch":
        Toggle(
          "",
          isOn: Binding(
            get: { model.on },
            set: { v in
              model.on = v
              model.onToggle(v)
            })
        )
        .labelsHidden()
        .tint(model.tint)
      default:
        button
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .environment(\.colorScheme, .light)
  }

  private var shape: AnyShape {
    model.radius > 0 ? AnyShape(RoundedRectangle(cornerRadius: model.radius, style: .continuous)) : AnyShape(Capsule())
  }

  /// The glass for this control: tinted for the main button and a chosen
  /// pill, clear otherwise; grey and still when switched off.
  private var glass: Glass {
    switch model.kind {
    case "primary":
      return model.enabled
        ? .regular.tint(model.tint).interactive()
        : .regular.tint(Color(red: 0.58, green: 0.62, blue: 0.71))
    case "chip":
      return model.selected ? .regular.tint(model.tint).interactive() : .regular.interactive()
    default:
      return .regular.interactive()
    }
  }

  private var textColor: Color {
    switch model.kind {
    case "primary": return .white
    case "chip": return model.selected ? .white : model.fg
    default: return model.fg
    }
  }

  private var button: some View {
    Button {
      guard model.enabled, !model.loading else { return }
      model.onTap()
    } label: {
      HStack(spacing: 10) {
        if model.loading {
          ProgressView().tint(textColor)
        } else {
          if let icon = model.icon {
            Image(uiImage: icon).renderingMode(.template).resizable().scaledToFit()
              .frame(width: model.size + 2, height: model.size + 2)
              .foregroundStyle(textColor)
          }
          Text(model.label)
            .font(font)
            .foregroundStyle(textColor)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
          if model.arrow {
            Image(systemName: "arrow.right")
              .font(.system(size: 13, weight: .bold))
              .foregroundStyle(textColor)
              .frame(width: 26, height: 26)
              .background(Circle().fill(Color.white.opacity(0.16)))
          }
        }
      }
      .padding(.horizontal, 8)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .contentShape(shape)
    }
    .buttonStyle(.plain)
    .glassEffect(glass, in: shape)
    .animation(.snappy(duration: 0.25), value: model.selected)
    .animation(.snappy(duration: 0.25), value: model.enabled)
    .accessibilityLabel(model.label)
    .accessibilityAddTraits(model.kind == "chip" && model.selected ? [.isButton, .isSelected] : .isButton)
  }
}

@available(iOS 26.0, *)
final class GlassControlPlatformView: NSObject, FlutterPlatformView {
  private let host = UIView()
  private let model = GlassControlModel()
  private let hosting: UIHostingController<GlassControlView>
  private let channel: FlutterMethodChannel

  init(frame: CGRect, channel: FlutterMethodChannel, args: [String: Any]) {
    self.channel = channel
    model.apply(args)
    hosting = UIHostingController(rootView: GlassControlView(model: model))
    super.init()
    host.frame = frame
    host.backgroundColor = .clear
    hosting.view.backgroundColor = .clear
    hosting.safeAreaRegions = []
    hosting.overrideUserInterfaceStyle = .light
    hosting.view.translatesAutoresizingMaskIntoConstraints = false
    host.addSubview(hosting.view)
    NSLayoutConstraint.activate([
      hosting.view.leadingAnchor.constraint(equalTo: host.leadingAnchor),
      hosting.view.trailingAnchor.constraint(equalTo: host.trailingAnchor),
      hosting.view.topAnchor.constraint(equalTo: host.topAnchor),
      hosting.view.bottomAnchor.constraint(equalTo: host.bottomAnchor),
    ])
    model.onTap = { [weak self] in self?.channel.invokeMethod("tap", arguments: nil) }
    model.onToggle = { [weak self] v in self?.channel.invokeMethod("toggle", arguments: v) }
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      if call.method == "update", let a = call.arguments as? [String: Any] {
        withAnimation(.snappy(duration: 0.25)) { self.model.apply(a) }
        result(nil)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
  }

  func view() -> UIView { host }
}
