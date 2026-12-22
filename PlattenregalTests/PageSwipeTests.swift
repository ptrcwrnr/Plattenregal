import AppKit
import Testing
@testable import Plattenregal

extension AllTests {
    /// Swiping from page to page: the arithmetic (`PageSwipe`) and telling a
    /// swipe from scrolling (`PageSwipeGate`).
    @MainActor struct PageSwipeTests {
        private func swipe(from page: Int, by amounts: CGFloat...) -> PageSwipe<Int> {
            var swipe = PageSwipe(order: [1, 2, 3, 4], shown: page)
            for amount in amounts { swipe.move(by: amount) }
            return swipe
        }

        @Test func fingersToTheLeftBringTheNextPageAndToTheRightTheOneBefore() {
            #expect(swipe(from: 2).neighbour == nil)
            #expect(swipe(from: 2, by: -0.1).neighbour == 3)
            #expect(swipe(from: 2, by: 0.1).neighbour == 1)
            // A change of mind passes over the page shown to the other side.
            #expect(swipe(from: 2, by: -0.1, 0.3).neighbour == 1)
        }

        @Test func aPageTurnsFarEnoughOrWithAFlick() {
            #expect(swipe(from: 2, by: -0.4).landing(speed: 0) == 3)
            #expect(swipe(from: 2, by: -0.3).landing(speed: 0) == 2)
            #expect(swipe(from: 2, by: -0.1).landing(speed: -3) == 3)
            // Flicked back at the end: stays, and never lands on the other side.
            #expect(swipe(from: 2, by: -0.4).landing(speed: 1) == 2)
            #expect(swipe(from: 2, by: -0.1).landing(speed: 5) == 2)
        }

        @Test func theFirstAndLastPageResist() {
            let first = swipe(from: 1, by: 0.4), last = swipe(from: 4, by: -0.4)
            #expect(first.amount == 0.4 * AppStyle.swipeResistance)
            #expect(last.amount == -0.4 * AppStyle.swipeResistance)
            #expect(first.landing(speed: 9) == 1)
            #expect(last.landing(speed: -9) == 4)
            #expect(swipe(from: 2, by: -0.8, -0.8).amount == -1)
        }

        // MARK: Gate

        private func steps(_ events: [(phase: NSEvent.Phase, momentum: NSEvent.Phase, x: CGFloat, y: CGFloat)],
                           allowed: Bool = true) -> [PageSwipeGate.Step] {
            var gate = PageSwipeGate()
            return events.enumerated().map { index, event in
                gate.feed(phase: event.phase, momentum: event.momentum, x: event.x, y: event.y,
                          at: Double(index) * 0.01) { _ in allowed }
            }
        }

        @Test func aSidewaysGestureTurnsPagesUntilItsMomentumEnds() {
            let result = steps([(.began, [], -2, 0), (.changed, [], -3, 1), (.changed, [], -10, 8), (.ended, [], 0, 0),
                                ([], .began, -9, 0), ([], .ended, 0, 0)])
            #expect(result == [.pass, .begin(-5), .move(-10), .end(speed: -500), .swallow, .swallow])
        }

        @Test func scrollingStaysScrollingHoweverFarItSwerves() {
            let result = steps([(.began, [], 1, 5), (.changed, [], 40, 0), (.ended, [], 0, 0), ([], .began, 5, 9)])
            #expect(result.allSatisfy { $0 == .pass })
        }

        @Test func aMouseWheelNeverTurnsAPageAndStillScrollsAfterASwipe() {
            let result = steps([([], [], 9, 0), (.began, [], 9, 0), (.ended, [], 0, 0), ([], [], 0, 4)])
            #expect(result == [.pass, .begin(9), .end(speed: 0), .pass])
        }

        @Test func whatScrollsSidewaysItselfKeepsTheGesture() {
            let result = steps([(.began, [], 9, 0), (.changed, [], 9, 0), (.ended, [], 0, 0)], allowed: false)
            #expect(result == [.pass, .pass, .pass])
        }

        @Test func fingersThatRestedDoNotPush() {
            var gate = PageSwipeGate()
            #expect(gate.feed(phase: .began, momentum: [], x: 9, y: 0, at: 0) { _ in true } == .begin(9))
            #expect(gate.feed(phase: .changed, momentum: [], x: 20, y: 0, at: 0.01) { _ in true } == .move(20))
            #expect(gate.feed(phase: .ended, momentum: [], x: 0, y: 0, at: 0.5) { _ in true } == .end(speed: 0))
        }

        @Test func onlyAListWiderThanItsPlaceHasRoom() {
            let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 100, height: 100))
            let document = NSView(frame: NSRect(x: 0, y: 0, width: 100, height: 400))
            scroll.documentView = document
            #expect(!PageSwipeRecognizer.hasRoom(in: scroll, sideways: -5))
            #expect(!PageSwipeRecognizer.hasRoom(in: scroll, sideways: 5))
            document.frame.size.width = 200
            #expect(PageSwipeRecognizer.hasRoom(in: scroll, sideways: -5))
            #expect(!PageSwipeRecognizer.hasRoom(in: scroll, sideways: 5))
        }
    }
}
