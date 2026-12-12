{ Copyright (c) 2026 Senecovian <senecovian@gmail.com> }
{ LGPL-2.1-or-later with the linking exception in LICENSE }
unit LazDark;

{$mode objfpc}{$H+}
{$if not defined(Windows) or not defined(LCLWin32)}
  {$fatal LazDark requires the Lazarus Win32 widgetset on Windows}
{$endif}
{$if FPC_FULLVERSION < 30202}
  {$fatal LazDark requires Free Pascal 3.2.2 or newer}
{$endif}

interface

uses LazUTF8, InterfaceBase, Graphics;

type
  TDarkMode = (dmSystem, dmLight, dmDark);
  TDarkCorners = (dcSystem, dcSquare, dcRound, dcRoundSmall);

  { Select native rendering by control family independently of light/dark mode. }
  TNativeControl = (ncButtons, ncInputs, ncHeaders, ncTabs, ncStatusBar,
    ncScrollBars, ncSpinButtons);
  TNativeControls = set of TNativeControl;

  TDarkOption = (doTabAccent, doEditAccent, doRoundedTools, doFlatBevels, doOriginalColors,
    doHideMenuDivider);
  TDarkOptions = set of TDarkOption;

const
  PreferWin32 = [];
  PreferNative = [Low(TNativeControl)..High(TNativeControl)];
  DefaultNativeControls = [ncButtons, ncInputs, ncHeaders, ncTabs, ncStatusBar, ncScrollBars];
  WindowsOptions = [doTabAccent];
  ClassicOptions: TDarkOptions = [doTabAccent, doEditAccent, doRoundedTools,
    doFlatBevels, doOriginalColors];

procedure Initialize(Mode: TDarkMode = dmSystem;
  NativeControls: TNativeControls = DefaultNativeControls;
  Options: TDarkOptions = WindowsOptions);
procedure SetMode(Mode: TDarkMode);
procedure SetVisualOptions(Options: TDarkOptions);
function GetVisualOptions: TDarkOptions;
function GetMode: TDarkMode;
function IsDark: Boolean;
function IsSupported: Boolean;
procedure SetDarkFrame(Corners: TDarkCorners; Border: TColor = clDefault;
  Caption: TColor = clDefault; Text: TColor = clDefault);

implementation

uses Windows, SysUtils, Classes, LCLType, Themes, Forms, Controls, ComCtrls, Win32Int, Win32Def,
  LazVersion, LCLResCache, LazDarkNative, LazDarkTheme, LazDarkControls, LazDarkEdges;

{$if laz_major < 4}
  {$fatal LazDark requires Lazarus 4.0 or newer}
{$endif}

type
  TDarkWidgetSet = class(TWin32WidgetSet)
  protected
    function CreateThemeServices: TThemeServices; override;
  public
    procedure AppInit(var ScreenInfo: TScreenInfo); override;
    function GetSysColor(NIndex: Integer): DWORD; override;
    function GetSysColorBrush(NIndex: Integer): HBRUSH; override;
    function DeleteObject(GDIObject: HGDIOBJ): Boolean; override;
    function Polygon(DC: HDC; Points: PPoint; NumPts: Integer; Winding: Boolean): Boolean; override;
    function FrameRect(DC: HDC; const ARect: TRect; hBr: HBRUSH): Integer; override;
    function DrawEdge(DC: HDC; var Rect: TRect; Edge, GrfFlags: Cardinal): Boolean; override;
    function SetProp(Handle: HWND; Str: PChar; Data: Pointer): Boolean; override;
    function RemoveProp(Handle: HWND; Str: PChar): THandle; override;
  end;

var
  Requested: TDarkMode;
  Preferences: TNativeControls = DefaultNativeControls;
  RequestedOptions: TDarkOptions = WindowsOptions;
  ActiveOptions: TDarkOptions = WindowsOptions;
  Started, Updating, Pending, OwnsInterface: Boolean;

function GetMode: TDarkMode;
begin
  Result := Requested;
end;

function IsDark: Boolean;
begin
  Result := DarkActive;
end;

function IsSupported: Boolean;
begin
  Result := (WidgetSet is TDarkWidgetSet) and VisualStylesActive;
end;

function GetVisualOptions: TDarkOptions;
begin
  Result := ActiveOptions;
end;

function PreferredStyles: TWindowStyles;
const
  Styles: array[TNativeControl] of TWindowStyles = (
    [wsButton, wsIndicator, wsToolBar], [wsEdit, wsCombo, wsListBox], [wsHeader],
    [wsTab], [wsStatus], [wsScrollBar], [wsUpDown]);
var
  Group: TNativeControl;
begin
  Result := [];
  for Group in Preferences do Result := Result + Styles[Group];
  { Explicit visual choices only override the necessary Windows parts. }
  if doTabAccent in ActiveOptions then Exclude(Result, wsTab);
  if doEditAccent in ActiveOptions then Exclude(Result, wsEdit);
  if doRoundedTools in ActiveOptions then Exclude(Result, wsToolBar);
end;

procedure RefreshSystemBrushes;
var
  Key: LCLType.TLogBrush;
  Entry: TBlockResourceCacheDescriptor;
  Index: Integer;
  Color: DWORD;
begin
  { LCL keys solid system brushes by the unresolved TColor. Bulk Clear can
    rebalance the cache tree while it is being traversed. Evict only the
    borrowed system handles whose palette changed, leaving RGB brushes intact. }
  FillChar(Key, SizeOf(Key), 0);
  Key.lbStyle := BS_SOLID;
  BrushResourceCache.Lock;
  try
    for Index := 0 to COLOR_FORM do
      if DarkColor(Index, Color) then
      begin
        Key.lbColor := SYS_COLOR_BASE or DWORD(Index);
        Entry := BrushResourceCache.FindDescriptor(@Key);
        if Entry = nil then Continue;
        { Detach an idle item from the cache's unused list before eviction. }
        if Entry.Item.ReferenceCount = 0 then Entry.Item.IncreaseRefCount;
        Entry.Item.Free;
      end;
  finally
    BrushResourceCache.Unlock;
  end;
  {$if laz_major >= 5}
  Graphics.UpdateHandleObjects(False);
  {$else}
  Graphics.UpdateHandleObjects;
  {$endif}
end;

procedure UpdateAppearance;
var
  Accessible, Dark: Boolean;
  Previous: TWindowStyles;
  PreviousOptions: TDarkOptions;
  Mode: TDarkMode;
begin
  if not Started or not NativeAvailable then Exit;
  if Updating then
  begin
    Pending := True;
    Exit;
  end;
  Updating := True;
  try
    repeat
      Pending := False;
      Mode := Requested;
      Accessible := HighContrast or not VisualStylesActive;
      Dark := not Accessible and ((Mode = dmDark) or
        ((Mode = dmSystem) and SystemDark));
      Previous := NativeStyles;
      PreviousOptions := ActiveOptions;
      ActiveOptions := RequestedOptions;
      SelectColors(doOriginalColors in ActiveOptions);
      SetAppAppearance(Dark, Mode = dmSystem, Accessible, PreferredStyles);
      if (Dark = DarkActive) and (Previous = NativeStyles) and
        (not Dark or (PreviousOptions = ActiveOptions)) then Continue;
      DarkActive := Dark;
      ThemeServices.UpdateThemes;
      RefreshSystemBrushes;
      RefreshWindows;
      ThemeServices.IntfDoOnThemeChange;
    until not Pending;
  finally
    Updating := False;
  end;
end;

procedure CheckThread;
begin
  if GetCurrentThreadId <> MainThreadID then
    raise EInvalidOperation.Create('LazDark must run on the LCL main thread');
  if not (WidgetSet is TDarkWidgetSet) then
    raise EInvalidOperation.Create('LazDark requires the standard Win32 widgetset before Application.Initialize');
end;

procedure SetDarkFrame(Corners: TDarkCorners; Border, Caption, Text: TColor);
var
  I: Integer;
  Form: TCustomForm;
begin
  CheckThread;
  if not NativeAvailable then Exit;
  ConfigureFrame(Ord(Corners), Border, Caption, Text);
  if not DarkActive then Exit;
  for I := 0 to Screen.CustomFormCount - 1 do
  begin
    Form := Screen.CustomForms[I];
    if Form.HandleAllocated then SetCaptionDark(Form.Handle, True);
  end;
end;

procedure Initialize(Mode: TDarkMode; NativeControls: TNativeControls;
  Options: TDarkOptions);
begin
  CheckThread;
  Preferences := NativeControls;
  RequestedOptions := Options;
  Requested := Mode;
  Started := True;
  UpdateAppearance;
end;

procedure SetMode(Mode: TDarkMode);
begin
  Initialize(Mode, Preferences, RequestedOptions);
end;

procedure SetVisualOptions(Options: TDarkOptions);
begin
  Initialize(Requested, Preferences, Options);
end;

function TDarkWidgetSet.CreateThemeServices: TThemeServices;
begin
  Result := TDarkThemeServices.Create;
end;

procedure TDarkWidgetSet.AppInit(var ScreenInfo: TScreenInfo);
begin
  inherited;
  if NativeAvailable then ObserveApplication(GetAppHandle, @UpdateAppearance);
end;

function TDarkWidgetSet.GetSysColor(NIndex: Integer): DWORD;
begin
  if DarkActive and DarkColor(NIndex, Result) then Exit;
  Result := inherited;
end;

function TDarkWidgetSet.GetSysColorBrush(NIndex: Integer): HBRUSH;
begin
  if DarkActive then
  begin
    Result := DarkBrush(NIndex);
    if Result <> 0 then Exit;
  end;
  Result := inherited;
end;

function DesignerCanvas(DC: HDC): TCanvas;
begin
  Result := nil;
  if not DarkActive or (PaintingDesignerControl = nil) then Exit;
  Result := PaintingDesignerControl.Canvas;
  if not Result.HandleAllocated or (Result.Handle <> DC) then Result := nil;
end;

function TDarkWidgetSet.FrameRect(DC: HDC; const ARect: TRect; hBr: HBRUSH): Integer;
var
  Canvas: TCanvas;
begin
  { TToolBar.Paint sets a red pen in the designer, but FrameRect actually
    uses the default white brush. Replace only the full design outline. }
  if PaintingDesignerControl is TToolBar then
  begin
    Canvas := DesignerCanvas(DC);
    if Assigned(Canvas) and (Canvas.Pen.Color = clRed) and
      EqualRect(ARect, PaintingDesignerControl.ClientRect) then
      hBr := DarkBrush(COLOR_BTNSHADOW);
  end;
  Result := inherited FrameRect(DC, ARect, hBr);
end;

function TDarkWidgetSet.Polygon(DC: HDC; Points: PPoint; NumPts: Integer; Winding: Boolean): Boolean;
var
  Saved: Integer;
  Canvas: TCanvas;
begin
  { MenuEditor.DrawChevron hardcodes a closed black triangle for unselected
    submenus. Keep its DPI-scaled path and the selected item's own colors. }
  if (PaintingDesignerControl = nil) or (PaintingDesignerControl is TToolBar) then Exit(inherited);
  Canvas := DesignerCanvas(DC);
  if Assigned(Canvas) and (NumPts = 4) and (Points <> nil) and
    (Points[0].X = Points[2].X) and (Points[1].X > Points[0].X) and
    (Points[0].Y < Points[1].Y) and (Points[1].Y < Points[2].Y) and
    (Points[3].X = Points[0].X) and (Points[3].Y = Points[0].Y) and
    (Canvas.Pen.Color = clBlack) and (Canvas.Brush.Color = clBlack) then
  begin
    Saved := SaveDC(DC);
    if Saved <> 0 then
    try
      SelectObject(DC, GetStockObject(19)); // DC_PEN
      SelectObject(DC, GetStockObject(18)); // DC_BRUSH
      SetDCPenColor(DC, ItemText);
      SetDCBrushColor(DC, ItemText);
      Exit(inherited Polygon(DC, Points, NumPts, Winding));
    finally
      RestoreDC(DC, Saved);
    end;
  end;
  Result := inherited Polygon(DC, Points, NumPts, Winding);
end;

function TDarkWidgetSet.DeleteObject(GDIObject: HGDIOBJ): Boolean;
begin
  { TBrushHandleCache attempts to delete borrowed system brushes on eviction. }
  Result := OwnsBrush(GDIObject) or inherited;
end;

function TDarkWidgetSet.DrawEdge(DC: HDC; var Rect: TRect; Edge, GrfFlags: Cardinal): Boolean;
begin
  { TCanvas.Frame3D requests BF_ADJUST on every pass of a bevel. }
  if not DarkActive or (GrfFlags and not Cardinal(BF_RECT or BF_ADJUST or BF_MIDDLE) <> 0)
    then Exit(inherited);
  PaintBevel(DC, Rect, Edge, GrfFlags);
  Result := True;
end;

function TDarkWidgetSet.SetProp(Handle: HWND; Str: PChar; Data: Pointer): Boolean;
begin
  Result := inherited;
  { TWinControl.InitializeWnd publishes this property after assigning Handle.
    This also covers controls created after startup and RecreateWnd. }
  if Result and (PtrUInt(Str) > $FFFF) and (StrComp(Str, 'WinControl') = 0)
    and (Data <> nil) and NativeAvailable then AttachControl(Handle, TWinControl(Data));
end;

function TDarkWidgetSet.RemoveProp(Handle: HWND; Str: PChar): THandle;
begin
  if (PtrUInt(Str) > $FFFF) and (StrComp(Str, 'WinControl') = 0) then
    DetachControl(Handle);
  Result := inherited;
end;

procedure InstallWidgetSet;
begin
  if WidgetSet = nil then
  begin
    CreateWidgetset(TDarkWidgetSet);
    OwnsInterface := True;
    Exit;
  end;

  { Stock Lazarus projects and the IDE load Interfaces first. Its LCL
    initialization handlers have already run. Replace only the pristine
    Win32 object before AppInit, leaving application lifetime to Interfaces.
    Never displace another package's widgetset or an initialized instance. }
  {$push}{$warn 5044 off} // AppHandle is deliberately Win32-specific.
  if (WidgetSet.ClassType <> TWin32WidgetSet) or ScreenInfo.Initialized or
    (WidgetSet.AppHandle <> 0) or (FTimerData.Count <> 0) then Exit;
  {$pop}
  { Win32 stores its timer list globally. The old instance must release it
    before the new constructor creates a list. }
  FreeAndNil(WidgetSet);
  WidgetSet := TDarkWidgetSet.Create;
end;

initialization
  InstallWidgetSet;

finalization
  if WidgetSet is TDarkWidgetSet then
  begin
    Started := False;
    StopObserving;
    if OwnsInterface then FreeWidgetSet;
  end;
end.
