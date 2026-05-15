import XCTest
@testable import ClaudeUsageBar

final class ModelsTests: XCTestCase {
    func testDecodeBlocksFixture() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "blocks", withExtension: "json", subdirectory: "Fixtures"))
        let data = try Data(contentsOf: url)
        let resp = try CCUsageDecoder.makeJSONDecoder().decode(BlocksResponse.self, from: data)
        XCTAssertFalse(resp.blocks.isEmpty, "Fixture should contain blocks")
        // Smoke checks
        for b in resp.blocks where !b.isGap {
            XCTAssertGreaterThanOrEqual(b.costUSD, 0)
            XCTAssertLessThan(b.startTime, b.endTime)
        }
    }

    func testPlanLimitsDefaults() {
        let p = PlanLimits(tier: .max5)
        XCTAssertEqual(p.blockLimit, 100)
        XCTAssertEqual(p.weeklyLimit, 500)
        let overridden = PlanLimits(tier: .pro, blockOverrideUSD: 42, weeklyOverrideUSD: nil)
        XCTAssertEqual(overridden.blockLimit, 42)
        XCTAssertEqual(overridden.weeklyLimit, PlanTier.pro.weeklyCostLimitUSD)
    }

    func testResetScheduleDefaultsToMonday7PM() {
        let s = ResetSchedule()
        XCTAssertEqual(s.weekday, 2)
        XCTAssertEqual(s.hour, 19)
        let next = s.nextOccurrence(after: Date())
        XCTAssertGreaterThan(next, Date())
        let comps = Calendar(identifier: .gregorian).dateComponents([.weekday, .hour], from: next)
        XCTAssertEqual(comps.weekday, 2)
        XCTAssertEqual(comps.hour, 19)
    }

    func testResetSchedulePeriodStartIsBeforeNow() {
        let s = ResetSchedule(weekday: 2, hour: 19)
        let start = s.currentPeriodStart()
        XCTAssertLessThan(start, Date())
        XCTAssertGreaterThan(start, Date().addingTimeInterval(-7 * 86400 - 60))
    }
}
