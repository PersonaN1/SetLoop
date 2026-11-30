import CoreData
import Foundation
import SetLoopCore
import SwiftData

/// Cleanup after iCloud brings in rows from other devices (TECH T13): merges copies of the same timer,
/// gives untouched examples from 1.0–1.1 their stable IDs, trims history to the limit.
/// Runs at launch, when the app becomes active and after every import.
@MainActor
enum SyncMaintenance {
    static func run(_ context: ModelContext) {
        adoptStableExampleIDs(context)
        ExampleDeletions.scanOnce(context)
        mergeTimerCopies(context)
        removeDeletedExamples(context)
        trimHistory(context)
        if context.hasChanges { context.saveOrReport() }
    }

    /// Examples seeded before 1.2 got random IDs. While they are untouched, switch them to the stable
    /// ID so that they merge with the copies from other devices.
    private static func adoptStableExampleIDs(_ context: ModelContext) {
        guard let timers = try? context.fetch(FetchDescriptor<SavedTimer>()) else { return }
        let canonical = DefaultNames.canonical()
        for timer in timers {
            guard let key = Presets.untouchedKey(name: timer.name, definition: timer.definition,
                                                 canonical: { canonical[$0] ?? $0 }) else { continue }
            let id = Presets.stableID(key: key)
            guard timer.id != id else { continue }
            timer.id = id
            // An untouched example loses to any real edit made on another device.
            timer.updatedAt = Sync.seededDate
        }
    }

    private static func mergeTimerCopies(_ context: ModelContext) {
        guard let timers = try? context.fetch(FetchDescriptor<SavedTimer>()) else { return }
        for copies in Dictionary(grouping: timers, by: \.id).values where copies.count > 1 {
            let candidates = copies.map {
                Sync.Candidate(updatedAt: $0.updatedAt, createdAt: $0.createdAt, sortIndex: $0.sortIndex,
                               name: $0.name, definitionData: $0.definitionData)
            }
            guard let keep = Sync.keeper(candidates) else { continue }
            for (index, copy) in copies.enumerated() where index != keep { context.delete(copy) }
        }
    }

    /// An example the user deleted on any device must not come back from a fresh install elsewhere:
    /// untouched copies of it go. A copy someone edited stays — that is the user's own timer now.
    private static func removeDeletedExamples(_ context: ModelContext) {
        let deleted = ExampleDeletions.keys
        guard !deleted.isEmpty, let timers = try? context.fetch(FetchDescriptor<SavedTimer>()) else { return }
        let canonical = DefaultNames.canonical()
        for timer in timers {
            guard let key = Presets.key(forID: timer.id), deleted.contains(key),
                  Presets.untouchedKey(name: timer.name, definition: timer.definition,
                                       canonical: { canonical[$0] ?? $0 }) == key else { continue }
            context.delete(timer)
        }
    }

    /// Two devices can bring history over the limit together; the oldest records go, as on save.
    private static func trimHistory(_ context: ModelContext) {
        let count = (try? context.fetchCount(FetchDescriptor<WorkoutRecord>())) ?? 0
        let excess = Sync.historyExcess(count: count)
        guard excess > 0 else { return }
        WorkoutRecord.removeOldest(excess, in: context)
    }
}

/// Listens for iCloud imports and runs `SyncMaintenance` once they settle.
@MainActor
final class SyncObserver {
    private let container: ModelContainer
    private var pending: Task<Void, Never>?
    private var tokens: [any NSObjectProtocol] = []

    init(container: ModelContainer) {
        self.container = container
        let center = NotificationCenter.default
        // The key-value store brings deleted examples (`ExampleDeletions`).
        for name in [Notification.Name.NSPersistentStoreRemoteChange,
                     NSPersistentCloudKitContainer.eventChangedNotification,
                     NSUbiquitousKeyValueStore.didChangeExternallyNotification] {
            tokens.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.schedule() }
            })
        }
    }

    /// Imports come in bursts; wait for a quiet moment.
    func schedule() {
        pending?.cancel()
        pending = Task { [container] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            SyncMaintenance.run(container.mainContext)
        }
    }
}

/// Examples the user deleted, by `Presets.Preset.key`, kept in the iCloud key-value store so that
/// every device of the account knows them (SPEC D13). Only grows: deleting is a one-way choice.
@MainActor
enum ExampleDeletions {
    private static let cloudKey = "deletedExamples"
    private static let scannedKey = "deletedExamplesScanned.1"
    /// Set at launch before seeding: this device already had examples from an earlier version.
    static var hadExamplesBefore = false

    static var keys: Set<String> {
        Set(NSUbiquitousKeyValueStore.default.array(forKey: cloudKey) as? [String] ?? [])
    }

    /// Call before deleting a timer.
    static func noteDeleted(_ timer: SavedTimer) {
        guard let key = Presets.key(forID: timer.id) else { return }
        add([key])
    }

    /// Once per device: examples a 1.0–1.1 user already deleted are missing from the store.
    static func scanOnce(_ context: ModelContext) {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: scannedKey) else { return }
        defaults.set(true, forKey: scannedKey)
        guard hadExamplesBefore, let timers = try? context.fetch(FetchDescriptor<SavedTimer>()) else { return }
        let present = Set(timers.compactMap { Presets.key(forID: $0.id) })
        let missing = Set(Presets.keys).subtracting(present)
        if !missing.isEmpty { add(missing) }
    }

    private static func add(_ new: Set<String>) {
        let store = NSUbiquitousKeyValueStore.default
        let all = keys.union(new)
        store.set(all.sorted(), forKey: cloudKey)
    }
}
