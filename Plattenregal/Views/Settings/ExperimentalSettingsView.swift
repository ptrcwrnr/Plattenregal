import SwiftUI

// MARK: - Experimentell

/// Extras that are optional and off by default: what doesn't belong to the
/// app's everyday look and may still change. Every switch here starts off;
/// "Einstellungen zurücksetzen" turns them off again.
struct ExperimentalSettingsView: View {
    @State private var preferences = AppPreferences.shared
    @State private var dockTile = DockTileLink.shared
    @AppStorage(ShelfAddOrder.lightRunKey) private var lightRun = ShelfAddOrder.lightRunDefault

    /// What it takes for the icon to stay in the Dock while the app is
    /// closed: the Dock plug-in confirmed (`DockTileLink`) or not yet – then
    /// most likely the app was kept in the Dock since before the plug-in.
    private var closedAppHint: String {
        if DemoMode.isActive { return String(localized: "In der Demo gilt das Symbol nur, solange sie läuft.") }
        return dockTile.isLoaded
            ? String(localized: "Das Symbol bleibt auch bei geschlossener App im Dock, solange Plattenregal dort liegt.")
            : String(localized: "Damit das Symbol auch bei geschlossener App im Dock bleibt, Plattenregal im Dock behalten. Lag es dort schon vor diesem Update, einmal aus dem Dock ziehen und wieder hineinlegen.")
    }

    var body: some View {
        @Bindable var preferences = preferences
        SettingsPage {
            SettingsCard(title: String(localized: "Platte hinzufügen"),
                         subtitle: String(localized: "Das Fenster, das „+“ in einem Fach öffnet.")) {
                SettingsRow(title: String(localized: "Lichtlauf um „Alphabetisch | Manuell“"),
                            hint: String(localized: "Beim Öffnen läuft einmal ein dezentes Licht um die Wahl, damit du sie nicht übersiehst. Mit „Bewegung reduzieren“ in den Bedienungshilfen nie.")) {
                    Toggle("Lichtlauf um „Alphabetisch | Manuell“", isOn: $lightRun).labelsHidden().toggleStyle(.switch)
                }
            }
            // Last on the page: switched on, its gallery opens below the
            // window's edge. Free of the design: switching the design keeps the icon.
            SettingsCard(title: String(localized: "App-Symbol"),
                         subtitle: String(localized: "Für das Dock und den App-Umschalter (⌘-Tab), unabhängig vom Design. Finder, Launchpad und Spotlight zeigen immer das Standard-Symbol.")) {
                SettingsRow(title: String(localized: "Eigenes App-Symbol"),
                            hint: preferences.customAppIcon ? nil
                                : String(localized: "Aus: das Standard-Symbol. Ein gewähltes Symbol bleibt gemerkt, falls du es wieder einschaltest.")) {
                    Toggle("Eigenes App-Symbol", isOn: $preferences.customAppIcon.animation(AppStyle.standardAnimation))
                        .labelsHidden().toggleStyle(.switch)
                }
                // The choices pour out below their switch and back in.
                if preferences.customAppIcon {
                    VStack(alignment: .leading, spacing: AppStyle.rowSpacing) {
                        Divider()
                        // A gallery: one row per theme, no names, no lines – the
                        // themes tell apart by their look. The six icons of a
                        // row spread over the card's width.
                        VStack(alignment: .leading, spacing: AppStyle.itemSpacing) {
                            ForEach(AppIconTheme.allCases) { theme in
                                HStack(spacing: 0) {
                                    ForEach(theme.choices) { choice in
                                        if choice != theme.choices.first { Spacer(minLength: AppStyle.tightSpacing) }
                                        AppIconOption(choice: choice, selected: preferences.appIcon == choice) {
                                            withAnimation(AppStyle.quickAnimation) { preferences.appIcon = choice }
                                        }
                                    }
                                }
                                // The theme's name only for VoiceOver.
                                .accessibilityElement(children: .contain)
                                .accessibilityLabel(theme.title)
                            }
                        }
                        Divider()
                        SettingsNote(closedAppHint)
                    }
                    .transition(AppStyle.funnelTransition())
                }
            }
            .revealsWhenExpanded(preferences.customAppIcon)
        }
        // Worth a line in the protocol for bug reports.
        .onChange(of: preferences.appIcon) { old, new in
            AppLog.info("Einstellungen", "App-Symbol: \(new.rawValue) statt \(old.rawValue)")
        }
        .onChange(of: preferences.customAppIcon) { _, on in
            AppLog.info("Einstellungen", "Eigenes App-Symbol \(on ? "an" : "aus")")
        }
        .onChange(of: lightRun) { _, on in
            AppLog.info("Einstellungen", "Lichtlauf beim Hinzufügen \(on ? "an" : "aus")")
        }
    }
}

/// One app icon to choose, its name below; the chosen one sits on the
/// selection tint with the selection rim, like the design choices.
private struct AppIconOption: View {
    let choice: AppIconChoice
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: AppStyle.tightSpacing) {
                Group {
                    if let image = choice.image {
                        Image(nsImage: image).resizable().interpolation(.high)
                    } else {
                        Color.clear
                    }
                }
                .frame(width: AppStyle.appIconChoiceSize, height: AppStyle.appIconChoiceSize)
                Text(choice.title)
                    .font(.caption)
                    .foregroundStyle(selected ? .primary : .secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(width: AppStyle.appIconOptionWidth)
            .padding(.vertical, AppStyle.tightSpacing)
            .background(selected ? AppStyle.selectedBackground : Color.clear,
                        in: RoundedRectangle(cornerRadius: AppStyle.rowRadius))
            .overlay {
                RoundedRectangle(cornerRadius: AppStyle.rowRadius)
                    .strokeBorder(selected ? AppStyle.selectedBorder.opacity(AppStyle.isAtelier ? 1 : 0.5) : Color.clear,
                                  lineWidth: AppStyle.selectionLineWidth)
            }
            .contentShape(RoundedRectangle(cornerRadius: AppStyle.rowRadius))
        }
        // No tooltip: the name stands under the icon already.
        .buttonStyle(.plain)
        .accessibilityLabel(String(localized: "App-Symbol \(choice.title)"))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
