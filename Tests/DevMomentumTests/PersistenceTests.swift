import Foundation
import SwiftData
import Testing
@testable import DevMomentum
import DevMomentumCore

@MainActor
struct PersistenceMigrationTests {
    @Test func expandedSchemaKeepsExistingPreferencesAndStoresAProject() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("DevMomentum.store")
        let original = Schema([
            PreferenceRecord.self,
            SyncRecord.self,
            ContributionDayRecord.self,
            ActivityRecord.self,
            StudySessionRecord.self
        ])
        let first = try ModelContainer(for: original, configurations: [ModelConfiguration(schema: original, url: url)])
        let store = LocalStore(context: first.mainContext)
        var preferences = UserPreferences.default
        preferences.dailyCommitTarget = 4
        try store.save(preferences: preferences)
        let session = StudySession.start(at: Date(timeIntervalSince1970: 1_700_000_000), trackName: "Python Engineering")
        try store.save(session: session)

        let expanded = Schema([
            PreferenceRecord.self,
            SyncRecord.self,
            ContributionDayRecord.self,
            ActivityRecord.self,
            StudySessionRecord.self,
            DocumentRecord.self
        ])
        let second = try ModelContainer(for: expanded, configurations: [ModelConfiguration(schema: expanded, url: url)])
        let reopened = LocalStore(context: second.mainContext)
        let loaded = try reopened.load()
        #expect(loaded.preferences.dailyCommitTarget == 4)
        #expect(loaded.sessions.first?.trackName == "Python Engineering")
        #expect(loaded.projects.isEmpty)
        let project = EngineeringProject(name: "ResourceGuard", start: DateKey(raw: "2026-12-01")!)
        try reopened.save(projects: [project])
        let again = try reopened.load()
        #expect(again.projects.map(\.name) == ["ResourceGuard"])
        #expect(again.preferences.dailyCommitTarget == 4)
    }
}
