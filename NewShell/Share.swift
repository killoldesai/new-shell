import SwiftUI

/// A home with the crab waving from it, in scene coordinates: 576 wide, 1400 tall.
struct HomePicture: View {
    let shell: Int
    let k: Double

    var body: some View {
        ZStack(alignment: .topLeading) {
            Image("home\(shell)").resizable().at(0, 0, 576, 1400)
            CrabView(pose: Pose(kind: .proud), food: nil, eating: false, t: 0, calm: true).at(106, 664, 260, 252)
        }
        .frame(width: 576, height: 1400, alignment: .topLeading)
        .scaleEffect(k, anchor: .topLeading)
        .frame(width: 576 * k, height: 1400 * k, alignment: .topLeading)
        .accessibilityHidden(true)
    }
}

/// A wide window onto a home. It fills the page on every iPhone.
struct HomeWindow: View {
    let shell: Int
    let height: Double
    /// First scene line to show.
    let top: Double
    let label: String

    var body: some View {
        GeometryReader { geo in
            let k = max(geo.size.width / 576, 0.1)
            HomePicture(shell: shell, k: k).offset(y: -top * k)
        }
        .frame(height: height)
        .clipShape(.rect(cornerRadius: 18))
        .accessibilityElement(children: .ignore).accessibilityLabel(label)
    }
}

/// The number on the moon.
struct MoonText: View {
    let n: Int
    let word: String

    var body: some View {
        VStack(spacing: 0) {
            Text("\(n)").font(.custom("Caprasimo-Regular", fixedSize: 76)).frame(height: 68)
            Text(n == 1 ? word : word + "s").font(.system(size: 19, weight: .semibold))
        }
        .minimumScaleFactor(0.5).lineLimit(1)
        .foregroundStyle(Color(hex: 0x2B2140))
        .frame(width: 150, height: 180).padding(.horizontal, 12)
    }
}

/// The picture people share: 9:16. It never holds typed words, the item, dates or any name.
struct ShareCard: View {
    static let size = CGSize(width: 360, height: 640)
    let shell: Int
    /// nil when the days are hidden.
    let days: Int?

    /// The striped shell and the lighthouse are tall, so the words get smaller and higher.
    private var tall: Bool { shell == 4 || shell == 8 }

    var body: some View {
        ZStack(alignment: .topLeading) {
            HomePicture(shell: shell, k: 0.625)
            if let days {
                MoonText(n: days, word: "day").scaleEffect(0.625, anchor: .topLeading)
                    .frame(width: 109, height: 113, alignment: .topLeading).offset(x: 204, y: 54)
            }
            Text(days == nil ? "My crab ate the text." : "Fed it to my crab instead.")
                .font(.custom("Caprasimo-Regular", fixedSize: tall ? 24 : 31))
                .multilineTextAlignment(.center).lineLimit(tall ? 1 : 2).minimumScaleFactor(0.7)
                .frame(width: tall ? 338 : 260)
                .frame(width: 360).offset(y: tall ? 250 : 262)
            Text("New Shell").font(.custom("Caprasimo-Regular", fixedSize: 18))
                .frame(width: 360).offset(y: 596)
        }
        .foregroundStyle(Color.cream)
        .shadow(color: .black.opacity(0.35), radius: 3, y: 1)
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        .clipped()
    }
}

struct SharePage: View {
    let store: Store
    @State private var picture: Image?

    private var card: ShareCard {
        ShareCard(shell: store.homeShell, days: store.state.showDays ? store.progress.totalDays : nil)
    }

    var body: some View {
        PageFrame(title: "Share") {
            VStack(spacing: 14) {
                card.scaleEffect(256 / ShareCard.size.width)
                    .frame(width: 256, height: 455)
                    .clipShape(.rect(cornerRadius: 18))
                    .shadow(color: .black.opacity(0.4), radius: 10, y: 6)
                    .accessibilityElement(children: .ignore).accessibilityLabel("Picture to share")
                Toggle("Show my days", isOn: Binding(get: { store.state.showDays }, set: { store.state.showDays = $0 }))
                    .tint(Color.coral).padding(.horizontal, 16).frame(minHeight: 56)
                    .background(Color.panel, in: .rect(cornerRadius: 18))
                if let picture {
                    ShareLink(item: picture, preview: SharePreview("New Shell", image: picture)) { Text("Share picture") }
                        .buttonStyle(MainButton())
                } else {
                    Button("Share picture") {}.buttonStyle(MainButton()).disabled(true)
                }
                Text("Never includes what you fed it or anyone's name.")
                    .font(.footnote).foregroundStyle(Color.mist).multilineTextAlignment(.center)
            }
        }
        .task(id: store.state.showDays) { draw() }
    }

    /// 1080 x 1920, the size TikTok, Reels and Stories use.
    private func draw() {
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        renderer.isOpaque = true
        picture = renderer.uiImage.map { Image(uiImage: $0) }
    }
}

/// Shown once for each new home, and only on the home screen.
struct ArrivePage: View {
    let store: Store
    @State private var sharing = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        GeometryReader { geo in
            let k = max(geo.size.width / 393 * 0.832, 0.1)
            HomePicture(shell: store.homeShell, k: k)
                .offset(x: geo.size.width / 2 - 288 * k, y: geo.size.height * 0.665 - 930 * k)
        }
        .background(Color.night)
        .ignoresSafeArea()
        .overlay(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 12) {
                Text("New shell: \(store.home.name)").font(.display(28)).accessibilityAddTraits(.isHeader)
                Text("\(plural(store.progress.totalDays, "day")) in total. \(store.state.crabName) packed everything and moved in.")
                    .foregroundStyle(Color.mist).fixedSize(horizontal: false, vertical: true)
                Button("Keep going") { dismiss() }.buttonStyle(MainButton())
                Button("Share my crab") { sharing = true }.buttonStyle(GhostButton())
            }
            .foregroundStyle(Color.cream)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(EdgeInsets(top: 22, leading: 20, bottom: 12, trailing: 20))
            .background {
                UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28).fill(Color.cloth).ignoresSafeArea(edges: .bottom)
            }
        }
        .fullScreenCover(isPresented: $sharing) { SharePage(store: store) }
    }
}
