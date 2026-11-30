import Foundation
import Testing
@testable import SetLoopCore

@Suite struct SyncTests {
    private func candidate(updated: TimeInterval, created: TimeInterval, sort: Int = 0,
                           name: String = "A", data: Data = Data([1])) -> Sync.Candidate {
        Sync.Candidate(updatedAt: Date(timeIntervalSince1970: updated),
                       createdAt: Date(timeIntervalSince1970: created),
                       sortIndex: sort, name: name, definitionData: data)
    }

    @Test func latestEditWins() {
        let copies = [candidate(updated: 10, created: 1), candidate(updated: 20, created: 5)]
        #expect(Sync.keeper(copies) == 1)
    }

    @Test func oldestCopyWinsOnSameEdit() {
        let copies = [candidate(updated: 10, created: 5), candidate(updated: 10, created: 1)]
        #expect(Sync.keeper(copies) == 1)
    }

    /// Two devices see the copies in different orders but must keep the same one.
    @Test func keeperDoesNotDependOnOrder() {
        let a = candidate(updated: 10, created: 1, sort: 2, name: "B", data: Data([2]))
        let b = candidate(updated: 10, created: 1, sort: 2, name: "B", data: Data([1]))
        let c = candidate(updated: 10, created: 1, sort: 1, name: "B", data: Data([3]))
        let orders = [[a, b, c], [c, b, a], [b, a, c], [c, a, b]]
        let kept = orders.map { order in order[Sync.keeper(order)!] }
        #expect(Set(kept.map(\.definitionData)).count == 1)
        #expect(kept[0] == c)
    }

    @Test func noCopiesNoKeeper() {
        #expect(Sync.keeper([]) == nil)
    }

    @Test func historyExcess() {
        #expect(Sync.historyExcess(count: 2999) == 0)
        #expect(Sync.historyExcess(count: 3000) == 0)
        #expect(Sync.historyExcess(count: 3012) == 12)
    }

    @Test func stableIDIsStableAndDistinct() {
        #expect(Presets.stableID(key: "tabata") == Presets.stableID(key: "tabata"))
        #expect(Presets.stableID(key: "tabata") != Presets.stableID(key: "twoBlocks"))
        let text = Presets.stableID(key: "tabata").uuidString
        #expect(Array(text)[14] == "5") // version 5
    }

    @Test func keysMatchPresetsAndIDs() {
        let names = Presets.Names(prepare: "P", work: "W", rest: "R", restBetweenSets: "RB",
                                  tabata: "T", simpleInterval: "S", twoBlocks: "Y")
        #expect(Presets.all(names).map(\.key) == Presets.keys)
        for key in Presets.keys { #expect(Presets.key(forID: Presets.stableID(key: key)) == key) }
        #expect(Presets.key(forID: UUID()) == nil)
    }

    private static let russian: [String: String] = [
        "Подготовка": "Prepare", "Работа": "Work", "Отдых": "Rest",
        "Отдых между сетами": "Rest between sets", "Табата 20/10": "Tabata 20/10",
    ]

    private func names(_ map: [String: String]) -> Presets.Names {
        let back = Dictionary(uniqueKeysWithValues: map.map { ($1, $0) })
        func n(_ key: String) -> String { back[key] ?? key }
        return Presets.Names(prepare: n("Prepare"), work: n("Work"), rest: n("Rest"),
                             restBetweenSets: n("Rest between sets"), tabata: n("Tabata 20/10"),
                             simpleInterval: n("Simple interval"), twoBlocks: n("Your example"))
    }

    @Test func recognisesUntouchedExampleInAnyLanguage() {
        for preset in Presets.all(names(Self.russian)) {
            let key = Presets.untouchedKey(name: preset.name, definition: preset.definition,
                                           canonical: { Self.russian[$0] ?? $0 })
            #expect(key == preset.key)
        }
    }

    @Test func editedExampleIsNotUntouched() {
        var tabata = Presets.all(names([:]))[0]
        tabata.definition.blocks[0].repeats = 9
        #expect(Presets.untouchedKey(name: tabata.name, definition: tabata.definition,
                                     canonical: { $0 }) == nil)
        let renamed = Presets.all(names([:]))[0]
        #expect(Presets.untouchedKey(name: "My Tabata", definition: renamed.definition,
                                     canonical: { $0 }) == nil)
    }
}
