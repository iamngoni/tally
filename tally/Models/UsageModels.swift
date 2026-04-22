import Foundation

enum UsageAgent: String, CaseIterable, Identifiable, Sendable {
    case codex
    case claude

    var id: String { rawValue }

    var title: String {
        switch self {
        case .codex: "Codex"
        case .claude: "Claude Code"
        }
    }

    var shortTitle: String {
        switch self {
        case .codex: "Codex"
        case .claude: "Claude"
        }
    }

    var systemImage: String {
        switch self {
        case .codex: "terminal"
        case .claude: "sparkles"
        }
    }
}

enum UsagePeriod: String, CaseIterable, Identifiable {
    case week
    case month
    case year

    var id: String { rawValue }

    var title: String {
        switch self {
        case .week: "Week"
        case .month: "Month"
        case .year: "Year"
        }
    }
}

enum UsageMetric: String, CaseIterable, Identifiable {
    case tokens
    case cost

    var id: String { rawValue }

    var title: String {
        switch self {
        case .tokens: "Tokens"
        case .cost: "Cost"
        }
    }
}

struct TokenUsage: Equatable, Sendable {
    var inputTokens: Int = 0
    var cachedInputTokens: Int = 0
    var cacheCreationInputTokens: Int = 0
    var cacheReadInputTokens: Int = 0
    var outputTokens: Int = 0
    var reasoningOutputTokens: Int = 0
    var totalTokens: Int = 0

    var displayTokens: Int {
        if totalTokens > 0 {
            return totalTokens
        }

        return inputTokens + cacheCreationInputTokens + cacheReadInputTokens + outputTokens
    }

    var isEmpty: Bool {
        displayTokens <= 0
    }

    mutating func add(_ other: TokenUsage) {
        inputTokens += other.inputTokens
        cachedInputTokens += other.cachedInputTokens
        cacheCreationInputTokens += other.cacheCreationInputTokens
        cacheReadInputTokens += other.cacheReadInputTokens
        outputTokens += other.outputTokens
        reasoningOutputTokens += other.reasoningOutputTokens
        totalTokens += other.displayTokens
    }

    func delta(from previous: TokenUsage?) -> TokenUsage {
        guard let previous else {
            return self
        }

        return TokenUsage(
            inputTokens: max(0, inputTokens - previous.inputTokens),
            cachedInputTokens: max(0, cachedInputTokens - previous.cachedInputTokens),
            cacheCreationInputTokens: max(0, cacheCreationInputTokens - previous.cacheCreationInputTokens),
            cacheReadInputTokens: max(0, cacheReadInputTokens - previous.cacheReadInputTokens),
            outputTokens: max(0, outputTokens - previous.outputTokens),
            reasoningOutputTokens: max(0, reasoningOutputTokens - previous.reasoningOutputTokens),
            totalTokens: max(0, displayTokens - previous.displayTokens)
        )
    }
}

struct UsageSample: Identifiable, Sendable {
    let id = UUID()
    let date: Date
    let agent: UsageAgent
    let model: String
    let usage: TokenUsage
    let cost: Decimal
}

struct DailyUsage: Identifiable, Sendable {
    let day: Date
    let agent: UsageAgent
    let usage: TokenUsage
    let cost: Decimal
    let topModel: String?

    var id: String {
        "\(agent.rawValue)-\(Int(day.timeIntervalSince1970))"
    }

    func value(for metric: UsageMetric) -> Double {
        switch metric {
        case .tokens:
            Double(usage.displayTokens)
        case .cost:
            NSDecimalNumber(decimal: cost).doubleValue
        }
    }
}

struct UsageSnapshot: Sendable {
    var generatedAt: Date = .now
    var dailyUsage: [UsageAgent: [DailyUsage]] = [:]
    var scannedFileCount: Int = 0
    var skippedFileCount: Int = 0
    var errors: [String] = []

    static let empty = UsageSnapshot()

    func days(for agent: UsageAgent) -> [DailyUsage] {
        dailyUsage[agent, default: []].sorted { $0.day < $1.day }
    }
}

struct UsageDayKey: Hashable {
    let agent: UsageAgent
    let day: Date
}
