import SwiftUI
import DevMomentumCore

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Group {
            if let failure = model.launchFailure {
                DMEmptyState(title: "DevMomentum couldn't start", message: failure)
                    .padding(32)
            } else if model.preferences.onboardingCompleted {
                MainShell()
            } else {
                OnboardingView()
            }
        }
        .dmScreen()
        .preferredColorScheme(colorSchemeOverride)
        .frame(
            minWidth: model.preferences.onboardingCompleted ? 960 : 900,
            minHeight: model.preferences.onboardingCompleted ? 640 : 600
        )
        .onAppear {
            StartupTrace.mark("view-appear")
            LaunchMetrics.recordFirstFrame()
            model.onLaunch()
        }
    }

    private var colorSchemeOverride: ColorScheme? {
        switch model.extras.appearance {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }
}

struct MainShell: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dmColors) private var colors
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var collapsed = false

    var body: some View {
        @Bindable var model = model
        NavigationSplitView {
            SidebarView(selection: $model.section, collapsed: collapsed)
                .navigationSplitViewColumnWidth(min: collapsed ? 64 : 220, ideal: collapsed ? 64 : 232, max: collapsed ? 64 : 240)
        } detail: {
            detail
                .background(colors.background)
                .navigationTitle("")
                .toolbar(removing: .sidebarToggle)
                .toolbar {
                    ToolbarItem(placement: .navigation) {
                        Button(action: toggleSidebar) {
                            Image(systemName: "sidebar.left")
                        }
                        .accessibilityLabel(collapsed ? "Expand Sidebar" : "Collapse Sidebar")
                        .help(collapsed ? "Expand sidebar" : "Collapse sidebar")
                        .keyboardShortcut("s", modifiers: [.command, .control])
                    }
                }
        }
        .background(colors.background)
        .navigationSplitViewStyle(.balanced)
        .toolbar(removing: .sidebarToggle)
    }

    private func toggleSidebar() {
        if reduceMotion {
            collapsed.toggle()
        } else {
            withAnimation(.easeInOut(duration: 0.18)) {
                collapsed.toggle()
            }
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch model.section {
        case .overview:
            OverviewView()
        case .contributions:
            ContributionsView()
        case .settings:
            SettingsView()
        case .projects:
            ProjectsView()
        case .learning:
            LearningView()
        case .goals:
            GoalsView()
        case .analytics:
            AnalyticsView()
        case .activity:
            ActivityHistoryView()
        case .challenge:
            ChallengeBoardView()
        }
    }
}

struct SidebarView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dmColors) private var colors
    @Binding var selection: AppSection
    var collapsed: Bool
    @State private var hovered: AppSection?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            brand
                .padding(.horizontal, collapsed ? 0 : 14)
                .padding(.top, 12)
                .padding(.bottom, 10)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    navGroup("Workspace", [.overview, .contributions, .projects, .learning, .goals])
                    navGroup("Insights", [.analytics, .activity, .challenge])
                    navGroup("Preferences", [.settings])
                }
                .padding(.horizontal, collapsed ? 6 : 8)
                .padding(.bottom, 8)
            }
            Divider()
                .overlay(colors.border)
            account
                .padding(.horizontal, collapsed ? 0 : 12)
                .padding(.vertical, 10)
        }
        .background(colors.sidebar)
        .toolbar(removing: .sidebarToggle)
    }

    private var brand: some View {
        HStack(alignment: .center, spacing: 8) {
            if collapsed { Spacer(minLength: 0) }
            BrandSymbol(height: collapsed ? 28 : 26)
            if !collapsed {
                VStack(alignment: .leading, spacing: 1) {
                    Text("DevMomentum")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(colors.text)
                        .lineLimit(1)
                    Text("Build consistently.\nGrow intentionally.")
                        .font(.system(size: 10))
                        .foregroundStyle(colors.muted)
                        .lineSpacing(1)
                        .fixedSize(horizontal: true, vertical: true)
                }
                Spacer(minLength: 0)
            } else {
                Spacer(minLength: 0)
            }
        }
    }

    private func navGroup(_ title: String, _ sections: [AppSection]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            if !collapsed {
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(colors.muted)
                    .padding(.horizontal, 10)
                    .padding(.top, 4)
                    .padding(.bottom, 2)
            }
            ForEach(sections) { section in
                sidebarRow(section)
            }
        }
    }

    private func sidebarRow(_ section: AppSection) -> some View {
        let selected = selection == section
        let hovering = hovered == section && !selected
        return Button {
            selection = section
        } label: {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(selected ? colors.accent : Color.clear)
                    .frame(width: 3, height: 14)
                Image(systemName: section.symbol)
                    .font(.system(size: 13, weight: .medium))
                    .frame(width: 16, height: 16)
                    .foregroundStyle(selected ? colors.accentText : colors.textSecondary)
                if !collapsed {
                    Text(section.title)
                        .font(.subheadline.weight(selected ? .semibold : .regular))
                        .foregroundStyle(selected ? colors.text : colors.textSecondary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
            }
            .frame(height: 32)
            .padding(.horizontal, collapsed ? 4 : 6)
            .frame(maxWidth: .infinity, alignment: collapsed ? .center : .leading)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(selected ? colors.accent.opacity(0.14) : (hovering ? colors.elevated : Color.clear))
            )
        }
        .buttonStyle(.plain)
        .onHover { inside in
            hovered = inside ? section : (hovered == section ? nil : hovered)
        }
        .help(section.title)
    }

    private var account: some View {
        HStack(spacing: 10) {
            avatar
            if !collapsed {
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.profile?.login ?? (model.credentialResolved ? "Not connected" : "DevMomentum"))
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                    HStack(spacing: 6) {
                        Circle()
                            .fill(connectionDot)
                            .frame(width: 6, height: 6)
                        Text(model.connectionStatus)
                            .font(.caption2)
                            .foregroundStyle(connectionDot == colors.muted ? colors.textSecondary : colors.muted)
                    }
                }
                Spacer()
                Button {
                    selection = .settings
                } label: {
                    Image(systemName: "gearshape")
                        .foregroundStyle(colors.textSecondary)
                }
                .buttonStyle(.plain)
                .help("Settings")
            }
        }
    }

    private var connectionDot: Color {
        switch model.githubConnectionStatus {
        case .connected, .syncing:
            return colors.accent
        case .authenticationRequired:
            return colors.warning
        case .rateLimited, .offline, .connectionUnavailable:
            return colors.warning.opacity(0.85)
        default:
            return colors.muted
        }
    }

    private var avatar: some View {
        Group {
            if let url = model.profile?.avatarURL {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Circle().fill(colors.elevated)
                }
            } else {
                Circle().fill(colors.elevated)
            }
        }
        .frame(width: 28, height: 28)
        .clipShape(Circle())
    }
}
