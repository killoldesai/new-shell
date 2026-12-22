import AVFoundation
import Observation
import UIKit

/// Which screen is showing and when it started. The views work out everything else from the time.
@MainActor @Observable
final class Game {
    private(set) var mode: Mode
    private(set) var previous: Mode = .home
    private(set) var started: Date
    private(set) var from = Camera.of(.home)
    /// The app only needs to redraw 12 times a second once a screen has settled.
    private(set) var settled = false
    private(set) var item: Food?
    var happy = false
    var line = "Got something you shouldn't send?"
    var text = ""
    var calm = false
    /// Stops time, for test screenshots.
    @ObservationIgnored var freeze: Double?

    @ObservationIgnored private let opened = Date()
    @ObservationIgnored private var running: Task<Void, Never>?
    @ObservationIgnored private var paperCount = 0
    @ObservationIgnored private let sounds = Sounds()
    @ObservationIgnored let store: Store
    @ObservationIgnored let shop: Shop

    init(store: Store) {
        self.store = store
        shop = Shop(store: store)
        mode = store.saved == nil ? .welcome : .home
        started = Date(timeIntervalSinceNow: -9)
        from = Camera.of(mode)
        settled = true
    }

    func time(_ now: Date) -> Double { freeze ?? max(0, now.timeIntervalSince(started)) }
    func clock(_ now: Date) -> Double { freeze ?? max(0, now.timeIntervalSince(opened)) }

    func camera(_ t: Double) -> Camera {
        guard mode == .eat else { return .mix(from, .of(mode), easeInOut(seg(t, 0, 0.5))) }
        if calm { return t < T.back ? .of(.eat) : .of(.home) }
        return t < T.back
            ? .mix(from, .of(.eat), easeInOut(seg(t, 0.05, 0.85)))
            : .mix(.of(.eat), .of(.home), easeInOut(seg(t, T.back, T.end)))
    }

    func go(_ next: Mode) {
        let now = Date()
        from = camera(time(now))
        previous = mode
        mode = next
        started = now
        settled = false
        running?.cancel()
        running = Task { [weak self] in
            if next == .eat {
                await self?.playMeal()
            } else {
                try? await Task.sleep(for: .seconds(1.6))
                if !Task.isCancelled { self?.settled = true }
            }
        }
    }

    // MARK: Taps

    func openPicker() {
        guard mode == .home || mode == .hold else { return }
        happy = false
        item = nil
        go(.pick)
    }

    func choose(_ food: Food) {
        guard mode == .pick else { return }
        guard let say = food.say else { text = ""; return go(.write) }
        item = food
        line = say
        store.state.itemsEaten += 1
        go(.eat)
    }

    func feedText() {
        guard mode == .write, canFeedText else { return }
        item = nil
        line = Food.paperLines[paperCount % Food.paperLines.count]
        paperCount += 1
        store.state.itemsEaten += 1
        go(.eat)
    }

    var canFeedText: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    func closeNote() { text = ""; go(.home) }

    func startHold() {
        guard mode == .home else { return }
        happy = false
        go(.hold)
    }

    func endHold() {
        let done = time(Date()) >= T.hold
        line = done ? "Look at you. Not texting." : "I'm here if it comes back."
        happy = done
        go(.home)
    }

    func moveIn(name: String, lastContact: String) {
        store.begin(name: name, lastContact: lastContact)
        say("Hi. I'm \(store.state.crabName). I eat bad ideas.")
        go(.home)
    }

    func say(_ words: String) { line = words; happy = false }

    func eraseAll() {
        store.erase()
        text = ""
        happy = false
        go(.welcome)
    }

    /// Typed words must not stay around when the app is left.
    func leftApp() {
        if mode == .write { closeNote() }
        text = ""
    }

    // MARK: Eating

    private func playMeal() async {
        let begin = started
        let food = item
        var cues: [(Double, String)] = [food == nil ? (T.crumple, "crumple") : (0, "pop"), (T.grab, "catch")]
        for (i, t) in T.bite.enumerated() { cues.append((t, food.map { "b_\($0.id)" } ?? "munch\(i % 3 + 1)")) }
        cues += [(3.62, "munch2"), (3.87, "munch3"), (4.12, "munch1"), (T.gulp, "gulp"), (T.burp, "burp")]
        for (t, name) in cues {
            guard await wait(until: t, since: begin) else { return }
            // Back from another app: skip what was missed.
            if Date().timeIntervalSince(begin) - t < 0.3 { sounds.play(name, on: store.state.sound) }
            if name == "crumple" || name == "pop" { continue }
            if t == T.grab { text = "" }
            if t == T.grab || T.bite.contains(t) { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
        }
        guard await wait(until: T.end, since: begin) else { return }
        happy = true
        from = .of(.home)
        previous = .eat
        mode = .home
        started = Date(timeIntervalSinceNow: -9)
        settled = true
    }

    private func wait(until t: Double, since begin: Date) async -> Bool {
        let left = t - Date().timeIntervalSince(begin)
        if left > 0 { try? await Task.sleep(for: .seconds(left)) }
        return !Task.isCancelled
    }

    #if DEBUG
    /// Opens one frozen moment, for the pictures made on GitHub.
    func demo(_ mode: Mode, at t: Double, item id: String?) {
        self.mode = mode
        item = Food.all.first { $0.id == id && $0.say != nil }
        if let say = item?.say { line = say }
        if mode == .write { text = "i miss you" }
        from = mode == .eat ? .of(item == nil ? .write : .pick) : .of(mode)
        previous = mode
        freeze = t
    }
    #endif
}

/// Short sounds. They follow the phone's silent switch and do not stop other music.
@MainActor
final class Sounds {
    private var players: [String: AVAudioPlayer] = [:]

    func play(_ name: String, on: Bool) {
        guard on else { return }
        if players.isEmpty { try? AVAudioSession.sharedInstance().setCategory(.ambient) }
        if players[name] == nil, let url = Bundle.main.url(forResource: name, withExtension: "wav") {
            players[name] = try? AVAudioPlayer(contentsOf: url)
        }
        guard let p = players[name] else { return }
        p.volume = 0.7
        p.currentTime = 0
        p.play()
    }
}
