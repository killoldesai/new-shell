import SwiftUI

private let helpURL = URL(string: "https://findahelpline.com")!
private let rateURL = URL(string: "https://apps.apple.com/app/id6850697788?action=write-review")!

/// Turns a saved "YYYY-MM-DD" into a date for the pickers.
private func dayBinding(_ get: @escaping () -> String, _ set: @escaping (String) -> Void) -> Binding<Date> {
    Binding(get: { Rules.date(get()) }, set: { set(Rules.string($0)) })
}

private struct Field: ViewModifier {
    func body(content: Content) -> some View {
        content.padding(.horizontal, 14).frame(maxWidth: .infinity, minHeight: 50)
            .background(Color.panel, in: .rect(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color(hex: 0x6B5A78), lineWidth: 1.5))
    }
}

// MARK: Welcome

/// Three short scenes with the real crab, then the two things the app needs to know.
struct WelcomeView: View {
    let game: Game
    @State private var day = Rules.string(Date())
    @State private var name = ""
    @FocusState private var naming: Bool
    @AccessibilityFocusState private var reading: Bool

    private static let steps = [
        (tr("Want to text your ex?"), tr("Feed it to me instead. I eat texts, photos and love letters.")),
        (tr("No texts, nicer home."), tr("The longer you go without contact, the better my home gets. You never lose one.")),
        (tr("Hard moment?"), tr("Press Hold on. I hide for 90 seconds, and you breathe with me.")),
        (tr("When did you last have contact?"), tr("This starts your day count. Everything stays on this device.")),
        (tr("What's my name?"), tr("You can change it later.")),
    ]

    private var step: Int { min(game.step, Self.steps.count - 1) }

    var body: some View {
        GeometryReader { safe in
            VStack(spacing: 0) {
                HStack {
                    if step > 0 {
                        Button { go(step - 1) } label: {
                            Image(systemName: "chevron.left").font(.system(size: 20, weight: .semibold)).frame(width: 44, height: 44).contentShape(.rect)
                        }
                        .accessibilityLabel("Back")
                    }
                    Spacer()
                    if step < 3 {
                        Button { go(3) } label: { Text("Skip").font(.headline).padding(.horizontal, 14).frame(minHeight: 44).contentShape(.rect) }
                    }
                }
                .buttonStyle(.plain).padding(.leading, 10 + safe.safeAreaInsets.leading).padding(.trailing, 10 + safe.safeAreaInsets.trailing).shadow(color: .black.opacity(0.4), radius: 3, y: 1)
                Spacer(minLength: 0)
                panel
            }
            .ignoresSafeArea(edges: .horizontal) // the clock at the side of iPhone Duo is above the panel
        }
        .foregroundStyle(Color.cream).tint(Color.coral)
        .environment(\.colorScheme, .dark)
    }

    private var panel: some View {
        let words = Self.steps[step], n = step + 1, all = Self.steps.count
        return VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 8) {
                Text(words.0).font(.display(29)).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader).accessibilityFocused($reading)
                Text(words.1).font(.body).foregroundStyle(Color.mist).fixedSize(horizontal: false, vertical: true)
                if step == 3 {
                    DatePicker("Last contact", selection: dayBinding({ day }, { day = $0 }), in: ...Date(), displayedComponents: .date)
                        .modifier(Field()).padding(.top, 6)
                }
                if step == 4 {
                    TextField("Name your crab", text: $name, prompt: Text("Pip").foregroundStyle(Color.dim))
                        .focused($naming).submitLabel(.done).autocorrectionDisabled().modifier(Field()).padding(.top, 6)
                        .onChange(of: name) { if name.count > 14 { name = String(name.prefix(14)) } }
                }
            }
            .frame(minHeight: 150, alignment: .top) // the button stays in one place
            HStack(spacing: 7) {
                ForEach(0..<all, id: \.self) { i in
                    Capsule().fill(i == step ? Color.glow : Color.white.opacity(0.25)).frame(width: i == step ? 24 : 8, height: 8)
                }
            }
            .accessibilityElement(children: .ignore).accessibilityLabel(tr("\(n) of \(all)"))
            .padding(.bottom, 8)
            Button(step == 4 ? tr("Move in") : tr("Next")) {
                if step == 4 { game.moveIn(name: name, lastContact: day) } else { go(step + 1) }
            }
            .buttonStyle(MainButton())
        }
        .frame(maxWidth: 560, alignment: .leading).frame(maxWidth: .infinity)
        .padding(EdgeInsets(top: 22, leading: 22, bottom: 12, trailing: 22))
        .background {
            UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28).fill(Color.dusk).ignoresSafeArea(edges: [.bottom, .horizontal])
        }
    }

    private func go(_ next: Int) {
        naming = false
        withAnimation(game.calm ? nil : .snappy(duration: 0.25)) { game.step = next }
        reading = true
    }
}

// MARK: Days and contact

struct DaysSheet: View {
    let game: Game
    @State var kind: SheetKind
    let openShells: () -> Void
    @State private var height: CGFloat = 340
    @Environment(\.dismiss) private var dismiss

    private var store: Store { game.store }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if kind == .days { days } else { contact }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(EdgeInsets(top: 28, leading: 24, bottom: 12, trailing: 24))
            .overlay(alignment: .topTrailing) { CloseButton(color: .ink) { dismiss() }.padding(.top, 18).padding(.trailing, 14) }
            .background(GeometryReader { g in
                Color.clear.onChange(of: g.size.height, initial: true) { height = g.size.height }
            })
        }
        .scrollBounceBehavior(.basedOnSize)
        .ignoresSafeArea(edges: .horizontal) // the clock at the side of iPhone Duo is higher up
        .foregroundStyle(Color.ink)
        .presentationDetents([.height(height)])
        .presentationBackground(Color.cream)
        .presentationCornerRadius(28)
        .environment(\.colorScheme, .light)
    }

    private func title(_ s: String) -> some View {
        Text(s).font(.display(29)).padding(.trailing, 48).padding(.bottom, 6).accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private var days: some View {
        let p = store.progress, s = store.state, cur = store.currentShell
        title(p.currentDays > 0 ? tr("\(dayCount(p.currentDays)) without contact") : tr("A new day one"))
        Text(s.itemsEaten > 0 ? tr("\(s.crabName) has eaten \(tr("\(s.itemsEaten) things")) for you.")
             : tr("\(s.crabName) has eaten nothing for you yet."))
            .foregroundStyle(Color.umber).padding(.bottom, 20)
        Bar(value: store.status.toNext, height: 10, track: Color(hex: 0xE4D2B8)).padding(.bottom, 8)
        HStack {
            Text(cur.title)
            Spacer()
            Text(store.nextShell.map { tr("\($0.title) at \($0.days)") } ?? tr("Last shell"))
        }
        .font(.subheadline).foregroundStyle(Color.umber).padding(.bottom, 22)
        Button(action: openShells) { outlined { Text("See all shells").font(.headline).frame(maxWidth: .infinity) } }.buttonStyle(.plain)
        Button { withAnimation { kind = .contact } } label: { quiet(tr("I had contact")) }.buttonStyle(.plain)
    }

    @ViewBuilder private var contact: some View {
        let n = store.progress.currentDays
        title(tr("It happens."))
        Text("What kind of contact was it?").foregroundStyle(Color.umber).padding(.bottom, 20)
        choice(tr("We talked or texted"), n > 0
               ? tr("Start a new day one. The days you have still count for shells.") : tr("Today stays day one.")) {
            store.state = Rules.recordContact(store.state, today: store.today)
            game.say(tr("Still my favorite human. Same shell, new day."))
            dismiss()
        }
        choice(tr("It was necessary"), tr("Children, work, money or legal. Your days stay the same.")) {
            game.say(tr("That one doesn't count. You're doing fine."))
            dismiss()
        }
        Link(destination: helpURL) { quiet(tr("Not safe with them? Get help")) }
    }

    private func outlined(@ViewBuilder _ content: () -> some View) -> some View {
        content().padding(.horizontal, 16).padding(.vertical, 14).frame(minHeight: 54)
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color(hex: 0xB9A688), lineWidth: 1.5))
            .contentShape(.rect)
    }

    private func choice(_ head: String, _ detail: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            outlined {
                VStack(alignment: .leading, spacing: 2) {
                    Text(head).font(.headline)
                    Text(detail).font(.subheadline).foregroundStyle(Color.umber)
                }
                .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(.plain).padding(.bottom, 10)
    }

    private func quiet(_ s: String) -> some View {
        Text(s).font(.callout.weight(.semibold)).foregroundStyle(Color(hex: 0x5C4A4A))
            .frame(maxWidth: .infinity, minHeight: 44).contentShape(.rect).padding(.top, 8)
    }
}

// MARK: Full pages

struct PageFrame<Content: View>: View {
    let title: String
    /// Shown on the first visit.
    var tour: Tour?
    var store: Store?
    /// Opened from another page: it slides in, with Apple's own back button.
    var pushed = false
    @ViewBuilder let content: Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if pushed {
            screen
        } else {
            NavigationStack { screen }.tint(Color.cream).environment(\.colorScheme, .dark)
        }
    }

    private var screen: some View {
        ScrollViewReader { scroller in
            if let tour, let store {
                page.tour(tour, store: store) { scroller.scrollTo($0, anchor: UnitPoint(x: 0.5, y: 0.1)) }
            } else {
                page
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(title).font(.display(22, .title3)).foregroundStyle(Color.cream).lineLimit(1).minimumScaleFactor(0.6)
                    .accessibilityAddTraits(.isHeader)
            }
            if !pushed {
                ToolbarItem(placement: .topBarTrailing) { CloseButton { dismiss() } }
            }
        }
        .toolbarBackground(Color.dusk, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }

    private var page: some View {
        ScrollView {
            content.tint(Color.coral)
                .frame(maxWidth: 600).frame(maxWidth: .infinity).padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .foregroundStyle(Color.cream)
        .background(Color.dusk.ignoresSafeArea())
    }
}

/// Side by side, or stacked when the reader uses very large text.
func sideBySide(_ size: DynamicTypeSize) -> AnyLayout {
    size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: 14))
}

struct ShellsPage: View {
    let store: Store
    let shop: Shop
    @State private var sharing = false
    @State private var unlocking = false
    @Environment(\.dynamicTypeSize) private var size
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let p = store.progress
        PageFrame(title: tr("Shells"), tour: .shells, store: store) {
            VStack(alignment: .leading, spacing: 0) {
                HomeWindow(shell: store.homeShell, colour: store.colour, top: 466, lines: 456, label: tr("\(store.state.crabName) in the \(store.home.name)")).spot(.home)
                Text(store.home.title).font(.display(24, .title2)).padding(.top, 16)
                Text("\(dayCount(p.totalDays)) in total. You never lose a shell.").foregroundStyle(Color.mist).padding(.bottom, 10)
                VStack(spacing: 0) {
                    ForEach(Array(Rules.shells.enumerated()), id: \.offset) { i, shell in
                        row(shell, i + 1, total: p.totalDays)
                    }
                }
                .padding(.horizontal, 14).background(Color.panel, in: .rect(cornerRadius: 20)).spot(.trail)
                Button("Share my crab") { sharing = true }.buttonStyle(MainButton()).spot(.share).padding(.top, 20)
                if !store.unlocked && p.shell >= Store.freeShells {
                    Button("Unlock the last five shells") { unlocking = true }.buttonStyle(GhostButton()).padding(.top, 12)
                }
            }
            .navigationDestination(isPresented: $sharing) { SharePage(store: store, pushed: true) }
            .navigationDestination(isPresented: $unlocking) { UnlockPage(store: store, shop: shop, pushed: true) }
        }
        // After paying, go home so the crab can move in.
        .onChange(of: unlocking) { if !unlocking && store.homeShell > store.state.seenShell { dismiss() } }
    }

    private func row(_ shell: Shell, _ number: Int, total: Int) -> some View {
        let here = number == store.homeShell, had = number <= store.homeShell, ready = shell.days <= total
        return HStack(spacing: 14) {
            Image(decorative: store.colour.picture("thumb\(number)")).resizable().frame(width: 50, height: 50).clipShape(Circle())
                .opacity(had ? 1 : 0.55)
            sideBySide(size).callAsFunction {
                VStack(alignment: .leading, spacing: 1) {
                    Text(shell.title)
                    Text(shell.days == 0 ? tr("The start") : dayCount(shell.days)).font(.footnote).foregroundStyle(Color.mist)
                }
                if !size.isAccessibilitySize { Spacer() }
                Text(here ? tr("Home now") : had ? tr("Lived in") : ready ? tr("Ready to unlock") : tr("in \(shell.days - total) days"))
                    .font(.subheadline.weight(here ? .semibold : .regular))
                    .foregroundStyle(here ? Color.glow : Color.mist)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, size.isAccessibilitySize ? 10 : 0)
        .foregroundStyle(had ? Color.cream : Color.dim)
        .frame(minHeight: 64)
        .overlay(alignment: .top) { if number > 1 { Color.line.frame(height: 1) } }
        .accessibilityElement(children: .combine)
    }
}

struct SettingsPage: View {
    let game: Game
    @State private var name = ""
    @State private var askDelete = false
    @State private var reminderBlocked = false
    @State private var privacy = false
    @State private var colours = false
    @State private var widgets = false
    @FocusState private var naming: Bool
    @Environment(\.dynamicTypeSize) private var size
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    private var store: Store { game.store }

    var body: some View {
        PageFrame(title: tr("Settings"), tour: .settings, store: store) {
            VStack(spacing: 16) {
                group {
                    HStack {
                        Text("Crab's name")
                        TextField("Crab's name", text: $name).multilineTextAlignment(.trailing)
                            .autocorrectionDisabled().submitLabel(.done).focused($naming).foregroundStyle(Color.mist)
                    }
                    .frame(minHeight: 56)
                    line
                    Button { colours = true } label: {
                        HStack(spacing: 10) {
                            Text("Crab's color")
                            Spacer()
                            Text(store.colour.name).foregroundStyle(Color.mist)
                            Circle().fill(Color(hex: store.colour.hex)).frame(width: 22, height: 22).accessibilityHidden(true)
                            Chevron()
                        }
                        .frame(minHeight: 56).contentShape(.rect)
                    }
                    .buttonStyle(.plain).accessibilityElement(children: .combine)
                    line
                    sideBySide(size).callAsFunction {
                        Text("Last contact").accessibilityHidden(true)
                        if !size.isAccessibilitySize { Spacer() }
                        DatePicker("Last contact", selection: dayBinding({ store.state.lastContactDate }, {
                            store.state = Rules.correctDate(store.state, to: $0)
                        }), in: ...Date(), displayedComponents: .date).labelsHidden()
                    }
                    .frame(minHeight: 56).padding(.vertical, size.isAccessibilitySize ? 10 : 0)
                }
                .spot(.look)
                group {
                    Button { widgets = true } label: {
                        HStack(spacing: 10) {
                            Text("Widgets")
                            Spacer()
                            Text(store.state.homeWidgets || store.state.lockWidgets ? tr("On") : tr("Off")).foregroundStyle(Color.mist)
                            Chevron()
                        }
                        .frame(minHeight: 56).contentShape(.rect)
                    }
                    .buttonStyle(.plain).accessibilityElement(children: .combine)
                    line
                    Button { store.state.seen = [] } label: {
                        Text("Show the tips again").frame(maxWidth: .infinity, minHeight: 56, alignment: .leading).contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
                .spot(.widgets)
                group {
                    Toggle(isOn: Binding(get: { store.state.reminder }, set: setReminder)) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Evening reminder")
                            Text("Only says \"Your crab is awake.\"").font(.footnote).foregroundStyle(Color.mist)
                        }
                    }
                    .frame(minHeight: 60)
                    line
                    Toggle("Sounds", isOn: Binding(get: { store.state.sound }, set: { store.state.sound = $0 })).frame(minHeight: 56)
                }
                group {
                    Link(destination: helpURL) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Need real support?")
                            Text("Find someone to talk to, free, in your country. In danger now? Call your local emergency number.")
                                .font(.footnote).foregroundStyle(Color.mist).multilineTextAlignment(.leading)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 12).contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    line
                    Button { privacy = true } label: {
                        HStack {
                            Text("Privacy")
                            Spacer()
                            Chevron()
                        }
                        .frame(minHeight: 56).contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
                .spot(.help)
                group {
                    Link(destination: rateURL) {
                        Text("Rate New Shell").frame(maxWidth: .infinity, minHeight: 56, alignment: .leading).contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    line
                    Button { Task { await game.shop.restore() } } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Restore purchase")
                            if store.unlocked || game.shop.note != .none {
                                Text(store.unlocked ? tr("All shells are open.") : game.shop.note.text).font(.footnote).foregroundStyle(Color.mist)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading).contentShape(.rect)
                    }
                    .buttonStyle(.plain).disabled(game.shop.busy)
                    line
                    Button { askDelete = true } label: {
                        Text("Delete everything").fontWeight(.semibold).foregroundStyle(Color(hex: 0xFF9D8A))
                            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading).contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .confirmationDialog("Delete everything?", isPresented: $askDelete, titleVisibility: .visible) {
                        Button("Delete everything", role: .destructive) { naming = false; dismiss(); game.eraseAll() }
                        Button("Keep it", role: .cancel) {}
                    } message: {
                        Text("Your days, shells and \(store.state.crabName)'s name will be gone. This cannot be undone.")
                    }
                }
                Text("What you feed \(store.state.crabName) is never saved or sent anywhere.")
                    .font(.footnote).foregroundStyle(Color.mist).multilineTextAlignment(.center)
            }
            .navigationDestination(isPresented: $privacy) { PrivacyPage(pushed: true) }
            .navigationDestination(isPresented: $widgets) { WidgetsPage(store: store, pushed: true) }
            .navigationDestination(isPresented: $colours) { ColourPage(store: store, shop: game.shop, pushed: true) }
        }
        .onAppear { name = store.state.crabName; game.shop.note = .none }
        .onChange(of: name) { if name.count > 14 { name = String(name.prefix(14)) } }
        .task { if store.state.reminder, await Reminder.blocked() { store.state.reminder = false; Reminder.cancel() } }
        .onChange(of: naming) { if !naming { saveName() } }
        .onDisappear { saveName() }
        .alert("Notifications are off", isPresented: $reminderBlocked) {
            Button("Open Settings") { if let u = URL(string: UIApplication.openSettingsURLString) { openURL(u) } }
            Button("Not now", role: .cancel) {}
        } message: { Text("Turn on notifications for New Shell to get the evening reminder.") }
    }

    private var line: some View { Color.line.frame(height: 1) }

    private func group(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(spacing: 0, content: content).modifier(Panel())
    }

    private func saveName() {
        guard store.saved != nil else { return } // deleted: nothing may bring it back
        name = Store.cleanName(name)
        if name != store.state.crabName { store.state.crabName = name }
    }

    private func setReminder(_ on: Bool) {
        store.state.reminder = on
        guard on else { return Reminder.cancel() }
        Task {
            let ok = await Reminder.schedule()
            guard store.saved != nil else { return Reminder.cancel() } // deleted meanwhile
            if !ok { store.state.reminder = false; reminderBlocked = true }
        }
    }
}

/// Says that a row opens another page.
struct Chevron: View {
    var body: some View {
        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color.dim).accessibilityHidden(true)
    }
}

/// Six clay colours. Trying one on is free; four of them come with the unlock.
struct ColourPage: View {
    let store: Store
    let shop: Shop
    var pushed = false
    @State private var tried: CrabColour?
    @State private var unlocking = false

    private var shown: CrabColour { tried ?? store.colour }
    private var locked: Bool { !shown.free && !store.unlocked }

    var body: some View {
        PageFrame(title: tr("Crab's color"), pushed: pushed) {
            VStack(alignment: .leading, spacing: 16) {
                HomeWindow(shell: store.homeShell, colour: shown, top: 466, lines: 456, label: tr("\(store.state.crabName) in \(shown.name)"))
                Text(shown.name).font(.display(24, .title2))
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                    ForEach(CrabColour.allCases) { swatch($0) }
                }
                if locked {
                    Text("This color comes with the last five shells, in one payment.").foregroundStyle(Color.mist)
                    Button("See the offer") { unlocking = true }.buttonStyle(MainButton())
                }
            }
            .navigationDestination(isPresented: $unlocking) { UnlockPage(store: store, shop: shop, pushed: true) }
        }
        .onChange(of: store.unlocked) { if store.unlocked, let tried { store.state.colour = tried } }
    }

    private func swatch(_ c: CrabColour) -> some View {
        Button {
            tried = c
            if c.free || store.unlocked { store.state.colour = c }
        } label: {
            RoundedRectangle(cornerRadius: 16).fill(Color(hex: c.hex)).frame(height: 60)
                .overlay {
                    if !c.free && !store.unlocked { Image(systemName: "lock.fill").foregroundStyle(Color.ink) }
                }
                .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Color.cream, lineWidth: c == shown ? 4 : 0) }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(c.name)
        .accessibilityValue(!c.free && !store.unlocked ? tr("Locked") : "")
        .accessibilityAddTraits(c == shown ? .isSelected : [])
    }
}

/// Apple asks for this inside the app. Keep it true: change it whenever the app saves or sends something new.
struct PrivacyPage: View {
    var pushed = false
    private let parts = [
        (tr("What you type"), tr("Your words are deleted while the crab eats them, or when you close the note or leave the app. They are never saved, logged or sent.")),
        (tr("What is saved"), tr("Your crab's name, your last contact date, your day count, how many things it has eaten, the last shell it moved into and your settings, such as the tips you have seen and your last tap on a widget. The app keeps them on this device. If you back up your device, they are part of that backup.")),
        (tr("What is sent to us"), tr("Nothing. There is no account, no ads and no tracking.")),
        (tr("If you buy more shells"), tr("Apple handles the payment. The app only learns whether the shells are unlocked.")),
        (tr("Links and sharing"), tr("The support link opens findahelpline.com, which has its own privacy policy. A picture leaves the app only when you share it.")),
        (tr("Deleting"), tr("Delete everything in Settings clears all of it from the app. Your purchase stays with your Apple account.")),
    ]

    var body: some View {
        PageFrame(title: tr("Privacy"), pushed: pushed) {
            VStack(alignment: .leading, spacing: 22) {
                ForEach(parts, id: \.0) { head, words in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(head).font(.headline).accessibilityAddTraits(.isHeader)
                        Text(words).foregroundStyle(Color.mist)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
