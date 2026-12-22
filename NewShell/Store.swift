import Foundation
import Observation
import UserNotifications

/// Saves the crab on this phone only.
@MainActor @Observable
final class Store {
    private static let key = "crab", unlockedKey = "unlocked"
    static let freeShells = 4
    @ObservationIgnored private let defaults: UserDefaults
    private(set) var saved: CrabState?
    /// Remembered so the right home shows at once. Apple's answer always wins, see Shop.refresh().
    var unlocked: Bool { didSet { defaults.set(unlocked, forKey: Self.unlockedKey) } }
    var today = Rules.string(Date())

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        unlocked = defaults.bool(forKey: Self.unlockedKey)
        if let data = defaults.data(forKey: Self.key) {
            saved = try? JSONDecoder().decode(CrabState.self, from: data)
        }
    }

    /// Reading before setup gives a fresh crab. Writing always saves.
    var state: CrabState {
        get { saved ?? CrabState(lastContactDate: today) }
        set {
            saved = newValue
            if let data = try? JSONEncoder().encode(newValue) { defaults.set(data, forKey: Self.key) }
        }
    }

    var progress: Progress { Rules.progress(state, today: today) }
    var nextShell: Shell? { progress.shell < Rules.shells.count ? Rules.shells[progress.shell] : nil }
    var currentShell: Shell { Rules.shells[progress.shell - 1] }
    /// Where the crab lives. It waits in the last free shell until the rest are unlocked.
    var homeShell: Int { min(progress.shell, unlocked ? Rules.shells.count : Self.freeShells) }
    var home: Shell { Rules.shells[homeShell - 1] }

    func refreshToday() { today = Rules.string(Date()) }

    static func cleanName(_ name: String) -> String {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return n.isEmpty ? "Pip" : String(n.prefix(14))
    }

    func begin(name: String, lastContact: String) {
        state = CrabState(crabName: Self.cleanName(name), lastContactDate: lastContact)
        state.seenShell = homeShell // no new shell moment on the first day
    }

    /// True once for each new home.
    func takeArrival() -> Bool {
        guard saved != nil, homeShell > state.seenShell else { return false }
        state.seenShell = homeShell
        return true
    }

    func erase() {
        saved = nil
        defaults.removeObject(forKey: Self.key)
        Reminder.cancel()
    }
}

/// One quiet message each evening. It never mentions an ex or a breakup.
enum Reminder {
    private static let id = "evening"

    static func schedule() async -> Bool {
        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return false }
        let content = UNMutableNotificationContent()
        content.body = "Your crab is awake."
        var time = DateComponents()
        time.hour = 21
        time.minute = 30
        let trigger = UNCalendarNotificationTrigger(dateMatching: time, repeats: true)
        do {
            try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            return true
        } catch { return false }
    }

    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }
}
