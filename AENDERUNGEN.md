# Ganzes Fach verschieben oder tauschen: Prüfung, Durchlauf 1 · 05.12.2026

- **Absturzschutz:** Das Popover las beim Zeichnen das Regal des angeklickten Fachs, ohne zu prüfen, ob es das Fach noch gibt. Bei einem Zurücksetzen oder einer wiederhergestellten Sicherung während des offenen Popovers wäre ein gelöschtes Modell gelesen worden. Jetzt nur noch nach der Prüfung.
- **Eindeutige Rücknahme:** Der Verlauf hält als alte Position jetzt den Platz, wie das Fach ihn zeigt (1, 2, 3 …), statt der gespeicherten Nummer. Bei Lücken oder doppelten Nummern (älterer Bestand, Sync) war die Reihenfolge beim Zurücknehmen nicht festgelegt.
- **Rücknahme mit einer Prüfung:** `PositionService.undo(_ entries:)` prüft alle Platten gemeinsam (`ShelfHistory.check(_ entries:)` liefert jetzt auch Platten und Fächer) statt jede einzeln. Bei 80 Platten sind das vier Abfragen statt 320.
- **Hinweise:** Zwei leere Fächer im Modus „Tauschen“ sagen „In beiden Fächern steht nichts, das getauscht werden könnte.“ statt einen Tausch anzukündigen (der Knopf war schon aus). „Zeigen“ öffnet nach einem Tausch mit einem leeren Fach das Fach, in dem die Platten jetzt stehen.
- **Kleinere Punkte:** Die Plattenzahlen werden einmal pro Zeichnen gezählt statt bis zu fünfmal, die Regalliste einmal gebaut. Die Vorauswahl zählt wie überall mit `recordCount()`.
- **Geprüft:** Build ohne Fehler; alle 362 Tests bestanden, einer neu (Fach mit Lücke und doppelter Nummer: Verlauf mit Plätzen 1–3, Rücknahme in genau der gezeigten Reihenfolge, Gruppenprüfung liefert Platten und Fächer).

# Ganzes Fach verschieben oder tauschen · 05.12.2026

- **Neu:** Rechtsklick aufs Fach → „Inhalt verschieben“ öffnet am Fach ein Popover (`ShelfContentsMover`) mit dem kleinen Regal aus „Exemplar bearbeiten“, ohne Regler. Das angeklickte Fach ist als Quelle vorgewählt (ein leeres nicht). Ein Klick auf ein anderes Fach macht es zum Ziel, ein Klick auf ein gewähltes Fach wählt es wieder ab (die Quelle samt Ziel). Bei mehreren Regalen gibt es den Regal-Umschalter darüber. Gesperrte Fächer sind nicht wählbar.
- **Zwei Arten,** oben im Popover umschaltbar: „Verschieben“ hängt die Platten in ihrer Reihenfolge hinter die im Zielfach (`PositionService.moveContents`), „Tauschen“ tauscht beide Fächer 1:1, jede Seite in ihrer Reihenfolge (`swapContents`; mit einem leeren Ziel dasselbe wie Verschieben). Gespeichert wird erst mit dem Knopf oder Return, in einer Transaktion, mit einem Verlaufseintrag pro Platte (alle mit derselben Zeit).
- **Meldung und Rückgängig:** Danach steht unten „4 Platten verschoben nach „…““ bzw. „Fachinhalte getauscht“ mit „Zeigen“ (öffnet das Zielfach) und „Rückgängig“ (auch ⌘Z). Das nimmt den ganzen Vorgang auf einmal zurück (`PositionService.undo(_ entries:)`: erst alle heraus, dann jede Platte an ihren alten Platz), aber nur, solange jede Platte noch dort steht (`ShelfHistory.check(_ entries:)`, vier Abfragen für beliebig viele Platten, weil die Meldung bei jedem Neuzeichnen fragt). `RecentShelfChange` hält dafür mehrere Einträge. Im Verlauf stehen die Platten einzeln und lassen sich dort einzeln zurücknehmen.
- **Ohne Änderung am Datenmodell:** Welche Einträge zusammengehören, weiß nur die Meldung (im Speicher). Eine neue Schemaversion für eine Sammel-ID wäre ein Risiko für bestehende Sammlungen gewesen, ohne dass der Verlauf sie braucht.
- **Aufgeräumt:** `CabinetSwitch` liegt jetzt neben `ShelfPlaceRack` und wird von beiden Popovers genutzt. Die Ortsangabe ohne Position steht als `ShelfPlaceRack.place(of:)` bereit, `location(of:)` baut darauf auf. Neue Texte auf Deutsch und Englisch, Mengen mit Pluralformen („1 Platte“); für die Rasterbeschriftung „Inhalt aus“, weil „Aus“ schon als Schalterwort („Off“) vergeben ist.
- **Geprüft:** Build ohne Fehler; alle 361 Tests bestanden, drei neu (Anhängen samt gemeinsamer Rücknahme in alter Reihenfolge; Tauschen ungleich großer Fächer, Rücknahme alles oder nichts, nachdem eine Platte erneut bewegt wurde; Ablehnen von gleichem Fach, leerer Quelle und gesperrten Fächern, Tauschen mit leerem Fach). Live in der Demo (die echte App lief weiter und wurde nicht angefasst): Tauschen von „A – Be“ und „Ma – Mo“ samt mitwandernder Beschriftungen und Rücknahme mit ⌘Z; Abwählen der Quelle per Klick, neue Quelle „Bj – Da“, Ziel im Regal Flur, Verschieben, „Bj – Da“ danach leer; Verschieben in ein leeres Fach mit Return, „Zeigen“ öffnet das Zielfach, die Meldung bleibt stehen. Handbuch (de/en) ergänzt, PDFs neu erzeugt, Seite 6 auf Überlauf geprüft.

# Verschieben in ein anderes Fach: Leistung, Durchlauf 2 · 05.12.2026

- **Eigenes Fach einmal ermitteln:** `body` hat das Fach der Platte zweimal bestimmt, einmal direkt und einmal über das Zielfach, jeweils mit Existenzprüfung von Platte und Fach. Jetzt wird es einmal bestimmt und an `target(own:)` weitergegeben.
- **Ausprobiert und verworfen:** Ein Zwischenspeicher für die Fachzählung, nach dem Muster der Menüleistensuche über die Änderungszähler (`libraryVersion`, `placementsVersion`, `shelvesVersion`) und das Fach. Er brachte keinen messbaren Unterschied: 3,30–3,44 s gegenüber 3,37 s, gleicher Messaufbau wie in Durchlauf 1. Ohne Nutzen ist er nur ein zusätzliches Risiko, deshalb nicht übernommen.
- **Geprüft, ohne Handlungsbedarf:** Nach „Verschieben“ setzt der Editor beim Ausblenden seine Wahl zurück (`stayHere`, weil das Ziel dann das eigene Fach ist). Das kostet eine Zählung je Verschiebung und ändert nichts Sichtbares, denn `PositionService.move` setzt die Platte genau auf die gewählte Position. Eine Sonderbehandlung hätte einen eigenen Sync-Randfall mitgebracht.
- **Gemessen:** Mit den normalen Demodaten liegen der vorige Commit und diese Fassung gleichauf, beide bei 3,49–3,58 s pro 8 s Ziehen im eigenen und im Zielfach. Die etwas höhere Grundlast gegenüber Durchlauf 1 kommt vom System, nicht vom Code.
- **Geprüft:** Build ohne Fehler; alle 358 Tests bestanden. Live in der Demo: Zielmodus mit „Kommt in … Pos. 4 von 6“, „Abbrechen“ und „Verschieben“ wie vorher. Die echte App lief weiter und wurde nicht angefasst.

# Verschieben in ein anderes Fach: Leistung, Durchlauf 1 · 05.12.2026

- **Messaufbau:** Demo mit allen 45 Wohnzimmer-Platten in einem Fach (nur für die Messung, nicht committet), Regler in „Exemplar bearbeiten“ per Skript 8 s lang hin und her gezogen (120 Mausereignisse pro Sekunde), CPU-Zeit der App vorher/nachher, je 2–3 Läufe, Debug-Build.
- **Befund:** Der alte Editor ohne kleines Regal brauchte 3,15 s, der neue im eigenen Fach 4,85 s, also gut 50 % mehr. Bei jedem Positionswechsel wurden das ganze Raster und der Regal-Umschalter neu aufgebaut, der Umschalter (ein Glas-Baustein mit Masken) über `ViewThatFits` sogar in beiden Varianten vermessen, obwohl sich nur die Zahl in der Ortsangabe ändert.
- **Behoben:** Das Raster ist eine eigene vergleichbare Ansicht (`ShelfPlaceGrid`, verglichen nach Regal, Markierungen, Wählbarkeit und Beschriftungen; Sperren und Umbenennen kommen weiter über Observation), der Umschalter ebenso (`CabinetSwitch`, aus Namen und Wahl gebaut). Ein Reglerschritt zeichnet nur noch die Zeile „Pos. x von y“ neu. Dazu nimmt der Regler eine Mausbewegung ohne neue Stufe nicht mehr als Änderung. Ergebnis: **3,37 s** statt 4,85 s (−31 %), nur noch rund 6 % über dem alten Editor; der Rest ist die mitlaufende Ortsangabe. Mit gewähltem Zielfach 3,37 s.
- **Ausprobiert und verworfen:** Regler mit ganzen Stufen (`step: 1`) – 3,80 s, also teurer, weil er beim Einrasten animiert.
- **Gemessen, ohne Handlungsbedarf** (Debug, 2000 Platten, 1000 Verlaufseinträge): Rückgängig-Prüfung der Meldung 0,43 ms pro Aufruf (läuft nur, solange die Meldung zu sehen ist), Zählen eines Fachs mit 84 Platten 0,15 ms (einmal pro Reglerschritt), alphabetischer Startplatz 0,9 ms (einmal pro Klick), Verschieben zwischen Fächern samt Speichern 13 ms.
- **Grundlast, nicht Teil dieser Funktion:** Rund 3,2 s pro 8 s Ziehen kostet der Regler im Popover schon im alten Editor, auch wenn sich die Stufe kaum ändert (Zielfach mit 6 Stufen: gleich viel). Das hängt an jeder Mausbewegung des Reglers selbst, nicht an Plattenregals Ansichten.
- **Geprüft:** Build ohne Fehler; alle 358 Tests bestanden, einer neu (das Raster gilt bei neuem Auswahl-Abruf als unverändert, bei jeder Änderung von Markierung, Wählbarkeit, Beschriftung oder Regal als geändert). Live: Markierung, Zielfach und Ortsangabe nach dem Umbau wie vorher.

# Verschieben in ein anderes Fach: Prüfung, Durchlauf 2 · 05.12.2026

- **Regler nach weggefallenem Zielfach:** Wurde ein gewähltes Zielfach ungültig (gesperrt, gelöscht, Regal deaktiviert), zeigte der Editor wieder das eigene Fach, behielt aber die Position aus dem Zielfach. Der nächste Reglerschritt hätte die Platte im eigenen Fach an diese Stelle gesetzt. Jetzt kehrt er dann ganz zum eigenen Fach und dessen Platz zurück (`onChange` auf das Ziel).
- **„Zeigen“ lässt die Meldung stehen:** Nach „Zeigen“ bleibt die Meldung ihre 6 Sekunden, so lässt sich das Verschieben auch dort noch zurücknehmen (Knopf oder ⌘Z).
- **Gesperrte Fächer** im kleinen Regal des Editors zeigen beim Überfahren „Fach gesperrt“ statt des Hinweises, man könne sie anklicken.
- **Durchgesehen ohne Befund:** Speichern im eigenen Fach (unverändert sofort, beim Schließen mitten im Ziehen der gezeigte Platz), Schließen ohne „Verschieben“ (keine Änderung), Positionsgrenzen im Zielfach (eins mehr als dort steht, leeres Fach nur Platz 1), „Gesucht“ bleibt beim Verschieben wie bei jeder Verschiebung von Hand, Verlaufseintrag und Rücknahme in beide Richtungen, Zusammenspiel mit dem zurückgestellten Neuladen der Fachliste, Bedienungshilfen (jedes wählbare Fach ein Knopf mit Namen, das gewählte als ausgewählt).
- **Live geprüft in der Demo** (Modern; die echte App lief weiter und wurde nicht angefasst): Verschieben ins andere Regal (Flur) und Bestätigen mit Return, „Zeigen“ wechselt ins Regal Flur und markiert die Platte, die Meldung bleibt; dieselbe Bedienung aus der Listenansicht (Doppelklick auf eine Zeile) bis in ein leeres Fach, das danach „J“ heißt, und die Meldung nennt diesen neuen Namen. Danach Raster wieder eingestellt.
- **Geprüft:** Build ohne Fehler und ohne Warnungen in den geänderten Dateien, alle 357 Tests bestanden.

# Verschieben in ein anderes Fach: Prüfung, Durchlauf 1 · 05.12.2026

- **Absturzschutz im Editor:** „Exemplar bearbeiten“ las Platte, Fach und Regal ohne Prüfung. Wird bei offenem Popover zurückgesetzt oder eine Sicherung wiederhergestellt, sind sie gelöscht, und die Fachliste stellt ihr Neuladen zurück, bis das Popover zu ist. Jetzt geht jeder Zugriff über `ownShelf`, das nur ein vorhandenes Fach einer vorhandenen Platte liefert; Kopfzeile, Raster und Regler lesen nichts Gelöschtes mehr.
- **Zielfach nur, solange es gilt:** Ein gewähltes Fach, das inzwischen gesperrt, gelöscht oder samt Regal deaktiviert wurde, zählt nicht mehr als gewählt. „Verschieben“ verschwindet dann, statt erst beim Speichern zu scheitern.
- **„Rückgängig“ nur, wenn es geht:** Die Meldung prüft jetzt mit denselben Regeln wie der Verlauf (`RecentShelfChange.canUndo` → `ShelfHistory.check`). Vorher stand „Rückgängig“ auch dann da, wenn dieselbe Platte danach noch einmal bewegt worden war (etwa mit dem Regler im Zielfach), und meldete dann einen Fehler. Die Prüfung läuft nur, solange die Meldung zu sehen ist.
- **Fachname von jetzt:** Die Meldung liest den Namen des Zielfachs beim Zeichnen aus den aktuellen Beschriftungen, also „A – M“ statt des alten „Ma – Mo“, wenn sich der Buchstabenbereich durch das Verschieben ändert.
- **Fachliste zeichnet nicht unnötig neu:** Die Beschriftungen gehen nicht mehr in den Vergleich der Fachliste ein (`ShelfContentsView ==`), sondern werden beim Öffnen des Editors abgefragt. Sonst wäre das Raster nach jeder Platzänderung irgendwo im Regal neu aufgebaut worden, beim Einsortieren über das ganze Regal also bei jeder Platte. `ShelfLabels` ist wieder nicht vergleichbar.
- **Kleinere Punkte:** Regale aus `LibraryRecords` statt eines eigenen `@Query`, wie überall auf der Regalseite. Das Fach wird pro Reglerschritt einmal statt dreimal gezählt. Der Hinweis „Klicke auf ein Fach …“ hängt nur noch am Raster, nicht am Regal-Umschalter. „Abbrechen“ löscht auch eine stehende Fehlermeldung.
- **Geprüft:** Build ohne Fehler; alle 357 Tests bestanden, zwei davon neu (Rückgängig nach erneutem Bewegen erst wieder nach dessen Rücknahme; kein Rückgängig in ein gesperrtes oder gelöschtes Fach, ohne Absturz).

# Platte in ein anderes Fach verschieben · 05.12.2026

- **„Exemplar bearbeiten“ mit Fachwahl** (`ShelfCopyQuickEditor`): Über dem Regler steht jetzt das Regal im Kleinen, wie in der Suche der Menüleiste; bei mehreren Regalen gibt es einen Umschalter darüber (Reiter, ein Menü, wenn die Namen nicht nebeneinander passen). Im eigenen Fach speichert der Regler wie bisher sofort. Ein Klick auf ein anderes Fach wählt es nur aus: Es wird markiert, das eigene bleibt umrandet, die Zeile sagt „Kommt in … · Pos. x von y“, und der Regler startet am alphabetischen Platz im Zielfach. Erst **„Verschieben“** speichert (`PositionService.move`, Eintrag im Verlauf). „Abbrechen“, ein Klick aufs eigene Fach oder Schließen ohne „Verschieben“ ändern nichts. Gesperrte Fächer sind nicht wählbar.
- **Meldung nach dem Verschieben:** Das Popover schließt sich, unten steht für 6 s „Verschoben nach „…““ mit **„Zeigen“** (öffnet das Zielfach, die Platte ist markiert) und **„Rückgängig“** (auch ⌘Z). Das ist dieselbe Meldung wie „Aus Fach entfernt“, jetzt als `RecentShelfChange` für beide Fälle. Ob sich etwas zurücknehmen lässt, prüft sie für beide gleich: Die Platte steht noch dort, wo die Änderung sie hingestellt hat.
- **Gemeinsamer Baustein `ShelfPlaceRack`:** Das kleine Regal aus der Menüleistensuche (`QuickSearchRack`) ist herausgelöst, beide Stellen zeichnen dasselbe Raster. Dabei behoben: Gesperrte Fächer waren genauso dunkel wie freie (die Füllung im Ton des Korpus lag doppelt), jetzt sind sie hohl mit feinem Rand wie im Widget. Fächer ohne Platten heißen „Leer“ wie auf der Regalseite, und die Ortsangabe nennt sie „Fach 2 · …“ statt „Fach „Fach 2““.
- **`PositionService.move`** gibt den geschriebenen Verlaufseintrag zurück (keinen, wenn die Platte an ihrem Platz bleibt). `ShelfLabels` ist vergleichbar, damit die Fachliste neu zeichnet, wenn sich die Beschriftungen ändern.
- **Doku:** README (Regalseite, Dateiübersicht), Handbuch deutsch und englisch (Seite 6) und beide PDFs neu erzeugt (weiter je zehn Seiten). Neue Texte mit englischer Übersetzung im String-Katalog.
- **Geprüft:** Build ohne Fehler; alle 355 Tests bestanden, davon drei neu (Verschieben zwischen Fächern samt Rückgängig, kein Eintrag beim Ablegen am alten Platz, Startposition und gesperrtes Fach). Live in der Demo, Modern und Klassisch: Regal-Umschalter, Wahl eines anderen Fachs, eines leeren Fachs und des gesperrten „Deko“ (kein Effekt), Regler im Zielfach ohne Speichern, „Abbrechen“, „Verschieben“, „Rückgängig“ und „Zeigen“; dazu die Menüleistensuche mit dem gemeinsamen Raster. Deine echte App lief dabei weiter und wurde nicht angefasst.

# Webseite auf 1.0.5 · 04.12.2026

- **Webseite** (`Webseite/index.html` und veröffentlichtes Artifact, Version 19, gleiche Adresse, weiter öffentlich): „Version 1.0.5 · 15 MB“ an beiden Download-Knöpfen und „Plattenregal 1.0.5“ im Fuß, deutsch und englisch. Die Größe bleibt 15 MB (14,9 MB). Bilder und übrige Texte unverändert.
- **Geprüft:** Fünf Textstellen ersetzt, keine 1.0.4 mehr in der Seite. Die veröffentlichte Seite wurde nicht im Browser angesehen.

# Plattenregal 1.0.5 veröffentlicht · 04.12.2026

- **GitHub:** `main` gepusht (vorher auf große Dateien und Zugangsdaten durchgesehen – nichts aus `dist/` oder `Marketing/`, als Binärdateien nur die Handbuch-PDFs), Release [v1.0.5](https://github.com/ptrcwrnr/Plattenregal/releases/tag/v1.0.5) „Plattenregal 1.0.5“ auf `731ed31`, Text aus `dist/Hinweise-1.0.5.md`, Anhänge `Plattenregal-1.0.5.dmg` und `Plattenregal.dmg` (je 14 915 658 Bytes, dieselbe Datei).
- **Geprüft:** 1.0.5 ist „Latest“, weder Entwurf noch Vorabversion, der Tag zeigt auf den gepushten Stand. Der feste Link `…/releases/latest/download/Plattenregal.dmg` liefert die DMG mit der geprüften SHA-256 (`d69140b0…`). Ein vorübergehender Test gab den echten Release-Text an `ReleaseNotes.highlights`: deutsch und englisch genau die vier Punkte unter „Neu in 1.0.5“, die Release Notes darunter nicht. Der Test ist wieder entfernt. Das Update-Fenster selbst ließ sich nicht aufnehmen (`--preview-update=live-release --snapshot` nahm das Hauptfenster auf, bevor GitHub antwortete).
- **Noch offen:** Webseite (`Webseite/index.html`) nennt Version 1.0.4 und 15 MB; der Download-Knopf lädt über den festen Link schon 1.0.5. Nicht notarisiert.

# Zurück auf 1.0.5, „Was ist neu“ kurz, Release Notes darunter · 04.12.2026

- **Version** wieder 1.0.5: Auf GitHub ist 1.0.4 das neueste Release (`gh release list`), 1.0.5 wird jetzt veröffentlicht. Die Build-Nummer bleibt 102033, damit sich dieser Build von dem 1.0.5-Build vom 21.11. (102032) unterscheidet.
- **„Was ist neu“ kurz und bündig** (`Changelog`, deutsch und englisch), vier Zeilen: eigene Reihenfolge beim Einsortieren, Bereich „Experimentell“, Tracklisten ohne Zwischenüberschriften, Korrekturen in einem Satz. Die Zeilen von 1.0.6 und die zwei langen von 1.0.5 sind aus dem String-Katalog entfernt.
- **Hinweise zur Version** `dist/Hinweise-1.0.5.md`: oben „Neu in 1.0.5“ mit denselben vier Punkten (nur die zeigt das Update-Fenster), darunter „Verbesserungen und Korrekturen“ mit acht Punkten als übliche Release Notes, jeweils auch auf Englisch. `dist/Plattenregal-1.0.6.dmg` und `dist/Hinweise-1.0.6.md` sind beiseitegelegt (temporärer Ordner, nicht im Repository).
- **DMG** `dist/Plattenregal-1.0.5.dmg` neu (Release nach `clean`, Handbücher mit 1.0.5 neu erzeugt), 14 915 658 Bytes, SHA-256 `d69140b0…9b8e8688`.
- **Geprüft:** Build ohne Warnungen, alle 352 Tests bestanden. DMG: `hdiutil verify` gültig; App 1.0.5 (102033), ab macOS 27.0, nur arm64, `codesign --verify --deep --strict` ohne Befund, Widget und Dock-Plugin dabei, Handbücher identisch mit dem Repository, keine Vorschau-Schalter, englische Zeilen im Bundle.

# Version 1.0.6 und Release vorbereitet · 04.12.2026

- **Version** 1.0.6 (Build 102033, vorher 1.0.5 / 102032) in allen Build-Einstellungen. 1.0.5 war nie veröffentlicht. Ihr Eintrag in „Was ist neu“ (`Changelog`) ist deshalb in 1.0.6 aufgegangen, damit „Über Plattenregal“ keine Version nennt, die niemand bekommen hat. Die drei Zeilen von 1.0.5 bleiben, fünf neue decken die Änderungen seit dem 21.11. ab: Tracklist ohne Zwischenüberschriften und aktueller Regalplatz, Jahr in der Wantlist-Suche und Track unter dem Cover, Menüleisten-Suche auf kleinen Bildschirmen, Leistung, Korrekturen (Start bei der Anmeldung, Export im Hintergrund, Zurücksetzen während einer Synchronisierung, Platzkarte am Fachende). Acht Zeilen, deutsch und englisch (String-Katalog).
- **Handbuch-PDFs** neu erzeugt (Version 1.0.6; die Quellen beschrieben schon den Umschalter mit Symbolen vom 03.12.).
- **DMG** `dist/Plattenregal-1.0.6.dmg` (`Scripts/make-dmg.sh`, Release nach `clean`), 14 917 131 Bytes, SHA-256 `92b93d39…02727f8d`. Vorher wurde `dist/Plattenregal-1.0.5.dmg` mit dem heutigen Stand neu gebaut (ersetzt die vom 21.11.). Sie ist durch 1.0.6 überholt.
- **Hinweise zur Version** in `dist/Hinweise-1.0.6.md`, aufgebaut wie bei 1.0.4 („Neu in 1.0.6“, `---`, „New in 1.0.6“). Dazu der Hinweis auf den neuen Ort der App-Symbole und auf das einmalige Nachladen von Tracklisten.
- **Geprüft:** Build ohne Warnungen, alle 352 Tests bestanden (darunter: neuester Changelog-Eintrag = Version der App). DMG: `hdiutil verify` gültig; App 1.0.6 (102033), ab macOS 27.0, nur arm64, `codesign --verify --deep --strict` ohne Befund, Widget und Dock-Plugin dabei, Handbücher identisch mit dem Repository, keine Vorschau-Schalter im Release, neue englische Zeilen im Bundle.
- **Noch nicht getan:** nicht gepusht, kein Tag, kein GitHub-Release, Webseite weiter auf 1.0.4. Nicht notarisiert.

# Symbol der Einsortier-Karte auf der Symbolstufe · 04.12.2026

- **Einheitliche Symbolgröße:** Das Symbol der Karte über „Platte hinzufügen“ und dem Verlauf (`AssignmentCard`) war als Bild fest auf 24 × 24 pt gezogen und lag damit zwischen den Symbolstufen. Jetzt nimmt es `AppStyle.statusSymbol` (22 pt), wie andere allein stehende Symbole neben einer Überschrift. Der Hinweis aus Durchlauf 3 der Gesamtprüfung ist damit erledigt.
- **Live geprüft in der Demo** (`--preview-add`, `--preview-history`; die echte App lief nicht, Demos nur über ihre PID beendet): Das Symbol steht mittig über der Cover-Spalte, auf der Höhe von Titel und Hinweis. Die Karte ist nicht höher geworden.
- **Geprüft:** Build ohne Warnungen, alle 352 Tests bestanden.

# Gesamtprüfung, Durchlauf 3: Optimierungen und Design-Einheit · 04.12.2026

- **Popover-Breiten zentral:** Die kleinen Popover setzten ihre Breite als freie Zahl in der Ansicht – 280 (Name eines gesperrten Fachs oder Regals), 320 zweimal (Hinweis eines Abgleichs, Position im Fach), 400 (Platte mit Tracklist), 800 (große Plattenkarte aus der Statistik), dazu 220 als Höhe der Tracklist. Jetzt stehen sie als Stufen nach Inhalt in `AppStyle` (`narrowPopoverWidth`, `popoverWidth`, `recordPopoverWidth`, `recordPanelWidth`, `tracklistMaxHeight`). Die Werte sind gleich geblieben, das Aussehen ändert sich nicht.
- **Auswahlkreis der Design-Karten:** Der Haken der gewählten Karte (Einstellungen → Darstellung → Design) stand allein mit `.title3`, obwohl allein stehende Symbole eine Stufe nehmen. Jetzt `AppStyle.choiceSymbol` (gleiche Größe).
- **Durchgesehen ohne Befund:** freie Abstände in Ansichten (nur in den gezeichneten Miniaturen der Design-Karten und innerhalb von Bedienelementen, beides erlaubte Ausnahmen), Schriftstile (Textstile des Systems als Grundskala, Varianten mit eigener Rolle), Maße in den Bausteinen unter `Design/`.
- **Hinweis, nicht geändert:** Das Symbol der Einsortier-Karte (`AssignmentCard`) ist fest 24 pt groß und liegt zwischen den Symbolstufen `statusSymbol` (22 pt) und `cardSymbol` (30 pt). Eine Angleichung änderte das Aussehen sichtbar und bleibt darum eine Entscheidung fürs Design.
- **Geprüft:** Build ohne Warnungen, alle 352 Tests bestanden.

# Gesamtprüfung, Durchlauf 2: Randfälle und Nebenläufigkeit · 04.12.2026

- **Apple TV (abgeschaltet, `AppleTVLink.isAvailable = false`):** Die Antwort an ein Apple TV merkte sich die Stelle des Geräts in der Liste vor dem Senden und schrieb danach „zuletzt abgeholt“ dorthin. Wäre das Gerät in der Zwischenzeit in den Einstellungen entfernt worden, hätte das die App abstürzen lassen oder ein anderes Apple TV getroffen. Jetzt wird das Gerät nach dem Senden neu gesucht.
- **Gefunden, nicht geändert:** `TVLinkConnection.withDeadline` schließt bei einem schon abgebrochenen Auftrag die Verbindung, bevor sie startet; das Warten auf ihren Aufbau hinge dann. Die Datei muss wortgleich im Apple-TV-Projekt liegen und wird darum nur zusammen mit diesem geändert. Ohne die abgeschaltete Verbindung tritt der Fall nicht auf.
- **Durchgesehen ohne Befund:** Einsortier-Sitzung (Schnappschuss, gelöschte Platten und Fächer, Platte zwischendurch aus der Collection), Einsortier-Karte im Regal (Neuberechnung nach Änderungen, verzögertes Öffnen), Schnell-Editor, Rückgängig nach „Aus Fach entfernt“, Löschen, Popover (stilles Nachladen der Videos neben dem Hintergrund-Download: die Videoliste ist je Platte eindeutig und wird ersetzt, nicht doppelt angelegt), Pfad mit dem Discogs-Nutzernamen (kodiert, `/ ? #` abgewiesen), Divisionen in Statistik, Export und Sortierprüfung (leere Sammlung, leeres Fach), Collection-Filter und -Suche.
- **Bewusst so:** Der monatliche Export rechnet ab dem tatsächlichen letzten Lauf, wie der wöchentliche – daher das bekannte Rutschen vom 31. auf den 28.
- **Geprüft:** Build ohne Warnungen, alle 352 Tests bestanden.

# Gesamtprüfung, Durchlauf 1: Logik und Fehler · 04.12.2026

- **Zwischenüberschriften der Tracklist sind keine Tracks mehr:** Discogs führt in der Tracklist auch Überschriften („Logo Side“, „Disc 1“, „The Remixes“) und Indextracks mit Teilen (`type_`, `sub_tracks`). Die App las jeden Eintrag als Track. Überschriften erschienen so im Popover als anklickbarer Track (eine YouTube-Suche nach „Interpret Logo Side“), in der Suche und im Export. In der echten Sammlung betraf das 96 von 1720 Platten mit 204 Einträgen (nur lesend geprüft). Jetzt bleiben Überschriften draußen; ein Indextrack bleibt, gefolgt von seinen Teilen, wie auf der Discogs-Seite.
- **Einmal neu geladen:** Tracklisten, die vor dem 04.12.2026 geladen wurden und so aussehen, als enthielten sie eine Überschrift (ein Eintrag ohne Position und Länge neben Einträgen mit Position), lädt der Hintergrund-Download einmal neu – bei der echten Sammlung rund 96 Anfragen. Danach tragen sie ein neueres Datum und werden nie zweimal gefragt, auch wenn ein echter Track weder Position noch Länge hat.
- **Durchgesehen ohne Befund:** Modelle und Schemata V15–V18, Speicher und Autosave, `PositionService` (eine Transaktion, Sicherung, Änderungszähler), Regale und Verlauf, Discogs-Abgleich samt Zusammenführen, Client und Einstellungen, Sortierung (Tab vor Leerzeichen geprüft), Sicherung und automatische Sicherung, Zurücksetzen, Exporte, Cover-Cache, Statistik und Sammlungswert, Platte des Tages und Widget, Protokoll, Ordnerzugriff, Schlüsselbund, Update-Prüfung, Beenden-Entscheidung.
- **Verdacht verworfen:** Veraltete `shelf.copies` in Schreibwegen – mit einer Probe geprüft: Gegenbeziehungen folgen im selben Kontext sofort, Speichern aus einem zweiten Kontext wird je Eigenschaft zusammengeführt. Die Probe ist wieder entfernt.
- **Tests:** `releaseDetailsLeaveOutHeadingsAndKeepIndexParts` (Überschrift fällt weg, Indextrack mit Teilen bleibt, Eintrag ohne `type_` bleibt; Erkennung alter Tracklisten), `tracklistsWithHeadingsAreLoadedOnceMore` (alte Tracklist mit Überschrift wird einmal neu geladen, neue bleibt unberührt, kein zweites Mal).
- **Geprüft:** sauberer Build ohne Warnungen, alle 352 Tests bestanden.

# Menüleisten-Suche und Hintergrund, zweite Prüfung, Durchlauf 2 · 04.12.2026

- **Die Menüleisten-Suche bleibt auf dem Bildschirm:** Sie wächst nach unten und war nirgends begrenzt. Mit 9 Treffern und einem Regal mit 6 Reihen wird sie gut 800 pt hoch. Auf einem kleinen oder skalierten Bildschirm ragte sie unten hinaus, und abgeschnitten war ausgerechnet das Regal. Jetzt wird die Trefferliste scrollbar, sobald der Platz bis zum Dock bzw. Bildschirmrand nicht reicht (mindestens zwei Zeilen hoch). Das Regal bleibt ganz sichtbar, und ↑ ↓ scrollen den markierten Treffer ins Bild. Der Zeiger scrollt nicht, sonst rutschten die Zeilen unter ihm weg. Gemessen werden nur Feld und Regal, nie der gezeigte Teil der Liste: Eine erste Fassung, die das tat, pendelte live endlos zwischen zwei Höhen (100 % CPU). Das ist behoben, bevor es eingecheckt wurde.
- **Gemeinsamer Suchindex je Datenbank:** Der in Durchlauf 1 geteilte Index erkannte seinen Bestand nur an Änderungszählern und der Zahl der Platten. Eine andere Datenbank mit gleich vielen Platten hätte den alten Index bekommen und Platten nicht gefunden. In der App gibt es je Prozess nur eine Datenbank, in den Tests aber viele – aufgefallen ist es an einem neuen Test. Jetzt gehört der Index zu seinem Container (schwach gehalten, damit ein neuer Container an derselben Adresse nicht täuscht).
- **Kommentare:** Zwei veraltete bzw. verrutschte Kommentare in `ShelfQuickSearchModel` berichtigt.
- **Debug:** `--preview-quicksearch-room=` begrenzt die Höhe wie ein kleiner Bildschirm; `dumpwindows` nennt auch die Höhe des Fensters.
- **Tests:** `onlyTheArrowKeysScrollTheList` (nur die Pfeiltasten scrollen, auch am Listenende), `sharedSearchIndexBelongsToItsStore` (zwei Datenbanken mit gleich vielen Platten).
- **Live geprüft in der Demo** (`--demo-background`; die echte App wurde nicht angefasst, Demos nur über ihre PID beendet):
  - Suche „a“ mit 300 pt Platz: Das Fenster ist 340 pt hoch (mit Schattenrand), die Liste scrollt, das Regal ist ganz zu sehen. Nach siebenmal ↓ steht der markierte Treffer im Bild. Danach 0 % CPU.
  - Ohne Begrenzung: wie bisher 765 pt ohne Scrollen; „abc“ getippt („Keine Treffer“) → 124 pt.
- **Geprüft:** Build und alle 350 Tests bestanden.

# Menüleisten-Suche und Hintergrund, zweite Prüfung, Durchlauf 1 · 04.12.2026

- **Kein liegengebliebener Beobachter je Rückkehr aus dem Hintergrund:** Das Statistik-Modell meldete sich für „Alles zurückgesetzt“ an und nie wieder ab. Weil das Hauptfenster nach jeder Rückkehr aus dem Hintergrund neu aufgebaut wird (`ReleasedInBackground`), blieb bei jeder Rückkehr einer mehr übrig. Jetzt meldet es sich beim Abbau ab.
- **Das kleine Regal der Menüleisten-Suche wie Regalseite und Widget:** Es fand die Fächer über Zeile und Spalte, Regalseite und Widget über den Platz im Regal (`sortOrder`). Bei einem nicht ganz stimmigen Bestand hätte die Suche ein anderes Regal gezeigt. Ein Platz ohne Fach sah aus wie ein leeres Fach. Jetzt geht die Suche auch nach dem Platz, und ein Platz ohne Fach ist eine leere Mulde wie im Widget.
- **Ein Suchindex statt zwei:** Die Menüleisten-Suche baute ihren eigenen Index über alle Platten samt Tracklisten, obwohl die Collection denselben schon gemeinsam vorhält (`LibrarySearchIndexes`). Jetzt nutzt sie diesen: halb so viel Speicher, und wer in der Collection gesucht hat, findet die Menüleisten-Suche sofort bereit (und umgekehrt).
- **Durchgesehen ohne Befund:** Protokoll (Rotation, gleichzeitiges Schreiben zweier Instanzen), Ordnerzugriff mit Lesezeichen (veraltet, im Papierkorb), Cover-Cache (gemeinsame Downloads, Leeren während eines Downloads, Widget-Cover ohne Speicher-Cache), Discogs-Client (Takt, Sperre nach 429, Wiederholungen), Widget (Zeitleiste, Datei in einem Stück, alte Cover), Schlüsselbund im Hintergrund, Bedienungshilfe der Schallplatte.
- **Test:** `aTracklistLoadedLaterIsFound` – eine nachgeladene Trackliste findet die Menüleisten-Suche über den gemeinsamen Index.
- **Geprüft:** Build und alle 348 Tests bestanden.

# Menüleisten-Suche und Hintergrund, Durchlauf 2: Randfälle, Live-Prüfung · 04.12.2026

- **Bildschirm abgezogen bei offener Suche:** Die Suche merkte sich den Bildschirm, auf dem sie aufging, und stellte sich bei jeder Höhenänderung dorthin. Wird er abgezogen oder neu angeordnet, stünde sie außerhalb jedes Bildschirms. Jetzt nimmt sie dann den Hauptbildschirm.
- **„Plattenregal x ist da“ aus dem Hintergrund:** Das Update-Fenster wartete nach dem Öffnen des Hauptfensters fest eine Sekunde. Über den neuen Weg (erneutes Öffnen der App) kann das länger dauern. Jetzt fragt es bis zu fünf Sekunden lang alle 250 ms nach.
- **Protokoll:** Beim Start schreibt der automatische Export, dass er eingeschaltet ist und wann er als Nächstes läuft – so lässt sich auch nach einem Start bei der Anmeldung nachlesen, dass er läuft.
- **Debug:** `dumpwindows` nennt auch, ob die Suche offen ist, ihren Text und die Zahl der Treffer.
- **Ohne Befund durchgesehen:** Kürzel ⌥ Leertaste (Carbon, Neuversuch nach Ablehnung), Menü der Schallplatte, Schließen per Klick daneben (kein Wiederöffnen durch denselben Klick), Ein- und Ausblenden mit Überholen, Festhalten und Pfeiltasten, Fachzählung und Platz je Datenstand, Beenden-Entscheidung (`QuitDecision`), automatisches Beenden und App Nap im Hintergrund, Update-Prüfung im Hintergrund, Platte des Tages (Tageswechsel, Aufwachen, Neuversuch fehlender Cover), Wartezeiten über den Ruhezustand (`ContinuousClock`).
- **Gefunden, nicht geändert:** Ein monatlicher Export rückt nach dem 31. auf den 28. und bleibt dort (31. Jan. → 28. Feb. → 28. März). Er läuft trotzdem jeden Monat.
- **Live geprüft in der Demo** (die echte App lief nicht und wurde nicht angefasst):
  - Suche „a“: 6 eingeräumte Treffer mit „Pos. x von 4“ und „Noch nicht einsortiert“ sind richtig gezeichnet.
  - Mit Suchtext geschlossen: Die verborgene Suche ist danach leer („Suchtext „“, Treffer 0“). Wieder geöffnet, beginnt sie leer.
  - Mit `--demo-background`: Letztes Fenster geschlossen → Hintergrund ohne Dock-Symbol. `forgetmain` + „Plattenregal öffnen“ → „Hauptfenster über erneutes Öffnen der App“, das Hauptfenster ist sichtbar, keine zweite Instanz.
  - Start wie bei der Anmeldung (`--simulate-login-launch`): direkt in den Hintergrund, „Plattenregal öffnen“ bringt das Hauptfenster.
  - Nicht live prüfbar: der automatische Export nach dem Start bei der Anmeldung. Die Demo exportiert nie, und ein Debug-Build auf der echten Sammlung übergibt bei der Anmeldung an die installierte App.
- **Geprüft:** Build und alle 347 Tests bestanden.

# Menüleisten-Suche und Hintergrund, Durchlauf 1: Logik und Fehler · 04.12.2026

- **Automatischer Export auch nach dem Start bei der Anmeldung:** Der Export startete mit dem Inhalt des Hauptfensters (`RootView`). Startet Plattenregal bei der Anmeldung direkt in den Hintergrund, kommt dieser Inhalt nie, und der Export lief erst, wenn man das Fenster öffnete. Jetzt startet er in `AppDelegate` mit den anderen Diensten. Die Tracklisten bleiben bewusst beim Fenster: Sie lesen den Discogs-Token, und nach einem Update kann macOS dafür nach dem Schlüsselbund-Passwort fragen – nicht bei der Anmeldung ohne sichtbares Fenster.
- **Testläufe ohne Schallplatte in der Menüleiste:** Tests, die eigene `AppPreferences` zurücksetzen, riefen über `didSet` `ShelfQuickSearch.applySettings()` auf. Im Test-Host legte das eine Schallplatte in die Menüleiste und registrierte ⌥ Leertaste. `applySettings` wirkt jetzt erst nach `start()`, den Testläufe nie aufrufen.
- **Geschlossene Suche leert sich:** Die ausgeblendete Suche behielt ihren Text und ihre Treffer bis zum nächsten Öffnen. Im Hintergrund suchte sie so nach jedem Abgleich und jedem Einsortieren mit dem alten Text erneut und hielt Platten fest, die ein Zurücksetzen löschen kann. Jetzt leert sie sich, sobald sie ganz ausgeblendet ist; auch der gemerkte Platz (`placeCache`) geht mit.
- **Hauptfenster öffnen, auch ohne übergebenes `openWindow`:** „Plattenregal öffnen“ und „In der App“ schrieben nur einen Fehler ins Protokoll, wenn seit dem Start noch nie ein Fenster aufgegangen war. Jetzt öffnet sich die App selbst noch einmal (`NSWorkspace.openApplication`); macOS meldet das als erneutes Öffnen, und SwiftUI bringt das Hauptfenster wie bei einem Klick aufs Dock-Symbol. Ein Klick aufs Widget in diesem Zustand nimmt denselben Weg, statt nur die unsichtbare App zu aktivieren.
- **Mit ⌘H ausgeblendet:** Die Fenster einer ausgeblendeten App gelten als unsichtbar. Das Hauptfenster wurde dann für geschlossen gehalten. Jetzt blendet `showMainWindow` die App zuerst wieder ein.
- **Sicherungen nie doppelt zugleich:** Dauerte eine automatische Sicherung länger als die 3 Sekunden bis zur nächsten (langsamer Netzwerkordner), liefen zwei gleichzeitig. Beide verglichen mit derselben neuesten Datei und räumten dieselben alten Dateien auf. Jetzt wartet die nächste, bis die laufende fertig ist.
- **Kleinigkeit:** Die Suche überspringt Platten ohne Kontext genauso wie gelöschte (`ShelfQuickSearchModel.exists`).
- **Debug:** Vorschau-Taste `forgetmain` (vergisst `openWindow`, für den neuen Weg zum Hauptfenster).
- **Tests:** `menuBarSearchAndShortcutAreOnByDefaultAndPersist` prüft, dass ein Testlauf keine Schallplatte bekommt; `aHoldEndsWhenTheMatchIsGoneOrTheSearchStartsAgain` prüft, dass `reset()` alles leert.
- **Geprüft:** Build und alle 347 Tests bestanden. Live folgt in Durchlauf 2.

# Tests ohne Schlüsselbund, Abschluss der Einstellungs-Prüfung · 03.12.2026

- **Testlauf ohne Schlüsselbund-Abfrage:** Der erste Testlauf nach den beiden Durchläufen hing mit „The test runner hung before establishing connection“. Der Bildschirm war nicht gesperrt.
  - Ursache: Die App als Host der Tests las beim Start den echten Discogs-Token aus dem Schlüsselbund. Nach jedem Neubau ist sie für macOS ein neues Programm, also erschien die Passwortabfrage. Ohne jemanden davor kam der Test-Runner nie zum Zug.
  - Lösung: `KeychainStore` liest und schreibt nichts, wenn die App Tests beherbergt (`XCTestConfigurationFilePath`), genau wie in Demo und Vorschau. Die Tests selbst nutzen ohnehin `FakeKeychain`.
- **Geprüft:**
  - Alle 347 Tests bestanden (345 bisherige und die 2 neuen aus Durchlauf 2), diesmal ohne Abfrage.
  - Live in der Demo, also ohne Schlüsselbund: Regal zeigt Statuspunkte und Kacheln richtig, „Regal hinzufügen“ trägt beim Anlegen die Auswahlfarbe.
  - Daten zeigt alle Größen. Die Sicherungen behalten ihren Wert über den 5-Sekunden-Takt hinweg.
  - Die selbst gestartete Demo wurde per PID beendet. Die echte App wurde nicht angefasst.
- **Offen geblieben:** Die macOS-Passwortabfrage aus dem ersten Testlauf kann noch auf dem Bildschirm stehen. Sie gehört zu einem schon beendeten Prozess und kann abgebrochen werden.

# Einstellungen, Durchlauf 2: Randfälle und Leistung · 03.12.2026

- **Apple-TV-Kopplungen überstehen das Zurücksetzen:**
  - „Einstellungen zurücksetzen“ (und damit auch „Alles zurücksetzen“) löschte bisher die gespeicherte Geräteliste und die Mac-ID. Die Schlüssel im Schlüsselbund blieben dabei liegen.
  - Nach dem nächsten Start wären alle Apple TVs vergessen gewesen, und für sie wäre der Mac ein Fremder geworden.
  - Beides gilt jetzt als Daten und bleibt (`AppleTVLink.pairingKeys` in `ResetService.preservedKeys`). Der Reiter ist zurzeit ausgeblendet, die Kopplungen bleiben trotzdem gespeichert.
  - „Discogs-Token mitschicken“ geht beim Zurücksetzen auch im Speicher auf an. Vorher galt bis zum Neustart der alte Wert.
- **Sicherung → Wiederherstellen während einer Synchronisierung:** Ging der Dialog vor dem Start einer Synchronisierung auf, stellte sein Knopf trotzdem wieder her. Jetzt kommt ein Hinweis, und nichts wird ersetzt. So machte es Durchlauf 1 schon beim Zurücksetzen.
- **Sicherung → seltener neu lesen:** Eine Wiederherstellung meldet Sammlung, Regale und eine neue Sicherung auf einmal. Die Seite las dann dreimal hintereinander jede Platte und jede Sicherungsdatei. Jetzt liest sie einmal, kurz nachdem sich alles beruhigt hat. Beim Öffnen liest sie weiter vor dem ersten Bild, damit kein „ließ sich nicht lesen“ aufblitzt.
- **Allgemein → „Im Hintergrund weiterlaufen“:** Ohne Schallplatte in der Menüleiste und in der Demo steht der ausgegraute Schalter jetzt auf aus, also auf dem, was gilt. So zeigt es auch die Update-Prüfung in der Demo. Die eigene Wahl bleibt gespeichert.
- **Tests:** zwei neue in `SettingsTests`:
  - `onlyOfferedSettingsTabsCanBeRequested`: ein angefragter Reiter nur, wenn der Umschalter ihn zeigt.
  - `resettingSettingsKeepsPairingsAndBackupPlace`: Kopplungen, Ort und Aufbewahrung der Sicherungen bleiben beim Zurücksetzen.
- **Geprüft:** App und Tests bauen fehlerfrei (`build-for-testing`). Die Tests laufen am Ende der Prüfung (siehe dort).

# Einstellungen, Durchlauf 1: Logik und Fehler · 03.12.2026

- **Angefragter Reiter, den es nicht gibt:** Fragt das Hauptfenster einen Reiter an, den der Umschalter gerade nicht zeigt (Apple TV, solange es aus ist), bleibt das Fenster beim bisherigen Reiter. Vorher stand eine Seite ohne gewähltes Segment da (`AppSettingsView.Tab.offered`).
- **Discogs in der Demo:** ↩ im Tokenfeld startet keinen Test mehr. Gesperrt war bisher nur der Knopf.
- **Daten → Zurücksetzen während einer Synchronisierung:** Ging der Dialog vor dem Start einer Synchronisierung auf (Zeitplan, Menüleiste), setzte sein Knopf trotzdem zurück. Jetzt kommt ein Hinweis, und nichts wird zurückgesetzt.
- **Daten → Speicherplatz:**
  - Der Sicherungsordner, womöglich in iCloud Drive, wird nicht mehr alle 5 Sekunden durchgezählt. Gemessen wird er beim Öffnen, bei jeder Rückkehr ins Fenster und nach jeder Sicherung oder einem Ordnerwechsel (`ShelfAutoBackup.version`).
  - Überholen sich Messungen, zeigt jeder Teil den Wert der zuletzt gestarteten. Vorher konnte eine langsame, ältere Messung eine neuere überschreiben.
- **Export → „Jetzt exportieren“:**
  - Sind alle gewählten Listen inzwischen leer, sagt ein Hinweis, dass nichts exportiert wurde und die letzten Dateien bleiben. Vorher blieb eine alte Meldung stehen.
  - Ein schneller zweiter Klick zeigt nicht mehr „Der Vorgang wurde abgebrochen“.
- **Regal:**
  - ↩ im Namensfeld eines neuen Regals legt sicher nur ein Regal an, auch wenn Feld und Standardknopf die Taste beide bekommen.
  - Die Kacheln nehmen zentrale Werte: `settingsTileMinHeight`, `restingBackground`, `statusDotSize` und `borderWidth` für den Rand der Fächer.
  - „Regal hinzufügen“ trägt beim Anlegen die Auswahlfarbe wie ein gewähltes Regal.
- **Apple TV (ausgeblendet):** Ein angefangener Code verschwindet, wenn die Kopplung endet. Das Codefeld nimmt die zentrale Breite `nameFieldWidth`.
- **Einheitlicher Ladering:** Der kleine Ring neben einer Zeile war mal 13, mal 14 pt groß. Jetzt nimmt er überall `AppStyle.inlineActivitySize`: Token prüfen, Zurücksetzen, Apple TV, Tracklist laden, Synchronisierung.
- **Geprüft:** Build erfolgreich. Die Tests laufen auf Wunsch erst am Ende der Prüfung (siehe dort).

# Schatten überall aus zentralen Stufen · 03.12.2026

- **Schatten nach Höhe über der Seite:** `AppStyle` hat jetzt eine Schattenskala:
  - `knobShadow`: Reglerknopf im Schnell-Editor.
  - `cardShadow`: Karten der Einstellungen, Tabellenkarten, Regalkorpus in Klassisch.
  - `floatingShadow`: Aktivitätskapsel, Suchergebnisse im Regal.
  - `floatingButtonShadow(prominent:)`: runde schwebende Knöpfe.
  - `panelShadow`: Panel über der Seite.
  - Dazu die schon vorhandenen Stufen `tileShadow` und `featureCoverShadow`.
- **Keine freien Schatten mehr in Ansichten.**
  - Angeglichen haben sich dabei die Aktivitätskapsel und die Suchergebnisse im Regal. Sie teilen sich jetzt einen Schatten (vorher 10 pt und 14 pt weich).
  - Der Regalkorpus in Klassisch nimmt den Schatten der Karten (7 statt 8 pt).
- **Bewusst ausgenommen (gezeichnete Geometrie):**
  - Schatten der Cover-Rahmen (`RecordFrame`, mit dem Widget geteilt).
  - Mulden und Auswahl der Fächer im Regalbild.
  - Miniaturen und Farbpunkt in den Darstellungs-Einstellungen.
- **Geprüft:** Build und 345 Tests bestanden. Live in der Demo, deren Einstellungen getrennt liegen, in Modern und Klassisch: Regalseite mit schwebenden Suchergebnissen, Regalkorpus, schwebendem Knopf und Warnhinweis sowie das Panel mit den Plattendetails über der Statistik sind richtig gezeichnet. Die echte App und ihre Einstellungen wurden nicht angefasst.

# Statistik: Design-Werte zentral festgelegt · 03.12.2026

- **Neue zentrale Stufen in `AppStyle`:**
  - **Diagramme:** `chartBarFade` und `chartBarDimmedFade` für den Balkenverlauf, `chartDimmedOpacity` für Segmente, wenn ein anderes überfahren wird, `chartShareBarOpacity`, `chartShareBarHeight` und `chartTrack` für Anteilsbalken, `chartGuideOpacity` für die Hilfslinie, `chartMarkRadius`, `chartSwatchSize` und `chartLegendBarWidth` für Balkenecken und Legende.
  - **Hervorhebung:** `tintedHighlightOpacity` für eine Tönung in eigener Farbe. Die gewählte Option nutzt sie jetzt auch.
  - **Schatten:** Schatten als `AppShadow`, mit den Stufen `tileShadow(hovering:)` und `featureCoverShadow`.
  - **Bewegung:** `hoverLiftScale` für ein Cover unter dem Zeiger.
  - **Schrift:** `featureTitle` und `featureSubtitle` für eine einzeln gezeigte Platte.
- **Statistikseite umgestellt:** Balken, Klangbild, Ranglisten, Wertverlauf, Kacheln und Zufallsfund nehmen nur noch diese Stufen.
- **Angeglichen:**
  - Die Cover unter „Zuletzt hinzugefügt“ tragen jetzt denselben Rahmen wie jedes Cover im Raster (`atelierRecordSleeve`) statt eines eigenen Schattens.
  - Die Anteilsbalken der Klangbild-Legende stehen wie die der Ranglisten auf einer Spur und leuchten beim Überfahren auf. Beide haben jetzt dieselbe Deckkraft.
  - Zufallsfund und Detailfenster einer Platte teilen sich den Coverschatten (in Klassisch und Vinyl keinen, die Hülle bringt ihren eigenen) und die Schrift der Nebenzeile.
- **Geprüft:** Build und 345 Tests bestanden. Live mit der echten Sammlung, nur lesend: Klangbild, Top-Künstler, Labels, Zufallsfund, Zeitreise (ein Jahrzehnt überfahren, die anderen gedimmt), „Zuletzt hinzugefügt“ mit Rahmen und das Detailfenster einer Platte sind richtig gezeichnet.
- **Noch offen außerhalb der Statistik:** Auch anderswo stehen Schatten noch als freie Werte, zum Beispiel beim Panel, beim Aktivitätsring, bei den Suchergebnissen im Regal und beim schwebenden Knopf. Sie können die neuen `AppShadow`-Stufen nutzen.

# Statistik geprüft, Durchlauf 2: Zeitreise robuster, Live-Prüfung · 03.12.2026

- **Zeitreise ohne Ausreißer auf der Achse:** Eine Jahres- oder Jahrzehntgruppe, deren Kennung nicht mit einer Jahreszahl beginnt, zählte als Jahr 0. Die Achse reichte dann über zweitausend leere Jahre. Solche Gruppen bleiben jetzt draußen (`TimeTravel.bars`, als Funktion testbar).
- **Ohne Befund durchgesehen:**
  - Reihenfolge der Ladevorgänge nach Abgleich, Speichern und Zurücksetzen (Generationszähler, verborgene Seite).
  - Gleichstände bei „Stärkstes Jahrzehnt“ und „Häufigstes Jahr“ (das frühere gewinnt, immer gleich).
  - Beträge mit Leerzeichen oder Apostroph als Tausendertrenner.
  - Flache Wertkurven.
  - Leere Bereiche ohne Sammlung.
- **Gefunden, nicht geändert (Design):** Einige Werte auf der Statistikseite sind noch frei gewählt statt zentral festgelegt:
  - der große Interpretenname im Zufallsfund (`.largeTitle` fett) und sein Titel (`.title2`)
  - Schatten und Vergrößerung der Cover unter „Zuletzt hinzugefügt“ und im Zufallsfund
  - Deckkraft der Balkenverläufe und der Ranglisten-Spur
  - Farbfelder der Klangbild-Legende (3 pt Radius, 10 pt)
- **Test:** `timelineBarsSpanOnlyReadableYears`.
- **Geprüft:** Build und 345 Tests bestanden. Live mit der echten Sammlung (858 Platten), nur lesend: Die ganze Seite von oben bis zu den Fußnoten ist richtig gezeichnet, die Fußnoten liegen frei vom schwebenden Knopf. Geprüft wurden Sammlungswert mit Verlauf, „Auf einen Blick“ (darunter „Neu in 2026“: 81 Platten), Wertentwicklung, Klangbild mit „Weitere (39)“, Top-Künstler und Labels, Zufallsfund mit Fach, Zeitreise, Neuzugänge und „Zuletzt hinzugefügt“.

# Statistik geprüft, Durchlauf 1: Hinweis ohne Sammlung, Jahreskachel, Ladefehler · 03.12.2026

- **Hinweis ohne Sammlung:** Die leere Statistik bat auch mit eingetragenem Token darum, den Token einzutragen. Jetzt heißt es dann „Eine Synchronisierung holt sie.“, wie in Collection und Wantlist.
- **Kachel „Neu in …“:** Jahr und Zeitraum („1. Jan. bis 3. Dez.“) kamen aus dem heutigen Datum, die Zahlen aus der letzten Berechnung. Blieb die App über Silvester offen, stand über den Zahlen des alten Jahres schon das neue. Jetzt merkt sich die Berechnung, wofür sie gezählt hat (`CollectionStatistics.countedAt`), und die Kachel nennt genau das.
- **Kein alter Ladefehler über neuen Zahlen:** Scheiterte eine Neuberechnung, die eine neuere schon abgelöst hatte, oder eine, die das Zurücksetzen abgebrochen hatte, erschien ihr Fehler trotzdem als Banner. Jetzt zählt nur der Fehler der laufenden Berechnung (`StatisticsViewModel.reload`).
- **Design:** Die Trennlinie zwischen den Bereichen nimmt die zentrale Haarlinie (`AppStyle.hairlineWidth`) statt einer freien Breite von 1 pt.
- **Ohne Befund durchgesehen:** Zählung und Rangfolgen (`CollectionAnalyticsService`), Währungen und Beträge (`DiscogsMoney`), Speichern des Sammlungswerts (Tagesregel, geänderte Sammlung während der Abfrage), Wertverlauf, Klangbild und seine Trefferfläche, Zufallsfund, Neuzugänge (auch über Zeitumstellungen), Anordnen der Bereiche.
- **Test:** `countedAt` in `additionsThisYearCompareWithSameStretchLastYear`.
- **Geprüft:** Build und 344 Tests bestanden.

# Wantlist geprüft, Durchlauf 2: Suche nach dem Jahr · 03.12.2026

- **Jahr in der Wantlist-Suche:** Die Collection findet eine Platte über ihr Jahr („1999“), die Wantlist fand sie so nicht. `WantlistPresentation.searchText` nimmt das Jahr jetzt mit auf, wie `SortingService.searchText`.
- **Ohne Befund durchgesehen:**
  - Laden der Wantlist von Discogs: Seitenprüfung, Doppelte, IDs.
  - Die drei Reihenfolgen der Übersicht (Zufall je Release, „Neueste zuerst“ mit undatierten Einträgen am Ende).
  - Aktualisierung nach einem Abgleich, der nur Notizen oder Daten ändert (über `libraryVersion`).
  - Die gemeinsamen Listen in `LibraryRecords`.
  - Suchindex und Rechtsklick-Menü (in der Demo ohne Discogs-Link).
- **Test:** Suche nach dem Jahr in `wantlistPresentationSearchesMetadataCaseAndAccentInsensitively`.
- **Geprüft:** Build und 344 Tests bestanden. Live mit der echten Wantlist (903 Einträge), nur lesend: Die Suche „1995“ zeigt genau die beiden Releases aus 1995. Vorher fand sie keine.

# Wantlist geprüft, Durchlauf 1: Popover, leere Liste, Export · 03.12.2026

- **Popover und Menü verschwundener Einträge:** Verschwand ein Eintrag mit offenem Popover oder Menü (Abgleich, Suche), blieb der Zustand stehen. In der Liste zeigte das Popover dann eine leere Fläche. Kam der Eintrag wieder, öffnete es sich von selbst. Jetzt schließt `applyQuery` beides, wenn der Eintrag nicht mehr zu sehen ist.
- **Wechsel zwischen Raster und Liste:** Ein im Raster geöffnetes Popover tauchte nach dem Umschalten mitten in der Liste wieder auf, weil beide Darstellungen denselben Zustand teilen. Der Wechsel schließt Popover und Menü jetzt.
- **Leere Wantlist mit Token:** Der Hinweis bat auch mit eingetragenem Token darum, den Token einzutragen. Jetzt steht dort „Eine Synchronisierung holt sie.“, wie bei der Collection. Der Token-Hinweis erscheint nur noch ohne Token.
- **Export ohne doppelte Zeilen:** Ohne aktuelles Konto listete der Export eine Platte, die zwei Konten suchen, zweimal. Die Seite zeigte sie einmal. Jetzt gilt für beide dieselbe Regel (`WantlistItem.make`).
- **Ohne Befund durchgesehen:** Zusammenführen der Wantlist beim Abgleich (Doppelte, entfernte Einträge, nur gesuchte Releases), Suchindex der Wantlist, Sortierung, Tabelle, Discogs-Link in der Demo.
- **Test:** `wantlistListsAReleaseOnceAcrossAccounts` (in `ExportTests`).
- **Geprüft:** Build und 344 Tests bestanden.

# Wantlist nach dem Zurücksetzen, Regalplatz im Popover · 03.12.2026

- **Wantlist nach „Alles zurücksetzen“:** Wie bisher die Collection behielt die Wantlist nach dem Zurücksetzen ihre Listen, die Scrollposition und ein offenes Popover oder Menü. Das waren Verweise auf gelöschte Einträge. Auf einer gerade nicht gezeigten Seite blieben sie, bis man sie wieder öffnete. `WantlistView` hört jetzt auf `.plattenregalDidReset` und verwirft das alles (`forgetEntries()`).
- **Regalplatz im Popover bleibt aktuell:** Das Popover einer Platte merkte sich die Fachbeschriftung („B – M · Position 3“), bis die Platte selbst das Fach wechselte. Wurden andere Platten einsortiert oder verschoben, Fächer geändert oder Interpreten beim Abgleich umbenannt, stand dort eine alte Beschriftung. Gleiches galt nach einer anderen zweiten Sortierung. `ShelfLabelCache` rechnet jetzt auch nach diesen Änderungen neu (Zähler aus `LibraryChanges`, zweite Sortierung).
- **Test:** `popoverLabelFollowsOtherRecords` (in `CabinetTests`).
- **Geprüft:** Build und 343 Tests bestanden. Das Zurücksetzen lässt sich nicht live prüfen, weil es auch den Discogs-Schlüssel löscht.

# Track-Treffer ohne Notensymbol · 03.12.2026

- Steht bei der Suche unter einem Cover der gefundene Track, fehlt jetzt das Notensymbol davor: „B1 · Knackfrisch“ statt „♪ B1 · Knackfrisch“. Die Akzentfarbe zeigt weiter, dass es ein Track ist. Das gilt für Collection und Wantlist (`MatchedTrackLine`).
- **Geprüft:** Build und 342 Tests bestanden. Live mit der echten Sammlung, nur lesend: Die Suche „extrawelt knackfrisch“ zeigt die Zeile ohne Symbol.

# Collection geprüft, Durchlauf 2: Zurücksetzen · 03.12.2026

- **Nach „Alles zurücksetzen“ keine gelöschten Platten mehr in der Hand:** Die Collection behielt nach dem Zurücksetzen ihre Listen (Raster, Gruppen, Tabelle), die Scrollposition und ein offenes Popover oder Menü. Das waren Verweise auf gelöschte Platten. `CollectionView` hört jetzt auf `.plattenregalDidReset` und verwirft das alles (`forgetCopies()`), wie es die Regalseite schon tat.
- **Ohne Befund durchgesehen:** Cover-Gruppen (`CollectionCoverGroup`), die drei Reihenfolgen der Übersicht (`OverviewOrder`), `DiscogsDate.parse` (etwa 1 µs je Datum, kein Engpass), `RecordCard`, `CoverGrid`, Scrollanker, Klicks in der Tabelle, `isInCurrentCollection`, das Zusammenführen beim Abgleich (es löscht nur Releases ohne Exemplar) und `ResetService`.
- **Gefunden, nicht Teil dieses Bereichs:** Die Wantlist hat dieselbe Lücke beim Zurücksetzen. Im Popover einer Platte kann der Regalplatz veralten, solange andere Platten verschoben werden.
- **Geprüft:** Build und 342 Tests bestanden. Live mit der echten Sammlung, nur lesend: Die Suche „extrawelt knackfrisch“ zeigt unter dem Cover „B1 · Knackfrisch“ (vor Durchlauf 1 stand dort kein Track). Das volle Raster ist vollständig und richtig gezeichnet. Das Zurücksetzen lässt sich nicht live prüfen, weil es auch den Discogs-Schlüssel im Schlüsselbund löscht.

# Collection geprüft, Durchlauf 1: Cover, Track-Treffer, Sortierung · 03.12.2026

- **Kein fremdes Cover für einen Frame:** Zeigt eine Zelle eine andere Platte als vorher (eine wiederverwendete Tabellenzeile, „Gezeichnete Cover“ eingeschaltet), zeichnete `CoverView` bis zum Laden das alte Bild oder dessen Fehlersymbol. Jetzt gilt beides nur für die Adresse, für die es geladen wurde. Bis dahin steht der Platzhalter oder das Bild aus dem Speicher.
- **Track unter dem Cover bei der Suche:** Eine Suche aus Interpret und Track („moby porcelain“) fand die Platte, zeigte aber keinen Track, weil jedes Wort im Tracktitel stehen musste. Jetzt reichen die Wörter, die nicht schon in Interpret oder Titel stehen (`Release.track(matching:)`). Gilt auch für die Wantlist.
- **Sortieren schneller:** `SortingService.sorted` nimmt die Sortierschlüssel aus dem gemeinsamen Speicher (`ShelfSortKeys`), wie es `first(_:of:)` schon tat. Bisher baute es jeden Schlüssel bei jeder Neusortierung der Collection (nach jeder Synchronisierung, Einstellung, verschobenen Platte) neu aus der Platte. Die ID wird nur noch bei Gleichstand gelesen. `sortedByAlphabetSection` ordnet die Buchstaben über das Objekt statt über die ID zu, das sind zwei Lesezugriffe weniger je Platte.
- **Abstandsskala:** Das Popover eines Covers hatte zwischen Label, Jahr und Style einen freien Abstand von 3 pt. Jetzt nimmt es die Stufe `tightSpacing` (4 pt).
- **Test:** `track(matching:)` mit Interpret plus Track und mit einem Wort nur im Label (in `DiscogsSyncTests+Fetching`).
- **Geprüft:** Build und 342 Tests bestanden. Live-Prüfung folgt nach Durchlauf 2.

# Regal geprüft, Durchlauf 2: Rechtsklick im Raster, Menüleisten-Suche · 03.12.2026

- **Rechtsklick im Fachraster eindeutig:** Der Rechtsklick findet die Kachel über die Rahmen, die jede Kachel meldet (`GridSecondaryClicks`). Verschwindet eine Kachel, ohne sich abzumelden (das lazy Raster tut das nicht immer), bleibt ihr alter Rahmen stehen. Rückt danach eine andere Platte an diese Stelle, enthalten zwei Einträge den Klickpunkt. Bisher entschied die zufällige Reihenfolge des Wörterbuchs, und manchmal war es die Platte, die dort nicht mehr steht. Ihr Menü hatte dann keine Kachel und erschien nicht. Jetzt gewinnt die zuletzt gemeldete Kachel. Das betrifft auch „Platte hinzufügen“, das denselben Baustein nutzt. Ob das der früher gemeldete Fall war (Rechtsklick auf die Nachbarin der markierten Platte tat nichts), ist offen. Er ließ sich nicht nachstellen.
- **Menüleisten-Suche:** Ihre Fachnamen folgen jetzt auch einer geänderten Reihenfolge bei gleichem Interpreten, wie ihre Platzangabe es schon tat (`ShelfQuickSearchModel.search`).
- **Ohne Befund geprüft:** Positionen und Verlauf (Verschieben, Herausnehmen, Rückgängig samt „Gesucht“ und „Ohne Regalplatz“, Sperren und Löschen von Fächern), Regale (Größe, Aktivieren, Löschen), Sicherung und Wiederherstellung, alphabetische Einordnung (Fachgrenzen, gemischte Fächer, mehrere Regale), „Sortierung prüfen“ (kürzeste Folge von Umstellungen), „Platte hinzufügen“ mit beiden Reihenfolgen, Suche, Tabellen-Scrollen und Abwählen.
- **Test:** `newerReportWinsOverAStaleCell`.
- **Geprüft:** Build und 342 Tests bestanden. Den Rechtsklick nicht erneut live geprüft: Der Fall mit dem veralteten Rahmen lässt sich gezielt nicht herbeiführen. Der neue Test deckt die Auswahl ab.

# Regal geprüft, Durchlauf 1: Platzkarte, Zählungen, Positionseditor · 03.12.2026

- **Platzkarte „Hier steht …“:** Steht eine gefundene Platte ganz hinten im Fach, hieß es bisher „Position 12“ statt „ganz rechts“. Die Karte zählte die Platte selbst zu den anderen. Jetzt misst sie an den übrigen Platten (`Placement.placeText`). Die Anzahl „N Platten im Fach“ und die Angabe beim zweiten passenden Fach zählen wie Raster und Tabelle (`Shelf.recordCount`).
- **Gleiche Zählung überall:** Die Zahl auf der Fachkachel (`ShelfStatistics`) und die Summe eines Regals (`Cabinet.recordCount`, Einstellungen → Regale, Löschen eines Regals) zählten alle Einträge der Beziehung. Raster und Tabelle zählen nur Platten, die wirklich in dem Fach stehen. Direkt nach dem Umstellen kann SwiftData eine Platte kurz auf beiden Seiten führen. Jetzt zählen alle gleich.
- **Reihenfolge bei gleichem Interpreten:** Wird sie in den Einstellungen geändert, rechnet die Regalseite Fachnamen und eine offene Platzkarte neu (`KallaxView.statsSignature`). Bisher geschah das erst bei der nächsten anderen Änderung.
- **Positionseditor (Klick auf eine Platte):** Beim Schließen speicherte er die angezeigte Position noch einmal, auch wenn nichts verschoben wurde. Hatte sich die Platte inzwischen verschoben, rückte sie zurück. Jetzt speichert er beim Schließen nur, wenn gerade gezogen wurde. Jeder andere Schritt ist ohnehin sofort gespeichert.
- **Löschen bestätigen:** Ist die Platte beim Bestätigen schon fort (Synchronisierung, Zurücksetzen), passiert nichts mehr. Bisher wurde sie dann noch gelesen, und das hätte die App beenden können.
- **Verlauf:** Rückgängig gemachte Einträge sind jetzt mit dem zentralen Wert abgeblendet (`AppStyle.dimmedOpacity`, wie abgehakte Schritte in „Sortierung prüfen“). Vorher stand dort eine eigene Zahl.
- **Tests:** `placementCardNamesTheEndsOfACompartment`, `compartmentCountsMatchTheContents`.
- **Geprüft:** Build und 341 Tests bestanden. Live in der Demo (Modern hell, `--preview-place`): „Beastie Boys“ als letzte von 4 Platten zeigt „ganz rechts · 4 Platten im Fach“ (vorher „Position 4“), „Aphex Twin“ an dritter Stelle „Position 3 · 4 Platten im Fach“. Die Kachelzahlen stimmen mit dem Inhalt überein. Nicht live geprüft: Positionseditor beim Schließen, Löschen bei schon entfernter Platte (beides schwer nachzustellen, Code gelesen).

# „Platte hinzufügen“ und „Einsortieren“ ohne Zähler in der Karte · 03.12.2026

- **Zähler entfernt:** Die Fachkarte zeigt nach dem Hinzufügen kein „N Platte(n) hinzugefügt“ mehr, „Einsortieren“ kein „N Platte(n) einsortiert“. Beide nutzen dieselbe Ansicht (`ShelfAssignmentView.targetCard`). Rechts in der Karte steht nur noch der Umschalter abc | Nummernliste, die Trennlinie davor entfällt. Dass eine Platte hinzugefügt wurde, zeigen ihre Zeile, die aus der Liste verschwindet, und die Kartenzeile „Zuletzt …“.
- `AssignmentTally` bleibt für den Verlauf („N Änderungen rückgängig“), seine Beschreibung nennt jetzt den Verlauf. `ShelfAssignmentSession.addedCount` bleibt, die Tests zählen damit die Hinzufügungen. Die vier Zählertexte sind aus dem String-Katalog entfernt.
- **Doku:** Im README ist der Zähler bei „Platte hinzufügen“ gestrichen, beim Verlauf steht die Beschreibung jetzt vollständig dort.
- **Geprüft:** Build und 339 Tests bestanden. Live in der Demo (Modern hell, Manuell): Ein echter Klick auf die erste Zeile fügte „Bonobo“ hinzu (Fach danach „A – Bo“, Karte „„Kendrick Lamar“ ans Ende, nach „Bonobo““), rechts nur der Umschalter, kein Zähler. „Einsortieren“ (Klassisch hell, `--preview-sortin`) per Schnappschuss: Karte ohne etwas rechts. Den Verlauf mit seinem Zähler nicht live angesehen (unverändert).

# „Was ist neu“ 1.0.5 an den neuen Umschalter angepasst · 03.12.2026

- **Zwei Zeilen von 1.0.5 korrigiert**, deutsch und englisch (`AboutView`, String-Katalog). „Einsortieren: … – mit „Manuell“ kommt jede Platte ans Ende.“ heißt jetzt „… – mit der nummerierten Liste in der Fachkarte kommt jede Platte ans Ende.“, weil der Umschalter Symbole statt Worte zeigt. „Einstellungen: neuer Bereich „Experimentell“ mit den App-Symbolen und einem Lichtlauf als Erinnerung an die Wahl.“ heißt jetzt „… mit den App-Symbolen.“, weil es den Lichtlauf nicht mehr gibt. Version bleibt 1.0.5, sie ist nicht veröffentlicht. Damit ist der offene Punkt aus dem vorigen Eintrag erledigt.
- Webseite, Marketing und Release-Hinweise enthalten die Zeilen nicht. Die bereits gebaute `dist/Plattenregal-1.0.5.dmg` enthält noch den alten Stand und ist vor einer Veröffentlichung neu zu bauen.
- **Geprüft:** Build und 339 Tests bestanden (darunter: neuester Changelog-Eintrag = Version der App).

# „Platte hinzufügen“: Reihenfolge als Symbol-Umschalter in der Fachkarte, Lichtlauf entfernt · 03.12.2026

- **Umschalter in die Karte:** Die Wahl Alphabetisch | Manuell stand bisher in einer eigenen Zeile links unter der Fachkarte. Jetzt sitzt sie rechts in der Karte, direkt neben der Zeile, die ihre Wirkung beschreibt („Jede Platte kommt an ihre alphabetische Stelle“ / „… ans Ende, in der Reihenfolge deiner Klicks“). Die eigene Zeile entfällt, und die Liste rückt nach oben (`ShelfAssignmentView.targetCard`, `orderPicker`).
- **Symbole statt Worte:** Weiterhin der kleine Glas-Umschalter (`GlassSegmentedPicker`), jetzt mit den SF Symbols `textformat.abc` (Alphabetisch) und `list.number` (Manuell, die Nummern stehen für die Klickreihenfolge). Beide Optionen bleiben sichtbar. Tooltip und VoiceOver nennen „Alphabetisch“/„Manuell“, die Gruppe heißt „Reihenfolge“ (`ShelfAddOrder.systemImage`).
- **Zähler:** Nach der ersten Platte steht „N Platte(n) hinzugefügt“ links vom Umschalter, getrennt durch eine feine Linie (`ControlSeparator`). Die Karte bleibt dabei gleich hoch. „Einsortieren“ (für das ganze Regal) zeigt wie bisher nur den Zähler.
- **Lichtlauf entfernt:** Den Lichtlauf um die Wahl gibt es nicht mehr: `LightRun`, die Zeiten `AppStyle.lightRun…`, `lightRunDue` am Picker, `orderHintDue` in der Sitzung, der Schalter samt Karte „Platte hinzufügen“ unter Einstellungen → Experimentell (dort steht nur noch „App-Symbol“) und der Schlüssel `shelfAddOrderLightRun`. Ein bereits gespeicherter Wert bleibt ungenutzt liegen. Nicht mehr gebrauchte Texte sind aus dem String-Katalog entfernt.
- **Test robuster:** `addingListsFittingRecordsFirstPausedInPlace` setzt „Alphabetisch“ jetzt ausdrücklich. Vorher übernahm er die auf dem Mac gespeicherte Wahl und schlug fehl, wenn dort „Manuell“ stand.
- **Doku:** README (Abschnitt „Platte hinzufügen“, Suchliste, Tabelle der Einstellungen) und das Handbuch (deutsch und englisch) beschreiben jetzt den Umschalter mit Symbolen. Die Handbuch-PDFs wurden nicht neu erzeugt, das geschieht beim nächsten Release-Bau.
- **Geprüft:** Debug-Build, 339 Tests bestanden. Live in der Demo angesehen: Klassisch hell (abc gewählt) und dunkel (Nummern gewählt) per `--snapshot`, Modern hell per Fensteraufnahme. Nach einem echten Klick auf die erste Zeile erschienen in Modern Zähler und Trennlinie links vom Umschalter, die Karte blieb gleich hoch. Nicht live geprüft: das Umschalten selbst per Klick auf den Picker (dessen Verhalten ist unverändert) und Vinyl.
- **Offen:** „Was ist neu“ für 1.0.5 (`AboutView`) nennt noch „einem Lichtlauf als Erinnerung an die Wahl“. Version 1.0.5 ist gebaut, aber nicht veröffentlicht. Diese Zeile ist vor einer Veröffentlichung anzupassen.

# Bei der Anmeldung nur noch die installierte App starten · 25.11.2026

- **Anlass:** Nach dem Neustart des Macs stand die Schallplatte in der Menüleiste, aber der Klick aufs Plattenregal im Dock meldete „Plattenregal ist bereits geöffnet“; „Plattenregal öffnen“ im Menü der Schallplatte brachte ein zweites Dock-Symbol. Ursache: Das Anmeldeobjekt zeigte laut `sfltool dumpbtm` auf den Debug-Build in `DerivedData` (ebenfalls 1.0.5), nicht auf `/Applications/Plattenregal.app`. macOS merkt sich das Anmeldeobjekt (`SMAppService.mainApp`) über die Bundle-ID, und auf dem Mac lagen sechs Kopien damit.
- **Schalter abgesichert:** „Bei der Anmeldung öffnen“ lässt sich nur noch in der installierten Kopie einschalten (`AppInstallation.isInstalled`: nicht in `DerivedData`/`Build/Products`, nicht auf `/Volumes`, nicht in der App Translocation, nicht im Papierkorb; ein Debug-Build nie). Anderswo ist der Schalter aus und gesperrt, mit Hinweis (deutsch und englisch); ausschalten geht von überall.
- **Übergabe bei der Anmeldung:** Startet trotzdem eine nicht installierte Kopie bei der Anmeldung (wie jetzt der Debug-Build), öffnet sie die installierte Kopie und beendet sich (`LoginHandOff`). Die installierte startet wie bei der Anmeldung (nur die Schallplatte), wartet bis zu 15 s auf die Sammlung und trägt sich neu als Anmeldeobjekt ein. Läuft sie schon, beendet sich die andere nur. Klappt das Öffnen nicht, startet die Kopie wie bisher.
- **Protokoll:** Die Startzeile sagt „nicht installiert“, wenn die App aus Xcode oder dem Disk-Image läuft.
- **Geprüft:** Release- und Debug-Build, 339 Tests bestanden (neu: welche Pfade als installiert gelten, welche Kopie die Übergabe bekommt, wie lange der Vermerk gilt). Live mit `--simulate-login-launch` im Debug-Build: Läuft `/Applications/Plattenregal.app`, beendet sich der Debug-Build sofort. Ist sie beendet, öffnet der Debug-Build sie und beendet sich nach 0,2 s; die installierte App öffnete die Sammlung (857 Exemplare) ohne Wartefehler. Nicht live geprüft: das Neu-Eintragen nach der Übergabe und der gesperrte Schalter. Beides ist erst in einer installierten Version mit diesem Stand zu sehen, die installierte 1.0.5 kennt beides noch nicht. Für jetzt muss das Anmeldeobjekt in der installierten App einmal aus- und wieder eingeschaltet werden.

# DMG 1.0.5 neu gebaut, „Was ist neu“ um den aufgeräumten Einsortier-Hinweis ergänzt · 21.11.2026

- **„Was ist neu“ (1.0.5)** um eine dritte Zeile ergänzt, deutsch und englisch: „Einsortieren: ist nichts mehr einzusortieren, steht nur noch der Hinweis mittig im Fenster.“ / “Sorting in: with nothing left to sort in, only the note remains, centered in the window.” Version bleibt 1.0.5 (102032) – das zuvor gebaute DMG war noch nicht veröffentlicht.
- **DMG** `dist/Plattenregal-1.0.5.dmg` neu gebaut (`Scripts/make-dmg.sh`, Release nach `clean`), ersetzt das DMG von heute früh: 14 899 844 Bytes, SHA-256 `8e37c7b4…4cd42c7`. Handbuch-PDFs unverändert (Version gleich, Handbuch beschreibt den Hinweis nicht).
- **Geprüft:** 336 Tests bestanden (darunter: neuester Changelog-Eintrag = Version der App). `hdiutil verify` gültig; in der DMG App 1.0.5 (102032), ab macOS 27.0, nur arm64, `codesign --verify --deep --strict` ohne Befund, Widget und Dock-Plugin dabei, Handbücher identisch mit dem Repository, keine Vorschau-Schalter im Release, neue Zeile deutsch im Programm und englisch in `en.lproj`. Nicht notarisiert, nicht veröffentlicht.

# „Platte hinzufügen“ und „Einsortieren“ ohne Kopfbereich, wenn nichts mehr einzusortieren ist · 21.11.2026

- **Leeres Fenster aufgeräumt:** Bleibt in „Platte hinzufügen“ (das „+“ am Fach) oder in „Einsortieren“ (das „+“ in den Aktionen des runden Knopfs) keine Platte zum Einsortieren übrig – nur noch gesuchte („Nur noch gesuchte Platten“ mit Knopf „Suchliste“) oder alles eingeräumt („Alles einsortiert“) –, entfallen die Fach-Karte oben und der Umschalter „Alphabetisch | Manuell“. Der Hinweis steht dann allein und waagrecht wie senkrecht mittig im Fenster (`ShelfAssignmentView`, Kopf in `header(showsTarget:)`).
- Ein leeres Fenster öffnet gleich ohne Kopf (keine Einblendung beim Öffnen); läuft die Liste erst im offenen Fenster leer (letzte Platte hinzugefügt oder auf die Suchliste gesetzt), blendet der Kopf weich aus und kommt zurück, sobald eine Platte in den Einstellungen als gefunden markiert wird. Eine Fehlermeldung bleibt auch im leeren Fenster oben sichtbar.
- **Geprüft:** Debug-Build, 336 Tests bestanden. Schnappschüsse der Demo (Klassisch hell/dunkel) mit vorübergehend geänderten Demodaten, beide Wege (`--preview-add`, `--preview-sortin`): alle offenen Platten gesucht → nur der Hinweis mit „Suchliste“, mittig; alles einsortiert → nur „Alles einsortiert“, mittig; Normalfall → Karte und Umschalter unverändert. Demodaten danach zurückgesetzt. Das Leerlaufen im offenen Fenster (Animation) nur im Code geprüft, nicht live geklickt.

# Version 1.0.5 und DMG gebaut · 21.11.2026

- **Version** 1.0.5 (Build 102032, vorher 1.0.4 / 102031), damit die veröffentlichte `dist/Plattenregal-1.0.4.dmg` unberührt bleibt. „Was ist neu“ (`Changelog`) mit zwei Zeilen für 1.0.5, deutsch und englisch: manuelles Füllen der Fächer, neuer Bereich „Experimentell“.
- **DMG** `dist/Plattenregal-1.0.5.dmg` (`Scripts/make-dmg.sh`, Release nach `clean`), 14 893 146 Bytes, SHA-256 `977d969d…25f8226e`. Handbuch-PDFs mit 1.0.5 neu erzeugt (enthalten den Satz zu „Manuell“).
- **Geprüft:** 336 Tests bestanden (darunter: neuester Changelog-Eintrag = Version der App). `hdiutil verify` gültig; in der DMG App 1.0.5 (102032), ab macOS 27.0, nur arm64, `codesign --verify --deep --strict` ohne Befund, Widget und Dock-Plugin dabei, Handbücher identisch mit dem Repository, keine Vorschau-Schalter im Release, englische Texte im Bundle. Nicht notarisiert, nicht veröffentlicht, nicht in `/Programme` installiert, kein Release-Text (`dist/Hinweise-1.0.5.md`) – das folgt bei einer Veröffentlichung.

# Neuer Reiter „Experimentell“: Lichtlauf wählbar, App-Symbol umgezogen · 21.11.2026

- **Lichtlauf optional:** Der Lichtlauf um „Alphabetisch | Manuell“ in „Platte hinzufügen“ ist jetzt ab Werk **aus** und lässt sich unter **Einstellungen → Experimentell** einschalten (`ShelfAddOrder.lightRunKey`). Aus bekommt der Umschalter keine Ebene dafür (`lightRunDue: nil`). „Einstellungen zurücksetzen“ schaltet ihn wieder aus (es löscht alle eigenen Schlüssel).
- **Neuer Reiter „Experimentell“** ganz hinten (`ExperimentalSettingsView`): Karte „Platte hinzufügen“ mit dem Lichtlauf, darunter die Karte **App-Symbol**, die aus „Darstellung“ hierher umgezogen ist (unverändert, nur ohne das Badge „Experimentell“ – das sagt jetzt der Reiter). Englisch „Experimental“, neue Texte übersetzt.
- **Fensterbreite:** Mit elf Reitern (falls Apple TV wieder eingeblendet wird) 960 statt 860 pt, sonst passt der Umschalter nicht mehr in die Leiste.
- **Randfälle:** Wird der Lichtlauf bei offenem „Platte hinzufügen“ eingeschaltet, läuft er dort einmal, sofern er in diesem Fenster noch nicht lief; ausgeschaltet mitten im Lauf verschwindet er sofort. Nach einem Lauf kommt er im selben Fenster nicht wieder, auch nicht durch Aus- und Einschalten. Mit „Bewegung reduzieren“ nie.
- **Geprüft:** 336 Tests bestanden (neu: Reiter steht zuletzt, Lichtlauf ab Werk aus). Demo: ohne Einstellung kein Licht, mit eingeschaltetem Schalter genau ein Lauf (Bildserien). Einstellungsfenster deutsch und englisch angesehen: alle zehn Reiter passen in die Leiste, „Experimentell“ zeigt beide Karten.

# „Platte hinzufügen“: Fächer auch manuell belegen · 21.11.2026

- **Anlass:** Über „+“ im Fach landete jede Platte an ihrer alphabetischen Stelle, egal in welcher Reihenfolge geklickt wurde – so war das Fenster gebaut. Eine eigene Reihenfolge ließ sich nur nachträglich Platte für Platte einstellen.
- **Neu:** Unter der Fachkarte der Umschalter **Alphabetisch | Manuell** (`ShelfAddOrder`, gemerkt). „Manuell“ hängt jede angeklickte Platte hinten ans Fach an, die Platten stehen also in Klickreihenfolge; Zeilen, Karte und Hilfetext sagen „ans Ende“. „Einsortieren“ über den runden Knopf bleibt alphabetisch. Englisch „Alphabetical | Manual“, Handbuch (deutsch und englisch) um einen Satz ergänzt.
- **Lichtlauf:** Bei jedem Öffnen läuft einmal ein dezentes, weiches Licht um den Umschalter (`LightRun`, Werte zentral in `AppStyle.lightRun…`): läuft aus der Ruhe an, gleitet am Ende aus, dünn und ohne Unschärfe, in der Akzentfarbe des Designs (Modern: gewählte Akzentfarbe, Klassisch und Vinyl ihre eigene). Startet erst, wenn das Fenster steht; danach gibt es keine Ebene mehr, andere Umschalter bekommen gar keine. Mit „Bewegung reduzieren“ kein Lauf.
- **Abstände:** Karte → Umschalter und Umschalter → erstes Cover gleich (`rowSpacing`).
- **Geprüft:** 335 Tests bestanden, neu `addingManuallyAppendsEachRecord` (drei Platten landen in Klickreihenfolge am Ende, auch eine, die woanders hingehört; zurück auf Alphabetisch wieder an die alphabetische Stelle). Demo in Modern, Klassisch und Vinyl als Bildserie angesehen: eine Runde, sanft an und aus, Farbe passt zum Design. CPU nach dem Lauf in Ruhe bei 0,00 s je 3 s (einzelne Ausreißer lange danach kommen nicht vom Lauf). Abstände pixelgenau gemessen (je 12 pt). Handbuch-PDFs probeweise erzeugt: weiter 10 Seiten; die mitgelieferten PDFs werden wie üblich mit der nächsten DMG neu gebaut.

# Social-Media-Beiträge zu 1.0.4 im Design Vinyl · 09.11.2026

- **Zwei neue Beiträge** (1080 × 1350, `Marketing/Bilder/`, nur lokal): `post-update-1-0-4` – „Neu in 1.0.4 · Vinyl. Das neue Design.“ mit einem Ausschnitt der echten Collection in Vinyl und dem aufgeklappten runden Knopf; `post-update-1-0-4-neu` – „Aufgeräumt bis ins Fach.“ mit sechs Neuerungen als Textliste (Vinyl und App-Symbole, Listen, Einsortieren, runder Knopf, Einstellungen, Leistung), aufgebaut wie der Beitrag zu 1.0.2.
- **Vorlage** `Marketing/Produktbilder.html`: neue Fläche `.vinyl` (Graphit mit hellblauem Schleier, Systemschrift); ihre Farben stehen zentral in `:root` und folgen `ClassicColors.vinyl`.
- **Aufnahmen:** `Scripts/marketing-shots.sh` nimmt neu `vinyl` (Collection mit `--preview-actions`) und `vinyl-shelf` (Regal) auf. Dafür war die echte App kurz beendet (mit Zustimmung); sie läuft danach nicht wieder.
- **Geprüft:** beide Bilder gerendert und angesehen – Texte vollständig, nichts abgeschnitten, Ausschnitt beginnt an einer Spaltengrenze, der Knopf mit allen drei Aktionen im Bild. Inhalte gegen `dist/Hinweise-1.0.4.md` abgeglichen. Nur deutsch, keine englische Fassung.

# Plattenregal 1.0.4 veröffentlicht · 09.11.2026

- **GitHub:** `main` gepusht (75 Commits, vorher auf große Dateien und Zugangsdaten durchgesehen – nichts aus `dist/` oder `Marketing/`), Release [v1.0.4](https://github.com/ptrcwrnr/Plattenregal/releases/tag/v1.0.4) „Plattenregal 1.0.4“ auf `50f166c`, Text aus `dist/Hinweise-1.0.4.md`, Anhänge `Plattenregal-1.0.4.dmg` und `Plattenregal.dmg` (je 14 869 755 Bytes, dieselbe Datei).
- **Webseite** veröffentlicht (Artifact, Version 18, gleiche Adresse, weiter für alle mit dem Link): neue Seite und die sieben geänderten Fotos, Cover und übrige Bilder unverändert. Erst nach dem Release, damit der Download-Knopf mit „1.0.4“ nicht noch 1.0.3 lädt.
- **Geprüft:** 1.0.4 ist „Latest“, der Tag zeigt auf den gepushten Stand; der feste Link `…/releases/latest/download/Plattenregal.dmg` liefert die DMG mit der geprüften SHA-256 (`2c5089a4…`). Update-Fenster mit dem echten Release (`--preview-update=live-release`, Demo): „Plattenregal 1.0.4 ist da“, 9. November 2026, 14,9 MB, alle acht Punkte, deutsch und englisch (das Datum folgt der Region, deshalb auch im Englischen „9. November 2026“). Die öffentliche Seite lädt ohne Anmeldung und zeigt „Version 1.0.4 · 15 MB“; alle 64 Dateien veröffentlicht, die neuen Fotos mit ihren neuen Größen.
- **Hinweis:** Wer schon einen Vorab-Build von 1.0.4 (102031) installiert hat, bekommt kein Update angeboten (gleiche Version); die DMG von heute einfach über die alte ziehen.

# Release 1.0.4 vorbereitet: Changelog durchgesehen, Webseite auf 1.0.4 · 09.11.2026

- **Changelog durchgesehen** („Was ist neu“ in der App, deutsch und englisch, alle Versionen; 1.0.4 gegen alle 74 Commits seit `v1.0.3`): Es fehlte eine Korrektur, die Nutzer von 1.0.3 betrifft – das Fenster ließ sich in Klassisch nicht verschieben (farbiger Toolbar-Hintergrund und Ziehgeste des Aktualisierens, beides schon in `v1.0.3`; behoben in `eaa5156`). Die Zeile „Korrekturen“ nennt das jetzt zuerst („Fenster in Klassisch wieder verschiebbar“ / „window movable again in Classic“), es bleibt bei acht Zeilen. Datum von 1.0.4 auf den Tag der Veröffentlichung (09.11., vorher 06.11.). Ebenso in `dist/Hinweise-1.0.4.md`. Die übrigen Zeilen decken die Änderungen ab; kleinere (App-Menü ohne Zahnrad, ruhigere Zähler, Cover-Schatten) bleiben bewusst ungenannt.
- **Webseite** (`Webseite/index.html`): Version 1.0.4 und 15 MB (14,87 MB) statt 1.0.3 und 11 MB, an beiden Download-Knöpfen und im Fuß, deutsch und englisch; „Drei Designs“ statt „Zwei“; das „+“ steht jetzt im runden Knopf (Regal-Punkt und Schritt 5 von „Loslegen“); die Suchliste mit rotem Punkt in den Listen statt dem Etikett „Gesucht“ (wie im Handbuch); Bildbeschreibung der Einstellungen mit Vinyl.
- **Neue Fotos aus der echten Sammlung** (`Scripts/marketing-shots.sh shelf sortcheck modern-settings`, deutsch und englisch; die echte App war dafür beendet): Regal mit dem runden Knopf statt der zwei alten Knöpfe, das neu angeordnete „Sortierung prüfen“, Einstellungen mit drei Designs und ohne Reiter Apple TV. Zuschnitte in `Scripts/web-images.swift` angepasst (Sortierung prüfen 654 statt 1144 px hoch – das Fenster ist niedriger; Einstellungen bis zwischen die Karten, 875 statt 1046 px, vorher schnitt die Kante eine Zeile halb ab), dazu Maße und Eckenradien im HTML (`--ry` 6,11 % bzw. 4,58 %). Im echten Regal ist nur noch ein Fach unsortiert, das Bild zeigt deshalb zwei Umstellungen.
- **Abgleich mit der veröffentlichten Seite:** Sie unterschied sich vom Repository nur in „Demo starten …“ mit Punkten (die App schreibt es ohne); der Repository-Stand gilt.
- **DMG** neu gebaut (Release nach `clean`), 14 869 755 Bytes, SHA-256 `2c5089a4…4c7e821776`, in den Hinweisen eingetragen.
- **Geprüft:** 334 Tests bestanden; DMG gültig, 1.0.4 (102031), ab macOS 27.0, nur arm64, Signatur `--deep --strict` ohne Befund, Widget und Dock-Plugin dabei, Handbücher identisch, neue englische Zeile im Bundle, keine Vorschau-Schalter. Webseite in einer lokalen Vorschau: alle Bilder laden in der angegebenen Größe, deutsch und englisch (Umschalter tauscht Texte und Bilder), die geänderten Abschnitte im Bild, keine waagerechte Rolle.

# DMG 1.0.4 mit den Zeitkurven des runden Knopfs neu gebaut · 09.11.2026

- **Tests** zum Eintrag darunter nachgeholt, nachdem der Bildschirm entsperrt war: 334 bestanden. Das Glas von Modern bleibt interaktiv (entschieden).
- **DMG** `dist/Plattenregal-1.0.4.dmg` neu (`Scripts/make-dmg.sh`, Release nach `clean`), 14 869 650 Bytes, SHA-256 `0de7d3cb…0450946f`, in `dist/Hinweise-1.0.4.md` eingetragen; die DMG von 11:16 (`f234bd00…`) ist überholt. Der erste Versuch brach ab, weil genau diese alte DMG noch eingehängt war (das Skript verlangt dann das Auswerfen); ausgeworfen, von dort lief nichts.
- **Geprüft:** `hdiutil verify` gültig; in der eingehängten DMG App 1.0.4 (102031), nur arm64, `codesign --verify --deep --strict` ohne Befund, Widget und Dock-Plugin dabei, Handbücher identisch mit dem Repository, `floatingOpenAnimation`/`floatingCloseAnimation` im Programm, keine Vorschau-Schalter im Release. Nicht notarisiert, nicht veröffentlicht, nicht in `/Programme` installiert.

# Runder Knopf: Mehrarbeit beim Auf- und Zuklappen gemessen, Federn durch Zeitkurven ersetzt · 09.11.2026

- **Gemessen** (Demo, je frischer Start, Rechenzeit der App, Zeiger abseits der Cover; Debug und Release gleich – die Zeit liegt in SwiftUI und Core Animation, nicht im eigenen Code): Nicht das erste Mal ist teuer, sondern **jedes** Auf- und Zuklappen, Modern 0,65 s, Klassisch 0,55 s. Die Aktionen selbst sind günstig: Listenansicht 0,21–0,23 s, Einstellungen 0,30 s (ebenso über das Menü). Der alte Fächer (Stand `7c2876d`) kostete genauso viel (0,61–0,65 s) – der Umbau hatte nichts hinzugefügt. Ruht der Zeiger nur über dem Knopf: nichts. Unser Code lief pro Bild nicht (Time Profiler: kein Aufruf aus Plattenregal, nur Zeichnen und Layout des Fensters).
- **Ursache 1 – Federn:** Die Feder `openAnimation` (10,7 % Überschwingen) kommt erst nach rund einer Sekunde zur Ruhe, die ruhige Schließ-Feder nach gut 0,4 s; so lange zeichnet SwiftUI das Fenster Bild für Bild neu, zuletzt für Bewegungen unter einem Pixel (Profil: je Vorgang 0,9–1,0 s mit ~40 % Hauptthread). **Jetzt** `AppStyle.floatingOpenAnimation`: eine Kurve mit fast demselben Überschwingen (9,8 %, Höhepunkt wie die Feder nach ~0,28 s), die nach 0,5 s endet; `floatingCloseAnimation` (`easeOut`, 0,3 s). Für Spalte und Punkte; die Suche in der Toolbar behält ihre Feder. Mit „Bewegung reduzieren“ nur das Einblenden.
- **Ergebnis:** Auf und Zu Klassisch **0,55 → 0,31 s**, Modern **0,65 → 0,56 s**; Listenansicht über den Knopf 0,82 → 0,71 s, Einstellungen 0,75 → 0,68 s. Im Video (Klassisch, 10 Bilder je Sekunde) springen die Aktionen sichtbar wie vorher über ihren Platz und setzen sich.
- **Ursache 2 – das Glas von Modern, nicht geändert:** Schon ein Klick auf den Knopf, der nichts tut, kostet in Modern 0,24 s (in Klassisch 0,06–0,09 s, auf eine leere Stelle 0,015 s): das eingebaute Nachschwingen des interaktiven Liquid Glass (`.regular.interactive()`). Ohne es und mit den Zeitkurven wären es 0,35 statt 0,56 s; es gehört aber zum Aussehen von Modern und bleibt, bis anders entschieden.
- **Ohne Befund versucht und verworfen:** Knopf in eigener Hosting-Ansicht statt im Wurzelgraphen mit der Toolbar (gleich teuer); nur die Aktionen der Seite statt aller fünf im Baum (gleich – die verborgenen kosten nichts); Punkte ohne Animation, Drücken ohne Nachgeben (je kaum Unterschied).
- **Messaufbau:** Ein Startargument wie `-collectionLayout grid` sperrt den Wert für die App (die Listenansicht ließ sich nicht umschalten); Raster stattdessen vor jedem Lauf in der Demo-Ablage gelöscht. Fenstergröße der Demo am Ende auf den Wert vom Morgen gesetzt.
- **Geprüft:** gebaut ohne Warnungen (auch das Test-Ziel). **Tests noch nicht gelaufen:** der Bildschirm war gesperrt („test runner hung before establishing connection“); sie laufen, sobald entsperrt ist, das Ergebnis folgt im nächsten Eintrag. Die DMG enthält das noch nicht.

# DMG 1.0.4 mit dem aufgeräumten Menü neu gebaut · 09.11.2026

- **DMG** `dist/Plattenregal-1.0.4.dmg` neu (`Scripts/make-dmg.sh`, Release nach `clean`), 14 MB (14 869 762 Bytes), SHA-256 `f234bd00…e63096379e`, in `dist/Hinweise-1.0.4.md` eingetragen (der Ordner `dist/` ist nicht im Repository); die DMG von heute Vormittag (`4140fef4…`) ist überholt. Version bleibt 1.0.4 (102031). Enthält den runden Knopf auf jeder Seite und das Menü ohne Zahnrad, mit der Demo unten.
- **Geprüft:** `hdiutil verify` gültig; in der eingehängten DMG App 1.0.4 (102031), nur arm64, `codesign --verify --deep --strict` ohne Befund, Widget und Dock-Plugin dabei, beide Handbücher identisch mit dem Repository, `AppMenuSymbols` und `FloatingActionsEscape` im Programm, keine Vorschau-Schalter im Release. 334 Tests bestanden. Nicht notarisiert, nicht veröffentlicht, nicht in `/Programme` installiert.

# Menü Plattenregal: kein Zahnrad vor „Einstellungen …“, Demo weiter unten · 09.11.2026

- **Zahnrad:** macOS setzte vor „Einstellungen …“ ein Zahnrad, als einziges Symbol im Menü. Ein eigener Eintrag an seiner Stelle (`CommandGroup(replacing: .appSettings)`) half nicht: SwiftUI legt den Eintrag des Einstellungsfensters trotzdem selbst an, es stand dann doppelt da (im Bild gesehen, verworfen). **Jetzt** nimmt `AppMenuSymbols` (in `PlattenregalApp.swift`) dem Systemeintrag nur sein Bild ab – sobald SwiftUI ihn anlegt (`NSMenu.didAddItemNotification`, erst nach dem Start) und wenn ein Menü aufgeht. Erkannt wird er an ⌘,; seine Aktion ist SwiftUIs eigene, nicht `showSettingsWindow:` (im Protokoll nachgesehen, daran war der erste Versuch gescheitert). Titel, Punkte, ⌘, und das Öffnen bleiben unverändert. Schlägt das Abnehmen in einer späteren macOS-Version fehl, steht nur wieder das Zahnrad da.
- **Punkte bleiben:** „Einstellungen …“ heißt der Eintrag in jeder Mac-App so (Apples Konvention, die Punkte bedeuten „öffnet ein Fenster“); auf Wunsch unverändert gelassen.
- **Demo:** „Demo starten“ (in der Demo „Demo beenden“, „Demo neu starten“) stand zwischen „Nach Updates suchen“ und „Einstellungen …“, jetzt ganz unten direkt über „Plattenregal beenden“, mit Trennlinie (`DemoCommands` in der Gruppe `.appTermination`).
- **Geprüft:** gebaut ohne Warnungen, 334 Tests bestanden. In der Demo das Menü per Bildschirmfoto: beim ersten Öffnen nach dem Start und erneut ohne Zahnrad, ein einziger Eintrag „Einstellungen …“ mit ⌘,; Demo-Einträge unten über „Plattenregal beenden“. Nicht im Bild: „Demo starten“ außerhalb der Demo (derselbe Platz, andere Zweige des Codes nicht berührt), englische Fassung.

# DMG 1.0.4 mit dem runden Knopf auf jeder Seite neu gebaut · 09.11.2026

- **DMG** `dist/Plattenregal-1.0.4.dmg` neu (`Scripts/make-dmg.sh`, Release nach `clean`), 14 MB (14 864 768 Bytes), SHA-256 `4140fef4…554a5da8a`, in `dist/Hinweise-1.0.4.md` eingetragen; die DMG vom 08.11. ist überholt. Version bleibt 1.0.4 (102031). Enthält den runden Knopf auf jeder Seite mit nach oben aufklappenden Aktionen (Eintrag darunter) und die neu gerenderten Handbücher (`Plattenregal/Handbuch.pdf`, `Handbook.pdf`, neues Bild des Knopfs).
- **Geprüft:** `hdiutil verify` gültig; in der eingehängten DMG App 1.0.4 (102031), nur arm64, `codesign --verify --deep --strict` ohne Befund, Widget und Dock-Plugin dabei, beide Handbücher identisch mit dem Repository, `FloatingActionsEscape` im Programm (Symbol), neue englische Zeile „Window: …“ im Katalog der App, keine Vorschau-Schalter (`--preview-actions`, `--preview-design-cycle`) im Release. 334 Tests bestanden. Nicht notarisiert, nicht veröffentlicht, nicht in `/Programme` installiert.

# Runder Knopf auf jeder Seite, Aktionen klappen nach oben auf · 09.11.2026

- **Vorher** fächerte der runde Knopf nur in Collection und Wantlist seine drei Aktionen auf einem Viertelkreis auf, kleiner als er selbst (40 statt 52 pt, kleineres Symbol); das Regal hatte stattdessen zwei feste Knöpfe übereinander („+“ und Verlauf), die Statistik gar keinen.
- **Jetzt** hat jede Seite denselben Knopf mit drei Punkten. Ein Klick öffnet die Aktionen der Seite in einer Spalte gerade nach oben, jede so groß wie der Knopf und mit demselben Symbolstil (`floatingButtonSize`, `floatingSymbol`), von unten nach oben: **Collection/Wantlist** Synchronisieren, Raster/Liste, Einstellungen; **Regal** Einsortieren („+“), Verlauf, Einstellungen; **Statistik** Aktualisieren, Einstellungen (`FloatingAction.actions(on:)`). Sie springen nacheinander heraus wie bisher; die drei Punkte gehen im selben Takt mit nach oben in eine senkrechte Reihe (`ActionDots`, selbst gezeichnet in der Größe des bisherigen Symbols – ausgemessen 3,5 pt, 6 pt Abstand –, weil sich die Punkte des Symbols nur als Ganzes drehen ließen).
- **Regal:** Die Aktion eines offenen Fensters (Verlauf, Einsortieren) trägt den Auswahlrand, bei geschlossener Spalte der Knopf selbst. Ein zweiter Klick auf die Aktion schließt ihr Fenster wie bisher.
- **Randfälle behoben bzw. abgesichert:** Esc bei offener Spalte und offenem Fenster des Regals schloss zuvor zuerst das Fenster – jetzt die Spalte, das nächste Esc das Fenster (`FloatingActionsEscape`, `PanelEscapeMonitor` lässt die Taste dann durch; Esc wird von der Spalte selbst abgefangen, auch wenn ein Textfeld den Fokus hat). Ein Seitenwechsel bei offener Spalte schließt sie; die Aktionen der alten Seite gleiten dabei zurück, statt mitten in der Bewegung die der neuen Seite zu zeigen (`columnPage`). Alle Aktionen stehen immer da und sind nur verborgen, damit sie auch beim Wechsel der Seite herausspringen statt an ihrem Platz aufzutauchen. Gesperrte Aktionen (Synchronisieren in der Demo und während eines Abgleichs) wurden mit `.plain` als Ganzes durchsichtig, das Cover schien durch die Fläche – jetzt nur das Symbol abgeblendet (`FloatingButtonStyle`, gedrückt gibt der Knopf leicht nach, `floatingPressedScale`). „Bewegung reduzieren“: die Aktionen warten an ihrem Platz und blenden nur ein und aus.
- **Platz unten:** Die Statistik bekommt jetzt wie Collection und Wantlist Platz für den Knopf am Seitenende; im Regal reicht der Platz für einen Knopf (`shelfFloatingClearance` entfällt). Die Zeilen-Hervorhebung der Tabellen prüft am unteren Rand so weit, wie die offene Spalte reicht (`FloatingAction.columnReach`).
- **Leistung:** Knopf und Spalte sind eine eigene Ansicht; Auf- und Zuklappen zeichnet nur sie neu, nicht die Seite. Die Beobachtung von Klicks und Esc läuft nur bei offener Spalte, wie zuvor beim Fächer.
- **Zentral:** `floatingItemSize`, `floatingItemSymbol`, `shelfFloatingClearance` entfernt; neu `floatingHiddenScale`, `floatingStagger`, `floatingPressedScale`, `floatingDotSize`, `floatingDotSpacing`.
- **Doku und Release:** README, Handbuch (de/en, Text und Bild `fan.jpg`, Ausschnitt breiter statt höher, damit Seite 5 nicht überläuft – beide PDF-Fassungen probeweise gerendert), „Was ist neu“ in 1.0.4 und `dist/Hinweise-1.0.4.md` (de/en): neue Zeile „Fenster“; damit es bei acht Zeilen bleibt, steht „Tags als farbige Punkte“ jetzt in der Zeile „Listen“.
- **Geprüft:** gebaut ohne Warnungen, 334 Tests bestanden (neu: Aktionen und Reihenfolge je Seite, Einstellungen immer oben, Reichweite der Spalte). In der Demo per Bildschirmfoto: alle vier Seiten offen in Modern und Klassisch, Collection in Vinyl; Modern mit echtem Glas zu, offen, mitten in der Animation (Punkte auf dem Weg nach oben) und nach Klick daneben; Regal: Verlauf über die Spalte geöffnet, Goldrand am Knopf und an der Aktion, erstes Esc schließt die Spalte, zweites das Fenster; Seitenwechsel bei offener Spalte schließt sie; Statistik endet mit den Fußnoten über dem Knopf, „Aktualisieren“ rechnet neu (Stand 2 → 3 im Protokoll, vorübergehende Zeile wieder entfernt); Raster → Liste über die Spalte; Einstellungen öffnen. Nicht geprüft: VoiceOver, „Bewegung reduzieren“ im Bild, Synchronisieren mit echtem Discogs-Konto (in der Demo gesperrt).

# DMG 1.0.4 mit flüssigerem Designwechsel neu gebaut · 08.11.2026

- **DMG** `dist/Plattenregal-1.0.4.dmg` neu (`Scripts/make-dmg.sh`, Release nach `clean`), 14 MB (14 810 232 Bytes), SHA-256 `c2bbe204…5b9b791787`, in `dist/Hinweise-1.0.4.md` eingetragen; die DMG von 21:20 ist überholt. Version bleibt 1.0.4 (102031). Enthält den Designwechsel mit Überblendung je Fenster (Eintrag darunter).
- **Texte:** In „Was ist neu“ (App, englischer Sprachkatalog) und in den Hinweisen (de/en) nennt die Zeile „Leistung“ jetzt auch den Designwechsel: „flüssigere Statistik und Designwechsel, ruhiges Anlegen des Fensters an den Bildschirmrand“ / „smoother statistics and design switching, calm window snapping“.
- **Geprüft:** `hdiutil verify` gültig; in der eingehängten DMG App 1.0.4 (102031), nur arm64, `codesign --verify --deep --strict` ohne Befund, Widget und Dock-Plugin dabei, beide Handbücher in der App, `switchDesign` im Programm (Symbol), englischer Text im Katalog der App, der Debug-Schalter `--preview-design-cycle` erwartungsgemäß nicht im Release; Finder-Fenster 500 × 290 mit App, Pfeil und Programme-Ordner auf dem Papierhintergrund. 331 Tests bestanden. Nicht notarisiert, nicht veröffentlicht.

# Designwechsel flüssiger: eine Überblendung je Fenster statt Tausender Einzelanimationen · 08.11.2026

- **Ursache 1 – alles einzeln animiert:** Der Wechsel (Einstellungen → Darstellung → Design) lief in `withAnimation(fadeAnimation)`. Damit überblendete SwiftUI jede Farbe, jeden Schatten und jeden Abstand aller Ansichten in allen Fenstern – auch auf den drei versteckten Seiten des Hauptfensters – Bild für Bild auf dem Hauptthread. Im Profil war das mehr als die Hälfte der Hauptthread-Zeit (`AnimationBox.animate`, Farbinterpolation in `ShapeStyleResolver`), der Hauptthread war während einer Wechselrunde praktisch voll ausgelastet. **Jetzt** `AppPreferences.switchDesign(to:)`: Jedes offene Fenster bekommt eine Core-Animation-Überblendung auf seiner Rahmenansicht (Toolbar eingeschlossen, `AppStyle.designFadeDuration` 0,25 s), SwiftUI zeichnet das neue Design im selben Durchlauf einmal ohne Animation (`disablesAnimations`). Die Überblendung läuft im WindowServer und hakt nicht, auch wenn der Hauptthread rechnet.
- **Ursache 2 – Neuaufbau durch Weichen je Design:** `scrollsUnderToolbar` legte die Bildlaufansicht nur in Modern in einen `GeometryReader`; beim Wechsel Modern ↔ Klassisch/Vinyl baute SwiftUI Collection, Wantlist, Statistik und die Einstellungsseiten komplett neu auf, blendete alten und neuen Baum übereinander, und die **Collection sprang an den Anfang** (live nachgewiesen). `RecordFrameModifier` (Hülle/Passepartout) wechselte per `switch` den Aufbau und baute damit jedes Cover samt geladenem Bild neu; `toolbarBar()` ließ SwiftUI die Toolbar-Einträge (Rubriken, Suche, Einstellungs-Reiter) neu anlegen (`ToolbarBridge.makeStorage` im Profil), `floatingCircleSurface` den runden Knopf. **Jetzt** haben alle vier in jedem Design denselben Aufbau und ändern nur Werte; Klassisch/Vinyl bekommen in `scrollsUnderToolbar` eine deckende Maske, die SwiftUI zu einem Zuschnitt macht (am Ebenenbaum gezählt: in Klassisch genau die vier Masken dieser Seiten weniger als in Modern, also keine zusätzliche Maskenebene beim Scrollen). Sie reicht über die sicheren Bereiche – ohne das schnitt sie das Raster unter dem runden Knopf ab (beim Vergleich gefunden, behoben).
- **Ursache 3 – Cover-Hintergrund ein zweites Mal eingeblendet:** Nach einem Wechsel zu Modern entstanden die weichgezeichneten Hintergrund-Cover (`AmbientBackdrop`) neu, luden asynchron und blendeten nach der Überblendung noch 0,5 s ein. **Jetzt** ist ein schon dekodiertes Cover im ersten Bild da (wie in `CoverView`); beim Adresswechsel gilt das Speicherbild der neuen Adresse.
- **Geprüft ohne Befund:** keine `.id` am Design; Statistik-Daten werden nicht neu berechnet; Cover werden nicht neu geladen oder gezeichnet (kein `CoverCache`/`load()` mehr im Profil); `applyAppearance()` läuft nur beim Wechsel in oder aus Vinyl. Was bleibt, ist das einmalige Neuzeichnen aller Ansichten mit neuen Farben und Schnitten (Textsatz, Layout). Etwa die Hälfte davon entfällt auf die versteckten Seiten (Experiment: nur die sichtbare Seite aufgebaut → 0,78 statt 1,61 s je Runde). Sie erst im Leerlauf nachzuziehen, verlangte einen eigenen Designwert je Seite statt `AppStyle.isAtelier` – nicht Teil dieser Änderung. Die systemeigene Einblend-Animation der interaktiven Liquid-Glass-Flächen nach einem Wechsel zu Modern (`FlexCoreInteractionModifier`, ~0,7 s) bleibt, wie sie ist.
- **Messung** (Debug-Build, neuer Schalter `--preview-design-cycle`: 6 Wechsel je Runde in alle Richtungen, Einstellungen offen, Collection als Raster; jeweils zweite Runde; Vergleichsstand = letzter Commit mit demselben Schalter): Demo (56 Platten) App-CPU **9,66 → 1,61 s**, WindowServer 4,70 → 4,50 s bei 4,60 s in Ruhe (also kein Mehraufwand mehr). Große Sammlung (Demo vorübergehend ×20 = 1.100 Platten) App-CPU **9,99 → 2,13 s** (vor dem Hintergrund-Fix gemessen). „Animation Hitches“ über drei Runden, Demo: **146 → 101** Hitches, Summe **7,2 → 2,7 s**, längster **733 → 258 ms**, ≥ 100 ms 16 → 8; große Sammlung: 139 → 104, 7,1 → 2,9 s, längster 783 → 267 ms. Die verbliebenen Hänger (~210–260 ms im Debug-Build, unabhängig von der Sammlungsgröße) sind das eine Neuzeichnen vor der Überblendung; danach läuft sie gleichmäßig (Bandfarbe im Video im 17-ms-Raster ohne Sprung).
- **Aussehen unverändert:** alter und neuer Stand je Design (Klassisch, Modern, Vinyl) und Ansicht (Collection, Wantlist, Regal, Statistik, Einstellungen Darstellung und Allgemein) pixelweise verglichen – gleich bis auf die Uhrzeit in der Statistik.
- **Live angesehen** in allen drei Designs mit großer Sammlung (Videos, Einzelbilder): Collection gescrollt (Position bleibt über alle sechs Wechsel), Statistik, Regal, Wantlist; Haupt- und Einstellungsfenster blenden samt Toolbar über.
- **Geprüft:** gebaut, 331 Tests bestanden (neu: `switchDesignStoresTheChoice`).

# Randfälle beim App-Symbol geprüft, zwei Fehler behoben · 08.11.2026

- **Galerie unsichtbar aufgeklappt:** Die Karte „App-Symbol“ ist die letzte auf der Seite; eingeschaltet klappte die Galerie unterhalb des Fensterrands auf, zu sehen war nur ein schmaler Streifen. Jetzt scrollt die Seite die Karte ganz ins Bild. Neuer Baustein: `SettingsPage` reicht seinen Scroll-Zugriff weiter (`settingsScroll`), `.revealsWhenExpanded(_:)` scrollt beim Aufklappen. Zuerst wirkungslos, weil die Seite im selben Durchlauf noch nicht gewachsen war (jetzt einen Durchlauf später); bei schnellem Aus und An (250 ms) schluckte das noch laufende Zurückscrollen den Sprung – jetzt wird nach dem Abklingen der Animation noch einmal nachgefasst, nur wenn der Schalter noch an ist. Neu zentral: `AppStyle.standardDuration` (0,25 s), aus dem auch `standardAnimation` gebildet wird.
- **„Über Plattenregal“ blieb beim alten Symbol:** Fenster und Willkommensseite lasen `NSApp.applicationIconImage`, das SwiftUI nicht beobachtet; bei offenem Fenster änderte ein Wechsel nichts. Jetzt gemeinsam `CurrentAppIcon` (in `AboutView.swift`), das `AppPreferences.dockIcon` folgt.
- **Geprüft ohne Befund:** Wahl bleibt beim Aus- und Einschalten erhalten; „Einstellungen zurücksetzen“ schaltet aus und meldet dem Dock-Plugin den Standard; Start über einen Widget-Link (`plattenregal://platte/…`) bei geschlossener App öffnet das Fenster und meldet eine nicht mehr vorhandene Platte; Demo-Ende startet neu (kein Symbolrest). Bekannte Grenze, nicht behebbar: Wird der Schalter geändert, während das Dock-Plugin nicht geladen ist (App nicht im Dock), zeigt das Plugin bis zum nächsten Start der App das zuvor gemeldete Symbol, falls man Plattenregal bei geschlossener App ins Dock zieht.
- **Testumgebung:** Nach rund 30 hart beendeten Demo-Starts öffneten alle Demo-Starts aus der Shell kein Hauptfenster mehr (auch Release und installierte Fassung); die echte App öffnet normal. Versuchsweise Änderungen an der Fensterwiederherstellung halfen nicht und sind wieder entfernt. Darum nicht im Bild: die englische Fassung der Karte.
- **Geprüft:** gebaut, 330 Tests bestanden. In der Demo per Mausklick und Bildschirmfoto (vor dem Problem der Testumgebung): Einschalten zeigt die ganze Karte; Aus und An mit 600, 400, 250 und 180 ms Abstand landet jedes Mal richtig; „Über Plattenregal“ wechselt bei offenem Fenster von Standard auf Zeitung und zurück.

# App-Symbole als Galerie ohne Themennamen · 08.11.2026

- **Vorher** standen links „Schlicht“, „Retro“, „Collage“ als Zeilentitel; sie nahmen gut ein Drittel der Kartenbreite, die Symbole drängten sich rechts (64 pt), Linien trennten die Reihen, und ein Tooltip wiederholte den Namen, der schon darunter stand (und verdeckte ihn).
- **Jetzt** eine Galerie: drei Reihen untereinander, ohne Namen und ohne Linien, nur durch Abstand getrennt – die Themen erkennt man am Aussehen. Die sechs Symbole einer Reihe verteilen sich über die ganze Kartenbreite und sind größer (80 pt, neu `AppStyle.appIconChoiceSize`); die Kachel ist 96 statt 84 pt breit, die Auswahltönung sitzt damit enger um das Symbol. Kein Tooltip mehr. VoiceOver liest je Reihe den Themennamen. `appIconSmallSize` (64) gilt nur noch für die Willkommensseite.
- **Zwischendurch** probiert und verworfen: kleine Überschriften in Versalien über jeder Reihe.
- **Geprüft:** gebaut, 330 Tests bestanden. In der Demo per Bildschirmfoto in Modern (Weiß gewählt), Klassisch (Editorial) und Vinyl (Flower Power): alle Namen vollständig, Abstände gleichmäßig, Auswahl in den Farben des Designs. Nicht geprüft: VoiceOver, englische Fassung. Die DMG von heute Abend enthält das noch nicht.

# DMG 1.0.4 mit Umschalter fürs App-Symbol neu gebaut · 08.11.2026

- **DMG** `dist/Plattenregal-1.0.4.dmg` neu (`Scripts/make-dmg.sh`, Release nach `clean`), 14 MB (14 798 508 Bytes), SHA-256 `e9a4885e…40451f26d`, in `dist/Hinweise-1.0.4.md` eingetragen; die DMG von 19:52 ist überholt. Version bleibt 1.0.4 (102031). Enthält den Umschalter „Eigenes App-Symbol“ (ab Werk aus, Badge „Experimentell“, Karte ganz unten in Darstellung).
- **Texte:** „Was ist neu“ in der App und die Hinweise (de/en) nennen die App-Symbole jetzt „experimentell“; unter „Aktualisieren“ steht, wo man sie einschaltet (Einstellungen → Darstellung → App-Symbol).
- **Geprüft:** 330 Tests bestanden; `hdiutil verify` gültig; App, Widget und Dock-Plugin nur arm64, ab macOS 27.0, Signatur gültig (`--deep --strict`); `NSDockTilePlugIn` gesetzt, Plugin mit `NSPrincipalClass`, ohne Berechtigungen; Berechtigungen der App gleich wie in 1.0.3 und der installierten Fassung (auch `get-task-allow`, Entwickler-Signatur); kein `NSLocalNetworkUsageDescription`; keine Vorschau- oder Versuchsschalter im Release; Handbücher identisch mit dem Repository; neue englische Texte im Bundle. Aus der DMG über `open` als Demo gestartet – Fenster und Beispielsammlung erscheinen –, beendet; Fenstergröße der echten App unverändert. Gefunden: Den Programmcode direkt aus dem eingehängten Image zu starten (Image in einem Temp-Ordner) bleibt ohne Fenster hängen (Sandbox-Freigabe abgelehnt); über `open` wie beim Doppelklick klappt es. Eine noch eingehängte alte DMG hatte das Skript zuerst blockiert, sie ist ausgeworfen. Nicht veröffentlicht, nicht in `/Programme` installiert.

# Badge „Experimentell“ am Umschalter „Eigenes App-Symbol“ · 08.11.2026

- **Neu:** Hinter „Eigenes App-Symbol“ steht ein kleines Badge **Experimentell** (englisch „Experimental“). Neuer gemeinsamer Baustein `StatusBadge` (`SettingsComponents.swift`): Schriftstil `captionMark`, Warnfarbe des Designs (`AppStyle.warningColor`) auf einer hellen Tönung davon (`AppStyle.badgeTintOpacity`, neu, 0,15), Kapsel, Abstände aus der Skala. `SettingsRow` nimmt dafür einen optionalen `badge` hinter dem Titel; die übrigen Zeilen sind unverändert.
- **Geprüft:** gebaut, 330 Tests bestanden. In der Demo per Bildschirmfoto: Modern (aus), Klassisch (an, alle Symbole) und Vinyl (aus) – Badge in Orange bzw. den Warntönen von Klassisch und Vinyl, gut lesbar, auf einer Linie mit dem Titel. Nicht im Bild: die englische Fassung.

# App-Symbol per Umschalter, ab Werk aus, ganz unten in Darstellung · 08.11.2026

- **Neu:** Die Karte „App-Symbol“ steht jetzt als letzte auf der Seite Darstellung (vorher nach „Erscheinungsbild“) und beginnt mit dem Umschalter **Eigenes App-Symbol**. Ab Werk aus – auch wenn vorher schon ein Symbol gewählt war –, dann zeigen Dock und ⌘-Tab das Standard-Symbol, und die Karte ist eine Zeile mit Hinweis („Aus: das Standard-Symbol. Ein gewähltes Symbol bleibt gemerkt …“). Eingeschaltet klappen die 18 Symbole und der Hinweis zum Dock darunter auf (gleicher Übergang wie bei Such- und Verkaufsliste).
- **Technik:** `AppPreferences.customAppIcon` (Schlüssel `customAppIcon`, auch in „Einstellungen zurücksetzen“) und `AppPreferences.dockIcon` (eingeschaltet die Wahl, sonst der Standard); Start, Rückkehr aus dem Hintergrund und die Antwort an das Dock-Plugin nehmen `dockIcon`. Ausgeschaltet bekommt das Plugin „leer“ und hält kein Bild mehr. Protokollzeile beim Umschalten. Zwei neue Übersetzungen.
- **Leistung geprüft:** Der Hilfsprozess des Docks mit dem Plugin brauchte 10,6 MB und 0,24 s Rechenzeit in 75 Minuten; in der App sind es zwei ruhende Beobachter und eine Nachricht beim Start und beim Wechsel. Schließen und Weiterlaufen im Hintergrund werden dadurch nicht spürbar langsamer. Dass das Dock das Plugin lädt, entscheidet macOS über die `Info.plist`; das kann der Umschalter nicht abstellen. Gefunden: ein beim Testen des Plugins gestartetes `log stream` lief noch mit und hatte in 1,5 Stunden fast 5 Minuten Rechenzeit verbraucht – kein Teil der App.
- **Geprüft:** gebaut, 330 Tests bestanden (neu: Umschalter ab Werk aus, auch mit gespeichertem Symbol; an zeigt die Wahl, aus den Standard und behält die Wahl; gespeichert; Zurücksetzen schaltet aus). In der Demo (Modern) per Bildschirmfoto ganz unten auf der Seite: aus nur Umschalter und Hinweis, an alle 18 Symbole mit „Memphis“ gewählt und dem Demo-Hinweis. Nicht geprüft: Klassisch und Vinyl, englische Texte im Bild, das Dock bei geschlossener App nach dem Ausschalten.

# DMG 1.0.4 mit wählbaren App-Symbolen und Dock-Plugin neu gebaut · 08.11.2026

- **DMG** `dist/Plattenregal-1.0.4.dmg` neu (`Scripts/make-dmg.sh`, Release nach `clean`), 15 MB (14 788 815 Bytes), SHA-256 `a0056e19…ff1ea003042`, in `dist/Hinweise-1.0.4.md` eingetragen; alle früheren DMGs vom 08.11. sind überholt (die erste von heute Abend hatte noch zu große Symbole). Version bleibt 1.0.4 (102031). Enthält die 18 App-Symbole, das Dock-Plugin und den Hinweis dazu; „Was ist neu“ nennt die App-Symbole in der Design-Zeile. In den Hinweisen (de/en) unter „Aktualisieren“: einmal aus dem Dock nehmen und wieder hineinlegen, damit ein eigenes Symbol auch bei geschlossener App bleibt.
- **Geprüft:** 329 Tests bestanden (vorher); `hdiutil verify` gültig; App, Widget und Dock-Plugin nur arm64, ab macOS 27.0, Signatur gültig (`--deep --strict`); `NSDockTilePlugIn` gesetzt, Plugin mit `NSPrincipalClass`; Berechtigungen von App und Widget unverändert, das Plugin hat keine (es läuft im Dock); kein `NSLocalNetworkUsageDescription`; keine Vorschau- oder Versuchsschalter im Release; Handbücher identisch mit dem Repository; neue englische Texte im Bundle; 18 Symbolbilder im Asset-Katalog. Nicht veröffentlicht.

# Dock-Plugin robuster, Hinweis in den Einstellungen · 08.11.2026

- **Hinweis:** In der Karte „App-Symbol“ steht unten, was es braucht, damit das Symbol auch bei geschlossener App im Dock bleibt (Deutsch und Englisch). Hat das Dock das Plugin geladen, eine kurze Bestätigung; sonst die Anleitung: Plattenregal im Dock behalten, und lag es dort schon vor diesem Update, einmal heraus- und wieder hineinziehen. In der Demo ein eigener Satz.
- **Bestätigung:** Das Plugin bestätigt jede Wahl (`DockTileMessage.received`); `DockTileLink` (neu, in `AppearanceChoices.swift`) merkt sich das für den Hinweis, beantwortet die Rückfrage des Plugins und schickt die Wahl – vorher Teil von `AppIconChoice`. Es hört zu, bevor die App beim Start zum ersten Mal spricht.
- **Gemeinsame Namen:** Die drei Nachrichtennamen und die Prüfung stehen einmal in `PlattenregalDockTile/DockTileMessage.swift`, Teil von App und Plugin (vorher doppelt).
- **Prüfung im Plugin:** Jedes Programm kann die Nachricht schicken; das Plugin nimmt nur „leer“ (Standard) oder einen Bildnamen der App (`AppIcon-…`, nur Buchstaben, Ziffern, Bindestrich, höchstens 64 Zeichen) und ignoriert alles andere. Ein gespeicherter unbekannter Name zeigt das Standard-Symbol. Die Bildansicht passt sich der Kachelgröße an.
- **Geprüft:** gebaut, 329 Tests bestanden (neu: Namensprüfung – alle Symbole und leer angenommen, Pfade, Umlaute, Leerzeichen, zu lange Namen abgelehnt). Mit der installierten Release-Fassung bei geschlossener App: ungültige Namen (`../../etc/x`, `Memphis`) ignoriert, das Dock zeigt weiter „Weiß“; unbekannter Bildname → Standard-Symbol; zurück auf „Weiß“; nach hartem Neustart des Plugin-Helfers steht „Weiß“ sofort wieder da (gespeichert). Gefunden: Der Helfer des Docks behält nach einem Update den alten Plugin-Code, bis er neu startet (sanftes Beenden ignoriert er); bei Nutzern spätestens nach dem Abmelden oder Neustart. In der echten App (nach der Schlüsselbund-Freigabe für die neu signierte Fassung) zeigt die Karte „App-Symbol“ die Bestätigung „Das Symbol bleibt auch bei geschlossener App im Dock …“, das Dock bei laufender App „Weiß“. Nicht im Bild gesehen: der Anleitungstext (nur ohne geladenes Plugin) und die englischen Fassungen (im Bundle vorhanden).

# Gewähltes App-Symbol auch bei geschlossener App (Dock-Plugin) · 08.11.2026

- **Neu:** Ziel `PlattenregalDockTile`, ein Dock-Plugin (`PlattenregalDockTile.docktileplugin` in `Contents/PlugIns`, `NSDockTilePlugIn` in der `Info.plist` der App). Es zeigt das gewählte Symbol, solange Plattenregal im Dock liegt und geschlossen ist.
- **Weg der Wahl:** Das Plugin läuft in einem Hilfsprozess des Docks mit eigener Sandbox und kann die Einstellungen der App nicht lesen. Die App schickt den Bildnamen als systemweite Nachricht (`object`, da `userInfo` von Sandbox-Apps nicht ankommt) bei jedem Wechsel, beim Start und auf Rückfrage des Plugins, sobald es geladen ist (sonst kam die Startnachricht zu früh). Das Plugin speichert den Namen selbst und lädt das Bild aus der App. Demo und Tests schicken nichts. Protokollzeilen des Plugins im Systemprotokoll (`de.private.Plattenregal`/`DockTile`).
- **Gefunden:** Das Dock merkt sich je angehefteter App, ob sie ein Plugin hat (`dock-extra` in `com.apple.dock`). Bei einer App, die schon vorher angeheftet war, steht dort 0, und das Plugin wird nicht geladen – auch nicht nach Neustart von App oder Dock oder nach neuem Eintrag bei Launch Services. Abhilfe: einmal aus dem Dock nehmen und wieder hineinlegen (im README vermerkt).
- **Geprüft:** gebaut (Debug und Release, Signatur `--deep --strict` gültig, Plugin nur arm64), 328 Tests bestanden. Mit dem Debug-Build (nicht angeheftet): das Dock lädt das Plugin (macOS meldet es als erlaubtes „dock tile“-Objekt), es empfängt Nachrichten, findet das Bild in der App und speichert die Wahl; nach der Rückfrage liefert die App ihre echte Wahl. Die neue Release-Fassung ist in `/Programme` installiert (die vorige 1.0.4 als Sicherung beiseitegelegt). Nach dem Wiederanheften (`dock-extra` = 1) bei geschlossener App: das Dock zeigt „Weiß“, so groß wie die übrigen Apps; Wechsel auf Memphis, Standard (das Original) und zurück erscheinen sofort, die Wahl ist im Plugin gespeichert.

# App-Symbole so groß wie das Original · 08.11.2026

- **Vorher** wirkten die gewählten Symbole im Dock rund 10 % größer als das Standard-Symbol und die anderen Apps: macOS zeigt das Symbol einer App nach Apples Raster (sichtbarer Körper 824 von 1024 px), ein gesetztes Bild (`NSApp.applicationIconImage`) aber so, wie es ist – und die Vorlagen füllen 88 % ihrer Fläche.
- **Jetzt** sind alle 17 Bilder aus den Vorlagen neu erzeugt, auf genau dieses Raster verkleinert und mittig (512 px, zusammen 5 MB). Dazu ein Vorschaubild `AppIcon-Schlicht-Standard`, damit „Standard“ in den Einstellungen gleich groß erscheint wie die anderen (vorher das Finder-Symbol der App, das macOS bei der installierten Fassung in einen grauen Rahmen setzt).
- **„Was ist neu“ in 1.0.4:** die Design-Zeile nennt die App-Symbole mit („…, immer dunkel; dazu 18 App-Symbole fürs Dock.“), so bleibt es bei acht Zeilen; ebenso in `dist/Hinweise-1.0.4.md`.
- **Geprüft:** alle Bilder vermessen (Körper 80 % der Fläche wie das Standard-Symbol in der Darstellung von macOS); 328 Tests bestanden (der Bildtest prüft jetzt auch die Vorschau des Standards); im Dock die Demo mit „Zeitung“ neben dem installierten Plattenregal mit Standard-Symbol fotografiert – beide gleich groß, so groß wie die übrigen Apps.
- **Unverändert:** Bei geschlossener App zeigt das Dock das Standard-Symbol (dafür bräuchte es Stufe 2, ein Dock-Plugin).

# Wählbare App-Symbole · 08.11.2026

- **Neu:** Einstellungen → Darstellung → **App-Symbol**. 18 Symbole in drei Themen, je eine Reihe mit sechs: Schlicht (Standard und fünf weitere), Retro und Collage, jeweils mit Namen darunter (Deutsch und Englisch). Ein Klick wechselt das Symbol im Dock und im App-Umschalter sofort; die Wahl ist eine eigene Einstellung und bleibt beim Wechsel des Designs erhalten.
- **Grenzen von macOS:** Finder, Launchpad und Spotlight zeigen weiter das Standard-Symbol, ebenso das Dock bei geschlossener App (Stufe 2 mit Dock-Plugin ist nicht eingebaut).
- **Technik:** `AppIconTheme` und `AppIconChoice` in `AppearanceChoices.swift`, `AppPreferences.appIcon` (Schlüssel `appIcon`, auch in „Einstellungen zurücksetzen“), gesetzt beim Start und beim Zurückkommen aus dem Hintergrund (`AppLifecycle.leaveBackground`); Protokollzeile beim Wechsel. Die Bilder als `AppIcon-<Thema>-<Name>` in `Assets.xcassets/AppIconChoices/`, auf 512 px verkleinert (5,7 MB statt 23 MB in 1024 px). Kachel `AppIconOption` mit Auswahl-Tönung und -Rahmen wie die Design-Wahl; neue zentrale Maße `AppStyle.appIconSmallSize` (64, jetzt auch auf der Willkommensseite statt der freien Zahl) und `AppStyle.appIconOptionWidth` (84). 21 neue Übersetzungen.
- **Vorlagen:** im Ordner `App Icons Sammlung` einheitlich benannt (`AppIcon-<Thema>-<Name>.png`), der Ordner `macOS` heißt jetzt `Schlicht`.
- **Geprüft:** gebaut, alle 328 Tests bestanden (2 neu: Standard, Speichern, unbekannter Wert, Zurücksetzen, Designwechsel lässt das Symbol stehen; jedes Symbol hat sein Bild, sechs je Thema). In der Demo per Bildschirmfoto: Karte in Modern, Vinyl und Klassisch, alle Namen vollständig; Klick auf „Zeitung“ wechselt das Dock-Symbol sofort; Wechsel auf Vinyl und Klassisch lässt es stehen; Start mit gespeichertem „Memphis“ zeigt es von Anfang an im Dock. Nicht geprüft: das Zurückkommen aus dem Hintergrund (in der Demo abgeschaltet).

# Zähler in „Platte hinzufügen“ und im Verlauf ruhiger · 08.11.2026

- **Vorher** stand rechts auf der Karte „✓ 1 einsortiert“ (bzw. „hinzugefügt“, im Verlauf „rückgängig gemacht“) in Akzentfarbe mit Häkchen – das sah aus wie ein Knopf, und neben dem Titel „Noch nicht einsortiert“ las es sich wie ein Widerspruch.
- **Jetzt** ein gemeinsamer Baustein `AssignmentTally` (`AssignmentCard.swift`): rechtsbündig die Zahl im Stil des Kartentitels, darunter als Nebentext, was geschah – „Platte einsortiert“/„Platten einsortiert“, „Platte hinzugefügt“/„Platten hinzugefügt“, im Verlauf „Änderung rückgängig“/„Änderungen rückgängig“. Ohne Häkchen und Akzentfarbe; zwei Zeilen auf Höhe von Titel und Nebenzeile links, die Karte wird beim ersten Eintrag nicht höher. Englische Texte ergänzt, die drei alten aus dem Katalog entfernt.
- **Geprüft:** gebaut, alle Tests bestanden. In der Demo mit offenem Panel („Einsortieren“ über den großen runden „+“-Knopf und Verlauf) per Bildschirmfoto angesehen, in Modern, Klassisch und Vinyl, mit 0, 1, 3 und 12 – Einzahl/Mehrzahl stimmen, Kartenhöhe mit und ohne Zähler gleich. Für die Fotos war der Zähler kurz über eine Umgebungsvariable vorbelegt, das ist wieder entfernt. Nebenbei: `--snapshot` liefert bei offenem Panel nach 30 s „kein Fenster“, auch ohne diese Änderung.

# DMG 1.0.4 mit Tags, Spalten, Hover und kompaktem „Was ist neu“ neu gebaut · 08.11.2026

- **DMG** `dist/Plattenregal-1.0.4.dmg` neu (`Scripts/make-dmg.sh`, Release), 11 MB (11 531 767 Bytes), SHA-256 `407f3758…bd1c8d736`, in `dist/Hinweise-1.0.4.md` eingetragen; die DMG vom 07.11. ist überholt. Version bleibt 1.0.4 (102031). Enthält alles seit gestern Abend: Liste bis zum Fensterrand, Hover, Tags mit festen Farben je Design, Spalten verschieben/ausblenden mit eigenem Menü, Aufräumen, kompakter Verlauf.
- **Geprüft:** 326 Tests bestanden (vorher); `hdiutil verify` gültig; App und Widget nur arm64, ab macOS 27.0, Signatur gültig (`--deep --strict`); kein `network.server`, kein `NSLocalNetworkUsageDescription`; keine Vorschau- oder Versuchsschalter im Release; Handbücher identisch mit dem Repository; neue englische Texte im Bundle, die entfernten (Farbwahl) nicht mehr. Aus der DMG als Demo gestartet (Beispielsammlung erscheint), beendet. Fenstergröße der echten App unverändert. Nicht veröffentlicht.

