import SwiftUI
import AppKit
import DevMomentumCore

struct MenuBarLabel: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 4) {
            MenuBarMark()
            if !model.menuBarLabel.isEmpty {
                Text(model.menuBarLabel)
                    .font(.system(size: 13))
            }
        }
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        let label = model.menuBarLabel
        return label.isEmpty ? "DevMomentum" : label
    }
}

struct MenuBarView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dmColors) private var colors
    @Environment(\.openWindow) private var openWindow
    @State private var trackName = "Independent study"

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                BrandSymbol(height: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text("DevMomentum").font(.headline)
                    Text(Date.now.formatted(date: .abbreviated, time: .omitted))
                        .font(.caption)
                        .foregroundStyle(colors.muted)
                }
                Spacer()
                Text(model.connectionStatus)
                    .font(.caption2)
                    .foregroundStyle(colors.muted)
            }
            Text(todayLine).font(.subheadline)
            Text("Learning today \(model.sessionsCompletedToday) · Focus \(focusText) · Goals open \(model.pendingGoalCount)")
                .font(.caption)
                .foregroundStyle(colors.textSecondary)
                .monospacedDigit()
            if let session = model.activeSession {
                VStack(alignment: .leading, spacing: 6) {
                    Text(session.trackName).font(.subheadline.weight(.semibold))
                    TimelineView(.periodic(from: .now, by: session.state == .running ? 1 : 60)) { context in
                        Text(formatDuration(session.elapsed(at: context.date)))
                            .font(.title3.monospacedDigit())
                    }
                    HStack {
                        Button(session.state == .running ? "Pause" : "Resume") {
                            session.state == .running ? model.pauseSession() : model.resumeSession()
                        }
                        Button("Complete") { model.completeSession(learned: "", challenges: "") }
                    }
                    Text("Complete here saves an empty reflection. Use the focus sheet to write notes first.")
                        .font(.caption2)
                        .foregroundStyle(colors.muted)
                }
            }
            Text(deadlineLine).font(.caption).foregroundStyle(colors.textSecondary)
            Text(model.lastSyncText).font(.caption2).foregroundStyle(colors.muted)
            if let banner = model.banner {
                Text(banner).font(.caption).foregroundStyle(colors.warning)
            }
            Divider()
            if model.activeSession == nil {
                TextField("Track", text: $trackName).textFieldStyle(.roundedBorder)
                Button("Start Focus Session") { model.startSession(track: trackName) }
            }
            Button("Log activity") {
                model.section = .projects
                NSApp.activate(ignoringOtherApps: true)
                openWindow(id: "dashboard")
            }
            Button(model.isSyncing ? "Refreshing…" : "Refresh GitHub") { model.refresh() }
                .disabled(model.isSyncing || !model.tokenConnected)
            Button("Open Dashboard") {
                NSApp.activate(ignoringOtherApps: true)
                openWindow(id: "dashboard")
            }
            Button("Quit DevMomentum") { NSApp.terminate(nil) }
        }
        .padding(16)
        .frame(width: 340, alignment: .leading)
        .dmScreen()
    }

    private var focusText: String {
        guard let session = model.activeSession else { return "0:00:00" }
        return formatDuration(session.elapsed(at: Date()))
    }

    private var todayLine: String {
        switch model.todayVerification {
        case .verified(let commits, _, _, _, _):
            return "GitHub-counted commits today: \(commits) of \(model.preferences.dailyCommitTarget)"
        case .unavailable:
            return "Today’s commits are not verified"
        }
    }

    private var challengeLine: String {
        guard let fraction = model.activeChallengeFraction else { return "No challenge is active" }
        return "Active challenge \(Int((fraction * 100).rounded()))%"
    }

    private var deadlineLine: String {
        guard let deadline = model.upcomingProjectDeadline() else { return "Next deadline: none" }
        switch deadline.status {
        case .upcoming(let days): return "\(deadline.name) in \(days) days"
        case .dueToday: return "\(deadline.name) is due today"
        case .overdue(let days): return "\(deadline.name) is \(days) days overdue"
        }
    }
}
