import SwiftUI
import XCTest
@testable import NewShell

final class RulesTests: XCTestCase {
    private let today = "2026-12-22"

    private func at(_ last: String, _ bank: Int = 0) -> CrabState { CrabState(lastContactDate: last, bankedDays: bank) }

    private func check(_ s: CrabState, _ day: String, _ want: [Int], line: UInt = #line) {
        let p = Rules.progress(s, today: day)
        XCTAssertEqual([p.currentDays, p.totalDays, p.shell], want, line: line)
    }

    private var afterContact: CrabState { Rules.recordContact(at("2026-12-12"), today: today) }

    func testContactToday() { check(at(today), today, [0, 0, 1]) }
    func testThreeDaysAgo() { check(at("2026-12-19"), today, [3, 3, 2]) }
    func testTenDaysThenContact() { check(afterContact, today, [0, 10, 3]) }
    func testFourDaysLater() { check(afterContact, "2026-12-26", [4, 14, 4]) }
    func testContactTwiceInOneDay() { check(Rules.recordContact(afterContact, today: today), today, [0, 10, 3]) }
    func testNinetyDaysOverNewYear() { check(at(today), "2027-03-22", [90, 90, 9]) }
    func testFutureDateGivesNothing() { check(at("2026-12-30"), today, [0, 0, 1]) }
    func testClockChangeKeepsDays() { check(at("2027-03-13"), "2027-03-15", [2, 2, 1]) }
    func testLeapDay() { check(at("2028-02-28"), "2028-03-01", [2, 2, 1]) }
    func testUndoMistakenContact() { check(Rules.correctDate(afterContact, to: "2026-12-12"), today, [10, 10, 3]) }
    func testFixDatePartOfTheWay() { check(Rules.correctDate(afterContact, to: "2026-12-18"), today, [4, 10, 3]) }
    func testMoveDateForward() { check(Rules.correctDate(at("2026-12-10", 5), to: "2026-12-20"), today, [2, 7, 3]) }

    func testDates() {
        XCTAssertEqual(Rules.adding(1, to: "2026-12-31"), "2027-01-01")
        for id in ["Asia/Kolkata", "America/Los_Angeles", "Pacific/Auckland"] {
            let zone = TimeZone(identifier: id)!
            XCTAssertEqual(Rules.string(Rules.date(today, zone: zone), zone: zone), today)
        }
    }

    func testSavedStateHasNoText() throws {
        let data = try JSONEncoder().encode(at(today))
        let keys = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any]).keys.sorted()
        XCTAssertEqual(keys, ["bankedDays", "crabName", "itemsEaten", "lastContactDate", "reminder", "seenShell", "showDays", "sound"])
    }

    @MainActor func testNewShellMomentComesOnce() throws {
        let box = try XCTUnwrap(UserDefaults(suiteName: "arrive"))
        box.removePersistentDomain(forName: "arrive")
        let store = Store(defaults: box)
        store.unlocked = true
        store.today = today
        store.begin(name: "", lastContact: "2026-12-12")
        XCTAssertFalse(store.takeArrival(), "not on the first day")
        store.today = "2027-01-15" // passes three shells, only the newest is shown
        XCTAssertTrue(store.takeArrival())
        XCTAssertEqual(store.state.seenShell, 6)
        XCTAssertFalse(store.takeArrival())
    }

    func testEveryHomeHasPicturesAndRoom() {
        for i in 1...Rules.shells.count {
            XCTAssertNotNil(UIImage(named: "home\(i)"))
            XCTAssertNotNil(UIImage(named: "thumb\(i)"))
            XCTAssertGreaterThanOrEqual(wordsBottom(shell: i), 396)
        }
    }

    @MainActor func testSharePictureSize() throws {
        let r = ImageRenderer(content: ShareCard(shell: 8, days: 60))
        r.scale = 3
        let image = try XCTUnwrap(r.uiImage)
        XCTAssertEqual(image.size.width * image.scale, 1080)
        XCTAssertEqual(image.size.height * image.scale, 1920)
    }

    @MainActor func testSaveLoadErase() throws {
        let box = try XCTUnwrap(UserDefaults(suiteName: "tests"))
        box.removePersistentDomain(forName: "tests")
        let store = Store(defaults: box)
        XCTAssertNil(store.saved)
        store.begin(name: "  ", lastContact: "2026-12-12")
        store.state.itemsEaten = 4
        XCTAssertEqual(Store(defaults: box).saved?.itemsEaten, 4)
        XCTAssertEqual(Store(defaults: box).state.crabName, "Pip")
        store.erase()
        XCTAssertNil(Store(defaults: box).saved)
    }
}
