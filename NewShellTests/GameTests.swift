import UIKit
import XCTest
@testable import NewShell

@MainActor
final class GameTests: XCTestCase {
    private func makeGame() throws -> Game {
        let box = try XCTUnwrap(UserDefaults(suiteName: "game"))
        box.removePersistentDomain(forName: "game")
        let store = Store(defaults: box)
        store.begin(name: "", lastContact: store.today)
        return Game(store: store)
    }

    func testPhoneStaysAwakeOnlyDuringHoldOn() throws {
        let game = try makeGame()
        game.startHold()
        XCTAssertEqual(game.mode, .hold)
        XCTAssertTrue(UIApplication.shared.isIdleTimerDisabled)
        game.endHold()
        XCTAssertFalse(UIApplication.shared.isIdleTimerDisabled)
        XCTAssertEqual(game.line, "I'm here if it comes back.")
    }

    func testLeavingTheAppDeletesTypedWords() throws {
        let game = try makeGame()
        game.openPicker()
        game.choose(Food.all[0])
        XCTAssertEqual(game.mode, .write)
        game.text = "i miss you"
        game.leftApp()
        XCTAssertEqual(game.text, "")
        XCTAssertEqual(game.mode, .home)
    }

    func testMealDeletesTypedWordsAndCountsOnce() async throws {
        let game = try makeGame()
        game.openPicker()
        game.choose(Food.all[0])
        game.text = "   "
        game.feedText()
        XCTAssertEqual(game.mode, .write, "spaces are not a text")
        game.text = "i miss you"
        game.feedText()
        game.feedText()
        XCTAssertEqual(game.store.state.itemsEaten, 1)
        try await Task.sleep(for: .seconds(T.end + 1.5))
        XCTAssertEqual(game.text, "")
        XCTAssertEqual(game.mode, .home)
        XCTAssertEqual(game.line, "Delivered to nobody.")
    }

    func testReduceMotionCutsTheCamera() throws {
        let game = try makeGame()
        game.calm = true
        game.openPicker()
        XCTAssertEqual(game.camera(0), .of(.pick))
        for t in stride(from: 0.0, to: T.hold, by: 0.05) {
            XCTAssertEqual(hiding(t, calm: true).wiggle, 0)
        }
        XCTAssertEqual(hiding(0, calm: true).depth, 1)
        XCTAssertEqual(hiding(T.hold, calm: true).depth, 0, accuracy: 0.001)
    }

    func testWidgetOpensHoldOnFromTheNote() throws {
        let game = try makeGame()
        game.openPicker()
        game.choose(Food.all[0])
        game.text = "i miss you"
        game.holdNow()
        XCTAssertEqual(game.mode, .hold)
        XCTAssertEqual(game.text, "")
        game.endHold()
    }

    func testWidgetStartsHoldOnAgainAfterItEnded() throws {
        let game = try makeGame()
        game.startHold()
        game.freeze = T.hold - 1
        let running = game.started
        game.holdNow()
        XCTAssertEqual(game.started, running, "a running Hold on goes on")
        game.freeze = T.hold + 1
        game.holdNow()
        XCTAssertGreaterThan(game.started, running)
        game.freeze = nil
        game.endHold()
        game.openPicker()
        game.choose(Food.all[1])
        XCTAssertEqual(game.mode, .eat)
        game.holdNow()
        XCTAssertEqual(game.mode, .hold, "an urge comes before a meal")
        game.endHold()
    }

    func testTipsWaitAfterAHardMoment() throws {
        let game = try makeGame()
        XCTAssertFalse(game.tender)
        game.startHold()
        game.endHold()
        XCTAssertTrue(game.tender)
        game.leftApp()
        XCTAssertFalse(game.tender)
    }

    func testFirstScreens() throws {
        let game = try makeGame()
        game.eraseAll()
        XCTAssertEqual(game.step, 0)
        func pose(_ step: Int, calm: Bool = false) -> Pose { Pose.at(.welcome, t: 2, clock: 2, happy: false, calm: calm, step: step) }
        XCTAssertEqual(pose(0).kind, .biting)
        XCTAssertEqual(pose(0, calm: true).kind, .hugging, "nothing loops with Reduce Motion")
        XCTAssertEqual(pose(1).kind, .proud)
        XCTAssertEqual(pose(2).kind, .hidden)
        XCTAssertEqual(pose(3).kind, .worried)
        game.step = 1
        XCTAssertEqual([0, 1.7, 3.3, 4.9, 6.5].map { game.shell(at: $0) }, [3, 5, 7, 9, 3])
        game.moveIn(name: "", lastContact: game.store.today)
        XCTAssertEqual(game.shell(at: 5), 1)
        XCTAssertEqual(game.store.state.seen, [], "every walkthrough is still to come")
    }

    func testWalkthroughs() {
        XCTAssertEqual(Set(Tour.all.map(\.id)).count, Tour.all.count)
        for tour in Tour.all { XCTAssertEqual(Set(tour.tips.map(\.spot)).count, tour.tips.count) }
    }

    func testDeleteEverythingGoesBackToWelcome() throws {
        let game = try makeGame()
        game.eraseAll()
        XCTAssertNil(game.store.saved)
        XCTAssertEqual(game.mode, .welcome)
    }
}
