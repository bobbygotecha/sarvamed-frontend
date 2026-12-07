import SwiftUI
import UIKit

@main
struct GlassDemoApp: App {
    var body: some Scene { WindowGroup { DemoView() } }
}

/// A preview of SarvaMed's footer on Apple's real Liquid Glass (iOS 26):
/// a glass search bar, and tabs with no bar around them where the open tab
/// sits in a navy glass pill that morphs from tab to tab. Plays by itself.
struct DemoView: View {
    @State private var sel = 0
    @State private var showName = false
    @State private var scroll: CGFloat = 0
    @Namespace private var ns

    private let icons = ["house", "bag", "person.2", "doc.text", "person"]
    private let filled = ["house.fill", "bag.fill", "person.2.fill", "doc.text.fill", "person.fill"]
    private let names = ["Home", "Orders", "Family", "Records", "Account"]
    private let navy = Color(red: 16 / 255, green: 36 / 255, blue: 62 / 255)
    private let ink = Color(red: 51 / 255, green: 68 / 255, blue: 92 / 255)
    private let muted = Color(red: 122 / 255, green: 139 / 255, blue: 163 / 255)
    private let page = Color(red: 243 / 255, green: 246 / 255, blue: 250 / 255)

    var body: some View {
        ZStack(alignment: .bottom) {
            page.ignoresSafeArea()
            VStack(spacing: 0) {
                if let ui = UIImage(contentsOfFile: Bundle.main.path(forResource: "home", ofType: "png") ?? "") {
                    Image(uiImage: ui).resizable().scaledToFit()
                }
                Spacer(minLength: 0)
            }
            .offset(y: scroll)
            .ignoresSafeArea(edges: .bottom)

            // The page fades into the background under the tabs.
            LinearGradient(stops: [.init(color: page.opacity(0), location: 0), .init(color: page.opacity(0.85), location: 0.45), .init(color: page, location: 0.75)], startPoint: .top, endPoint: .bottom)
                .frame(height: 190)
                .allowsHitTesting(false)
                .ignoresSafeArea(edges: .bottom)

            GlassEffectContainer(spacing: 24) {
                VStack(spacing: 14) {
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
                    .padding(.horizontal, 16)

                    HStack(spacing: 0) {
                        ForEach(0..<5, id: \.self) { i in
                            Group {
                                if sel == i {
                                    // The open tab: its icon sits on a navy glass pill,
                                    // which morphs from tab to tab.
                                    HStack(spacing: 6) {
                                        Image(systemName: filled[i]).font(.system(size: 21, weight: .semibold))
                                        if showName {
                                            Text(names[i]).font(.system(size: 13, weight: .bold)).lineLimit(1).fixedSize()
                                        }
                                    }
                                    .foregroundStyle(Color.white)
                                    .padding(.horizontal, showName ? 16 : 24)
                                    .frame(height: 48)
                                    .glassEffect(.regular.tint(navy.opacity(0.85)).interactive(), in: .capsule)
                                    .glassEffectID("pill", in: ns)
                                } else {
                                    Image(systemName: icons[i])
                                        .font(.system(size: 21, weight: .semibold))
                                        .foregroundStyle(ink)
                                        .frame(height: 48)
                                }
                            }
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .contentShape(Rectangle())
                            .onTapGesture { withAnimation(.bouncy(duration: 0.55, extraBounce: 0.15)) { sel = i } }
                        }
                    }
                    .padding(.horizontal, 12)
                }
            }
            .padding(.bottom, 6)
        }
        .task { await play() }
        .statusBarHidden(false)
    }

    private func pause(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1_000_000_000)) }

    /// The script: scroll so the page moves under the glass, then switch
    /// tabs with icons only, then again with the name in the pill.
    private func play() async {
        await pause(1.2)
        withAnimation(.easeInOut(duration: 2.2)) { scroll = -330 }
        await pause(2.6)
        withAnimation(.easeInOut(duration: 1.8)) { scroll = -120 }
        await pause(2.2)
        for name in [false, true] {
            if name {
                withAnimation(.bouncy(duration: 0.5)) { showName = true }
                await pause(1.0)
            }
            for i in [1, 2, 3, 4, 1, 0] {
                withAnimation(.bouncy(duration: 0.55, extraBounce: 0.15)) { sel = i }
                await pause(1.15)
            }
        }
        await pause(1.0)
    }
}
