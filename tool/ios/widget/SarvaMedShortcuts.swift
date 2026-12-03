import AppIntents
import Foundation

// Siri and Shortcuts: answers from what the app last shared with its widgets.

private struct Shared: Decodable {
  struct Next: Decodable { let who: String; let name: String; let time: String }
  struct Person: Decodable { let who: String; let left: Int; let total: Int }
  struct Order: Decodable { let status: String; let eta: String?; let who: String }
  let next: Next?
  let taken: Int
  let total: Int
  let people: [Person]
  let order: Order?

  static var current: Shared? {
    guard let raw = UserDefaults(suiteName: "group.com.sarvamed.sarvamed")?.string(forKey: "snapshot"),
      let data = raw.data(using: .utf8)
    else { return nil }
    return try? JSONDecoder().decode(Shared.self, from: data)
  }
}

@available(iOS 16.0, *)
struct NextDoseIntent: AppIntent {
  static var title: LocalizedStringResource = "Next dose"
  static var description = IntentDescription("Who takes which medicine next, and when.")

  func perform() async throws -> some IntentResult & ProvidesDialog {
    guard let s = Shared.current else { return .result(dialog: "Open SarvaMed once so I can see today’s doses.") }
    guard let n = s.next else { return .result(dialog: "All of today’s doses are done.") }
    return .result(dialog: "\(n.who) takes \(n.name) at \(n.time).")
  }
}

@available(iOS 16.0, *)
struct DosesTodayIntent: AppIntent {
  static var title: LocalizedStringResource = "Today’s doses"
  static var description = IntentDescription("Whether everyone in the family has taken their medicines today.")

  func perform() async throws -> some IntentResult & ProvidesDialog {
    guard let s = Shared.current, !s.people.isEmpty else { return .result(dialog: "Open SarvaMed once so I can see today’s doses.") }
    let lines = s.people.map { p -> String in
      let name = p.who == "You" ? "You have" : "\(p.who) has"
      return p.left == 0 ? "\(name) taken all \(p.total)." : "\(name) \(p.left) of \(p.total) still to take."
    }
    return .result(dialog: "\(lines.joined(separator: " "))")
  }
}

@available(iOS 16.0, *)
struct OrderStatusIntent: AppIntent {
  static var title: LocalizedStringResource = "Delivery status"
  static var description = IntentDescription("Where your SarvaMed order is.")

  func perform() async throws -> some IntentResult & ProvidesDialog {
    guard let o = Shared.current?.order else { return .result(dialog: "You have no order on the way right now.") }
    return .result(dialog: "Your order for \(o.who) is \(o.status.lowercased())\(o.eta.map { ", arriving by \($0)" } ?? "").")
  }
}

@available(iOS 16.0, *)
struct OpenDosesIntent: AppIntent {
  static var title: LocalizedStringResource = "Open today’s doses"
  static var openAppWhenRun = true

  func perform() async throws -> some IntentResult {
    UserDefaults(suiteName: "group.com.sarvamed.sarvamed")?.set("DoseTracker", forKey: "openScreen")
    return .result()
  }
}

@available(iOS 17.0, *)
struct SarvaMedShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: DosesTodayIntent(),
      phrases: ["Did everyone take their medicine in \(.applicationName)", "Today’s doses in \(.applicationName)"],
      shortTitle: "Today’s doses", systemImageName: "pills.fill")
    AppShortcut(
      intent: NextDoseIntent(),
      phrases: ["Next dose in \(.applicationName)", "What’s the next medicine in \(.applicationName)"],
      shortTitle: "Next dose", systemImageName: "clock.fill")
    // Not "order": "my SarvaMed order" goes to Siri's own order tracking,
    // which searches Mail and Messages instead of asking the app.
    AppShortcut(
      intent: OrderStatusIntent(),
      phrases: [
        "\(.applicationName) delivery status",
        "Track my \(.applicationName) delivery",
        "Where are my medicines in \(.applicationName)",
        "When will my \(.applicationName) medicines arrive",
      ],
      shortTitle: "Delivery status", systemImageName: "shippingbox.fill")
    AppShortcut(
      intent: OpenDosesIntent(),
      phrases: ["Open doses in \(.applicationName)"],
      shortTitle: "Open doses", systemImageName: "list.bullet")
  }
}
