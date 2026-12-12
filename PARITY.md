# Rendering and compatibility notes

LazDark uses Windows to handle input, control geometry and supported dark styles. Its Win32 widgetset subclass supplies system colors and LCL theme services. The optional [design package](design/lazdarkreg.pas) handles IDE integration. The runtime has no IDE dependencies.

[Win32 DarkModeLib](https://github.com/ozone10/win32-darkmodelib/tree/e8ec95ba631462f01e238e63f7d06c1e6829a7a1/src) informed the native theme choices and [MetaDarkStyle](https://github.com/zamtmn/metadarkstyle/tree/7ffcc121eff86e30db092869337364295c865ccf/src) informed LCL integration. See [third-party notices](THIRD-PARTY-NOTICES.md) for attribution.

## Results by area

| Area | LazDark behavior and evidence |
| --- | --- |
| Menu bar and popups | [Menu drawing](src/lazdarkmenus.pas) separates hot and pressed fills. Windows can add a triangle after owner drawing. LazDark replaces only the arrow slot of the rows it painted, after Windows finishes. The live test counts arrow strokes and opens the child by keyboard. Separate captures checked the disabled File entry, separator, checked popup, and the parent with the child open. |
| Basic controls and borders | [Theme services](src/lazdarktheme.pas) use neutral fallback colors based on Windows dark controls. The original palette remains available through `doOriginalColors`. [Edges](src/lazdarkedges.pas) account for focus, hover, read-only and disabled states. Custom panes receive scrollbar styling when their scrollbars appear. |
| Combo dropdowns | The owning combo answers `WM_CTLCOLORLISTBOX` for standard lists. Windows keeps selection and keyboard handling. The compatibility path uses the system highlight and text pair. The regression test opens both combo styles and checks row contrast, custom backgrounds, mode changes and handle recreation. |
| Renderer preferences | The [program file](examples/showcase/showcase.lpr) selects Default, Native or Win32 at build time. The [runtime checks](tests/runtimecheck.lpr) also combine native and compatibility styles and check that preferences survive color changes. |
| Tabs, toolbar and arrows | [LazDark](src/lazdarkpaint.pas) draws a selected tab line by default and reserves room for overflow buttons. Disabling the line restores native painting for supported horizontal tabs when requested. Spin edits and scrolling tabs keep their original up/down windows. Runtime checks cover hover fill, tab accents, raised and flat bevels, palette changes and restoration of renderer preferences. |
| Lists, trees and grids | [Control integration](src/lazdarkcontrols.pas) keeps the default tree, list row and empty list backgrounds consistent. It records which LCL defaults it changed per handle. The tests recreate a tree, verify restoration of tree and grid defaults and check a color supplied by the application. Applications that set a property to the exact temporary value are indistinguishable from unchanged defaults. |
| Dialogs | [Dialog rendering](src/lazdarkdialogpaint.pas) uses Windows icon composition, theme text and native control bounds. The information dialog test checks the icon perimeter, title and content through a live mode change. Separate checks opened and dismissed the message, font, color, open and save dialogs. Shell-hosted content and extensions retain their own renderers. |
| Lifetime | [Runtime checks](tests/runtimecheck.lpr) cover 50 switches, handle recreation, selection, list scrolling, check state and GUI resource growth. They assert the form's active edit on every run and Windows keyboard focus when the form is foreground. |

## Design package

The [design package](design/lazdarkdsgn.lpk) registers TLazDark, the Tools menu and **Options → Environment → LazDark**. Both interfaces share one settings file. An isolated Windows 11 build of Lazarus 5.0RC1 loaded the palette button, switched IDE modes and renderers, restored Dark and Native after restart, opened Editor → Colors and closed normally. The Options check also verified that Cancel discarded an unapplied change. Syntax highlighting stays under the IDE's own scheme settings.

AnchorDocking uses successive Frame3D passes with BF_ADJUST and themed window parts for its buttons. The runtime checks the adjusted bounds, partial edges, close glyph and clipped hover fill. The default tree and list background is neutral gray (#2A2A2A). An isolated docked IDE showed dark horizontal and vertical headers and dark scrollbars in the Object Inspector, Messages and SynEdit.

For 0.1.0, both packages and the showcase compiled from clean sources with Lazarus 5.0RC1 and FPC 3.2.2 for i386-win32 and x86_64-win64. The [component check](tests/componentcheck.lpr) and [code-only check](tests/runtimecheck.lpr) reported zero unfreed blocks on both targets. The component check uses the stock Interfaces startup path and verifies that repeated assignments and inactive custom settings leave GUI resource counts unchanged. These checks measure resource use. They do not measure elapsed time.

## Validation boundaries

The checks cover the showcase on Windows 11 build 26300. They do not establish pixel equivalence across Windows builds. Windows 10, hardware mixed-DPI transitions, high contrast on a live desktop, screen readers and complete right-to-left menu navigation still need platform testing. Native controls may vary with the installed visual style. The palette and state rules come from reference review, with independent Pascal rendering and no external hooks into other processes.
