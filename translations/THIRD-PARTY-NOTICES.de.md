[English](../THIRD-PARTY-NOTICES.md) | **Deutsch**

# Hinweise zu Drittprojekten

LazDark verwendet die Free-Pascal-Laufzeitbibliothek, Lazarus LCL und Windows-Systembibliotheken. Die Demoanwendung verwendet außerdem das Lazarus-Paket DateTimeCtrls. Es gelten die jeweiligen Lizenzen. Dieses Repository verteilt keine Binärdateien dieser Projekte.

Die folgenden Projekte dienten als Grundlage für Überlegungen zur Implementierung. LazDark enthält keine kopierten oder übersetzten Implementierungsdateien dieser beiden Projekte und ist zur Laufzeit nicht von ihnen abhängig.

- [MetaDarkStyle, Revision 7ffcc12](https://github.com/zamtmn/metadarkstyle/tree/7ffcc121eff86e30db092869337364295c865ccf) diente als Orientierung bei der Win32-Widgetset-Integration und der Behandlung von Steuerelementen. Für seine Double-Commander-Unit `uwin32widgetsetdark.pas` gilt Copyright © 2021–2024 Alexander Koblov, LGPL 2.1 oder neuer mit Linking-Ausnahme. Für die unter MIT lizenzierte Datei `udarkstyle.pas` gilt Copyright © 2019–2021 Richard Yu und © 2019–2022 Alexander Koblov. LazDark übernimmt die von MetaDarkStyle verwendete Linking-Ausnahme.
- [win32-darkmodelib, Revision e8ec95b](https://github.com/ozone10/win32-darkmodelib/tree/e8ec95ba631462f01e238e63f7d06c1e6829a7a1) diente als Orientierung bei der Prüfung der Windows-Builds, der Auswahl nativer Designs und den Ausweichverfahren für die Darstellung. Für das Projekt gilt Copyright © 2025–2026 ozone10, MPL 2.0 mit MIT-lizenzierten Teilen, darunter Arbeiten aus [win32-darkmode](https://github.com/ysc3839/win32-darkmode).

Die in [LICENSE](../LICENSE) enthaltene [GNU Lesser General Public License 2.1](https://www.gnu.org/licenses/old-licenses/lgpl-2.1.html) wurde aus der Free-Pascal-3.2.2-Distribution übernommen, Datei `rtl/COPYING.txt`.
