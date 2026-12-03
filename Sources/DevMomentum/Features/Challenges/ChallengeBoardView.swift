import SwiftUI
import DevMomentumCore

struct ChallengeBoardView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dmColors) private var colors
    @State private var showCreate = false
    @State private var showTemplates = false

    private var buckets: ChallengeBuckets {
        ChallengeLifecycle.buckets(model.challenges, today: model.localToday)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header
                if model.challenges.isEmpty {
                    emptyState
                } else {
                    section("Drafts", plans: buckets.drafts)
                    section("Active", plans: buckets.active)
                    section("Upcoming", plans: buckets.upcoming)
                    section("Completed", plans: buckets.completed)
                    section("Ended", plans: buckets.ended)
                    section("Archived", plans: buckets.archived)
                }
            }
            .padding(24)
            .frame(maxWidth: 980, alignment: .leading)
        }
        .background(colors.background)
        .sheet(isPresented: $showCreate) {
            ChallengeCreateSheet()
        }
        .sheet(isPresented: $showTemplates) {
            ChallengeTemplateSheet()
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            DMPageHeader(
                title: "Focus Challenge",
                message: "Time-bounded goals that combine GitHub, study sessions, projects, and your own checkpoints."
            )
            Spacer()
            VStack(alignment: .trailing, spacing: 8) {
                DMPrimaryButton(title: "Create a challenge") { showCreate = true }
                DMSecondaryButton(title: "Browse templates") { showTemplates = true }
            }
        }
    }

    private var emptyState: some View {
        DMCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("No challenges yet")
                    .font(.title3.weight(.semibold))
                Text("Create a custom challenge or start from an optional template. Nothing is activated until you choose Start challenge.")
                    .font(.subheadline)
                    .foregroundStyle(colors.textSecondary)
                HStack {
                    DMPrimaryButton(title: "Create a challenge") { showCreate = true }
                    DMSecondaryButton(title: "Browse templates") { showTemplates = true }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func section(_ title: String, plans: [ChallengePlan]) -> some View {
        Group {
            if !plans.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text(title).font(.title3.weight(.semibold))
                    ForEach(plans) { plan in
                        ChallengeDetailView(planID: plan.id)
                    }
                }
            }
        }
    }
}