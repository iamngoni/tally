import Foundation

enum UsageFormatters {
    static let tokenCount: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0
        return formatter
    }()

    static let compactNumber: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 1
        return formatter
    }()

    static let currency: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.maximumFractionDigits = 2
        formatter.minimumFractionDigits = 2
        return formatter
    }()

    static let shortDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter
    }()

    static let monthTitle: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        return formatter
    }()

    static let shortMonth: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM"
        return formatter
    }()

    static func tokens(_ value: Int) -> String {
        tokenCount.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    static func compactTokens(_ value: Int) -> String {
        if value >= 1_000_000 {
            return compact(Double(value) / 1_000_000) + "M"
        }

        if value >= 1_000 {
            return compact(Double(value) / 1_000) + "K"
        }

        return "\(value)"
    }

    static func cost(_ value: Decimal) -> String {
        currency.string(from: value as NSDecimalNumber) ?? "$0.00"
    }

    static func menuBarCost(_ value: Decimal) -> String {
        let normalized = NSDecimalNumber(decimal: value).doubleValue
        return String(format: "$%.2f", normalized)
    }

    static func metric(_ value: Double, metric: UsageMetric) -> String {
        switch metric {
        case .tokens:
            return compactTokens(Int(value.rounded()))
        case .cost:
            return currency.string(from: NSNumber(value: value)) ?? "$0.00"
        }
    }

    private static func compact(_ value: Double) -> String {
        compactNumber.string(from: NSNumber(value: value)) ?? String(format: "%.1f", value)
    }
}

enum UsageMenuBarLabelFormatter {
    static func label(snapshot: UsageSnapshot, now: Date = .now) -> String {
        let codex = UsageFormatters.menuBarCost(todayCost(for: .codex, snapshot: snapshot, now: now))
        let claude = UsageFormatters.menuBarCost(todayCost(for: .claude, snapshot: snapshot, now: now))
        return "Codex \(codex) | Claude \(claude)"
    }

    private static func todayCost(for agent: UsageAgent, snapshot: UsageSnapshot, now: Date) -> Decimal {
        let today = Calendar.current.startOfDay(for: now)
        return snapshot.days(for: agent)
            .first(where: { Calendar.current.isDate($0.day, inSameDayAs: today) })?
            .cost ?? 0
    }
}
