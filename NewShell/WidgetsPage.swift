import SwiftUI

/// Try the widgets, and switch them on or off. An app cannot add or remove a widget itself, so the steps are here too.
struct WidgetsPage: View {
    let store: Store
    var pushed = false
    @State private var kind = Kind.small
    @State private var beat = Beat.still
    @State private var waving: Task<Void, Never>?

    enum Kind: String, CaseIterable, Identifiable {
        case small, wide, large, lock
        var id: String { rawValue }
        var name: String {
            switch self {
            case .small: tr("Small")
            case .wide: tr("Wide")
            case .large: tr("Large")
            case .lock: tr("Lock")
            }
        }
    }

    private var look: WidgetLook {
        WidgetLook(store.state, unlocked: store.unlocked, today: store.today, beat: beat, lockScreen: kind == .lock)
    }

    var body: some View {
        PageFrame(title: tr("Widgets"), tour: .widgets, store: store, pushed: pushed) {
            VStack(spacing: 16) {
                stage.spot(.stage)
                VStack(spacing: 0) {
                    toggle(tr("Home screen widgets"), \.homeWidgets)
                    line
                    toggle(tr("Lock screen widgets"), \.lockWidgets)
                    line
                    toggle(tr("Show my days"), \.widgetDays).disabled(!store.state.homeWidgets && !store.state.lockWidgets)
                    line
                    toggle(tr("Let the crab move"), \.widgetMoves).disabled(!store.state.homeWidgets)
                }
                .modifier(Panel()).spot(.switches)
                VStack(alignment: .leading, spacing: 14) {
                    how(1, tr("Hold your finger on an empty spot of the home screen."))
                    how(2, tr("Tap Edit, then Add Widget."))
                    how(3, tr("Search for New Shell and pick a size."))
                }
                .padding(.vertical, 16).frame(maxWidth: .infinity, alignment: .leading)
                .modifier(Panel()).spot(.how)
                Text("A widget that is switched off shows only the moon. To take it away, hold your finger on it and tap Remove Widget.")
                    .font(.footnote).foregroundStyle(Color.mist).multilineTextAlignment(.center)
            }
        }
        .onDisappear { waving?.cancel() }
    }

    private var stage: some View {
        VStack(spacing: 14) {
            preview
            Picker("Widgets", selection: $kind) { ForEach(Kind.allCases) { Text($0.name).tag($0) } }
                .pickerStyle(.segmented).labelsHidden().frame(maxWidth: 300)
        }
        .padding(.vertical, 18).padding(.horizontal, 6).frame(maxWidth: .infinity)
        .background(Color.panel, in: .rect(cornerRadius: 24))
    }

    @ViewBuilder private var preview: some View {
        switch kind {
        case .small: card(.small, 158, 158)
        case .wide: card(.wide, 338, 158)
        case .large: card(.large, 338, 354)
        case .lock:
            VStack(spacing: 10) {
                Text(verbatim: "9:41").font(.system(size: 58, weight: .semibold)).accessibilityHidden(true)
                HStack(spacing: 16) {
                    // Without the days it is a crab too, and two crabs side by side look like a mistake.
                    if look.resting || look.count != nil {
                        LockCircle(look: look).frame(width: 72, height: 72).background(Circle().fill(.white.opacity(0.14)))
                    }
                    LockLines(look: look).frame(width: 190)
                }
            }
            .dynamicTypeSize(.large)
            .tint(.white).foregroundStyle(.white).frame(minHeight: 90)
        }
    }

    private func card(_ shape: CardShape, _ w: CGFloat, _ h: CGFloat) -> some View {
        ZStack {
            CardBackground(look: look, shape: shape)
            CardContent(look: look, shape: shape) { crab in
                Button(action: wave) { crab }.buttonStyle(.plain)
            } hold: { $0.accessibilityHidden(true) }
        }
        .aspectRatio(w / h, contentMode: .fit)
        .frame(maxWidth: w)
        .clipShape(.rect(cornerRadius: 24))
        .shadow(color: Color(hex: 0x0C0622).opacity(0.45), radius: 12, y: 8)
        .dynamicTypeSize(.large)
    }

    /// The same wave as on the home screen.
    private func wave() {
        guard store.state.widgetMoves else { return }
        waving?.cancel()
        waving = Task {
            for next in WidgetPlan.wave {
                beat = next
                try? await Task.sleep(for: .seconds(0.6))
                if Task.isCancelled { return }
            }
        }
    }

    private var line: some View { Color.line.frame(height: 1) }

    private func toggle(_ name: String, _ key: WritableKeyPath<CrabState, Bool>) -> some View {
        Toggle(isOn: Binding(get: { store.state[keyPath: key] }, set: { store.state[keyPath: key] = $0 })) { Text(name) }
            .frame(minHeight: 56)
    }

    private func how(_ number: Int, _ words: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(verbatim: "\(number)").font(.footnote.weight(.bold)).foregroundStyle(Color.ink)
                .frame(width: 26, height: 26).background(Circle().fill(Color.glow))
            Text(words).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A group of rows.
struct Panel: ViewModifier {
    func body(content: Content) -> some View {
        content.padding(.horizontal, 16).background(Color.panel, in: .rect(cornerRadius: 20))
    }
}
