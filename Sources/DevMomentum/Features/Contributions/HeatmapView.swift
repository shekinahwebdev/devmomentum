import SwiftUI
import DevMomentumCore

struct HeatmapView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dmColors) private var colors
    var compact = false
    @State private var year = Calendar.current.component(.year, from: Date())
    @State private var filter = HeatmapFilter.combined
    @State private var selected: DateKey?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !compact {
            HStack {
                Picker("Year", selection: $year) {
                    ForEach(yearChoices, id: \.self) { Text(String($0)).tag($0) }
                }
                .pickerStyle(.menu)
                .frame(width: 120)
                Picker("Filter", selection: $filter) {
                    Text("Combined").tag(HeatmapFilter.combined)
                    Text("Public sample").tag(HeatmapFilter.publicActivity)
                    Text("Private sample").tag(HeatmapFilter.privateActivity)
                }
                .pickerStyle(.segmented)
                if !yearIsCached {
                    DMSecondaryButton(title: "Load \(year)") { model.loadYear(year) }
                        .disabled(!model.tokenConnected || model.isSyncing)
                }
            }
            }
            if filter == .combined {
                if yearIsCached {
                    grid
                    if let selected, let cell = gridModel.cells.first(where: { $0.date == selected }) {
                        Text(detail(cell)).font(.subheadline).foregroundStyle(colors.textSecondary)
                    }
                } else {
                    DMEmptyState(title: "\(year) is not in the cache", message: "Load the year from GitHub when you want it. Missing years are not drawn as empty squares of zero.")
                }
            } else {
                Text(HeatmapBuilder.splitExplanation)
                    .font(.subheadline)
                    .foregroundStyle(colors.textSecondary)
                sampleList
            }
            if let missing = model.streaks.missingEarlierDay {
                Text("The current streak stops at \(missing.raw) because the previous day is not cached. That day is unknown, not zero. A refresh loads the previous calendar year.")
                    .font(.caption)
                    .foregroundStyle(colors.textSecondary)
            }
        }
    }

    private var yearChoices: [Int] {
        let cached = Set(model.days.compactMap(\.date.year))
        let current = Calendar.current.component(.year, from: Date())
        return Array(Set([current, current - 1, current - 2]).union(cached)).sorted(by: >)
    }

    private var yearIsCached: Bool {
        model.days.contains { $0.date.year == year }
    }

    private var gridModel: HeatmapGrid {
        let through = year == Calendar.current.component(.year, from: Date()) ? model.localToday : (DateKey(raw: String(format: "%04d-12-31", year)) ?? model.localToday)
        return HeatmapBuilder.grid(days: model.days, year: year, through: through, calendar: .current)
    }

    private var grid: some View {
        let modelGrid = gridModel
        let cellSize: CGFloat = compact ? 11 : 13
        let gap: CGFloat = compact ? 3 : 4
        return VStack(alignment: .leading, spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: gap) {
                ForEach(modelGrid.monthLabels) { label in
                    Text(label.title)
                        .font(.caption2)
                        .foregroundStyle(colors.muted)
                        .frame(width: CGFloat(labelSpan(label, in: modelGrid)) * (cellSize + gap), alignment: .leading)
                }
            }
            .padding(.leading, 28)
            HStack(alignment: .top, spacing: 6) {
                VStack(spacing: gap) {
                    ForEach(Array(modelGrid.weekdayLabels.enumerated()), id: \.offset) { _, label in
                        Text(label)
                            .font(.system(size: 9))
                            .foregroundStyle(colors.textSecondary)
                            .frame(width: 22, height: cellSize, alignment: .leading)
                    }
                }
                HStack(alignment: .top, spacing: gap) {
                    ForEach(0..<modelGrid.columnCount, id: \.self) { column in
                        VStack(spacing: gap) {
                            ForEach(0..<7, id: \.self) { row in
                                cellView(modelGrid.cells.first { $0.column == column && $0.row == row }, size: cellSize)
                            }
                        }
                    }
                }
            }
            }
            }
            HStack(spacing: 6) {
                Text("Less").font(.caption2).foregroundStyle(colors.textSecondary)
                ForEach([HeatmapIntensity.none, .level(1), .level(2), .level(3), .level(4)], id: \.self) { intensity in
                    RoundedRectangle(cornerRadius: 2).fill(color(intensity)).frame(width: cellSize, height: cellSize)
                }
                Text("More").font(.caption2).foregroundStyle(colors.textSecondary)
            }
        }
    }

    private func cellView(_ cell: HeatmapCell?, size: CGFloat) -> some View {
        let intensity = cell?.intensity ?? .future
        return RoundedRectangle(cornerRadius: 2)
            .fill(color(intensity))
            .overlay(
                RoundedRectangle(cornerRadius: 2)
                    .stroke(cell?.date == model.localToday ? colors.text : Color.clear, lineWidth: 1)
            )
            .frame(width: size, height: size)
            .help(cell.map(detail) ?? "")
            .onHover { hovering in
                if hovering, let cell { selected = cell.date }
            }
            .onTapGesture { selected = cell?.date }
    }

    private func color(_ intensity: HeatmapIntensity) -> Color {
        switch intensity {
        case .future: return colors.background
        case .missing: return colors.border.opacity(0.35)
        case .none: return colors.border.opacity(0.7)
        case .level(let step):
            switch step {
            case 1: return colors.accent.opacity(0.28)
            case 2: return colors.accent.opacity(0.5)
            case 3: return colors.accent.opacity(0.74)
            default: return colors.accentText
            }
        }
    }

    private func detail(_ cell: HeatmapCell) -> String {
        switch cell.intensity {
        case .future: return "\(cell.date.raw) is still ahead."
        case .missing: return "\(cell.date.raw) has no cached contribution count. It is not zero."
        case .none: return "\(cell.date.raw): 0 contributions in the GitHub calendar."
        case .level: return "\(cell.date.raw): \(cell.count ?? 0) contributions. This is the calendar total, not a commit count."
        }
    }

    private func labelSpan(_ label: HeatmapMonthLabel, in grid: HeatmapGrid) -> Int {
        let labels = grid.monthLabels
        guard let index = labels.firstIndex(where: { $0.id == label.id }) else { return 1 }
        let next = index + 1 < labels.count ? labels[index + 1].column : grid.columnCount
        return max(1, next - label.column)
    }

    private var sampleList: some View {
        let includePrivate = filter == .privateActivity
        let rows = HeatmapBuilder.repositorySample(model.activities).filter { $0.isPrivate == includePrivate }
        return VStack(alignment: .leading, spacing: 6) {
            if rows.isEmpty {
                Text(includePrivate ? "No private repositories in the latest sample. A hidden private calendar is not shown as zero." : "No public repositories in the latest sample.")
                    .font(.subheadline)
                    .foregroundStyle(colors.textSecondary)
            }
            ForEach(rows) { row in
                Text("\(model.preferences.maskPrivateDetails && row.isPrivate ? "Private repository" : row.name) · \(row.commitCount) counted commits in the sample")
                    .font(.subheadline)
            }
        }
    }
}

enum HeatmapFilter: String, CaseIterable {
    case combined
    case publicActivity
    case privateActivity
}
