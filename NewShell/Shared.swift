import Foundation

// Used by the app and by the widgets.

/// The words in the reader's language.
func tr(_ words: String.LocalizationValue) -> String { String(localized: words) }
func dayCount(_ n: Int) -> String { tr("\(n) days") }

enum CrabColour: String, Codable, CaseIterable, Identifiable {
    case coral, blue, pink, lilac, mint, gold
    var id: String { rawValue }
    /// The rest come with the one-time unlock.
    var free: Bool { self == .coral || self == .blue }

    var name: String {
        switch self {
        case .coral: tr("Coral")
        case .blue: tr("Blue")
        case .pink: tr("Pink")
        case .lilac: tr("Lilac")
        case .mint: tr("Mint")
        case .gold: tr("Gold")
        }
    }

    var hex: UInt32 {
        switch self {
        case .coral: 0xD26A50
        case .blue: 0x4A8FD6
        case .pink: 0xD9699B
        case .lilac: 0x9A78DB
        case .mint: 0x5FC7A0
        case .gold: 0xDDA136
        }
    }

    /// The same picture in this colour. Coral is the original clay.
    func picture(_ name: String) -> String { self == .coral ? name : "\(name)_\(rawValue)" }
}

/// What the app keeps, in a place its widgets can read too.
enum Saved {
    static let group = "group.app.newshell.crab", crabKey = "crab", unlockedKey = "unlocked"
    /// When the crab in a widget was last tapped.
    static let pokedKey = "poked"
    static var defaults: UserDefaults { UserDefaults(suiteName: group) ?? .standard }

    static func crab(in defaults: UserDefaults) -> CrabState? {
        defaults.data(forKey: crabKey).flatMap { try? JSONDecoder().decode(CrabState.self, from: $0) }
    }
}

/// Everything a screen or a widget shows about one crab on one day.
struct Status: Equatable {
    static let freeShells = 4
    let progress: Progress
    /// Where the crab lives. It waits in the last free shell until the rest are unlocked.
    let homeShell: Int
    let colour: CrabColour

    init(_ s: CrabState, unlocked: Bool, today: String) {
        progress = Rules.progress(s, today: today)
        homeShell = min(progress.shell, unlocked ? Rules.shells.count : Self.freeShells)
        colour = s.colour.free || unlocked ? s.colour : .coral
    }

    /// How much of the way to the next shell is done, 0 to 1.
    var toNext: Double {
        guard progress.shell < Rules.shells.count else { return 1 }
        let from = Rules.shells[progress.shell - 1].days, to = Rules.shells[progress.shell].days
        return Double(progress.totalDays - from) / Double(to - from)
    }

    /// The bar beside nextLine: full while a shell waits to be unlocked.
    var nextBar: Double { progress.shell > homeShell ? 1 : toNext }

    var nextLine: String {
        if progress.shell > homeShell { return tr("The \(Rules.shells[progress.shell - 1].name) is ready") }
        guard progress.shell < Rules.shells.count else { return tr("You reached the pearl palace") }
        let next = Rules.shells[progress.shell]
        return tr("\(tr("\(next.days - progress.totalDays) more days")) to the \(next.name)")
    }
}
