import SwiftUI

enum SheetKind: String, Identifiable { case days, contact; var id: String { rawValue } }
enum PageKind: String, Identifiable { case shells, settings, arrive, share, unlock; var id: String { rawValue } }

/// The one main screen. The crab stays, and the controls change around it.
struct StageView: View {
    @Bindable var game: Game
    @State private var sheet: SheetKind?
    @State private var page: PageKind?
    @State private var pageAfterSheet: PageKind?
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        GeometryReader { geo in
            let fit = Fit(geo.size)
            TimelineView(.animation(minimumInterval: game.settled ? 1 / T.fps : nil, paused: game.freeze != nil)) { time in
                let t = game.time(time.date)
                ZStack {
                    SceneView(game: game, fit: fit, t: t, clock: game.clock(time.date)) { sheet = .days }
                    LinearGradient(colors: [.clear, Color(hex: 0x0C0E1E).opacity(0.72)], startPoint: .top, endPoint: .bottom)
                        .frame(height: 210 * fit.s)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .allowsHitTesting(false)
                    words(fit, t)
                    if game.mode == .home || game.mode == .eat {
                        HomeControls(game: game, fit: fit, page: $page).opacity(homeOpacity(t))
                            .allowsHitTesting(game.mode == .home)
                            .accessibilityHidden(game.mode != .home)
                    }
                    if game.mode == .hold { HoldControls(game: game, done: t >= T.hold).opacity(seg(t, 0.3, 0.55)) }
                    if showsPicker(t) { PickerView(game: game, fit: fit, t: t) }
                    NoteView(game: game, fit: fit, t: t)
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
        }
        .ignoresSafeArea()
        .overlay { if game.mode == .welcome { WelcomeView(game: game).transition(.identity) } }
        .overlay {
            // Hides typed words in the app switcher.
            if phase != .active && game.mode == .write { Color.night.ignoresSafeArea() }
        }
        .background(Color.night.ignoresSafeArea())
        .statusBarHidden(false)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .sheet(item: $sheet, onDismiss: { page = pageAfterSheet; pageAfterSheet = nil }) { kind in
            DaysSheet(game: game, kind: kind) { pageAfterSheet = .shells; sheet = nil }
        }
        .fullScreenCover(item: $page, onDismiss: { checkArrival() }) { kind in
            switch kind {
            case .shells: ShellsPage(store: game.store, shop: game.shop)
            case .settings: SettingsPage(game: game)
            case .arrive: ArrivePage(store: game.store)
            case .share: SharePage(store: game.store)
            case .unlock: UnlockPage(store: game.store, shop: game.shop)
            }
        }
        .task { game.shop.start() }
        .onAppear { game.calm = calm; openDemoPage(); checkArrival() }
        .onChange(of: calm) { game.calm = calm }
        .onChange(of: phase) {
            if phase == .active { game.store.refreshToday(); checkArrival() }
            if phase == .background { game.leftApp() }
        }
        .onChange(of: game.mode) { checkArrival() }
        .onChange(of: game.store.today) { checkArrival() }
        .onChange(of: game.store.unlocked) { checkArrival() }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: DispatchQueue.main)) { _ in
            game.store.refreshToday()
        }
    }

    /// The new shell moment waits for the home screen, so it never interrupts an urge.
    private func checkArrival() {
        guard game.mode == .home, game.freeze == nil, page == nil, sheet == nil, pageAfterSheet == nil else { return }
        if game.store.takeArrival() { page = .arrive }
    }

    private func openDemoPage() {
        #if DEBUG
        let args = UserDefaults.standard
        sheet = args.string(forKey: "sheet").flatMap(SheetKind.init)
        page = args.string(forKey: "page").flatMap(PageKind.init)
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
            .font(.display(27)).foregroundStyle(Color.cream)
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: 300)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .padding(.bottom, up * fit.s)
            .opacity(opacity)
            .accessibilityHidden(opacity == 0)
            .accessibilityAddTraits(.updatesFrequently)
            .allowsHitTesting(false)
    }

    private func spoken(_ t: Double) -> String {
        guard game.mode == .hold else { return game.line }
        if t >= T.hold { return "Still want to send it?" }
        if t < 7 { return "Don't text until I'm out." }
        return (t - 7).truncatingRemainder(dividingBy: 10) < 4 ? "Breathe in" : "Breathe out"
    }
}

// MARK: Buttons

struct MainButton: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline).lineLimit(1).minimumScaleFactor(0.7)
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(enabled ? Color.cream : Color(hex: 0x8F8A86), in: .rect(cornerRadius: 18))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(duration: 0.2), value: configuration.isPressed)
    }
}

struct GhostButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline).lineLimit(1).minimumScaleFactor(0.7)
            .foregroundStyle(Color.cream)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(Color(hex: 0x141224).opacity(0.62), in: .rect(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Color.cream.opacity(0.75), lineWidth: 2))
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

    private var next: String {
        let store = game.store
        if store.progress.shell > store.homeShell { return "The \(store.currentShell.name) is ready" }
        guard let n = store.nextShell else { return "You reached the pearl palace" }
        return "\(plural(n.days - store.progress.totalDays, "more day")) to the \(n.name)"
    }

    var body: some View {
        ZStack {
            HStack(alignment: .top, spacing: 4) {
                Button { page = .settings } label: {
                    Image(systemName: "line.3.horizontal").font(.system(size: 21, weight: .semibold))
                        .foregroundStyle(Color.cream).frame(width: 44, height: 44).contentShape(.rect)
                }
                .buttonStyle(.plain).accessibilityLabel("Settings")
                Button { page = .shells } label: {
                    Text(next).font(.subheadline).foregroundStyle(Color.cream.opacity(0.85))
                        .multilineTextAlignment(.leading).lineLimit(3).minimumScaleFactor(0.8)
                        .frame(width: 158 * min(1, fit.s), alignment: .leading)
                        .frame(minHeight: 44).contentShape(.rect)
                }
                .buttonStyle(.plain).accessibilityHint("Shows all shells")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.leading, 12).padding(.top, max(24, 62 * fit.s + min(0, fit.oy)))

            HStack(spacing: 12) {
                Button("Feed \(game.store.state.crabName)") { game.openPicker() }.buttonStyle(MainButton())
                Button("Hold on") { game.startHold() }.buttonStyle(GhostButton()).frame(width: 112)
            }
            .padding(.horizontal, 20).padding(.bottom, 34)
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
    }
}

struct HoldControls: View {
    let game: Game
    let done: Bool
    var body: some View {
        HStack(spacing: 12) {
            if done {
                Button("Feed it instead") { game.openPicker() }.buttonStyle(GhostButton())
                Button("No, I'm good") { game.endHold() }.buttonStyle(MainButton())
            } else {
                Button("Stop") { game.endHold() }.buttonStyle(GhostButton())
            }
        }
        .padding(.horizontal, 20).padding(.bottom, 34)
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
            UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28).fill(Color.cloth)
                .frame(height: 320 * fit.s)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .offset(y: slide * 330 * fit.s)
            VStack(spacing: 0) {
                CloseButton { game.go(.home) }.frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 12)
                Text("What are we feeding it?").font(.display(27)).foregroundStyle(Color.cream)
                    .multilineTextAlignment(.center).frame(maxWidth: 240)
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
        let shift = open ? (h > 0 ? (1 - spring) * 46 : 46) : seg(t, 0, 0.25) * 30
        let c = fit.itemCenter(i)
        return Button { game.choose(food) } label: {
            VStack(spacing: 5) {
                Image("f_\(food.id)").resizable().frame(width: 82, height: 82).brightness(0.03).stickerEdge(1.5)
                Text(food.name).font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.cream)
                    .lineLimit(1).minimumScaleFactor(0.8).frame(height: 20)
            }
            .frame(width: 90).contentShape(.rect)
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
                note.scaleEffect(x: p.sx, y: p.sy).rotationEffect(.degrees(p.rot)).offset(y: p.y)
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
        .frame(maxWidth: 345)
        .padding(.horizontal, 24)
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
