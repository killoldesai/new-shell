import Foundation

/// Everything the app remembers. It never holds what was typed.
struct CrabState: Codable, Equatable {
    var crabName = "Pip"
    /// Local calendar day, "YYYY-MM-DD".
    var lastContactDate: String
    var bankedDays = 0
    var itemsEaten = 0
    var reminder = false
    var sound = true
    /// The newest home the crab has already moved into on screen.
    var seenShell = 1
    /// Days on the share picture.
    var showDays = true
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
        Shell(days: 0, name: "bottle cap"), Shell(days: 3, name: "plain little shell"),
        Shell(days: 7, name: "teacup"), Shell(days: 14, name: "striped shell"),
        Shell(days: 21, name: "snow globe"), Shell(days: 30, name: "mossy cottage"),
        Shell(days: 45, name: "disco ball"), Shell(days: 60, name: "lighthouse"),
        Shell(days: 90, name: "pearl palace"),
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

    /// Real contact: keep the days earned, start again today. Necessary contact never calls this.
    static func recordContact(_ s: CrabState, today: String) -> CrabState {
        var n = s
        n.bankedDays += progress(s, today: today).currentDays
        n.lastContactDate = today
        return n
    }

    /// Fixing a wrong date in Settings. Moving it back must not count the same days twice.
    static func correctDate(_ s: CrabState, to day: String) -> CrabState {
        var n = s
        let back = max(0, dayNumber(s.lastContactDate) - dayNumber(day))
        n.bankedDays = max(0, s.bankedDays - back)
        n.lastContactDate = day
        return n
    }
}

func plural(_ n: Int, _ word: String) -> String { "\(n) \(word)\(n == 1 ? "" : "s")" }
