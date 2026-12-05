import Foundation
import SwiftData

enum LibraryError: LocalizedError {
    case reserved, invalidPosition, missingRelease, reservedNotEmpty
    /// Saving "Gesucht" / "Wieder gefunden" failed; the database
    /// error is kept for the protocol.
    case missingMarkNotSaved(found: Bool, any Error)
    /// "Reihenfolge übernehmen" (Sortierung prüfen) couldn't be saved.
    case orderNotSaved(any Error)
    /// A history entry that can't be undone (any more), see `ShelfHistory.Blocker`.
    case undoNotPossible(ShelfHistory.Blocker)
    var errorDescription: String? {
        switch self {
        case .undoNotPossible(let blocker): blocker.message
        case .orderNotSaved:
            String(localized: "Die neue Reihenfolge konnte nicht gespeichert werden – das Fach ist unverändert. Bitte versuche es noch einmal. Klappt es weiterhin nicht, starte Plattenregal neu.")
        case .missingMarkNotSaved(let found, _):
            String(localized: "\(found ? String(localized: "„Wieder gefunden“") : String(localized: "„Gesucht“")) konnte nicht gespeichert werden – die Platte ist unverändert. Bitte versuche es noch einmal. Klappt es weiterhin nicht, starte Plattenregal neu.")
        case .reserved: String(localized: "Dieses Fach ist gesperrt und nimmt keine Platten auf. Per Rechtsklick auf das Fach lässt es sich entsperren.")
        case .invalidPosition: String(localized: "Diese Position gibt es in dem Fach nicht. Wähle eine Zahl zwischen 1 und der Stelle direkt hinter der letzten Platte.")
        case .missingRelease: String(localized: "Die Platte oder das Fach gibt es nicht mehr – vielleicht wurde gerade etwas geändert. Bitte versuche es noch einmal.")
        case .reservedNotEmpty: String(localized: "Ein Fach mit Platten lässt sich nicht sperren. Nimm die Platten zuerst heraus.")
        }
    }
}

// All position writes run on the main actor and are saved as one transaction.
struct PositionService {
    let context: ModelContext
    func ordered(_ shelf: Shelf, excluding id: UUID? = nil) -> [RecordCopy] {
        Self.inShelfOrder(shelf.copies, excluding: id)
    }
    /// By position, ties by ID. Position and ID are read once per record, not
    /// per comparison: every SwiftData property read goes through the store.
    static func inShelfOrder(_ copies: [RecordCopy], excluding id: UUID? = nil) -> [RecordCopy] {
        copies.compactMap { copy -> (copy: RecordCopy, position: Int, id: UUID)? in
            let copyID = copy.id
            return copyID == id ? nil : (copy, copy.positionInShelf, copyID)
        }
        .sorted { $0.position != $1.position ? $0.position < $1.position : $0.id.uuidString < $1.id.uuidString }
        .map(\.copy)
    }
    /// Writes only positions that change: an unchanged record stays out of the
    /// save, so SwiftData doesn't reload its release for the next reader.
    private func renumber(_ copies: [RecordCopy]) {
        for (index, copy) in copies.enumerated() where copy.positionInShelf != index + 1 { copy.positionInShelf = index + 1 }
    }
    /// Takes the copies out of their shelves and closes the gaps they leave
    /// behind, each affected shelf once. Runs inside a `save`.
    private func takeOut(_ copies: [RecordCopy]) {
        let ids = Set(copies.map(\.id))
        let sources = Dictionary(copies.compactMap { c in c.shelf.map { ($0.id, $0) } }, uniquingKeysWith: { a, _ in a }).values
        for copy in copies { copy.shelf = nil; copy.positionInShelf = 0 }
        for shelf in sources { renumber(ordered(shelf).filter { !ids.contains($0.id) }) }
    }
    /// `layoutChanged: false` for writes that touch neither places nor
    /// anything a backup holds ("Gesucht" marks): no backup run, no new labels.
    func save(layoutChanged: Bool = true, _ action: () throws -> Void) throws {
        do { try action(); try context.save() }
        catch { context.rollback(); throw error }
        guard layoutChanged else { return }
        ShelfAutoBackup.shared.scheduleBackup(of: context.container)
        LibraryChanges.shared.placementsDidChange()
    }
    func validate(shelf: Shelf, position: Int, excluding id: UUID? = nil) throws {
        let count = ordered(shelf, excluding: id).count
        guard !shelf.isReserved else { throw LibraryError.reserved }
        guard (1...(count + 1)).contains(position) else { throw LibraryError.invalidPosition }
    }
    #if DEBUG
    /// Adds a new copy – for previews and tests only: in the app every record
    /// comes from the Discogs sync. Without a shelf it starts out "ohne Fach".
    @discardableResult func insert(release: Release, shelf: Shelf?, position: Int = 1,
                                    instanceID: Int = .random(in: 1...Int(Int32.max)), owner: String = "Demo",
                                    configure: (RecordCopy) -> Void = { _ in }) throws -> RecordCopy {
        if let shelf { try validate(shelf: shelf, position: position) }
        var result: RecordCopy!
        try save {
            var copies = shelf.map { ordered($0) } ?? []
            context.insert(release)
            let copy = RecordCopy(release: release, instanceID: instanceID, owner: owner,
                                  shelf: shelf, position: shelf == nil ? 0 : position)
            context.insert(copy); configure(copy)
            if shelf != nil { copies.insert(copy, at: position - 1); renumber(copies) }
            result = copy
        }
        return result
    }
    #endif
    /// `found`: the record was just taken in hand and put there (sorting in),
    /// so a "Gesucht" mark goes in the same transaction. Plain
    /// moves (quick editor) keep the mark. Every move goes into the history
    /// ("Verlauf", see `ShelfHistory`), in the same transaction; it is
    /// returned for the "Verschoben" toast – none when the record was put
    /// down where it stood.
    @discardableResult func move(_ copy: RecordCopy, to shelf: Shelf, position: Int, found: Bool = false) throws -> ShelfHistoryEntry? {
        try validate(shelf: shelf, position: position, excluding: copy.id)
        let from = copy.shelf.map { "\(Self.name($0)), Position \(copy.positionInShelf)" } ?? "ohne Fach"
        var foundAgain = false
        var entry: ShelfHistoryEntry?
        // Before anything changes, and only when an entry will be written.
        let writes = copy.shelf?.id != shelf.id || copy.positionInShelf != position
        let names = writes ? shelfNames(for: [copy.shelf, shelf]) : [:]
        try save {
            let oldShelf = copy.shelf, oldPosition = copy.positionInShelf
            var destination = ordered(shelf, excluding: copy.id)
            copy.shelf = shelf
            destination.insert(copy, at: position - 1)
            if let oldShelf, oldShelf.id != shelf.id { renumber(ordered(oldShelf, excluding: copy.id)) }
            renumber(destination)
            let wasExcluded = try markExcluded([copy.id], false)
            if found { foundAgain = try markMissing([copy.id], false) }
            // Put down where it stood: nothing happened.
            if oldShelf?.id != shelf.id || oldPosition != position {
                entry = record(copy, from: oldShelf, position: oldPosition, to: shelf, position: position, names: names,
                               clearedMissing: foundAgain, clearedExclusion: wasExcluded)
            }
        }
        AppLog.info("Regal", "\(Self.name(copy)): \(from) → \(Self.name(shelf)), Position \(position)\(foundAgain ? " · nicht mehr auf der Suchliste" : "")")
        return entry
    }
    /// The history entry it wrote, for the "Aus Fach entfernt" toast.
    @discardableResult func unplace(_ copy: RecordCopy) throws -> ShelfHistoryEntry? {
        let from = copy.shelf.map(Self.name) ?? "ohne Fach"
        var entry: ShelfHistoryEntry?
        let names = shelfNames(for: [copy.shelf])
        try save {
            let oldShelf = copy.shelf, oldPosition = copy.positionInShelf
            copy.shelf = nil; copy.positionInShelf = 0
            if let oldShelf {
                renumber(ordered(oldShelf, excluding: copy.id))
                entry = record(copy, from: oldShelf, position: oldPosition, to: nil, position: 0, names: names)
            }
        }
        AppLog.info("Regal", "\(Self.name(copy)) aus \(from) genommen")
        return entry
    }
    /// "Inhalt verschieben": every record of `source` goes behind those in
    /// `target`, in its order; `source` is empty then. One transaction, one
    /// history entry per record (`groupDate`). Returns the
    /// entries (none when there was nothing to move), for the toast's
    /// "Rückgängig" (`undo(_ entries:)`).
    @discardableResult func moveContents(of source: Shelf, to target: Shelf) throws -> [ShelfHistoryEntry] {
        guard source.id != target.id else { return [] }
        guard !source.isReserved, !target.isReserved else { throw LibraryError.reserved }
        let moving = ordered(source)
        guard !moving.isEmpty else { return [] }
        let staying = ordered(target)
        var entries: [ShelfHistoryEntry] = []
        let names = shelfNames(for: [source, target])
        try save {
            let date = Date.now
            var index = 0
            renumber(staying)
            // The place as the compartment shows it (its order), not the
            // stored number: undoing sorts by it, and that must be unambiguous.
            for (place, copy) in moving.enumerated() {
                let from = place + 1, to = staying.count + place + 1
                copy.shelf = target
                copy.positionInShelf = to
                entries.append(record(copy, from: source, position: from, to: target, position: to, names: names,
                                      date: Self.groupDate(date, index)))
                index += 1
            }
        }
        AppLog.info("Regal", "Inhalt von \(Self.name(source)) (\(moving.count) Platte(n)) hinten an \(Self.name(target)) angehängt")
        return entries
    }
    /// "Inhalt tauschen": the records of `a` and `b` change compartments
    /// 1:1, each side in its order. With one side empty it is the same as
    /// moving the other. One transaction; returns the history entries.
    @discardableResult func swapContents(of a: Shelf, with b: Shelf) throws -> [ShelfHistoryEntry] {
        guard a.id != b.id else { return [] }
        guard !a.isReserved, !b.isReserved else { throw LibraryError.reserved }
        let fromA = ordered(a), fromB = ordered(b)
        guard !fromA.isEmpty || !fromB.isEmpty else { return [] }
        var entries: [ShelfHistoryEntry] = []
        let names = shelfNames(for: [a, b])
        try save {
            let date = Date.now
            var index = 0
            for (copies, from, to) in [(fromA, a, b), (fromB, b, a)] {
                for (place, copy) in copies.enumerated() {
                    // Same order in both: its place, as in `moveContents`.
                    copy.shelf = to
                    copy.positionInShelf = place + 1
                    entries.append(record(copy, from: from, position: place + 1, to: to, position: place + 1, names: names,
                                          date: Self.groupDate(date, index)))
                    index += 1
                }
            }
        }
        AppLog.info("Regal", "Inhalt getauscht: \(Self.name(a)) (\(fromA.count)) ↔ \(Self.name(b)) (\(fromB.count))")
        return entries
    }
    /// The time of a group's `index`th entry: 10 µs earlier each, so the
    /// history (newest first, by time alone) lists them in the
    /// compartment's order, always the same – with one time for all, their
    /// order there was left to the store. Kept that small (a stored date
    /// still tells 10 µs apart) because the entries reach back in time: a
    /// millisecond each put the last of 300 records before a change made a
    /// fraction of a second earlier, and undoing it took that for newer.
    static func groupDate(_ date: Date, _ index: Int) -> Date { date.addingTimeInterval(-Double(index) / 100_000) }

    /// Takes several copies out of their shelves in one transaction: either all
    /// of them leave and every affected shelf closes its gaps, or none does.
    func unplace(_ copies: [RecordCopy]) throws {
        // The confirmation may come after the last one left by other means.
        guard !copies.isEmpty else { return }
        let names = shelfNames(for: copies.map(\.shelf))
        try save {
            for copy in copies {
                if let shelf = copy.shelf { record(copy, from: shelf, position: copy.positionInShelf, to: nil, position: 0, names: names) }
            }
            takeOut(copies)
        }
        AppLog.info("Regal", "\(copies.count) Platte(n) gesammelt aus dem Regal genommen: \(copies.map(Self.name).joined(separator: ", "))")
    }
    /// Takes copies out of the shelf allocation entirely ("Ohne Regalplatz") or
    /// back in. Excluded copies are removed from their shelf and no longer count
    /// as waiting to be sorted in. Stored as `OptimizationExclusion` rows.
    func setExcluded(_ copies: [RecordCopy], _ excluded: Bool) throws {
        try save {
            if excluded { takeOut(copies) }
            try markExcluded(Set(copies.map(\.id)), excluded)
            // Deliberately kept out of the shelves: nothing left to look for.
            if excluded, try markMissing(Set(copies.map(\.id)), false) {
                AppLog.info("Regal", "Von der Suchliste genommen, weil „Ohne Regalplatz“ gesetzt wurde")
            }
        }
        AppLog.info("Regal", "\(excluded ? "Ohne Regalplatz" : "Wieder fürs Regal vorgesehen"): \(copies.map(Self.name).joined(separator: ", "))")
    }
    /// Whether any mark changed (a move into a shelf lifts "Ohne Regalplatz";
    /// the history keeps that, so undoing puts it back).
    @discardableResult private func markExcluded(_ ids: Set<UUID>, _ excluded: Bool) throws -> Bool {
        let existing = try context.fetch(FetchDescriptor<OptimizationExclusion>())
        if excluded {
            let added = ids.subtracting(existing.map(\.copyID))
            for id in added { context.insert(OptimizationExclusion(copyID: id)) }
            return !added.isEmpty
        }
        let cleared = existing.filter { ids.contains($0.copyID) }
        for row in cleared { context.delete(row) }
        return !cleared.isEmpty
    }
    /// Marks copies as "Gesucht" (they should stand in their shelf
    /// but weren't found there) or as found again. Only a note for the shelf
    /// page: shelf and position stay untouched. Stored as `MissingCopyMark` rows.
    func setMissing(_ copies: [RecordCopy], _ missing: Bool) throws {
        // Marks aren't part of a backup, and no place changes.
        do { try save(layoutChanged: false) { _ = try markMissing(Set(copies.map(\.id)), missing) } }
        catch { throw LibraryError.missingMarkNotSaved(found: !missing, error) }
        AppLog.info("Regal", "\(missing ? "Auf die Suchliste" : "Wieder gefunden"): \(copies.map(Self.name).joined(separator: ", "))")
    }
    /// Whether any mark changed, so callers can note it in the protocol.
    @discardableResult private func markMissing(_ ids: Set<UUID>, _ missing: Bool) throws -> Bool {
        let existing = try context.fetch(FetchDescriptor<MissingCopyMark>())
        if missing {
            let added = ids.subtracting(existing.map(\.copyID))
            for id in added { context.insert(MissingCopyMark(copyID: id)) }
            return !added.isEmpty
        }
        let cleared = existing.filter { ids.contains($0.copyID) }
        for row in cleared { context.delete(row) }
        return !cleared.isEmpty
    }
    /// Puts copies on the "Verkauf" list (to be sold some day) or takes them
    /// off it. Only a note: shelf and position stay untouched, and it isn't
    /// part of a backup. Stored as `SaleCopyMark` rows.
    func setForSale(_ copies: [RecordCopy], _ forSale: Bool) throws {
        try save(layoutChanged: false) { try markForSale(Set(copies.map(\.id)), forSale) }
        AppLog.info("Regal", "\(forSale ? "Zum Verkauf vorgemerkt" : "Nicht mehr zum Verkauf"): \(copies.map(Self.name).joined(separator: ", "))")
    }
    private func markForSale(_ ids: Set<UUID>, _ forSale: Bool) throws {
        let existing = try context.fetch(FetchDescriptor<SaleCopyMark>())
        if forSale {
            for id in ids.subtracting(existing.map(\.copyID)) { context.insert(SaleCopyMark(copyID: id)) }
        } else {
            for row in existing where ids.contains(row.copyID) { context.delete(row) }
        }
    }
    /// "Verkauft": the whole "Verkauf" list at once. The records leave
    /// their shelves and are kept out of them ("Ohne Regalplatz"), so they
    /// aren't offered for sorting in while they are still in the Discogs
    /// collection; the list is emptied. One transaction.
    func sellAllForSale() throws {
        var sold: [RecordCopy] = []
        try save {
            let marks = try context.fetch(FetchDescriptor<SaleCopyMark>())
            let ids = Set(marks.map(\.copyID))
            sold = try context.fetch(FetchDescriptor<RecordCopy>()).filter { ids.contains($0.id) }
            takeOut(sold)
            try markExcluded(Set(sold.map(\.id)), true)
            try markMissing(ids, false)
            // Marks of records a sync removed meanwhile go as well.
            for row in marks { context.delete(row) }
        }
        AppLog.info("Regal", "Verkauf abgeschlossen, aus dem Regal genommen und „Ohne Regalplatz“: \(sold.map(Self.name).joined(separator: ", "))")
    }
    func delete(_ copy: RecordCopy) throws {
        let description = "\(Self.name(copy)) aus \(copy.shelf.map(Self.name) ?? "ohne Fach")"
        try save {
            let shelf = copy.shelf; let release = copy.release
            let remaining = shelf.map { ordered($0, excluding: copy.id) } ?? []
            let isLast = release?.copies.filter { $0.id != copy.id }.isEmpty ?? false
            copy.shelf = nil; copy.release = nil; context.delete(copy)
            try markExcluded([copy.id], false)
            try markMissing([copy.id], false)
            try markForSale([copy.id], false)
            renumber(remaining)
            if isLast, let release {
                let wants = try context.fetch(FetchDescriptor<WantlistEntry>())
                if !wants.contains(where: { $0.release?.id == release.id }) { context.delete(release) }
            }
        }
        AppLog.info("Regal", "Gelöscht: \(description)")
    }
    /// Puts the shelf's records in alphabetical order (artist, then the
    /// chosen order for one artist's records, see `ShelfSecondaryOrder`).
    func sortAlphabetically(_ shelf: Shelf, by order: ShelfSecondaryOrder = .current) throws {
        let sorted = ShelfSortCheck.sortedCopies(shelf.copies, by: order)
        let moved = sorted.enumerated().filter { $1.positionInShelf != $0 + 1 }.count
        do { try save { renumber(sorted) } }
        catch { throw LibraryError.orderNotSaved(error) }
        AppLog.info("Regal", "\(Self.name(shelf)) sortiert nach Interpret, dann \(order.title): \(moved) von \(sorted.count) Positionen geändert")
    }
    func configure(_ shelf: Shelf, name: String, isReserved: Bool) throws {
        guard !isReserved || shelf.copies.isEmpty else { throw LibraryError.reservedNotEmpty }
        try save {
            shelf.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
            shelf.isReserved = isReserved
        }
        AppLog.info("Regal", "\(Self.name(shelf)): \(isReserved ? "gesperrt" : "nicht gesperrt")\(shelf.name.isEmpty ? "" : ", Name „\(shelf.name)“")")
    }

    // MARK: History ("Verlauf")

    /// Notes a change of place in the history; runs inside a `save`.
    /// `names`: `shelfNames(for:)`, taken before the change.
    @discardableResult private func record(_ copy: RecordCopy, from: Shelf?, position fromPosition: Int, to: Shelf?, position toPosition: Int,
                                           names: [UUID: String], clearedMissing: Bool = false, clearedExclusion: Bool = false,
                                           date: Date = .now) -> ShelfHistoryEntry {
        func name(_ shelf: Shelf) -> String { names[shelf.id] ?? Self.name(shelf) }
        let entry = ShelfHistoryEntry(
            copyID: copy.id, artist: copy.release?.displayArtist ?? "", title: copy.release?.displayTitle ?? "",
            fromShelfID: from?.id, fromPosition: from == nil ? 0 : fromPosition, fromName: from.map(name) ?? "",
            toShelfID: to?.id, toPosition: to == nil ? 0 : toPosition, toName: to.map(name) ?? "",
            clearedMissing: clearedMissing, clearedExclusion: clearedExclusion, date: date)
        context.insert(entry)
        return entry
    }

    /// Takes a change back: the record returns to where it stood before –
    /// its old compartment and position (or out of the shelves again, with
    /// "Gesucht" or "Ohne Regalplatz" as before). Only while the record still
    /// stands where the change put it, and only the newest change of a
    /// record; the entry stays in the history, marked as undone. One transaction.
    func undo(_ entry: ShelfHistoryEntry) throws {
        let check = try ShelfHistory.check(entry, in: context)
        if let blocker = check.blocker { throw LibraryError.undoNotPossible(blocker) }
        guard let copy = check.copy else { throw LibraryError.undoNotPossible(.recordGone) }
        let back = check.fromShelf
        var position = 0
        try save {
            let current = copy.shelf
            if let back {
                var destination = ordered(back, excluding: copy.id)
                position = min(max(entry.fromPosition, 1), destination.count + 1)
                copy.shelf = back
                destination.insert(copy, at: position - 1)
                if let current, current.id != back.id { renumber(ordered(current, excluding: copy.id)) }
                renumber(destination)
            } else {
                copy.shelf = nil; copy.positionInShelf = 0
                if let current { renumber(ordered(current, excluding: copy.id)) }
            }
            if entry.clearedMissing { try markMissing([copy.id], true) }
            if entry.clearedExclusion { try markExcluded([copy.id], true) }
            entry.undoneAt = .now
        }
        let to = back.map { "\(Self.name($0)), Position \(position)" } ?? "ohne Fach"
        AppLog.info("Regal", "Rückgängig: \(Self.name(copy)) wieder \(to)\(entry.clearedMissing ? " · wieder auf der Suchliste" : "")\(entry.clearedExclusion ? " · wieder „Ohne Regalplatz“" : "")")
    }

    /// Takes several changes back at once – a whole compartment moved or
    /// swapped: every record returns to its old compartment, in the order it
    /// stood there. All or nothing: only if each entry can be undone
    /// (`ShelfHistory.check`), in one transaction.
    ///
    /// `known`: the records and compartments when the caller holds them (the
    /// toast holds both compartments of a compartment move), so they aren't
    /// fetched – see `ShelfHistory.check(_:copies:shelves:in:)`.
    func undo(_ entries: [ShelfHistoryEntry], known: ShelfHistory.Known? = nil) throws {
        guard entries.count > 1 else {
            if let entry = entries.first { try undo(entry) }
            return
        }
        // One check for all (at most four fetches), not one per record.
        let check = try known.map { try ShelfHistory.check(entries, copies: $0.copies, shelves: $0.shelves, in: context) }
            ?? ShelfHistory.check(entries, in: context)
        if let blocker = check.blocker { throw LibraryError.undoNotPossible(blocker) }
        var back: [(entry: ShelfHistoryEntry, copy: RecordCopy, shelf: Shelf?)] = []
        for entry in entries {
            guard let copy = check.copies[entry.copyID] else { throw LibraryError.undoNotPossible(.recordGone) }
            back.append((entry, copy, entry.fromShelfID.flatMap { check.shelves[$0] }))
        }
        try save {
            let copies = back.map(\.copy)
            let ids = Set(copies.map(\.id))
            // Out first, so the records coming back don't count where they
            // go: in a swap each compartment still holds the other's.
            takeOut(copies)
            let returning = back.compactMap { item in item.shelf.map { (entry: item.entry, copy: item.copy, shelf: $0) } }
            for group in Dictionary(grouping: returning, by: { $0.shelf.id }).values {
                let shelf = group[0].shelf
                var destination = ordered(shelf).filter { !ids.contains($0.id) }
                for item in group.sorted(by: { $0.entry.fromPosition < $1.entry.fromPosition }) {
                    let position = min(max(item.entry.fromPosition, 1), destination.count + 1)
                    item.copy.shelf = shelf
                    destination.insert(item.copy, at: position - 1)
                }
                renumber(destination)
            }
            let missing = Set(back.filter { $0.entry.clearedMissing }.map(\.copy.id))
            let excluded = Set(back.filter { $0.entry.clearedExclusion }.map(\.copy.id))
            if !missing.isEmpty { try markMissing(missing, true) }
            if !excluded.isEmpty { try markExcluded(excluded, true) }
            let now = Date.now
            for item in back { item.entry.undoneAt = now }
        }
        AppLog.info("Regal", "Rückgängig: \(back.count) Platten wieder in ihren alten Fächern")
    }

    /// The compartments as the shelf page names them right now – "Flur ·
    /// A – Be", with the cabinet only when there is more than one – for the
    /// history, which keeps the names of the time: a swap trades two labels,
    /// a move may shift one, and later moves change them again. Taken before
    /// the change. Only the cabinets involved are labelled (a label depends
    /// on its cabinet's other compartments, never on another cabinet), and
    /// their ends are kept per compartment while its records stay the same
    /// (`ShelfLabelsCache`): only compartments that changed since are read
    /// again (2000 records, Debug: 5–11 ms).
    func shelfNames(for shelves: [Shelf?]) -> [UUID: String] {
        let wanted = shelves.compactMap { $0 }.filter { !$0.isDeleted && $0.modelContext != nil }
        guard !wanted.isEmpty else { return [:] }
        // Through the cabinets' relationship, not a fetch: fetching hands
        // back the compartments with their records to load again, and
        // reading them for the cache's fingerprints then took 30 ms more.
        var group: [Shelf] = []
        var seen = Set<UUID>()
        for shelf in wanted {
            guard let cabinet = shelf.cabinet else {
                // No cabinet yet (before the first is set up): that one alphabet.
                group = (try? context.fetch(FetchDescriptor<Shelf>(predicate: #Predicate { $0.cabinet == nil }))) ?? wanted
                seen = []
                break
            }
            if seen.insert(cabinet.id).inserted { group += cabinet.shelves }
        }
        let labels = Self.labelsCache.labels(for: group, style: ShelfRangeLabels.currentStyle)
        // The cabinet's name only when there are several, as on the shelf
        // page; a count, no records loaded.
        let several = ((try? context.fetchCount(FetchDescriptor<Cabinet>())) ?? 1) > 1
        var names: [UUID: String] = [:]
        for shelf in wanted {
            let prefix = several ? shelf.cabinet.map { ShelfLabels.prefix($0.name, inUse: shelf.isInUse) } ?? "" : ""
            names[shelf.id] = prefix + (labels[shelf.id] ?? shelf.title)
        }
        return names
    }
    private static let labelsCache = ShelfLabelsCache()

    /// For the protocol: which record, which compartment.
    static func name(_ copy: RecordCopy) -> String {
        "„\(copy.release?.displayArtist ?? "?") – \(copy.release?.displayTitle ?? "?")“"
    }
    static func name(_ shelf: Shelf) -> String {
        shelf.cabinet.map { "\($0.name) · \(shelf.numberText)" } ?? shelf.numberText
    }
}

#if DEBUG
extension Release {
    /// Previews and tests: a release with a random Discogs ID (in the app
    /// every release comes from Discogs with its real one).
    convenience init(artist: String, title: String) {
        self.init(discogsID: .random(in: 1_000_000...Int(Int32.max)), artist: artist, title: title)
    }
}
#endif
