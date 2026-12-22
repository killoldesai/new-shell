import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
    static let cream = Color(hex: 0xF6E8D0), ink = Color(hex: 0x1C2340), night = Color(hex: 0x0F1A38)
    static let coral = Color(hex: 0xD26A50), cloth = Color(hex: 0x17244D), panel = Color(hex: 0x22315F)
    static let mist = Color(hex: 0xC4C9DC), umber = Color(hex: 0x5C5360)
}

extension Font {
    static func display(_ size: CGFloat, _ style: TextStyle = .title) -> Font {
        .custom("Caprasimo-Regular", size: size, relativeTo: style)
    }
}

/// The design was drawn on a 393 x 852 phone. This fits it to any iPhone.
struct Fit: Equatable {
    let size: CGSize
    let s: Double
    var ox: Double { (size.width / s - 393) / 2 }
    var oy: Double { size.height / s - 852 }

    init(_ size: CGSize) {
        self.size = size
        s = max(min(size.width / 393, size.height / 852), size.width / 461, 0.1)
    }

    /// A point on the screen, in the scene's own coordinates.
    func scenePoint(_ p: CGPoint, _ cam: Camera) -> CGPoint {
        CGPoint(x: (p.x / s - ox - cam.x) / cam.k, y: (p.y / s - oy - cam.y) / cam.k)
    }

    /// Middle of each item picture in the picker.
    func itemCenter(_ i: Int) -> CGPoint {
        CGPoint(x: size.width / 2 + (Double(i % 4) - 1.5) * 93.6 * s, y: size.height - (i < 4 ? 255 : 127) * s)
    }
}

extension View {
    /// Puts something at an exact place in the scene.
    func at(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> some View {
        frame(width: w, height: h).offset(x: x, y: y)
    }

    /// A thin cream edge, so items stand out from the sand and the crab.
    func stickerEdge(_ w: CGFloat) -> some View {
        let c = Color(hex: 0xFFF3DC)
        return self
            .shadow(color: c, radius: 0, x: w, y: 0).shadow(color: c, radius: 0, x: -w, y: 0)
            .shadow(color: c, radius: 0, x: 0, y: w).shadow(color: c, radius: 0, x: 0, y: -w)
            .shadow(color: Color(hex: 0x1E0808).opacity(0.7), radius: 3, x: 0, y: 3)
    }
}

/// The beach, the moon and the crab.
struct SceneView: View {
    let game: Game
    let fit: Fit
    let t: Double
    let clock: Double
    let onMoon: () -> Void

    private var mode: Mode { game.mode }
    private var cam: Camera { game.camera(t) }

    var body: some View {
        let pose = Pose.at(mode, t: t, clock: clock, happy: game.happy, calm: game.calm)
        ZStack(alignment: .topLeading) {
            Image("home\(game.store.homeShell)").resizable().at(0, 0, 576, 1400).accessibilityHidden(true)
            moon
            CrabView(pose: pose, food: mode == .eat ? game.item : nil, eating: mode == .eat, t: t, calm: game.calm)
                .at(106, 664, 260, 252)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(game.store.state.crabName)
            crumbs
            if mode == .eat { flight }
        }
        .frame(width: 576, height: 1400, alignment: .topLeading)
        .scaleEffect(cam.k * fit.s, anchor: .topLeading)
        .offset(x: (cam.x + fit.ox) * fit.s, y: (cam.y + fit.oy) * fit.s)
        .frame(width: fit.size.width, height: fit.size.height, alignment: .topLeading)
    }

    private var moon: some View {
        let left = Int(max(0, (T.hold - t).rounded(.up)))
        let n = mode == .hold ? left : game.store.progress.currentDays
        let word = mode == .hold ? "second" : "day"
        return Button(action: onMoon) {
            MoonText(n: n, word: word)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .allowsHitTesting(mode == .home)
        .at(326, 86, 174, 180)
        .accessibilityLabel(plural(n, word))
        .accessibilityHint(mode == .home ? "Shows your progress" : "")
        .accessibilityHidden(mode == .eat || mode == .pick || mode == .write || mode == .welcome)
    }

    private var crumbs: some View {
        let q = stepped(t)
        let colors = game.item?.crumbs ?? Food.all[0].crumbs
        let resting = mode == .home && game.happy && game.previous == .eat
        return ForEach(Crumb.all) { c in
            if resting || (mode == .eat && q >= c.start) {
                let p = c.place(after: resting ? nil : q - c.start)
                CrumbShape(kind: c.id % 2).fill(Color(hex: colors[c.id % 3]))
                    .frame(width: c.width, height: 8)
                    .rotationEffect(.degrees(p.rot))
                    .offset(x: p.x, y: p.y)
            }
        }
        .accessibilityHidden(true)
    }

    /// The item, or the crumpled note, on its way to the crab.
    @ViewBuilder private var flight: some View {
        let q = stepped(t)
        if q < T.grab {
            if let f = game.item, let i = Food.all.firstIndex(of: f) {
                let u = clamp((q - 0.25) / (T.grab - 0.25))
                let p0 = fit.scenePoint(fit.itemCenter(i), game.from)
                let squash = q < 0.25 ? sin(q / 0.25 * .pi) * 0.16 : 0
                let k = lerp(0.8, f.size, u)
                let x = lerp(p0.x, 250, u), y = lerp(p0.y, 806, u) - 4 * u * (1 - u) * 330 + squash * 40
                Image("f_\(f.id)").resizable().frame(width: 118, height: 118).brightness(0.04).stickerEdge(1)
                    .scaleEffect(x: k * (1 + squash), y: k * (1 - squash))
                    .rotationEffect(.degrees(game.calm || u == 0 ? 0 : f.spin * (u - 1)))
                    .offset(x: x - 59, y: y - 59)
                    .accessibilityHidden(true)
            } else if t >= T.fly && !game.calm {
                let u = (seg(t, T.fly, T.grab) * 5 + 1e-6).rounded(.down) / 5
                let c = cam
                let x0 = (196 - c.x) / c.k, y0 = (196 - fit.oy - c.y) / c.k
                let pivot = UnitPoint(x: 166 / 260, y: 122 / 252)
                Image("paper3").resizable().frame(width: 260, height: 252)
                    .scaleEffect(lerp(0.95, 0.62, u), anchor: pivot)
                    .rotationEffect(.degrees(-30 - 190 * u), anchor: pivot)
                    .offset(x: lerp(x0, 246, u) - 166, y: lerp(y0, 812, u * u) - 122)
                    .accessibilityHidden(true)
            }
        }
    }
}

/// The clay crab, in layers from back to front.
struct CrabView: View {
    let pose: Pose
    let food: Food?
    let eating: Bool
    let t: Double
    let calm: Bool

    private func layer(_ name: String) -> some View {
        Image(name).resizable().frame(width: 260, height: 252)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if pose.kind == .hidden { hidden } else { sitting }
        }
        .frame(width: 260, height: 252, alignment: .topLeading)
    }

    private var bodyName: String {
        switch pose.kind {
        case .hugging: food == nil ? "body2" : "body1"
        case .biting: "body3"
        case .proud: "body4"
        default: "body1"
        }
    }

    private var headName: String {
        switch pose.kind {
        case .biting, .chewing: "head3"
        case .proud: pose.shut ? "head4b" : "head4"
        default: pose.shut ? "head1b" : "head1"
        }
    }

    @ViewBuilder private var sitting: some View {
        let neck = UnitPoint(x: 125 / 260, y: 128 / 252)
        layer(bodyName)
        ZStack {
            layer(headName)
            if pose.kind == .chewing {
                layer("cheekL").scaleEffect(pose.cheekL, anchor: UnitPoint(x: 102 / 260, y: 106 / 252))
                layer("cheekR").scaleEffect(pose.cheekR, anchor: UnitPoint(x: 170 / 260, y: 75 / 252))
            }
        }
        .scaleEffect(x: pose.sx, y: pose.sy, anchor: neck)
        .rotationEffect(.degrees(pose.rot), anchor: neck)
        .offset(x: pose.dx, y: pose.dy)

        if let food { bitten(food) } else {
            if pose.kind == .hugging { layer("front2") }
            if pose.kind == .biting {
                let pivot = UnitPoint(x: 134 / 260, y: 92 / 252)
                layer("paper3").rotationEffect(.degrees((1 - pose.paper) * -18), anchor: pivot)
                    .scaleEffect(pose.paper, anchor: pivot)
            }
        }
        if food != nil && (pose.kind == .hugging || (pose.kind == .worried && eating && t > 0.95)) { layer("claws1") }
        if pose.kind == .biting { layer("claws3") }
        if pose.kind == .proud {
            layer("claw4").rotationEffect(.degrees(pose.claw), anchor: UnitPoint(x: 50 / 260, y: 132 / 252))
        }
    }

    /// Hugged first, then eaten from the mouth side.
    @ViewBuilder private func bitten(_ f: Food) -> some View {
        if pose.kind == .hugging {
            piece(f, 0, x: 250, y: 806 + pose.dy * 0.5)
        } else if pose.kind == .biting {
            let n = Pose.bites(stepped(t))
            let k = f.front[n] * 118 * 0.7071 * f.size
            piece(f, n, x: 246 - k + pose.dx, y: 763 - k + pose.dy)
        }
    }

    private func piece(_ f: Food, _ n: Int, x: Double, y: Double) -> some View {
        Image("f_\(f.id)\(n == 0 ? "" : String(n))").resizable().frame(width: 118, height: 118)
            .brightness(0.04).stickerEdge(1)
            .scaleEffect(f.size)
            .rotationEffect(.degrees(pose.rot))
            .offset(x: x - 59 - 106, y: y - 59 - 664)
    }

    @ViewBuilder private var hidden: some View {
        let h = hiding(t)
        let u = h.depth
        let flicker = calm ? 0 : 0.05 * sin(stepped(t) * 2.3)
        let pivot = UnitPoint(x: 150 / 260, y: 130 / 252)
        EllipticalGradient(stops: [
            .init(color: Color(hex: 0xFFC470).opacity(0.95), location: 0),
            .init(color: Color(hex: 0xF09648).opacity(0.85), location: 0.45),
            .init(color: Color(hex: 0xC4642C).opacity(0.5), location: 0.72),
            .init(color: Color(hex: 0xC4642C).opacity(0), location: 1),
        ])
        .at(70, 34, 152, 166)
        .opacity(seg(t, 0.3, 1) * lerp(0.35, 0.95, u) + flicker)
        layer("whole")
            .shadow(color: Color(hex: 0x280E04).opacity(0.7 * u), radius: 5, x: 0, y: 5 * u)
            .scaleEffect(lerp(1, 0.58, u), anchor: pivot)
            .rotationEffect(.degrees(calm ? 0 : h.wiggle), anchor: pivot)
            .offset(x: 14 * u, y: -2 * u)
    }
}

struct CrumbShape: Shape {
    let kind: Int
    func path(in r: CGRect) -> Path {
        let pts: [(Double, Double)] = kind == 0
            ? [(0, 0.3), (0.45, 0), (1, 0.25), (0.8, 1), (0.2, 0.85)]
            : [(0.1, 0), (0.9, 0.2), (1, 0.8), (0.4, 1), (0, 0.6)]
        var p = Path()
        p.addLines(pts.map { CGPoint(x: r.minX + $0.0 * r.width, y: r.minY + $0.1 * r.height) })
        p.closeSubpath()
        return p
    }
}
