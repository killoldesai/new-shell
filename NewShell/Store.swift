import Foundation
import Observation
import UserNotifications
import WidgetKit

/// Saves the crab on this phone only.
@MainActor @Observable
final class Store {
    static let freeShells = Status.freeShells
    @ObservationIgnored private let defaults: UserDefaults
    private(set) var saved: CrabState?
    /// Remembered so the right home shows at once. Apple's answer always wins, see Shop.refresh().
    var unlocked: Bool { didSet { defaults.set(unlocked, forKey: Saved.unlockedKey); refreshWidgets() } }
    var today = Rules.string(Date())

    init(defaults: UserDefaults = Saved.defaults) {
        self.defaults = defaults
        unlocked = defaults.bool(forKey: Saved.unlockedKey)
        saved = Saved.crab(in: defaults)
    }

    /// Reading before setup gives a fresh crab. Writing always saves.
    var state: CrabState {
        get { saved ?? CrabState(lastContactDate: today) }
        set {
            saved = newValue
            if let data = try? JSONEncoder().encode(newValue) { defaults.set(data, forKey: Saved.crabKey) }
            refreshWidgets()
        }
    }

    private func refreshWidgets() { WidgetCenter.shared.reloadAllTimelines() }

    var status: Status { Status(state, unlocked: unlocked, today: today) }
    var progress: Progress { status.progress }
    var nextShell: Shell? { progress.shell < Rules.shells.count ? Rules.shells[progress.shell] : nil }
    var currentShell: Shell { Rules.shells[progress.shell - 1] }
    var homeShell: Int { status.homeShell }
    /// A paid colour turns back to coral if the purchase is refunded.
    var colour: CrabColour { status.colour }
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
        defaults.removeObject(forKey: Saved.crabKey)
        defaults.removeObject(forKey: Saved.pokedKey)
        refreshWidgets()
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
        content.body = tr("Your crab is awake.")
        var time = DateComponents()
        time.hour = 21
        time.minute = 30
        let trigger = UNCalendarNotificationTrigger(dateMatching: time, repeats: true)
        do {
            try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            return true
        } catch { return false }
    }

    /// True when notifications were turned off later in the iPhone's settings.
    static func blocked() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
    }

    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }
}
