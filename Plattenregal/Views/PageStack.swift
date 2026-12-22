import SwiftUI
import SwiftData
import AppKit

/// Shows one of several pages and keeps all of them alive, so every page keeps
/// its data, sorting, scroll position and search while another one is shown.
///
/// Each page lives in its own hosting view that stays in the window the whole
/// time; switching only moves and fades the layers (see `PageHostingView`,
/// `PageStackView.show`). A SwiftUI
/// `ZStack` with `.opacity(0)` did the same visually, but SwiftUI takes fully
/// transparent content out of the window: every switch tore down and rebuilt
/// the AppKit views behind tables and scroll views (100–200 ms on the main
/// thread) and the fade then redrew whole pages in every frame. Here the switch
/// is pure Core Animation of what is already drawn.
///
/// - The pages lie side by side in the order of the switch. Two fingers on
///   the trackpad push them left and right (`PageSwipe`); a click or shortcut
///   lets them glide there by themselves.
/// - The selection is a `PageSelection` object, not a value: switching then
///   updates only the views that read it (the switch control, the pages'
///   visibility) instead of the view owning the pages – which would push its
///   environment into every page again and make each text re-check it.
/// - `content` is built once per page, and each page is its own view graph.
///   State shared with a page must live in an `@Observable` object that the
///   page gets and reads itself. A binding handed in keeps the value it had
///   when the page was built – whether to `@State` or from `Bindable`.
/// - Each page is its own SwiftUI root: of the surrounding environment it only
///   gets `pageVisibility` (shown, and its parent page shown too) and
///   `searchRequests`. Everything else it needs (model context, appearance,
///   settings store) `content` sets itself – see `appPageEnvironment`.
/// - Nothing in a page's environment changes on a switch: a changed value at
///   the top of a page makes SwiftUI re-check it for every text and control
///   below. Views that care ask `pageVisibility` (see `trackPageActivity`).
/// - A page that isn't shown gets no clicks, shortcuts, focus or VoiceOver.
/// - At launch only the page shown is built right away; the others follow
///   one by one once the window stands (or at once when switched to first).
///   Building all four up front kept the main thread busy for another ~0.6 s
///   with a large collection before the window answered.
/// - Hidden pages follow a new window size only once it rests; while macOS
///   animates the window frame (snapping to an edge, zooming), the page
///   shown waits for the end too (see `PageStackView.resizeSubviews`).
struct PageStack<Page: Hashable, Content: View>: View {
    let pages: [Page]
    let selection: PageSelection<Page>
    /// Whether two fingers may turn the page right now; asked per swipe.
    let swipes: () -> Bool
    @ViewBuilder let content: (Page) -> Content

    var body: some View {
        // `content` is only used once per page, so two stacks with the same
        // pages and selection are the same – whoever rebuilt this view.
        PageStackRepresentable(pages: pages, selection: selection, swipes: swipes, content: content).equatable()
    }
}

/// Which page a `PageStack` shows. Keep it in `@State` of the view that owns
/// the stack; controls take the object and bind to it with `@Bindable`.
@Observable final class PageSelection<Page: Hashable> {
    var current: Page
    init(_ page: Page) { current = page }
}

/// Whether one page of a stack is shown, its parent page included (for stacks
/// inside a page). Asking it goes through Observation, so the asking view
/// updates when the answer changes. Compared by identity: one per page, for
/// the page's whole life.
final class PageVisibility: Equatable {
    private let shown: () -> Bool
    fileprivate init(_ shown: @escaping () -> Bool) { self.shown = shown }
    var isShown: Bool { shown() }
    static func == (a: PageVisibility, b: PageVisibility) -> Bool { a === b }
}

private struct PageVisibilityKey: EnvironmentKey {
    static let defaultValue: PageVisibility? = nil
}
extension EnvironmentValues {
    /// The page this view is on, set by `PageStack`; nil outside of one
    /// (counts as shown). Stacks inside a page follow it.
    fileprivate(set) var pageVisibility: PageVisibility? {
        get { self[PageVisibilityKey.self] }
        set { self[PageVisibilityKey.self] = newValue }
    }
}

private struct PageStackRepresentable<Page: Hashable, Content: View>: NSViewRepresentable, Equatable {
    let pages: [Page]
    let selection: PageSelection<Page>
    let swipes: () -> Bool
    let content: (Page) -> Content

    static func == (a: Self, b: Self) -> Bool { a.pages == b.pages && a.selection === b.selection }

    func makeNSView(context: Context) -> PageStackView<Page> {
        let view = PageStackView<Page>()
        // Both are objects set once for the window, never replaced: the pages
        // follow them through Observation, not through environment updates.
        let parent = context.environment.pageVisibility
        let searchRequests = context.environment.searchRequests
        for page in pages {
            let visibility = PageVisibility { [selection] in
                (parent?.isShown ?? true) && selection.current == page
            }
            view.add(page) { PageHost(visibility: visibility, searchRequests: searchRequests, content: content(page)) }
        }
        view.recognizer.allowed = swipes
        view.choose = { [selection] in selection.current = $0 }
        Self.follow(selection, in: view)
        view.buildRemainingPages()
        return view
    }

    /// Nothing to do: the stack never changes (see `==`), switches arrive
    /// through `follow`.
    func updateNSView(_ view: PageStackView<Page>, context: Context) {}

    /// Fills whatever space it is offered. Without this, SwiftUI asks AppKit
    /// for the stack's fitting size, which lays out every page to find it.
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: PageStackView<Page>, context: Context) -> CGSize? {
        proposal.replacingUnspecifiedDimensions()
    }

    /// Shows the selected page now and after every change of the selection.
    private static func follow(_ selection: PageSelection<Page>, in view: PageStackView<Page>) {
        let page = withObservationTracking { selection.current } onChange: { [weak view] in
            // Called before the change is stored; show it once it is.
            DispatchQueue.main.async { if let view { follow(selection, in: view) } }
        }
        view.show(page)
    }
}

/// Root of one page's hosting view: which page it is (for whoever asks
/// whether it is shown) and where ⌘F requests come from.
private struct PageHost<Content: View>: View {
    let visibility: PageVisibility
    let searchRequests: SearchRequests?
    let content: Content
    var body: some View {
        content
            .environment(\.pageVisibility, visibility)
            .environment(\.searchRequests, searchRequests)
            // Invisible pages stay in the window (see `PageHostingView`).
            .accessibilityHidden(!visibility.isShown)
    }
}

extension View {
    /// What every page of a `PageStack` needs from the app around it: the
    /// app's look, its settings store and the database.
    func appPageEnvironment(_ context: ModelContext, windowBackground: Bool = true) -> some View {
        appAppearance(windowBackground: windowBackground)
            .defaultAppStorage(AppDefaults.store)
            .modelContext(context)
    }
}

final class PageStackView<Page: Hashable>: NSView {
    fileprivate(set) var hosts: [Page: any PageHosting] = [:]
    /// Pages not built yet (see `host(for:)`).
    private var builders: [Page: () -> any PageHosting] = [:]
    /// The pages in the order of the switch, for building them one by one.
    private var order: [Page] = []
    private var shown: Page?

    override var isFlipped: Bool { true }

    fileprivate func add<Root: View>(_ page: Page, root: @escaping () -> Root) {
        order.append(page)
        builders[page] = { [unowned self] in self.makeHost(root()) }
    }

    /// The page's hosting view, built on first use.
    private func host(for page: Page) -> (any PageHosting)? {
        if let host = hosts[page] { return host }
        guard let build = builders.removeValue(forKey: page) else { return nil }
        let host = build()
        hosts[page] = host
        return host
    }

    /// The pages not shown yet, one at a time whenever the main thread has
    /// nothing else to do: each is ready by the time anyone switches to it,
    /// and none of them holds up the first window.
    fileprivate func buildRemainingPages(after delay: TimeInterval = 0.8) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            // Once the run loop is about to wait for the next event.
            let observer = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.beforeWaiting.rawValue, false, 0) { _, _ in
                MainActor.assumeIsolated {
                    guard let self, let next = self.order.first(where: { self.hosts[$0] == nil }) else { return }
                    _ = self.host(for: next)
                    self.buildRemainingPages(after: 0.2)
                }
            }
            CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .defaultMode)
        }
    }

    private func makeHost<Root: View>(_ root: Root) -> any PageHosting {
        let host = PageHostingView(rootView: root)
        // The page fills the stack; it must not push its own size onto the window.
        host.sizingOptions = []
        // Sized by the stack itself, not by autoresizing (see `resizeSubviews`).
        host.frame = bounds
        host.wantsLayer = true
        host.alphaValue = 0
        host.isHidden = true
        addSubview(host)
        return host
    }

    /// The window snapping to a screen edge, zooming or being resized.
    /// - Hidden pages never follow frame by frame: with autoresizing all four
    ///   pages did, and SwiftUI laid out the hidden ones in every frame too
    ///   (grids reflowing, statistics charts). They catch up once the size has
    ///   rested a moment, one per turn of the run loop, so each is ready
    ///   before anyone switches to it.
    /// - The page shown (and one still fading out) follows the pointer while
    ///   the window is dragged larger or smaller, and any single change at
    ///   once (full screen, a window restored).
    /// - When macOS animates the window frame itself – snapping to an edge,
    ///   zooming; a live resize too, but with no mouse button held – laying
    ///   out a page took 30–50 ms per step and the animation ran at ~20 frames
    ///   a second. There the page keeps its size until the animation ends and
    ///   then lays out once; the window (toolbar, background) still moves in
    ///   every frame.
    override func resizeSubviews(withOldSize oldSize: NSSize) {
        if inLiveResize && NSEvent.pressedMouseButtons == 0 { scheduleSettle() } else { resizeShownPages() }
        scheduleCatchUp()
    }

    override func viewDidEndLiveResize() {
        super.viewDidEndLiveResize()
        resizeShownPages()
        scheduleCatchUp()
    }

    /// The page shown and one still fading out: to the stack's size.
    private func resizeShownPages() {
        for host in hosts.values where !host.isHidden && host.frame != bounds {
            host.frame = bounds
        }
    }

    /// In case an animated frame ends without `viewDidEndLiveResize`: once
    /// its steps have stopped this long, the page shown lays out anyway.
    private static var settleDelay: TimeInterval { 0.15 }
    private var settleGeneration = 0

    private func scheduleSettle() {
        settleGeneration += 1
        let generation = settleGeneration
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.settleDelay) { [weak self] in
            guard let self, generation == self.settleGeneration else { return }
            self.resizeShownPages()
        }
    }

    /// Each change of size starts the wait anew; only the last one acts.
    private var catchUpGeneration = 0
    /// How long the size must rest before hidden pages follow it.
    private static var catchUpDelay: TimeInterval { 0.4 }

    private func scheduleCatchUp() {
        guard hosts.values.contains(where: { $0.frame != bounds }) else { return }
        catchUpGeneration += 1
        let generation = catchUpGeneration
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.catchUpDelay) { [weak self] in
            self?.catchUpNextPage(generation)
        }
    }

    /// One hidden page to the current size, then the next on the following
    /// turn of the run loop – a click in between is answered first. Not while
    /// the window is still being dragged larger or smaller.
    private func catchUpNextPage(_ generation: Int) {
        guard generation == catchUpGeneration, !inLiveResize,
              let host = order.lazy.compactMap({ self.hosts[$0] }).first(where: { $0.frame != self.bounds }) else { return }
        host.frame = bounds
        DispatchQueue.main.async { [weak self] in self?.catchUpNextPage(generation) }
    }

    // MARK: Moving the pages

    /// Where a page's layer is: in page widths from its place (positive to
    /// the right), and how visible.
    private struct Placement {
        var offset: CGFloat
        var opacity: CGFloat
        static var shown: Placement { Placement(offset: 0, opacity: 1) }
    }
    /// The pages on screen and where they are, or are on the way to. At rest
    /// only the page shown.
    private var placements: [Page: Placement] = [:]
    /// While the pages glide by themselves: when they arrive.
    private var glideEnd: CFTimeInterval = 0
    /// Counts glides, so an outdated one can't end a newer one.
    private var glideGeneration = 0
    /// The fingers' swipe under way.
    private var swipe: PageSwipe<Page>?
    /// Until then a swipe that began during a glide catches up with the fingers.
    private var catchUpEnd: CFTimeInterval = 0
    /// Told the page a swipe has turned to.
    fileprivate var choose: (Page) -> Void = { _ in }
    fileprivate let recognizer = PageSwipeRecognizer()

    private static var offsetKey: String { "pageOffset" }
    private static var fadeKey: String { "pageFade" }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        recognizer.begin = { [weak self] in self?.beginSwipe() }
        recognizer.move = { [weak self] in self?.moveSwipe(by: $0) }
        recognizer.end = { [weak self] in self?.endSwipe(speed: $0) }
        recognizer.follow(self)
    }

    /// The page chosen – by the switch, ⌘1…4, "Im Regal anzeigen" or a swipe
    /// – glides in from the side it has in the switch, pushing the one before
    /// out. The first page just appears.
    fileprivate func show(_ page: Page) {
        guard page != shown, host(for: page) != nil else { return }
        swipe = nil
        let before = shown
        turn(to: page)
        if let before { glide(to: page, from: before) } else { settle() }
    }

    /// `page` is the one shown from now on: it alone gets clicks and keys.
    private func turn(to page: Page) {
        // Typing must not go on in a page that is leaving.
        if let before = shown.flatMap({ hosts[$0] }), let responder = window?.firstResponder as? NSView, responder.isDescendant(of: before) {
            window?.makeFirstResponder(nil)
        }
        shown = page
        for (key, host) in hosts { host.isShown = key == page }
    }

    /// Nothing moves any more: only the page shown is there.
    ///
    /// Hidden, not just transparent, so that AppKit hands the others no
    /// pointer at all. SwiftUI shows help texts (`.help`) through tracking
    /// areas it adds whenever it likes, owned by its own tooltip manager –
    /// past `hitTest` and the overrides of `PageHostingView` –, so a page with
    /// zero opacity showed its help texts over the page shown.
    private func settle() {
        glideGeneration += 1
        glideEnd = 0
        for page in hosts.keys { rest(page) }
        returnScrollers()
    }

    /// One page at rest: in its place if it is the one shown, else gone.
    private func rest(_ page: Page) {
        placements[page] = page == shown ? .shown : nil
        guard let host = hosts[page] else { return }
        host.layer?.removeAnimation(forKey: Self.offsetKey)
        host.layer?.removeAnimation(forKey: Self.fadeKey)
        host.alphaValue = page == shown ? 1 : 0
        host.isHidden = page != shown
    }

    /// Scroll bars taken off the pages while they move (see `hideScrollers`).
    private var hiddenScrollers: [Page: [NSScroller]] = [:]

    /// A page on the move shows no scroll bar: macOS brings it up as soon as
    /// two fingers touch the trackpad, before anyone knows whether they will
    /// swipe, and it then travelled along in the gap between the pages. Only
    /// the bars that come and go by themselves; `returnScrollers` gives them back.
    private func hideScrollers(of page: Page) {
        guard hiddenScrollers[page] == nil, let host = hosts[page] else { return }
        var found: [NSScroller] = []
        func search(_ view: NSView) {
            if let scroll = view as? NSScrollView {
                found += [scroll.verticalScroller, scroll.horizontalScroller].compactMap { $0 }.filter { $0.scrollerStyle == .overlay }
            } else {
                view.subviews.forEach(search)
            }
        }
        search(host)
        for scroller in found { scroller.alphaValue = 0 }
        hiddenScrollers[page] = found
    }

    /// Once the pages have rested a moment: until then macOS still shows the
    /// bar of the last touch, and it would flash up. Not if they move again.
    private func returnScrollers() {
        DispatchQueue.main.asyncAfter(deadline: .now() + AppStyle.swipeScrollerReturn) { [weak self, glideGeneration] in
            guard let self, glideGeneration == self.glideGeneration else { return }
            for scroller in self.hiddenScrollers.values.joined() { scroller.alphaValue = 1 }
            self.hiddenScrollers = [:]
        }
    }

    /// Where a page is on screen right now, also in the middle of a glide.
    private func current(_ page: Page) -> Placement? {
        guard let placement = placements[page] else { return nil }
        guard CACurrentMediaTime() < glideEnd, let layer = hosts[page]?.layer?.presentation(), bounds.width > 0,
              let x = layer.value(forKeyPath: "transform.translation.x") as? CGFloat else { return placement }
        return Placement(offset: x / bounds.width, opacity: CGFloat(layer.opacity))
    }

    /// A page coming in, ready beside the others. It may still have an
    /// earlier window size.
    private func reveal(_ page: Page) {
        guard let host = host(for: page) else { return }
        if host.frame != bounds { host.frame = bounds }
        host.isHidden = false
        hideScrollers(of: page)
    }

    /// All pages on screen travel on together until `target` fills the
    /// window, from wherever they are and at the fingers' `speed` (page
    /// widths per second).
    private func glide(to target: Page, from before: Page, speed: CGFloat = 0) {
        var starts: [Page: Placement] = [:]
        for page in placements.keys { starts[page] = current(page) }
        if starts[target] == nil {
            starts[target] = Placement(offset: (starts[before]?.offset ?? 0) + PageSwipe.side(of: target, from: before, in: order), opacity: 0)
            reveal(target)
        }
        starts.keys.forEach(hideScrollers)
        let travel = -(starts[target]?.offset ?? 0)
        if AppStyle.reduceMotion {
            startGlide(lasting: AppStyle.pageFadeInDelay + AppStyle.pageFadeIn)
            for (page, start) in starts { fade(page, from: start, in: page == target) }
        } else {
            // Critically damped, and never faster than it can stop: no overshoot.
            let spring = CASpringAnimation(perceptualDuration: AppStyle.pageGlideDuration, bounce: 0)
            spring.initialVelocity = travel == 0 ? 0 : min(max(speed / travel, 0), 2 * .pi / AppStyle.pageGlideDuration)
            spring.duration = spring.settlingDuration
            startGlide(lasting: spring.duration)
            for (page, start) in starts {
                move(page, from: start, to: Placement(offset: start.offset + travel, opacity: page == target ? 1 : 0), as: spring)
            }
        }
        CATransaction.commit()
    }

    /// Opens the transaction of a glide, which settles once it has ended.
    private func startGlide(lasting duration: TimeInterval) {
        glideGeneration += 1
        glideEnd = CACurrentMediaTime() + duration
        CATransaction.begin()
        CATransaction.setCompletionBlock { [weak self, glideGeneration] in
            guard let self, glideGeneration == self.glideGeneration else { return }
            self.settle()
        }
    }

    /// Moves and fades a page's layer with one animation's timing. Everything
    /// runs as explicit Core Animation: the pages are not redrawn, and the
    /// model values AppKit manages (position, transform) are never touched.
    /// The stack is not clipped: pages draw their background up under the
    /// toolbar, past its top edge.
    private func move(_ page: Page, from start: Placement, to end: Placement, as timing: CABasicAnimation) {
        placements[page] = end
        guard let layer = hosts[page]?.layer else { return }
        for (key, path, from, to) in [(Self.offsetKey, "transform.translation.x", start.offset * bounds.width, end.offset * bounds.width),
                                      (Self.fadeKey, "opacity", start.opacity, end.opacity)] {
            guard let animation = timing.copy() as? CABasicAnimation else { continue }
            animation.keyPath = path
            animation.fromValue = from
            animation.toValue = to
            // Holds its start while it waits, and its end until the next
            // step or `rest`.
            animation.fillMode = .both
            animation.isRemovedOnCompletion = false
            layer.add(animation, forKey: key)
        }
    }

    /// "Bewegung reduzieren": nothing travels. The page before fades out
    /// quickly, then the new one fades in (`AppStyle.pageFadeOut` …); half
    /// visible on top of each other, covers of one showed in the gaps of the
    /// other.
    private func fade(_ page: Page, from start: Placement, in appears: Bool) {
        let timing = CABasicAnimation()
        timing.duration = appears ? AppStyle.pageFadeIn : AppStyle.pageFadeOut
        timing.timingFunction = CAMediaTimingFunction(name: appears ? .easeOut : .easeIn)
        if appears {
            timing.beginTime = CACurrentMediaTime() + AppStyle.pageFadeInDelay
        }
        move(page, from: Placement(offset: 0, opacity: start.opacity), to: Placement(offset: 0, opacity: appears ? 1 : 0), as: timing)
    }

    // MARK: Swiping

    private func beginSwipe() {
        guard let shown else { return }
        // Pages still gliding are taken along: they catch up with the
        // fingers quickly instead of jumping there.
        let gliding = CACurrentMediaTime() < glideEnd
        for page in placements.keys {
            placements[page] = current(page)
            hideScrollers(of: page)
        }
        glideGeneration += 1
        glideEnd = 0
        catchUpEnd = gliding ? CACurrentMediaTime() + AppStyle.swipeCatchUp : 0
        swipe = PageSwipe(order: order, shown: shown)
    }

    private func moveSwipe(by points: CGFloat) {
        guard swipe != nil, bounds.width > 0 else { return }
        swipe?.move(by: points / bounds.width)
        guard let swipe else { return }
        if let neighbour = swipe.neighbour, placements[neighbour] == nil {
            let side = PageSwipe.side(of: neighbour, from: swipe.shown, in: order)
            placements[neighbour] = Placement(offset: side + (current(swipe.shown)?.offset ?? 0), opacity: 0)
            reveal(neighbour)
        }
        let timing = CABasicAnimation()
        timing.duration = max(0, catchUpEnd - CACurrentMediaTime())
        let catchesUp = timing.duration > 0
        let starts = placements.keys.reduce(into: [Page: Placement]()) { $0[$1] = current($1) }
        for page in starts.keys {
            var end = placement(of: page, in: swipe)
            if catchesUp {
                let start = starts[page] ?? end
                // A page still leaving from an earlier switch keeps its
                // distance, so it never slides over the others.
                if page != swipe.shown, page != swipe.neighbour, let shown = starts[swipe.shown], !AppStyle.reduceMotion {
                    end.offset = start.offset - shown.offset + swipe.amount
                }
                move(page, from: start, to: end, as: timing)
            } else if page == swipe.shown || page == swipe.neighbour {
                move(page, from: end, to: end, as: timing)
            } else {
                rest(page)
            }
        }
        glideEnd = catchesUp ? catchUpEnd : 0
    }

    /// Where the fingers have a page. Towards the side it fades; with "Bewegung
    /// reduzieren" it only fades, one page gone before the other shows.
    private func placement(of page: Page, in swipe: PageSwipe<Page>) -> Placement {
        let offset = PageSwipe.side(of: page, from: swipe.shown, in: order) + swipe.amount
        let stays = page == swipe.shown || page == swipe.neighbour
        if AppStyle.reduceMotion { return Placement(offset: 0, opacity: stays ? max(0, 1 - 2 * abs(offset)) : 0) }
        return Placement(offset: offset, opacity: stays ? max(0, 1 - abs(offset)) : 0)
    }

    /// Fingers lifted: on to the next page, or back. Chosen only now – a
    /// choice while they still move would switch the toolbar and the round
    /// button back and forth with every change of mind.
    private func endSwipe(speed: CGFloat) {
        guard let swipe, bounds.width > 0 else { return }
        self.swipe = nil
        let speed = speed / bounds.width
        let target = swipe.landing(speed: speed)
        if target != swipe.shown { turn(to: target) }
        glide(to: target, from: swipe.shown, speed: speed)
        if target != swipe.shown {
            // On its way first: what follows the choice (toolbar, round
            // button, the page's own work) takes a few frames, and the pages
            // stood still for as long right after the fingers let go.
            CATransaction.flush()
            choose(target)
        }
    }
}

/// The hosting view of one page, whatever its root view type.
protocol PageHosting: NSView {
    /// false: transparent and out of the way – no clicks, no keyboard
    /// shortcuts, no keyboard focus.
    var isShown: Bool { get set }
}

/// Pages that aren't shown stay in the window: at zero opacity, and hidden
/// (`isHidden`) once faded out – only that keeps SwiftUI's help texts of a
/// page off the one shown (see `PageStackView.show`). Clicks, shortcuts and
/// focus are refused here as well, also while a page is still fading out.
private final class PageHostingView<Root: View>: NSHostingView<Root>, PageHosting {
    var isShown = false

    override func hitTest(_ point: NSPoint) -> NSView? {
        isShown ? super.hitTest(point) : nil
    }
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        isShown ? super.performKeyEquivalent(with: event) : false
    }
    override var acceptsFirstResponder: Bool { isShown && super.acceptsFirstResponder }
    override var canBecomeKeyView: Bool { isShown && super.canBecomeKeyView }
    // No hover either: the page's tracking areas stay in the window, and every
    // pointer movement over the page shown reached the invisible ones below
    // it too – a compartment or cover there lit up and was drawn again, and
    // the window worked out its drag regions anew each time (~70 % of the
    // main thread while moving the pointer over the statistics).
    override func mouseMoved(with event: NSEvent) { if isShown { super.mouseMoved(with: event) } }
    override func mouseEntered(with event: NSEvent) { if isShown { super.mouseEntered(with: event) } }
    override func mouseExited(with event: NSEvent) { if isShown { super.mouseExited(with: event) } }
}

/// Whether the page is shown, for pages that only need it in their handlers
/// (e.g. "catch up on a search once shown"). Asking `pageVisibility` in a
/// page's own `body` makes the whole page re-render on every switch; this
/// keeps the value in a plain reference instead, updated by
/// `trackPageActivity`, which also reports each change.
final class PageActivity {
    fileprivate(set) var isActive = true
}

private struct PageActivityTracker: ViewModifier {
    @Environment(\.pageVisibility) private var visibility
    let activity: PageActivity
    let onChange: (Bool) -> Void
    func body(content: Content) -> some View {
        // Only this modifier re-renders on a switch, not the page.
        let shown = visibility?.isShown ?? true
        // Set before any handler of this update reads it; not SwiftUI state,
        // so nothing re-renders because of it.
        activity.isActive = shown
        return content.onChange(of: shown) { _, active in onChange(active) }
    }
}

extension View {
    /// Keeps `activity` in step with `pageVisibility` and calls `onChange` when
    /// the page is shown or hidden – without making this view's body depend
    /// on it. See `PageActivity`.
    func trackPageActivity(_ activity: PageActivity, onChange: @escaping (Bool) -> Void = { _ in }) -> some View {
        modifier(PageActivityTracker(activity: activity, onChange: onChange))
    }
}
