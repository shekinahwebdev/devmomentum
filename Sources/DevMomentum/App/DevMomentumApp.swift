import SwiftUI
import SwiftData
import AppKit
import UserNotifications
import DevMomentumCore

final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        let snooze = UNNotificationAction(identifier: "snooze", title: "Snooze 1 hour", options: [])
        let category = UNNotificationCategory(identifier: "devmomentum.notice", actions: [snooze], intentIdentifiers: [], options: [])
        center.setNotificationCategories([category])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard response.actionIdentifier == "snooze",
              let key = response.notification.request.content.userInfo["key"] as? String else { return }
        await MainActor.run {
            AppModel.shared.snooze(key: key)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}

enum PersistenceSmoke {
    @MainActor
    static func runAndExit() -> Never {
        do {
            let schema = Schema([
                PreferenceRecord.self,
                SyncRecord.self,
                ContributionDayRecord.self,
                ActivityRecord.self,
                StudySessionRecord.self,
                DocumentRecord.self
            ])
            let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            let container = try ModelContainer(for: schema, configurations: [configuration])
            let store = LocalStore(context: container.mainContext)
            var preferences = UserPreferences.default
            preferences.dailyCommitTarget = 4
            preferences.onboardingCompleted = true
            try store.save(preferences: preferences)
            let session = StudySession.start(at: Date(timeIntervalSince1970: 1_700_000_000), trackName: "Python Engineering")
            try store.save(session: session)
            let loaded = try store.load()
            guard loaded.preferences.dailyCommitTarget == 4,
                  loaded.preferences.onboardingCompleted,
                  loaded.sessions.first?.trackName == "Python Engineering" else {
                fputs("persistence-failed mismatch\n", stderr)
                exit(1)
            }
            fputs("persistence-ok\n", stdout)
            exit(0)
        } catch {
            fputs("persistence-failed\n", stderr)
            exit(1)
        }
    }
}

enum KeychainSmoke {
    static func runAndExit() -> Never {
        let store = KeychainCredentialStore(service: "com.devmomentum.tests")
        defer { try? store.deleteToken() }
        do {
            try store.saveToken("devmomentum-test-token")
            let loaded = try store.loadToken()
            try store.deleteToken()
            guard loaded == "devmomentum-test-token" else {
                fputs("keychain-failed mismatch\n", stderr)
                exit(1)
            }
            fputs("keychain-ok\n", stdout)
            exit(0)
        } catch {
            fputs("keychain-failed\n", stderr)
            exit(1)
        }
    }
}

enum StartupTrace {
    private static let origin = ContinuousClock().now
    private nonisolated(unsafe) static var lines: [String] = []

    static func mark(_ name: String) {
        let duration = origin.duration(to: .now)
        let milliseconds = Double(duration.components.seconds) * 1000
            + Double(duration.components.attoseconds) / 1_000_000_000_000_000
        lines.append(String(format: "%@ %.3f", name, milliseconds))
        flush()
    }

    static func flush() {
        guard let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("DevMomentum", isDirectory: true) else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let payload = lines.joined(separator: "\n") + "\n"
        try? Data(payload.utf8).write(to: folder.appendingPathComponent("startup-trace.txt"))
    }
}

@MainActor
enum LaunchMetrics {
    static var appInit: ContinuousClock.Instant?
    private static var recorded = false

    static func markAppInit() {
        if appInit == nil {
            appInit = .now
        }
        StartupTrace.mark("app-init")
    }

    static func recordFirstFrame() {
        guard !recorded else { return }
        recorded = true
        guard let appInit else { return }
        let duration = appInit.duration(to: .now)
        let milliseconds = Double(duration.components.seconds) * 1000
            + Double(duration.components.attoseconds) / 1_000_000_000_000_000
        guard let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("DevMomentum", isDirectory: true) else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let payload = #"{"timeToFirstViewMilliseconds":\#(milliseconds)}"#
        try? Data(payload.utf8).write(to: folder.appendingPathComponent("launch-metrics.json"))
        StartupTrace.mark("first-view")
    }
}

@main
struct DevMomentumApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    private var model: AppModel { AppModel.shared }

    init() {
        LaunchMetrics.markAppInit()
        if CommandLine.arguments.contains("--keychain-smoke") {
            KeychainSmoke.runAndExit()
        }
        if CommandLine.arguments.contains("--persistence-smoke") {
            MainActor.assumeIsolated {
                PersistenceSmoke.runAndExit()
            }
        }
    }

    var body: some Scene {
        WindowGroup(id: "dashboard") {
            RootView()
                .environment(model)
        }
        .defaultSize(width: 1180, height: 780)
        .commands {
            CommandGroup(after: .toolbar) {
                Button("Refresh GitHub") {
                    model.refresh()
                }
                .keyboardShortcut("r")
                .disabled(!model.tokenConnected || model.isSyncing)
            }
        }

        MenuBarExtra {
            MenuBarView()
                .environment(model)
        } label: {
            MenuBarLabel()
                .environment(model)
        }
        .menuBarExtraStyle(.window)
    }
}
