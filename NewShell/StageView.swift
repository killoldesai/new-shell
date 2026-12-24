import StoreKit
import SwiftUI

enum SheetKind: String, Identifiable { case days, contact; var id: String { rawValue } }
enum PageKind: String, Identifiable { case shells, settings, arrive, share, unlock, privacy, colour, widgets; var id: String { rawValue } }

/// The one main screen. The crab stays, and the controls change around it.
struct StageView: View {
    @Bindable var game: Game
    @State private var sheet: SheetKind?
    @State private var page: PageKind?
    @State private var pageAfterSheet: PageKind?
    @State private var arrived = false
    @Environment(\.requestReview) private var requestReview
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        GeometryReader { safe in
            GeometryReader { geo in
                let fit = Fit(geo.size)
                TimelineView(.animation(minimumInterval: game.settled ? 1 / T.fps : nil, paused: game.freeze != nil)) { time in
                    let t = game.time(time.date)
                    ZStack {
                        SceneView(game: game, fit: fit, t: t, clock: game.clock(time.date)) { sheet = .days }
                        LinearGradient(colors: [.clear, Color(hex: 0x180C2C).opacity(0.78)], startPoint: .top, endPoint: .bottom)
                            .frame(height: 210 * fit.s)
                            .frame(maxHeight: .infinity, alignment: .bottom)
                            .allowsHitTesting(false)
                        words(fit, t)
                        if game.mode == .home || game.mode == .eat {
                            HomeControls(game: game, fit: fit, page: $page).opacity(homeOpacity(t))
                                .allowsHitTesting(game.mode == .home)
                                .accessibilityHidden(game.mode != .home)
                        }
                        if game.mode == .hold { HoldControls(game: game, fit: fit, done: t >= T.hold).opacity(seg(t, 0.3, 0.55)) }
                        if showsPicker(t) { PickerView(game: game, fit: fit, t: t) }
                        NoteView(game: game, fit: fit, t: t, side: safe.safeAreaInsets.trailing)
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                }
            }
            .ignoresSafeArea()
        }
        .overlay { if game.mode == .welcome { WelcomeView(game: game).transition(.identity) } }
        .tour(.home, store: game.store, ready: game.mode == .home && !game.tender && page == nil && sheet == nil && pageAfterSheet == nil)
        .overlay {
            // Hides typed words in the app switcher.
            if phase != .active && (game.mode == .write || !game.text.isEmpty) { Color.night.ignoresSafeArea() }
        }
        .background(Color.night.ignoresSafeArea())
        .statusBarHidden(false)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .sheet(item: $sheet, onDismiss: { page = pageAfterSheet; pageAfterSheet = nil }) { kind in
            DaysSheet(game: game, kind: kind) { pageAfterSheet = .shells; sheet = nil }
        }
        .fullScreenCover(item: $page, onDismiss: { checkArrival(); askForRating() }) { kind in
            switch kind {
            case .shells: ShellsPage(store: game.store, shop: game.shop)
            case .settings: SettingsPage(game: game)
            case .arrive: ArrivePage(store: game.store)
            case .share: SharePage(store: game.store)
            case .unlock: UnlockPage(store: game.store, shop: game.shop)
            case .privacy: PrivacyPage()
            case .colour: ColourPage(store: game.store, shop: game.shop)
            case .widgets: WidgetsPage(store: game.store)
            }
        }
        .task { game.shop.start() }
        .onOpenURL { url in
            guard url.host() == "hold", game.store.saved != nil else { return }
            if page == .arrive { game.store.state.seenShell -= 1 } // shown again later
            arrived = false
            sheet = nil
            pageAfterSheet = nil
            page = nil
            game.holdNow()
        }
        .onAppear { game.calm = calm; openDemoPage(); checkArrival() }
        .onChange(of: calm) { game.calm = calm }
        .onChange(of: phase) {
            if phase == .active { game.store.refreshToday(); checkArrival() }
            if phase == .background { game.leftApp() }
        }
        .onChange(of: game.mode) { checkArrival() }
        .onChange(of: page) { if page != nil { game.tender = false } }
        .onChange(of: game.store.today) { checkArrival() }
        .onChange(of: game.store.unlocked) { checkArrival() }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: DispatchQueue.main)) { _ in
            game.store.refreshToday()
        }
    }

    /// The new shell moment waits for the home screen, so it never interrupts an urge.
    private func checkArrival() {
        guard game.mode == .home, game.freeze == nil, page == nil, sheet == nil, pageAfterSheet == nil else { return }
        if game.store.takeArrival() { page = .arrive; arrived = true }
    }

    /// Only after the new shell moment, and never during an urge or soon after contact. Apple limits how often it shows.
    private func askForRating() {
        guard arrived, page == nil else { return }
        arrived = false
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            guard game.mode == .home, !game.tender, page == nil, sheet == nil, Rules.goodTimeToRate(game.store.progress) else { return }
            requestReview()
        }
    }

    private func openDemoPage() {
        #if DEBUG
        let args = UserDefaults.standard
        sheet = args.string(forKey: "sheet").flatMap(SheetKind.init)
        page = args.string(forKey: "page").flatMap(PageKind.init)
        guard args.string(forKey: "demo") != nil else { return }
        // Tells ci/shots.sh that the screen has settled: eight quarter seconds in a row without a stall.
        Task {
            var calm = 0, tries = 0
            while calm < 8, tries < 120 {
                let start = Date()
                try? await Task.sleep(for: .milliseconds(250))
                calm = Date().timeIntervalSince(start) < 0.5 ? calm + 1 : 0
                tries += 1
            }
            try? Data().write(to: URL.temporaryDirectory.appending(path: "ready"))
        }
        #endif
    }

    private func homeOpacity(_ t: Double) -> Double {
        game.mode == .home ? seg(t, 0.3, 0.55) : seg(t, T.end - 0.25, T.end)
    }

    private func showsPicker(_ t: Double) -> Bool {
        switch game.mode {
        case .pick: true
        case .eat: game.item != nil && t < 0.4
        case .home, .write: game.previous == .pick && t < 0.3
        default: false
        }
    }

    // MARK: The crab's words

    private func words(_ fit: Fit, _ t: Double) -> some View {
        let rest = wordsBottom(shell: game.store.homeShell)
        let up = game.mode == .eat ? lerp(590, rest, easeInOut(seg(t, T.back, T.end))) : rest
        let opacity: Double = switch game.mode {
        case .eat: seg(t, T.happy + 0.35, T.happy + 0.55)
        case .home, .hold: seg(t, 0.3, 0.55)
        default: 0
        }
        return Text(spoken(t))
            .font(.display(27 * fit.ui)).foregroundStyle(Color.cream)
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: 300 * fit.ui)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .padding(.bottom, up * fit.s)
            .opacity(opacity)
            .accessibilityHidden(opacity == 0)
            .accessibilityAddTraits(.updatesFrequently)
            .allowsHitTesting(false)
    }

    private func spoken(_ t: Double) -> String {
        guard game.mode == .hold else { return game.line }
        if t >= T.hold { return tr("Still want to send it?") }
        if t < 7 { return tr("Don't text until I'm out.") }
        return (t - 7).truncatingRemainder(dividingBy: 10) < 4 ? tr("Breathe in") : tr("Breathe out")
    }
}

// MARK: Buttons

struct MainButton: ButtonStyle {
    /// Bigger on iPad.
    var ui: CGFloat = 1
    @ScaledMetric(relativeTo: .headline) private var letters: CGFloat = 17
    @Environment(\.isEnabled) private var enabled
    @Environment(\.dynamicTypeSize) private var size
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: letters * ui, weight: .semibold)).lineLimit(size.isAccessibilitySize ? 3 : 1).minimumScaleFactor(0.7).multilineTextAlignment(.center)
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 12).padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 58 * ui)
            .background {
                RoundedRectangle(cornerRadius: 20).fill(enabled ? Color.lamp : Color(hex: 0x8F8594))
            }
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(duration: 0.2), value: configuration.isPressed)
    }
}

struct GhostButton: ButtonStyle {
    var ui: CGFloat = 1
    @ScaledMetric(relativeTo: .headline) private var letters: CGFloat = 17
    @Environment(\.dynamicTypeSize) private var size
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: letters * ui, weight: .semibold)).lineLimit(size.isAccessibilitySize ? 3 : 1).minimumScaleFactor(0.7).multilineTextAlignment(.center)
            .foregroundStyle(Color.cream)
            .padding(.horizontal, 12).padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 58 * ui)
            .background(Color.dusk.opacity(0.66), in: .rect(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Color.cream.opacity(0.75), lineWidth: 2))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(duration: 0.2), value: configuration.isPressed)
    }
}

struct CloseButton: View {
    var color = Color.cream
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark").font(.system(size: 18, weight: .semibold)).foregroundStyle(color)
                .frame(width: 44, height: 44).contentShape(.rect)
        }
        .buttonStyle(.plain).accessibilityLabel("Close")
    }
}

struct HomeControls: View {
    let game: Game
    let fit: Fit
    @Binding var page: PageKind?
    @ScaledMetric(relativeTo: .footnote) private var letters: CGFloat = 13

    var body: some View {
        ZStack {
            HStack(alignment: .top, spacing: fit.lineGap) {
                Button { page = .settings } label: {
                    Image(systemName: "gearshape").font(.system(size: 21, weight: .semibold))
                        .foregroundStyle(Color.cream).frame(width: 44, height: 44).contentShape(.rect)
                }
                .buttonStyle(.plain).accessibilityLabel("Settings").spot(.menu)
                Button { page = .shells } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(game.store.status.nextLine).font(.system(size: letters * fit.buttons, weight: .medium)).foregroundStyle(Color.cream)
                            .multilineTextAlignment(.leading).lineLimit(3).minimumScaleFactor(0.8)
                        Bar(value: game.store.status.nextBar, height: 4)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .frame(width: fit.lineWidth, alignment: .leading)
                    .background(Color.dusk.opacity(0.5), in: .rect(cornerRadius: 16))
                    .frame(minHeight: 44).contentShape(.rect)
                }
                .buttonStyle(.plain).accessibilityHint("Shows all shells").spot(.next)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.leading, 12).padding(.top, max(24, 62 * fit.s + min(0, fit.oy)))

            HStack(spacing: 12) {
                Button("Feed \(game.store.state.crabName)") { game.openPicker() }.buttonStyle(MainButton(ui: fit.buttons)).spot(.feed)
                Button("Hold on") { game.startHold() }.buttonStyle(GhostButton(ui: fit.buttons)).frame(width: 112 * fit.buttons).spot(.hold)
            }
            .frame(maxWidth: 560 * fit.buttons).padding(.horizontal, 20).padding(.bottom, 34)
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
    }
}

struct HoldControls: View {
    let game: Game
    let fit: Fit
    let done: Bool
    var body: some View {
        HStack(spacing: 12) {
            if done {
                Button("Feed it instead") { game.openPicker() }.buttonStyle(GhostButton(ui: fit.buttons))
                Button("No, I'm good") { game.endHold() }.buttonStyle(MainButton(ui: fit.buttons))
            } else {
                Button("Stop") { game.endHold() }.buttonStyle(GhostButton(ui: fit.buttons))
            }
        }
        .frame(maxWidth: 560 * fit.buttons).padding(.horizontal, 20).padding(.bottom, 34)
        .frame(maxHeight: .infinity, alignment: .bottom)
    }
}

// MARK: Picking an item

struct PickerView: View {
    let game: Game
    let fit: Fit
    let t: Double

    private var open: Bool { game.mode == .pick }

    var body: some View {
        let slide = open ? 1 - easeInOut(seg(t, 0.05, 0.45)) : easeInOut(seg(t, 0, 0.3))
        let fade = open ? seg(t, 0.25, 0.45) : 1 - seg(t, 0, 0.2)
        ZStack {
            UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28).fill(Color.dusk)
                .frame(height: 320 * fit.s).opacity(game.calm ? fade : 1)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .offset(y: game.calm ? 0 : slide * 330 * fit.s)
            VStack(spacing: 0) {
                CloseButton { game.go(.home) }.frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 12)
                Text("What are we feeding it?").font(.display(27 * fit.ui)).foregroundStyle(Color.cream)
                    .multilineTextAlignment(.center).frame(maxWidth: 260 * fit.ui)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
            }
            .padding(.top, max(20, 62 * fit.s + min(0, fit.oy))).opacity(fade)
            ForEach(Array(Food.all.enumerated()), id: \.element.id) { i, food in cell(food, i) }
        }
        .allowsHitTesting(open)
        .accessibilityHidden(!open)
    }

    private func cell(_ food: Food, _ i: Int) -> some View {
        let h = clamp((stepped(t) - 0.28 - Double(i) * 0.045) / 0.3)
        let spring = game.calm ? (h > 0 ? 1 : 0) : 1 - cos(h * 7) * exp(-h * 4.5)
        let opacity = open ? (h > 0 ? 1 : 0) : (food == game.item ? 0 : 1 - seg(t, 0, 0.22))
        let shift: Double = open ? (h > 0 ? (1 - spring) * 46 : 46) : game.calm ? 0 : seg(t, 0, 0.25) * 30
        let c = fit.itemCenter(i), m = fit.wide ? fit.s : min(1, fit.s) // smaller on a small iPhone, so items never overlap
        return Button { game.choose(food) } label: {
            VStack(spacing: 5) {
                Image("f_\(food.id)").resizable().frame(width: 82 * m, height: 82 * m).brightness(0.03).stickerEdge(1.5).accessibilityHidden(true)
                Text(food.name).font(.system(size: 14 * max(1, m), weight: .semibold)).foregroundStyle(Color.cream)
                    .lineLimit(1).minimumScaleFactor(0.8).frame(height: 20 * max(1, m))
            }
            .frame(width: 90 * m).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .opacity(opacity)
        .position(x: c.x, y: c.y + 12.5 + shift)
    }
}

// MARK: Typing the text

struct NoteView: View {
    @Bindable var game: Game
    let fit: Fit
    let t: Double
    /// Room for the clock, which iPhone Duo shows at the side.
    let side: CGFloat
    @FocusState private var typing: Bool

    /// nil when the note is not on screen.
    private var place: (y: Double, rot: Double, sx: Double, sy: Double)? {
        if game.mode == .write || (game.mode == .home && game.previous == .write && t < 0.3) {
            let q = game.mode == .write ? easeOut(seg(t, 0.12, 0.5)) : 1 - seg(t, 0, 0.25)
            return ((1 - q) * -290, -1.2 + (1 - q) * 4, 1, 1)
        }
        if game.mode == .eat && game.item == nil && t < T.fly && !game.calm {
            let q = (seg(t, T.crumple, T.fly) * 6).rounded(.down) / 6
            return (40 * q, -1.2 - 20 * q, 1 - 0.72 * q, 1 - 0.5 * q)
        }
        return nil
    }

    var body: some View {
        ZStack {
            if let p = place {
                note.scaleEffect(x: p.sx, y: p.sy).rotationEffect(.degrees(game.calm ? -1.2 : p.rot))
                    .offset(y: game.calm ? 0 : p.y).opacity(game.calm ? 1 + p.y / 290 : 1)
                    .padding(.top, max(26, 66 * fit.s + min(0, fit.oy)))
                    .frame(maxHeight: .infinity, alignment: .top)
                    .allowsHitTesting(game.mode == .write)
            }
        }
        .onChange(of: game.mode, initial: true) { typing = game.mode == .write && game.freeze == nil }
    }

    private var note: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                Text("What do you want to send them?").font(.footnote.weight(.semibold)).foregroundStyle(Color(hex: 0x6A5A4C))
                Spacer()
                CloseButton(color: Color(hex: 0x5B4C40)) { game.closeNote() }.padding(.top, -12).padding(.trailing, -10)
            }
            TextField("What do you want to send them?", text: $game.text,
                      prompt: Text("Write it here instead").foregroundStyle(Color(hex: 0x7A6752)), axis: .vertical)
                .font(.title3).foregroundStyle(Color.ink).tint(Color.coral)
                .lineLimit(3, reservesSpace: true)
                .autocorrectionDisabled()
                .focused($typing)
                .onChange(of: game.text) { if game.text.count > 280 { game.text = String(game.text.prefix(280)) } }
            HStack {
                Spacer()
                Button("Feed it") { game.feedText() }
                    .font(.headline).foregroundStyle(Color.cream)
                    .padding(.horizontal, 22).frame(minHeight: 44)
                    .background(game.canFeedText ? Color.ink : Color(hex: 0x77706A), in: .rect(cornerRadius: 14))
                    .disabled(!game.canFeedText)
            }
        }
        .padding(EdgeInsets(top: 18, leading: 20, bottom: 14, trailing: 20))
        .background(TornPaper().fill(Color(hex: 0xF3E4C6)).shadow(color: .black.opacity(0.35), radius: 8, y: 5))
        .environment(\.colorScheme, .light)
        .frame(maxWidth: fit.wide ? 440 : 345)
        .padding(.leading, 24)
        .padding(.trailing, side > 0 && fit.size.width < 440 + 2 * side ? side + 6 : 24)
    }
}

/// A note with slightly uneven edges.
struct TornPaper: Shape {
    func path(in r: CGRect) -> Path {
        let pts: [(Double, Double)] = [
            (0, 0.02), (0.07, 0), (0.18, 0.016), (0.31, 0.003), (0.46, 0.017), (0.6, 0), (0.75, 0.015), (0.88, 0.002),
            (1, 0.022), (0.993, 0.2), (1, 0.42), (0.991, 0.63), (1, 0.82), (0.992, 0.98), (0.86, 1), (0.72, 0.984),
            (0.57, 0.998), (0.41, 0.982), (0.27, 1), (0.12, 0.985), (0.006, 0.996), (0, 0.8), (0.008, 0.58), (0, 0.35), (0.007, 0.16),
        ]
        var p = Path()
        p.addLines(pts.map { CGPoint(x: r.minX + $0.0 * r.width, y: r.minY + $0.1 * r.height) })
        p.closeSubpath()
        return p
    }
}
