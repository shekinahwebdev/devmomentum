import Foundation
import DevMomentumCore

extension AppModel {
    var primaryLearningTrack: LearningTrack? {
        LearningNavigation.primaryTrack(in: tracks)
    }

    var independentStudySessions: [StudySession] {
        sessions.filter { LearningNavigation.isIndependentStudy($0, tracks: tracks) }
    }

    var structuredSessions: [StudySession] {
        sessions.filter { !LearningNavigation.isIndependentStudy($0, tracks: tracks) }
    }

    func setPrimaryFocus(trackID: UUID) {
        tracks = tracks.map { track in
            var copy = track
            copy.isPrimaryFocus = track.id == trackID
            if track.id == trackID, copy.status == .upcoming { copy.status = .active }
            return copy
        }
        saveTracks()
    }

    func updateTrackStatus(_ id: UUID, status: LearningTrackStatus) {
        guard let index = tracks.firstIndex(where: { $0.id == id }) else { return }
        tracks[index].status = status
        if status == .archived || status == .completed {
            tracks[index].isPrimaryFocus = false
        }
        saveTracks()
    }

    func trackDeletionSummary(_ id: UUID) -> TrackDeletionSummary? {
        guard let track = tracks.first(where: { $0.id == id }) else { return nil }
        return TrackDeletionSummary(
            moduleCount: Set(track.topics.map(\.moduleName)).count,
            topicCount: track.topics.count,
            sessionCount: sessions.filter { $0.trackID == id || $0.trackName == track.name }.count,
            exerciseCount: LearningMath.allExercises(track).count,
            resourceCount: track.resources.count + track.topics.reduce(0) { $0 + $1.resources.count }
        )
    }

    func deleteTrack(_ id: UUID, mode: TrackDeletionMode) {
        guard let track = tracks.first(where: { $0.id == id }) else { return }
        switch mode {
        case .archive:
            updateTrackStatus(id, status: .archived)
        case .deleteKeepSessions:
            tracks.removeAll { $0.id == id }
            saveTracks()
        case .deleteAll:
            let sessionIDs = sessions.filter { $0.trackID == id || $0.trackName == track.name }.map(\.id)
            tracks.removeAll { $0.id == id }
            saveTracks()
            for sessionID in sessionIDs {
                sessions.removeAll { $0.id == sessionID }
                try? store?.deleteSession(id: sessionID)
            }
        }
    }

    func startSession(
        track: LearningTrack,
        topic: LearningTopic?,
        projectID: UUID? = nil,
        objective: String = "",
        plannedDuration: TimeInterval? = nil
    ) {
        startSession(
            track: track.name,
            topic: topic?.name ?? "",
            projectID: projectID,
            objective: objective,
            plannedDuration: plannedDuration,
            trackID: track.id,
            topicID: topic?.id
        )
    }

    func startSession(
        track: String,
        topic: String = "",
        projectID: UUID? = nil,
        objective: String = "",
        plannedDuration: TimeInterval? = nil,
        trackID: UUID? = nil,
        topicID: UUID? = nil
    ) {
        guard activeSession == nil else { return }
        let now = Date()
        var session = StudySession.start(at: now, trackName: track)
        session.topicName = topic.trimmingCharacters(in: .whitespacesAndNewlines)
        session.projectID = projectID
        session.objective = objective.trimmingCharacters(in: .whitespacesAndNewlines)
        session.plannedDuration = plannedDuration
        session.trackID = trackID
        session.topicID = topicID
        if let plannedDuration {
            session.plannedEndAt = now.addingTimeInterval(plannedDuration)
        }
        sessions.insert(session, at: 0)
        try? store?.save(session: session)
        focusDurationNotice = nil
        NotificationSoundPlayer.shared.playInApp(.focusStart, preferences: preferences.sounds)
    }

    func completeSession(reflection: SessionReflection) {
        guard let current = activeSession else { return }
        let completed = current.completing(at: Date(), reflection: reflection)
        replace(completed)
        focusDurationNotice = nil
        applyReflection(reflection, to: completed)
        if let projectID = current.projectID {
            var note = current.objective
            if !reflection.learned.isEmpty { note = note.isEmpty ? reflection.learned : "\(note)\n\(reflection.learned)" }
            recordActivity(
                projectID: projectID,
                note: note.isEmpty ? "Focus session on \(current.trackName)" : note,
                kind: .learning,
                on: localToday
            )
        }
        NotificationSoundPlayer.shared.playInApp(preferences.sounds.focusCompletion, preferences: preferences.sounds)
    }

    func completeSession(learned: String, challenges: String) {
        completeSession(reflection: SessionReflection(learned: learned, difficulties: challenges))
    }

    private func applyReflection(_ reflection: SessionReflection, to session: StudySession) {
        guard let trackID = session.trackID ?? tracks.first(where: { $0.name == session.trackName })?.id,
              let index = tracks.firstIndex(where: { $0.id == trackID }) else { return }
        var track = tracks[index]
        guard let topicID = session.topicID ?? track.topics.first(where: { $0.name == session.topicName })?.id,
              let topicIndex = track.topics.firstIndex(where: { $0.id == topicID }) else { return }
        if let standing = reflection.topicStanding {
            track.topics[topicIndex].standing = standing
            if standing == .completed || standing == .current {
                track.currentTopicID = topicID
            }
        }
        track.topics[topicIndex].lastConfidence = reflection.confidence
        for exerciseID in reflection.completedExerciseIDs {
            if let exerciseIndex = track.topics[topicIndex].exercises.firstIndex(where: { $0.id == exerciseID }) {
                track.topics[topicIndex].exercises[exerciseIndex].isComplete = true
                track.topics[topicIndex].exercises[exerciseIndex].completedOn = localToday
            }
        }
        if reflection.confidence <= 2 {
            track.topics[topicIndex].standing = .revision
        }
        tracks[index] = track
        saveTracks()
    }

    func updateSession(_ session: StudySession) {
        guard let index = sessions.firstIndex(where: { $0.id == session.id }) else { return }
        sessions[index] = session
        try? store?.save(session: session)
        if session.state == .completed,
           let trackID = session.trackID ?? tracks.first(where: { $0.name == session.trackName })?.id,
           tracks.contains(where: { $0.id == trackID }) {
            _ = trackID
        }
    }

    func deleteSession(_ id: UUID) {
        sessions.removeAll { $0.id == id }
        try? store?.deleteSession(id: id)
    }

    func convertIndependentSessionToTrack(_ sessionID: UUID, trackName: String) {
        guard let index = sessions.firstIndex(where: { $0.id == sessionID }) else { return }
        let name = trackName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !tracks.contains(where: { $0.name == name }) else { return }
        let track = LearningTrack(name: name, start: localToday, status: .active)
        tracks.append(track)
        saveTracks()
        sessions[index].trackID = track.id
        sessions[index].trackName = name
        sessions[index].sessionLabel = ""
        try? store?.save(session: sessions[index])
    }

    func todayStudyPlan() -> [(LearningTrack, LearningTopic, [LearningExercise])] {
        guard let primary = primaryLearningTrack else { return [] }
        guard let topic = LearningMath.currentTopic(primary) else { return [] }
        let pending = LearningCurriculum.pendingExercises(in: primary, topic: topic)
        return [(primary, topic, pending)]
    }
}