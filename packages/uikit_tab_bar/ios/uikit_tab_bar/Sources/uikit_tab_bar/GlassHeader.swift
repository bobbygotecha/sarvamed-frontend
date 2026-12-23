import Flutter
import SwiftUI
import UIKit

/// The app's top bar buttons on Apple's Liquid Glass (iOS 26+), as in Apple's
/// own navigation bars: one native strip across the top of the app, above
/// every page, holding the open page's buttons in two glass groups (leading
/// and trailing). A group of one is a glass circle; of several, a capsule.
///
/// When the page changes, Dart sends the new buttons and the groups morph
/// from one set to the next with Apple's glass morph (a capsule of three
/// reshapes into a circle, a circle appears or melts away), while the pages
/// slide underneath as usual.
///
/// Dart sends `update`: `visible`, `centerY` (the buttons' centre, from the
/// top of the view), `dark` (white glyphs over a dark header), `leading` and
/// `trailing` (lists of `{id, icon (PNG bytes) | symbol | text, label, badge}`). The
/// view calls back `tap` (an item id) and `frames` (where each group is, so
/// Flutter lets touches through everywhere else).
final class GlassHeaderFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
  }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?)
    -> FlutterPlatformView
  {
    let channel = FlutterMethodChannel(
      name: "uikit_tab_bar/glass_header_\(viewId)", binaryMessenger: messenger)
    if #available(iOS 26.0, *) {
      return GlassHeaderPlatformView(frame: frame, channel: channel, args: args as? [String: Any] ?? [:])
    }
    return EmptyPlatformView()
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }
}

struct HeaderItem: Identifiable, Equatable {
  let id: String
  let icon: UIImage?
  /// An SF Symbol (the back chevron), drawn natively.
  let symbol: String?
  let text: String?
  /// A word beside the icon ("Add"): the button becomes a pill.
  let title: String?
  let label: String
  let badge: Bool

  static func == (a: HeaderItem, b: HeaderItem) -> Bool {
    a.id == b.id && a.symbol == b.symbol && a.text == b.text && a.title == b.title && a.label == b.label && a.badge == b.badge && a.icon === b.icon
  }
}

@available(iOS 26.0, *)
final class GlassHeaderModel: ObservableObject {
  @Published var visible = false
  @Published var centerY: CGFloat = 30
  @Published var opacity: CGFloat = 1
  /// The page is veiled while the footer's pill is dragged (1: shown).
  @Published var veil: CGFloat = 1
  @Published var dark = false
  @Published var leading: [HeaderItem] = []
  @Published var trailing: [HeaderItem] = []

  var onTap: (String) -> Void = { _ in }
  var onFrames: ([String: [Double]]) -> Void = { _ in }

  // the same picture is sent again with every update; keep one copy per id
  private var icons: [String: (Data, UIImage)] = [:]

  private var frames: [String: CGRect] = [:]

  func report(_ id: String, _ rect: CGRect?) {
    if let rect { frames[id] = rect } else { frames.removeValue(forKey: id) }
    var out: [String: [Double]] = [:]
    for (k, r) in frames { out[k] = [r.minX, r.minY, r.width, r.height] }
    onFrames(out)
  }

  func apply(_ a: [String: Any]) {
    if let v = a["visible"] as? Bool { visible = v }
    if let y = a["centerY"] as? Double { centerY = CGFloat(y) }
    if let o = a["opacity"] as? Double { opacity = CGFloat(o) }
    if let v = a["veil"] as? Double { veil = CGFloat(v) }
    if let d = a["dark"] as? Bool { dark = d }
    if let l = a["leading"] as? [Any] { leading = l.compactMap(item) }
    if let t = a["trailing"] as? [Any] { trailing = t.compactMap(item) }
  }

  private func item(_ any: Any) -> HeaderItem? {
    guard let m = any as? [String: Any], let id = m["id"] as? String else { return nil }
    var image: UIImage?
    if let b = m["icon"] as? FlutterStandardTypedData {
      if let cached = icons[id], cached.0 == b.data {
        image = cached.1
      } else if let made = UIImage(data: b.data, scale: 3) {
        icons[id] = (b.data, made)
        image = made
      }
    }
    return HeaderItem(
      id: id, icon: image, symbol: m["symbol"] as? String, text: m["text"] as? String,
      title: m["title"] as? String, label: m["label"] as? String ?? "",
      badge: m["badge"] as? Bool ?? false)
  }
}

@available(iOS 26.0, *)
struct GlassHeaderView: View {
  @ObservedObject var model: GlassHeaderModel
  @Namespace private var glass

  var body: some View {
    GlassEffectContainer(spacing: 20) {
      HStack(spacing: 0) {
        if model.visible, !model.leading.isEmpty {
          group(model.leading, id: "lead")
        }
        Spacer(minLength: 0)
        if model.visible, !model.trailing.isEmpty {
          group(model.trailing, id: "trail")
        }
      }
      .padding(.horizontal, 16)
      .frame(height: 44)
      .padding(.top, max(0, model.centerY - 22))
    }
    .opacity(model.opacity * model.veil)
    .allowsHitTesting(model.veil > 0.5)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    .environment(\.colorScheme, model.dark ? .dark : .light)
    .coordinateSpace(.named("header"))
  }

  /// One glass group: a circle for one button, a capsule for several. Its
  /// id stays the same from page to page, so the glass morphs between them.
  private func group(_ items: [HeaderItem], id: String) -> some View {
    HStack(spacing: 0) {
      ForEach(items) { item in
        Button {
          UISelectionFeedbackGenerator().selectionChanged()
          model.onTap(item.id)
        } label: {
          Group {
            if let title = item.title {
              HStack(spacing: 6) {
                glyph(item)
                Text(title).font(.system(size: 15, weight: .bold)).foregroundStyle(.primary)
              }
              .padding(.horizontal, 14)
              .frame(height: 44)
            } else {
              glyph(item).frame(width: 44, height: 44)
            }
          }
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.label)
        .transition(.blurReplace)
      }
    }
    .padding(.horizontal, items.count > 1 ? 4 : 0)
    .glassEffect(.regular.interactive(), in: .capsule)
    .glassEffectID(id, in: glass)
    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("header")) } action: { r in
      model.report(id, r)
    }
    .onDisappear { model.report(id, nil) }
  }

  @ViewBuilder
  private func glyph(_ item: HeaderItem) -> some View {
    ZStack(alignment: .topTrailing) {
      if let text = item.text {
        Text(text)
          .font(.system(size: 15, weight: .bold))
          .foregroundStyle(.primary)
          .frame(width: 30, height: 30)
          .background(Circle().fill(.primary.opacity(0.12)))
      } else if let symbol = item.symbol {
        Image(systemName: symbol)
          .font(.system(size: 19, weight: .semibold))
          .foregroundStyle(.primary)
      } else if let icon = item.icon {
        Image(uiImage: icon)
          .renderingMode(.template)
          .resizable()
          .scaledToFit()
          .frame(width: item.title == nil ? 21 : 17, height: item.title == nil ? 21 : 17)
          .foregroundStyle(.primary)
      }
      if item.badge {
        Circle()
          .fill(Color(red: 1, green: 0.72, blue: 0.42))
          .frame(width: 8, height: 8)
          .offset(x: 3, y: -2)
      }
    }
  }
}

@available(iOS 26.0, *)
final class GlassHeaderPlatformView: NSObject, FlutterPlatformView {
  private let host = UIView()
  private let model = GlassHeaderModel()
  private let hosting: UIHostingController<GlassHeaderView>
  private let channel: FlutterMethodChannel

  init(frame: CGRect, channel: FlutterMethodChannel, args: [String: Any]) {
    self.channel = channel
    model.apply(args)
    hosting = UIHostingController(rootView: GlassHeaderView(model: model))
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
    model.onTap = { [weak self] id in self?.channel.invokeMethod("tap", arguments: id) }
    model.onFrames = { [weak self] f in self?.channel.invokeMethod("frames", arguments: f) }
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      if call.method == "update", let a = call.arguments as? [String: Any] {
        // A new page: the glass groups reshape from the old buttons to the new.
        // buttons leaving go quickly (a tab switch, a page without any);
        // buttons changing morph
        let leaving = (a["visible"] as? Bool) == false
        withAnimation(leaving ? .easeOut(duration: 0.12) : .bouncy(duration: 0.45, extraBounce: 0.08)) {
          self.model.apply(a)
        }
        result(nil)
      } else if call.method == "move", let a = call.arguments as? [String: Any] {
        // scrolling: follow the page right away, no animation
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) { self.model.apply(a) }
        result(nil)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
  }

  func view() -> UIView { host }
}
