import Foundation

// The approved animation, ported from design/preview.js. Times are in seconds.

enum Mode: String { case welcome, home, hold, pick, write, eat }

enum T {
    static let crumple = 0.3, fly = 0.72, grab = 1.12, mouth = 1.95
    static let bite = [2.1, 2.5, 2.9, 3.3]
    static let gulp = 4.35, happy = 4.6, burp = 5.15, back = 6.7, end = 7.45
    static let hold = 90.0
    /// The crab moves on 12 frames a second, like real stop-motion.
    static let fps = 12.0
}

func clamp(_ x: Double, _ a: Double = 0, _ b: Double = 1) -> Double { min(b, max(a, x)) }
func seg(_ t: Double, _ a: Double, _ b: Double) -> Double { clamp((t - a) / (b - a)) }
func lerp(_ a: Double, _ b: Double, _ p: Double) -> Double { a + (b - a) * p }
func easeInOut(_ p: Double) -> Double { p < 0.5 ? 4 * p * p * p : 1 - pow(-2 * p + 2, 3) / 2 }
func easeOut(_ p: Double) -> Double { 1 - pow(1 - p, 3) }
/// Rounds a time down to the last stop-motion frame.
func stepped(_ t: Double) -> Double { (t * T.fps + 1e-6).rounded(.down) / T.fps }

struct Camera: Equatable {
    var k: Double, x: Double, y: Double

    static func of(_ mode: Mode) -> Camera {
        switch mode {
        case .home, .hold: Camera(k: 0.8, x: -34, y: 0)
        case .welcome, .pick: Camera(k: 0.8, x: -34, y: -262)
        case .write: Camera(k: 0.8, x: -34, y: -238)
        case .eat: Camera(k: 1.3, x: -124, y: -500)
        }
    }

    static func mix(_ a: Camera, _ b: Camera, _ p: Double) -> Camera {
        Camera(k: lerp(a.k, b.k, p), x: lerp(a.x, b.x, p), y: lerp(a.y, b.y, p))
    }
}

/// Where the crab's words end on the design phone, so they stay above the roof of each home.
func wordsBottom(shell: Int) -> Double {
    let roofs: [Double] = [442, 500, 498, 381, 452, 447, 460, 376, 420]
    return 852 - min(456, roofs[shell - 1] - 10)
}

struct Food: Identifiable, Equatable {
    let id: String
    let name: String
    /// nil for "The text", which has to be typed.
    var say: String?
    var spin = 0.0
    var size = 1.0
    /// How far into the item each bite has gone, so the bitten edge stays at the mouth.
    var front: [Double] = [0, 0, 0, 0]
    var crumbs: [UInt32] = [0xECD4A6, 0xDCBF8C, 0xF3E2BD]

    static let paperLines = [tr("Delivered to nobody."), tr("Tasty. Bit salty."), tr("I ate it. You're safe.")]

    static let all: [Food] = [
        Food(id: "text", name: tr("The text")),
        Food(id: "photo", name: tr("Old photo"), say: tr("You looked better anyway."), spin: 200,
             front: [-0.478, -0.193, 0.054, 0.263], crumbs: [0xEFC18E, 0x704F44, 0xD17E5A]),
        Food(id: "letter", name: tr("Love letter"), say: tr("Too much sugar."), spin: -190,
             front: [-0.403, -0.165, 0.042, 0.217], crumbs: [0xF4C798, 0xB3835C, 0x8E291D]),
        Food(id: "hoodie", name: tr("Their hoodie"), say: tr("Needs a wash."), spin: 40,
             front: [-0.414, -0.176, 0.031, 0.206], crumbs: [0x233037, 0x4D6574, 0x7D93A1]),
        Food(id: "phone", name: tr("Phone"), say: tr("Line's busy. Forever."), spin: -350,
             front: [-0.42, -0.17, 0.047, 0.231], crumbs: [0x3D1E25, 0xFFBB7A, 0xAC5B47]),
        Food(id: "tape", name: tr("Mixtape"), say: tr("Skipped that one."), spin: 350,
             front: [-0.436, -0.18, 0.042, 0.229], crumbs: [0xE79219, 0xFBC16F, 0x703D09]),
        Food(id: "rose", name: tr("Dried rose"), say: tr("Crunchy. Bit dead."), spin: 150, size: 1.4,
             front: [-0.417, -0.266, -0.114, 0.118], crumbs: [0xCE5533, 0x571107, 0x90351A]),
        Food(id: "teddy", name: tr("Teddy bear"), say: tr("Sorry, little guy."), spin: -25,
             front: [-0.406, -0.155, 0.063, 0.247], crumbs: [0xF59032, 0xA24B13, 0x5E2604]),
    ]
}

/// What the crab is doing at one moment.
struct Pose: Equatable {
    enum Kind { case hidden, worried, hugging, biting, proud, chewing, swallowing }
    var kind = Kind.worried
    var shut = false
    var dx = 0.0, dy = 0.0, rot = 0.0, sx = 1.0, sy = 1.0
    var paper = 1.0, cheekL = 1.0, cheekR = 1.0, claw = 0.0

    /// `t` is time in this mode, `clock` is time since the app opened.
    static func at(_ mode: Mode, t: Double, clock: Double, happy: Bool, calm: Bool, step: Int = 3) -> Pose {
        var p = mode == .eat ? eating(t) : resting(mode, t: t, clock: clock, happy: happy, calm: calm, step: step)
        if calm {
            p.dx = 0; p.dy = 0; p.rot = 0; p.claw = 0
            p.sx = 1; p.sy = 1; p.cheekL = 1; p.cheekR = 1
        }
        return p
    }

    private static func resting(_ mode: Mode, t: Double, clock: Double, happy: Bool, calm: Bool, step: Int) -> Pose {
        var c = Pose()
        if (mode == .hold && t < T.hold) || (mode == .welcome && step == 2) { c.kind = .hidden; return c }
        if mode == .welcome && step == 0 { return snack(clock, calm: calm) }
        let q = stepped(clock)
        c.dy = -1.2 * sin(q * 1.9)
        c.rot = 1.6 * sin(q * 0.7)
        c.sy = 1 + 0.008 * sin(q * 1.9)
        let b = q.truncatingRemainder(dividingBy: 4.3), b2 = q.truncatingRemainder(dividingBy: 12.9)
        c.shut = (b > 3.9 && b < 4.05) || (b2 > 8.75 && b2 < 8.9)
        if mode == .write || mode == .pick || mode == .welcome {
            let p = easeOut(seg(t, 0.2, 0.6))
            c.dy -= 4 * p
            c.rot -= 5 * p
        }
        if (happy && mode == .home) || mode == .hold || (mode == .welcome && (step == 1 || step == 4)) {
            c.kind = .proud
            let w = q.truncatingRemainder(dividingBy: 6)
            if w < 1.3 { c.claw = 9 * sin(w * .pi * 2 * 1.55) }
        }
        return c
    }

    /// The first screen: hugs a note, then eats it, again and again.
    private static func snack(_ clock: Double, calm: Bool) -> Pose {
        var c = Pose()
        c.kind = .hugging
        let q = stepped(clock).truncatingRemainder(dividingBy: 4.2)
        if calm { return c }
        if q < 1.4 { c.shut = q > 0.5 && q < 0.8; return c }
        c.kind = .biting
        let n = q < 1.6 ? 0 : min(3, Int((q - 1.6) / 0.6) + 1)
        c.paper = [1, 0.8, 0.6, 0.42][n]
        if n > 0 && q < 3.4 {
            let bump = exp(-(q - 1.6).truncatingRemainder(dividingBy: 0.6) * 7)
            c.rot = (n % 2 == 1 ? 6 : -6) * bump
            c.dy = 3 * bump
        }
        return c
    }

    private static func eating(_ time: Double) -> Pose {
        let t = stepped(time)
        var c = Pose()
        if t < T.grab { // looks up and follows it down
            let p = easeOut(seg(t, 0.2, 0.6))
            c.dy = -4 * p
            c.rot = -5 * p
            if t > 0.95 { c.dy = -7; c.sy = 1.04; c.sx = 0.98 }
        } else if t < T.mouth { // hugs it for a moment
            let h = t - T.grab
            c.kind = .hugging
            c.sy = 1 - 0.07 * exp(-h * 9) * cos(h * 22)
            c.sx = 2 - c.sy
            c.dy = 4 * exp(-h * 8)
            c.rot = 4 * seg(h, 0.25, 0.5)
            c.shut = h > 0.42 && h < 0.72
        } else if t < T.bite[3] { // rips bites off
            c.kind = .biting
            let i = bites(t)
            let h = i > 0 ? t - T.bite[i - 1] : 9
            let s: Double = i % 2 == 1 ? 1 : -1
            c.paper = [1, 0.8, 0.6, 0.42][i]
            if h < 0.34 {
                let e = exp(-h * 7)
                c.rot = s * 6 * e
                c.dx = s * 3 * e
                c.dy = 3 * e
                c.sx = 1 + 0.04 * e
                c.sy = 1 - 0.05 * e
            } else { c.rot = -s * 1.5 }
        } else if t < T.gulp { // cheeks full
            c.kind = .chewing
            let f = Int(((t - T.bite[3]) * T.fps).rounded())
            let k: Double = f % 6 < 3 ? 1 : -1
            c.cheekL = k > 0 ? 1.13 : 0.97
            c.cheekR = k > 0 ? 0.97 : 1.13
            c.rot = k * 2.4
            c.dx = k * 1.4
            c.dy = f % 3 == 0 ? 2.5 : -1
            c.sy = f % 3 == 0 ? 0.965 : 1.015
        } else if t < T.happy {
            let first = seg(t, T.gulp, T.happy) < 0.5
            c.kind = .swallowing
            c.shut = true
            c.sy = first ? 1.07 : 0.92
            c.sx = 2 - c.sy
            c.dy = first ? -6 : 5
        } else {
            let h = t - T.happy, b = t - T.burp
            c.kind = .proud
            c.shut = h < 0.3
            c.dy = -6 * exp(-h * 5) * cos(h * 15)
            c.rot = 3 * sin(h * 2.2)
            if h > 0.35 && h < 1.9 { c.claw = 11 * sin((h - 0.35) * .pi * 2 * 1.6) }
            if b >= 0 && b < 0.3 { c.shut = true; c.dy -= 5; c.sy = 1.05; c.dx = 2 }
        }
        return c
    }

    static func bites(_ t: Double) -> Int { T.bite.filter { t >= $0 }.count }
}

/// Hold on: 0 is fully out, 1 is deep inside. The crab creeps out in nine small moves.
/// When calm, it changes place without gliding.
func hiding(_ time: Double, calm: Bool = false) -> (depth: Double, wiggle: Double) {
    let q = stepped(time)
    if q < 1 { return (calm ? 1 : easeInOut(seg(q, 0.15, 0.9)), 0) }
    let start = 14.0, step = 8.4, moves = 9.0
    if q < start { return (1, 0) }
    let i = ((q - start) / step).rounded(.down)
    let h = q - start - i * step
    let from = 1 - min(i, moves) / moves, to = 1 - min(i + 1, moves) / moves
    return (calm ? to : lerp(from, to, easeInOut(clamp(h / 0.7))), h < 0.7 && !calm ? sin(h * 18) * 2.4 : 0)
}

/// A crumb that flies off with a bite and lands on the sand.
struct Crumb: Identifiable {
    let id: Int
    let start: Double, vx: Double, vy: Double, ground: Double, spin: Double, width: Double

    static let all: [Crumb] = (0..<14).map { i in
        func r(_ k: Double) -> Double {
            let v = sin(Double(i) * 91.7 + k * 47.3) * 9999
            return v - v.rounded(.down)
        }
        let spread = Double(i * 5 % 14) / 13 - 0.38
        return Crumb(id: i, start: T.bite[Int(Double(i) / 3.5)] + r(6) * 0.06,
                     vx: spread * 150 + r(2) * 14, vy: -60 - r(3) * 85,
                     ground: 890 + r(4) * 66, spin: (r(5) - 0.5) * 700, width: 6 + r(1) * 8)
    }

    /// nil time means it has already landed.
    func place(after time: Double?) -> (x: Double, y: Double, rot: Double) {
        let g = 520.0
        let land = (-vy + (vy * vy + 2 * g * (ground - 765)).squareRoot()) / g
        let h = min(time ?? land, land)
        return (246 + vx * h, 765 + vy * h + g * h * h / 2, spin * h)
    }
}
