import SwiftUI
import DevMomentumCore

struct DayField: View {
    var title: String
    @Binding var day: DateKey

    var body: some View {
        DatePicker(title, selection: Binding(
            get: { day.date(in: .current) ?? Date() },
            set: { day = DateKey(date: $0, calendar: .current) }
        ), displayedComponents: .date)
    }
}

struct OptionalDayField: View {
    var title: String
    @Binding var day: DateKey?
    @State private var enabled: Bool

    init(title: String, day: Binding<DateKey?>) {
        self.title = title
        _day = day
        _enabled = State(initialValue: day.wrappedValue != nil)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle(title, isOn: Binding(
                get: { enabled },
                set: { on in
                    enabled = on
                    if on, day == nil { day = DateKey(date: Date(), calendar: .current) }
                    if !on { day = nil }
                }
            ))
            if enabled, let current = day {
                DayField(title: "Date", day: Binding(
                    get: { current },
                    set: { day = $0 }
                ))
            }
        }
    }
}

struct FlowSheet<Content: View, Footer: View>: View {
    @Environment(\.dmColors) private var colors
    var title: String
    @ViewBuilder var content: () -> Content
    @ViewBuilder var footer: () -> Footer

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.title2.weight(.semibold))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.top, 20)
                .padding(.bottom, 8)
            ScrollView {
                content()
                    .padding(.horizontal, 24)
                    .padding(.bottom, 16)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Divider()
            HStack(spacing: 10) {
                footer()
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(colors.secondaryBackground)
        }
        .frame(minWidth: 720, minHeight: 560)
        .dmScreen()
    }
}

struct LabeledField: View {
    @Environment(\.dmColors) private var colors
    var title: String
    @Binding var text: String
    var axis: Axis = .horizontal

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(colors.textSecondary)
            TextField(title, text: $text, axis: axis)
                .textFieldStyle(.roundedBorder)
                .lineLimit(axis == .vertical ? 2...5 : 1...1)
        }
    }
}
