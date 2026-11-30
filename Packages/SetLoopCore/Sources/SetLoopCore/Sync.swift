import CryptoKit
import Foundation

/// iCloud sync rules that don't depend on the store (TECH T13).
///
/// CloudKit has no unique constraints and no "import finished" signal, so every device seeds its own
/// example timers and copies meet after sync. Copies share a stable ID and are merged by `Sync.keeper`,
/// which looks only at synced values: every device keeps the same row and deletes the same others.
public enum Sync {
    /// One row as the merge sees it.
    public struct Candidate: Sendable, Equatable {
        public var updatedAt: Date
        public var createdAt: Date
        public var sortIndex: Int
        public var name: String
        public var definitionData: Data

        public init(updatedAt: Date, createdAt: Date, sortIndex: Int, name: String, definitionData: Data) {
            self.updatedAt = updatedAt
            self.createdAt = createdAt
            self.sortIndex = sortIndex
            self.name = name
            self.definitionData = definitionData
        }
    }

    /// Index of the copy to keep: the latest edit wins; ties go to the oldest copy, then to fixed
    /// tie-breakers so that two devices never keep different rows (and delete both).
    public static func keeper(_ copies: [Candidate]) -> Int? {
        copies.indices.max { a, b in isBefore(copies[a], copies[b]) }
    }

    /// `true` when `a` loses to `b`.
    private static func isBefore(_ a: Candidate, _ b: Candidate) -> Bool {
        if a.updatedAt != b.updatedAt { return a.updatedAt < b.updatedAt }
        if a.createdAt != b.createdAt { return a.createdAt > b.createdAt }
        if a.sortIndex != b.sortIndex { return a.sortIndex > b.sortIndex }
        if a.name != b.name { return a.name > b.name }
        return a.definitionData.lexicographicallyPrecedes(b.definitionData)
    }

    /// How many of the oldest history records to remove after an import (SPEC D10 limit).
    public static func historyExcess(count: Int, limit: Int = Limits.maxHistoryRecords) -> Int {
        max(0, count - limit)
    }

    /// `updatedAt` of a freshly seeded example: older than any real edit, so an edited copy from
    /// another device always wins over an untouched one.
    public static let seededDate = Date(timeIntervalSince1970: 1_767_225_600) // 2026-01-01

    /// Name-based UUID (version 5, SHA-1) — the same on every device for the same name.
    public static func stableID(_ name: String) -> UUID {
        // Namespace: a fixed random UUID for SetLoop.
        let namespace = UUID(uuidString: "6C1F3E0A-8B52-4C2B-9E7D-3A5F0B1D2C44")!
        var bytes = withUnsafeBytes(of: namespace.uuid) { Array($0) }
        bytes += Array(name.utf8)
        var hash = Array(Insecure.SHA1.hash(data: bytes)).prefix(16).map { $0 }
        hash[6] = (hash[6] & 0x0F) | 0x50
        hash[8] = (hash[8] & 0x3F) | 0x80
        return UUID(uuid: (hash[0], hash[1], hash[2], hash[3], hash[4], hash[5], hash[6], hash[7],
                           hash[8], hash[9], hash[10], hash[11], hash[12], hash[13], hash[14], hash[15]))
    }
}

extension Presets {
    /// Keys of every example, in seeding order.
    public static let keys = ["tabata", "simpleInterval", "twoBlocks"]

    /// Stable timer ID of an example, shared by every device.
    public static func stableID(key: String) -> UUID {
        Sync.stableID("preset." + key)
    }

    /// Key of the example with this stable ID; `nil` for any other timer.
    public static func key(forID id: UUID) -> String? {
        keys.first { stableID(key: $0) == id }
    }

    /// Key of the example this timer still is, untouched: same name and same steps as the example,
    /// in any language. `canonical` maps a default name in any bundled language to its English key.
    public static func untouchedKey(name: String, definition: TimerDefinition,
                                    canonical: (String) -> String) -> String? {
        let english = Names(prepare: "Prepare", work: "Work", rest: "Rest",
                            restBetweenSets: "Rest between sets", tabata: "Tabata 20/10",
                            simpleInterval: "Simple interval", twoBlocks: "Your example")
        let shape = definition.shape(canonical: canonical)
        let timerName = canonical(name)
        return all(english).first { preset in
            preset.name == timerName && preset.definition.shape(canonical: { $0 }) == shape
        }?.key
    }
}

extension TimerDefinition {
    /// The structure without step and block IDs, step names mapped through `canonical`.
    /// Two timers with the same shape run the same way.
    public func shape(canonical: (String) -> String) -> String {
        func step(_ s: Step?) -> String {
            guard let s else { return "-" }
            return "\(canonical(s.name))|\(s.duration)|\(s.type.rawValue)"
        }
        let blockText = blocks.map { block in
            "\(block.repeats)[" + block.steps.map { step($0) }.joined(separator: ";") + "]"
        }.joined(separator: ",")
        return [step(prepare), blockText, "\(sets)", step(restBetweenSets), step(cooldown),
                "\(skipLastRest)"].joined(separator: "/")
    }
}
