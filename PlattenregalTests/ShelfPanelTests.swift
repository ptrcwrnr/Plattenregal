import Foundation
import SwiftData
import Testing
@testable import Plattenregal

extension AllTests {
    /// The panel over the shelf page and its round buttons: a button closes
    /// only its own panel, any other panel is switched (see `ShelfPanel.button`).
    @MainActor struct ShelfPanelTests {
        private func compartment() throws -> (ModelContainer, Shelf) {
            let container = try LibraryStorage.makeContainer(inMemory: true)
            let cabinet = try #require(try CabinetService(context: container.mainContext).cabinets().first)
            return (container, cabinet.orderedShelves[0])
        }

        @Test func historyBelongsToItsButton() {
            #expect(ShelfPanel.history(ShelfHistoryRequest()).button == .history)
        }

        @Test func onlyTheRackWideAssignmentBelongsToSortingIn() throws {
            let (container, shelf) = try compartment()
            defer { _ = container }
            #expect(ShelfPanel.assignment(ShelfAssignmentSession(shelf: nil)).button == .sortingIn)
            // "Platte hinzufügen" of a compartment: "Einsortieren" switches to its own panel.
            #expect(ShelfPanel.assignment(ShelfAssignmentSession(shelf: shelf)).button == nil)
        }

        @Test func sortCheckBelongsToNoButton() throws {
            let (container, shelf) = try compartment()
            defer { _ = container }
            #expect(ShelfPanel.sortCheck(ShelfSortCheckRequest(shelf: shelf)).button == nil)
        }

        /// The panel fades over when its id changes: each opening is a new one.
        @Test func everyOpeningIsANewPanel() {
            let session = ShelfAssignmentSession(shelf: nil)
            #expect(ShelfPanel.assignment(session).id == session.id)
            #expect(ShelfPanel.history(ShelfHistoryRequest()).id != ShelfPanel.history(ShelfHistoryRequest()).id)
        }
    }
}

extension AllTests {
    /// The search behind the record in the menu bar: a click holds a match
    /// instead of opening the main window, the place reads "Pos. x von y",
    /// and the panel sits at the top in the middle or in the top right corner.
    @MainActor struct QuickSearchTests {
        private func search(_ titles: [String]) throws -> (ModelContainer, ShelfQuickSearchModel, Shelf) {
            let container = try LibraryStorage.makeContainer(inMemory: true)
            let cabinet = try #require(try CabinetService(context: container.mainContext).cabinets().first)
            let shelf = cabinet.orderedShelves[0]
            let positions = PositionService(context: container.mainContext)
            for title in titles {
                try positions.insert(release: Release(artist: "Abba", title: title), shelf: shelf, position: shelf.copies.count + 1)
            }
            return (container, ShelfQuickSearchModel(context: container.mainContext), shelf)
        }

        @Test func aClickHoldsTheMatchAgainstThePointer() throws {
            let (container, model, _) = try search(["Arrival", "Gold", "Voulez-Vous"])
            defer { _ = container }
            model.text = "abba"
            let ids = model.matches.map(\.id)
            try #require(ids.count == 3)
            #expect(model.highlighted == ids[0] && model.pinned == nil)

            // The pointer picks while nothing is held.
            model.hover(model.matches[1])
            #expect(model.highlighted == ids[1])

            // Held: the pointer passing over other rows leaves it.
            model.togglePin(model.matches[1])
            #expect(model.pinned == ids[1] && model.highlighted == ids[1])
            model.hover(model.matches[2])
            model.hover(model.matches[0])
            #expect(model.highlighted == ids[1])

            // Clicking another row holds that one; the arrow keys take the hold along.
            model.togglePin(model.matches[0])
            #expect(model.pinned == ids[0] && model.highlighted == ids[0])
            model.move(1)
            #expect(model.pinned == ids[1] && model.highlighted == ids[1])

            // Again on the held one: lets go, the pointer picks again.
            model.togglePin(model.matches[1])
            #expect(model.pinned == nil)
            model.hover(model.matches[2])
            #expect(model.highlighted == ids[2])
        }

        /// A list cut short by the screen scrolls to the match under the
        /// arrow keys (`keyMoves`), never to the one under the pointer – that
        /// would move the rows under it.
        @Test func onlyTheArrowKeysScrollTheList() throws {
            let (container, model, _) = try search(["Arrival", "Gold", "Voulez-Vous"])
            defer { _ = container }
            model.text = "abba"
            try #require(model.matches.count == 3)
            model.hover(model.matches[2])
            #expect(model.keyMoves == 0)
            model.move(-1)
            model.move(1)
            #expect(model.keyMoves == 2)
            // At the end of the list too: the match stays, it is scrolled to.
            model.move(1)
            #expect(model.keyMoves == 3 && model.highlighted == model.matches[2].id)
        }

        @Test func aHoldEndsWhenTheMatchIsGoneOrTheSearchStartsAgain() throws {
            let (container, model, _) = try search(["Arrival", "Gold"])
            defer { _ = container }
            model.text = "abba"
            let gold = try #require(model.matches.first { $0.release?.displayTitle == "Gold" })
            model.togglePin(gold)

            // Still a match: still held, and the one the rack shows.
            model.text = "abba gold"
            #expect(model.pinned == gold.id && model.highlighted == gold.id)
            // No longer a match: let go.
            model.text = "abba arrival"
            #expect(model.pinned == nil)
            #expect(model.highlighted == model.matches.first?.id)

            model.togglePin(try #require(model.matches.first))
            model.text = ""
            #expect(model.pinned == nil && model.highlighted == nil)
            model.text = "abba"
            model.togglePin(try #require(model.matches.first))
            _ = model.place(of: try #require(model.matches.first))
            model.reset()
            // Nothing left from the search: no text, no matches, no hold.
            #expect(model.pinned == nil && model.highlighted == nil)
            #expect(model.text.isEmpty && model.matches.isEmpty && model.results.hidden == 0)
        }

        /// What the shelf page and the menu bar both show: placed matches in
        /// their order, cut at the limit, the ones without a shelf apart, and
        /// the compartments to keep lit – also for matches beyond the limit.
        @Test func bothSearchesFindPlacedAndUnplacedRecords() throws {
            let (container, _, shelf) = try search(["Arrival", "Gold", "Voulez-Vous"])
            defer { _ = container }
            let context = container.mainContext
            let positions = PositionService(context: context)
            let waiting = try positions.insert(release: Release(artist: "Abba", title: "Waterloo"), shelf: shelf, position: 4)
            let keptOut = try positions.insert(release: Release(artist: "Abba", title: "Super Trouper"), shelf: shelf, position: 5)
            try positions.unplace([waiting, keptOut])
            try positions.setExcluded([keptOut], true)
            let records = LibraryRecords.of(context)

            let found = ShelfSearchResults.search("abba", in: records, placedLimit: 2, unplacedLimit: 2)
            #expect(found.placed.map { $0.release?.title } == ["Arrival", "Gold"])
            #expect(found.unplaced.map(\.id) == [waiting.id])
            #expect(found.hidden == 1)
            #expect(found.litShelfIDs == [shelf.id])

            // Sorted in meanwhile: the shared index stays, the place is read afresh.
            try positions.move(waiting, to: shelf, position: 4)
            #expect(ShelfSearchResults.search("waterloo", in: records).placed.map(\.id) == [waiting.id])

            #expect(ShelfSearchResults.search("moby", in: records).litShelfIDs == [])
            // Not searching: nothing is dimmed.
            #expect(ShelfSearchResults.search("  ", in: records).litShelfIDs == nil)
        }

        /// The search shares the collection page's index: a tracklist loaded
        /// later is found once it is reported, without opening anything else.
        @Test func aTracklistLoadedLaterIsFound() throws {
            let (container, model, _) = try search(["Arrival", "Gold"])
            defer { _ = container }
            model.text = "dancing queen"
            #expect(model.matches.isEmpty)
            let gold = try #require(LibraryRecords.of(container.mainContext).copies.first { $0.release?.title == "Gold" })
            gold.release?.tracks = [Track(position: "A1", title: "Dancing Queen", duration: "3:51")]
            try container.mainContext.save()
            LibraryChanges.shared.tracksDidChange()
            model.refresh()
            #expect(model.matches.map(\.id) == [gold.id])
        }

        /// "Pos. 2 von 3": out of the records in the compartment; one that
        /// only belongs there would be one more; never fewer than the position.
        @Test func thePlaceSaysOutOfHowMany() throws {
            let (container, model, shelf) = try search(["Arrival", "Gold", "Voulez-Vous"])
            defer { _ = container }
            #expect(shelf.recordCount() == 3)
            let first = try #require(shelf.copies.first)
            #expect(shelf.recordCount(excluding: first.id) == 2)
            #expect(shelf.positionText(2) == String(localized: "Pos. \(2) von \(3)"))
            #expect(shelf.positionText(4, joining: true) == String(localized: "Pos. \(4) von \(4)"))
            #expect(shelf.positionText(9) == String(localized: "Pos. \(9) von \(9)"))

            model.text = "gold"
            let gold = try #require(model.matches.first)
            let place = try #require(model.place(of: gold))
            #expect(place.placed && place.position == gold.positionInShelf)

            // The search counts each compartment once per data state – and
            // again once a record is sorted in or taken out.
            #expect(model.recordCount(in: shelf) == 3)
            let positions = PositionService(context: container.mainContext)
            try positions.insert(release: Release(artist: "Abba", title: "Waterloo"), shelf: shelf, position: 1)
            #expect(model.recordCount(in: shelf) == 4)
            let other = try #require(try CabinetService(context: container.mainContext).cabinets().first?.orderedShelves[1])
            try positions.move(gold, to: other, position: 1)
            #expect(model.recordCount(in: shelf) == 3)
            #expect(model.recordCount(in: other) == 1)
        }

        /// A MacBook screen, the menu bar 33 pt high: in the middle under the
        /// notch, or in the corner as far from the right edge as from the bar –
        /// from the Dock's edge when it sits on the right.
        @Test func thePanelSitsInTheMiddleOrInTheTopRightCorner() {
            let screen = CGRect(x: 0, y: 0, width: 1512, height: 982)
            let visible = CGRect(x: 0, y: 0, width: 1512, height: 949)
            let width: CGFloat = 320, gap = AppStyle.tightSpacing
            let middle = ShelfQuickSearch.surfaceCorner(width: width, screen: screen, visible: visible, position: .center)
            #expect(middle == CGPoint(x: 756 - 160, y: 949 - gap))
            let corner = ShelfQuickSearch.surfaceCorner(width: width, screen: screen, visible: visible, position: .topRight)
            #expect(corner == CGPoint(x: 1512 - width - gap, y: 949 - gap))
            let besideDock = CGRect(x: 0, y: 0, width: 1450, height: 949)
            #expect(ShelfQuickSearch.surfaceCorner(width: width, screen: screen, visible: besideDock, position: .topRight).x == 1450 - width - gap)
            // A second screen to the left: its own middle and corner.
            let left = CGRect(x: -1920, y: 0, width: 1920, height: 1080)
            let leftVisible = CGRect(x: -1920, y: 0, width: 1920, height: 1055)
            let leftMiddle: CGFloat = -1920 + 960 - 160
            #expect(ShelfQuickSearch.surfaceCorner(width: width, screen: left, visible: leftVisible, position: .center).x == leftMiddle)
            #expect(ShelfQuickSearch.surfaceCorner(width: width, screen: left, visible: leftVisible, position: .topRight).x == -width - gap)
        }
    }
}

extension AllTests {
    /// The next move in "Sortierung prüfen" lighting up: within a run first
    /// the record's place, then its new place – as one animation handed to
    /// the system.
    @MainActor struct SortMoveGlowTests {
        @Test func firstTheRecordsPlaceThenItsNewOne() {
            #expect(SortMoveGlow.glow(at: 0) == .none)
            let early = SortMoveGlow.glow(at: 0.2)
            #expect(early.source > 0 && early.target == 0)
            let late = SortMoveGlow.glow(at: 0.8)
            #expect(late.source == 0 && late.target > 0)
            // Overlapping in the middle, so it reads as one movement.
            let middle = SortMoveGlow.glow(at: 0.5)
            #expect(middle.source > 0 && middle.target > 0)
            // Each at its brightest in the middle of its part.
            #expect(abs(SortMoveGlow.glow(at: 0.3).source - 1) < 1e-9)
            #expect(abs(SortMoveGlow.glow(at: 0.7).target - 1) < 1e-9)
            #expect(SortMoveGlow.glow(at: 1) == .none)
        }

        @Test func itStaysWithinItsRange() {
            for step in 0...400 {
                let glow = SortMoveGlow.glow(at: Double(step) / 400)
                #expect((0...1).contains(glow.source) && (0...1).contains(glow.target))
            }
        }

        @Test func outsideARunOrOddValuesLightNothing() {
            for progress in [-1, 1.5, .nan, .infinity, -.infinity] {
                #expect(SortMoveGlow.glow(at: progress) == .none)
            }
        }

        /// The animation of one run handed to the system: from 0 to 1,
        /// always forwards, each frame the glow of its moment, dark at both ends.
        @Test func theKeyframesFollowTheGlowOverARun() {
            let frames = SortMoveGlow.keyframes()
            #expect(frames.count == 61)
            #expect(frames.first?.time == 0 && frames.last?.time == 1)
            for (a, b) in zip(frames, frames.dropFirst()) { #expect(b.time > a.time) }
            for frame in frames { #expect(frame.glow == SortMoveGlow.glow(at: frame.time)) }
            #expect(frames.first?.glow == SortMoveGlow.Glow.none && frames.last?.glow == SortMoveGlow.Glow.none)
            // Both reach full brightness on a frame.
            #expect(abs((frames.map(\.glow.source).max() ?? 0) - 1) < 1e-9)
            #expect(abs((frames.map(\.glow.target).max() ?? 0) - 1) < 1e-9)
        }

        /// The last run ends as the marks stand still: the record's place
        /// stays lit from its brightest on, its new place goes back as usual.
        @Test func theLastRunEndsWithTheRecordsPlaceLit() {
            let usual = SortMoveGlow.keyframes(), last = SortMoveGlow.keyframes(last: true)
            #expect(last.count == usual.count)
            for (a, b) in zip(usual, last) {
                #expect(a.time == b.time && a.glow.target == b.glow.target)
                #expect(b.glow.source == (a.time >= 0.3 ? 1 : a.glow.source))
            }
            #expect(last.first?.glow == SortMoveGlow.Glow.none)
            #expect(last.last?.glow == SortMoveGlow.Glow(source: 1, target: 0))
            // No jump where it stays lit: it is at its brightest there anyway.
            let peak = usual.first { abs($0.time - 0.3) < 1e-9 }
            #expect(abs((peak?.glow.source ?? 0) - 1) < 1e-9)
            #expect(SortMoveGlow.keyframes(steps: 0, last: true).last?.glow == SortMoveGlow.Glow(source: 1, target: 0))
        }

        @Test func noStepsStillGiveAWholeRun() {
            let frames = SortMoveGlow.keyframes(steps: 0)
            #expect(frames.count == 2 && frames.first?.time == 0 && frames.last?.time == 1)
            #expect(frames.allSatisfy { $0.glow == .none })
        }
    }
}
