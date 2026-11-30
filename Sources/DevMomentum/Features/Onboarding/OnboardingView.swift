import SwiftUI
import AppKit
import DevMomentumCore

struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dmColors) private var colors
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var step = 0
    @State private var draft = OnboardingDraft(UserPreferences.default)
    @State private var snapshot = OnboardingDraft(UserPreferences.default)
    @State private var preset: GoalPreset = .custom
    @State private var confirmGoals = false
    @State private var clientID = ""
    @State private var showClientID = false
    @State private var showToken = false
    @State private var token = ""
    @State private var busy = false
    @State private var tokenError: String?
    @State private var includePrivate = false
    @State private var notificationState = "Not requested"
    @State private var entered = false

    var body: some View {
        GeometryReader { geo in
            let stacked = geo.size.width < 980
            let compact = geo.size.height < 680 || geo.size.width < 1040
            Group {
                if stacked {
                    ScrollView {
                        VStack(spacing: 0) {
                            stage(compact: true)
                            OnboardingPreview(step: step, draft: draft, compact: true)
                                .frame(minHeight: 300)
                        }
                    }
                } else {
                    HStack(spacing: 0) {
                        stage(compact: compact)
                            .frame(width: geo.size.width * 0.45)
                        OnboardingPreview(step: step, draft: draft, compact: false)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
        }
        .background(colors.background)
        .onAppear(perform: seed)
        .onChange(of: step) { _, _ in
            entered = false
            withAnimation(motion) { entered = true }
        }
        .confirmationDialog(
            "Update these targets?",
            isPresented: $confirmGoals,
            titleVisibility: .visible
        ) {
            Button("Update targets") {
                commitGoals()
                step = 3
            }
            Button("Keep current targets", role: .cancel) {
                draft = snapshot
                step = 3
            }
        } message: {
            Text("Overview will use the numbers on this screen. Saved goal documents stay unchanged.")
        }
    }

    private var motion: Animation? {
        reduceMotion ? nil : .easeOut(duration: 0.32)
    }

    private func stage(compact: Bool) -> some View {
        VStack(spacing: 0) {
            Group {
                if step == 0 || step == 4 {
                    VStack(spacing: 0) {
                        Spacer(minLength: 12)
                        column(compact: compact)
                        Spacer(minLength: 12)
                    }
                } else {
                    ScrollView { column(compact: compact) }
                }
            }
            bottomBar
        }
        .background(colors.background)
        .onAppear {
            withAnimation(motion) { entered = true }
        }
    }

    private func column(compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: compact ? 16 : 22) {
            brand
            progress
            copy(compact: compact)
                .opacity(entered ? 1 : 0)
                .offset(y: entered || reduceMotion ? 0 : 10)
            controls
                .opacity(entered ? 1 : 0)
                .offset(y: entered || reduceMotion ? 0 : 14)
        }
        .padding(.horizontal, compact ? 24 : 36)
        .padding(.vertical, compact ? 18 : 28)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var brand: some View {
        HStack(spacing: 10) {
            BrandSymbol(height: 28)
                .scaleEffect(entered || reduceMotion ? 1 : 0.92)
            Text("DevMomentum")
                .font(.system(size: 15, weight: .semibold))
            Spacer(minLength: 0)
        }
    }

    private var progress: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                ForEach(0..<5, id: \.self) { index in
                    Capsule()
                        .fill(index <= step ? colors.accent : colors.chartTrack)
                        .frame(height: 3)
                }
            }
            Text("\(step + 1) of 5")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(colors.muted)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(step + 1) of 5")
    }

    @ViewBuilder
    private func copy(compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(eyebrow)
                .font(.system(size: 12, weight: .semibold))
                .tracking(0.8)
                .foregroundStyle(colors.accentText)
            Text(headline)
                .font(.system(size: compact ? 32 : 40, weight: .semibold))
                .foregroundStyle(colors.text)
                .fixedSize(horizontal: false, vertical: true)
            Text(supporting)
                .font(.system(size: compact ? 15 : 16))
                .foregroundStyle(colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var controls: some View {
        switch step {
        case 0: welcomeNote
        case 1: githubChoices
        case 2: goalEditor
        case 3: routineEditor
        default: summary
        }
    }

    private var welcomeNote: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Free to use. Local-first. Built for macOS.")
                .font(.system(size: 14, weight: .medium))
            Text("Engineering records stay on this Mac. GitHub is optional. When you connect, DevMomentum sends read requests to GitHub and keeps the token in the Keychain.")
                .font(.system(size: 13))
                .foregroundStyle(colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var githubChoices: some View {
        VStack(alignment: .leading, spacing: 12) {
            if model.tokenConnected {
                connectedNote
            } else {
                recommendedCard
                advancedCard
                offlineCard
            }
        }
    }

    private var connectedNote: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Connected\(model.profile.map { " as \($0.login)" } ?? "").")
                .font(.system(size: 15, weight: .semibold))
            Text("The credential stays in the Keychain. Continuing does not disconnect this account.")
                .font(.system(size: 13))
                .foregroundStyle(colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(colors.elevated, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var recommendedCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Recommended")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(colors.accentText)
            Text("Connect with GitHub")
                .font(.system(size: 16, weight: .semibold))
            Text("GitHub’s device flow. You approve a code in the browser. There is no client secret.")
                .font(.system(size: 13))
                .foregroundStyle(colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            clientField
            Toggle("Include private repositories", isOn: $includePrivate)
                .font(.system(size: 13))
            Text(OAuthScope.privateAccessExplanation)
                .font(.system(size: 12))
                .foregroundStyle(colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Connect with GitHub") {
                model.beginDeviceFlow(includePrivate: includePrivate)
            }
            .buttonStyle(.plain)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(colors.onAccent)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(colors.accent, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            deviceStatus
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(colors.elevated, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(colors.accent.opacity(0.45), lineWidth: 1)
        )
    }

    @ViewBuilder
    private var clientField: some View {
        let stored = !model.extras.oauthClientID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if stored && !showClientID {
            Button("OAuth client ID is already saved") { showClientID = true }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(colors.accentText)
        } else {
            TextField("OAuth client ID", text: clientIDBinding)
                .textFieldStyle(.roundedBorder)
            Text("Only needed when this Mac does not already have one. Paste the client ID, not a secret.")
                .font(.system(size: 12))
                .foregroundStyle(colors.muted)
        }
    }

    @ViewBuilder
    private var deviceStatus: some View {
        switch model.devicePhase {
        case .idle:
            EmptyView()
        case .waiting(let code, let page, let status):
            VStack(alignment: .leading, spacing: 8) {
                Text(code).font(.system(size: 22, weight: .semibold, design: .monospaced))
                Text(status).font(.system(size: 13)).foregroundStyle(colors.textSecondary)
                HStack {
                    mini("Copy code") { copy(code) }
                    mini("Open GitHub") { NSWorkspace.shared.open(page) }
                    mini("Cancel") { model.cancelDeviceFlow() }
                }
            }
        case .failed(let message):
            VStack(alignment: .leading, spacing: 8) {
                Text(message).font(.system(size: 13)).foregroundStyle(colors.critical)
                mini("Dismiss") { model.cancelDeviceFlow() }
            }
        }
    }

    private var advancedCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(showToken ? "Hide personal access token" : "Use a personal access token") {
                showToken.toggle()
            }
            .buttonStyle(.plain)
            .font(.system(size: 14, weight: .semibold))
            if showToken {
                Text("Advanced. A fine-grained token can be Contents: Read-only for selected repositories. That is narrower than the OAuth repo scope. DevMomentum still sends only read requests.")
                    .font(.system(size: 12))
                    .foregroundStyle(colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                SecureField("Fine-grained token", text: $token)
                    .textFieldStyle(.roundedBorder)
                if let tokenError {
                    Text(tokenError).font(.system(size: 12)).foregroundStyle(colors.critical)
                }
                mini(busy ? "Checking…" : "Save token") {
                    Task { await saveToken() }
                }
                .disabled(busy)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var offlineCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Continue without GitHub")
                .font(.system(size: 14, weight: .semibold))
            Text("The workspace stays local. You can connect later in Settings.")
                .font(.system(size: 12))
                .foregroundStyle(colors.textSecondary)
            mini("Continue offline") { step = 2 }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(colors.secondaryBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var goalEditor: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                ForEach(GoalPreset.allCases) { item in
                    Button(item.title) { apply(item) }
                        .buttonStyle(.plain)
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .foregroundStyle(preset == item ? colors.onAccent : colors.textSecondary)
                        .background(preset == item ? colors.accent : colors.elevated, in: Capsule())
                }
            }
            goalCard("Daily commits", .daily, 0...20)
            goalCard("Weekly active days", .weekly, 0...7)
            goalCard("Weekly learning sessions", .learning, 0...21)
            goalCard("Annual commit target", .annual, 0...5000)
            Text("Daily commits means commits GitHub counted, not every local commit. Continue asks before replacing targets you already use.")
                .font(.system(size: 12))
                .foregroundStyle(colors.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private enum GoalField { case daily, weekly, learning, annual }

    private func goalValue(_ field: GoalField) -> Int {
        switch field {
        case .daily: return draft.daily
        case .weekly: return draft.weeklyDays
        case .learning: return draft.learning
        case .annual: return draft.annual
        }
    }

    private func goalCard(_ title: String, _ field: GoalField, _ range: ClosedRange<Int>) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13)).foregroundStyle(colors.textSecondary)
                Text("\(goalValue(field))").font(.system(size: 28, weight: .semibold)).monospacedDigit()
            }
            Spacer()
            Stepper(title, value: Binding(
                get: { goalValue(field) },
                set: { newValue in
                    switch field {
                    case .daily: draft.daily = newValue
                    case .weekly: draft.weeklyDays = newValue
                    case .learning: draft.learning = newValue
                    case .annual: draft.annual = newValue
                    }
                    markCustom()
                }
            ), in: range)
            .labelsHidden()
        }
        .padding(12)
        .background(colors.elevated, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var routineEditor: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Working days")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(colors.muted)
            dayRow(selected: draft.working) { toggle(&draft.working, $0) }
            Text("Planned rest days")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(colors.muted)
            dayRow(selected: draft.rest) { toggle(&draft.rest, $0) }
            Text("A day marked as both is a rest day. Rest days do not break a streak and do not raise the inactivity reminder.")
                .font(.system(size: 12))
                .foregroundStyle(colors.muted)
                .fixedSize(horizontal: false, vertical: true)
            DatePicker("Daily reminder", selection: $draft.reminder, displayedComponents: .hourAndMinute)
                .font(.system(size: 14))
            Toggle("Remind me when the daily commit target is still open", isOn: $draft.remindersOn)
                .font(.system(size: 14))
            HStack(spacing: 10) {
                mini("Allow notifications") {
                    Task {
                        let granted = await model.requestNotifications()
                        notificationState = granted ? "Notifications allowed" : "Notifications were not allowed"
                    }
                }
                Text(notificationState)
                    .font(.system(size: 12))
                    .foregroundStyle(colors.textSecondary)
            }
            Text("This button is the only place onboarding asks macOS for notification permission. Reminders are delivered only while DevMomentum is running and the Mac is awake.")
                .font(.system(size: 12))
                .foregroundStyle(colors.muted)
                .fixedSize(horizontal: false, vertical: true)
            Toggle("Open DevMomentum at login", isOn: $draft.launch)
                .font(.system(size: 14))
            if let loginItemMessage = model.loginItemMessage {
                Text(loginItemMessage)
                    .font(.system(size: 12))
                    .foregroundStyle(colors.textSecondary)
            }
        }
    }

    private func dayRow(selected: Set<Int>, toggleDay: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 6) {
            ForEach(1...7, id: \.self) { weekday in
                let on = selected.contains(weekday)
                Button {
                    toggleDay(weekday)
                } label: {
                    Text(daySymbol(weekday))
                        .font(.system(size: 13, weight: .semibold))
                        .frame(width: 36, height: 36)
                        .foregroundStyle(on ? colors.onAccent : colors.textSecondary)
                        .background(on ? colors.accent : colors.elevated, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(dayName(weekday))
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 8) {
            summaryLine("GitHub", model.tokenConnected ? (model.profile?.login ?? "Connected") : "Not connected")
            summaryLine("Daily commits", "\(draft.daily)")
            summaryLine("Weekly active days", "\(draft.weeklyDays)")
            summaryLine("Learning sessions", "\(draft.learning) each week")
            summaryLine("Reminder", draft.remindersOn ? reminderText : "Off")
            Text("The December challenge stays off until you start it from Focus Challenge.")
                .font(.system(size: 12))
                .foregroundStyle(colors.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func summaryLine(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(colors.textSecondary)
            Spacer()
            Text(value).fontWeight(.semibold)
        }
        .font(.system(size: 14))
    }

    private var bottomBar: some View {
        HStack(spacing: 12) {
            if step > 0 {
                barButton("Back", prominent: false) { step -= 1 }
            }
            Spacer()
            if step > 0 && step < 4 {
                barButton("Skip", prominent: false) { skip() }
            }
            barButton(primaryTitle, prominent: true, arrow: step == 0 || step == 4) { goForward() }
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 16)
        .background(colors.background)
        .overlay(alignment: .top) { Rectangle().fill(colors.border).frame(height: 1) }
    }

    private func barButton(_ title: String, prominent: Bool, arrow: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(title)
                if arrow { Image(systemName: "arrow.right") }
            }
            .font(.system(size: 15, weight: .semibold))
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .foregroundStyle(prominent ? colors.onAccent : colors.text)
            .background(prominent ? colors.accent : colors.elevated, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func mini(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(.plain)
            .font(.system(size: 13, weight: .semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .foregroundStyle(colors.text)
            .background(colors.chartTrack, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var primaryTitle: String {
        switch step {
        case 0: return "Get Started"
        case 4: return "Enter My Workspace"
        default: return "Continue"
        }
    }

    private var eyebrow: String {
        switch step {
        case 0: return "YOUR PERSONAL ENGINEERING WORKSPACE"
        case 1: return "GITHUB"
        case 2: return "TARGETS"
        case 3: return "ROUTINE"
        default: return "READY"
        }
    }

    private var headline: String {
        switch step {
        case 0: return "Great engineers are built one day at a time."
        case 1: return "Every contribution tells a story."
        case 2: return "Give your ambition a direction."
        case 3: return "Consistency starts with a routine."
        default: return "Your next chapter starts today."
        }
    }

    private var supporting: String {
        switch step {
        case 0:
            return "Track your code, deepen your knowledge, build meaningful products and become the engineer you intend to be."
        case 1:
            return "Connect GitHub to understand your engineering activity, track your consistency and measure your progress."
        case 2:
            return "Set realistic engineering targets that help you grow consistently without sacrificing meaningful learning."
        case 3:
            return "Choose when you want to work, learn and receive gentle reminders."
        default:
            return "One contribution. One learning session. One meaningful step at a time."
        }
    }

    private var reminderText: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: draft.reminder)
    }

    private var clientIDBinding: Binding<String> {
        Binding(
            get: { clientID },
            set: { newValue in
                clientID = newValue
                model.extras.oauthClientID = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                model.saveExtras()
            }
        )
    }

    private func seed() {
        let seeded = OnboardingDraft(model.preferences)
        draft = seeded
        snapshot = seeded
        preset = GoalPreset.matching(seeded)
        clientID = model.extras.oauthClientID
    }

    private func goForward() {
        switch step {
        case 2:
            if draft.targetsMatch(snapshot) {
                step = 3
            } else if hasExistingWorkspace {
                confirmGoals = true
            } else {
                commitGoals()
                step = 3
            }
        case 3:
            if !draft.routineMatches(snapshot) {
                commitRoutine()
            }
            step = 4
        case 4:
            model.finishOnboarding()
        default:
            step += 1
        }
    }

    private func skip() {
        if step == 2 { draft = snapshot }
        if step == 3 { draft = snapshot }
        step = min(step + 1, 4)
    }

    private var hasExistingWorkspace: Bool {
        model.profile != nil || !model.days.isEmpty || !model.goals.isEmpty || !model.projects.isEmpty
    }

    private func commitGoals() {
        model.updatePreferences { preferences in
            preferences.dailyCommitTarget = draft.daily
            preferences.weeklyActiveDaysTarget = draft.weeklyDays
            preferences.weeklyLearningSessionTarget = draft.learning
            preferences.annualCommitTarget = draft.annual
        }
        snapshot.daily = draft.daily
        snapshot.weeklyDays = draft.weeklyDays
        snapshot.learning = draft.learning
        snapshot.annual = draft.annual
    }

    private func commitRoutine() {
        model.updatePreferences { preferences in
            preferences.workingWeekdays = draft.working.sorted()
            preferences.restWeekdays = draft.rest.sorted()
            let calendar = Calendar.current
            preferences.reminderHour = calendar.component(.hour, from: draft.reminder)
            preferences.reminderMinute = calendar.component(.minute, from: draft.reminder)
            preferences.inactivityRemindersEnabled = draft.remindersOn
        }
        if draft.launch != model.preferences.launchAtLoginRequested {
            model.setLaunchAtLogin(draft.launch)
        }
        snapshot.working = draft.working
        snapshot.rest = draft.rest
        snapshot.reminder = draft.reminder
        snapshot.remindersOn = draft.remindersOn
        snapshot.launch = draft.launch
    }

    private func apply(_ item: GoalPreset) {
        preset = item
        guard let values = item.values else { return }
        draft.daily = values.daily
        draft.weeklyDays = values.weeklyDays
        draft.learning = values.learning
        draft.annual = values.annual
    }

    private func markCustom() {
        preset = GoalPreset.matching(draft)
    }

    private func toggle(_ days: inout Set<Int>, _ day: Int) {
        if days.contains(day) {
            days.remove(day)
        } else {
            days.insert(day)
        }
    }

    private func copy(_ code: String) {
        guard code != "Requesting…" else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(code, forType: .string)
    }

    private func saveToken() async {
        busy = true
        defer { busy = false }
        do {
            try await model.connect(token: token)
            token = ""
            model.extras.authMethod = "pat"
            model.saveExtras()
            tokenError = nil
        } catch {
            tokenError = error.localizedDescription
        }
    }

    private func daySymbol(_ weekday: Int) -> String {
        ["S", "M", "T", "W", "T", "F", "S"][weekday - 1]
    }

    private func dayName(_ weekday: Int) -> String {
        ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"][weekday - 1]
    }
}

struct OnboardingDraft: Equatable {
    var daily: Int
    var weeklyDays: Int
    var learning: Int
    var annual: Int
    var working: Set<Int>
    var rest: Set<Int>
    var reminder: Date
    var remindersOn: Bool
    var launch: Bool

    init(_ preferences: UserPreferences) {
        daily = preferences.dailyCommitTarget
        weeklyDays = preferences.weeklyActiveDaysTarget
        learning = preferences.weeklyLearningSessionTarget
        annual = preferences.annualCommitTarget
        working = Set(preferences.workingWeekdays)
        rest = Set(preferences.restWeekdays)
        var components = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        components.hour = preferences.reminderHour
        components.minute = preferences.reminderMinute
        reminder = Calendar.current.date(from: components) ?? Date()
        remindersOn = preferences.inactivityRemindersEnabled
        launch = preferences.launchAtLoginRequested
    }

    func targetsMatch(_ other: OnboardingDraft) -> Bool {
        daily == other.daily && weeklyDays == other.weeklyDays && learning == other.learning && annual == other.annual
    }

    func routineMatches(_ other: OnboardingDraft) -> Bool {
        working == other.working && rest == other.rest && remindersOn == other.remindersOn && launch == other.launch
            && Calendar.current.component(.hour, from: reminder) == Calendar.current.component(.hour, from: other.reminder)
            && Calendar.current.component(.minute, from: reminder) == Calendar.current.component(.minute, from: other.reminder)
    }
}

enum GoalPreset: String, CaseIterable, Identifiable {
    case starting
    case consistency
    case focus
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .starting: return "Getting started"
        case .consistency: return "Building consistency"
        case .focus: return "Deep focus"
        case .custom: return "Custom"
        }
    }

    var values: (daily: Int, weeklyDays: Int, learning: Int, annual: Int)? {
        switch self {
        case .starting: return (1, 3, 2, 100)
        case .consistency: return (1, 5, 3, 300)
        case .focus: return (2, 5, 5, 500)
        case .custom: return nil
        }
    }

    static func matching(_ draft: OnboardingDraft) -> GoalPreset {
        for item in allCases {
            guard let values = item.values else { continue }
            if draft.daily == values.daily, draft.weeklyDays == values.weeklyDays, draft.learning == values.learning, draft.annual == values.annual {
                return item
            }
        }
        return .custom
    }
}
