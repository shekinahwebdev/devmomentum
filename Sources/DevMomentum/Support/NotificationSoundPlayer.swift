import AVFoundation
import AppKit
import DevMomentumCore
import UserNotifications

@MainActor
final class NotificationSoundPlayer {
    static let shared = NotificationSoundPlayer()

  private var player: AVAudioPlayer?

    private init() {}

    func playInApp(_ asset: SoundAsset, preferences: SoundPreferences) {
        guard preferences.inAppSoundsEnabled else { return }
        guard asset != .silent, asset != .systemDefault else { return }
        guard let fileName = asset.fileName else { return }
        guard let url = bundleSoundURL(fileName) else { return }
        do {
            player = try AVAudioPlayer(contentsOf: url)
            player?.volume = Float(preferences.inAppVolume)
            player?.prepareToPlay()
            player?.play()
        } catch {
            NSSound.beep()
        }
    }

    func preview(_ asset: SoundAsset, preferences: SoundPreferences, asNotification: Bool) {
        if asNotification {
            previewNotification(asset, preferences: preferences)
        } else {
            playInApp(asset, preferences: preferences)
        }
    }

    func previewNotification(_ asset: SoundAsset, preferences: SoundPreferences) {
        guard preferences.notificationSoundsEnabled else { return }
        guard asset != .silent else { return }
        let content = UNMutableNotificationContent()
        content.title = "DevMomentum"
        content.body = "Sound preview."
        content.sound = notificationSound(for: asset, preferences: preferences)
        let request = UNNotificationRequest(identifier: "devmomentum.sound-preview.\(UUID().uuidString)", content: content, trigger: nil)
        Task {
            try? await UNUserNotificationCenter.current().add(request)
        }
    }

    func notificationSound(for asset: SoundAsset, preferences: SoundPreferences) -> UNNotificationSound? {
        guard preferences.notificationSoundsEnabled else { return nil }
        switch asset {
        case .silent:
            return nil
        case .systemDefault:
            return .default
        default:
            guard let fileName = asset.fileName else { return .default }
            return UNNotificationSound(named: UNNotificationSoundName(rawValue: fileName))
        }
    }

    func notificationSound(for notice: DueNotice, preferences: SoundPreferences) -> UNNotificationSound? {
        let mapped = SoundAsset.forNotice(notice.kind)
        let selected: SoundAsset
        switch notice.kind {
        case .goalAchieved:
            selected = preferences.achievement
        case .commitTarget, .syncUnavailable, .learning:
            selected = preferences.reminder
        case .projectInactive, .deadline, .challenge:
            selected = mapped
        }
        if selected == .systemDefault { return notificationSound(for: mapped, preferences: preferences) }
        return notificationSound(for: selected, preferences: preferences)
    }

    private func bundleSoundURL(_ fileName: String) -> URL? {
        if let url = Bundle.main.url(forResource: fileName, withExtension: nil, subdirectory: "Sounds") {
            return url
        }
        return Bundle.main.url(forResource: (fileName as NSString).deletingPathExtension, withExtension: (fileName as NSString).pathExtension)
    }
}