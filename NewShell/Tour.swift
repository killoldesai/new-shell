import SwiftUI

// Short walkthroughs. Each screen shows its own once, with Next and Skip.

/// The things a walkthrough can point at.
enum Spot: Hashable {
    case moon, next, feed, hold, menu
    case home, trail, share
    case look, widgets, help
    case stage, switches, how
    case card, days
}

struct Tip {
    let spot: Spot
    let head: String, words: String
}

struct Tour {
    let id: String
    let tips: [Tip]

    static let home = Tour(id: "home", tips: [
        Tip(spot: .moon, head: tr("Your days"), words: tr("Days without contact. Tap the moon to see more.")),
        Tip(spot: .next, head: tr("Your next shell"), words: tr("Keep going and I move somewhere nicer.")),
        Tip(spot: .feed, head: tr("Feed me"), words: tr("Want to text your ex? Give it to me instead.")),
        Tip(spot: .hold, head: tr("Hold on"), words: tr("When it gets hard, I hide for 90 seconds. Breathe with me.")),
        Tip(spot: .menu, head: tr("Settings"), words: tr("Change my name, my colour and your widgets here.")),
    ])
    static let shells = Tour(id: "shells", tips: [
        Tip(spot: .home, head: tr("My home"), words: tr("This is where I live now.")),
        Tip(spot: .trail, head: tr("What comes next"), words: tr("Each one opens as your days add up.")),
        Tip(spot: .share, head: tr("Show me off"), words: tr("Make a picture to share. It never shows what you fed me.")),
    ])
    static let settings = Tour(id: "settings", tips: [
        Tip(spot: .look, head: tr("About me"), words: tr("Pick my name and colour, or fix the date.")),
        Tip(spot: .widgets, head: tr("Widgets"), words: tr("Keep me on your home screen, or switch me off.")),
        Tip(spot: .help, head: tr("Real people"), words: tr("Free support in your country, any time.")),
    ])
    static let widgets = Tour(id: "widgets", tips: [
        Tip(spot: .stage, head: tr("Tap me"), words: tr("I wave back. It works on your home screen too.")),
        Tip(spot: .switches, head: tr("On or off"), words: tr("Choose where I show up, and if your days show.")),
        Tip(spot: .how, head: tr("Add a widget"), words: tr("These steps put me on your home screen.")),
    ])
    static let share = Tour(id: "share", tips: [
        Tip(spot: .card, head: tr("Safe to share"), words: tr("It never shows what you fed me, or any name.")),
        Tip(spot: .days, head: tr("Your days"), words: tr("Show or hide the number.")),
    ])
    static let all = [home, shells, settings, widgets, share]
}

private struct SpotKey: PreferenceKey {
    static var defaultValue: [Spot: Anchor<CGRect>] = [:]
    static func reduce(value: inout [Spot: Anchor<CGRect>], nextValue: () -> [Spot: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

extension View {
    /// Marks something a walkthrough points at.
    func spot(_ s: Spot) -> some View {
        anchorPreference(key: SpotKey.self, value: .bounds) { [s: $0] }.id(s)
    }

    /// Shows the walkthrough the first time this screen is ready.
    func tour(_ tour: Tour, store: Store, ready: Bool = true, scroll: @escaping (Spot) -> Void = { _ in }) -> some View {
        modifier(TourLayer(tour: tour, store: store, ready: ready, scroll: scroll))
    }
}

private struct TourLayer: ViewModifier {
    let tour: Tour
    let store: Store
    let ready: Bool
    let scroll: (Spot) -> Void
    @State private var step: Int?
    @Environment(\.accessibilityReduceMotion) private var calm

    private var due: Bool { ready && store.saved != nil && !store.state.seen.contains(tour.id) }

    func body(content: Content) -> some View {
        content
            .accessibilityHidden(step != nil)
            .overlayPreferenceValue(SpotKey.self) { spots in
                GeometryReader { safe in
                    // Pages have a navigation bar, which is drawn above this. The home screen has none.
                    let top = tour.id == Tour.home.id ? 50 : safe.safeAreaInsets.top + 2
                    GeometryReader { geo in
                        if let step, let anchor = spots[tour.tips[step].spot] {
                            TipView(tip: tour.tips[step], step: step, count: tour.tips.count, target: geo[anchor], size: geo.size, top: top,
                                    next: { go(step + 1) }, skip: { go(nil) })
                        }
                    }
                    .ignoresSafeArea()
                }
            }
            .task(id: due) {
                guard due else { return }
                try? await Task.sleep(for: .seconds(0.6)) // the screen settles first
                guard !Task.isCancelled else { return }
                go(0)
                store.state.seen.append(tour.id)
            }
            .onChange(of: ready) { if !ready { step = nil } }
    }

    private func go(_ next: Int?) {
        withAnimation(calm ? nil : .spring(duration: 0.4, bounce: 0.15)) {
            step = next.flatMap { $0 < tour.tips.count ? $0 : nil }
            if let step { scroll(tour.tips[step].spot) }
        }
    }
}

private struct TipView: View {
    let tip: Tip
    let step: Int, count: Int
    let target: CGRect
    let size: CGSize
    /// Nothing may be higher than this.
    let top: CGFloat
    let next: () -> Void, skip: () -> Void
    @AccessibilityFocusState private var reading: Bool

    /// The lit part, kept inside the screen.
    private var hole: CGRect {
        let screen = CGRect(x: 8, y: top, width: max(0, size.width - 16), height: max(0, size.height - top - 12))
        let r = target.insetBy(dx: -6, dy: -6).intersection(screen)
        return r.isNull ? CGRect(x: size.width / 2, y: top, width: 0, height: 0) : r
    }

    var body: some View {
        let h = hole, above = h.minY - top - 20, below = size.height - h.maxY - 38
        let radius = min(24, h.width / 2, h.height / 2)
        ZStack {
            Hole(rect: h, radius: radius).fill(Color(hex: 0x140D1C).opacity(0.78), style: FillStyle(eoFill: true))
                .contentShape(Rectangle()).onTapGesture {}
                .accessibilityHidden(true)
            RoundedRectangle(cornerRadius: radius).strokeBorder(Color.glow, lineWidth: 3)
                .frame(width: h.width, height: h.height).position(x: h.midX, y: h.midY)
                .allowsHitTesting(false).accessibilityHidden(true)
            Group {
                if max(above, below) < 210 { // the lit part is nearly as tall as the screen
                    card.padding(.bottom, 30).frame(maxHeight: .infinity, alignment: .bottom)
                } else if below >= above {
                    card.padding(.top, h.maxY + 14).frame(maxHeight: .infinity, alignment: .top)
                } else {
                    card.padding(.bottom, size.height - h.minY + 14).frame(maxHeight: .infinity, alignment: .bottom)
                }
            }
            .padding(.horizontal, 20)
        }
        .frame(width: size.width, height: size.height)
    }

    private var card: some View {
        let n = step + 1, all = count
        return VStack(alignment: .leading, spacing: 4) {
            Text(tip.head).font(.display(22, .title2)).accessibilityAddTraits(.isHeader).accessibilityFocused($reading)
            Text(tip.words).font(.callout).foregroundStyle(Color.umber).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Text("\(n) of \(all)").font(.footnote).foregroundStyle(Color.umber)
                Spacer()
                if n < all {
                    Button(action: skip) { Text("Skip").padding(.horizontal, 14).frame(minHeight: 44).contentShape(.rect) }
                }
                Button(action: next) {
                    Text(n < all ? tr("Next") : tr("Got it")).padding(.horizontal, 20).frame(minHeight: 44)
                        .background(Color.lamp, in: .rect(cornerRadius: 14))
                }
            }
            .font(.callout.weight(.semibold)).buttonStyle(.plain).padding(.top, 8)
        }
        .foregroundStyle(Color.ink)
        .padding(EdgeInsets(top: 18, leading: 20, bottom: 14, trailing: 16))
        .background(Color.cream, in: .rect(cornerRadius: 22))
        .frame(maxWidth: 480)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, skip)
        .onAppear { reading = true }
        .onChange(of: step) { reading = true }
    }
}

/// Everything except one rounded opening.
private struct Hole: Shape {
    var rect: CGRect
    let radius: CGFloat
    var animatableData: CGRect.AnimatableData {
        get { rect.animatableData }
        set { rect.animatableData = newValue }
    }

    func path(in r: CGRect) -> Path {
        var p = Path(r)
        p.addRoundedRect(in: rect, cornerSize: CGSize(width: radius, height: radius))
        return p
    }
}
