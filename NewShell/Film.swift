#if DEBUG
import UIKit

/// Saves the app's own animations frame by frame, for the App Store video. Used by ci/film.sh.
/// Every animation is worked out from the time, so each frame is exact even on a slow Mac.
@MainActor
enum Film {
    static let fps = 30.0
    private static var clock = 0.0
    private static var count = 0

    static func run(_ game: Game) async {
        let words = UserDefaults.standard.string(forKey: "words") ?? "i miss you"
        try? await Task.sleep(for: .seconds(3))
        let hi = tr("Got something you shouldn't send?")

        await clip("type", 2.9) { t in
            game.text = String(words.prefix(max(0, Int((t - 0.75) / 0.11) + (t < 0.75 ? 0 : 1))))
            game.film(.write, after: .home, item: nil, at: t, clock: clock, line: hi, happy: false)
        }
        await clip("text", 6.35) { t in
            game.text = t < T.grab ? words : ""
            game.film(.eat, after: .write, item: nil, at: t, clock: clock, line: Food.paperLines[0], happy: false)
        }
        await clip("pick", 1.8) { t in game.film(.pick, after: .home, item: nil, at: t, clock: clock, line: hi, happy: false) }
        for id in ["photo", "teddy", "tape"] {
            await clip(id, 3.6) { t in
                game.film(.eat, after: .pick, item: id, at: t, clock: clock, line: "", happy: false)
            }
        }
        await clip("hold", 2.65) { t in game.film(.hold, after: .home, item: nil, at: t, clock: clock, line: hi, happy: false) }
        await clip("out", 5.45) { t in game.film(.hold, after: .home, item: nil, at: T.hold - 3 + t, clock: clock, line: hi, happy: false) }
        for days in [0, 3, 7, 14, 21, 30, 45, 60, 90] {
            game.store.begin(name: "", lastContact: Rules.adding(-days, to: game.store.today))
            game.store.state.seen = [Tour.home.id] // no walkthrough in the video
            await clip("day\(days)", days == 90 ? 3.65 : 0.65) { t in
                game.film(.home, after: .home, item: nil, at: 9 + t, clock: clock, line: tr("Look at you. Not texting."), happy: true)
            }
        }
        try? Data().write(to: URL.temporaryDirectory.appending(path: "ready"))
    }

    private static func clip(_ name: String, _ seconds: Double, _ set: (Double) -> Void) async {
        let args = UserDefaults.standard, parts = max(1, args.integer(forKey: "parts")) // several Macs share the work
        if let only = args.string(forKey: "only"), !only.split(separator: ",").contains(where: { name.hasPrefix($0) }) { return }
        count += 1
        guard count % parts == args.integer(forKey: "part") % parts else { return }
        let folder = URL.temporaryDirectory.appending(path: "film/\(name)")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for i in 0..<Int((seconds * fps).rounded()) {
            set(Double(i) / fps)
            clock += 1 / fps
            try? await Task.sleep(for: .milliseconds(i == 0 ? 400 : 34)) // SwiftUI draws the change first
            save(folder.appending(path: String(format: "%04d.jpg", i)))
        }
    }

    private static func save(_ file: URL) {
        guard let window = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first else { return }
        let format = UIGraphicsImageRendererFormat(for: window.traitCollection)
        format.opaque = true
        format.preferredRange = .standard
        let picture = UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        try? picture.jpegData(compressionQuality: 0.95)?.write(to: file)
    }
}
#endif
