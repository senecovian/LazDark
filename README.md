# LazDark

LazDark adds dark mode to Lazarus applications using the LCL Win32 widgetset. Follow the Windows app theme or switch between light and dark at runtime. LazDark uses native dark controls where available and paints the remaining parts with Win32 APIs.

![LazDark showcase on Windows 11 with the default renderer](docs/showcase.png)

## Getting started

Use Lazarus 4.0 or later with Free Pascal 3.2.2 or later. LazDark targets 32-bit and 64-bit applications on Windows 10 version 1809 and later and Windows 11. Both architectures use the **Win32** widgetset. See [verification](#verification) for tested configurations and platform limits.

| Goal | Start here |
| --- | --- |
| Add dark mode to an application without changing its startup code | [Install the design package](#use-the-lazarus-designer) and drop one `TLazDark` on the main form. |
| Use Pascal only, without rebuilding Lazarus | [Add the runtime package](#use-the-code-only-runtime) and initialize LazDark in your program file. |
| Theme the IDE | [Install LazDarkDsgn](#use-the-lazarus-designer) and open **Tools → Options → Environment → LazDark**. |
| Change syntax highlighting only | [Install the standalone editor preset](#standalone-editor-colors). |
| Try the controls first | [Build the showcase](#build-and-try-the-showcase). |

Keep the extracted source directory in a permanent location. Lazarus stores links to the package files.

## Use the Lazarus designer

The optional [LazDarkDsgn package](design/lazdarkdsgn.lpk) adds a component palette page and IDE appearance commands. Install it once in the Windows IDE.

1. Choose **Package → Open Package File (.lpk)**, open [lazdarkruntime.lpk](lazdarkruntime.lpk) and compile it.
2. Open [design/lazdarkdsgn.lpk](design/lazdarkdsgn.lpk). Choose **Use → Install** and let Lazarus rebuild and restart.
3. Go to **Tools → Options → Environment → LazDark**. Choose **System**, **Light** or **Dark** and a renderer (**Default**, **Native** or **Win32**). Use **Apply** or **OK** to save. The **Tools → LazDark** menu changes the same settings immediately. **Editor colors…** opens the separate Lazarus syntax scheme settings.
4. For an application, keep the standard Win32 project with `Interfaces` first and the common controls v6 manifest enabled. Drop **one TLazDark** from the **LazDark** palette page onto the main form or the first auto-created data module. Accept the **LazDarkRuntime** dependency if prompted. Set its properties in the Object Inspector and run the project. No startup code is needed.

| Object Inspector property | Purpose |
| --- | --- |
| `Mode` | `dmSystem` follows Windows by default. Choose `dmDark` or `dmLight` to force a mode. |
| `Renderer` | `drDefault`, `drNative` and `drWin32` match the three [build profiles](#choose-the-renderer-before-building). Choose `drCustom` to use the next property. |
| `NativeControls` | Expand the set and select individual control families for native preference with `drCustom`. |
| `VisualOptions` | Expand to select accents, bevels, toolbar highlights and colors individually. Only the selected tab accent is enabled by default. |
| `Corners` | Windows 11 frame preference, initially `dcSystem`. |
| `BorderColor`, `CaptionColor`, `TitleTextColor` | Optional Windows 11 frame colors. Leave `clDefault` to keep the system defaults. |

IDE preferences live in `lazdark.ini` in the active Lazarus configuration directory. The default is System with the Default renderer. To reset them, close the IDE and rename that file. Application preferences live in the form's `.lfm`. Editing the component in the designer never switches the IDE theme.

[TLazDark](src/lazdarkcomponent.pas) applies the streamed properties together when loading completes. It creates no window, timer, idle callback or additional message hook. At runtime a changed active property updates the application. Repeated assignments are ignored. Freeing the component leaves the applied application settings in effect. For a component created in Pascal, call `Apply` to activate unchanged defaults. Use the code-only startup below for windows created before the first form loads.

## Use the code-only runtime

1. Open [lazdarkruntime.lpk](lazdarkruntime.lpk) in Lazarus and compile it. Add **LazDarkRuntime** to the project's required packages in Project Inspector. No IDE rebuild or form component is required.
2. Enable the application manifest with common controls v6 in Project Options. Keep the project's resource directive.
3. In the program file, **replace `Interfaces` with `LazDark`** for direct widgetset creation. Keep it first among the LCL units. The component route above works with the standard `Interfaces` unit.
4. Call `LazDark.Initialize` before `Application.Initialize` and before creating forms. Keep theme changes on the LCL main thread.

```pascal
program MyApplication;

{$mode objfpc}{$H+}

uses
  LazDark, Forms, MainForm;

{$R *.res}

begin
  RequireDerivedFormResource := True;
  Application.Scaled := True;
  LazDark.Initialize(dmSystem);
  Application.Initialize;
  Application.CreateForm(TMainWindow, MainWindow);
  Application.Run;
end.
```

## Standalone editor colors

[LazDark.xml](editor/LazDark.xml) is an optional Lazarus editor preset inspired by Visual Studio Dark. It works independently of the runtime and design packages. Blue keywords, purple control flow, teal types and pale gold method names sit on a charcoal background. The preset also covers the gutter, selection, search, completion lists and debugger highlights.

1. Copy `editor/LazDark.xml` into `userschemes` under the active Lazarus configuration directory. The standard Windows location is `%LOCALAPPDATA%\lazarus\userschemes`. Create the folder if needed.
2. Restart Lazarus. Open **Tools → Options → Editor → Display → Colors**, or **Tools → LazDark → Editor colors…** with the design package installed.
3. Choose **ObjectPascal** and select **LazDark** in the scheme dropdown. Apply the change. Languages with a separate scheme override can be switched on the same page.

The preset leaves your font, spacing and IDE window appearance alone. Select your previous scheme to switch back.

## Choose the renderer before building

In the [showcase project](examples/showcase/showcase.lpi), select a Lazarus build mode before compiling. All three builds support the System, Light and Dark options in the Appearance dropdown.

| Build mode | Argument to `Initialize` | Behavior in dark mode |
| --- | --- | --- |
| Default | `DefaultNativeControls` | Prefers modern Windows styles where available. Uses LazDark for spin arrows and accented tabs. |
| Native | `PreferNative` | Requests modern dark Windows styles for all supported control families. Each unsupported family falls back to the Win32 path. |
| Win32 | `PreferWin32` | Uses LazDark's Win32 compatibility rendering, combining older Windows dark styles with custom drawing. |

For your own application, set the second argument in the program file before `Application.Initialize`. Omitting it keeps the Default behavior. For example, to prefer native rendering except on tabs and input fields, use

```pascal
LazDark.Initialize(dmSystem, PreferNative - [ncTabs, ncInputs]);
```

You can also start with an explicit set such as `[ncButtons, ncHeaders]`. The seven groups are `ncButtons` (including checks, radio buttons and groups), `ncInputs` (edits, combos and lists), `ncHeaders`, `ncTabs`, `ncStatusBar`, `ncScrollBars` and `ncSpinButtons`. Windows controls input in all profiles. Vertical tabs, menus and dialogs keep their specialized handling. Availability of the newer styles depends on the Windows build and installed theme. Light mode and high contrast take precedence.

The [showcase program](examples/showcase/showcase.lpr) maps its build flags `LAZDARK_NATIVE` and `LAZDARK_WIN32` to those arguments. Use this pattern to share one compiled runtime package across projects with different preferences. `SetMode` keeps the selected preferences when the color mode changes.

## Customize visual details

In **Tools → Options → Environment → LazDark**, start with **Windows defaults** or **LazDark classic**, then adjust the checkboxes and click **Apply**. The presets change only these five choices. IDE mode, renderer and source editor colors stay independent. The presets are LazDark configurations inspired by Windows controls.

![LazDark IDE options with a mix of Windows and classic styling](docs/lazdark-options.png)

For an application, expand **TLazDark → VisualOptions** in the Object Inspector. Code can pass a set as the third argument to `Initialize` or change it later on the main thread.

| Option | Effect when enabled |
| --- | --- |
| `doTabAccent` | Draw a cyan line along the outer edge of the selected tab. Enabled by default. |
| `doEditAccent` | Underline focused editable text fields with a client edge. |
| `doRoundedTools` | Round toolbar hover and pressed backgrounds. |
| `doFlatBevels` | Use uniform bands instead of directional highlights and shadows. |
| `doOriginalColors` | Restore the previous LazDark palette for LazDark-painted surfaces and text. |

```pascal
LazDark.Initialize(dmSystem, DefaultNativeControls, [doTabAccent, doRoundedTools]);
```

To hide the line, clear **Accent stripe on the selected tab** in the LazDark options or turn off **VisualOptions → doTabAccent** on the component. In code, use `LazDark.SetVisualOptions(GetVisualOptions - [doTabAccent])`. Existing IDE settings retain your saved choice.

`LazDark.SetVisualOptions(ClassicOptions)` enables all five choices. `LazDark.SetVisualOptions(WindowsOptions)` enables only the tab line. Accents and rounded highlights take precedence over native rendering for those control parts. Other control families keep their renderer preferences.

## Change appearance

- `LazDark.SetMode(dmSystem)` follows the Windows app color setting. Use `dmLight` or `dmDark` to override it. Windows high contrast takes precedence over all three.
- `GetMode` returns the requested mode. `IsDark` reports the active palette. `IsSupported` checks the native prerequisites. Missing required APIs, unsupported build ranges or unavailable visual styles leave the standard LCL appearance in place.
- On Windows 11, `LazDark.SetDarkFrame(dcRound)` opts into rounded corners. The alternatives are `dcSquare`, `dcRoundSmall` and `dcSystem`. Optional `TColor` arguments set border, caption and title text in that order. Each defaults to `clDefault`. Configured [DWM attributes](https://learn.microsoft.com/en-us/windows/win32/api/dwmapi/ne-dwmapi-dwmwindowattribute) return to system defaults outside dark mode. Leave this call out if the application manages its own frame.

The [Win32 widgetset subclass](src/lazdark.pas) supplies LCL colors and theme services. It follows control handles through creation, destruction and `RecreateWnd`. [Window subclasses](https://learn.microsoft.com/en-us/windows/win32/api/commctrl/nf-commctrl-setwindowsubclass) handle notifications and paint operations. Mode changes refresh existing windows in place.

While dark mode is active, a [thread-local message hook](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-setwindowshookexw) detects native popups and common dialogs when they appear. These windows have no LCL control handle registration. The observer runs only on the LCL main thread and is removed on exit from dark mode or application shutdown. LazDark uses no global hooks, import patches, registry writes or polling timers.

## Rendering coverage

| Area | Behavior |
| --- | --- |
| Forms and basic controls | Dark captions, frames, panels, labels, static text, bevels and splitters use DWM or LCL colors. Buttons, edits, memos, combos, list boxes and checklists use native styles with border corrections. Older themes get replacement checkbox and radio glyphs and group frames. |
| Common controls | List views, headers, tooltips and progress bars use native styles. LazDark paints standard list checks when the application supplies no state images or custom drawing. Trackbars with an empty selection use a dark channel. The selected tab stripe is optional. Spin edits and overflow tabs share arrow rendering. Windows retains input and auto-repeat. |
| Scrollbars | The [edge renderer](src/lazdarkedges.pas) fills scroll corners and draws older scrollbar tracks, thumbs and arrows using [Windows scrollbar geometry](https://learn.microsoft.com/en-us/windows/win32/api/winuser/ns-winuser-scrollbarinfo). Windows handles input, capture and scrolling. |
| LCL painting | Tree views, toolbars, tool buttons, tab controls, headers, up/down controls, date/time pickers, speed and bit buttons, shapes and string, draw and DB grids benefit from semantic colors and themed elements. Custom cells, explicit colors, glyphs and images remain application responsibilities. |
| Menus | LazDark paints the menu divider, popup frames and standard LCL menu items, including submenus, shortcuts, checks, disabled items and separators. Windows and LCL retain navigation, measurement and command dispatch. Application draw handlers take precedence. |
| Dialogs | The [dialog renderer](src/lazdarkdialogpaint.pas) handles task and message text, task buttons and font choices. Font and color dialogs use dark standard controls. Open and save dialogs retain the native Shell view. All dialogs keep their original callbacks and return values. |

[Windows compatibility code](src/lazdarknative.pas) isolates undocumented UxTheme entry points, including the different app-mode signatures on 1809 and 1903 onward. Recent Windows 11 themes are checked for readable text before use.

Windows draws task icons directly on its dark panel, preserving their transparency. LazDark reads label text and bounds through [Microsoft Active Accessibility](https://learn.microsoft.com/en-us/windows/win32/api/oleacc/nf-oleacc-accessiblechildren) and draws the text with the Windows theme font for the dialog's DPI. It leaves the native dialog in place if Windows cannot supply a readable dark theme or the required labels when the dialog opens.

**Rendering limits** The font preview and color swatches retain their actual colors. Shell extensions, custom dialog templates, unusual DirectUI layouts and third-party owner drawing can differ across Windows builds. Verify custom icons, localized text and contrast on your target systems. The design package uses the same Win32 renderer for IDE windows and standard controls. Third-party IDE panes may use their own palettes. Avoid combining different widgetset replacements. LazDark only takes over the stock Win32 widgetset before application initialization and before any LCL timers start.

## Build and try the showcase

With Lazarus on the path, run these commands from the repository root using the same Lazarus configuration.

```powershell
lazbuild --ws=win32 lazdarkruntime.lpk
lazbuild --ws=win32 examples\showcase\showcase.lpi
.\examples\showcase\showcase.exe
```

Build separate executables for the two other profiles with

```powershell
lazbuild --ws=win32 --build-mode=Native examples\showcase\showcase.lpi
lazbuild --ws=win32 --build-mode=Win32 examples\showcase\showcase.lpi
```

The outputs are `showcase-native.exe` and `showcase-win32.exe` in the same folder. The Win32 mode selects rendering independently of the 32-bit or 64-bit target.

The [showcase](examples/showcase/showcase.lpi) also uses Lazarus's bundled DateTimeCtrls package. Switch appearance, edit a task, right-click the notes, toggle the project list view, add a field, recreate the edit handle or open the secondary notes form. The File menu exercises the native pickers without reading or writing files.

## Verification

Build the [runtime check](tests/runtimecheck.lpr) after the runtime package. It reuses the showcase forms. Exit code 77 means dark mode was unavailable or high contrast was active.

```powershell
lazbuild --ws=win32 tests\componentcheck.lpi
.\tests\componentcheck.exe
lazbuild --ws=win32 tests\runtimecheck.lpi
.\tests\runtimecheck.exe
.\tests\runtimecheck.exe --dialogs
.\tests\runtimecheck.exe --dialogs native
.\tests\runtimecheck.exe --dialogs win32
.\tests\runtimecheck.exe --dialogs mixed
```

The [component check](tests/componentcheck.lpr) uses an ordinary `Interfaces` project, streams the [form](tests/componentcheck.lfm), checks designer isolation and tests 10,000 repeated property updates for additional GDI and USER resources. The dropdown checks open the list-only Appearance combo and editable Priority combo. They verify the background, readable text, selection, custom colors, light mode and handle recreation. The mixed configuration requests native styles except for tabs and inputs.

The optional `--dialogs` check opens the Dialogs popup, verifies a single visible submenu arrow before and after keyboard selection, opens the child menu, then dismisses both. It also checks the information dialog for a dark panel, an icon without a white fringe, and a visible heading and body before and after switching themes. The pixel checks target the standard Windows 11 information icon and layout. Run them on an interactive desktop.

See the [runtime comparison and verification notes](PARITY.md) for the controls checked against each reference. While dark mode is active, LazDark temporarily adjusts default tree and list backgrounds, tree line and expand colors, and standard grid line colors. Switching back restores the original defaults if the application has left those values unchanged.

The [0.1.0 source snapshot](CHANGELOG.md) was built from a clean directory for i386-win32 and x86_64-win64 with Lazarus 5.0RC1 and FPC 3.2.2. Both standard checks passed on Windows 11 build 26300. Earlier development builds were also tested with Lazarus 4.0 and with Native, Win32 and mixed preferences. The runtime check exercises 50 light/dark cycles, palette changes, handle recreation, focus, selection, scroll position and resource counts.

Separate checks exercised real open, save, font, color, message and task dialogs and a popup menu. Older theme behavior, high contrast notifications and DPI changes were simulated on the same host. Windows 10, earlier Windows 11 builds, physical mixed-DPI displays, actual accessibility setting changes, screen readers and full keyboard and right-to-left workflows still need validation.

## License

Copyright © 2026 Senecovian · [senecovian@gmail.com](mailto:senecovian@gmail.com)

[GNU LGPL 2.1 or later with a linking exception](LICENSE). See [third-party notices](THIRD-PARTY-NOTICES.md) for references and attribution.
