import SwiftUI

/// A home with the crab waving from it, in scene coordinates: 576 wide, 1400 tall.
struct HomePicture: View {
    let shell: Int
    let colour: CrabColour
    var wide = false
    let k: Double

    var body: some View {
        ZStack(alignment: .topLeading) {
            Beach(shell: shell, wide: wide)
            CrabView(pose: Pose(kind: .proud), colour: colour, food: nil, eating: false, t: 0, calm: true).at(106, 664, 260, 252)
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
    let colour: CrabColour
    /// First scene line to show, and how many.
    let top: Double, lines: Double
    let label: String

    var body: some View {
        GeometryReader { geo in
            let k = max(geo.size.width / 576, 0.1)
            HomePicture(shell: shell, colour: colour, k: k).offset(y: -top * k)
        }
        .aspectRatio(576 / lines, contentMode: .fit)
        .clipShape(.rect(cornerRadius: 18))
        .accessibilityElement(children: .ignore).accessibilityLabel(label)
    }
}

/// The number on the moon.
struct MoonText: View {
    let n: Int
    let seconds: Bool

    var body: some View {
        VStack(spacing: 0) {
            Text("\(n)").font(.custom("Caprasimo-Regular", fixedSize: 76)).frame(height: 68)
            Text(seconds ? tr("moon \(n) seconds") : tr("moon \(n) days")).font(.system(size: 19, weight: .semibold))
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
    var colour = CrabColour.coral
    /// nil when the days are hidden.
    let days: Int?

    /// The striped shell and the lighthouse are tall, so the words get smaller and higher.
    private var tall: Bool { shell == 4 || shell == 8 }

    var body: some View {
        ZStack(alignment: .topLeading) {
            HomePicture(shell: shell, colour: colour, k: 0.625)
            if let days {
                MoonText(n: days, seconds: false).scaleEffect(0.625, anchor: .topLeading)
                    .frame(width: 109, height: 113, alignment: .topLeading).offset(x: 204, y: 54)
            }
            Text(days == nil ? tr("My crab ate the text.") : tr("Fed it to my crab instead."))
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
    var pushed = false
    @State private var picture: Image?

    private var card: ShareCard {
        ShareCard(shell: store.homeShell, colour: store.colour, days: store.state.showDays ? store.progress.totalDays : nil)
    }

    var body: some View {
        PageFrame(title: tr("Share"), tour: .share, store: store, pushed: pushed) {
            VStack(spacing: 14) {
                card.scaleEffect(256 / ShareCard.size.width)
                    .frame(width: 256, height: 455)
                    .clipShape(.rect(cornerRadius: 18))
                    .shadow(color: .black.opacity(0.4), radius: 10, y: 6)
                    .accessibilityElement(children: .ignore).accessibilityLabel("Picture to share").spot(.card)
                Toggle("Show my days", isOn: Binding(get: { store.state.showDays }, set: { store.state.showDays = $0 }))
                    .tint(Color.coral).padding(.horizontal, 16).frame(minHeight: 56)
                    .background(Color.panel, in: .rect(cornerRadius: 18)).spot(.days)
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
    @Environment(\.horizontalSizeClass) private var size

    var body: some View {
        GeometryReader { geo in
            let fit = Fit(geo.size)
            let k = (fit.wide ? fit.s : max(Double(geo.size.width) / 393, 0.1)) * 0.832
            let ground = min(geo.size.height * 0.665, geo.size.height - 252) // above the panel
            HomePicture(shell: store.homeShell, colour: store.colour, wide: fit.wide, k: k)
                .offset(x: geo.size.width / 2 - 288 * k, y: ground - 930 * k)
        }
        .background(Color.night)
        .ignoresSafeArea()
        .overlay(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 12) {
                Text("New shell: \(store.home.name)").font(.display(28)).accessibilityAddTraits(.isHeader)
                Text("\(dayCount(store.progress.totalDays)) in total. \(store.state.crabName) packed everything and moved in.")
                    .foregroundStyle(Color.mist).fixedSize(horizontal: false, vertical: true)
                Button("Keep going") { dismiss() }.buttonStyle(MainButton())
                Button("Share my crab") { sharing = true }.buttonStyle(GhostButton())
            }
            .foregroundStyle(Color.cream)
            .frame(maxWidth: 560, alignment: .leading)
            .frame(maxWidth: .infinity)
            .padding(EdgeInsets(top: 22, leading: 20, bottom: 12, trailing: 20))
            .background {
                UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28).fill(Color.dusk).ignoresSafeArea(edges: [.bottom, .horizontal])
            }
            .ignoresSafeArea(edges: size == .regular ? .horizontal : []) // centered under the crab on iPhone Duo
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1) // the crab must stay in view
        .fullScreenCover(isPresented: $sharing) { SharePage(store: store) }
    }
}
