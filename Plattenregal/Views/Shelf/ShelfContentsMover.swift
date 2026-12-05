import SwiftUI
import SwiftData

/// "Inhalt verschieben": a compartment's whole contents into another one,
/// both picked in the cabinet in small (`ShelfPlaceRack`) like the quick
/// editor's – without a slider, the records keep their order. The first
/// click picks where the contents come from (the right-clicked compartment
/// to start with), the next one where they go; a click on a picked one
/// takes it back. "Verschieben" puts the records behind those standing
/// there, "Tauschen" trades both compartments' contents 1:1. Nothing is
/// saved before the button; `done` gets the change for the toast's
/// "Rückgängig", `nil` when nothing happened.
struct ShelfContentsMover: View {
    enum Mode: Hashable { case move, swap }

    /// The compartment right-clicked; picked as the source to start with
    /// when it holds records.
    let shelf: Shelf
    let labels: ShelfLabels
    let done: (RecentShelfChange?) -> Void
    @Environment(\.modelContext) private var context
    @State private var mode = Mode.move
    /// Where the contents come from; `nil`: not picked (any more).
    @State private var from: Shelf?
    /// Where they go; `nil`: not picked yet.
    @State private var chosen: Shelf?
    /// The cabinet the small rack shows; `nil`: the compartment's own.
    @State private var shownCabinetID: UUID?
    @State private var error: String?

    init(shelf: Shelf, labels: ShelfLabels, done: @escaping (RecentShelfChange?) -> Void) {
        self.shelf = shelf; self.labels = labels; self.done = done
        // An empty one gives nothing to move: then the first click picks.
        _from = State(initialValue: shelf.recordCount() == 0 ? nil : shelf)
    }

    private static func exists(_ model: some PersistentModel) -> Bool { !model.isDeleted && model.modelContext != nil }

    /// The cabinets on the shelf page, in its order (put-away ones aren't shown there).
    private var cabinets: [Cabinet] { LibraryRecords.of(context).cabinets.filter { Self.exists($0) && $0.isActive } }

    /// The compartment picked to give its records, while it still can: not
    /// deleted (a reset or restore while the popover is open), locked or put away.
    private var source: Shelf? {
        guard let from, Self.exists(from), !from.isReserved, from.isInUse else { return nil }
        return from
    }

    /// The compartment picked, while it can still take records: not deleted,
    /// locked or put away meanwhile, and not the one it starts from.
    private func target(source: Shelf?) -> Shelf? {
        guard let chosen, Self.exists(chosen), !chosen.isReserved, chosen.isInUse,
              let source, chosen.id != source.id else { return nil }
        return chosen
    }

    var body: some View {
        let source = source
        let target = target(source: source)
        let cabinets = cabinets
        // Counted once per run of `body`: line, hint and button all need them.
        let counts = Counts(source: source?.recordCount() ?? 0, target: target?.recordCount() ?? 0)
        VStack(alignment: .leading, spacing: AppStyle.rowSpacing) {
            // The mode heads the popover (the menu named it "Inhalt
            // verschieben" already); the hint below keeps it apart from the
            // cabinet tabs above the rack, which look alike.
            VStack(alignment: .leading, spacing: AppStyle.itemSpacing) {
                GlassSegmentedPicker(selection: $mode, options: [Mode.move, .swap]) { mode in
                    Text(mode == .move ? String(localized: "Verschieben") : String(localized: "Tauschen"))
                }
                .fixedSize()
                .accessibilityLabel("Inhalt verschieben")
                Text(hint(source: source, target: target, counts: counts))
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            rack(source: source, target: target, cabinets: cabinets, counts: counts)
            if let error {
                Text(error).font(.caption).foregroundStyle(AppStyle.errorColor)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: AppStyle.itemSpacing) {
                Spacer(minLength: 0)
                SecondaryButton(title: String(localized: "Abbrechen")) { done(nil) }
                PrimaryButton(title: mode == .move ? String(localized: "Verschieben") : String(localized: "Tauschen"), action: apply)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canApply(source: source, target: target, counts: counts))
            }
        }
        .padding(AppStyle.cardPadding)
        .frame(width: AppStyle.popoverWidth)
        .fixedSize(horizontal: false, vertical: true)
        .onChange(of: mode) { error = nil }
        // A compartment picked stopped counting (locked, deleted or put away
        // meanwhile): its pick goes, so a click doesn't land on a ghost.
        .onChange(of: source?.id) { _, id in if id == nil && from != nil { from = nil; chosen = nil } }
        .onChange(of: target?.id) { _, id in if id == nil && chosen != nil { chosen = nil } }
        .appPopoverSurface()
    }

    /// The cabinet in small, with a switch above it when there is more than
    /// one: the source marked while it is the only pick, outlined once a
    /// target is marked.
    @ViewBuilder private func rack(source: Shelf?, target: Shelf?, cabinets: [Cabinet], counts: Counts) -> some View {
        let showsCabinet = cabinets.count > 1
        // The right-clicked compartment may be gone (a reset or restore while
        // the popover is open): reading a deleted model crashes.
        let start = Self.exists(shelf) ? shelf.cabinet : nil
        let own = [source?.cabinet, start].compactMap { $0 }.first { Self.exists($0) && $0.isActive } ?? cabinets.first
        if let own {
            let shown = cabinets.first { $0.id == (shownCabinetID ?? own.id) } ?? own
            VStack(alignment: .leading, spacing: AppStyle.itemSpacing) {
                if cabinets.count > 1 {
                    CabinetSwitch(cabinets: cabinets.map { .init(id: $0.id, name: $0.name) }, shown: shown.id,
                                  select: { shownCabinetID = $0 })
                        .equatable()
                }
                ShelfPlaceRack(
                    caption: target == nil ? String(localized: "Inhalt aus")
                        : mode == .move ? String(localized: "Kommt in") : String(localized: "Tauscht mit"),
                    location: location(source: source, target: target, counts: counts, showsCabinet: showsCabinet),
                    cabinet: shown,
                    labels: labels,
                    marked: (target ?? source)?.id,
                    origin: target == nil ? nil : source?.id,
                    choose: choose
                )
                .help(source == nil ? String(localized: "Klicke auf das Fach, aus dem der Inhalt kommt.")
                                    : String(localized: "Klicke auf das Fach, in das der Inhalt soll."))
            }
        }
    }

    /// The records standing in the two picks.
    private struct Counts { let source: Int; let target: Int }

    /// The rack's line: the target once there is one, else the source –
    /// "Flur · Fach „D – M“ · 8 Platten" or "· leer".
    private func location(source: Shelf?, target: Shelf?, counts: Counts, showsCabinet: Bool) -> String {
        guard let shelf = target ?? source else { return String(localized: "Fach wählen") }
        let count = target == nil ? counts.source : counts.target
        let place = ShelfPlaceRack.place(of: shelf, labels: labels, showsCabinet: showsCabinet)
        return "\(place) · \(count == 0 ? String(localized: "leer") : Self.records(count))"
    }

    /// What the next click does, or what the button will do.
    private func hint(source: Shelf?, target: Shelf?, counts: Counts) -> String {
        guard source != nil else { return String(localized: "Klicke auf das Fach, aus dem der Inhalt kommt.") }
        guard target != nil else { return String(localized: "Klicke auf das Fach, in das der Inhalt soll.") }
        switch mode {
        case .move where counts.source == 0:
            return String(localized: "In diesem Fach steht nichts, das verschoben werden könnte.")
        case .move where counts.target == 0:
            return String(localized: "Die Platten kommen in ihrer Reihenfolge in das leere Fach.")
        case .move:
            return String(localized: "Die Platten kommen in ihrer Reihenfolge hinter die, die dort stehen.")
        case .swap where counts.source == 0 && counts.target == 0:
            return String(localized: "In beiden Fächern steht nichts, das getauscht werden könnte.")
        case .swap:
            return String(localized: "Beide Fächer tauschen ihren Inhalt, jede Seite in ihrer Reihenfolge.")
        }
    }

    /// Moving needs records in the source; swapping in either compartment.
    private func canApply(source: Shelf?, target: Shelf?, counts: Counts) -> Bool {
        guard source != nil, target != nil else { return false }
        return counts.source > 0 || (mode == .swap && counts.target > 0)
    }

    /// "1 Platte", "12 Platten".
    static func records(_ count: Int) -> String { String(localized: "\(count) Platten") }

    /// A click on a compartment: a picked one is taken back (the source
    /// with the target), otherwise the first pick is the source, the next
    /// the target – another click there moves the target.
    private func choose(_ picked: Shelf) {
        guard Self.exists(picked), !picked.isReserved else { return }
        error = nil
        if let target = target(source: source), target.id == picked.id {
            chosen = nil
        } else if let source, source.id == picked.id {
            from = nil; chosen = nil
        } else if source == nil {
            from = picked; chosen = nil
        } else {
            chosen = picked
        }
    }

    private func apply() {
        // Gone or locked while the popover was open: the button is off then,
        // but Return may come first.
        guard let source, let target = target(source: source),
              canApply(source: source, target: target,
                       counts: Counts(source: source.recordCount(), target: target.recordCount())) else { return }
        do {
            let service = PositionService(context: context)
            let swapped = mode == .swap
            let entries = swapped ? try service.swapContents(of: source, with: target)
                                  : try service.moveContents(of: source, to: target)
            done(entries.isEmpty ? nil : RecentShelfChange(contentsOf: source, swapped: swapped, entries: entries, target: target))
        } catch {
            self.error = error.reportedMessage()
        }
    }
}
