import Foundation

/// Everything the app remembers. It never holds what was typed.
struct CrabState: Codable, Equatable {
    var crabName = "Pip"
    /// Local calendar day, "YYYY-MM-DD".
    var lastContactDate: String
    var bankedDays = 0
    /// The date and days before the date was corrected in Settings, so a wrong tap can always be undone.
    var firstDate: String?
    var firstBank: Int?
    var itemsEaten = 0
    var reminder = false
    var sound = true
    /// The newest home the crab has already moved into on screen.
    var seenShell = 1
    /// Days on the share picture.
    var showDays = true
    var colour = CrabColour.coral
    // Widgets, all on at first.
    var homeWidgets = true
    var lockWidgets = true
    var widgetDays = true
    var widgetMoves = true
    /// The walkthroughs already shown.
    var seen: [String] = []

    init(crabName: String = "Pip", lastContactDate: String, bankedDays: Int = 0) {
        self.crabName = crabName
        self.lastContactDate = lastContactDate
        self.bankedDays = bankedDays
    }
}

extension CrabState {
    /// Anything a newer version added may be missing, so an update never loses the days.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(lastContactDate: try c.decode(String.self, forKey: .lastContactDate))
        crabName = try c.decodeIfPresent(String.self, forKey: .crabName) ?? crabName
        bankedDays = try c.decodeIfPresent(Int.self, forKey: .bankedDays) ?? 0
        firstDate = try c.decodeIfPresent(String.self, forKey: .firstDate)
        firstBank = try c.decodeIfPresent(Int.self, forKey: .firstBank)
        itemsEaten = try c.decodeIfPresent(Int.self, forKey: .itemsEaten) ?? 0
        reminder = try c.decodeIfPresent(Bool.self, forKey: .reminder) ?? false
        sound = try c.decodeIfPresent(Bool.self, forKey: .sound) ?? true
        seenShell = try c.decodeIfPresent(Int.self, forKey: .seenShell) ?? 1
        showDays = try c.decodeIfPresent(Bool.self, forKey: .showDays) ?? true
        colour = (try? c.decodeIfPresent(CrabColour.self, forKey: .colour)) ?? .coral
        homeWidgets = try c.decodeIfPresent(Bool.self, forKey: .homeWidgets) ?? true
        lockWidgets = try c.decodeIfPresent(Bool.self, forKey: .lockWidgets) ?? true
        widgetDays = try c.decodeIfPresent(Bool.self, forKey: .widgetDays) ?? true
        widgetMoves = try c.decodeIfPresent(Bool.self, forKey: .widgetMoves) ?? true
        seen = try c.decodeIfPresent([String].self, forKey: .seen) ?? []
    }
}

struct Shell: Equatable {
    let days: Int
    let name: String
    var title: String { name.prefix(1).uppercased() + name.dropFirst() }
}

struct Progress: Equatable {
    let currentDays: Int
    let totalDays: Int
    /// 1 to 9.
    let shell: Int
}

/// Day counting on calendar days, so clock changes cannot break it.
enum Rules {
    static let shells: [Shell] = [
        Shell(days: 0, name: tr("bottle cap")), Shell(days: 3, name: tr("plain little shell")),
        Shell(days: 7, name: tr("teacup")), Shell(days: 14, name: tr("striped shell")),
        Shell(days: 21, name: tr("snow globe")), Shell(days: 30, name: tr("mossy cottage")),
        Shell(days: 45, name: tr("disco ball")), Shell(days: 60, name: tr("lighthouse")),
        Shell(days: 90, name: tr("pearl palace")),
    ]

    private static let utc: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        return c
    }()

    private static func localCalendar(_ zone: TimeZone) -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = zone
        return c
    }

    static func dayNumber(_ day: String) -> Int {
        let p = day.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3,
              let d = utc.date(from: DateComponents(year: p[0], month: p[1], day: p[2])) else { return 0 }
        return Int((d.timeIntervalSince1970 / 86_400).rounded())
    }

    static func string(_ date: Date, zone: TimeZone = .current) -> String {
        let c = localCalendar(zone).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 1970, c.month ?? 1, c.day ?? 1)
    }

    /// Noon on that day, for date pickers.
    static func date(_ day: String, zone: TimeZone = .current) -> Date {
        let p = day.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return Date() }
        return localCalendar(zone).date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12)) ?? Date()
    }

    static func adding(_ days: Int, to day: String) -> String {
        let d = Date(timeIntervalSince1970: Double(dayNumber(day) + days) * 86_400)
        return string(d, zone: TimeZone(secondsFromGMT: 0)!)
    }

    static func progress(_ s: CrabState, today: String) -> Progress {
        let current = max(0, dayNumber(today) - dayNumber(s.lastContactDate))
        let total = s.bankedDays + current
        return Progress(currentDays: current, totalDays: total, shell: shells.filter { $0.days <= total }.count)
    }

    /// A new shell can also arrive soon after contact, because total days stay. That is no time to ask for a rating.
    static func goodTimeToRate(_ p: Progress) -> Bool { p.shell > 1 && p.currentDays >= 3 }

    /// Real contact: keep the days earned, start again today. Necessary contact never calls this.
    static func recordContact(_ s: CrabState, today: String) -> CrabState {
        var n = s
        n.bankedDays += progress(s, today: today).currentDays
        n.lastContactDate = today
        n.firstDate = nil
        n.firstBank = nil
        return n
    }

    /// Fixing a wrong date in Settings. Moving it back must not count the same days twice.
    /// It always counts from the first date, so trying several dates never loses days.
    static func correctDate(_ s: CrabState, to day: String) -> CrabState {
        var n = s
        let first = s.firstDate ?? s.lastContactDate, bank = s.firstBank ?? s.bankedDays
        n.firstDate = first
        n.firstBank = bank
        n.bankedDays = max(0, bank - max(0, dayNumber(first) - dayNumber(day)))
        n.lastContactDate = day
        return n
    }
}
