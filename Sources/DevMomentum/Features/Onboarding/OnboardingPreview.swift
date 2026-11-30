import SwiftUI
import DevMomentumCore

struct OnboardingPreview: View {
    @Environment(\.dmColors) private var colors
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var step: Int
    var draft: OnboardingDraft
    var compact: Bool
    @State private var shown = false

    var body: some View {
        ZStack {
            colors.sidebar
            RadialGradient(
                colors: [colors.accent.opacity(scheme == .dark ? 0.28 : 0.16), .clear],
                center: .topTrailing,
                startRadius: 20,
                endRadius: 460
            )
            RadialGradient(
                colors: [colors.accent.opacity(0.08), .clear],
                center: .bottomLeading,
                startRadius: 10,
                endRadius: 320
            )
            content
                .padding(compact ? 20 : 36)
        }
        .onAppear { reveal() }
        .onChange(of: step) { _, _ in reveal() }
    }

    private func reveal() {
        shown = false
        if reduceMotion {
            shown = true
        } else {
            withAnimation(.easeOut(duration: 0.4)) { shown = true }
        }
    }

    @ViewBuilder
    private var content: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("PREVIEW")
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(0.8)
                    .foregroundStyle(colors.accentText)
                Spacer()
                Text(caption)
                    .font(.system(size: 11))
                    .foregroundStyle(colors.muted)
                    .multilineTextAlignment(.trailing)
            }
            Group {
                switch step {
                case 0: welcomeBoard
                case 1: githubBoard
                case 2: goalBoard
                case 3: routineBoard
                default: readyBoard
                }
            }
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 16)
            Spacer(minLength: 0)
        }
    }

    private var caption: String {
        switch step {
        case 1: return "Illustrative calendar. Not your GitHub account."
        case 2: return "These shapes follow the targets on the left."
        case 3: return "Illustration. macOS has not delivered this."
        case 4: return "A summary of this setup, not live GitHub history."
        default: return "Sample cards. Not your repositories or history."
        }
    }

    private var welcomeBoard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                momentumCard
                VStack(spacing: 14) {
                    metricTile("Streak", "12", "Preview days")
                    metricTile("Learning", "3 of 8", "Preview topics")
                }
                .frame(width: compact ? 120 : 150)
            }
            heatmap(weeks: 16)
            projectCard
        }
    }

    private var githubBoard: some View {
        VStack(alignment: .leading, spacing: 14) {
            heatmap(weeks: 20)
            HStack(spacing: 10) {
                metricTile("Contributions", "128", "Preview")
                metricTile("Commits", "86", "Preview")
                metricTile("Active days", "18", "Preview")
                metricTile("Streak", "6", "Preview")
            }
        }
    }

    private var goalBoard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 18) {
                ring(value: "\(draft.daily)", caption: "Daily commits", fraction: min(Double(draft.daily) / 4, 1))
                ring(value: "\(draft.weeklyDays)", caption: "Active days", fraction: Double(draft.weeklyDays) / 7)
                ring(value: "\(draft.learning)", caption: "Learning", fraction: min(Double(draft.learning) / 7, 1))
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("Annual target")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(colors.textSecondary)
                Text("\(draft.annual)")
                    .font(.system(size: 36, weight: .semibold))
                    .monospacedDigit()
                DMFractionBar(fraction: min(Double(draft.annual) / 500, 1))
                Text("The bar shows the chosen target against a 500-commit scale. It is not progress.")
                    .font(.system(size: 12))
                    .foregroundStyle(colors.muted)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            weekDots
        }
    }

    private var routineBoard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("This week")
                .font(.system(size: 13, weight: .semibold))
            HStack(spacing: 8) {
                ForEach(1...7, id: \.self) { weekday in
                    VStack(spacing: 6) {
                        Text(["S", "M", "T", "W", "T", "F", "S"][weekday - 1])
                            .font(.system(size: 12, weight: .semibold))
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(dayColor(weekday))
                            .frame(height: 36)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(16)
            .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            VStack(alignment: .leading, spacing: 6) {
                Text("DEVMOMENTUM")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(colors.accentText)
                Text("Your engineering goals are waiting.")
                    .font(.system(size: 16, weight: .semibold))
                Text("You still have a learning session planned for today.")
                    .font(.system(size: 13))
                    .foregroundStyle(colors.textSecondary)
                Text("Illustration. This is not a notification macOS has delivered.")
                    .font(.system(size: 11))
                    .foregroundStyle(colors.muted)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(colors.elevated, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(colors.border, lineWidth: 1)
            )
        }
    }

    private var readyBoard: some View {
        VStack(spacing: 22) {
            BrandSymbol(height: compact ? 88 : 120)
                .scaleEffect(shown || reduceMotion ? 1 : 0.9)
                .shadow(color: colors.accent.opacity(0.35), radius: shown ? 24 : 0)
            ring(value: "1", caption: "Next step", fraction: shown || reduceMotion ? 0.72 : 0.05)
            Text("One contribution. One session. One step.")
                .font(.system(size: 14))
                .foregroundStyle(colors.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 24)
    }

    private var momentumCard: some View {
        HStack(spacing: 16) {
            ring(value: "68%", caption: "Today", fraction: shown || reduceMotion ? 0.68 : 0.08)
            VStack(alignment: .leading, spacing: 4) {
                Text("Today’s momentum")
                    .font(.system(size: 15, weight: .semibold))
                Text("A preview of the daily ring. The percentage is not your account.")
                    .font(.system(size: 12))
                    .foregroundStyle(colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(scheme == .dark ? 0.28 : 0.06), radius: 16, y: 8)
    }

    private var projectCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Active project")
                    .font(.system(size: 12))
                    .foregroundStyle(colors.textSecondary)
                Text("Atlas")
                    .font(.system(size: 16, weight: .semibold))
                Text("2 of 5 preview milestones")
                    .font(.system(size: 12))
                    .foregroundStyle(colors.muted)
            }
            Spacer()
            DMFractionBar(fraction: 0.4)
                .frame(width: 90)
        }
        .padding(14)
        .background(colors.elevated, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func metricTile(_ title: String, _ value: String, _ note: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(colors.textSecondary)
            Text(value)
                .font(.system(size: compact ? 20 : 26, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(note)
                .font(.system(size: 10))
                .foregroundStyle(colors.muted)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func ring(value: String, caption: String, fraction: Double) -> some View {
        VStack(spacing: 6) {
            ZStack {
                Circle().stroke(colors.chartTrack, lineWidth: 7)
                Circle()
                    .trim(from: 0, to: min(max(fraction, 0), 1))
                    .stroke(colors.accent, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.45), value: fraction)
                Text(value)
                    .font(.system(size: 13, weight: .semibold))
                    .monospacedDigit()
            }
            .frame(width: 72, height: 72)
            Text(caption)
                .font(.system(size: 11))
                .foregroundStyle(colors.muted)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(caption), preview \(value)")
    }

    private func heatmap(weeks: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Contribution preview")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(colors.textSecondary)
            let columns = Array(repeating: GridItem(.fixed(compact ? 8 : 10), spacing: 3), count: weeks)
            LazyVGrid(columns: columns, spacing: 3) {
                ForEach(0..<(weeks * 7), id: \.self) { index in
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(colors.accent.opacity(sample(index)))
                        .frame(height: compact ? 8 : 10)
                        .opacity(cellVisible(index) ? 1 : 0)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var weekDots: some View {
        HStack(spacing: 8) {
            ForEach(0..<7, id: \.self) { index in
                Circle()
                    .fill(index < draft.weeklyDays ? colors.accent : colors.chartTrack)
                    .frame(width: 14, height: 14)
            }
            Text("Active-day target")
                .font(.system(size: 12))
                .foregroundStyle(colors.muted)
        }
    }

    private func dayColor(_ weekday: Int) -> Color {
        if draft.rest.contains(weekday) { return colors.chartTrack }
        if draft.working.contains(weekday) { return colors.accent }
        return colors.border
    }

    private func sample(_ index: Int) -> Double {
        let wave = (index * 17 + (index / 7) * 3) % 11
        return [0.08, 0.08, 0.22, 0.4, 0.62, 0.85, 1, 0.15, 0.5, 0.28, 0.08][wave]
    }

    private func cellVisible(_ index: Int) -> Bool {
        if reduceMotion || shown == false && reduceMotion { return shown }
        return shown
    }
}
