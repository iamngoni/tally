import Foundation
import Combine

final class UsageStore: ObservableObject {
    @Published private(set) var snapshot: UsageSnapshot = .empty
    @Published private(set) var isLoading = false

    private var lastRefreshStartedAt: Date?

    init(autoload: Bool = false) {
        if autoload {
            DispatchQueue.main.async {
                self.refresh()
            }
        }
    }

    func refresh() {
        guard !isLoading else {
            return
        }

        isLoading = true
        lastRefreshStartedAt = .now

        DispatchQueue.global(qos: .userInitiated).async {
            let snapshot = UsageLogScanner().loadSnapshot()

            DispatchQueue.main.async {
                self.snapshot = snapshot
                self.isLoading = false
            }
        }
    }

    func refreshIfStale() {
        guard let lastRefreshStartedAt else {
            refresh()
            return
        }

        if Date().timeIntervalSince(lastRefreshStartedAt) > 300 {
            refresh()
        }
    }

    func days(for agent: UsageAgent) -> [DailyUsage] {
        snapshot.days(for: agent)
    }

    static var preview: UsageStore {
        let store = UsageStore(autoload: false)
        store.snapshot = UsageSnapshot(
            generatedAt: .now,
            dailyUsage: [
                .codex: previewDays(agent: .codex, multiplier: 1.0),
                .claude: previewDays(agent: .claude, multiplier: 0.7)
            ],
            scannedFileCount: 128,
            skippedFileCount: 0,
            errors: []
        )
        return store
    }

    private static func previewDays(agent: UsageAgent, multiplier: Double) -> [DailyUsage] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)

        return (0..<120).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else {
                return nil
            }

            let wave = sin(Double(offset) / 4.0) + 1.6
            let tokens = Int((Double((offset % 9) + 1) * 18_000 * wave * multiplier).rounded())
            let usage = TokenUsage(inputTokens: tokens - 1_800, outputTokens: 1_800, totalTokens: tokens)

            return DailyUsage(
                day: day,
                agent: agent,
                usage: usage,
                cost: Decimal(tokens) * Decimal(0.000004),
                topModel: agent == .codex ? "gpt-5.4" : "claude-sonnet-4-6"
            )
        }
    }
}
