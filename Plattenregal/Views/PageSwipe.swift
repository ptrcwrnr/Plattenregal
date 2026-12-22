import AppKit

/// Where two fingers have moved the pages of a `PageStack`: the page shown
/// and, beside it, the next one on the side it has in the switch. Only the
/// arithmetic; `PageStackView` moves the pages, `PageSwipeRecognizer` reads
/// the fingers.
struct PageSwipe<Page: Hashable> {
    /// The pages in the order of the switch.
    let order: [Page]
    let shown: Page
    /// How far the pages are moved, in page widths; positive to the right.
    private(set) var amount: CGFloat = 0

    init(order: [Page], shown: Page) {
        self.order = order
        self.shown = shown
    }

    /// The page coming in; nil at rest and past the first and last page.
    var neighbour: Page? { page(towards: amount) }

    private func page(towards amount: CGFloat) -> Page? {
        guard amount != 0, let index = order.firstIndex(of: shown) else { return nil }
        let next = index + (amount < 0 ? 1 : -1)
        return order.indices.contains(next) ? order[next] : nil
    }

    /// The side `page` lies on, seen from `other`: -1 left, 1 right, 0 the same.
    static func side(of page: Page, from other: Page, in order: [Page]) -> CGFloat {
        guard page != other, let index = order.firstIndex(of: page), let from = order.firstIndex(of: other) else { return 0 }
        return index < from ? -1 : 1
    }

    /// Follows the fingers by a part of a page width. Nothing comes after the
    /// last page or before the first, so there the page resists.
    mutating func move(by step: CGFloat) {
        let resists = page(towards: amount + step) == nil
        amount = min(max(amount + (resists ? step * AppStyle.swipeResistance : step), -1), 1)
    }

    /// The page to stay on once the fingers are lifted at `speed` (page widths
    /// per second): the next one if the page has come far enough, the speed
    /// counted on for a moment; a flick back always returns.
    func landing(speed: CGFloat) -> Page {
        let landing = amount + speed * AppStyle.swipeGlide
        guard let neighbour, landing * amount > 0, abs(landing) > AppStyle.swipeThreshold else { return shown }
        return neighbour
    }
}

/// Tells a sideways swipe with two fingers from scrolling and measures it.
/// Decided once per gesture, by its first movement: from then on a swipe
/// never scrolls, and scrolling never turns a page. Not after a few points
/// more: a list that has seen the first of them takes the rest of the gesture
/// for itself (AppKit's responsive scrolling), and no monitor hears of it.
struct PageSwipeGate {
    enum Step: Equatable {
        /// Not a swipe (or not yet): the event goes on to whatever scrolls.
        case pass
        /// The momentum the system adds to a swipe; the page has its own end.
        case swallow
        /// The gesture turned out to be a swipe; it has moved this far.
        case begin(CGFloat)
        case move(CGFloat)
        /// Fingers lifted, with their speed in points per second.
        case end(speed: CGFloat)
    }

    private enum Gesture { case none, undecided, swipe }
    private var gesture = Gesture.none
    private var speed: CGFloat = 0
    private var lastMove: TimeInterval = 0

    /// `allowed` is asked at most once per gesture, when it turns out to run
    /// sideways, with its direction.
    mutating func feed(phase: NSEvent.Phase, momentum: NSEvent.Phase, x: CGFloat, y: CGFloat,
                       at time: TimeInterval, allowed: (CGFloat) -> Bool) -> Step {
        if !momentum.isEmpty {
            return gesture == .swipe ? .swallow : .pass
        }
        if phase.contains(.began) { gesture = .undecided }
        if phase.contains(.ended) || phase.contains(.cancelled) {
            guard gesture == .swipe else { gesture = .none; return .pass }
            // Still `.swipe`, for the momentum that follows. Fingers that
            // rested before they were lifted don't push.
            let rested = phase.contains(.cancelled) || time - lastMove > AppStyle.swipeRest
            return .end(speed: rested ? 0 : speed)
        }
        // A mouse wheel has no phase.
        guard phase.contains(.began) || phase.contains(.changed) else { return .pass }
        switch gesture {
        case .none:
            return .pass
        case .undecided:
            guard x != 0 || y != 0 else { return .pass }
            guard abs(x) > abs(y), allowed(x) else { gesture = .none; return .pass }
            gesture = .swipe
            speed = 0
            lastMove = time
            return .begin(x)
        case .swipe:
            let elapsed = time - lastMove
            if elapsed > 0 { speed = (speed + x / elapsed) / 2 }
            lastMove = time
            return .move(x)
        }
    }
}

/// Reads the scroll events of a page stack's window: SwiftUI has no gesture
/// for two fingers moving sideways over a vertical `ScrollView`.
final class PageSwipeRecognizer {
    /// Asked once per gesture; false leaves it to the page.
    var allowed: () -> Bool = { true }
    var begin: () -> Void = {}
    var move: (CGFloat) -> Void = { _ in }
    var end: (CGFloat) -> Void = { _ in }
    private var gate = PageSwipeGate()
    private var monitor: Any?

    /// Follows `view`'s window from now on; without one it stops.
    func follow(_ view: NSView) {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        gate = PageSwipeGate()
        guard view.window != nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self, weak view] event in
            guard let self, let view, let window = view.window, event.window === window else { return event }
            return self.takes(event, over: view, in: window) ? nil : event
        }
        #if DEBUG
        PageSwipePreview.send = { [weak self, weak view] event in
            guard let self, let view, let window = view.window, !self.takes(event, over: view, in: window) else { return }
            window.sendEvent(event)
        }
        #endif
    }

    private func takes(_ event: NSEvent, over view: NSView, in window: NSWindow) -> Bool {
        let step = gate.feed(phase: event.phase, momentum: event.momentumPhase,
                             x: event.scrollingDeltaX, y: event.scrollingDeltaY, at: event.timestamp) { x in
            allowed() && window.attachedSheet == nil && !Self.showsPopover(window)
                && view.bounds.contains(view.convert(event.locationInWindow, from: nil))
                && !Self.scrolls(sideways: x, at: event.locationInWindow, in: window)
        }
        switch step {
        case .pass: return false
        case .swallow: return true
        case .begin(let x): begin(); move(x); return true
        case .move(let x): move(x); return true
        // Handed on as well: a scroll view under the pointer heard the
        // gesture begin and would wait for its end.
        case .end(let speed): end(speed); return false
        }
    }

    /// A popover hangs on something of the page and would stay behind.
    private static func showsPopover(_ window: NSWindow) -> Bool {
        window.childWindows?.contains { $0.isVisible && String(describing: type(of: $0)).contains("Popover") } ?? false
    }

    /// Whether something under the pointer can itself still scroll that way,
    /// e.g. a list whose columns are wider than its card.
    private static func scrolls(sideways x: CGFloat, at point: NSPoint, in window: NSWindow) -> Bool {
        var view = window.contentView?.hitTest(point)
        while let current = view {
            if let scroll = current as? NSScrollView, hasRoom(in: scroll, sideways: x) { return true }
            view = current.superview
        }
        return false
    }

    /// Whether the content can follow fingers moving by `x` (right is positive).
    static func hasRoom(in scroll: NSScrollView, sideways x: CGFloat) -> Bool {
        guard let document = scroll.documentView else { return false }
        let clip = scroll.contentView
        return x > 0
            ? clip.bounds.minX > document.frame.minX - clip.contentInsets.left + 1
            : clip.bounds.maxX < document.frame.maxX + clip.contentInsets.right - 1
    }
}

#if DEBUG
/// Swiping without a trackpad: `--preview-swipe=-12x40,wait,12x5,0x-9x30`
/// plays gestures into the main window 3 s after launch, one after the
/// other – points per event sideways (and, in the middle, up and down) and
/// the number of events, 8 ms apart; `wait` rests for a second, `hold` keeps
/// the fingers of the gesture before it down for a second.
enum PageSwipePreview {
    /// Hands an event to the pages as if it came from the trackpad. Not
    /// through the app's event queue: made here, it belongs to no window.
    static var send: (NSEvent) -> Void = { _ in }

    static func playIfRequested() async {
        let flag = "--preview-swipe="
        guard let raw = ProcessInfo.processInfo.arguments.first(where: { $0.hasPrefix(flag) }) else { return }
        try? await Task.sleep(for: .seconds(3))
        let steps = raw.dropFirst(flag.count).split(separator: ",")
        for (index, step) in steps.enumerated() {
            let numbers = step.split(separator: "x").compactMap { Int32($0) }
            guard numbers.count >= 2, let count = numbers.last else {
                try? await Task.sleep(for: .seconds(1))
                if step == "hold" { post(0, 0, phase: 4) }
                continue
            }
            // Fingers put down, as a trackpad reports it first: a scroll view
            // under the pointer shows its scroll bar then.
            post(0, 0, phase: 128)
            try? await Task.sleep(for: .milliseconds(100))
            post(0, 0, phase: 1)
            for _ in 0..<count {
                post(numbers[0], numbers.count > 2 ? numbers[1] : 0, phase: 2)
                try? await Task.sleep(for: .milliseconds(8))
            }
            if steps.indices.contains(index + 1), steps[index + 1] == "hold" { continue }
            post(0, 0, phase: 4)
        }
    }

    private static func post(_ x: Int32, _ y: Int32, phase: Int64) {
        guard let window = NSApp.windows.first(where: { $0.isVisible && $0.toolbar != nil }), let screen = NSScreen.screens.first,
              let event = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: y, wheel2: x, wheel3: 0) else { return }
        event.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
        event.setIntegerValueField(.scrollWheelEventScrollPhase, value: phase)
        // Without a window, an event's place on the screen passes for its
        // place in the window: the middle, from the bottom left.
        event.location = CGPoint(x: window.frame.width / 2, y: screen.frame.maxY - window.frame.height / 2)
        event.timestamp = clock_gettime_nsec_np(CLOCK_UPTIME_RAW)
        if let event = NSEvent(cgEvent: event) { send(event) }
    }
}
#endif
