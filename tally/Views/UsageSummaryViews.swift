import SwiftUI

struct UsageTotalsView: View {
    let agent: UsageAgent
    let days: [DailyUsage]
    let today: DailyUsage?
    let period: UsagePeriod
    let metric: UsageMetric
    let palette: UsagePalette

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 5) {
                    Label("Today", systemImage: agent.systemImage)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(palette.primary)
                        .labelStyle(.titleAndIcon)

                    Text(primaryValue(for: todayUsage))
                        .font(.system(size: 28, weight: .semibold, design: .rounded))
                        .foregroundColor(UsagePalette.textPrimary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.62)

                    Text(secondaryValue(for: todayUsage))
                        .font(.system(size: 11))
                        .foregroundColor(UsagePalette.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 18)

                VStack(alignment: .trailing, spacing: 4) {
                    Text(period.title)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(UsagePalette.textSecondary)

                    Text(primaryValue(for: periodTotals))
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundColor(UsagePalette.textPrimary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)

                    Text("total")
                        .font(.system(size: 10))
                        .foregroundColor(UsagePalette.textTertiary)
                }
            }

            Divider()
                .overlay(UsagePalette.border)

            HStack(spacing: 0) {
                SummaryColumn(title: companionMetricTitle, value: companionMetricValue, alignment: .leading)
                Divider()
                    .overlay(UsagePalette.border)
                    .padding(.horizontal, 12)
                SummaryColumn(title: "Model", value: shortModelName(periodTotals.topModel ?? today?.topModel ?? agent.shortTitle), alignment: .center)
                Divider()
                    .overlay(UsagePalette.border)
                    .padding(.horizontal, 12)
                SummaryColumn(title: "Days", value: "\(days.count)", alignment: .trailing)
            }
        }
        .padding(12)
        .background(UsagePalette.cardBackground, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(UsagePalette.border, lineWidth: 1)
        }
    }

    private var todayUsage: DailyUsage {
        today ?? DailyUsage(day: .now, agent: agent, usage: TokenUsage(), cost: 0, topModel: nil)
    }

    private var periodTotals: DailyUsage {
        var usage = TokenUsage()
        var cost: Decimal = 0
        var modelTokens: [String: Int] = [:]

        for day in days {
            usage.add(day.usage)
            cost += day.cost

            if let topModel = day.topModel {
                modelTokens[topModel, default: 0] += day.usage.displayTokens
            }
        }

        return DailyUsage(
            day: .now,
            agent: agent,
            usage: usage,
            cost: cost,
            topModel: modelTokens.max { $0.value < $1.value }?.key
        )
    }

    private func shortModelName(_ model: String) -> String {
        model
            .replacingOccurrences(of: "claude-", with: "")
            .replacingOccurrences(of: "gpt-", with: "gpt ")
            .replacingOccurrences(of: "-20251101", with: "")
            .replacingOccurrences(of: "-20251001", with: "")
            .replacingOccurrences(of: "-20260401", with: "")
    }

    private func primaryValue(for day: DailyUsage) -> String {
        switch metric {
        case .tokens:
            return UsageFormatters.compactTokens(day.usage.displayTokens)
        case .cost:
            return UsageFormatters.cost(day.cost)
        }
    }

    private func secondaryValue(for day: DailyUsage) -> String {
        switch metric {
        case .tokens:
            return "\(UsageFormatters.cost(day.cost)) approx cost"
        case .cost:
            return "\(UsageFormatters.compactTokens(day.usage.displayTokens)) tokens"
        }
    }

    private var companionMetricTitle: String {
        switch metric {
        case .tokens:
            return "Cost"
        case .cost:
            return "Tokens"
        }
    }

    private var companionMetricValue: String {
        switch metric {
        case .tokens:
            return UsageFormatters.cost(periodTotals.cost)
        case .cost:
            return UsageFormatters.compactTokens(periodTotals.usage.displayTokens)
        }
    }
}

private enum SummaryColumnAlignment {
    case leading
    case center
    case trailing
}

private struct SummaryColumn: View {
    let title: String
    let value: String
    let alignment: SummaryColumnAlignment

    private var horizontalAlignment: HorizontalAlignment {
        switch alignment {
        case .leading:
            return .leading
        case .trailing:
            return .trailing
        case .center:
            return .center
        }
    }

    private var frameAlignment: Alignment {
        switch alignment {
        case .leading:
            return .leading
        case .trailing:
            return .trailing
        default:
            return .center
        }
    }

    private var textAlignment: TextAlignment {
        switch alignment {
        case .leading:
            return .leading
        case .trailing:
            return .trailing
        default:
            return .center
        }
    }

    var body: some View {
        VStack(alignment: horizontalAlignment, spacing: 4) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(UsagePalette.textSecondary)

            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundColor(UsagePalette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .multilineTextAlignment(textAlignment)
        .frame(maxWidth: .infinity, alignment: frameAlignment)
    }
}

struct EmptyUsageView: View {
    let isLoading: Bool
    let palette: UsagePalette

    var body: some View {
        VStack(spacing: 11) {
            ProgressView()
                .opacity(isLoading ? 1 : 0)
                .tint(palette.primary)

            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(UsagePalette.controlBackground)

                Image(systemName: "chart.bar.xaxis")
                    .font(.title2)
                    .foregroundColor(palette.primary)
            }
            .frame(width: 44, height: 44)

            Text(isLoading ? "Scanning usage" : "No usage yet")
                .font(.headline)
                .foregroundColor(UsagePalette.textPrimary)

            Text("Codex and Claude Code logs are read locally from your home folder.")
                .font(.system(size: 11))
                .foregroundColor(UsagePalette.textSecondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
