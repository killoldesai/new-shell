import StoreKitTest
import XCTest
@testable import NewShell

/// Buys with Apple's test shop. No real money.
@MainActor
final class ShopTests: XCTestCase {
    private func makeStore(_ name: String) throws -> Store {
        let box = try XCTUnwrap(UserDefaults(suiteName: name))
        box.removePersistentDomain(forName: name)
        let store = Store(defaults: box)
        store.today = "2026-12-22"
        store.begin(name: "", lastContact: "2026-11-20") // 32 days: the mossy cottage is earned
        return store
    }

    func testCrabWaitsInTheLastFreeShell() throws {
        let store = try makeStore("wait")
        XCTAssertEqual(store.progress.shell, 6)
        XCTAssertEqual(store.homeShell, 4)
        XCTAssertFalse(store.takeArrival())
        store.unlocked = true
        XCTAssertEqual(store.homeShell, 6)
        XCTAssertTrue(store.takeArrival())
        store.erase()
        XCTAssertTrue(store.unlocked, "deleting days never deletes a purchase")
    }

    func testBuy() async throws {
        let url = try XCTUnwrap(Bundle(for: ShopTests.self).url(forResource: "Shells", withExtension: "storekit"))
        let session = try SKTestSession(contentsOf: url)
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        let store = try makeStore("buy")
        let shop = Shop(store: store)
        await shop.refresh()
        XCTAssertFalse(store.unlocked)
        await shop.load()
        XCTAssertNotNil(shop.price)
        await shop.buy()
        XCTAssertTrue(store.unlocked)
        await shop.refresh()
        XCTAssertTrue(store.unlocked, "Apple still says it is owned")
        session.clearTransactions()
    }
}
