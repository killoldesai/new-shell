import Observation
import StoreKit
import SwiftUI

/// One payment opens shells 5 to 9. Apple handles the money; the app never sees card details.
@MainActor @Observable
final class Shop {
    static let productID = "app.newshell.crab.shells"

    enum Note: Equatable {
        case none, unreachable, waiting, failed, nothingToRestore

        var text: String {
            switch self {
            case .none: ""
            case .unreachable: tr("The App Store can't be reached right now. Please try again.")
            case .waiting: tr("Waiting for approval. The shells open as soon as it's approved.")
            case .failed: tr("The purchase didn't finish. Please try again.")
            case .nothingToRestore: tr("No earlier purchase found on this Apple account.")
            }
        }
    }

    private(set) var product: Product?
    private(set) var busy = false
    var note = Note.none
    /// Only for test pictures.
    @ObservationIgnored var demoPrice: String?
    @ObservationIgnored private let store: Store
    @ObservationIgnored private var updates: Task<Void, Never>?

    init(store: Store) { self.store = store }

    /// Always the App Store's own price, in the buyer's money.
    var price: String? { product?.displayPrice ?? demoPrice }

    /// Watches for purchases approved later, bought on another iPhone, or refunded.
    func start() {
        guard updates == nil, demoPrice == nil else { return }
        updates = Task { [weak self] in
            await self?.refresh()
            for await result in Transaction.updates {
                if case .verified(let transaction) = result { await transaction.finish() }
                await self?.refresh()
            }
        }
    }

    func load() async {
        guard product == nil, demoPrice == nil else { return }
        note = .none
        product = try? await Product.products(for: [Self.productID]).first
        if product == nil { note = .unreachable }
    }

    func buy() async {
        guard !busy else { return }
        guard let product else { return await load() } // the price must be seen before paying
        busy = true
        note = .none
        defer { busy = false }
        do {
            switch try await product.purchase() {
            case .success(.verified(let transaction)):
                await transaction.finish()
                store.unlocked = true
            case .success(.unverified): note = .failed
            case .pending: note = .waiting
            case .userCancelled: break
            @unknown default: note = .failed
            }
        } catch { note = .failed }
    }

    func restore() async {
        guard !busy else { return }
        busy = true
        note = .none
        defer { busy = false }
        do { try await AppStore.sync() } catch StoreKitError.userCancelled { return } catch {
            note = .unreachable
            return
        }
        await refresh()
        if !store.unlocked { note = .nothingToRestore }
    }

    /// Asks Apple what this account owns. A refund closes the paid shells again; the days stay.
    func refresh() async {
        var owned = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result, transaction.productID == Self.productID, transaction.revocationDate == nil {
                owned = true
            }
        }
        if store.unlocked != owned { store.unlocked = owned }
    }
}

/// The only place a price appears.
struct UnlockPage: View {
    let store: Store
    let shop: Shop
    var pushed = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var size

    private var loading: Bool { shop.price == nil && shop.note == .none }

    var body: some View {
        PageFrame(title: tr("More shells"), pushed: pushed) {
            VStack(alignment: .leading, spacing: 0) {
                HomeWindow(shell: 9, colour: store.colour, top: 551, lines: 300, label: tr("\(store.state.crabName) in the \(Rules.shells[8].name)"))
                Text("Five more homes for \(store.state.crabName)").font(.display(24, .title2)).padding(.top, 16)
                Text("Plus four more crab colours. Your days keep counting either way.").foregroundStyle(Color.mist).padding(.bottom, 10)
                ForEach(Store.freeShells..<Rules.shells.count, id: \.self) { i in row(i) }
                Button { Task { await shop.buy() } } label: {
                    if shop.busy || loading { ProgressView().tint(Color.ink) } else { Text(shop.price.map { tr("Unlock for \($0)") } ?? tr("Try again")) }
                }
                .buttonStyle(MainButton()).disabled(shop.busy || loading).padding(.top, 20)
                Group {
                    if shop.note != .none { Text(shop.note.text).foregroundStyle(Color.cream).padding(.top, 12) }
                    Text("Pay once. No subscription. Feeding, Hold on and your day count are always free.")
                        .foregroundStyle(Color.mist).padding(.top, 12)
                }
                .font(.footnote).multilineTextAlignment(.center).frame(maxWidth: .infinity)
                Button { Task { await shop.restore() } } label: {
                    Text("Restore purchase").font(.callout.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 44).contentShape(.rect)
                }
                .buttonStyle(.plain).disabled(shop.busy).padding(.top, 4)
            }
        }
        .task { shop.note = .none; await shop.load() }
        .onChange(of: store.unlocked) { if store.unlocked { dismiss() } }
    }

    private func row(_ i: Int) -> some View {
        let shell = Rules.shells[i]
        return HStack(spacing: 14) {
            Image(decorative: store.colour.picture("thumb\(i + 1)")).resizable().frame(width: 44, height: 44).clipShape(Circle())
            sideBySide(size).callAsFunction {
                Text(shell.title)
                if !size.isAccessibilitySize { Spacer() }
                Text(shell.days <= store.progress.totalDays ? tr("Ready now") : tr("at \(shell.days) days")).font(.subheadline).foregroundStyle(Color.mist)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, size.isAccessibilitySize ? 10 : 0)
        .frame(minHeight: 54)
        .overlay(alignment: .top) { Color.line.frame(height: 1) }
        .accessibilityElement(children: .combine)
    }
}
