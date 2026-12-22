import SwiftUI

private let helpURL = URL(string: "https://findahelpline.com")!

/// Turns a saved "YYYY-MM-DD" into a date for the pickers.
private func dayBinding(_ get: @escaping () -> String, _ set: @escaping (String) -> Void) -> Binding<Date> {
    Binding(get: { Rules.date(get()) }, set: { set(Rules.string($0)) })
}

private struct Field: ViewModifier {
    func body(content: Content) -> some View {
        content.padding(.horizontal, 14).frame(maxWidth: .infinity, minHeight: 50)
            .background(Color.panel, in: .rect(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color(hex: 0x5D6A96), lineWidth: 1.5))
    }
}

// MARK: Welcome

struct WelcomeView: View {
    let game: Game
    @State private var day = Rules.string(Date())
    @State private var name = ""
    @FocusState private var naming: Bool

    var body: some View {
        VStack(spacing: 0) {
            if !naming {
                Text("Feed it to me,\nnot your ex.").font(.display(32, .largeTitle)).foregroundStyle(Color.cream)
                    .multilineTextAlignment(.center).padding(.top, 40).accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 6) {
                DatePicker("Last day you had contact", selection: dayBinding({ day }, { day = $0 }), in: ...Date(), displayedComponents: .date)
                    .font(.subheadline.weight(.semibold)).modifier(Field()).padding(.bottom, 8)
                Text("Name your crab").font(.subheadline.weight(.semibold)).accessibilityHidden(true)
                TextField("Name your crab", text: $name, prompt: Text("Pip").foregroundStyle(Color(hex: 0xA9B1CC)))
                    .focused($naming).submitLabel(.done).autocorrectionDisabled().modifier(Field())
                    .onChange(of: name) { if name.count > 14 { name = String(name.prefix(14)) } }
                Text("Everything stays on this phone.").font(.footnote).foregroundStyle(Color.mist).padding(.vertical, 8)
                Button("Move in") { game.moveIn(name: name, lastContact: day) }.buttonStyle(MainButton())
            }
            .foregroundStyle(Color.cream).tint(Color.coral)
            .padding(EdgeInsets(top: 22, leading: 20, bottom: 12, trailing: 20))
            .background {
                UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28).fill(Color.cloth).ignoresSafeArea(edges: .bottom)
            }
        }
        .environment(\.colorScheme, .dark)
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
        title(p.currentDays > 0 ? "\(plural(p.currentDays, "day")) without contact" : "A new day one")
        Text(s.itemsEaten > 0 ? "\(s.crabName) has eaten \(plural(s.itemsEaten, "thing")) for you."
             : "\(s.crabName) has eaten nothing for you yet.")
            .foregroundStyle(Color.umber).padding(.bottom, 20)
        let done = store.nextShell.map { Double(p.totalDays - cur.days) / Double($0.days - cur.days) } ?? 1
        GeometryReader { g in
            Capsule().fill(Color(hex: 0xDFCDAF))
            Capsule().fill(Color.coral).frame(width: g.size.width * done)
        }
        .frame(height: 10).padding(.bottom, 8).accessibilityHidden(true)
        HStack {
            Text(cur.title)
            Spacer()
            Text(store.nextShell.map { "\($0.title) at \($0.days)" } ?? "Last shell")
        }
        .font(.subheadline).foregroundStyle(Color.umber).padding(.bottom, 22)
        Button(action: openShells) { outlined { Text("See all shells").font(.headline).frame(maxWidth: .infinity) } }.buttonStyle(.plain)
        Button { withAnimation { kind = .contact } } label: { quiet("I had contact") }.buttonStyle(.plain)
    }

    @ViewBuilder private var contact: some View {
        let n = store.progress.currentDays
        title("It happens.")
        Text("What kind of contact was it?").foregroundStyle(Color.umber).padding(.bottom, 20)
        choice("We talked or texted", n > 0
               ? "Start a new day one. Your \(plural(n, "day")) still count\(n == 1 ? "s" : "") for shells." : "Today stays day one.") {
            store.state = Rules.recordContact(store.state, today: store.today)
            game.say("Still my favourite human. Same shell, new day.")
            dismiss()
        }
        choice("It was necessary", "Children, work, money or legal. Your days stay the same.") {
            game.say("That one doesn't count. You're doing fine.")
            dismiss()
        }
        Link(destination: helpURL) { quiet("Not safe with them? Get help") }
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
    @ViewBuilder let content: Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(title).font(.display(30)).accessibilityAddTraits(.isHeader)
                Spacer()
                CloseButton { dismiss() }
            }
            .padding(.leading, 20).padding(.trailing, 12).padding(.vertical, 8)
            ScrollView { content.padding(.horizontal, 20).padding(.top, 6).padding(.bottom, 32) }
                .scrollIndicators(.hidden)
        }
        .foregroundStyle(Color.cream)
        .background(Color.cloth.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
    }
}

struct ShellsPage: View {
    let store: Store
    let shop: Shop
    @State private var sharing = false
    @State private var unlocking = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let p = store.progress
        PageFrame(title: "Shells") {
            VStack(alignment: .leading, spacing: 0) {
                Color.clear.frame(height: 264)
                    .overlay(alignment: .top) {
                        HomePicture(shell: store.homeShell, k: 0.65).offset(y: -304)
                    }
                    .clipShape(.rect(cornerRadius: 18))
                    .accessibilityElement().accessibilityLabel("\(store.state.crabName) in the \(store.home.name)")
                Text(store.home.title).font(.display(24, .title2)).padding(.top, 16)
                Text("\(plural(p.totalDays, "day")) in total. You never lose a shell.").foregroundStyle(Color.mist).padding(.bottom, 10)
                ForEach(Array(Rules.shells.enumerated()), id: \.offset) { i, shell in
                    row(shell, i + 1, total: p.totalDays)
                }
                Button("Share my crab") { sharing = true }.buttonStyle(MainButton()).padding(.top, 20)
                if !store.unlocked && p.shell >= Store.freeShells {
                    Button("Unlock the last five shells") { unlocking = true }.buttonStyle(GhostButton()).padding(.top, 12)
                }
            }
        }
        .fullScreenCover(isPresented: $sharing) { SharePage(store: store) }
        // After paying, go home so the crab can move in.
        .fullScreenCover(isPresented: $unlocking, onDismiss: { if store.homeShell > store.state.seenShell { dismiss() } }) {
            UnlockPage(store: store, shop: shop)
        }
    }

    private func row(_ shell: Shell, _ number: Int, total: Int) -> some View {
        let here = number == store.homeShell, had = number <= store.homeShell, ready = shell.days <= total
        return HStack(spacing: 14) {
            Image("thumb\(number)").resizable().frame(width: 52, height: 52).clipShape(.rect(cornerRadius: 12))
                .opacity(had ? 1 : 0.55)
            VStack(alignment: .leading, spacing: 1) {
                Text(shell.title)
                Text(shell.days == 0 ? "The start" : plural(shell.days, "day")).font(.footnote).foregroundStyle(Color.mist)
            }
            Spacer()
            Text(here ? "Home now" : had ? "Lived in" : ready ? "Ready to unlock" : "in \(plural(shell.days - total, "day"))")
                .font(.subheadline.weight(here ? .semibold : .regular))
                .foregroundStyle(here ? Color(hex: 0xF3A48E) : Color.mist)
        }
        .foregroundStyle(had ? Color.cream : Color(hex: 0xA9B1CC))
        .frame(minHeight: 64)
        .overlay(alignment: .top) { Color(hex: 0x34437A).frame(height: 1) }
        .accessibilityElement(children: .combine)
    }
}

struct SettingsPage: View {
    let game: Game
    @State private var name = ""
    @State private var askDelete = false
    @State private var reminderBlocked = false
    @FocusState private var naming: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    private var store: Store { game.store }

    var body: some View {
        PageFrame(title: "Settings") {
            VStack(spacing: 16) {
                group {
                    HStack {
                        Text("Crab's name")
                        TextField("Crab's name", text: $name).multilineTextAlignment(.trailing)
                            .autocorrectionDisabled().submitLabel(.done).focused($naming).foregroundStyle(Color(hex: 0xF3DCC0))
                    }
                    .frame(minHeight: 56)
                    line
                    DatePicker("Last contact", selection: dayBinding({ store.state.lastContactDate }, {
                        store.state = Rules.correctDate(store.state, to: $0)
                    }), in: ...Date(), displayedComponents: .date).frame(minHeight: 56)
                }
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
                }
                group {
                    Button { Task { await game.shop.restore() } } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Restore purchase")
                            if store.unlocked || game.shop.note != .none {
                                Text(store.unlocked ? "All shells are open." : game.shop.note.text).font(.footnote).foregroundStyle(Color.mist)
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
                }
                Text("What you feed \(store.state.crabName) is never saved or sent anywhere.")
                    .font(.footnote).foregroundStyle(Color.mist).multilineTextAlignment(.center)
            }
        }
        .tint(Color.coral)
        .onAppear { name = store.state.crabName; game.shop.note = .none }
        .onChange(of: name) { if name.count > 14 { name = String(name.prefix(14)) } }
        .onChange(of: naming) { if !naming { saveName() } }
        .onDisappear { if store.saved != nil { saveName() } }
        .confirmationDialog("Delete everything?", isPresented: $askDelete, titleVisibility: .visible) {
            Button("Delete everything", role: .destructive) { dismiss(); game.eraseAll() }
            Button("Keep it", role: .cancel) {}
        } message: {
            Text("Your days, shells and \(store.state.crabName)'s name will be gone. This cannot be undone.")
        }
        .alert("Notifications are off", isPresented: $reminderBlocked) {
            Button("Open Settings") { if let u = URL(string: UIApplication.openSettingsURLString) { openURL(u) } }
            Button("Not now", role: .cancel) {}
        } message: { Text("Turn on notifications for New Shell to get the evening reminder.") }
    }

    private var line: some View { Color(hex: 0x3A4A80).frame(height: 1) }

    private func group(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(spacing: 0, content: content).padding(.horizontal, 16)
            .background(Color.panel, in: .rect(cornerRadius: 18))
    }

    private func saveName() {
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
