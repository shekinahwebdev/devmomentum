import Foundation

public enum SoundAsset: String, Codable, CaseIterable, Sendable, Identifiable {
    public var id: String { rawValue }
    case systemDefault
    case silent
    case focusStart
    case focusComplete
    case reminder
    case learning
    case achievement
    case milestone
    case weeklyReview

    public var title: String {
        switch self {
        case .systemDefault: return "System default"
        case .silent: return "Silent"
        case .focusStart: return "Focus start"
        case .focusComplete: return "Focus complete"
        case .reminder: return "Reminder"
        case .learning: return "Learning"
        case .achievement: return "Achievement"
        case .milestone: return "Milestone"
        case .weeklyReview: return "Weekly review"
        }
    }

    public var fileName: String? {
        switch self {
        case .systemDefault, .silent: return nil
        case .focusStart: return "focus-start.caf"
        case .focusComplete: return "focus-complete.caf"
        case .reminder: return "reminder.caf"
        case .learning: return "learning.caf"
        case .achievement: return "achievement.caf"
        case .milestone: return "milestone.caf"
        case .weeklyReview: return "weekly-review.caf"
        }
    }

    public static func forNotice(_ kind: NoticeKind) -> SoundAsset {
        switch kind {
        case .commitTarget, .syncUnavailable:
            return .reminder
        case .learning:
            return .learning
        case .projectInactive, .deadline:
            return .milestone
        case .goalAchieved:
            return .achievement
        case .challenge:
            return .weeklyReview
        }
    }
}

public struct SoundPreferences: Codable, Equatable, Sendable {
    public var notificationSoundsEnabled: Bool
    public var inAppSoundsEnabled: Bool
    public var inAppVolume: Double
    public var focusCompletion: SoundAsset
    public var reminder: SoundAsset
    public var achievement: SoundAsset

    public init(
        notificationSoundsEnabled: Bool = true,
        inAppSoundsEnabled: Bool = true,
        inAppVolume: Double = 0.65,
        focusCompletion: SoundAsset = .focusComplete,
        reminder: SoundAsset = .reminder,
        achievement: SoundAsset = .achievement
    ) {
        self.notificationSoundsEnabled = notificationSoundsEnabled
        self.inAppSoundsEnabled = inAppSoundsEnabled
        self.inAppVolume = min(max(inAppVolume, 0), 1)
        self.focusCompletion = focusCompletion
        self.reminder = reminder
        self.achievement = achievement
    }

    public static let `default` = SoundPreferences()
}