import SetLoopCore
import SwiftData
import SwiftUI
import TipKit

/// Timer cards with preview strips (SPEC D9, DESIGN V4).
struct TimerListView: View {
    @Environment(WorkoutController.self) private var workout
    @Environment(\.modelContext) private var context
    /// Two devices can give timers the same index; the older one goes first (TECH T13).
    @Query(sort: [SortDescriptor(\SavedTimer.sortIndex), SortDescriptor(\SavedTimer.createdAt)])
    private var timers: [SavedTimer]

    @State private var editMode = EditMode.inactive
    @State private var selection = Set<PersistentIdentifier>()
    /// The row whose delete confirmation is showing.
    @State private var pendingDelete: PersistentIdentifier?
    @State private var editor: EditorTarget?
    @State private var limitReached = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric private var scaledPlaySize: CGFloat = 44
    private let introTip = ListIntroTip()
    private let cardActionsTip = CardActionsTip()

    var body: some View {
        NavigationStack {
            List(selection: $selection) {
                if !editMode.isEditing && !timers.isEmpty {
                    // Own section with no row background: the tip draws its own card.
                    Section {
                        TipView(introTip)
                        TipView(cardActionsTip)
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
                // Rows are tagged by persistent ID to match the selection (the model's own `id` is a UUID).
                Section {
                    ForEach(timers, id: \.persistentModelID) { timer in
                        NavigationLink(value: timer) { card(timer) }
                            .swipeActions {
                                // No destructive role: it would remove the row before the confirmation.
                                Button("Delete", systemImage: "trash") {
                                    cardActionsTip.invalidate(reason: .actionPerformed)
                                    pendingDelete = timer.persistentModelID
                                }
                                .tint(.red)
                                Button("Duplicate", systemImage: "plus.square.on.square") { duplicate(timer) }
                                    .tint(.gray)
                                Button("Edit", systemImage: "pencil") { edit(timer) }
                                    .tint(.orange)
                            }
                            .contextMenu {
                                Button("Edit", systemImage: "pencil") { edit(timer) }
                                Button("Duplicate", systemImage: "plus.square.on.square") { duplicate(timer) }
                                Button("Delete", systemImage: "trash", role: .destructive) {
                                    pendingDelete = timer.persistentModelID
                                }
                            }
                            // On the row, so the iOS 26+ popover points at the timer being deleted.
                            .confirmationDialog(
                                "Delete this timer?",
                                isPresented: Binding(
                                    get: { pendingDelete == timer.persistentModelID },
                                    set: { if !$0 { pendingDelete = nil } }
                                ),
                                titleVisibility: .visible
                            ) {
                                Button("Delete", role: .destructive) { context.delete(ids: [timer.persistentModelID]) }
                            } message: {
                                Text("Workouts in History stay.")
                            }
                    }
                    .onMove(perform: move)
                }
            }
            .onTipInvalidated(introTip) { CardActionsTip.introDone = true }
            .overlay {
                if timers.isEmpty {
                    ContentUnavailableView {
                        Label("No timers", systemImage: "timer")
                    } actions: {
                        Button("New Timer") { add() }
                    }
                }
            }
            .navigationTitle("Timers")
            .navigationDestination(for: SavedTimer.self) { TimerPreviewView(timer: $0) }
            .toolbar {
                if !editMode.isEditing {
                    // iOS 26+ merges neighbouring items into one glass capsule; keep "+" on its own.
                    if #available(iOS 26, *) {
                        ToolbarSpacer(.fixed, placement: .topBarTrailing)
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("New Timer", systemImage: "plus") { add() }
                    }
                }
            }
            .selectionToolbar(
                editMode: $editMode,
                selection: $selection,
                allIDs: timers.map(\.persistentModelID),
                confirmationTitle: { Text("Delete \($0) timers?") },
                delete: { context.delete(ids: $0) }
            )
            .sheet(item: $editor) { target in
                TimerEditorView(timer: target.timer)
            }
            .timerLimitAlert(isPresented: $limitReached)
            // Siri learns timer names for "Start <timer> in SetLoop" (SPEC D15).
            .task(id: timers.map(\.name)) { SetLoopShortcuts.updateAppShortcutParameters() }
        }
    }

    private func card(_ timer: SavedTimer) -> some View {
        let definition = timer.definition
        let playSize = min(scaledPlaySize, 64)
        // At accessibility sizes the name needs the whole width; the button goes under it.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(spacing: 12))
        return VStack(alignment: .leading, spacing: 10) {
            layout {
                VStack(alignment: .leading, spacing: 2) {
                    Text(timer.name).font(.headline)
                    Text("\(WorkoutFormat.duration(timer.totalDuration)) · \(definition.structureText())")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                if !dynamicTypeSize.isAccessibilitySize { Spacer() }
                if !editMode.isEditing {
                    Button {
                        workout.start(timer)
                    } label: {
                        Image(systemName: "play.fill")
                            .font(.system(size: playSize * 0.4))
                            .foregroundStyle(.white)
                            .frame(width: playSize, height: playSize)
                            .background(Color.accentColor, in: Circle())
                    }
                    // Only the button starts; the row opens the preview (SPEC D9).
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Start \(timer.name)")
                }
            }
            TimerStrip(definition: definition, colors: workout.colors)
        }
        .padding(.vertical, 4)
    }

    private func add() {
        if timers.count >= Limits.maxTimers { limitReached = true } else { editor = .new }
    }

    /// Swipe and context menu actions: the user has found them, the tip is done.
    private func edit(_ timer: SavedTimer) {
        cardActionsTip.invalidate(reason: .actionPerformed)
        editor = .edit(timer)
    }

    private func duplicate(_ timer: SavedTimer) {
        cardActionsTip.invalidate(reason: .actionPerformed)
        if !context.duplicate(timer) { limitReached = true }
    }

    private func move(from source: IndexSet, to destination: Int) {
        var ordered = timers
        ordered.move(fromOffsets: source, toOffset: destination)
        for (index, timer) in ordered.enumerated() where timer.sortIndex != index {
            timer.sortIndex = index
        }
        context.saveOrReport()
    }
}

private enum EditorTarget: Identifiable {
    case new
    case edit(SavedTimer)

    enum ID: Hashable {
        case new
        case edit(PersistentIdentifier)
    }

    var id: ID {
        switch self {
        case .new: .new
        case .edit(let timer): .edit(timer.persistentModelID)
        }
    }

    var timer: SavedTimer? {
        if case .edit(let timer) = self { timer } else { nil }
    }
}
