import XCTest
@testable import NewShell

final class WidgetTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Kolkata")!
        return c
    }()

    private func time(_ hour: Int, _ minute: Int = 10) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: hour, minute: minute))!
    }

    private func steps(_ now: Date, poked: Date? = nil, moves: Bool = true) -> [WidgetPlan.Step] {
        WidgetPlan.steps(now: now, poked: poked, moves: moves, calendar: calendar)
    }

    func testTapMakesItWaveOnceASecond() {
        let now = time(15), all = steps(now, poked: now.addingTimeInterval(-1))
        XCTAssertEqual(all.prefix(5).map(\.beat), WidgetPlan.wave)
        XCTAssertEqual(all[4].date.timeIntervalSince(now), 4)
        XCTAssertNotEqual(steps(now, poked: now.addingTimeInterval(-60))[1].date.timeIntervalSince(now), 1, "an old tap does nothing")
    }

    func testTimesGoForwardAndIncludeEveryMidnight() {
        for now in [time(0, 0), time(6), time(15), time(23, 59)] {
            let dates = steps(now, poked: now).map(\.date)
            XCTAssertTrue(zip(dates, dates.dropFirst()).allSatisfy { $0 < $1 })
            XCTAssertLessThan(dates.count, 110)
            for i in 1...14 {
                let night = calendar.date(byAdding: .day, value: i, to: calendar.startOfDay(for: now))!
                // Just before midnight, the wave itself passes it.
                XCTAssertTrue(dates.contains { $0 >= night && $0.timeIntervalSince(night) < 20 })
            }
        }
    }

    func testSleepsAtNightAndNeverRestsWithShutEyes() {
        for step in steps(time(15)) {
            let hour = calendar.component(.hour, from: step.date)
            XCTAssertEqual(step.beat == .sleep, hour < 7 || hour >= 22)
            XCTAssertNotEqual(step.beat, .down)
        }
    }

    func testMovementOffKeepsItStill() {
        let now = time(23), all = steps(now, poked: now, moves: false)
        XCTAssertEqual(all.count, 15)
        XCTAssertTrue(all.allSatisfy { $0.beat == .still })
    }

    func testSwitches() {
        var crab = CrabState(lastContactDate: "2026-12-10")
        func look(_ lock: Bool) -> WidgetLook { WidgetLook(crab, unlocked: false, today: "2026-12-22", lockScreen: lock) }
        XCTAssertEqual(look(false).count, 12)
        XCTAssertEqual(look(false).toNext, 5.0 / 7, accuracy: 0.001)
        XCTAssertEqual(WidgetLook(CrabState(lastContactDate: "2026-12-01"), unlocked: false, today: "2026-12-22", lockScreen: false).toNext, 1, "a shell is waiting")
        crab.homeWidgets = false
        XCTAssertTrue(look(false).resting)
        XCTAssertFalse(look(true).resting)
        crab.widgetDays = false
        XCTAssertNil(look(true).count)
        XCTAssertEqual(look(true).words, "Pip is home")
    }

    func testOlderSaveKeepsWidgetsOnAndShowsTips() throws {
        let crab = try JSONDecoder().decode(CrabState.self, from: Data(#"{"lastContactDate":"2026-12-12"}"#.utf8))
        XCTAssertTrue(crab.homeWidgets && crab.lockWidgets && crab.widgetDays && crab.widgetMoves)
        XCTAssertEqual(crab.seen, [])
    }

    func testCardPicturesFillTheWidget() {
        for shape in [CardShape.small, .wide, .large] {
            for box in [CGSize(width: 158, height: 158), CGSize(width: 338, height: 158), CGSize(width: 305, height: 305)] {
                let p = shape.place(in: box)
                XCTAssertLessThanOrEqual(p.x, 0.001)
                XCTAssertLessThanOrEqual(p.y, 0.001)
                XCTAssertGreaterThanOrEqual(p.x + shape.size.width * p.k, box.width - 0.001)
                XCTAssertGreaterThanOrEqual(p.y + shape.size.height * p.k, box.height - 0.001)
            }
        }
    }
}
