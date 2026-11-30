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
        mergeTimerCopies(context)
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
        for name in [Notification.Name.NSPersistentStoreRemoteChange,
                     NSPersistentCloudKitContainer.eventChangedNotification] {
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
