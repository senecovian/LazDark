# LazDark

Dark mode for the Lazarus IDE and LCL applications on Windows. LazDark follows the Windows app theme by default. You can also switch between light and dark at runtime.

> [!NOTE]
> LazDark is still under active development.
> While most features are already functional, some bugs and inconsistencies may still occur.<br>
>
> I aim to provide a Windows 11 inspired dark appearance for traditional Win32 controls prioritizing native Windows styling wherever possible.

![The showcase running on Windows 11](docs/showcase.png)

## Getting started

- Lazarus 4.0+ and Free Pascal 3.2.2+
- Windows 10 version 1809 or later, or Windows 11
- LCL **Win32** widgetset for both 32-bit and 64-bit builds

Keep the source folder where Lazarus can find it. For applications, enable **Common Controls v6** in the project manifest.

### Install the IDE package

1. In **Package > Open Package File (.lpk)**, open [lazdarkruntime.lpk](lazdarkruntime.lpk) and click **Compile**.
2. Open and compile [virtualtrees/lazdarkvirtualtrees.lpk](virtualtrees/lazdarkvirtualtrees.lpk).
3. Open [design/lazdarkdsgn.lpk](design/lazdarkdsgn.lpk) and choose **Use > Install**. Let Lazarus rebuild and restart.
4. Open **Tools > Options > Environment > LazDark**. Use **Appearance** for the mode and visual options, **Rendering** for renderer preferences, and **IDE** for designer and editor settings.

Use **Tools > LazDark** to switch modes or open **LazDark options...**. To reset the IDE settings, close Lazarus and rename `lazdark.ini` in its configuration directory.

Tooltips describe each rendering and visual option.

### Add dark mode to an application

With the IDE package installed, drop one **TLazDark** from the **LazDark** palette onto the main form or the first auto-created data module. Accept the **LazDarkRuntime** dependency if prompted. Keep `Interfaces` first in the program's LCL units.

Set **Mode**, **Renderer** and **VisualOptions** in the Object Inspector. These settings apply to the whole application, independently of the IDE. Use one component per application.

`ActiveDark` reports the effective mode, `Supported` checks platform support, and `OnAppearanceChanged` fires on effective theme changes. Set `AutoApply` to `False` and call `Apply` manually, or use `BeginUpdate` / `EndUpdate` to batch changes.

### Use LazDark in your application (without rebuilding the IDE)

1. Compile [lazdarkruntime.lpk](lazdarkruntime.lpk) and add **LazDarkRuntime** to the project's required packages in Project Inspector.
2. In the project's `.lpr` file, put `LazDark` immediately after `Interfaces`. Keep this order so Lazarus initializes the Win32 widgetset first.
3. Call `LazDark.Initialize` before `Application.Initialize`.

```pascal
program MyApplication;

{$mode objfpc}{$H+}

uses
  Interfaces, LazDark, Forms, MainForm;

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

Use `LazDark.SetMode(dmDark)`, `dmLight` or `dmSystem` on the LCL main thread to change modes. Windows high contrast takes priority.

## Editor colors

The [LazDark editor scheme](editor/LazDark.xml) works independently of the IDE package.

1. Run [editor\install.bat](editor/install.bat). It copies `LazDark.xml` to `%LOCALAPPDATA%\lazarus\userschemes`, replacing any previous copy.
2. Restart Lazarus and open **Tools > Options > Editor > Display > Colors**.
3. Select **ObjectPascal**, choose **LazDark** and click **Apply**.

For a custom Lazarus configuration directory, run `editor\install.bat "D:\Lazarus Config"` from the repository root.

![Showcase source in the Lazarus IDE with the LazDark editor scheme](docs/editor.png)

## Renderers

Choose a renderer in the IDE settings, on `TLazDark`, or with the second argument to `Initialize`.

| Renderer | Pascal argument | Behavior |
| --- | --- | --- |
| Default | `DefaultIndependentControls` | Native where available, except spin buttons. |
| Native | `IndependentNativeControls` | Requests native styles for all supported families. |
| Win32 | `PreferWin32` | Uses legacy styles and custom drawing. |
| Custom | A `TNativeControls` set | Select individual native control families. |

Set **Renderer** to **Custom** in the IDE or `drCustom` on the component. For example, prefer native controls except checkboxes and scrollbars:

```pascal
LazDark.Initialize(dmSystem, IndependentNativeControls - [ncCheckBoxes, ncScrollBarsOnly]);
```

Visual options can override native drawing. Native styles fall back when unavailable. The legacy grouped constants and enum values remain supported; see [native controls](PARITY.md#native-controls).

### Rendering preferences

All three are enabled by default and independent of the renderer profile.

| Component property | Effect |
| --- | --- |
| `PreferNativePopupMenus` | Uses native dark rendering for eligible Lazarus popup menus. |
| `PreferNativeDialogs` | Leaves supported already-dark Windows dialogs alone. |
| `UseExplorerTreeGlyphs` | Prefers Explorer expansion arrows in supported theme drawing on Windows 11. |

Windows-owned menus and modern file dialogs remain Windows-managed.

### VirtualTreeView

The IDE includes VirtualTreeView glyph support. For an application, add the optional [LazDarkVirtualTrees](virtualtrees/lazdarkvirtualtrees.lpk) package, use `LazDarkVirtualTreeSupport`, and call `EnableVirtualTreeSupport` on the main thread after `Application.Initialize` and before creating forms. LazDarkRuntime alone does not require VirtualTreeView.

## Windows 10 compatibility

Windows 10 dark mode compatibility is enabled by default. To use the standard light appearance on Windows 10, set `Windows10Compatibility` to `False` on `TLazDark`, or pass `False` as the fourth argument to `LazDark.Initialize`:

```pascal
LazDark.Initialize(dmSystem, DefaultNativeControls, WindowsOptions, False);
```

In the IDE, clear **Enable Windows 10 dark mode** on the Rendering page. This setting does not affect Windows 11.

## Visual options

**Windows defaults** shows the selected tab line and hides the menu divider. **LazDark classic** enables the first five options.

| Component option | Effect |
| --- | --- |
| `doTabAccent` | Draws a line along the outer edge of the selected tab. |
| `doEditAccent` | Underlines focused text fields with a client edge. |
| `doRoundedTools` | Rounds toolbar highlights on hover and press. |
| `doFlatBevels` | Flattens raised and inset borders. |
| `doOriginalColors` | Uses the original LazDark palette. |
| `doHideMenuDivider` | Hides the gray line below the menu bar. |
| `doMatchMenuBar` | Gives the main menu bar the status bar color (`#2C2C2C`). Popup menus keep their usual color. |
| `doNoStatusBarFill` | Shows the parent background behind the status bar text and resize grip. |
| `doBoldCheckBoxMark` | Uses a thicker checkmark where supported. |

To hide the tab line in the IDE, clear **Accent the selected tab** under **Controls**. In an application, clear **VisualOptions > doTabAccent** or call

```pascal
LazDark.SetVisualOptions(LazDark.GetVisualOptions - [doTabAccent]);
```

## Build the showcase

Compile [LazDarkRuntime](lazdarkruntime.lpk), open [showcase.lpi](examples/showcase/showcase.lpi) in Lazarus and press **F9** to build and run. **Build** alone only compiles the project. The showcase creates its date picker at runtime using the bundled DateTimeCtrls package.

From the repository root with `lazbuild` on your PATH, run

```powershell
lazbuild --ws=win32 lazdarkruntime.lpk
lazbuild --ws=win32 examples\showcase\showcase.lpi
.\examples\showcase\showcase.exe
```

See [rendering and compatibility](PARITY.md) for API details, build modes, tests and known limitations.

## Acknowledgments

Special thanks to [zamtmn](https://github.com/zamtmn), the creator of [MetaDarkStyle](https://github.com/zamtmn/metadarkstyle), and all its contributors. Their work on bringing dark mode to Lazarus inspired me to create LazDark. I deeply appreciate their efforts and contributions to the Lazarus community.

## License

Copyright © 2026 Senecovian · [senecovian@gmail.com](mailto:senecovian@gmail.com)

[LGPL 2.1 or later with a linking exception](LICENSE) · [Third-party notices](THIRD-PARTY-NOTICES.md)
