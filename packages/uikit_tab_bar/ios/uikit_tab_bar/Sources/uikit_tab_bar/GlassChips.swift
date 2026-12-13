import Flutter
import SwiftUI
import UIKit

/// A row of choice pills on Apple's Liquid Glass (iOS 26), such as the
/// people filter ("Everyone", "You", "Papa"…): each pill is glass, the chosen
/// one is lit, and the light glides to a newly chosen pill. Scrolls sideways
/// when there are more than fit.
///
/// Dart sends `items` (`{label, initials?}`), `index` and `dark` (on a dark
/// header); the view calls back `select` with the chosen index.
final class GlassChipsFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
  }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?)
    -> FlutterPlatformView
  {
    let channel = FlutterMethodChannel(
      name: "uikit_tab_bar/chips_\(viewId)", binaryMessenger: messenger)
    if #available(iOS 26.0, *) {
      return GlassChipsPlatformView(frame: frame, channel: channel, args: args as? [String: Any] ?? [:])
    }
    return EmptyPlatformView()
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }
}

struct ChipItem: Equatable {
  let label: String
  let initials: String?
}

@available(iOS 26.0, *)
final class GlassChipsModel: ObservableObject {
  @Published var items: [ChipItem] = []
  @Published var index = 0
  @Published var dark = true
  var onSelect: (Int) -> Void = { _ in }

  func apply(_ a: [String: Any]) {
    if let l = a["items"] as? [[String: Any]] {
      items = l.map { ChipItem(label: $0["label"] as? String ?? "", initials: $0["initials"] as? String) }
    }
    if let i = a["index"] as? Int { index = i }
    if let d = a["dark"] as? Bool { dark = d }
  }
}

@available(iOS 26.0, *)
struct GlassChipsView: View {
  @ObservedObject var model: GlassChipsModel
  @Namespace private var glass

  var body: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      GlassEffectContainer(spacing: 8) {
        HStack(spacing: 8) {
          ForEach(Array(model.items.enumerated()), id: \.offset) { i, item in
            chip(item, on: i == model.index)
              .onTapGesture {
                guard i != model.index else { return }
                UISelectionFeedbackGenerator().selectionChanged()
                withAnimation(.bouncy(duration: 0.4, extraBounce: 0.08)) { model.index = i }
                model.onSelect(i)
              }
              .accessibilityElement(children: .ignore)
              .accessibilityLabel(item.label)
              .accessibilityAddTraits(i == model.index ? [.isButton, .isSelected] : .isButton)
          }
        }
        .padding(.vertical, 2)
        .padding(.trailing, 20)
      }
    }
    .scrollClipDisabled()
    .environment(\.colorScheme, model.dark ? .dark : .light)
  }

  private func chip(_ item: ChipItem, on: Bool) -> some View {
    HStack(spacing: 8) {
      if let ini = item.initials, !ini.isEmpty {
        Text(ini)
          .font(.system(size: 10, weight: .heavy))
          .foregroundStyle(on ? Color(red: 0.06, green: 0.13, blue: 0.27) : .primary)
          .frame(width: 26, height: 26)
          .background(Circle().fill(on ? Color(red: 0.86, green: 0.9, blue: 0.97) : Color.primary.opacity(0.14)))
      }
      Text(item.label)
        .font(.system(size: 15, weight: .semibold))
        .foregroundStyle(on ? Color(red: 0.06, green: 0.13, blue: 0.27) : .primary)
    }
    .padding(.leading, (item.initials ?? "").isEmpty ? 16 : 6)
    .padding(.trailing, 14)
    .frame(height: 38)
    .glassEffect(on ? .regular.tint(.white.opacity(0.92)).interactive() : .regular.interactive(), in: .capsule)
    .contentShape(Capsule())
  }
}

@available(iOS 26.0, *)
final class GlassChipsPlatformView: NSObject, FlutterPlatformView {
  private let host = UIView()
  private let model = GlassChipsModel()
  private let hosting: UIHostingController<GlassChipsView>
  private let channel: FlutterMethodChannel

  init(frame: CGRect, channel: FlutterMethodChannel, args: [String: Any]) {
    self.channel = channel
    model.apply(args)
    hosting = UIHostingController(rootView: GlassChipsView(model: model))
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
    model.onSelect = { [weak self] i in self?.channel.invokeMethod("select", arguments: i) }
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      if call.method == "update", let a = call.arguments as? [String: Any] {
        withAnimation(.bouncy(duration: 0.4, extraBounce: 0.08)) { self.model.apply(a) }
        result(nil)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
  }

  func view() -> UIView { host }
}
