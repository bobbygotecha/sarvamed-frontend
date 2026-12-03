import Flutter
import UIKit

#if canImport(ActivityKit)
  import ActivityKit
#endif

/// The same type is declared in the SarvaMed widget extension; ActivityKit
/// matches the two by name and shape.
@available(iOS 16.1, *)
public struct OrderActivityAttributes: ActivityAttributes {
  public struct ContentState: Codable, Hashable {
    public var status: String
    public var eta: String?
    public var progress: Double
  }
  public var orderId: String
  public var who: String
}

public class OrderActivityPlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "sarvamed/order_activity", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(OrderActivityPlugin(), channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard #available(iOS 16.1, *) else { return result(nil) }
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "show":
      show(args)
      result(nil)
    case "end":
      end(delivered: args["delivered"] as? Bool ?? false)
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  @available(iOS 16.1, *)
  private func show(_ a: [String: Any]) {
    guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
    let orderId = a["orderId"] as? String ?? ""
    let state = OrderActivityAttributes.ContentState(
      status: a["status"] as? String ?? "On the way",
      eta: a["eta"] as? String,
      progress: (a["progress"] as? NSNumber)?.doubleValue ?? 0)
    if let running = Activity<OrderActivityAttributes>.activities.first(where: { $0.attributes.orderId == orderId }) {
      Task { await running.update(using: state) }
      return
    }
    for old in Activity<OrderActivityAttributes>.activities {
      Task { await old.end(dismissalPolicy: .immediate) }
    }
    let attrs = OrderActivityAttributes(orderId: orderId, who: a["who"] as? String ?? "")
    _ = try? Activity.request(attributes: attrs, contentState: state, pushType: nil)
  }

  @available(iOS 16.1, *)
  private func end(delivered: Bool) {
    for a in Activity<OrderActivityAttributes>.activities {
      let final = OrderActivityAttributes.ContentState(status: "Delivered", eta: nil, progress: 1)
      Task {
        await a.end(using: delivered ? final : nil, dismissalPolicy: delivered ? .after(.now.addingTimeInterval(30 * 60)) : .immediate)
      }
    }
  }
}
