import SwiftUI
import WidgetKit

// The widgets, drawn the same way on the home screen and on the Widgets page in the app.

/// Everything a widget shows. It never mentions an ex or a breakup.
struct WidgetLook: Equatable {
    /// nil before the crab has moved in.
    let status: Status?
    let name: String
    /// Days are shown.
    let days: Bool
    /// Switched off in the app.
    let resting: Bool
    var beat: Beat

    init(_ crab: CrabState?, unlocked: Bool, today: String, beat: Beat = .still, lockScreen: Bool = false) {
        status = crab.map { Status($0, unlocked: unlocked, today: today) }
        name = crab?.crabName ?? "Pip"
        days = crab?.widgetDays ?? true
        resting = !((lockScreen ? crab?.lockWidgets : crab?.homeWidgets) ?? true)
        self.beat = beat
    }

    var count: Int? { days ? status?.progress.currentDays : nil }
    var toNext: Double { status?.nextBar ?? 0 }
    var words: String {
        guard let status else { return tr("Open New Shell") }
        return days ? status.nextLine : tr("\(name) is home")
    }
}

/// Where things are in the three beach pictures, in the picture's own units.
enum CardShape {
    case small, wide, large

    var picture: String {
        switch self {
        case .small: "w"
        case .wide: "m"
        case .large: "l"
        }
    }

    var size: CGSize {
        switch self {
        case .small: CGSize(width: 560, height: 560)
        case .wide: CGSize(width: 1020, height: 476)
        case .large: CGSize(width: 1012, height: 1060)
        }
    }

    var crab: CGPoint {
        switch self {
        case .small: CGPoint(x: 98, y: 284)
        case .wide: CGPoint(x: 96, y: 212)
        case .large: CGPoint(x: 324, y: 604)
        }
    }

    /// The picture fills the widget. The large one keeps its moon, the others keep their sand.
    func place(in box: CGSize) -> (k: CGFloat, x: CGFloat, y: CGFloat) {
        let k = max(box.width / size.width, box.height / size.height)
        let top: CGFloat = self == .large ? 0 : box.height - size.height * k
        return (k, (box.width - size.width * k) / 2, top)
    }
}

extension Image {
    /// Keeps the clay colours when the home screen is tinted.
    @ViewBuilder func trueColour() -> some View {
        if #available(iOS 18.0, *) { widgetAccentedRenderingMode(.fullColor) } else { self }
    }
}

struct CardBackground: View {
    let look: WidgetLook
    let shape: CardShape

    var body: some View {
        if look.resting {
            Color.dusk
        } else {
            GeometryReader { geo in
                let p = shape.place(in: geo.size)
                Image(decorative: "\(shape.picture)\(look.status?.homeShell ?? 1)").resizable()
                    .frame(width: shape.size.width * p.k, height: shape.size.height * p.k)
                    .offset(x: p.x, y: p.y)
            }
            .clipped()
        }
    }
}

/// The crab, the moon and the words. `crab` and `hold` add what a tap does.
struct CardContent<Crab: View, Hold: View>: View {
    let look: WidgetLook
    let shape: CardShape
    @ViewBuilder let crab: (WidgetCrab) -> Crab
    @ViewBuilder let hold: (HoldLabel) -> Hold

    var body: some View {
        if look.resting {
            VStack(spacing: 8) {
                Image(decorative: "moon").resizable().trueColour().frame(width: 44, height: 44).opacity(0.75)
                Text("Resting").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.cream)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            GeometryReader { geo in
                let p = shape.place(in: geo.size)
                ZStack(alignment: .topLeading) {
                    crab(WidgetCrab(look: look, k: p.k))
                        .offset(x: p.x + shape.crab.x * p.k, y: p.y + shape.crab.y * p.k)
                    switch shape {
                    case .small: small
                    case .wide: wide(geo.size)
                    case .large: large(geo.size, p)
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
            }
        }
    }

    private var words: some View {
        Text(look.words).font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.cream)
            .lineLimit(3).minimumScaleFactor(0.7).multilineTextAlignment(.leading)
            .shadow(color: Color(hex: 0x140828).opacity(0.8), radius: 3, y: 1)
    }

    @ViewBuilder private var small: some View {
        if look.count != nil {
            WidgetMoon(look: look, painted: false).frame(width: 56, height: 56).padding(12)
        } else if look.status == nil {
            words.padding(16)
        }
    }

    private func wide(_ box: CGSize) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                if look.count != nil { WidgetMoon(look: look, painted: false).frame(width: 56, height: 56) }
                words.frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            }
            if look.count != nil { Bar(value: look.toNext, height: 6) }
            Spacer(minLength: 0)
            if look.status != nil { hold(HoldLabel()) }
        }
        .padding(EdgeInsets(top: 16, leading: 0, bottom: 16, trailing: 16))
        .frame(width: box.width * 0.46, height: box.height)
        .offset(x: box.width * 0.54)
    }

    @ViewBuilder private func large(_ box: CGSize, _ p: (k: CGFloat, x: CGFloat, y: CGFloat)) -> some View {
        if look.count != nil {
            WidgetMoon(look: look, painted: true).frame(width: 182 * p.k, height: 182 * p.k)
                .offset(x: p.x + 540 * p.k, y: p.y + 24 * p.k)
        }
        VStack(alignment: .leading, spacing: 8) {
            words
            if look.count != nil { Bar(value: look.toNext, height: 6) }
        }
        .frame(width: box.width * 0.42, alignment: .leading).padding(16)
        if look.status != nil {
            hold(HoldLabel()).padding(16).frame(width: box.width, height: box.height, alignment: .bottom)
        }
    }
}

struct HoldLabel: View {
    var body: some View {
        Text("Hold on").font(.system(size: 16, weight: .semibold)).foregroundStyle(Color.ink)
            .lineLimit(1).minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(Color.lamp, in: .rect(cornerRadius: 14))
    }
}

struct WidgetCrab: View {
    let look: WidgetLook
    let k: CGFloat
    @Environment(\.accessibilityReduceMotion) private var calm

    private func part(_ name: String) -> some View {
        Image(decorative: "\(name)_\((look.status?.colour ?? .coral).rawValue)").resizable().trueColour()
            .frame(width: 260 * k, height: 252 * k)
    }

    var body: some View {
        let asleep = look.beat == .sleep
        ZStack(alignment: .topLeading) {
            part("awake").opacity(asleep ? 0 : 1)
            part("blink").opacity(look.beat == .down ? 1 : 0)
            part("claw").rotationEffect(.degrees(look.beat.claw), anchor: UnitPoint(x: 50 / 260, y: 132 / 252)).opacity(asleep ? 0 : 1)
            part("sleep").opacity(asleep ? 1 : 0)
            Text(verbatim: "z z").font(.custom("Caprasimo-Regular", fixedSize: 52 * k)).foregroundStyle(Color.cream)
                .rotationEffect(.degrees(-18)).offset(x: 172 * k, y: -22 * k).opacity(asleep ? 1 : 0)
        }
        .frame(width: 260 * k, height: 252 * k, alignment: .topLeading)
        .contentShape(.rect)
        .animation(calm ? nil : .spring(duration: 0.5, bounce: 0.45), value: look.beat)
        .accessibilityElement(children: .ignore).accessibilityLabel(look.name)
    }
}

/// The number of days, with a ring that closes as the next shell comes nearer.
struct WidgetMoon: View {
    let look: WidgetLook
    /// The large picture already has a moon.
    let painted: Bool
    @Environment(\.widgetRenderingMode) private var mode

    var body: some View {
        let n = look.count ?? 0
        GeometryReader { geo in
            let w = geo.size.width
            ZStack {
                if !painted && mode == .fullColor { Image(decorative: "moon").resizable().trueColour().padding(3) }
                Circle().inset(by: 2).stroke(Color.white.opacity(0.25), lineWidth: 3.5)
                Circle().inset(by: 2).trim(from: 0, to: max(0.03, look.toNext))
                    .stroke(Color.glow, style: StrokeStyle(lineWidth: 3.5, lineCap: .round)).rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Text("\(n)").font(.custom("Caprasimo-Regular", fixedSize: w * 0.42)).contentTransition(.numericText(value: Double(n)))
                    Text(tr("moon \(n) days")).font(.system(size: max(11, w * 0.17), weight: .bold))
                }
                .lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, w * 0.14)
                .foregroundStyle(mode == .fullColor ? Color(hex: 0x2B2140) : Color.cream)
            }
            .frame(width: w, height: geo.size.height)
        }
        .animation(.spring(duration: 0.6), value: n)
        .accessibilityElement(children: .ignore).accessibilityLabel(dayCount(n))
    }
}

// MARK: Lock screen

struct LockCircle: View {
    let look: WidgetLook

    var body: some View {
        if !look.resting, let n = look.count {
            Gauge(value: look.toNext) { Text(tr("moon \(n) days")) } currentValueLabel: {
                VStack(spacing: -2) {
                    Text("\(n)").font(.system(size: 21, weight: .bold, design: .rounded)).contentTransition(.numericText(value: Double(n)))
                    Text(tr("moon \(n) days")).font(.system(size: 11, weight: .semibold))
                }
                .lineLimit(1).minimumScaleFactor(0.6)
            }
            .gaugeStyle(.accessoryCircularCapacity).widgetAccentable()
            .accessibilityElement(children: .ignore).accessibilityLabel(dayCount(n))
        } else if look.resting {
            Image(systemName: "moon.fill").font(.title2).accessibilityLabel(tr("Resting"))
        } else {
            LockCrab().frame(width: 44, height: 44).accessibilityElement().accessibilityLabel(look.words)
        }
    }
}

/// iPhones show one colour on the lock screen, so this crab is a simple solid shape.
struct LockCrab: View {
    var body: some View { Image(decorative: "lockcrab").resizable().scaledToFit() }
}

struct LockLines: View {
    let look: WidgetLook

    var body: some View {
        HStack(spacing: 8) {
            if !look.resting { LockCrab().frame(width: 46, height: 46) }
            lines
        }
    }

    private var lines: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(look.resting ? "New Shell" : look.name).font(.headline).widgetAccentable()
            Text(look.resting ? tr("Resting") : look.words).font(.caption).lineLimit(2).minimumScaleFactor(0.8)
            if !look.resting && look.count != nil { ProgressView(value: look.toNext).widgetAccentable().accessibilityHidden(true) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
