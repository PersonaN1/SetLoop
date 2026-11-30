import Foundation
import Observation
import SetLoopCore
import SwiftUI

/// User preferences from the Settings tab (SPEC D22), kept in UserDefaults and mirrored to the
/// iCloud key-value store so that every device of the user has the same settings (TECH T13).
@MainActor
@Observable
final class AppSettings {
    enum Theme: String, CaseIterable {
        case system, light, dark

        var colorScheme: ColorScheme? {
            switch self {
            case .system: nil
            case .light: .light
            case .dark: .dark
            }
        }
    }

    // Workout
    var pauseOnInterruption: Bool { didSet { store(pauseOnInterruption, forKey: Key.pauseOnInterruption) } }
    var showOnLockScreen: Bool { didSet { store(showOnLockScreen, forKey: Key.showOnLockScreen) } }
    var keepScreenOn: Bool { didSet { store(keepScreenOn, forKey: Key.keepScreenOn) } }

    // Sound and haptics
    var vibration: Bool { didSet { store(vibration, forKey: Key.vibration) } }
    var voicePrompts: Bool { didSet { store(voicePrompts, forKey: Key.voicePrompts) } }
    var ignoreSilentMode: Bool { didSet { store(ignoreSilentMode, forKey: Key.ignoreSilentMode) } }
    /// `nil` is "Off".
    var soundSet: SoundSet? { didSet { store(soundSet?.rawValue ?? Self.off, forKey: Key.soundSet) } }

    // Appearance
    var theme: Theme { didSet { store(theme.rawValue, forKey: Key.theme) } }
    var stepColors: StepColors {
        didSet { store(try? JSONEncoder().encode(stepColors), forKey: Key.stepColors) }
    }

    private let defaults: UserDefaults
    /// `nil` in tests and previews. Without iCloud the store simply keeps nothing.
    private let cloud: NSUbiquitousKeyValueStore?
    private var applyingCloud = false

    init(defaults: UserDefaults = .standard, cloud: NSUbiquitousKeyValueStore? = nil) {
        self.defaults = defaults
        self.cloud = cloud
        // Defaults from SPEC D5–D7.
        defaults.register(defaults: [
            Key.pauseOnInterruption: true,
            Key.showOnLockScreen: true,
            Key.keepScreenOn: true,
            Key.vibration: true,
            Key.voicePrompts: false,
            Key.ignoreSilentMode: true,
            Key.soundSet: SoundSet.glass.rawValue,
        ])
        pauseOnInterruption = defaults.bool(forKey: Key.pauseOnInterruption)
        showOnLockScreen = defaults.bool(forKey: Key.showOnLockScreen)
        keepScreenOn = defaults.bool(forKey: Key.keepScreenOn)
        vibration = defaults.bool(forKey: Key.vibration)
        voicePrompts = defaults.bool(forKey: Key.voicePrompts)
        ignoreSilentMode = defaults.bool(forKey: Key.ignoreSilentMode)
        // A set that no longer exists falls back to the default rather than to Off.
        let storedSet = defaults.string(forKey: Key.soundSet)
        soundSet = storedSet == Self.off ? nil : storedSet.flatMap(SoundSet.init) ?? .glass
        theme = defaults.string(forKey: Key.theme).flatMap(Theme.init) ?? .system
        stepColors = defaults.data(forKey: Key.stepColors)
            .flatMap { try? JSONDecoder().decode(StepColors.self, from: $0) } ?? .default
        if let cloud { startCloudSync(cloud) }
    }

    private func store(_ value: Any?, forKey key: String) {
        defaults.set(value, forKey: key)
        // A value that just came from iCloud is not sent back.
        if !applyingCloud { cloud?.set(value, forKey: key) }
    }

    private func startCloudSync(_ cloud: NSUbiquitousKeyValueStore) {
        NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: cloud, queue: .main
        ) { [weak self] note in
            let keys = note.userInfo?[NSUbiquitousKeyValueStoreChangedKeysKey] as? [String] ?? Key.all
            MainActor.assumeIsolated { self?.applyCloud(keys) }
        }
        cloud.synchronize()
        // First launch with sync: settings already in iCloud win; otherwise this device's go up.
        if Key.all.contains(where: { cloud.object(forKey: $0) != nil }) {
            applyCloud(Key.all)
        } else {
            for key in Key.all { cloud.set(defaults.object(forKey: key), forKey: key) }
        }
    }

    private func applyCloud(_ keys: [String]) {
        guard let cloud else { return }
        applyingCloud = true
        defer { applyingCloud = false }
        for key in keys {
            let value = cloud.object(forKey: key)
            switch key {
            case Key.pauseOnInterruption: if let v = value as? Bool { pauseOnInterruption = v }
            case Key.showOnLockScreen: if let v = value as? Bool { showOnLockScreen = v }
            case Key.keepScreenOn: if let v = value as? Bool { keepScreenOn = v }
            case Key.vibration: if let v = value as? Bool { vibration = v }
            case Key.voicePrompts: if let v = value as? Bool { voicePrompts = v }
            case Key.ignoreSilentMode: if let v = value as? Bool { ignoreSilentMode = v }
            case Key.soundSet:
                if let v = value as? String { soundSet = v == Self.off ? nil : SoundSet(rawValue: v) ?? .glass }
            case Key.theme: if let v = (value as? String).flatMap(Theme.init) { theme = v }
            case Key.stepColors:
                if let v = (value as? Data).flatMap({ try? JSONDecoder().decode(StepColors.self, from: $0) }) {
                    stepColors = v
                }
            default: break
            }
        }
    }

    private static let off = "off"

    private enum Key {
        static let pauseOnInterruption = "pauseOnInterruption"
        static let showOnLockScreen = "showOnLockScreen"
        static let keepScreenOn = "keepScreenOn"
        static let vibration = "vibration"
        static let voicePrompts = "voicePrompts"
        static let ignoreSilentMode = "ignoreSilentMode"
        static let soundSet = "soundSet"
        static let theme = "theme"
        static let stepColors = "stepColors"

        static let all = [pauseOnInterruption, showOnLockScreen, keepScreenOn, vibration, voicePrompts,
                          ignoreSilentMode, soundSet, theme, stepColors]
    }
}
