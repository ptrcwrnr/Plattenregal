import SwiftUI

/// A settings tab asked for from the main window ("Token eintragen" on an
/// empty collection, "Belegung wiederherstellen" on an empty shelf). Read
/// when the settings window opens, and followed while it is already open.
@MainActor @Observable
final class SettingsRequest {
    static let shared = SettingsRequest()
    private(set) var tab: AppSettingsView.Tab?
    private(set) var count = 0
    func show(_ tab: AppSettingsView.Tab) { self.tab = tab; count += 1 }
    /// The requested tab, once.
    func take() -> AppSettingsView.Tab? { defer { tab = nil }; return tab }
}

extension View {
    /// Opens the settings window on `tab`.
    func settingsOpener(_ open: Binding<AppSettingsView.Tab?>) -> some View {
        modifier(SettingsOpener(tab: open))
    }
}

private struct SettingsOpener: ViewModifier {
    @Binding var tab: AppSettingsView.Tab?
    @Environment(\.openSettings) private var openSettings
    func body(content: Content) -> some View {
        content.onChange(of: tab) { _, requested in
            guard let requested else { return }
            SettingsRequest.shared.show(requested)
            openSettings()
            tab = nil
        }
    }
}

/// Settings in the same card language as the app's pages: rounded titles,
/// quiet card surfaces and the shared button vocabulary.
struct AppSettingsView: View {
    enum Tab: String, CaseIterable { case general = "Allgemein", appearance = "Darstellung", shelf = "Regal", lists = "Listen", discogs = "Discogs"
        case export = "Export", backup = "Sicherung", appleTV = "Apple TV", data = "Daten", shortcuts = "Tastenkürzel"
        case experimental = "Experimentell"
        var title: String {
            switch self {
            case .general: String(localized: "Allgemein")
            case .appearance: String(localized: "Darstellung")
            case .shelf: String(localized: "Regal")
            case .lists: String(localized: "Listen")
            case .discogs: String(localized: "Discogs")
            case .export: String(localized: "Export")
            case .backup: String(localized: "Sicherung")
            case .appleTV: String(localized: "Apple TV")
            case .data: String(localized: "Daten")
            case .shortcuts: String(localized: "Tastenkürzel")
            case .experimental: String(localized: "Experimentell")
            }
        }
        /// The tabs in the switch: Apple TV only while it is available (`AppleTVLink.isAvailable`).
        static var shown: [Tab] { allCases.filter { $0 != .appleTV || AppleTVLink.isAvailable } }
        /// A requested tab, if the switch offers it: a hidden one (Apple TV
        /// while it is off) would show a page without a selected segment.
        static func offered(_ tab: Tab?) -> Tab? { tab.flatMap { shown.contains($0) ? $0 : nil } }
    }
    @State private var tab: Tab = {
        #if DEBUG
        // Screenshots of a tab without clicking there: --settings-tab=Regal
        if let raw = ProcessInfo.processInfo.arguments.first(where: { $0.hasPrefix("--settings-tab=") }),
           let tab = Tab(rawValue: String(raw.dropFirst("--settings-tab=".count))), Tab.shown.contains(tab) { return tab }
        #endif
        return Tab.offered(SettingsRequest.shared.take()) ?? .general
    }()
    @State private var request = SettingsRequest.shared
    @Environment(\.dismiss) private var dismiss
    /// A form in the page has its own "Abbrechen" on Esc (see `SettingsEscapeKey`).
    @State private var escapeTaken = false

    var body: some View {
        // The same Liquid Glass switch as the main window, instead of tabs.
        // Another tab fades and settles in like a page of the main window.
        ZStack {
            Group {
                switch tab {
                case .general: GeneralSettingsView()
                case .appearance: AppearanceSettingsView()
                case .shelf: ShelfSettingsView()
                case .lists: ListsSettingsView()
                case .discogs: DiscogsSettingsView()
                case .export: ExportSettingsView()
                case .backup: BackupSettingsView()
                case .appleTV: AppleTVSettingsView()
                case .data: DataSettingsView()
                case .shortcuts: ShortcutSettingsView()
                case .experimental: ExperimentalSettingsView()
                }
            }
            .id(tab)
            // Brings its own timing: an animation around it would replace it.
            .transition(AppStyle.pageTransition)
        }
        // Tall enough for "Allgemein" without a gap below, longer tabs scroll.
        // Wide enough for every tab in the toolbar's switch, also in English
        // (ten while Apple TV is off, measured; eleven with it need more);
        // with less room the toolbar drops the whole switch.
        .frame(width: Tab.shown.contains(.appleTV) ? 960 : 860, height: 510)
        // A window of its own (unlike the panels over the shelf page), so it
        // keeps the red button to close it; minimize and zoom mean nothing
        // for it. Esc and ⌘W close it too.
        .background { MinimizeAndZoomHidden() }
        .background {
            Group {
                Button { dismiss() } label: { EmptyView() }.keyboardShortcut(.cancelAction).disabled(escapeTaken)
                Button { dismiss() } label: { EmptyView() }.keyboardShortcut("w")
            }
            .opacity(0).accessibilityHidden(true)
        }
        .onPreferenceChange(SettingsEscapeKey.self) { escapeTaken = $0 }
        // The chosen ambient color, as in the main window.
        .background { AmbientGlow() }
        // Asked for from the main window while this one is already open.
        .onChange(of: request.count) { if let asked = Tab.offered(request.take()) { tab = asked } }
        .navigationTitle(tab.title)
        .toolbar(removing: .title)
        #if DEBUG
        // Recording a tab switch without clicking: --preview-switch-tab=Darstellung
        // switches there 3 s after the settings opened.
        .task {
            guard let raw = ProcessInfo.processInfo.arguments.first(where: { $0.hasPrefix("--preview-switch-tab=") }),
                  let next = Tab(rawValue: String(raw.dropFirst("--preview-switch-tab=".count))), Tab.shown.contains(next) else { return }
            try? await Task.sleep(for: .seconds(3))
            tab = next
        }
        #endif
        // No separator line under the toolbar, not even on hover; Klassisch
        // and Vinyl draw their band instead (see `SignatureToolbarAppearance`).
        .signatureToolbar()
        .toolbar {
            ToolbarItem(placement: .principal) {
                GlassSegmentedPicker(selection: $tab, options: Tab.shown, glass: false) { Text($0.title) }
                    .toolbarBar()
                    .accessibilityLabel("Bereich")
            }
            // The bar brings its own background, as in the main window.
            .sharedBackgroundVisibility(.hidden)
        }
    }
}

/// True while a form in the settings answers Esc itself ("Abbrechen" of a
/// new shelf): then Esc cancels that form instead of closing the window.
struct SettingsEscapeKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/// Hides minimize and zoom of the window this view sits in; close stays.
/// The toolbar is the unified one, as in the main window: macOS gives a
/// settings window its taller preference toolbar, where the close button
/// sat well above the area switch.
private struct MinimizeAndZoomHidden: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { Probe() }
    func updateNSView(_ nsView: NSView, context: Context) {}
    private final class Probe: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }
            window.toolbarStyle = .unified
            for kind in [NSWindow.ButtonType.miniaturizeButton, .zoomButton] {
                window.standardWindowButton(kind)?.isHidden = true
            }
        }
    }
}
