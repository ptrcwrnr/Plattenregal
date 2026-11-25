import AppKit
import ServiceManagement

/// Plattenregal in the background: ⌘Q, „Beenden“ in the Dock or closing the
/// last window close every window and keep the app running with only the
/// record in the menu bar – no Dock icon, not in ⌘-Tab – so the search there,
/// ⌥ Leertaste, the automatic export and the backups keep working. The
/// record's menu (right-click) and ⌥⌘Q quit completely. Without the
/// background, closing the last window quits like ⌘Q (no app left in the
/// Dock without a window). Back from the background, the random order of
/// collection and wantlist is shuffled anew, as after a real launch.
///
/// Only while the record is in the menu bar: without it there'd be no way
/// to quit. Never in the demo (a showcase, ended by quitting) and never when
/// macOS quits the app for logout, restart or shutdown.
@Observable final class AppLifecycle {
    static let shared = AppLifecycle()

    /// Running without windows and Dock icon right now.
    private(set) var isInBackground = false

    @ObservationIgnored private var quittingCompletely = false
    /// Set while this class closes the windows itself: those closings must
    /// not start a second round.
    @ObservationIgnored private var closingWindows = false
    /// Launched at login into the background: the main window, still on its
    /// way, closes as soon as it is there instead of bringing the app back.
    @ObservationIgnored private var hidingLaunchWindow = false
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var started = false

    private static let terminationReason = "Plattenregal läuft im Hintergrund mit der Schallplatte in der Menüleiste"

    /// ⌘Q and closing the last window keep the app running: switched on,
    /// the record is in the menu bar, not the demo.
    var keepsRunning: Bool {
        AppPreferences.shared.keepsRunningInBackground && ShelfQuickSearch.shared.showsStatusItem && (!DemoMode.isActive || Self.demoMayKeepRunning)
    }

    /// Debug only: `--demo-background` tries the background with the demo's collection.
    private static var demoMayKeepRunning: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("--demo-background")
        #else
        false
        #endif
    }

    /// Called once the app has finished launching, after the menu bar
    /// search (see `AppDelegate`).
    func start(launchedAtLogin: Bool) {
        guard !started else { return }
        started = true
        let center = NotificationCenter.default
        // The last window closed by the user (red button, ⌘W, Esc): like ⌘Q,
        // into the background or quit. Checked a moment later, when the window
        // is gone from the screen. Only a window that was on screen or in the
        // Dock: one SwiftUI tidies away unseen must not end the app.
        observers.append(center.addObserver(forName: NSWindow.willCloseNotification, object: nil, queue: .main) { notification in
            let window = notification.object as? NSWindow
            MainActor.assumeIsolated {
                guard let window, Self.isOpen(window) else { return }
                AppLifecycle.shared.windowWillClose()
            }
        })
        // Any window of the app in front again (opened from the record's
        // menu, the Finder, ↩ in the search): back with the Dock icon.
        observers.append(center.addObserver(forName: NSWindow.didBecomeKeyNotification, object: nil, queue: .main) { notification in
            let window = notification.object as? NSWindow
            MainActor.assumeIsolated {
                guard let window, Self.isAppWindow(window) else { return }
                AppLifecycle.shared.windowDidBecomeKey(window)
            }
        })
        // Logout, restart or shutdown quit for real; macOS also tells it in
        // the quit event (`terminateReply`), this is the second safeguard.
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.willPowerOffNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { AppLifecycle.shared.quittingCompletely = true }
        })
        if launchedAtLogin {
            if keepsRunning {
                AppLog.info("App", "Bei der Anmeldung gestartet, nur mit der Schallplatte in der Menüleiste")
                hidingLaunchWindow = true
                enterBackground()
                closeLaunchWindows()
            } else {
                AppLog.info("App", "Bei der Anmeldung gestartet")
            }
        }
    }

    // MARK: Quitting

    /// ⌘Q („Plattenregal beenden“ in the app menu) and closing the last window.
    func quitRequested() {
        if keepsRunning { enterBackground() } else { NSApp.terminate(nil) }
    }

    /// The record's menu and ⌥⌘Q: quits, whatever the setting.
    func quitCompletely() {
        quittingCompletely = true
        NSApp.terminate(nil)
    }

    /// Asked by `AppDelegate.applicationShouldTerminate`.
    func terminateReply() -> NSApplication.TerminateReply {
        let event = NSAppleEventManager.shared().currentAppleEvent
        let quitEvent = event.map { $0.eventClass == kCoreEventClass && $0.eventID == kAEQuitApplication } ?? false
        // Logout, restart and shutdown name a reason; the Dock, the Activity
        // Monitor or a script don't.
        let systemQuit = quitEvent && (event?.attributeDescriptor(forKeyword: kAEQuitReason) != nil
                                       || event?.paramDescriptor(forKeyword: kAEQuitReason) != nil)
        switch QuitDecision.decide(keepsRunning: keepsRunning, completely: quittingCompletely, quitEvent: quitEvent,
                                   systemQuit: systemQuit, inBackground: isInBackground) {
        case .quit:
            return .terminateNow
        case .background:
            // Not while macOS is still asking: windows close on the next turn.
            DispatchQueue.main.async { self.enterBackground() }
            return .terminateCancel
        }
    }

    // MARK: Background and foreground

    /// Closes every window and takes the Dock icon away; the record stays.
    func enterBackground() {
        guard keepsRunning else { return }
        ShelfQuickSearch.shared.close()
        closeAppWindows()
        guard !isInBackground else { return }
        isInBackground = true
        NSApp.setActivationPolicy(.accessory)
        // The next app in line comes to the front, as after quitting.
        NSApp.deactivate()
        // macOS may end an app without windows on its own; this one must stay.
        ProcessInfo.processInfo.disableAutomaticTermination(Self.terminationReason)
        // Decoded covers (up to 256 MB) aren't needed without windows; they come
        // back from the disk cache when the main window shows them again.
        CoverCache.shared.releaseMemory()
        AppLog.info("App", "Läuft im Hintergrund weiter, nur mit der Schallplatte in der Menüleiste")
    }

    /// Dock icon and app menu back – before a window of the app shows.
    func leaveBackground() {
        guard isInBackground else { return }
        // Before the windows rebuild their content (`ReleasedInBackground`
        // follows `isInBackground`): coming back counts as opening the app.
        OverviewOrder.reshuffleAll()
        isInBackground = false
        NSApp.setActivationPolicy(.regular)
        // The Dock tile is new: it shows the chosen icon again.
        AppPreferences.shared.dockIcon.apply()
        ProcessInfo.processInfo.enableAutomaticTermination(Self.terminationReason)
        AppLog.info("App", "Wieder im Vordergrund")
        // A newer version found meanwhile shows now.
        UpdateChecker.shared.announceSoon()
    }

    private func windowDidBecomeKey(_ window: NSWindow) {
        if hidingLaunchWindow {
            hidingLaunchWindow = false
            closeAppWindows()
            AppLog.info("App", "Startfenster nach der Anmeldung geschlossen")
        } else {
            leaveBackground()
        }
    }

    /// Not for windows this class closes itself, and not while the window
    /// of a launch at login is being hidden.
    private func windowWillClose() {
        guard !closingWindows, !isInBackground, !hidingLaunchWindow, !quittingCompletely else { return }
        DispatchQueue.main.async { [self] in
            guard !isInBackground, !hidingLaunchWindow, !quittingCompletely, !NSApp.windows.contains(where: Self.isOpen) else { return }
            AppLog.info("App", keepsRunning ? "Letztes Fenster geschlossen, weiter im Hintergrund" : "Letztes Fenster geschlossen, Plattenregal wird beendet")
            quitRequested()
        }
    }

    private func closeAppWindows() {
        closingWindows = true
        defer { closingWindows = false }
        for window in NSApp.windows where Self.isOpen(window) {
            // A sheet would hold the window open.
            if let sheet = window.attachedSheet { window.endSheet(sheet) }
            window.close()
        }
    }

    /// At login the main window comes up while launching finishes, not
    /// always as the key window; it is closed as soon as it is there.
    /// Watched for two seconds at most – a window after that is the user's.
    private func closeLaunchWindows(attempt: Int = 0) {
        guard hidingLaunchWindow else { return }
        if NSApp.windows.contains(where: Self.isOpen) {
            hidingLaunchWindow = false
            closeAppWindows()
            AppLog.info("App", "Startfenster nach der Anmeldung geschlossen")
        } else if attempt < 20 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { self.closeLaunchWindows(attempt: attempt + 1) }
        } else {
            hidingLaunchWindow = false
        }
    }

    /// Main window, settings and „Über Plattenregal“ – not the search panel,
    /// the record's own window in the menu bar or alerts.
    private static func isAppWindow(_ window: NSWindow) -> Bool {
        window.styleMask.contains(.titled) && !(window is NSPanel)
    }

    /// On screen or in the Dock.
    private static func isOpen(_ window: NSWindow) -> Bool {
        isAppWindow(window) && (window.isVisible || window.isMiniaturized)
    }

    /// The launch was the login item's (see `LoginItem`): macOS says so in
    /// the open event. Read in `applicationDidFinishLaunching`.
    static var launchedAsLoginItem: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--simulate-login-launch") { return true }
        #endif
        // Started at login by another copy, which handed over (`LoginHandOff`).
        if LoginHandOff.isHandedOver { return true }
        guard let event = NSAppleEventManager.shared().currentAppleEvent,
              event.eventClass == kCoreEventClass, event.eventID == kAEOpenApplication else { return false }
        return event.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
    }
}

/// What a quit request does, apart from AppKit so it can be tested.
nonisolated enum QuitDecision: Equatable {
    case quit, background

    /// `completely`: the record's menu or ⌥⌘Q. `quitEvent`: macOS or another
    /// app asked (Dock, Activity Monitor, a script); `systemQuit`: for logout,
    /// restart or shutdown. Without a quit event the app itself asked – a
    /// relaunch for the demo or the language –, and that always quits.
    /// Already in the background there is nothing left to hide: a request
    /// from outside then quits (Activity Monitor, an installer, the Finder
    /// replacing the app).
    static func decide(keepsRunning: Bool, completely: Bool, quitEvent: Bool, systemQuit: Bool, inBackground: Bool) -> QuitDecision {
        guard keepsRunning, !completely, !systemQuit, !inBackground, quitEvent else { return .quit }
        return .background
    }
}

/// „Bei der Anmeldung öffnen“: Plattenregal itself as a login item
/// (`SMAppService.mainApp`, no helper app). macOS keeps the switch –
/// it can also be changed under Systemeinstellungen → Allgemein →
/// Anmeldeobjekte –, so the status is read from there, never stored.
@Observable final class LoginItem {
    static let shared = LoginItem()

    private(set) var status = SMAppService.mainApp.status
    /// The last change macOS refused, for the hint in the settings.
    private(set) var failed = false

    var isOn: Bool { status == .enabled || status == .requiresApproval }
    var needsApproval: Bool { status == .requiresApproval }

    func refresh() {
        status = SMAppService.mainApp.status
    }

    /// Switching on only from the installed copy: macOS would keep this
    /// copy's place – a build in Xcode's folders or the disk image – and
    /// start it at login instead of the app in the Dock. Off goes from anywhere.
    var canSwitchOn: Bool { AppInstallation.currentIsInstalled }

    func set(_ on: Bool) {
        guard !on || canSwitchOn else {
            AppLog.warning("App", "Bei der Anmeldung öffnen nicht eingetragen: diese Kopie ist nicht installiert (\(Bundle.main.bundlePath))")
            return
        }
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            failed = false
            AppLog.info("App", on ? "Bei der Anmeldung öffnen: an" : "Bei der Anmeldung öffnen: aus")
        } catch {
            failed = true
            AppLog.error("App", "Anmeldeobjekt \(on ? "nicht eingetragen" : "nicht entfernt"): \(error)")
        }
        refresh()
    }

    func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }

    /// Entered anew from this copy, so macOS keeps this copy's place from
    /// now on (after a hand-over, see `LoginHandOff`). Nothing when off.
    func reenter() {
        refresh()
        guard isOn, canSwitchOn else { return }
        do {
            try SMAppService.mainApp.unregister()
            try SMAppService.mainApp.register()
            AppLog.info("App", "Bei der Anmeldung öffnen neu eingetragen für \(Bundle.main.bundlePath)")
        } catch {
            AppLog.error("App", "Anmeldeobjekt nicht neu eingetragen: \(error)")
        }
        refresh()
    }
}

/// Which copy of the app this is. macOS finds the login item by its bundle
/// ID and may start any copy it knows of – on 2026-11-25 it was the Debug
/// build in Xcode's DerivedData, and the app in the Dock then found the
/// collection taken. So only an installed copy sets up the login item, and
/// another one started at login hands over (`LoginHandOff`).
nonisolated enum AppInstallation {
    /// Not a copy to start at login: Xcode's builds, a mounted disk image,
    /// a copy macOS runs from a hidden place (App Translocation), the trash.
    static func isInstalled(_ url: URL) -> Bool {
        let path = url.standardizedFileURL.path
        guard !path.hasPrefix("/Volumes/") else { return false }
        return !["/DerivedData/", "/Build/Products/", "/AppTranslocation/", "/.Trash/"].contains { path.contains($0) }
    }

    /// This running copy. A Debug build never counts, wherever it lies.
    static var currentIsInstalled: Bool {
        #if DEBUG
        false
        #else
        isInstalled(Bundle.main.bundleURL)
        #endif
    }

    /// The installed copy to hand over to, other than `current`: the one in
    /// /Applications first, then one in ~/Applications, else any.
    static func preferredCopy(among candidates: [URL], current: URL) -> URL? {
        let own = current.standardizedFileURL.path
        func rank(_ url: URL) -> Int {
            let path = url.standardizedFileURL.path
            return path.hasPrefix("/Applications/") ? 0 : path.contains("/Applications/") ? 1 : 2
        }
        return candidates.filter { $0.standardizedFileURL.path != own && isInstalled($0) }.min { rank($0) < rank($1) }
    }

    /// Every copy macOS knows of with this bundle ID.
    static func installedCopy() -> URL? {
        let copies = NSWorkspace.shared.urlsForApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "")
        return preferredCopy(among: copies, current: Bundle.main.bundleURL)
    }
}

/// A copy that isn't installed, started at login (see `AppInstallation`):
/// it starts the installed copy and quits. The installed copy then starts
/// as at login and enters itself as the login item. The note goes through
/// the shared settings – every copy has the same bundle ID, and a sandboxed
/// app can't hand launch arguments to another.
@MainActor enum LoginHandOff {
    private static let requestKey = "loginHandOffRequested"
    /// A note older than this is a leftover, not this login's.
    nonisolated private static let validity: TimeInterval = 60

    /// Read once at launch and taken back: this start is a hand-over.
    static let isHandedOver: Bool = {
        let defaults = UserDefaults.standard
        guard let date = defaults.object(forKey: requestKey) as? Date else { return false }
        defaults.removeObject(forKey: requestKey)
        return isFresh(date, now: .now)
    }()

    nonisolated static func isFresh(_ date: Date, now: Date) -> Bool {
        let age = now.timeIntervalSince(date)
        return age >= 0 && age < validity
    }

    /// True: handing over, this copy quits shortly. False: there is no
    /// installed copy, this one starts as usual.
    static func start(fallback: @escaping @MainActor () -> Void) -> Bool {
        guard !AppInstallation.currentIsInstalled, let target = AppInstallation.installedCopy() else { return false }
        AppLog.info("App", "Bei der Anmeldung als nicht installierte Kopie gestartet (\(Bundle.main.bundlePath)), übergibt an \(target.path)")
        // No Dock icon, no window while it quits.
        NSApp.setActivationPolicy(.prohibited)
        for window in NSApp.windows { window.orderOut(nil) }
        let own = ProcessInfo.processInfo.processIdentifier
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "")
            .contains { $0.processIdentifier != own && !$0.isTerminated && $0.bundleURL?.standardizedFileURL.path == target.standardizedFileURL.path }
        guard !running else {
            AppLog.info("App", "Die installierte Kopie läuft schon, diese hier beendet sich")
            NSApp.terminate(nil)
            return true
        }
        UserDefaults.standard.set(Date.now, forKey: requestKey)
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        // This copy still runs with the same bundle ID: without it macOS
        // would only bring this one forward.
        configuration.createsNewApplicationInstance = true
        fallbackStart = fallback
        NSWorkspace.shared.openApplication(at: target, configuration: configuration) { _, error in
            let message = error.map { "\($0)" }
            DispatchQueue.main.async { finish(error: message) }
        }
        // The new copy waits for the collection this one holds; macOS may
        // only answer once it has finished launching. Quit anyway.
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { finish(error: nil) }
        return true
    }

    /// Set while a hand-over waits for macOS; taken by the first answer.
    private static var fallbackStart: (@MainActor () -> Void)?

    /// Started: this copy quits. Refused: this copy starts after all.
    private static func finish(error: String?) {
        guard let fallback = fallbackStart else { return }
        fallbackStart = nil
        guard let error else { NSApp.terminate(nil); return }
        UserDefaults.standard.removeObject(forKey: requestKey)
        AppLog.error("App", "Übergabe an die installierte Kopie fehlgeschlagen, diese hier startet: \(error)")
        NSApp.setActivationPolicy(.regular)
        fallback()
    }
}
