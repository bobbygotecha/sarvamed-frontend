import Flutter
import SwiftUI
import UIKit

/// Apple's segmented control (iOS 26, on Liquid Glass), for a row of choices
/// inside a page. Dart sends `labels` and `index`; the view calls back
/// `select` with the chosen index.
final class GlassSegmentedFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
  }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?)
    -> FlutterPlatformView
  {
    let channel = FlutterMethodChannel(
      name: "uikit_tab_bar/segmented_\(viewId)", binaryMessenger: messenger)
    if #available(iOS 26.0, *) {
      return GlassSegmentedPlatformView(frame: frame, channel: channel, args: args as? [String: Any] ?? [:])
    }
    return EmptyPlatformView()
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }
}

@available(iOS 26.0, *)
final class GlassSegmentedModel: ObservableObject {
  @Published var labels: [String] = []
  @Published var index = 0
  var onSelect: (Int) -> Void = { _ in }

  func apply(_ a: [String: Any]) {
    if let l = a["labels"] as? [String] { labels = l }
    if let i = a["index"] as? Int { index = i }
  }
}

@available(iOS 26.0, *)
struct GlassSegmentedView: View {
  @ObservedObject var model: GlassSegmentedModel

  var body: some View {
    Picker(
      "",
      selection: Binding(
        get: { model.index },
        set: { i in
          model.index = i
          model.onSelect(i)
        })
    ) {
      ForEach(Array(model.labels.enumerated()), id: \.offset) { i, label in
        Text(label).tag(i)
      }
    }
    .pickerStyle(.segmented)
    .controlSize(.large)
    .labelsHidden()
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    // the app is light; don't follow the phone's dark mode (that gave white
    // labels on a grey track)
    .environment(\.colorScheme, .light)
  }
}

@available(iOS 26.0, *)
final class GlassSegmentedPlatformView: NSObject, FlutterPlatformView {
  private let host = UIView()
  private let model = GlassSegmentedModel()
  private let hosting: UIHostingController<GlassSegmentedView>
  private let channel: FlutterMethodChannel

  init(frame: CGRect, channel: FlutterMethodChannel, args: [String: Any]) {
    self.channel = channel
    model.apply(args)
    hosting = UIHostingController(rootView: GlassSegmentedView(model: model))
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
    model.onSelect = { [weak self] i in self?.channel.invokeMethod("select", arguments: i) }
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      if call.method == "update", let a = call.arguments as? [String: Any] {
        withAnimation(.snappy) { self.model.apply(a) }
        result(nil)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
  }

  func view() -> UIView { host }
}
