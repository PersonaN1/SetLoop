import SetLoopCore
import SwiftData
import SwiftUI

@main
struct SetLoopApp: App {
    @State private var settings = AppModel.settings
    @State private var workout = AppModel.workout
    @Environment(\.scenePhase) private var scenePhase

    init() {
        TipsSetup.configure()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(settings)
                .environment(workout)
                .preferredColorScheme(settings.theme.colorScheme)
        }
        .modelContainer(AppModel.container)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { AppModel.syncObserver.schedule() }
        }
    }
}

/// App-wide objects, created once: SwiftUI may build the App more than once, and an App Intent
/// may run before the App is built at all.
@MainActor
enum AppModel {
    static let settings = AppSettings(cloud: .default)
    static let workout = WorkoutController(settings: settings)

    /// iCloud container of the private database (TECH T13).
    static let cloudContainerID = "iCloud.io.github.personan1.setloop"

    static let container: ModelContainer = {
        let container = openStore()
        TipsSetup.classifyInstall()
        ExampleDeletions.hadExamplesBefore = UserDefaults.standard.bool(forKey: PresetSeeder.key)
        PresetSeeder.seedIfNeeded(container.mainContext)
        DefaultNames.relocalizeIfLanguageChanged(container.mainContext)
        SyncMaintenance.run(container.mainContext)
        return container
    }()

    static let syncObserver = SyncObserver(container: container)

    /// Synced with the user's private iCloud database. Without iCloud (signed out, unsigned build)
    /// SwiftData keeps working locally; if the CloudKit store can't open at all, open it locally.
    private static func openStore() -> ModelContainer {
        let schema = Schema(versionedSchema: SchemaV1.self)
        do {
            return try ModelContainer(
                for: schema, migrationPlan: SetLoopMigrationPlan.self,
                configurations: ModelConfiguration(schema: schema, cloudKitDatabase: .private(cloudContainerID))
            )
        } catch {
            Persistence.logger.error("iCloud store unavailable, opening locally: \(String(describing: error), privacy: .public)")
        }
        do {
            return try ModelContainer(
                for: schema, migrationPlan: SetLoopMigrationPlan.self,
                configurations: ModelConfiguration(schema: schema, cloudKitDatabase: .none)
            )
        } catch {
            fatalError("Can't open the store: \(error)")
        }
    }
}

/// Creates the example timers once, on first launch (SPEC D9). Every device seeds its own copies with
/// stable IDs and an old `updatedAt`; `SyncMaintenance` merges them with the ones from iCloud.
enum PresetSeeder {
    static let key = "didSeedPresets"

    @MainActor
    static func seedIfNeeded(_ context: ModelContext) {
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        let names = Presets.Names(
            prepare: String(localized: "Prepare"),
            work: String(localized: "Work"),
            rest: String(localized: "Rest"),
            restBetweenSets: String(localized: "Rest between sets"),
            tabata: String(localized: "Tabata 20/10"),
            simpleInterval: String(localized: "Simple interval"),
            twoBlocks: String(localized: "Your example")
        )
        for (index, preset) in Presets.all(names).enumerated() {
            let timer = SavedTimer(name: preset.name, definition: preset.definition, sortIndex: index)
            timer.id = Presets.stableID(key: preset.key)
            timer.updatedAt = Sync.seededDate
            context.insert(timer)
        }
        context.saveOrReport()
        UserDefaults.standard.set(true, forKey: key)
    }
}

/// Example timers and default step names follow the interface language: after switching to Russian,
/// "Work" reads "Работа". A name the user typed is left alone unless it equals a default name.
/// Runs only when this device's language changes: two devices in different languages would otherwise
/// rename the synced examples back and forth.
enum DefaultNames {
    private static let languageKey = "defaultNamesLanguage"

    @MainActor
    static func relocalizeIfLanguageChanged(_ context: ModelContext) {
        let language = Bundle.main.preferredLocalizations.first ?? "en"
        guard UserDefaults.standard.string(forKey: languageKey) != language else { return }
        relocalize(context)
        UserDefaults.standard.set(language, forKey: languageKey)
    }

    /// A default name in any bundled language → its English key.
    static func canonical() -> [String: String] {
        var result: [String: String] = [:]
        for key in keys {
            result[key] = key
            for bundle in localizedBundles() {
                result[bundle.localizedString(forKey: key, value: key, table: nil)] = key
            }
        }
        return result
    }

    private static func localizedBundles() -> [Bundle] {
        Bundle.main.localizations.compactMap { language in
            Bundle.main.path(forResource: language, ofType: "lproj").flatMap(Bundle.init(path:))
        }
    }

    private static let keys = [
        "Prepare", "Work", "Rest", "Rest between sets", "Cooldown",
        "Tabata 20/10", "Simple interval", "Your example",
    ]

    @MainActor
    static func relocalize(_ context: ModelContext) {
        let names = translations()
        guard let timers = try? context.fetch(FetchDescriptor<SavedTimer>()) else { return }
        for timer in timers {
            if let name = names[timer.name], name != timer.name { timer.name = name }
            var definition = timer.definition
            if definition.renameSteps({ names[$0] }) { timer.definition = definition }
        }
        if context.hasChanges { context.saveOrReport() }
    }

    /// The default name in every bundled language → the same name in the current language.
    private static func translations() -> [String: String] {
        let bundles = localizedBundles()
        var result: [String: String] = [:]
        for key in keys {
            let current = Bundle.main.localizedString(forKey: key, value: key, table: nil)
            result[key] = current
            for bundle in bundles {
                result[bundle.localizedString(forKey: key, value: key, table: nil)] = current
            }
        }
        return result
    }
}
