import SwiftUI
import DevMomentumCore

struct ChallengeChecklistEditor: View {
    @Environment(\.dmColors) private var colors
    @Binding var items: [ChallengeChecklistItem]
    @State private var newTitle = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Daily checklist")
                .font(.headline)
            Text("Add habits for this challenge. Archiving removes an item from new days but keeps past completions.")
                .font(.caption)
                .foregroundStyle(colors.muted)

            let active = ChallengeChecklistEditing.activeItems(items)
            if active.isEmpty {
                Text("No checklist items yet. Legacy engineering, learning, and rest toggles appear on the challenge until you add items.")
                    .font(.caption)
                    .foregroundStyle(colors.textSecondary)
            } else {
                ForEach(Array(active.enumerated()), id: \.element.id) { index, item in
                    checklistRow(item, index: index)
                }
            }

            let archived = items.filter(\.archived).sorted { $0.sortOrder < $1.sortOrder }
            if !archived.isEmpty {
                Text("Archived items")
                    .font(.subheadline.weight(.semibold))
                    .padding(.top, 4)
                ForEach(archived) { item in
                    HStack {
                        Text(item.title)
                            .font(.caption)
                            .foregroundStyle(colors.textSecondary)
                        Spacer()
                        Button("Restore") { restore(item.id) }
                            .font(.caption)
                    }
                }
            }

            HStack {
                TextField("New checklist item", text: $newTitle)
                    .textFieldStyle(.roundedBorder)
                DMSecondaryButton(title: "Add") { addItem() }
                    .disabled(newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    private func checklistRow(_ item: ChallengeChecklistItem, index: Int) -> some View {
        DMCard {
            VStack(alignment: .leading, spacing: 8) {
                TextField("Title", text: titleBinding(item.id))
                    .textFieldStyle(.roundedBorder)
                Picker("Recurrence", selection: cadenceBinding(item.id)) {
                    Text("Daily").tag(ChallengeChecklistCadence.daily)
                    Text("Weekly").tag(ChallengeChecklistCadence.weekly)
                }
                .pickerStyle(.segmented)
                HStack {
                    Button("Move up") { move(item.id, direction: -1) }
                        .disabled(index == 0)
                    Button("Move down") { move(item.id, direction: 1) }
                        .disabled(index == ChallengeChecklistEditing.activeItems(items).count - 1)
                    Spacer()
                    Button("Archive", role: .destructive) { archive(item.id) }
                }
                .font(.caption)
            }
        }
    }

    private func titleBinding(_ id: String) -> Binding<String> {
        Binding(
            get: { items.first { $0.id == id }?.title ?? "" },
            set: { newValue in
                guard let index = items.firstIndex(where: { $0.id == id }) else { return }
                items[index].title = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        )
    }

    private func cadenceBinding(_ id: String) -> Binding<ChallengeChecklistCadence> {
        Binding(
            get: { items.first { $0.id == id }?.cadence ?? .daily },
            set: { newValue in
                guard let index = items.firstIndex(where: { $0.id == id }) else { return }
                items[index].cadence = newValue
            }
        )
    }

    private func addItem() {
        let cleaned = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        let order = (items.map(\.sortOrder).max() ?? -1) + 1
        items.append(ChallengeChecklistItem(title: cleaned, sortOrder: order))
        newTitle = ""
    }

    private func move(_ id: String, direction: Int) {
        var active = ChallengeChecklistEditing.activeItems(items)
        guard let index = active.firstIndex(where: { $0.id == id }) else { return }
        let target = index + direction
        guard active.indices.contains(target) else { return }
        active.swapAt(index, target)
        var lookup = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })
        for (order, item) in active.enumerated() {
            var copy = lookup[item.id] ?? item
            copy.sortOrder = order
            lookup[item.id] = copy
        }
        items = items.map { lookup[$0.id] ?? $0 }
    }

    private func archive(_ id: String) {
        items = ChallengeChecklistEditing.archiveItem(id: id, in: items)
    }

    private func restore(_ id: String) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].archived = false
        let order = (items.filter { !$0.archived }.map(\.sortOrder).max() ?? -1) + 1
        items[index].sortOrder = order
    }
}