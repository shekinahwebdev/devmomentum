import SwiftUI
import AppKit

struct DMCard<Content: View>: View {
    @Environment(\.dmColors) private var colors
    private var content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct DMSectionHeader: View {
    @Environment(\.dmColors) private var colors
    var title: String
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.headline)
            if let subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct DMMetric: View {
    @Environment(\.dmColors) private var colors
    var title: String
    var value: String
    var caption: String

    var body: some View {
        DMCard {
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(colors.textSecondary)
                Text(value)
                    .font(.title2.weight(.semibold))
                    .monospacedDigit()
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct DMRing: View {
    @Environment(\.dmColors) private var colors
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var progress: Double?
    var label: String

    var body: some View {
        ZStack {
            Circle()
                .stroke(colors.chartTrack, lineWidth: 8)
            if let progress {
                Circle()
                    .trim(from: 0, to: min(max(progress, 0), 1))
                    .stroke(colors.accent, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(reduceMotion ? nil : .smooth(duration: 0.25), value: progress)
            }
            Text(label)
                .font(.caption.weight(.semibold))
                .monospacedDigit()
        }
        .frame(width: 84, height: 84)
        .accessibilityLabel(label)
    }
}

struct DMBanner: View {
    @Environment(\.dmColors) private var colors
    enum Tone { case info, warning, critical }
    var tone: Tone
    var text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .foregroundStyle(color)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(colors.text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(color.opacity(0.45), lineWidth: 1)
        )
    }

    private var color: Color {
        switch tone {
        case .info: return colors.accentText
        case .warning: return colors.warning
        case .critical: return colors.critical
        }
    }

    private var symbol: String {
        switch tone {
        case .info: return "info.circle"
        case .warning: return "exclamationmark.triangle"
        case .critical: return "xmark.octagon"
        }
    }
}

struct DMFractionBar: View {
    @Environment(\.dmColors) private var colors
    var fraction: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(colors.chartTrack)
                Capsule()
                    .fill(colors.accent)
                    .frame(width: geo.size.width * min(max(fraction, 0), 1))
            }
        }
        .frame(height: 8)
        .accessibilityLabel("Progress")
        .accessibilityValue("\(Int((min(max(fraction, 0), 1) * 100).rounded())) percent")
    }
}

struct DMEmptyState: View {
    @Environment(\.dmColors) private var colors
    var title: String
    var message: String
    var showsMark = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if showsMark {
                BrandSymbol(height: 40)
            }
            Text(title)
                .font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct DMPrimaryButton: View {
    @Environment(\.dmColors) private var colors
    var title: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.body.weight(.semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .foregroundStyle(colors.onAccent)
                .background(colors.accent, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct DMSecondaryButton: View {
    @Environment(\.dmColors) private var colors
    var title: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.body.weight(.medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .foregroundStyle(colors.text)
                .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(colors.border, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

struct PhasePill: View {
    @Environment(\.dmColors) private var colors
    var text: String

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(colors.textSecondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(colors.chartTrack, in: Capsule())
    }
}

enum BrandAssets {
    static let symbol: NSImage? = image(named: "DevMomentumSymbol")
    static let logo: NSImage? = image(named: "DevMomentumLogo")
    static let menuBar: NSImage? = {
        guard let image = image(named: "MenuBarTemplate") else { return nil }
        image.isTemplate = true
        image.size = NSSize(width: 18, height: 18)
        return image
    }()

    private static func image(named name: String) -> NSImage? {
        let url = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "Branding")
            ?? Bundle.main.url(forResource: name, withExtension: "png")
        guard let url else { return nil }
        return NSImage(contentsOf: url)
    }
}

struct BrandSymbol: View {
    var height: CGFloat = 28

    var body: some View {
        Group {
            if let image = BrandAssets.symbol {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            }
        }
        .frame(width: height, height: height)
        .accessibilityLabel("DevMomentum")
    }
}

struct MenuBarMark: View {
    var body: some View {
        Group {
            if let image = BrandAssets.menuBar {
                Image(nsImage: image)
                    .renderingMode(.template)
            } else {
                Image(systemName: "square.grid.2x2")
            }
        }
        .frame(width: 18, height: 18)
        .accessibilityHidden(true)
    }
}

struct WeekdayPicker: View {
    @Environment(\.dmColors) private var colors
    var title: String
    var selected: Set<Int>
    var onToggle: (Int) -> Void

    private var symbols: [String] {
        var calendar = Calendar.current
        calendar.locale = Locale.current
        return calendar.shortWeekdaySymbols
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.medium))
            HStack(spacing: 6) {
                ForEach(1...7, id: \.self) { weekday in
                    let isOn = selected.contains(weekday)
                    Button {
                        onToggle(weekday)
                    } label: {
                        Text(symbols.indices.contains(weekday - 1) ? symbols[weekday - 1] : "\(weekday)")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .foregroundStyle(isOn ? colors.onAccent : colors.text)
                            .background(isOn ? colors.accent : colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .stroke(colors.border, lineWidth: isOn ? 0 : 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
        }
    }
}

func formatDuration(_ interval: TimeInterval) -> String {
    let total = max(0, Int(interval))
    return String(format: "%d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
}

struct DMPageHeader: View {
    @Environment(\.dmColors) private var colors
    var title: String
    var message: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 32, weight: .semibold))
            Text(message)
                .font(.subheadline)
                .foregroundStyle(colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

struct DMStat: View {
    @Environment(\.dmColors) private var colors
    var title: String
    var value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.system(size: 22, weight: .semibold, design: .rounded))
                .monospacedDigit()
            Text(title)
                .font(.caption)
                .foregroundStyle(colors.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
