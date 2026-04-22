import SwiftUI
import AppKit
import Combine

struct UsageMenuBarView: View {
    @ObservedObject var store: UsageStore

    @State private var selectedAgent: UsageAgent = .codex
    @State private var selectedPeriod: UsagePeriod = .week
    @State private var selectedMetric: UsageMetric = .tokens

    private let refreshTimer = Timer.publish(every: 300, on: .main, in: .common).autoconnect()
    private var palette: UsagePalette {
        UsagePalette.palette(for: selectedAgent)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 12)

            VStack(spacing: 12) {
                agentTabs

                UsageTotalsView(
                    agent: selectedAgent,
                    days: chartDays,
                    today: todayUsage,
                    period: selectedPeriod,
                    metric: selectedMetric,
                    palette: palette
                )

                graphPanel
            }
            .padding(.horizontal, 16)

            footer
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 12)
        }
        .frame(width: 620, height: 520, alignment: .top)
        .background(UsagePalette.background)
        .tint(palette.primary)
        .task {
            store.refreshIfStale()
        }
        .onReceive(refreshTimer) { _ in
            store.refreshIfStale()
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(palette.primary)

                Image(systemName: selectedAgent.systemImage)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 1) {
                Text("Tally")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(UsagePalette.textPrimary)

                Text(selectedAgent.shortTitle)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(UsagePalette.textSecondary)
                    .lineLimit(1)
            }

            Spacer()

            statusPill

            Button {
                store.refresh()
            } label: {
                Image(systemName: store.isLoading ? "arrow.triangle.2.circlepath" : "arrow.clockwise")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(palette.primary)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .disabled(store.isLoading)
            .help("Refresh usage")
        }
    }

    private var statusPill: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(store.isLoading ? UsagePalette.warmOrange : UsagePalette.connectedGreen)
                .frame(width: 6, height: 6)

            Text(store.isLoading ? "Scanning" : "Ready")
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(UsagePalette.textSecondary)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(UsagePalette.controlBackground, in: Capsule())
    }

    private var agentTabs: some View {
        HStack(spacing: 8) {
            Text("Agent")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(UsagePalette.textPrimary)
                .frame(width: 42, alignment: .leading)

            ForEach(UsageAgent.allCases) { agent in
                TallyPillButton(
                    title: agent.shortTitle,
                    isSelected: selectedAgent == agent,
                    palette: UsagePalette.palette(for: agent)
                ) {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        selectedAgent = agent
                    }
                }
            }

            Spacer()
        }
    }

    private var controlRow: some View {
        HStack(spacing: 8) {
            Text("Range")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(UsagePalette.textPrimary)
                .frame(width: 42, alignment: .leading)

            HStack(spacing: 0) {
                ForEach(UsagePeriod.allCases) { period in
                    TallySegmentButton(
                        title: period.title,
                        isSelected: selectedPeriod == period,
                        palette: palette
                    ) {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            selectedPeriod = period
                        }
                    }
                }
            }
            .background(UsagePalette.controlBackground, in: RoundedRectangle(cornerRadius: 6, style: .continuous))

            Spacer(minLength: 4)

            HStack(spacing: 0) {
                ForEach(UsageMetric.allCases) { metric in
                    TallySegmentButton(
                        title: metric.title,
                        isSelected: selectedMetric == metric,
                        palette: palette
                    ) {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            selectedMetric = metric
                        }
                    }
                }
            }
            .background(UsagePalette.controlBackground, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
    }

    private var graphPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            controlRow

            graph
                .frame(height: graphHeight)
        }
        .padding(12)
        .background(UsagePalette.cardBackground, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(UsagePalette.border, lineWidth: 1)
        }
    }

    private var graphHeight: CGFloat {
        switch selectedPeriod {
        case .week:
            132
        case .month:
            150
        case .year:
            172
        }
    }

    @ViewBuilder
    private var graph: some View {
        if selectedDays.isEmpty {
            EmptyUsageView(isLoading: store.isLoading, palette: palette)
        } else {
            switch selectedPeriod {
            case .week:
                WeeklyLineGraph(days: chartDays, metric: selectedMetric, palette: palette)
            case .month:
                ContributionGrid(days: chartDays, period: .month, metric: selectedMetric, palette: palette)
            case .year:
                ContributionGrid(days: chartDays, period: .year, metric: selectedMetric, palette: palette)
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 10) {
            statusText
                .font(.system(size: 11))
                .foregroundColor(UsagePalette.textSecondary)
                .lineLimit(1)

            Spacer()

            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
            .buttonStyle(.borderless)
            .foregroundColor(palette.primary)
        }
    }

    @ViewBuilder
    private var statusText: some View {
        if let firstError = store.snapshot.errors.first {
            Text("Skipped \(store.snapshot.skippedFileCount): \(firstError)")
        } else if store.snapshot.scannedFileCount > 0 {
            Text("Scanned \(store.snapshot.scannedFileCount) recent files")
        } else if store.isLoading {
            Text("Scanning local usage")
        } else {
            Text("No local usage files found")
        }
    }

    private var selectedDays: [DailyUsage] {
        store.days(for: selectedAgent)
    }

    private var chartDays: [DailyUsage] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let start: Date

        switch selectedPeriod {
        case .week:
            start = calendar.date(byAdding: .day, value: -6, to: today) ?? today
        case .month:
            start = calendar.date(from: calendar.dateComponents([.year, .month], from: today)) ?? today
        case .year:
            start = calendar.date(byAdding: .day, value: -364, to: today) ?? today
        }

        return selectedDays.filter { $0.day >= start && $0.day <= today }
    }

    private var todayUsage: DailyUsage? {
        let today = Calendar.current.startOfDay(for: .now)
        return selectedDays.first { Calendar.current.isDate($0.day, inSameDayAs: today) }
    }
}

struct UsagePalette {
    let primary: Color
    let secondary: Color
    let quiet: Color
    let heatLevels: [Color]

    static let background = Color(red: 0.11, green: 0.12, blue: 0.14)
    static let cardBackground = Color(red: 0.15, green: 0.16, blue: 0.18)
    static let controlBackground = Color(red: 0.19, green: 0.20, blue: 0.22)
    static let border = Color(white: 0.25)
    static let textPrimary = Color.white
    static let textSecondary = Color(white: 0.58)
    static let textTertiary = Color(white: 0.42)
    static let sliderTrack = Color(white: 0.25)
    static let warmOrange = Color(red: 1.0, green: 0.60, blue: 0.20)
    static let connectedGreen = Color(red: 0.20, green: 0.80, blue: 0.40)

    static func palette(for agent: UsageAgent) -> UsagePalette {
        switch agent {
        case .codex:
            return UsagePalette(
                primary: Color(red: 0.00, green: 0.78, blue: 0.73),
                secondary: Color(red: 0.00, green: 0.55, blue: 0.52),
                quiet: Color(red: 0.00, green: 0.78, blue: 0.73),
                heatLevels: [
                    Color(red: 0.00, green: 0.78, blue: 0.73).opacity(0.22),
                    Color(red: 0.00, green: 0.78, blue: 0.73).opacity(0.42),
                    Color(red: 0.00, green: 0.78, blue: 0.73).opacity(0.66),
                    Color(red: 0.00, green: 0.78, blue: 0.73).opacity(0.96)
                ]
            )
        case .claude:
            return UsagePalette(
                primary: Color(red: 1.00, green: 0.60, blue: 0.20),
                secondary: Color(red: 0.86, green: 0.36, blue: 0.22),
                quiet: Color(red: 1.00, green: 0.60, blue: 0.20),
                heatLevels: [
                    Color(red: 1.00, green: 0.60, blue: 0.20).opacity(0.22),
                    Color(red: 1.00, green: 0.60, blue: 0.20).opacity(0.42),
                    Color(red: 1.00, green: 0.60, blue: 0.20).opacity(0.66),
                    Color(red: 1.00, green: 0.60, blue: 0.20).opacity(0.96)
                ]
            )
        }
    }

    func heatColor(ratio: Double) -> Color {
        switch ratio {
        case 0..<0.25:
            return heatLevels[0]
        case 0.25..<0.50:
            return heatLevels[1]
        case 0.50..<0.75:
            return heatLevels[2]
        default:
            return heatLevels[3]
        }
    }
}

private struct TallyPillButton: View {
    let title: String
    let isSelected: Bool
    let palette: UsagePalette
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                .foregroundColor(isSelected ? .black : UsagePalette.textSecondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(isSelected ? palette.primary : UsagePalette.controlBackground)
                )
        }
        .buttonStyle(.plain)
    }
}

private struct TallySegmentButton: View {
    let title: String
    let isSelected: Bool
    let palette: UsagePalette
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                .foregroundColor(isSelected ? .black : UsagePalette.textSecondary)
                .frame(height: 24)
                .padding(.horizontal, 10)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(isSelected ? palette.primary : Color.clear)
                )
        }
        .buttonStyle(.plain)
    }
}
