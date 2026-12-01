import SwiftUI
import AppKit
import UniformTypeIdentifiers
import UserNotifications
import DevMomentumCore

private enum SettingsSection: String, CaseIterable, Identifiable {
    case general, github, notifications, repositories, data, about
    var id: String { rawValue }
    var title: String {
        switch self {
        case .general: return "General"
        case .github: return "GitHub"
        case .notifications: return "Notifications"
        case .repositories: return "Repositories"
        case .data: return "Privacy and data"
        case .about: return "About"
        }
    }
}

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dmColors) private var colors
    @State private var confirmDisconnect = false
    @State private var confirmClear = false
    @State private var section = SettingsSection.general
    @State private var notificationAuthorization = "Checking…"

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                DMPageHeader(title: "Settings", message: "DevMomentum \(appVersion). Changes are saved on this Mac.")
                Picker("Category", selection: $section) {
                    ForEach(SettingsSection.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                switch section {
                case .general:
                    appearanceCard
                    startupCard
                    syncCard
                    targetsCard
                    daysCard
                case .github:
                    githubCard
                case .notifications:
                    notificationCard
                case .repositories:
                    localGitCard
                case .data:
                    dataCard
                case .about:
                    aboutCard
                }
            }
            .padding(28)
            .frame(maxWidth: 860, alignment: .leading)
        }
        .task {
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            notificationAuthorization = Self.authorizationLabel(settings.authorizationStatus)
        }
        .background(colors.background)
        .confirmationDialog("Disconnect GitHub?", isPresented: $confirmDisconnect, titleVisibility: .visible) {
            Button("Disconnect and keep cached data") { model.disconnect(clearCache: false) }
            Button("Disconnect and clear cached data", role: .destructive) { model.disconnect(clearCache: true) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The token is removed from the Keychain either way.")
        }
        .confirmationDialog("Clear cached GitHub data?", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("Clear cache", role: .destructive) { model.clearCachedGitHubData() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Contribution days, recent activity, and sync totals stored by DevMomentum are deleted. The token stays in the Keychain.")
        }
    }

    private var githubCard: some View {
        DMCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("GitHub")
                    .font(.headline)
                Text(model.privateExplanation)
                    .font(.subheadline)
                    .foregroundStyle(colors.textSecondary)
                Toggle("Hide private repository names and messages", isOn: maskBinding)
                GitHubConnectPanel()
                if model.tokenConnected {
                    HStack {
                        DMSecondaryButton(title: "Disconnect") { confirmDisconnect = true }
                        DMSecondaryButton(title: "Clear cached GitHub data") { confirmClear = true }
                    }
                }
            }
        }
    }

    private var targetsCard: some View {
        DMCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Targets")
                    .font(.headline)
                Stepper(value: dailyBinding, in: 0...100) { LabeledContent("Daily commit target", value: "\(model.preferences.dailyCommitTarget)") }
                Stepper(value: weeklyBinding, in: 0...7) { LabeledContent("Weekly active days", value: "\(model.preferences.weeklyActiveDaysTarget)") }
                Stepper(value: monthlyBinding, in: 0...2000) { LabeledContent("Monthly contributions", value: "\(model.preferences.monthlyContributionTarget)") }
                Stepper(value: annualBinding, in: 0...20000) { LabeledContent("Annual counted commits", value: "\(model.preferences.annualCommitTarget)") }
                Stepper(value: learningBinding, in: 0...50) { LabeledContent("Weekly learning sessions", value: "\(model.preferences.weeklyLearningSessionTarget)") }
            }
        }
    }

    private var daysCard: some View {
        DMCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Days")
                    .font(.headline)
                WeekdayPicker(title: "Working days", selected: Set(model.preferences.workingWeekdays)) { day in
                    model.updatePreferences { toggle(&$0.workingWeekdays, day) }
                }
                WeekdayPicker(title: "Rest days", selected: Set(model.preferences.restWeekdays)) { day in
                    model.updatePreferences { toggle(&$0.restWeekdays, day) }
                }
                Text("Rest wins when a weekday is in both sets.")
                    .font(.caption)
                    .foregroundStyle(colors.textSecondary)
            }
        }
    }

    private var notificationCard: some View {
        DMCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Notifications")
                    .font(.headline)
                Text("macOS permission: \(notificationAuthorization)")
                    .font(.subheadline)
                    .foregroundStyle(colors.textSecondary)
                Toggle("Daily commit reminder", isOn: inactivityBinding)
                DatePicker("Reminder time", selection: reminderBinding, displayedComponents: .hourAndMinute)
                Stepper(value: quietStartBinding, in: 0...23) { LabeledContent("Quiet hours start", value: "\(model.preferences.quietStartHour):00") }
                Stepper(value: quietEndBinding, in: 0...23) { LabeledContent("Quiet hours end", value: "\(model.preferences.quietEndHour):00") }
                DMSecondaryButton(title: "Request notification permission") {
                    Task { _ = await model.requestNotifications() }
                }
                DMSecondaryButton(title: "Send a test notification") {
                    Task { await model.sendTestNotification() }
                }
                if let notificationTestMessage = model.notificationTestMessage {
                    Text(notificationTestMessage)
                        .font(.caption)
                        .foregroundStyle(colors.textSecondary)
                }
                Text("This reminder uses verified GitHub commit counts only. Pull requests, issues, and reviews do not close it. Learning, project, deadline, goal, and challenge reminders are configured on those items. A delivered notice can be snoozed for one hour. Quiet hours, rest days, and a notice already sent today still apply. If GitHub cannot be verified, the commit reminder says synchronization is unavailable.")
                    .font(.subheadline)
                    .foregroundStyle(colors.textSecondary)
                Text("If the app is quit, the Mac is asleep, or notifications are disabled, DevMomentum cannot promise delivery. A missed reminder is checked the next time the app is running, and it is skipped during quiet hours.")
                    .font(.caption)
                    .foregroundStyle(colors.textSecondary)
                Divider().padding(.vertical, 4)
                Text("Notification sounds")
                    .font(.headline)
                Toggle("Enable notification sounds", isOn: notificationSoundsBinding)
                Toggle("Enable in-app feedback sounds", isOn: inAppSoundsBinding)
                Slider(value: inAppVolumeBinding, in: 0...1) {
                    Text("In-app volume")
                }
                soundRow("Focus completion", selection: focusSoundBinding)
                soundRow("Reminder", selection: reminderSoundBinding)
                soundRow("Achievement", selection: achievementSoundBinding)
                HStack {
                    DMSecondaryButton(title: "Preview in-app") {
                        NotificationSoundPlayer.shared.preview(.achievement, preferences: model.preferences.sounds, asNotification: false)
                    }
                    DMSecondaryButton(title: "Preview notification") {
                        NotificationSoundPlayer.shared.preview(.reminder, preferences: model.preferences.sounds, asNotification: true)
                    }
                }
                Text("macOS controls the volume of delivered notifications. In-app feedback uses the slider above.")
                    .font(.caption)
                    .foregroundStyle(colors.textSecondary)
            }
        }
    }

    private func soundRow(_ title: String, selection: Binding<SoundAsset>) -> some View {
        Picker(title, selection: selection) {
            ForEach([SoundAsset.systemDefault, .silent] + SoundAsset.allCases.filter { $0 != .systemDefault && $0 != .silent }) { asset in
                Text(asset.title).tag(asset)
            }
        }
    }

    private var notificationSoundsBinding: Binding<Bool> {
        Binding(
            get: { model.preferences.sounds.notificationSoundsEnabled },
            set: { enabled in model.updatePreferences { $0.sounds.notificationSoundsEnabled = enabled } }
        )
    }

    private var inAppSoundsBinding: Binding<Bool> {
        Binding(
            get: { model.preferences.sounds.inAppSoundsEnabled },
            set: { enabled in model.updatePreferences { $0.sounds.inAppSoundsEnabled = enabled } }
        )
    }

    private var inAppVolumeBinding: Binding<Double> {
        Binding(
            get: { model.preferences.sounds.inAppVolume },
            set: { value in model.updatePreferences { $0.sounds.inAppVolume = value } }
        )
    }

    private var focusSoundBinding: Binding<SoundAsset> {
        Binding(
            get: { model.preferences.sounds.focusCompletion },
            set: { value in model.updatePreferences { $0.sounds.focusCompletion = value } }
        )
    }

    private var reminderSoundBinding: Binding<SoundAsset> {
        Binding(
            get: { model.preferences.sounds.reminder },
            set: { value in model.updatePreferences { $0.sounds.reminder = value } }
        )
    }

    private var achievementSoundBinding: Binding<SoundAsset> {
        Binding(
            get: { model.preferences.sounds.achievement },
            set: { value in model.updatePreferences { $0.sounds.achievement = value } }
        )
    }

    private var syncCard: some View {
        DMCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Synchronization")
                    .font(.headline)
                Picker("Interval", selection: intervalBinding) {
                    Text("15 minutes").tag(15)
                    Text("30 minutes").tag(30)
                    Text("60 minutes").tag(60)
                    Text("2 hours").tag(120)
                }
                .pickerStyle(.segmented)
                Text(model.lastSyncText)
                    .font(.subheadline)
                    .foregroundStyle(colors.textSecondary)
                if let remaining = model.sync.rateLimitRemaining {
                    Text("GitHub points remaining after the last response: \(remaining).")
                        .font(.caption)
                        .foregroundStyle(colors.textSecondary)
                }
                Picker("Menu bar", selection: menuBinding) {
                    Text("Icon").tag(MenuBarMode.icon)
                    Text("Commits").tag(MenuBarMode.commits)
                    Text("Progress").tag(MenuBarMode.progress)
                }
                .pickerStyle(.segmented)
            }
        }
    }

    private var startupCard: some View {
        DMCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Startup")
                    .font(.headline)
                Toggle("Open DevMomentum at login", isOn: launchBinding)
                if let loginItemMessage = model.loginItemMessage {
                    Text(loginItemMessage)
                        .font(.caption)
                        .foregroundStyle(colors.textSecondary)
                }
                DMSecondaryButton(title: "Replay introduction") { model.replayOnboarding() }
            }
        }
    }

    private var appearanceCard: some View {
        DMCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Appearance").font(.headline)
                Picker("Appearance", selection: appearanceBinding) {
                    Text("System").tag("system")
                    Text("Light").tag("light")
                    Text("Dark").tag("dark")
                }
                .pickerStyle(.segmented)
            }
        }
    }

    private var localGitCard: some View {
        DMCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Local repositories").font(.headline)
                Text("DevMomentum reads git status for folders you choose. It does not commit, push, or change those repositories. Local commits are separate from GitHub-counted contributions.")
                    .font(.caption)
                    .foregroundStyle(colors.textSecondary)
                DMSecondaryButton(title: "Choose repository folder") { chooseRepository() }
                DMSecondaryButton(title: "Refresh local git") { model.scanRepositories() }
                ForEach(model.repositories) { repository in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(repository.path).font(.caption)
                        if let snapshot = model.localSnapshots[repository.path] {
                            Text("\(snapshot.branch) · \(snapshot.subject)")
                                .font(.caption)
                                .foregroundStyle(colors.textSecondary)
                            Text(snapshot.unpushed.map { "\($0) unpushed commits" } ?? "No upstream, so unpushed commits are unknown.")
                                .font(.caption)
                                .foregroundStyle(colors.textSecondary)
                        } else {
                            Text("Not read yet, or this folder is not a Git repository.")
                                .font(.caption)
                                .foregroundStyle(colors.warning)
                        }
                        Picker("Project", selection: projectLink(repository)) {
                            Text("No project").tag(Optional<UUID>.none)
                            ForEach(model.projects) { project in
                                Text(project.name).tag(Optional(project.id))
                            }
                        }
                        DMSecondaryButton(title: "Remove") { model.removeRepository(path: repository.path) }
                    }
                }
            }
        }
    }

    private var dataCard: some View {
        DMCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Local data").font(.headline)
                Text("About DevMomentum \(appVersion). Export writes preferences, projects, learning, goals, challenges, study sessions, and chosen repository paths. It leaves out the GitHub token, the contribution cache, and activity samples.")
                    .font(.caption)
                    .foregroundStyle(colors.textSecondary)
                DMSecondaryButton(title: "Export data") { export() }
                DMSecondaryButton(title: "Clear cached GitHub data") { confirmClear = true }
            }
        }
    }

    private var aboutCard: some View {
        DMCard {
            VStack(alignment: .leading, spacing: 10) {
                if let icon = aboutIcon {
                    Image(nsImage: icon)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 64, height: 64)
                        .accessibilityLabel("DevMomentum application icon")
                }
                Text("DevMomentum").font(.title2.weight(.semibold))
                Text("Build consistently. Grow intentionally.")
                    .foregroundStyle(colors.textSecondary)
                Text("Version \(appVersion)")
                    .font(.subheadline)
                    .foregroundStyle(colors.muted)
                    .monospacedDigit()
                Text("DevMomentum is a lightweight, native macOS engineering workspace designed to help developers track GitHub contributions, manage projects, develop technical skills and build consistent engineering habits.")
                    .font(.subheadline)
                    .foregroundStyle(colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Credentials stay in the Keychain on this Mac. This screen does not open an external page.")
                    .font(.caption)
                    .foregroundStyle(colors.muted)
            }
        }
    }

    private var aboutIcon: NSImage? {
        if Bundle.main.bundlePath.hasSuffix(".app") {
            return NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath)
        }
        return BrandAssets.symbol
    }

    private func projectLink(_ repository: SavedRepository) -> Binding<UUID?> {
        Binding(
            get: { model.repositories.first { $0.path == repository.path }?.projectID },
            set: { model.linkRepository(path: repository.path, projectID: $0, trackID: repository.trackID) }
        )
    }

    private static func authorizationLabel(_ status: UNAuthorizationStatus) -> String {
        switch status {
        case .authorized: return "Allowed"
        case .denied: return "Denied in System Settings"
        case .notDetermined: return "Not requested"
        case .provisional: return "Provisional"
        case .ephemeral: return "Ephemeral"
        @unknown default: return "Unknown"
        }
    }

    private var appearanceBinding: Binding<String> {
        Binding(
            get: { model.extras.appearance },
            set: { value in
                model.extras.appearance = value
                model.saveExtras()
            }
        )
    }

    private func chooseRepository() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Select repository"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        model.addRepository(path: url.path)
    }

    private func export() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "DevMomentum-export.json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let data = try? model.exportPayload() else { return }
        try? data.write(to: url)
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.3.0"
    }

    private func toggle(_ days: inout [Int], _ day: Int) {
        if days.contains(day) {
            days.removeAll { $0 == day }
        } else {
            days.append(day)
            days.sort()
        }
    }

    private var maskBinding: Binding<Bool> {
        Binding(get: { model.preferences.maskPrivateDetails }, set: { value in model.updatePreferences { $0.maskPrivateDetails = value } })
    }
    private var dailyBinding: Binding<Int> {
        Binding(get: { model.preferences.dailyCommitTarget }, set: { value in model.updatePreferences { $0.dailyCommitTarget = value } })
    }
    private var weeklyBinding: Binding<Int> {
        Binding(get: { model.preferences.weeklyActiveDaysTarget }, set: { value in model.updatePreferences { $0.weeklyActiveDaysTarget = value } })
    }
    private var monthlyBinding: Binding<Int> {
        Binding(get: { model.preferences.monthlyContributionTarget }, set: { value in model.updatePreferences { $0.monthlyContributionTarget = value } })
    }
    private var annualBinding: Binding<Int> {
        Binding(get: { model.preferences.annualCommitTarget }, set: { value in model.updatePreferences { $0.annualCommitTarget = value } })
    }
    private var learningBinding: Binding<Int> {
        Binding(get: { model.preferences.weeklyLearningSessionTarget }, set: { value in model.updatePreferences { $0.weeklyLearningSessionTarget = value } })
    }
    private var inactivityBinding: Binding<Bool> {
        Binding(get: { model.preferences.inactivityRemindersEnabled }, set: { value in model.updatePreferences { $0.inactivityRemindersEnabled = value } })
    }
    private var quietStartBinding: Binding<Int> {
        Binding(get: { model.preferences.quietStartHour }, set: { value in model.updatePreferences { $0.quietStartHour = value } })
    }
    private var quietEndBinding: Binding<Int> {
        Binding(get: { model.preferences.quietEndHour }, set: { value in model.updatePreferences { $0.quietEndHour = value } })
    }
    private var intervalBinding: Binding<Int> {
        Binding(get: { model.preferences.syncIntervalMinutes }, set: { value in model.updatePreferences { $0.syncIntervalMinutes = value } })
    }
    private var menuBinding: Binding<MenuBarMode> {
        Binding(get: { model.preferences.menuBarMode }, set: { value in model.updatePreferences { $0.menuBarMode = value } })
    }
    private var launchBinding: Binding<Bool> {
        Binding(
            get: { model.preferences.launchAtLoginRequested },
            set: { model.setLaunchAtLogin($0) }
        )
    }
    private var reminderBinding: Binding<Date> {
        Binding(
            get: {
                var components = Calendar.current.dateComponents([.year, .month, .day], from: Date())
                components.hour = model.preferences.reminderHour
                components.minute = model.preferences.reminderMinute
                return Calendar.current.date(from: components) ?? Date()
            },
            set: { date in
                let calendar = Calendar.current
                model.updatePreferences {
                    $0.reminderHour = calendar.component(.hour, from: date)
                    $0.reminderMinute = calendar.component(.minute, from: date)
                }
            }
        )
    }
}
