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
    func testTryingAWrongDateLosesNothing() {
        let wrong = Rules.correctDate(afterContact, to: "2026-12-12")
        check(Rules.correctDate(wrong, to: today), today, [0, 10, 3])
        check(Rules.correctDate(Rules.correctDate(afterContact, to: "2026-11-01"), to: "2026-12-18"), today, [4, 10, 3])
    }
    func testContactAfterACorrectedDateStartsFresh() {
        let s = Rules.recordContact(Rules.correctDate(afterContact, to: "2026-12-18"), today: today)
        check(s, today, [0, 10, 3])
        check(Rules.correctDate(s, to: "2026-12-20"), today, [2, 10, 3])
    }
    func testMoveDateForward() { check(Rules.correctDate(at("2026-12-10", 5), to: "2026-12-20"), today, [2, 7, 3]) }

    func testDates() {
        XCTAssertEqual(Rules.adding(1, to: "2026-12-31"), "2027-01-01")
        for id in ["Asia/Kolkata", "America/Los_Angeles", "Pacific/Auckland"] {
            let zone = TimeZone(identifier: id)!
            XCTAssertEqual(Rules.string(Rules.date(today, zone: zone), zone: zone), today)
        }
    }

    /// Days saved by an older version must survive an update.
    func testOlderSaveStillOpens() throws {
        let old = Data(#"{"crabName":"Bo","lastContactDate":"2026-12-12","bankedDays":4}"#.utf8)
        let s = try JSONDecoder().decode(CrabState.self, from: old)
        XCTAssertEqual(s.crabName, "Bo")
        XCTAssertEqual(s.colour, .coral)
        XCTAssertTrue(s.sound)
        check(s, today, [10, 14, 4])
        let newer = Data(#"{"lastContactDate":"2026-12-12","colour":"rainbow"}"#.utf8)
        XCTAssertEqual(try JSONDecoder().decode(CrabState.self, from: newer).colour, .coral)
    }

    func testPaidColourNeedsTheUnlock() {
        var s = at("2026-12-12")
        s.colour = .gold
        XCTAssertEqual(Status(s, unlocked: false, today: today).colour, .coral)
        XCTAssertEqual(Status(s, unlocked: true, today: today).colour, .gold)
        s.colour = .blue
        XCTAssertEqual(Status(s, unlocked: false, today: today).colour, .blue)
    }

    func testEveryColourHasEveryPicture() {
        let layers = ["body1", "body2", "body3", "body4", "head1", "head1b", "head3", "head4", "head4b",
                      "claws1", "claws3", "claw4", "cheekL", "cheekR", "front2", "whole"]
        for c in CrabColour.allCases {
            for name in layers + (1...9).map({ "thumb\($0)" }) {
                XCTAssertNotNil(UIImage(named: c.picture(name)), c.picture(name))
            }
        }
    }

    func testLanguages() throws {
        let want = ["en": ["1 day", "2 days"], "es": ["1 día", "2 días"], "fr": ["1 jour", "2 jours"],
                    "de": ["1 Tag", "2 Tage"], "pt-BR": ["1 dia", "2 dias"]]
        for (code, words) in want {
            let path = try XCTUnwrap(Bundle.main.path(forResource: code, ofType: "lproj"), code)
            let bundle = try XCTUnwrap(Bundle(path: path))
            let locale = Locale(identifier: code)
            XCTAssertEqual([1, 2].map { String(localized: "\($0) days", bundle: bundle, locale: locale) }, words)
            if code != "en" {
                XCTAssertNotEqual(bundle.localizedString(forKey: "Move in", value: nil, table: nil), "Move in", code)
            }
        }
    }

    func testBeachFillsPhonesAndIPads() {
        for (w, h) in [(375.0, 667.0), (393, 852), (440, 956), (744, 1133), (1032, 1376), (1376, 1032)] {
            let fit = Fit(CGSize(width: w, height: h))
            XCTAssertEqual(fit.wide, w > 700)
            for mode in [Mode.home, .pick, .write, .eat] {
                let c = Camera.of(mode), side = fit.wide ? 459.0 : 0
                XCTAssertLessThanOrEqual((c.x + fit.ox - side * c.k) * fit.s, 0.5, "left \(w) \(mode)")
                XCTAssertGreaterThanOrEqual((c.x + fit.ox + (576 + side) * c.k) * fit.s, w - 0.5, "right \(w) \(mode)")
            }
        }
    }

    func testNextLineIsBesideTheMoon() {
        for (w, h) in [(375.0, 667.0), (393, 852), (440, 956), (744, 1133), (1032, 1376), (1376, 1032)] {
            let fit = Fit(CGSize(width: w, height: h)), end = 56 + fit.lineGap + fit.lineWidth
            XCTAssertLessThanOrEqual(end, fit.moonLeft + 1, "\(w)")
            XCTAssertLessThan(fit.moonLeft - end, 40, "\(w)")
        }
    }

    func testSavedStateHasNoText() throws {
        let data = try JSONEncoder().encode(Rules.correctDate(at(today), to: "2026-12-20"))
        let keys = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any]).keys.sorted()
        XCTAssertEqual(keys, ["bankedDays", "colour", "crabName", "firstBank", "firstDate", "homeWidgets", "itemsEaten", "lastContactDate", "lockWidgets",
                              "reminder", "seen", "seenShell", "showDays", "sound", "widgetDays", "widgetMoves"])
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

    func testRatingIsAskedOnlyAtAGoodTime() {
        let ten = at("2026-12-12") // ten days without contact
        XCTAssertTrue(Rules.goodTimeToRate(Rules.progress(ten, today: "2026-12-22")))
        XCTAssertFalse(Rules.goodTimeToRate(Rules.progress(at("2026-12-20"), today: "2026-12-22")), "still in the first shell")
        let contact = Rules.recordContact(ten, today: "2026-12-22")
        XCTAssertFalse(Rules.goodTimeToRate(Rules.progress(contact, today: "2026-12-22")), "contact today")
        XCTAssertFalse(Rules.goodTimeToRate(Rules.progress(contact, today: "2026-12-24")), "contact two days ago")
        XCTAssertTrue(Rules.goodTimeToRate(Rules.progress(contact, today: "2026-12-25")))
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
