# Rendering and compatibility

[Installation and setup](README.md#getting-started)

## Runtime settings

Call `LazDark.Initialize(Mode, NativeControls, VisualOptions, Windows10Compatibility, Features)` before `Application.Initialize`. Defaults: `dmSystem`, `DefaultNativeControls`, `WindowsOptions`, `True`, `DefaultDarkFeatures`. The fourth argument disables dark mode on Windows 10 when false.

| Call | Purpose |
| --- | --- |
| `SetMode(dmSystem)` | Follow Windows. Use `dmLight` or `dmDark` to override it. Renderer settings stay in effect. |
| `GetMode` | Read the requested mode. |
| `IsDark` | Check whether the dark palette is active. |
| `IsSupported` | Check whether Windows provides the required APIs and styles. |
| `GetVisualOptions`, `SetVisualOptions` | Read or replace the [visual options](README.md#visual-options). |
| `GetDarkFeatures`, `SetDarkFeatures` | Read or replace the native menu, dialog and Explorer glyph preferences. |
| `AddAppearanceListener`, `RemoveAppearanceListener` | Subscribe/unsubscribe a `TNotifyEvent` on the LCL main thread. |
| `SetDarkFrame(dcRound)` | Set Windows 11 window corners. Other values are `dcSystem`, `dcSquare` and `dcRoundSmall`. |

`SetDarkFrame` also accepts border, caption and title text colors, in that order. On the component, use `Corners`, `BorderColor`, `CaptionColor` and `TitleTextColor`. Leave colors at `clDefault` to use Windows defaults.

[TLazDark](src/lazdarkcomponent.pas) applies streamed settings on load unless `AutoApply=False`. Call `Apply` after creating it in code. Freeing it removes its event listener but leaves the current appearance in place.

```pascal
LazDark1.BeginUpdate;
try
  LazDark1.Mode := dmDark;
  LazDark1.Renderer := drCustom;
  LazDark1.NativeControls := IndependentNativeControls - [ncCheckBoxes];
finally
  LazDark1.EndUpdate;
end;
```

Nested updates apply at the outermost `EndUpdate` when `AutoApply=True`; otherwise call `Apply`. `OnAppearanceChanged` notifies after effective theme, palette or renderer-policy changes, including Windows theme changes. It may fire during loading. Frame-only and Inspector text-only changes do not trigger it. `ActiveDark` and `Supported` are read-only runtime properties.

`TDarkFeatures` contains `dfNativePopupMenus`, `dfNativeDialogs`, and `dfExplorerTreeGlyphs`. Dialog preferences apply to newly opened supported dialogs; native Windows-owned controls can still draw their own parts.

## Native controls

`NativeControls` accepts these independent families:

| Controls | Options |
| --- | --- |
| Buttons | `ncPushButtons`, `ncCheckBoxes`, `ncRadioButtons`, `ncGroupBoxes` |
| Inputs | `ncEditFields`, `ncComboBoxes`, `ncListBoxes`, `ncSpinButtons` |
| Views | `ncTreeViews`, `ncListViews`, `ncHeaders`, `ncScrollBarsOnly` |
| Bars and tabs | `ncToolBars`, `ncStatusBar`, `ncTabs` |

`ncButtons`, `ncInputs` and `ncScrollBars` retain their original grouped behavior for existing projects. `ExpandNativeControls` converts them to independent families. Clear legacy groups before editing their individual members in the Object Inspector. `PreferNative` and `DefaultNativeControls` remain legacy grouped presets; use `IndependentNativeControls` or `DefaultIndependentControls` for new custom sets. Windows handles input and scrolling in all modes.

- [Theme services](src/lazdarktheme.pas) fall back to Win32 drawing when a native dark style is unavailable. Accents and rounded toolbar highlights override native drawing for those parts.
- [Tabs](src/lazdarkpaint.pas) use custom drawing for vertical labels and the selected tab line. Disable the line to allow native horizontal tabs.
- [Trees, lists and grids](src/lazdarkcontrols.pas) regain their original colors when dark mode ends, unless the application changed them. LazDark cannot distinguish a color set explicitly to the temporary dark value.
- [Menus](src/lazdarkmenus.pas) use native dark popup rendering where eligible and preserve application draw handlers. The fallback draws standard items, separators, checks and arrows.
- [Scrollbars](src/lazdarknative.pas) use native dark themes where available, with UxTheme interception and a custom fallback.
- [Indicators](src/lazdarkpaint.pas) use cached glyphs and buffered painting on Windows 10.
- [Dialogs](src/lazdarkdialogpaint.pas) keep native icons, callbacks and return values. Task dialogs fall back to Windows drawing if LazDark cannot read the labels or theme. Windows handles the appearance of modern file and folder dialogs.

## Limitations

Use the stock Win32 widgetset. LazDark must load before LCL initialization and before any LCL timers start. Other widgetset replacements can conflict with it.

[Windows theme support](src/lazdarknative.pas) relies on undocumented UxTheme functions. Results vary by Windows build and visual style. Unsupported systems, high contrast and Windows 10 with compatibility disabled use the standard LCL appearance.

Custom controls, owner-drawn cells, icons, Shell extensions and third-party IDE panes may need their own dark colors. Font previews and color swatches keep their actual colors.

The [runtime](src/lazdark.pas) uses a message hook on the LCL main thread to detect popups and dialogs. It removes the hook when dark mode ends or the application exits.

## Showcase builds

After [building the runtime package](README.md#build-the-showcase), run these commands from the repository root.

```powershell
lazbuild --ws=win32 --build-mode=Native examples\showcase\showcase.lpi
lazbuild --ws=win32 --build-mode=Win32 examples\showcase\showcase.lpi
```

The [showcase](examples/showcase/showcase.lpr) maps `LAZDARK_NATIVE` and `LAZDARK_WIN32` to renderer preferences. The builds produce `showcase-native.exe` and `showcase-win32.exe`. Both support 32-bit and 64-bit targets.

## Tests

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

- [componentcheck](tests/componentcheck.lpr) checks form loading, designer isolation and GUI resource counts over 10,000 property updates.
- [runtimecheck](tests/runtimecheck.lpr) checks painting, handle recreation, focus, selection, scrolling and resource use across 50 mode changes. Exit code 77 means dark mode was unavailable or high contrast was active.
- `--dialogs` opens combo lists, a submenu and an information dialog. Run it on an interactive desktop. The pixel checks assume the standard Windows 11 icon and layout. `mixed` requests native styles except for tabs and inputs.

## Tested configurations

The earlier 0.1.0 development build passed both standard checks on Windows 11 build 26300 with Lazarus 5.0RC1 and FPC 3.2.2, targeting i386-win32 and x86_64-win64. Earlier builds also ran on Lazarus 4.0. The current rendering and settings changes have not been retested.

Windows 10, older Windows 11 builds, physical mixed-DPI displays, live high contrast changes, screen readers and full keyboard and right-to-left navigation still need testing.
