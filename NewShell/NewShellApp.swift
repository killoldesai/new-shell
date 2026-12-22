import SwiftUI

@main
struct NewShellApp: App {
    @State private var game: Game

    init() {
        #if DEBUG
        if let mode = UserDefaults.standard.string(forKey: "demo").flatMap(Mode.init) {
            _game = State(initialValue: Self.demoGame(mode))
            return
        }
        #endif
        _game = State(initialValue: Game(store: Store()))
    }

    var body: some Scene {
        WindowGroup { StageView(game: game).preferredColorScheme(.dark) }
    }

    #if DEBUG
    /// Used by ci/shots.sh. Example: -demo eat -t 2.4 -item teddy -days 30
    private static func demoGame(_ mode: Mode) -> Game {
        let args = UserDefaults.standard
        let box = UserDefaults(suiteName: "demo")!
        box.removePersistentDomain(forName: "demo")
        let store = Store(defaults: box)
        store.unlocked = args.bool(forKey: "unlocked")
        if mode == .welcome {
            let game = Game(store: store)
            game.step = args.integer(forKey: "step")
            return Self.frozen(game, mode)
        }
        store.begin(name: "", lastContact: Rules.adding(-(args.object(forKey: "days") == nil ? 12 : args.integer(forKey: "days")), to: store.today))
        store.state.colour = args.string(forKey: "colour").flatMap(CrabColour.init) ?? .coral
        // Walkthroughs only where the picture is about one.
        store.state.seen = Tour.all.map(\.id).filter { $0 != args.string(forKey: "tour") }
        store.state.homeWidgets = !args.bool(forKey: "widgetsOff")
        let game = Game(store: store)
        game.shop.demoPrice = "$9.99"
        return frozen(game, mode)
    }

    private static func frozen(_ game: Game, _ mode: Mode) -> Game {
        let args = UserDefaults.standard
        if args.object(forKey: "t") != nil { game.demo(mode, at: args.double(forKey: "t"), item: args.string(forKey: "item")) }
        return game
    }
    #endif
}
