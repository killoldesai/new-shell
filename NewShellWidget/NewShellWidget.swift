import AppIntents
import SwiftUI
import WidgetKit

/// The crab at home, with the days.
@main
struct NewShellWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "crab", provider: Days()) { entry in
            CrabWidgetView(entry: entry)
        }
        .configurationDisplayName("Your crab")
        .description("Your crab at home, and your days.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular, .accessoryInline])
        .contentMarginsDisabled()
    }
}

/// A tap on the crab makes it wave, without opening the app.
struct PokeCrab: AppIntent {
    static var title: LocalizedStringResource = "Tap your crab"
    static var isDiscoverable = false

    func perform() async throws -> some IntentResult {
        Saved.defaults.set(Date().timeIntervalSince1970, forKey: Saved.pokedKey)
        return .result()
    }
}

struct CrabEntry: TimelineEntry {
    let date: Date
    let look: WidgetLook
}

struct Days: TimelineProvider {
    typealias Entry = CrabEntry

    private func onLockScreen(_ context: Context) -> Bool {
        switch context.family {
        case .accessoryCircular, .accessoryRectangular, .accessoryInline: true
        default: false
        }
    }

    private func entry(_ date: Date, _ crab: CrabState?, _ unlocked: Bool, _ beat: Beat, _ context: Context) -> Entry {
        Entry(date: date, look: WidgetLook(crab, unlocked: unlocked, today: Rules.string(date), beat: beat, lockScreen: onLockScreen(context)))
    }

    private func sample(_ context: Context) -> Entry {
        let now = Date()
        return entry(now, CrabState(lastContactDate: Rules.adding(-12, to: Rules.string(now))), false, .up, context)
    }

    func placeholder(in context: Context) -> Entry { sample(context) }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        let d = Saved.defaults, crab = Saved.crab(in: d)
        completion(crab == nil && context.isPreview ? sample(context) : entry(Date(), crab, d.bool(forKey: Saved.unlockedKey), .up, context))
    }

    /// The list covers two weeks, and is made again every day. The app also asks for a new one after every change.
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let d = Saved.defaults, crab = Saved.crab(in: d), unlocked = d.bool(forKey: Saved.unlockedKey), now = Date()
        let tapped = d.double(forKey: Saved.pokedKey)
        let steps = WidgetPlan.steps(now: now, poked: tapped > 0 ? Date(timeIntervalSince1970: tapped) : nil,
                                     moves: (crab?.widgetMoves ?? true) && (crab?.homeWidgets ?? true) && !onLockScreen(context))
        completion(Timeline(entries: steps.map { entry($0.date, crab, unlocked, $0.beat, context) },
                            policy: .after(now.addingTimeInterval(86_400))))
    }
}

struct CrabWidgetView: View {
    let entry: CrabEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryInline: Text(inline).containerBackground(.clear, for: .widget)
        case .accessoryCircular:
            ZStack { AccessoryWidgetBackground(); LockCircle(look: entry.look) }.containerBackground(.clear, for: .widget)
        case .accessoryRectangular: LockLines(look: entry.look).containerBackground(.clear, for: .widget)
        case .systemMedium: card(.wide)
        case .systemLarge: card(.large)
        default: card(.small)
        }
    }

    private var inline: String {
        if entry.look.resting { return "New Shell" }
        return entry.look.count.map(dayCount) ?? entry.look.words
    }

    private func card(_ shape: CardShape) -> some View {
        CardContent(look: entry.look, shape: shape) { crab in
            if entry.look.status == nil {
                crab
            } else {
                Button(intent: PokeCrab()) { crab }.buttonStyle(.plain)
            }
        } hold: { label in
            Link(destination: URL(string: "newshell://hold")!) { label }
        }
        .containerBackground(for: .widget) { CardBackground(look: entry.look, shape: shape) }
    }
}
