import SwiftUI
import SwiftData

/// A compact editor for a record's place: the cabinet in small to pick the
/// compartment (`ShelfPlaceRack`), the slider for the position in it.
/// Within its own compartment every position is saved at once, as before;
/// another compartment is only chosen, with its alphabetical place to
/// start from, and taken with "Verschieben" – the record leaves the open
/// compartment then, and the popover closes (`moved`).
struct ShelfCopyQuickEditor: View {
    let copy: RecordCopy
    let labels: ShelfLabels
    /// After a move into another compartment: the record, where it stood,
    /// and the history entry to undo it with.
    let moved: (RecordCopy, Shelf, ShelfHistoryEntry) -> Void
    @Environment(\.modelContext) private var context
    @State private var position = 1
    @State private var isSliding = false
    @State private var error: String?
    /// Another compartment picked in the rack; `nil`: the record's own.
    @State private var chosen: Shelf?
    /// The cabinet the small rack shows; `nil`: the record's.
    @State private var shownCabinetID: UUID?

    /// The cabinets on the shelf page, in its order: put-away ones aren't
    /// shown there, so not offered here either.
    private var cabinets: [Cabinet] { LibraryRecords.of(context).cabinets.filter { Self.exists($0) && $0.isActive } }

    private static func exists(_ model: some PersistentModel) -> Bool { !model.isDeleted && model.modelContext != nil }

    /// The record's compartment – `nil` once the record or it is gone (a
    /// reset or restore while the popover is open; the compartment's list
    /// holds back its update until the popover closes, and reading a deleted
    /// model crashes) or the record left the shelves.
    private var ownShelf: Shelf? {
        guard Self.exists(copy), let shelf = copy.shelf, Self.exists(shelf) else { return nil }
        return shelf
    }

    /// The compartment picked, while it can still take the record: not
    /// deleted, locked or put away meanwhile, and not the record's own.
    private func target(own: Shelf?) -> Shelf? {
        guard let chosen, Self.exists(chosen), !chosen.isReserved, chosen.isInUse,
              let own, chosen.id != own.id else { return nil }
        return chosen
    }
    private var target: Shelf? { target(own: ownShelf) }

    /// The last place the slider offers in `shelf`. The record itself never
    /// counts: in its own compartment it can go to any place there is, in
    /// another one it is one more. Walks the compartment's records.
    private func lastPosition(in shelf: Shelf) -> Int { shelf.recordCount(excluding: copy.id) + 1 }

    /// Where a record starts out in another compartment: its alphabetical
    /// place there, which the slider then moves.
    static func startPosition(for copy: RecordCopy, in shelf: Shelf) -> Int {
        min(max(AlphabeticalPlacement.position(for: copy, in: shelf), 1), shelf.recordCount(excluding: copy.id) + 1)
    }

    var body: some View {
        let own = ownShelf
        let target = target(own: own)
        // Counted once per run of `body` (it runs with every step of the
        // slider): the records standing in the compartment the slider is
        // for – its own counts the record, another one doesn't yet.
        let destination = target ?? own
        let count = destination?.recordCount() ?? 0
        let maxPosition = target != nil ? count + 1 : max(count, 1)
        let release = Self.exists(copy) ? copy.release : nil
        VStack(alignment: .leading, spacing: AppStyle.rowSpacing) {
            HStack(spacing: AppStyle.rowSpacing) {
                CoverView(url: release?.shownCoverURL, size: 44)
                    .atelierRecordSleeve()
                VStack(alignment: .leading, spacing: AppStyle.hairSpacing) {
                    Text(release?.displayArtist ?? "—")
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    Text(release?.displayTitle ?? "—")
                        .font(.headline).lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let own { rack(own: own, target: target, count: count) }
            Slider(value: Binding(
                get: { Double(position) },
                set: { value in
                    let next = min(max(Int(value.rounded()), 1), maxPosition)
                    // Every mouse movement of a drag arrives here; only a new
                    // place changes anything (and redraws the editor).
                    guard next != position else { return }
                    // Another compartment: only chosen, "Verschieben" saves.
                    if isSliding || target != nil { position = next } else { setPosition(next) }
                }
            ), in: 1...Double(max(maxPosition, 2)), onEditingChanged: { editing in
                isSliding = editing
                if !editing && target == nil { setPosition(position) }
            })
            .tint(AppStyle.isAtelier ? AtelierPalette.accent : nil)
            .opacity(AppStyle.isAtelier ? 0.02 : 1)
            .overlay {
                if AppStyle.isAtelier {
                    GeometryReader { geometry in
                        let inset: CGFloat = 10
                        let travel = max(geometry.size.width - 2 * inset, 0)
                        let progress = CGFloat(position - 1) / CGFloat(max(maxPosition - 1, 1))
                        ZStack(alignment: .leading) {
                            Capsule().fill(AtelierPalette.accent.opacity(0.15))
                                .frame(height: 5)
                            Capsule().fill(AtelierPalette.accent.opacity(0.65))
                                .frame(width: inset + travel * progress, height: 5)
                            Circle().fill(AtelierPalette.accent)
                                .frame(width: 20, height: 20)
                                .shadow(AppStyle.knobShadow)
                                .offset(x: travel * progress)
                        }
                        .frame(height: geometry.size.height)
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
            .disabled(maxPosition <= 1)
            .accessibilityLabel("Position")
            .accessibilityValue(String(localized: "\(position) von \(maxPosition)"))
            .help(String(localized: "Position 1 bis \(maxPosition)"))
            .overlay {
                GeometryReader { geometry in
                    if isSliding {
                        Text(String(position))
                            .font(AppStyle.captionMark)
                            .monospacedDigit()
                            .foregroundStyle(AppStyle.accent)
                            .position(
                                x: 10 + CGFloat(position - 1) / CGFloat(max(maxPosition - 1, 1)) * max(geometry.size.width - 20, 0),
                                y: -7
                            )
                    }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            .padding(.top, AppStyle.cardPadding)
            .padding(.bottom, AppStyle.tightSpacing)
            if let error {
                Text(error).font(.caption).foregroundStyle(AppStyle.errorColor)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if target != nil {
                HStack(spacing: AppStyle.itemSpacing) {
                    Spacer(minLength: 0)
                    SecondaryButton(title: String(localized: "Abbrechen"), action: stayHere)
                    PrimaryButton(title: String(localized: "Verschieben"), action: moveThere)
                        .keyboardShortcut(.defaultAction)
                }
                .transition(.opacity)
            }
        }
        .padding(AppStyle.cardPadding)
        .frame(width: AppStyle.popoverWidth)
        .fixedSize(horizontal: false, vertical: true)
        .animation(AppStyle.quickAnimation, value: target?.id)
        // The compartment picked stopped taking records (locked, deleted or
        // put away by a restore or sync meanwhile): back to the record's own,
        // or the slider would go on with a place in the other one – and its
        // next step saved that place in the record's own compartment.
        .onChange(of: target?.id) { _, id in
            if id == nil && chosen != nil { stayHere() }
        }
        .onAppear { if let own { position = min(max(copy.positionInShelf, 1), lastPosition(in: own)) } }
        // Closed in the middle of a drag: the place shown is kept. Otherwise
        // every step was saved already, and `position` may be older than
        // the record's place now (another record moved meanwhile) – saving
        // it again would move the record for nothing. Another compartment
        // chosen but not taken: nothing happens.
        .onDisappear { if isSliding && target == nil { setPosition(position) } }
        .appPopoverSurface()
    }

    /// The cabinet in small, with a switch above it when there is more
    /// than one: its own compartment outlined, the one it goes to marked.
    /// `count`: the records in the compartment the slider is for.
    @ViewBuilder private func rack(own shelf: Shelf, target: Shelf?, count: Int) -> some View {
        // Without a cabinet (only before the first one is set up) there is
        // no rack to show; the slider works as before.
        if let ownCabinet = shelf.cabinet, Self.exists(ownCabinet) {
            let cabinets = cabinets
            let shown = cabinets.first { $0.id == (shownCabinetID ?? ownCabinet.id) } ?? ownCabinet
            let destination = target ?? shelf
            VStack(alignment: .leading, spacing: AppStyle.itemSpacing) {
                if cabinets.count > 1 {
                    CabinetSwitch(cabinets: cabinets.map { .init(id: $0.id, name: $0.name) }, shown: shown.id,
                                  select: { shownCabinetID = $0 })
                        .equatable()
                }
                ShelfPlaceRack(
                    caption: target == nil ? String(localized: "Steht in") : String(localized: "Kommt in"),
                    location: ShelfPlaceRack.location(of: destination, position: position, joining: target != nil,
                                                      count: count, labels: labels, showsCabinet: cabinets.count > 1),
                    cabinet: shown,
                    labels: labels,
                    marked: destination.id,
                    origin: target == nil ? nil : shelf.id,
                    choose: choose
                )
                .help(String(localized: "Klicke auf ein Fach, um die Platte dorthin zu verschieben."))
            }
        }
    }

    /// A click on a compartment: its own takes back a choice, another one is
    /// chosen with the record's alphabetical place there.
    private func choose(_ shelf: Shelf) {
        guard let own = ownShelf, Self.exists(shelf), !shelf.isReserved else { return }
        error = nil
        if shelf.id == own.id { stayHere(); return }
        chosen = shelf
        position = Self.startPosition(for: copy, in: shelf)
    }

    /// Back to the record's own compartment and place; nothing was saved.
    private func stayHere() {
        chosen = nil
        shownCabinetID = nil
        error = nil
        guard let own = ownShelf else { return }
        position = min(max(copy.positionInShelf, 1), lastPosition(in: own))
    }

    private func moveThere() {
        // Removed while the popover was open ("Alles zurücksetzen"), or the
        // compartment gone or locked meanwhile (`move` refuses a locked one).
        guard let from = ownShelf, let target else { return }
        do {
            let clamped = min(max(position, 1), lastPosition(in: target))
            guard let entry = try PositionService(context: context).move(copy, to: target, position: clamped) else { return }
            moved(copy, from, entry)
        } catch {
            self.error = error.reportedMessage()
        }
    }

    private func setPosition(_ value: Int) {
        // Removed while the popover was open ("Alles zurücksetzen"): once
        // saved, a deleted record only shows in its missing context.
        guard let shelf = ownShelf else { return }
        do {
            let clamped = min(max(value, 1), lastPosition(in: shelf))
            if clamped != copy.positionInShelf {
                try PositionService(context: context).move(copy, to: shelf, position: clamped)
            }
            position = clamped
            error = nil
        } catch {
            position = min(max(copy.positionInShelf, 1), lastPosition(in: shelf))
            self.error = error.reportedMessage()
        }
    }
}

/// The cabinet tabs above the quick editor's rack, like those on the shelf
/// page; a menu when the names don't fit side by side. Compared by names
/// and choice: built from plain values, so a slider step in the editor
/// doesn't measure both variants again.
private struct CabinetSwitch: View, Equatable {
    struct Option: Equatable { let id: UUID; let name: String }
    let cabinets: [Option]
    let shown: UUID
    let select: (UUID) -> Void

    static func == (a: Self, b: Self) -> Bool { a.cabinets == b.cabinets && a.shown == b.shown }

    var body: some View {
        let selection = Binding(get: { shown }, set: { select($0) })
        ViewThatFits(in: .horizontal) {
            GlassSegmentedPicker(selection: selection, options: cabinets.map(\.id), small: true, separators: true) { id in
                Text(cabinets.first { $0.id == id }?.name ?? "").lineLimit(1)
            }
            .fixedSize()
            GlassMenuPicker(title: String(localized: "Regal"), selection: selection,
                            current: cabinets.first { $0.id == shown }?.name ?? "") {
                ForEach(cabinets, id: \.id) { Text($0.name).tag($0.id) }
            }
        }
    }
}
