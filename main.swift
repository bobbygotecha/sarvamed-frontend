import SwiftUI
import UIKit

/// A preview of SarvaMed's footer with the system tab bar (iOS 26 Liquid
/// Glass, like ChatGPT's): icon-only tabs in the app's icons and navy,
/// Swara last, under the app's glass search bar, over the Home page.
/// Launch with `-variant B` to try the tab bar with its background
/// appearance set to transparent. Plays by itself: it visits each tab.
@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
  var window: UIWindow?

  func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
    let w = UIWindow(frame: UIScreen.main.bounds)
    w.rootViewController = Demo(transparent: false, white: ProcessInfo.processInfo.arguments.contains("B"))
    w.makeKeyAndVisible()
    window = w
    return true
  }
}

let navy = UIColor(red: 16 / 255, green: 36 / 255, blue: 62 / 255, alpha: 1)
let ink = UIColor(red: 51 / 255, green: 68 / 255, blue: 92 / 255, alpha: 1)
let pageColor = UIColor(red: 243 / 255, green: 246 / 255, blue: 250 / 255, alpha: 1)

func png(_ name: String, scale: CGFloat = 3) -> UIImage? {
  guard let path = Bundle.main.path(forResource: name, ofType: "png"), let i = UIImage(contentsOfFile: path),
    let cg = i.cgImage
  else { return nil }
  return UIImage(cgImage: cg, scale: scale, orientation: .up).withRenderingMode(.alwaysOriginal)
}

/// One tab's content: the Home page, scrolled a little, so the glass has
/// something to bend.
final class Page: UIViewController {
  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = pageColor
    let scroll = UIScrollView(frame: view.bounds)
    scroll.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    scroll.contentInsetAdjustmentBehavior = .never
    if let path = Bundle.main.path(forResource: "home", ofType: "png"), let img = UIImage(contentsOfFile: path) {
      let iv = UIImageView(image: img)
      let w = UIScreen.main.bounds.width
      iv.frame = CGRect(x: 0, y: 0, width: w, height: w * img.size.height / img.size.width)
      scroll.addSubview(iv)
      scroll.contentSize = iv.frame.size
      scroll.contentOffset = CGPoint(x: 0, y: 130)
    }
    view.addSubview(scroll)
  }
}

final class Demo: UITabBarController {
  private let transparent: Bool
  private let search = UIHostingController(rootView: SearchBar())
  private let fade: FadeView

  init(transparent: Bool, white: Bool) {
    self.transparent = transparent
    fade = FadeView(to: white ? .white : UIColor(red: 249 / 255, green: 251 / 255, blue: 253 / 255, alpha: 1))
    super.init(nibName: nil, bundle: nil)
  }

  required init?(coder: NSCoder) { fatalError() }

  override func viewDidLoad() {
    super.viewDidLoad()
    let names = ["home", "orders", "family", "records"]
    var vcs: [UIViewController] = names.map { n in
      let vc = Page()
      vc.tabBarItem = UITabBarItem(title: nil, image: png("tab_\(n)"), selectedImage: png("tab_\(n)_on"))
      return vc
    }
    let swara = Page()
    swara.tabBarItem = UITabBarItem(title: nil, image: png("tab_swara"), selectedImage: png("tab_swara"))
    vcs.append(swara)
    setViewControllers(vcs, animated: false)

    tabBar.tintColor = navy
    tabBar.unselectedItemTintColor = ink
    let a = UITabBarAppearance()
    if transparent { a.configureWithTransparentBackground() } else { a.configureWithDefaultBackground() }
    tabBar.standardAppearance = a
    tabBar.scrollEdgeAppearance = a

    fade.isUserInteractionEnabled = false
    view.addSubview(fade)
    search.view.backgroundColor = .clear
    addChild(search)
    view.addSubview(search.view)
    search.didMove(toParent: self)

    // Visit the tabs: Orders, Family, Records, then back Home.
    for (k, i) in [1, 2, 3, 0].enumerated() {
      DispatchQueue.main.asyncAfter(deadline: .now() + 6 + Double(k) * 1.8) { self.selectedIndex = i }
    }
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    let bar = tabBar.frame
    let top = bar.minY - 58 - 6
    search.view.frame = CGRect(x: 0, y: top, width: view.bounds.width, height: 58)
    fade.frame = CGRect(x: 0, y: top - 30, width: view.bounds.width, height: view.bounds.height - top + 30)
    // The tab bar (or the container iOS puts it in) stays on top.
    var v: UIView = tabBar
    while let s = v.superview, s !== view { v = s }
    view.bringSubviewToFront(v)
  }
}

struct SearchBar: View {
  var body: some View {
    HStack {
      Image(systemName: "magnifyingglass").font(.system(size: 20, weight: .semibold)).foregroundStyle(Color(ink))
      Spacer()
      Text("Search medicines").font(.system(size: 17, weight: .medium))
        .foregroundStyle(Color(red: 122 / 255, green: 139 / 255, blue: 163 / 255))
      Spacer()
      Image(systemName: "viewfinder").font(.system(size: 21, weight: .semibold)).foregroundStyle(Color(ink))
    }
    .padding(.horizontal, 22)
    .frame(height: 58)
    .glassEffect(.regular.interactive(), in: .capsule)
    .padding(.horizontal, 16)
    .environment(\.colorScheme, .light)
  }
}

/// The app's fading blur behind the footer.
final class FadeView: UIView {
  private let blur = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterialLight))
  private let fadeMask = UIView()
  private let g = CAGradientLayer()
  private let wash = CAGradientLayer()

  /// The colour the page fades to under the tab bar: the tone the glass
  /// takes on, so the bar's capsule melts into it.
  init(to under: UIColor) {
    super.init(frame: .zero)
    g.colors = [UIColor.black.withAlphaComponent(0).cgColor, UIColor.black.withAlphaComponent(0.25).cgColor,
                UIColor.black.withAlphaComponent(0.7).cgColor, UIColor.black.cgColor]
    g.locations = [0, 0.14, 0.32, 0.55]
    fadeMask.layer.addSublayer(g)
    blur.mask = fadeMask
    addSubview(blur)
    wash.colors = [pageColor.withAlphaComponent(0).cgColor, pageColor.withAlphaComponent(0.45).cgColor,
                   under.withAlphaComponent(0.92).cgColor, under.cgColor]
    wash.locations = [0, 0.3, 0.55, 0.75]
    layer.addSublayer(wash)
  }

  required init?(coder: NSCoder) { fatalError() }

  override func layoutSubviews() {
    super.layoutSubviews()
    blur.frame = bounds
    fadeMask.frame = bounds
    g.frame = bounds
    wash.frame = bounds
  }
}
