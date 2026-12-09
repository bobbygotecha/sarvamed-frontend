import SwiftUI
import UIKit

/// Preview of SarvaMed's own footer on Apple's Liquid Glass (iOS 26): the
/// glass search bar, floating tab icons, the open tab on a navy glass pill,
/// over the smooth fading blur. Pressing and sliding along the tabs lifts
/// the pill into a clear glass bubble that magnifies the icon under it,
/// stretches as it moves, carries a faint rainbow edge, and settles back
/// into the navy pill with a bounce. The simulator can't be touched from
/// CI, so a scripted finger plays the drags.
@main
struct GlassDemoApp: App {
  var body: some Scene { WindowGroup { Demo() } }
}

let navy = Color(red: 16 / 255, green: 36 / 255, blue: 62 / 255)
let ink = Color(red: 51 / 255, green: 68 / 255, blue: 92 / 255)
let muted = Color(red: 122 / 255, green: 139 / 255, blue: 163 / 255)
let pageColor = Color(red: 243 / 255, green: 246 / 255, blue: 250 / 255)

func png(_ name: String) -> UIImage? {
  guard let path = Bundle.main.path(forResource: name, ofType: "png"), let i = UIImage(contentsOfFile: path),
    let cg = i.cgImage
  else { return nil }
  return UIImage(cgImage: cg, scale: 3, orientation: .up)
}

struct Demo: View {
  var body: some View {
    ZStack(alignment: .bottom) {
      pageColor.ignoresSafeArea()
      GeometryReader { geo in
        if let ui = UIImage(contentsOfFile: Bundle.main.path(forResource: "home", ofType: "png") ?? "") {
          Image(uiImage: ui).resizable().scaledToFit().frame(width: geo.size.width)
            .offset(y: -130)
        }
      }
      .ignoresSafeArea()
      Footer()
    }
  }
}

struct Footer: View {
  @State private var selected = 0
  /// The finger while it drags along the tabs (nil when not).
  @State private var dragX: CGFloat?
  @State private var hover: Int?
  /// How fast the finger moves, for the bubble's stretch.
  @State private var speed: CGFloat = 0

  private let names = ["home", "orders", "family", "records"]
  private let rowHeight: CGFloat = 52

  var body: some View {
    ZStack(alignment: .top) {
      ZStack {
        FadingBlur()
        LinearGradient(
          stops: [.init(color: pageColor.opacity(0), location: 0),
                  .init(color: pageColor.opacity(0.35), location: 0.45),
                  .init(color: pageColor.opacity(0.8), location: 1)],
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
    .frame(height: 8 + 58 + 12 + 52 + 40)
    .environment(\.colorScheme, .light)
    .ignoresSafeArea(edges: .bottom)
    .task { await script() }
  }

  private var searchBar: some View {
    HStack {
      Image(systemName: "magnifyingglass").font(.system(size: 20, weight: .semibold)).foregroundStyle(ink)
      Spacer()
      Text("Search medicines").font(.system(size: 17, weight: .medium)).foregroundStyle(muted)
      Spacer()
      Image(systemName: "viewfinder").font(.system(size: 21, weight: .semibold)).foregroundStyle(ink)
    }
    .padding(.horizontal, 22)
    .frame(height: 58)
    .glassEffect(.regular.interactive(), in: .capsule)
  }

  private var count: Int { names.count + 1 }

  private var tabs: some View {
    GeometryReader { geo in
      let cell = geo.size.width / CGFloat(count)
      let dragging = dragX != nil
      let shown = hover ?? selected
      let centre = dragX ?? (CGFloat(selected) + 0.5) * cell
      let stretch = min(speed / 1400, 0.28)
      ZStack(alignment: .topLeading) {
        HStack(spacing: 0) {
          ForEach(0..<count, id: \.self) { i in
            icon(i, white: false)
              .opacity(i == shown ? 0 : 1)
              .frame(width: cell, height: rowHeight)
          }
        }
        // The pill, or while dragging the bubble, carrying the icon under it.
        icon(shown, white: !dragging)
          .scaleEffect(dragging ? 1.32 : 1)
          .frame(width: dragging ? 92 : 76, height: dragging ? 60 : 48)
          .overlay {
            if dragging {
              // A faint rainbow edge, as the light splits at the rim.
              Capsule()
                .strokeBorder(
                  AngularGradient(colors: [.red, .orange, .yellow, .green, .cyan, .blue, .purple, .red], center: .center),
                  lineWidth: 1.6)
                .opacity(0.5)
                .blur(radius: 0.8)
            }
          }
          .glassEffect(dragging ? .clear.interactive() : .regular.tint(navy.opacity(0.9)).interactive(), in: .capsule)
          .scaleEffect(x: 1 + stretch, y: 1 - stretch * 0.5)
          .position(x: min(max(centre, 46), geo.size.width - 46), y: rowHeight / 2)
      }
    }
    .frame(height: rowHeight)
  }

  @ViewBuilder
  private func icon(_ i: Int, white: Bool) -> some View {
    if i == names.count {
      if let img = png("tab_swara") { Image(uiImage: img).resizable().frame(width: 36, height: 36) }
    } else if i >= 0, i < names.count, let img = png(white ? "tab_\(names[i])_w" : "tab_\(names[i])") {
      Image(uiImage: img).resizable().frame(width: 26, height: 26)
    }
  }

  // MARK: The scripted finger

  private var cellWidth: CGFloat { (UIScreen.main.bounds.width - 24) / CGFloat(count) }

  /// Press on `from`, slide to `to` over `seconds`, hold, let go.
  private func drag(from: Int, to: Int, seconds: Double) async {
    let a = (CGFloat(from) + 0.5) * cellWidth, b = (CGFloat(to) + 0.5) * cellWidth
    let steps = Int(seconds * 60)
    withAnimation(.interactiveSpring(response: 0.25, dampingFraction: 0.75)) {
      dragX = a
      hover = from
    }
    try? await Task.sleep(for: .milliseconds(350))
    for s in 1...steps {
      let t = CGFloat(s) / CGFloat(steps)
      let e = t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2
      let x = a + (b - a) * e
      let v = abs(b - a) / CGFloat(seconds) * (t < 0.5 ? 4 * t : 4 * (1 - t))
      withAnimation(.interactiveSpring(response: 0.22, dampingFraction: 0.78)) {
        dragX = x
        speed = v
        hover = min(count - 1, max(0, Int(x / cellWidth)))
      }
      try? await Task.sleep(for: .milliseconds(16))
    }
    withAnimation(.interactiveSpring(response: 0.3, dampingFraction: 0.7)) { speed = 0 }
    try? await Task.sleep(for: .milliseconds(450))
    withAnimation(.bouncy(duration: 0.5, extraBounce: 0.14)) {
      if to != names.count { selected = to }
      dragX = nil
      hover = nil
    }
  }

  private func script() async {
    try? await Task.sleep(for: .seconds(5))
    await drag(from: 0, to: 3, seconds: 1.6)
    try? await Task.sleep(for: .seconds(1.2))
    await drag(from: 3, to: 1, seconds: 1.0)
    try? await Task.sleep(for: .seconds(1.2))
    withAnimation(.bouncy(duration: 0.5, extraBounce: 0.14)) { selected = 2 }
    try? await Task.sleep(for: .seconds(1.4))
    await drag(from: 2, to: 0, seconds: 0.9)
  }
}

/// The app's smooth fading blur: one system blur faded in by a mask.
struct FadingBlur: UIViewRepresentable {
  func makeUIView(context: Context) -> FadingBlurView { FadingBlurView() }
  func updateUIView(_ view: FadingBlurView, context: Context) {}
}

final class FadingBlurView: UIVisualEffectView {
  private let fade = UIView()
  private let gradient = CAGradientLayer()

  init() {
    super.init(effect: UIBlurEffect(style: .systemThinMaterialLight))
    isUserInteractionEnabled = false
    gradient.colors = [UIColor.black.withAlphaComponent(0).cgColor, UIColor.black.withAlphaComponent(0.25).cgColor,
                       UIColor.black.withAlphaComponent(0.7).cgColor, UIColor.black.cgColor]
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
