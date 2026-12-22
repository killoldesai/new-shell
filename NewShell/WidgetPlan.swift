import Foundation

/// What the crab does in a widget at one moment.
enum Beat: Equatable {
    /// Down also shuts the eyes, so it is only for a short wave.
    case still, up, down, sleep

    var claw: Double {
        switch self {
        case .up: 14
        case .down: -8
        default: 0
        }
    }
}

/// iPhones do not let a widget move all the time. It gets a list of moments, and glides from one to the next.
enum WidgetPlan {
    struct Step: Equatable {
        let date: Date
        let beat: Beat
    }

    static let wave: [Beat] = [.up, .down, .up, .down, .still]

    /// Waves after a tap, changes a little every half hour, and sleeps from 10 in the evening to 7.
    /// Every midnight is in the list, because the number of days changes then.
    static func steps(now: Date, poked: Date?, moves: Bool, calendar: Calendar = .current) -> [Step] {
        let today = calendar.startOfDay(for: now)
        let nights = (1...14).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        guard moves else { return ([now] + nights).map { Step(date: $0, beat: .still) } }

        var first = [Step(date: now, beat: beat(now, calendar))]
        if let poked, abs(now.timeIntervalSince(poked)) < 5 {
            first = wave.enumerated().map { Step(date: now.addingTimeInterval(Double($0.offset)), beat: $0.element) }
            first.append(Step(date: now.addingTimeInterval(20), beat: beat(now, calendar)))
        }

        let half = (now.timeIntervalSince1970 / 1800).rounded(.down) * 1800
        var later = Set(nights)
        for i in 1...48 { later.insert(Date(timeIntervalSince1970: half + Double(i) * 1800)) }
        for day in [today] + nights {
            for hour in [7, 22] {
                if let d = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day) { later.insert(d) }
            }
        }
        let last = first[first.count - 1].date
        return first + later.filter { $0 > last }.sorted().map { Step(date: $0, beat: beat($0, calendar)) }
    }

    private static func beat(_ date: Date, _ calendar: Calendar) -> Beat {
        let hour = calendar.component(.hour, from: date)
        if hour < 7 || hour >= 22 { return .sleep }
        return Int(date.timeIntervalSince1970 / 1800) % 2 == 0 ? .still : .up
    }
}
