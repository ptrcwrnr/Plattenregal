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
    /// Put-away cabinets aren't on the shelf page, so not offered here either.
    @Query(filter: #Predicate<Cabinet> { $0.isActive }, sort: \Cabinet.sortOrder) private var cabinets: [Cabinet]
    @State private var position = 1
    @State private var isSliding = false
    @State private var error: String?
    /// Another compartment picked in the rack; `nil`: the record's own.
    @State private var chosen: Shelf?
    /// The cabinet the small rack shows; `nil`: the record's.
    @State private var shownCabinetID: UUID?

    /// The compartment picked, unless a reset or restore deleted it meanwhile
    /// (reading it would crash).
    private var target: Shelf? {
        guard let chosen, !chosen.isDeleted, chosen.modelContext != nil, chosen.id != copy.shelf?.id else { return nil }
        return chosen
    }

    /// Where the slider places the record: the picked compartment or its own.
    private var destination: Shelf? { target ?? copy.shelf }

    /// Walks the compartment's records: `body` reads it once (it runs again
    /// with every step of the slider), not in each of the places that show it.
    /// The record itself never counts: in its own compartment it can go to
    /// any place there is, in another one it is one more.
    private func lastPosition(in shelf: Shelf?) -> Int {
        guard let shelf else { return 1 }
        return shelf.recordCount(excluding: copy.id) + 1
    }

    /// Where a record starts out in another compartment: its alphabetical
    /// place there, which the slider then moves.
    static func startPosition(for copy: RecordCopy, in shelf: Shelf) -> Int {
        min(max(AlphabeticalPlacement.position(for: copy, in: shelf), 1), shelf.recordCount(excluding: copy.id) + 1)
    }

    var body: some View {
        let target = target
        let maxPosition = lastPosition(in: destination)
        VStack(alignment: .leading, spacing: AppStyle.rowSpacing) {
            HStack(spacing: AppStyle.rowSpacing) {
                CoverView(url: copy.release?.shownCoverURL, size: 44)
                    .atelierRecordSleeve()
                VStack(alignment: .leading, spacing: AppStyle.hairSpacing) {
                    Text(copy.release?.displayArtist ?? "—")
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    Text(copy.release?.displayTitle ?? "—")
                        .font(.headline).lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            rack(target: target)
            Slider(value: Binding(
                get: { Double(position) },
                set: { value in
                    let next = min(max(Int(value.rounded()), 1), maxPosition)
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
        .onAppear { position = min(max(copy.positionInShelf, 1), lastPosition(in: copy.shelf)) }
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
    @ViewBuilder private func rack(target: Shelf?) -> some View {
        if let shelf = copy.shelf, let own = shelf.cabinet {
            let shown = cabinets.first { $0.id == (shownCabinetID ?? own.id) } ?? own
            let destination = target ?? shelf
            VStack(alignment: .leading, spacing: AppStyle.itemSpacing) {
                if cabinets.count > 1 { cabinetSwitch(shown: shown) }
                ShelfPlaceRack(
                    caption: target == nil ? String(localized: "Steht in") : String(localized: "Kommt in"),
                    location: ShelfPlaceRack.location(of: destination, position: position, joining: target != nil,
                                                      count: destination.recordCount(), labels: labels,
                                                      showsCabinet: cabinets.count > 1),
                    cabinet: shown,
                    labels: labels,
                    marked: destination.id,
                    origin: target == nil ? nil : shelf.id,
                    choose: choose
                )
            }
            .help(String(localized: "Klicke auf ein Fach, um die Platte dorthin zu verschieben."))
        }
    }

    /// Like the cabinet tabs on the shelf page; a menu when the names
    /// don't fit side by side.
    private func cabinetSwitch(shown: Cabinet) -> some View {
        let selection = Binding(get: { shown.id }, set: { shownCabinetID = $0 })
        return ViewThatFits(in: .horizontal) {
            GlassSegmentedPicker(selection: selection, options: cabinets.map(\.id), small: true, separators: true) { id in
                Text(cabinets.first { $0.id == id }?.name ?? "").lineLimit(1)
            }
            .fixedSize()
            GlassMenuPicker(title: String(localized: "Regal"), selection: selection, current: shown.name) {
                ForEach(cabinets) { Text($0.name).tag($0.id) }
            }
        }
    }

    /// A click on a compartment: its own takes back a choice, another one is
    /// chosen with the record's alphabetical place there.
    private func choose(_ shelf: Shelf) {
        guard !copy.isDeleted, copy.modelContext != nil, let own = copy.shelf else { return }
        error = nil
        if shelf.id == own.id { stayHere(); return }
        chosen = shelf
        position = Self.startPosition(for: copy, in: shelf)
    }

    /// Back to the record's own compartment and place; nothing was saved.
    private func stayHere() {
        chosen = nil
        shownCabinetID = nil
        guard !copy.isDeleted, copy.modelContext != nil else { return }
        position = min(max(copy.positionInShelf, 1), lastPosition(in: copy.shelf))
    }

    private func moveThere() {
        // Removed while the popover was open ("Alles zurücksetzen"), or the
        // compartment gone or locked meanwhile (`move` refuses a locked one).
        guard !copy.isDeleted, copy.modelContext != nil, let from = copy.shelf, let target else { return }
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
        guard !copy.isDeleted, copy.modelContext != nil, let shelf = copy.shelf else { return }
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
