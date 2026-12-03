import ActivityKit
import SwiftUI
import WidgetKit

// What the app last shared: today's doses and the active order.
/// The app's language: SarvaMed writes its own words for these labels (Hindi
/// when the app is in Hindi) to the shared group; English if it hasn't yet.
enum Lx {
  static var map: [String: String] {
    guard let raw = UserDefaults(suiteName: Snapshot.group)?.string(forKey: "labels"),
      let d = raw.data(using: .utf8),
      let m = try? JSONDecoder().decode([String: String].self, from: d)
    else { return [:] }
    return m
  }
}

/// [en] in the app's language, with {0}, {1}… filled in.
func L(_ en: String, _ args: String...) -> String {
  var s = Lx.map[en] ?? en
  for (i, a) in args.enumerated() { s = s.replacingOccurrences(of: "{\(i)}", with: a) }
  return s
}

struct Snapshot: Codable {
  struct Next: Codable { let who: String; let name: String; let time: String; let at: String? }
  struct Person: Codable { let who: String; let left: Int; let total: Int }
  struct Order: Codable { let status: String; let eta: String?; let who: String }
  struct Emergency: Codable { let name: String; let blood: String?; let allergies: String; let contact: String? }
  let next: Next?
  let taken: Int
  let total: Int
  let people: [Person]
  let order: Order?
  var emergency: Emergency? = nil

  static let group = "group.com.sarvamed.sarvamed"

  static func load() -> Snapshot? {
    guard let raw = UserDefaults(suiteName: group)?.string(forKey: "snapshot"),
      let data = raw.data(using: .utf8)
    else { return nil }
    return try? JSONDecoder().decode(Snapshot.self, from: data)
  }

  static let sample = Snapshot(
    next: Next(who: "Papa", name: "Metformin 500 mg", time: "8:00 PM", at: nil),
    taken: 4, total: 7,
    people: [Person(who: "Papa", left: 2, total: 4), Person(who: "Maa", left: 0, total: 2), Person(who: "You", left: 1, total: 1)],
    order: Order(status: "On the way", eta: "7:30 PM", who: "Papa"))
}

struct Entry: TimelineEntry {
  let date: Date
  let snap: Snapshot?
}

struct Provider: TimelineProvider {
  func placeholder(in context: Context) -> Entry { Entry(date: .now, snap: .sample) }
  func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
    completion(Entry(date: .now, snap: context.isPreview ? .sample : (Snapshot.load() ?? .sample)))
  }
  func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
    let entry = Entry(date: .now, snap: Snapshot.load())
    completion(Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(30 * 60))))
  }
}

let navy = Color(red: 0.063, green: 0.141, blue: 0.243)
let sapphire = Color(red: 0.098, green: 0.227, blue: 0.396)
let mint = Color(red: 0.49, green: 0.88, blue: 0.71)
let teal = Color(red: 0.58, green: 0.83, blue: 0.81)

struct Ring: View {
  let taken: Int
  let total: Int
  var body: some View {
    ZStack {
      Circle().stroke(Color.white.opacity(0.15), lineWidth: 5)
      Circle()
        .trim(from: 0, to: total == 0 ? 0 : CGFloat(taken) / CGFloat(total))
        .stroke(mint, style: StrokeStyle(lineWidth: 5, lineCap: .round))
        .rotationEffect(.degrees(-90))
      Text("\(taken)/\(total)").font(.system(size: 12, weight: .heavy, design: .rounded)).foregroundStyle(.white)
    }
  }
}

struct NextDose: View {
  let snap: Snapshot
  var body: some View {
    VStack(alignment: .leading, spacing: 3) {
      Text(snap.next == nil ? "ALL DONE" : "NEXT DOSE")
        .font(.system(size: 10, weight: .heavy)).tracking(1).foregroundStyle(teal)
      if let n = snap.next {
        Text(n.name).font(.system(size: 15, weight: .bold)).foregroundStyle(.white).lineLimit(2)
        Text("\(n.who) · \(n.time)").font(.system(size: 12, weight: .medium)).foregroundStyle(.white.opacity(0.75))
      } else {
        Text(L("Everyone’s doses are done for today")).font(.system(size: 14, weight: .bold)).foregroundStyle(.white).lineLimit(3)
      }
    }
  }
}

struct TodayView: View {
  @Environment(\.widgetFamily) var family
  let entry: Entry

  var body: some View {
    let snap = entry.snap ?? .sample
    switch family {
    case .accessoryRectangular:
      VStack(alignment: .leading, spacing: 1) {
        Text(snap.next == nil ? L("Doses done") : L("Next dose · {0}", snap.next!.time)).font(.system(size: 12, weight: .semibold))
        Text(snap.next.map { "\($0.who): \($0.name)" } ?? "\(snap.taken) of \(snap.total) taken")
          .font(.system(size: 14, weight: .bold)).lineLimit(1)
        Text(L("{0} of {1} taken today", "\(snap.taken)", "\(snap.total)")).font(.system(size: 11)).foregroundStyle(.secondary)
      }
    case .accessoryCircular:
      Gauge(value: Double(snap.taken), in: 0...Double(max(snap.total, 1))) {
        Image(systemName: "pills.fill")
      } currentValueLabel: { Text("\(snap.taken)") }
        .gaugeStyle(.accessoryCircularCapacity)
    case .systemMedium:
      HStack(alignment: .top, spacing: 14) {
        VStack(alignment: .leading, spacing: 8) {
          NextDose(snap: snap)
          Spacer(minLength: 0)
          if let o = snap.order {
            HStack(spacing: 5) {
              Image(systemName: "shippingbox.fill").font(.system(size: 11))
              Text(o.eta == nil ? o.status : "\(o.status) · \(o.eta!)").font(.system(size: 11, weight: .semibold)).lineLimit(1)
            }.foregroundStyle(mint)
          }
        }
        Spacer(minLength: 0)
        VStack(alignment: .leading, spacing: 6) {
          ForEach(snap.people.prefix(4), id: \.who) { p in
            HStack(spacing: 6) {
              Circle().fill(p.left == 0 ? mint : Color.orange).frame(width: 7, height: 7)
              Text(p.who).font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
              Spacer(minLength: 4)
              Text(p.left == 0 ? L("done") : L("{0} left", "\(p.left)")).font(.system(size: 11, weight: .medium)).foregroundStyle(.white.opacity(0.7))
            }
          }
        }.frame(width: 112)
      }
    default:
      VStack(alignment: .leading) {
        HStack {
          Image(systemName: "pills.fill").font(.system(size: 14, weight: .bold)).foregroundStyle(mint)
          Spacer()
          Ring(taken: snap.taken, total: snap.total).frame(width: 34, height: 34)
        }
        Spacer(minLength: 0)
        NextDose(snap: snap)
      }
    }
  }
}

extension View {
  @ViewBuilder func sarvaBackground() -> some View {
    if #available(iOS 17.0, *) {
      containerBackground(for: .widget) {
        LinearGradient(colors: [sapphire, navy], startPoint: .topLeading, endPoint: .bottomTrailing)
      }
    } else {
      padding().background(LinearGradient(colors: [sapphire, navy], startPoint: .topLeading, endPoint: .bottomTrailing))
    }
  }
}

struct TodayWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "SarvaMedWidget", provider: Provider()) { entry in
      TodayView(entry: entry)
        .sarvaBackground()
        .widgetURL(URL(string: "sarvamed://open/doses?homeWidget"))
    }
    .configurationDisplayName("Today’s doses")
    .description("The next dose for your family and how many are done.")
    .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular])
  }
}

struct OrderView: View {
  let entry: Entry
  var body: some View {
    let o = (entry.snap ?? .sample).order
    VStack(alignment: .leading, spacing: 4) {
      Image(systemName: "shippingbox.fill").font(.system(size: 16, weight: .bold)).foregroundStyle(mint)
      Spacer(minLength: 0)
      Text(o == nil ? "NO ACTIVE ORDER" : o!.status.uppercased())
        .font(.system(size: 10, weight: .heavy)).tracking(1).foregroundStyle(teal)
      if let o = o {
        Text(o.eta.map { L("Arriving {0}", $0) } ?? L("Being prepared")).font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
        Text(L("For {0}", o.who)).font(.system(size: 12, weight: .medium)).foregroundStyle(.white.opacity(0.75))
      } else {
        Text(L("Upload a prescription to order")).font(.system(size: 13, weight: .bold)).foregroundStyle(.white).lineLimit(3)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

struct OrderWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "SarvaMedOrderWidget", provider: Provider()) { entry in
      OrderView(entry: entry)
        .sarvaBackground()
        .widgetURL(URL(string: "sarvamed://open/order?homeWidget"))
    }
    .configurationDisplayName("Order status")
    .description("Where your medicines are.")
    .supportedFamilies([.systemSmall])
  }
}

struct EmergencyView: View {
  @Environment(\.widgetFamily) var family
  let entry: Entry
  var body: some View {
    if let e = entry.snap?.emergency {
      switch family {
      case .accessoryRectangular:
        VStack(alignment: .leading, spacing: 1) {
          HStack(spacing: 4) {
            Image(systemName: "staroflife.fill").font(.system(size: 11, weight: .bold))
            Text("\(e.name)\(e.blood.map { " · \($0)" } ?? "")").font(.system(size: 13, weight: .bold)).lineLimit(1)
          }
          Text(e.allergies).font(.system(size: 12, weight: .semibold)).lineLimit(1)
          if let c = e.contact { Text(c).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1) }
        }
      default:
        VStack(alignment: .leading, spacing: 3) {
          HStack {
            Image(systemName: "staroflife.fill").font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
            Spacer()
            if let b = e.blood { Text(b).font(.system(size: 22, weight: .heavy, design: .rounded)).foregroundStyle(.white) }
          }
          Spacer(minLength: 0)
          Text(L("EMERGENCY")).font(.system(size: 10, weight: .heavy)).tracking(1).foregroundStyle(.white.opacity(0.85))
          Text(e.name).font(.system(size: 14, weight: .bold)).foregroundStyle(.white).lineLimit(1)
          Text(e.allergies).font(.system(size: 11, weight: .semibold)).foregroundStyle(.white.opacity(0.9)).lineLimit(2)
        }
      }
    } else {
      VStack(alignment: .leading, spacing: 2) {
        Image(systemName: "staroflife.fill")
        Text(L("Turn on the lock-screen widget in SarvaMed’s Emergency card")).font(.system(size: 11, weight: .semibold)).lineLimit(3)
      }
      .foregroundStyle(family == .accessoryRectangular ? Color.primary : Color.white)
    }
  }
}

let crimson = Color(red: 0.73, green: 0.24, blue: 0.22)

struct EmergencyWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "SarvaMedEmergencyWidget", provider: Provider()) { entry in
      EmergencyView(entry: entry)
        .emergencyBackground()
        .widgetURL(URL(string: "sarvamed://open/emergency?homeWidget"))
    }
    .configurationDisplayName("Emergency")
    .description("Blood group, allergies and who to call, on your lock screen.")
    .supportedFamilies([.accessoryRectangular, .systemSmall])
  }
}

extension View {
  @ViewBuilder func emergencyBackground() -> some View {
    if #available(iOS 17.0, *) {
      containerBackground(for: .widget) {
        LinearGradient(colors: [Color(red: 0.82, green: 0.33, blue: 0.30), crimson], startPoint: .topLeading, endPoint: .bottomTrailing)
      }
    } else {
      padding().background(crimson)
    }
  }
}

// The order Live Activity. Same type as in the order_activity plugin.
struct OrderActivityAttributes: ActivityAttributes {
  public struct ContentState: Codable, Hashable {
    var status: String
    var eta: String?
    var progress: Double
  }
  var orderId: String
  var who: String
}

struct OrderProgress: View {
  let progress: Double
  var body: some View {
    GeometryReader { g in
      ZStack(alignment: .leading) {
        Capsule().fill(Color.white.opacity(0.18))
        Capsule().fill(mint).frame(width: max(14, g.size.width * progress))
        Image(systemName: "bicycle")
          .font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
          .offset(x: max(0, g.size.width * progress - 18), y: -16)
      }
    }
    .frame(height: 6)
  }
}

struct OrderLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: OrderActivityAttributes.self) { context in
      VStack(alignment: .leading, spacing: 10) {
        HStack {
          Image(systemName: "shippingbox.fill").foregroundStyle(mint)
          Text("SarvaMed").font(.system(size: 13, weight: .heavy)).foregroundStyle(.white.opacity(0.8))
          Spacer()
          Text(L("For {0}", context.attributes.who)).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white.opacity(0.7))
        }
        HStack(alignment: .firstTextBaseline) {
          Text(context.state.status).font(.system(size: 20, weight: .bold)).foregroundStyle(.white)
          Spacer()
          if let eta = context.state.eta {
            Text(eta).font(.system(size: 20, weight: .bold, design: .rounded)).foregroundStyle(mint)
          }
        }
        OrderProgress(progress: context.state.progress).padding(.top, 14)
      }
      .padding(16)
      .activityBackgroundTint(navy)
      .activitySystemActionForegroundColor(.white)
      .widgetURL(URL(string: "sarvamed://open/order?homeWidget"))
    } dynamicIsland: { context in
      DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          Label("SarvaMed", systemImage: "shippingbox.fill").font(.system(size: 13, weight: .bold)).foregroundStyle(mint)
        }
        DynamicIslandExpandedRegion(.trailing) {
          Text(context.state.eta ?? "").font(.system(size: 15, weight: .bold, design: .rounded))
        }
        DynamicIslandExpandedRegion(.bottom) {
          VStack(alignment: .leading, spacing: 12) {
            Text(L("{0} · for {1}", context.state.status, context.attributes.who)).font(.system(size: 15, weight: .semibold))
            OrderProgress(progress: context.state.progress)
          }
        }
      } compactLeading: {
        Image(systemName: "shippingbox.fill").foregroundStyle(mint)
      } compactTrailing: {
        Text(context.state.eta ?? context.state.status).font(.system(size: 13, weight: .bold, design: .rounded))
      } minimal: {
        Image(systemName: "shippingbox.fill").foregroundStyle(mint)
      }
      .widgetURL(URL(string: "sarvamed://open/order?homeWidget"))
    }
  }
}

@main
struct SarvaMedWidgets: WidgetBundle {
  var body: some Widget {
    TodayWidget()
    OrderWidget()
    EmergencyWidget()
    OrderLiveActivity()
  }
}
