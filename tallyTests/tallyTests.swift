import XCTest
@testable import tally

final class tallyTests: XCTestCase {
    func testMenuBarLabelShowsTodayCostForBothAgents() {
        let calendar = Calendar(identifier: .gregorian)
        let now = Date(timeIntervalSince1970: 1_713_916_800) // 2024-04-22 00:00:00 UTC
        let today = calendar.startOfDay(for: now)

        let snapshot = UsageSnapshot(
            generatedAt: now,
            dailyUsage: [
                .codex: [
                    DailyUsage(day: today, agent: .codex, usage: TokenUsage(totalTokens: 1000), cost: Decimal(string: "12.34")!, topModel: "gpt-5.4")
                ],
                .claude: [
                    DailyUsage(day: today, agent: .claude, usage: TokenUsage(totalTokens: 1000), cost: Decimal(string: "56.78")!, topModel: "claude-sonnet-4-6")
                ]
            ],
            scannedFileCount: 2,
            skippedFileCount: 0,
            errors: []
        )

        XCTAssertEqual(
            UsageMenuBarLabelFormatter.label(snapshot: snapshot, now: now),
            "Codex $12.34 | Claude $56.78"
        )
    }

    func testMenuBarLabelIgnoresPreviousDayUsage() {
        let calendar = Calendar(identifier: .gregorian)
        let now = Date(timeIntervalSince1970: 1_713_916_800)
        let today = calendar.startOfDay(for: now)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!

        let snapshot = UsageSnapshot(
            generatedAt: now,
            dailyUsage: [
                .codex: [
                    DailyUsage(day: yesterday, agent: .codex, usage: TokenUsage(totalTokens: 1000), cost: Decimal(string: "99.99")!, topModel: "gpt-5.4")
                ],
                .claude: [
                    DailyUsage(day: today, agent: .claude, usage: TokenUsage(totalTokens: 1000), cost: Decimal(string: "1.50")!, topModel: "claude-sonnet-4-6")
                ]
            ],
            scannedFileCount: 2,
            skippedFileCount: 0,
            errors: []
        )

        XCTAssertEqual(
            UsageMenuBarLabelFormatter.label(snapshot: snapshot, now: now),
            "Codex $0.00 | Claude $1.50"
        )
    }
}
