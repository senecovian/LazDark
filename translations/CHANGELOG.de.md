[English](../CHANGELOG.md) | **Deutsch**

# Änderungsprotokoll

## 0.2.0

### Hinzugefügt
- Experimenteller heller Formulareditor mit Umschaltung zur Laufzeit über das LazDark-Menü.
- Optionale kräftigere Häkchen in Kontrollkästchen.
- Optionaler helltürkiser Text im Objektinspektor.
- Optional hellere Rasterpunkte im Formulardesigner, standardmäßig aktiviert.
- Optionen zum Ausblenden der Menütrennlinie, für eine hellere Menüleiste und zum Entfernen des Statusleistenhintergrunds.
- Windows-10-Kompatibilitätseinstellung, standardmäßig aktiviert.
- Unterstützung für Aktualisierungen über den Online Package Manager (OPM).
- Installationsskript für das Editorfarbschema.
- Paketkompatibilität mit anderen Widgetsets als Win32, ohne Darstellung im Dunkelmodus.

### Verbessert
- Native Darstellung von Windows-11-Steuerelementen und Kontextmenüs.
- Darstellung von Kontrollkästchen und Optionsfeldern unter Windows 10 mit kantengeglätteten Symbolen.
- Darstellung der Bildlaufleisten und weniger Flackern.
- Aufklappsymbole nativer Baumansichten und von VirtualTreeView.
- Geteilte Schaltflächen, Dropdown-Pfeile, Trennlinien und Auswahlhintergründe in Symbolleisten.
- Darstellung der Statusleiste einschließlich selbst gezeichneter Panels und Größenänderungsgriffe.
- Anordnung der IDE-Einstellungen und Struktur des LazDark-Menüs.
- Akzentlinie der ausgewählten Registerkarte standardmäßig aktiviert.
- Moderne Datei- und Ordnerdialoge behalten nun das Windows-Design bei.

### Behoben
- Weiße Bildlaufleisten beim Scrollen unter Windows 10.
- Initialisierung der Bildlaufleisten und Flackern vor dem Designwechsel zur Laufzeit.
- Falsche Farben an den Schnittstellen der Bildlaufleisten.
- Designaktualisierung für geöffnete Dialoge und vorübergehend ausgeblendete Bildlaufleisten.
- Hintergründe der Gruppenfeldbeschriftungen.
- Zwischengespeicherte Systemstiftfarben nach dem Designwechsel.
- Zwischengespeicherte `TBitBtn`-Beschriftungen nach dem Designwechsel.
- Hintergründe von Kontextmenüs während der Öffnungsanimation.
- Darstellung von Optionsfeldern in Aufgabendialogen.
- Text der Komponentenpalette und Pfeile im Menüdesigner.
- Farben der Trennlinie am linken Rand des Quelltexteditors.
- Start der Demoanwendung und Laden des Designers.

### Sonstiges
- Komponenten- und Laufzeitprüfungen erweitert.
- Dokumentation, Demoanwendung und Screenshots aktualisiert.

## 0.1.0

- Dunkelmodus für Lazarus-Win32-Anwendungen und die IDE mit den Modi System, Light und Dark.
- `TLazDark`-Komponente und Pascal-API.
- Native und eigene Darstellung nach Steuerelementgruppe.
- Optionale Akzentlinien für Registerkarten und Eingabefelder, abgerundete Symbolleistenhervorhebungen, flache Rahmen und die ursprüngliche LazDark-Farbpalette.
- Separates LazDark-Editorfarbschema.
