{ Copyright (c) 2026 Senecovian <senecovian@gmail.com> }
{ LGPL-2.1-or-later with the linking exception in LICENSE }
unit LazDarkNative;

{$mode objfpc}{$H+}

interface

{$IFDEF LCLWin32}

uses Windows, CommCtrl, Graphics;

type
  TWindowStyle = (wsExplorer, wsEdit, wsCombo, wsHeader, wsTab, wsProgress,
    wsListBox, wsTooltip, wsButton, wsIndicator, wsStatus, wsScrollBar, wsUpDown, wsToolBar);
  TWindowStyles = set of TWindowStyle;

var
  InstallSubclass: function(Wnd: HWND; Proc: SUBCLASSPROC; ID, Data: PtrUInt): BOOL; stdcall;
  QuerySubclass: function(Wnd: HWND; Proc: SUBCLASSPROC; ID: PtrUInt;
    out Data: PtrUInt): BOOL; stdcall;
  UninstallSubclass: function(Wnd: HWND; Proc: SUBCLASSPROC; ID: PtrUInt): BOOL; stdcall;
  NextSubclass: function(Wnd: HWND; Msg: UINT; W: WPARAM; L: LPARAM): LRESULT; stdcall;

function NativeAvailable: Boolean;
function IsWindows10: Boolean;
function VisualStylesActive: Boolean;
function SystemDark: Boolean;
function HighContrast: Boolean;
function NativeStyles: TWindowStyles;
procedure SetAppAppearance(Dark, FollowSystem, InContrast: Boolean; Preferred: TWindowStyles);
procedure ConfigureFrame(Corners: DWORD; Border, Caption, Text: TColor);
procedure SetCaptionDark(Wnd: HWND; Dark: Boolean);
procedure SetPopupBorder(Wnd: HWND; Dark: Boolean; Color: COLORREF);
procedure StyleWindow(Wnd: HWND; Style: TWindowStyle; Dark: Boolean);

{$ENDIF}

implementation

{$IFDEF LCLWin32}

uses UxTheme, LCLProc;

type
  TVersionNumbers = procedure(out Major, Minor, Build: DWORD); stdcall;
  { UxTheme uses C++ bool, not Win32 BOOL. Ordinal 135 changed ABI in 1903. }
  TAllowApp = function(Allow: Boolean): Boolean; stdcall;
  TPreferApp = function(Mode: LongInt): LongInt; stdcall;
  TAllowWindow = function(Wnd: HWND; Allow: Boolean): Boolean; stdcall;
  TRefresh = procedure; stdcall;
  TDwmAttribute = function(Wnd: HWND; Attr: DWORD; Data: Pointer;
    Size: DWORD): HRESULT; stdcall;

var
  Loaded, Supported, HasModernClasses: Boolean;
  ActiveStyles: TWindowStyles;
  BuildNumber: DWORD;
  ThemeModule, DwmModule, ControlsModule: HMODULE;
  AllowApp: TAllowApp;
  PreferApp: TPreferApp;
  AllowWindow: TAllowWindow;
  RefreshPolicy, FlushMenus: TRefresh;
  SetAttribute: TDwmAttribute;
  FrameConfigured: Boolean;
  CornerPreference: DWORD;
  FrameColors: array[34..36] of TColor;

function ReadNumber(Root: HKEY; Path, Name: PWideChar; Default: DWORD): DWORD;
var
  Key: HKEY;
  Value, Kind, Bytes: DWORD;
begin
  Result := Default;
  Key := 0;
  if RegOpenKeyExW(Root, Path, 0, KEY_QUERY_VALUE, Key) <> ERROR_SUCCESS then Exit;
  try
    Bytes := SizeOf(Value);
    if (RegQueryValueExW(Key, Name, nil, @Kind, @Value, @Bytes) = ERROR_SUCCESS)
      and (Kind = REG_DWORD) and (Bytes = SizeOf(Value)) then Result := Value;
  finally
    RegCloseKey(Key);
  end;
end;

function SystemDark: Boolean;
begin
  { ShouldAppsUseDarkMode also reflects our previous forced app preference. }
  Result := ReadNumber(HKEY_CURRENT_USER,
    'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize',
    'AppsUseLightTheme', 1) = 0;
end;

function HighContrast: Boolean;
var
  Info: THighContrast;
begin
  Info := Default(THighContrast);
  Info.cbSize := SizeOf(Info);
  Result := not SystemParametersInfoW(SPI_GETHIGHCONTRAST, Info.cbSize, @Info, 0)
    or (Info.dwFlags and HCF_HIGHCONTRASTON <> 0);
end;

procedure LoadSupport;
const
  System32Only = $800;
var
  Version: TVersionNumbers;
  Major, Minor: DWORD;
begin
  Loaded := True;
  Pointer(Version) := GetProcAddress(GetModuleHandleW('ntdll.dll'), 'RtlGetNtVersionNumbers');
  if not Assigned(Version) then Exit;
  Version(Major, Minor, BuildNumber);
  BuildNumber := BuildNumber and $0FFFFFFF;
  if (Major <> 10) or (Minor <> 0) then Exit;
  case BuildNumber of
    17763, 18362, 18363, 19041..19045, 22000, 22621..22631, 26100..29999: ;
    else Exit;
  end;

  { Without a common-controls v6 manifest the named subclass exports may
    not be available. Never put them into the executable's import table. }
  ControlsModule := LoadLibraryExW('comctl32.dll', 0, System32Only);
  if ControlsModule = 0 then Exit;
  Pointer(InstallSubclass) := GetProcAddress(ControlsModule, 'SetWindowSubclass');
  Pointer(QuerySubclass) := GetProcAddress(ControlsModule, 'GetWindowSubclass');
  Pointer(UninstallSubclass) := GetProcAddress(ControlsModule, 'RemoveWindowSubclass');
  Pointer(NextSubclass) := GetProcAddress(ControlsModule, 'DefSubclassProc');
  if not (Assigned(InstallSubclass) and Assigned(QuerySubclass) and
    Assigned(UninstallSubclass) and Assigned(NextSubclass)) then Exit;

  ThemeModule := LoadLibraryExW('uxtheme.dll', 0, System32Only);
  if ThemeModule = 0 then Exit;
  Pointer(AllowWindow) := GetProcAddress(ThemeModule, PAnsiChar(133));
  if BuildNumber = 17763 then
    Pointer(AllowApp) := GetProcAddress(ThemeModule, PAnsiChar(135))
  else
    Pointer(PreferApp) := GetProcAddress(ThemeModule, PAnsiChar(135));
  Pointer(RefreshPolicy) := GetProcAddress(ThemeModule, PAnsiChar(104));
  Pointer(FlushMenus) := GetProcAddress(ThemeModule, PAnsiChar(136));
  Supported := Assigned(AllowWindow) and (Assigned(AllowApp) or Assigned(PreferApp))
    and Assigned(SetWindowTheme) and Assigned(IsAppThemed);
  if not Supported then Exit;

  DwmModule := LoadLibraryExW('dwmapi.dll', 0, System32Only);
  if DwmModule <> 0 then
    Pointer(SetAttribute) := GetProcAddress(DwmModule, 'DwmSetWindowAttribute');
  { The expanded DarkTheme classes arrived via servicing on 24H2 and 25H2. }
  HasModernClasses := (BuildNumber > 26200) or
    (((BuildNumber = 26100) or (BuildNumber = 26200)) and
    (ReadNumber(HKEY_LOCAL_MACHINE, 'SOFTWARE\Microsoft\Windows NT\CurrentVersion',
      'UBR', 0) >= 6899));
end;

function NativeAvailable: Boolean;
begin
  if not Loaded then LoadSupport;
  Result := Supported;
end;

function IsWindows10: Boolean;
begin
  Result := NativeAvailable and (BuildNumber < 22000);
end;

function VisualStylesActive: Boolean;
begin
  { IsAppThemed may change during the lifetime of the process. }
  Result := NativeAvailable and IsAppThemed();
end;

function NativeStyles: TWindowStyles;
begin
  Result := ActiveStyles;
end;

function HasLightText(Name: PWideChar; Part: Integer): Boolean;
const
  TMT_TEXTCOLOR = 3803;
var
  Theme: HTHEME;
  Color: COLORREF;
begin
  Result := False;
  if not (Assigned(OpenThemeData) and Assigned(CloseThemeData) and
    Assigned(GetThemeColor)) then Exit;
  Theme := OpenThemeData(0, Name);
  if Theme = 0 then Exit;
  try
    Result := (GetThemeColor(Theme, Part, 1, TMT_TEXTCOLOR, Color) = S_OK)
      and (GetRValue(Color) >= 160) and (GetGValue(Color) >= 160) and (GetBValue(Color) >= 160);
  finally
    CloseThemeData(Theme);
  end;
end;

procedure SetAppAppearance(Dark, FollowSystem, InContrast: Boolean; Preferred: TWindowStyles);
const
  AllowDark = 1;
  ForceDark = 2;
  ForceLight = 3;
begin
  if not NativeAvailable then Exit;
  if Assigned(PreferApp) then
  begin
    if InContrast then PreferApp(0)
    else if FollowSystem then PreferApp(AllowDark)
    else if Dark then PreferApp(ForceDark)
    else PreferApp(ForceLight);
  end
  else AllowApp(Dark);
  if Assigned(RefreshPolicy) then RefreshPolicy();
  if Assigned(FlushMenus) then FlushMenus();
  { An unknown sub-app name can silently fall back to the light class. }
  ActiveStyles := [];
  if not Dark or not HasModernClasses or (Preferred = []) then Exit;
  if HasLightText('DarkMode_DarkTheme::Button', 2) then
    ActiveStyles := Preferred - [wsTab, wsStatus, wsToolBar, wsUpDown];
  if (wsUpDown in Preferred) and HasLightText('DarkMode_DarkTheme::Spin', 1) then
    Include(ActiveStyles, wsUpDown);
  if (wsToolBar in Preferred) and HasLightText('DarkMode_DarkTheme::Toolbar', 1) then
    Include(ActiveStyles, wsToolBar);
  if (wsTab in Preferred) and HasLightText('DarkMode_DarkTheme::Tab', 1) then
    Include(ActiveStyles, wsTab);
  if (wsStatus in Preferred) and HasLightText('DarkMode_DarkTheme::Status', 1) then
    Include(ActiveStyles, wsStatus);
end;

procedure ConfigureFrame(Corners: DWORD; Border, Caption, Text: TColor);
begin
  if BuildNumber < 22000 then Exit;
  FrameConfigured := True;
  CornerPreference := Corners;
  FrameColors[34] := Border;
  FrameColors[35] := Caption;
  FrameColors[36] := Text;
end;

procedure SetPopupBorder(Wnd: HWND; Dark: Boolean; Color: COLORREF);
const
  DWMWA_BORDER_COLOR = 34;
begin
  if (BuildNumber < 22000) or not Assigned(SetAttribute) then Exit;
  if not Dark then Color := DWORD($FFFFFFFF);
  SetAttribute(Wnd, DWMWA_BORDER_COLOR, @Color, SizeOf(Color));
end;

procedure SetCaptionDark(Wnd: HWND; Dark: Boolean);
const
  DWMWA_WINDOW_CORNER_PREFERENCE = 33;
  DWMWA_COLOR_DEFAULT = DWORD($FFFFFFFF);
var
  Value: BOOL;
  Attr, Setting: DWORD;
begin
  if not Supported then Exit;
  AllowWindow(Wnd, Dark);
  if not Assigned(SetAttribute) then Exit;
  Value := Dark;
  if BuildNumber < 19041 then Attr := 19 else Attr := 20;
  SetAttribute(Wnd, Attr, @Value, SizeOf(Value));
  if not FrameConfigured then Exit;
  if Dark then Setting := CornerPreference else Setting := 0;
  SetAttribute(Wnd, DWMWA_WINDOW_CORNER_PREFERENCE, @Setting, SizeOf(Setting));
  for Attr := Low(FrameColors) to High(FrameColors) do
  begin
    Setting := DWMWA_COLOR_DEFAULT;
    if Dark and (FrameColors[Attr] <> clDefault) then
      Setting := ColorToRGB(FrameColors[Attr]);
    SetAttribute(Wnd, Attr, @Setting, SizeOf(Setting));
  end;
end;

procedure StyleWindow(Wnd: HWND; Style: TWindowStyle; Dark: Boolean);
var
  Name: PWideChar;
begin
  if not Supported or (Wnd = 0) or
    (GetWindowThreadProcessId(Wnd, nil) <> GetCurrentThreadId) then Exit;
  AllowWindow(Wnd, Dark);
  Name := nil;
  if Dark then
  begin
    if (Style in ActiveStyles) and
      (SetWindowTheme(Wnd, 'DarkMode_DarkTheme', nil) = S_OK) then Exit;
    case Style of
      wsIndicator, wsListBox:
        begin
          { Classic buttons honor the parent's text color. List boxes use
            the system highlight pair instead of Explorer's white selection. }
          SetWindowTheme(Wnd, '', '');
          Exit;
        end;
      wsEdit, wsCombo: Name := 'DarkMode_CFD';
      wsHeader: Name := 'DarkMode_ItemsView';
      wsProgress: Name := 'DarkMode_CopyEngine';
      wsTab: Name := nil;
      else Name := 'DarkMode_Explorer';
    end;
  end;
  SetWindowTheme(Wnd, Name, nil);
end;

procedure ReleaseSupport;
begin
  if DwmModule <> 0 then FreeLibrary(DwmModule);
  if ThemeModule <> 0 then FreeLibrary(ThemeModule);
  if ControlsModule <> 0 then FreeLibrary(ControlsModule);
end;

initialization
  { With Interfaces first the application can outlive this unit's finalization. }
  RegisterInterfaceFinalizationHandler(@ReleaseSupport);
{$ENDIF}

end.
