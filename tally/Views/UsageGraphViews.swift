import SwiftUI

struct WeeklyLineGraph: View {
    let days: [DailyUsage]
    let metric: UsageMetric
    let palette: UsagePalette

    @State private var hoveredIndex: Int?

    private let calendar = Calendar.current

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Daily \(metric.title.lowercased())")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(UsagePalette.textSecondary)

                Spacer()

                Text(UsageFormatters.metric(maxValue, metric: metric))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(UsagePalette.textSecondary)
            }

            GeometryReader { proxy in
                let size = proxy.size

                ZStack(alignment: .bottomLeading) {
                    graphGrid
                    areaPath(size: size)
                        .fill(
                            LinearGradient(
                                colors: [
                                    palette.primary.opacity(0.22),
                                    palette.secondary.opacity(0.05),
                                    .clear
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                    linePath(size: size)
                        .stroke(
                            LinearGradient(
                                colors: [palette.secondary, palette.primary],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            style: StrokeStyle(lineWidth: 2.7, lineCap: .round, lineJoin: .round)
                        )

                    ForEach(Array(points(in: size).enumerated()), id: \.offset) { index, point in
                        let isLast = index == weekValues.count - 1

                        if weekValues[index] > 0 {
                            Circle()
                                .fill(UsagePalette.cardBackground)
                                .stroke(isLast ? palette.secondary : palette.primary, lineWidth: 2)
                                .frame(width: isLast ? 8 : 6, height: isLast ? 8 : 6)
                                .position(point)
                        }
                    }

                    if let hoveredIndex {
                        hoverOverlay(index: hoveredIndex, size: size)
                    }
                }
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let location):
                        hoveredIndex = nearestIndex(to: location, in: size)
                    case .ended:
                        hoveredIndex = nil
                    }
                }
            }

            HStack {
                ForEach(weekDays, id: \.self) { day in
                    Text(weekdayLabel(day))
                        .font(.caption2)
                        .foregroundColor(UsagePalette.textTertiary)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private var graphGrid: some View {
        VStack {
            ForEach(0..<4, id: \.self) { _ in
                Rectangle()
                    .fill(UsagePalette.sliderTrack.opacity(0.65))
                    .frame(height: 1)
                Spacer()
            }
        }
    }

    private func linePath(size: CGSize) -> Path {
        var path = Path()
        let points = points(in: size)

        guard let first = points.first else {
            return path
        }

        path.move(to: first)

        var previous = first
        for point in points.dropFirst() {
            let midX = (previous.x + point.x) / 2
            path.addCurve(
                to: point,
                control1: CGPoint(x: midX, y: previous.y),
                control2: CGPoint(x: midX, y: point.y)
            )
            previous = point
        }

        return path
    }

    private func areaPath(size: CGSize) -> Path {
        var path = linePath(size: size)
        guard let first = points(in: size).first, let last = points(in: size).last else {
            return path
        }

        path.addLine(to: CGPoint(x: last.x, y: size.height))
        path.addLine(to: CGPoint(x: first.x, y: size.height))
        path.closeSubpath()
        return path
    }

    private func points(in size: CGSize) -> [CGPoint] {
        let values = weekValues
        let maximum = max(maxValue, 1)
        let horizontalInset: CGFloat = 8
        let verticalInset: CGFloat = 8
        let drawableWidth = max(size.width - horizontalInset * 2, 1)
        let drawableHeight = max(size.height - verticalInset * 2, 1)
        let step = values.count > 1 ? drawableWidth / CGFloat(values.count - 1) : 0

        return values.enumerated().map { index, value in
            let x = horizontalInset + CGFloat(index) * step
            let ratio = value / maximum
            let y = verticalInset + (1 - CGFloat(ratio)) * drawableHeight
            return CGPoint(x: x, y: y)
        }
    }

    @ViewBuilder
    private func hoverOverlay(index: Int, size: CGSize) -> some View {
        let values = weekValues
        let days = weekDays

        if values.indices.contains(index), days.indices.contains(index) {
            let point = points(in: size)[index]
            let tooltipX = min(max(point.x, 54), size.width - 54)
            let tooltipY = max(point.y - 34, 18)

            Path { path in
                path.move(to: CGPoint(x: point.x, y: 0))
                path.addLine(to: CGPoint(x: point.x, y: size.height))
            }
            .stroke(palette.primary.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))

            Circle()
                .fill(palette.primary)
                .frame(width: 10, height: 10)
                .overlay {
                    Circle()
                        .stroke(UsagePalette.background, lineWidth: 2)
                }
                .position(point)

            GraphHoverTooltip(
                title: UsageFormatters.shortDate.string(from: days[index]),
                value: UsageFormatters.metric(values[index], metric: metric),
                palette: palette
            )
            .position(x: tooltipX, y: tooltipY)
        }
    }

    private func nearestIndex(to location: CGPoint, in size: CGSize) -> Int? {
        let points = points(in: size)
        guard !points.isEmpty else {
            return nil
        }

        return points.indices.min { lhs, rhs in
            abs(points[lhs].x - location.x) < abs(points[rhs].x - location.x)
        }
    }

    private var weekDays: [Date] {
        let today = calendar.startOfDay(for: .now)
        return (0..<7).compactMap {
            calendar.date(byAdding: .day, value: $0 - 6, to: today)
        }
    }

    private var maxValue: Double {
        weekValues.max() ?? 0
    }

    private var weekValues: [Double] {
        weekDays.map { value(for: $0) }
    }

    private func value(for day: Date) -> Double {
        days.first { calendar.isDate($0.day, inSameDayAs: day) }?.value(for: metric) ?? 0
    }

    private func weekdayLabel(_ day: Date) -> String {
        let weekday = calendar.component(.weekday, from: day)
        return calendar.shortWeekdaySymbols[weekday - 1]
    }
}

struct ContributionGrid: View {
    let days: [DailyUsage]
    let period: UsagePeriod
    let metric: UsageMetric
    let palette: UsagePalette

    @State private var hoveredItem: ContributionHover?

    private let calendar = Calendar.current

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(UsagePalette.textSecondary)

                Spacer()

                if let hoveredItem {
                    Text(hoveredItem.text)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(UsagePalette.textSecondary)
                        .lineLimit(1)
                        .transition(.opacity)
                } else if period != .year {
                    Legend(metric: metric, maxValue: maxValue, palette: palette)
                }
            }
            .animation(.easeInOut(duration: 0.12), value: hoveredItem)

            GeometryReader { proxy in
                if period == .year {
                    yearlyCalendarGrid(size: proxy.size)
                } else {
                    monthlyGrid(size: proxy.size)
                }
            }
        }
    }

    private func monthlyGrid(size: CGSize) -> some View {
        let days = monthDays()
        let rows = 2
        let columns = Int(ceil(Double(days.count) / Double(rows)))
        let gap: CGFloat = 5
        let tileWidth = tileWidth(container: size, columns: columns, gap: gap)
        let tileHeight = min(max(12, (size.height - CGFloat(rows - 1) * gap) / CGFloat(rows)), 22)

        return VStack(spacing: gap) {
            ForEach(0..<rows, id: \.self) { row in
                HStack(spacing: gap) {
                    ForEach(0..<columns, id: \.self) { column in
                        let index = row * columns + column

                        if days.indices.contains(index) {
                            dayTile(day: days[index], width: tileWidth, height: tileHeight)
                        } else {
                            Color.clear
                                .frame(width: tileWidth, height: tileHeight)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }

    private func yearlyCalendarGrid(size: CGSize) -> some View {
        let columns = yearColumns()
        let rows = 7
        let gap: CGFloat = 2
        let labelWidth: CGFloat = 24
        let labelGap: CGFloat = 6
        let availableGridWidth = max(size.width - labelWidth - labelGap, 1)
        let tileSize = min(
            tileWidth(container: CGSize(width: availableGridWidth, height: size.height), columns: columns.count, gap: gap),
            max(5, (size.height - CGFloat(rows - 1) * gap) / CGFloat(rows)),
            9
        )
        let gridWidth = CGFloat(columns.count) * tileSize + CGFloat(max(0, columns.count - 1)) * gap
        let gridHeight = CGFloat(rows) * tileSize + CGFloat(rows - 1) * gap

        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: labelGap) {
                Color.clear
                    .frame(width: labelWidth, height: 13)

                monthLabels(columns: columns, tileSize: tileSize, gap: gap)
                    .frame(width: gridWidth, height: 13, alignment: .topLeading)
            }

            HStack(alignment: .top, spacing: labelGap) {
                weekdayLabels(tileSize: tileSize, gap: gap)
                    .frame(width: labelWidth, height: gridHeight, alignment: .topTrailing)

                VStack(spacing: gap) {
                    ForEach(0..<rows, id: \.self) { row in
                        HStack(spacing: gap) {
                            ForEach(0..<columns.count, id: \.self) { column in
                                let day = columns[column][row]

                                if let day {
                                    dayTile(day: day, width: tileSize, height: tileSize)
                                } else {
                                    Color.clear
                                        .frame(width: tileSize, height: tileSize)
                                }
                            }
                        }
                    }
                }
                .frame(width: gridWidth, height: gridHeight, alignment: .topLeading)
            }

            HStack(spacing: 5) {
                Color.clear
                    .frame(width: labelWidth)

                Spacer()

                Text("Less")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(UsagePalette.textTertiary)

                ForEach(0..<4, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(palette.heatLevels[index])
                        .frame(width: 8, height: 8)
                }

                Text("More")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(UsagePalette.textTertiary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func monthLabels(columns: [[Date?]], tileSize: CGFloat, gap: CGFloat) -> some View {
        let labels = yearMonthLabels(columns: columns)

        return ZStack(alignment: .topLeading) {
            ForEach(labels) { label in
                Text(label.title)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(UsagePalette.textSecondary)
                    .fixedSize(horizontal: true, vertical: false)
                    .offset(x: CGFloat(label.column) * (tileSize + gap), y: 0)
            }
        }
    }

    private func weekdayLabels(tileSize: CGFloat, gap: CGFloat) -> some View {
        VStack(alignment: .trailing, spacing: gap) {
            ForEach(0..<7, id: \.self) { row in
                Text(weekdayLabel(for: row))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(UsagePalette.textSecondary)
                    .frame(height: tileSize, alignment: .center)
            }
        }
    }

    private func dayTile(day: Date, width: CGFloat, height: CGFloat) -> some View {
        let id = dayID(day)
        let value = value(for: day)
        let isHovered = hoveredItem?.id == id

        return RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(color(value: value, isFuture: day > calendar.startOfDay(for: .now)))
            .frame(width: width, height: height)
            .overlay {
                if isHovered {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .stroke(palette.primary, lineWidth: 1.75)
                }
            }
            .scaleEffect(isHovered ? 1.08 : 1)
            .animation(.easeInOut(duration: 0.08), value: hoveredItem)
            .onHover { isHovering in
                if isHovering {
                    hoveredItem = ContributionHover(id: id, text: helpText(for: day))
                } else if hoveredItem?.id == id {
                    hoveredItem = nil
                }
            }
            .help(helpText(for: day))
    }

    private var title: String {
        switch period {
        case .week:
            "Week"
        case .month:
            UsageFormatters.monthTitle.string(from: .now)
        case .year:
            "Last 365 days"
        }
    }

    private func monthDays() -> [Date] {
        let today = calendar.startOfDay(for: .now)
        let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: today)) ?? today
        guard let range = calendar.range(of: .day, in: .month, for: today) else {
            return []
        }

        return range.compactMap { day in
            calendar.date(byAdding: .day, value: day - 1, to: monthStart)
        }
    }

    private func yearColumns() -> [[Date?]] {
        let today = calendar.startOfDay(for: .now)
        let firstDay = calendar.date(byAdding: .day, value: -364, to: today) ?? today
        let firstWeekStart = startOfContributionWeek(for: firstDay)
        let currentWeekStart = startOfContributionWeek(for: today)
        let weekCount = max(calendar.dateComponents([.weekOfYear], from: firstWeekStart, to: currentWeekStart).weekOfYear ?? 0, 0) + 1

        return (0..<weekCount).map { weekOffset in
            let weekStart = calendar.date(byAdding: .weekOfYear, value: weekOffset, to: firstWeekStart) ?? firstWeekStart

            return (0..<7).map { dayOffset -> Date? in
                guard let day = calendar.date(byAdding: .day, value: dayOffset, to: weekStart) else {
                    return nil
                }

                guard day >= firstDay && day <= today else {
                    return nil
                }

                return day
            }
        }
    }

    private func startOfContributionWeek(for day: Date) -> Date {
        let weekday = calendar.component(.weekday, from: day)
        let daysFromMonday = (weekday + 5) % 7
        return calendar.date(byAdding: .day, value: -daysFromMonday, to: day) ?? day
    }

    private func yearMonthLabels(columns: [[Date?]]) -> [ContributionMonthLabel] {
        var labels: [ContributionMonthLabel] = []
        var previousMonth: Int?

        for (columnIndex, column) in columns.enumerated() {
            let visibleDays = column.compactMap { $0 }
            guard let firstVisibleDay = visibleDays.first else {
                continue
            }

            let labelDay = visibleDays.first {
                calendar.component(.day, from: $0) == 1
            } ?? firstVisibleDay
            let month = calendar.component(.month, from: labelDay)

            guard month != previousMonth else {
                continue
            }

            labels.append(
                ContributionMonthLabel(
                    column: columnIndex,
                    title: UsageFormatters.shortMonth.string(from: labelDay)
                )
            )
            previousMonth = month
        }

        return labels
    }

    private func weekdayLabel(for row: Int) -> String {
        switch row {
        case 0:
            "Mon"
        case 2:
            "Wed"
        case 4:
            "Fri"
        default:
            ""
        }
    }

    private func tileWidth(container: CGSize, columns: Int, gap: CGFloat) -> CGFloat {
        guard columns > 0 else {
            return 0
        }
        let availableWidth = container.width - CGFloat(max(0, columns - 1)) * gap
        return max(5, availableWidth / CGFloat(columns))
    }

    private var maxValue: Double {
        return days.map { $0.value(for: metric) }.max() ?? 0
    }

    private func value(for day: Date) -> Double {
        days.first { calendar.isDate($0.day, inSameDayAs: day) }?.value(for: metric) ?? 0
    }

    private func color(value: Double, isFuture: Bool) -> Color {
        if isFuture {
            return Color(nsColor: .separatorColor).opacity(0.18)
        }

        guard value > 0, maxValue > 0 else {
            return UsagePalette.sliderTrack.opacity(0.70)
        }

        let ratio = min(max(value / maxValue, 0), 1)
        return palette.heatColor(ratio: ratio)
    }

    private func helpText(for day: Date) -> String {
        let value = value(for: day)
        return "\(UsageFormatters.shortDate.string(from: day)): \(UsageFormatters.metric(value, metric: metric))"
    }

    private func dayID(_ day: Date) -> String {
        "day-\(Int(day.timeIntervalSinceReferenceDate))"
    }
}

private struct ContributionHover: Equatable {
    let id: String
    let text: String
}

private struct ContributionMonthLabel: Identifiable {
    var id: Int { column }
    let column: Int
    let title: String
}

private struct GraphHoverTooltip: View {
    let title: String
    let value: String
    let palette: UsagePalette

    var body: some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(UsagePalette.textSecondary)

            Text(value)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(UsagePalette.textPrimary)
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(UsagePalette.controlBackground, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .stroke(palette.primary.opacity(0.45), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.22), radius: 8, y: 4)
    }
}

private struct Legend: View {
    let metric: UsageMetric
    let maxValue: Double
    let palette: UsagePalette

    var body: some View {
        HStack(spacing: 4) {
            Text("Low")
                .font(.system(size: 10))
                .foregroundColor(UsagePalette.textTertiary)

            ForEach(0..<4, id: \.self) { index in
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(palette.heatLevels[index])
                    .frame(width: 8, height: 8)
            }

            Text(UsageFormatters.metric(maxValue, metric: metric))
                .font(.system(size: 10))
                .foregroundColor(UsagePalette.textTertiary)
                .frame(minWidth: 34, alignment: .leading)
        }
    }
}
