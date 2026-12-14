{ Copyright (c) 2026 Senecovian <senecovian@gmail.com> }
{ LGPL-2.1-or-later with the linking exception in LICENSE }
unit LazDark;

{$mode objfpc}{$H+}
{$IFDEF LCLWin32}
{$if FPC_FULLVERSION < 30202}
  {$fatal LazDark requires Free Pascal 3.2.2 or newer}
{$endif}
{$ENDIF}

interface

uses
  {$IFDEF LCLWin32}
  LazUTF8, InterfaceBase,
  {$ENDIF}
  Classes, Graphics;

type
  TDarkMode = (dmSystem, dmLight, dmDark);
  TDarkCorners = (dcSystem, dcSquare, dcRound, dcRoundSmall);

  { Select native rendering by control family independently of light/dark mode. }
  TNativeControl = (ncButtons, ncInputs, ncHeaders, ncTabs, ncStatusBar,
    ncScrollBars, ncSpinButtons, ncPushButtons, ncEditFields, ncScrollBarsOnly,
    ncCheckBoxes, ncRadioButtons, ncGroupBoxes, ncToolBars, ncComboBoxes,
    ncListBoxes, ncTreeViews, ncListViews);
  TNativeControls = set of TNativeControl;
  TDarkFeature = (dfNativePopupMenus, dfNativeDialogs, dfExplorerTreeGlyphs);
  TDarkFeatures = set of TDarkFeature;

  TDarkOption = (doTabAccent, doEditAccent, doRoundedTools, doFlatBevels, doOriginalColors,
    doHideMenuDivider, doMatchMenuBar, doNoStatusBarFill, doBoldCheckBoxMark);
  TDarkOptions = set of TDarkOption;

const
  PreferWin32 = [];
  PreferNative = [ncButtons, ncInputs, ncHeaders, ncTabs, ncStatusBar, ncScrollBars, ncSpinButtons];
  DefaultNativeControls = PreferNative - [ncSpinButtons];
  IndependentNativeControls = [ncHeaders, ncTabs, ncStatusBar, ncSpinButtons,
    ncPushButtons, ncEditFields, ncScrollBarsOnly, ncCheckBoxes, ncRadioButtons,
    ncGroupBoxes, ncToolBars, ncComboBoxes, ncListBoxes, ncTreeViews, ncListViews];
  DefaultIndependentControls = IndependentNativeControls - [ncSpinButtons];
  DefaultDarkFeatures = [Low(TDarkFeature)..High(TDarkFeature)];
  WindowsOptions = [doTabAccent, doHideMenuDivider];
  ClassicOptions: TDarkOptions = [doTabAccent, doEditAccent, doRoundedTools,
    doFlatBevels, doOriginalColors];

procedure Initialize(Mode: TDarkMode = dmSystem;
  NativeControls: TNativeControls = DefaultNativeControls;
  Options: TDarkOptions = WindowsOptions; Windows10Compatibility: Boolean = True;
  Features: TDarkFeatures = DefaultDarkFeatures);
function ExpandNativeControls(Controls: TNativeControls): TNativeControls;
procedure SetDarkFeatures(Features: TDarkFeatures);
function GetDarkFeatures: TDarkFeatures;
procedure AddAppearanceListener(Handler: TNotifyEvent);
procedure RemoveAppearanceListener(Handler: TNotifyEvent);
procedure SetMode(Mode: TDarkMode);
procedure SetVisualOptions(Options: TDarkOptions);
procedure SetTealInspectorText(Value: Boolean);
function GetVisualOptions: TDarkOptions;
function GetMode: TDarkMode;
function IsDark: Boolean;
function IsSupported: Boolean;
procedure SetDarkFrame(Corners: TDarkCorners; Border: TColor = clDefault;
  Caption: TColor = clDefault; Text: TColor = clDefault);

implementation

{$IFDEF LCLWin32}

uses Windows, SysUtils, LCLType, Themes, Forms, Controls, ComCtrls, Win32Int, Win32Def,
  LazVersion, LCLResCache, AVL_Tree, LazDarkNative, LazDarkTheme, LazDarkControls, LazDarkEdges;

{$ENDIF}

function ExpandNativeControls(Controls: TNativeControls): TNativeControls;
begin
  Result := Controls * IndependentNativeControls;
  if ncButtons in Controls then
    Result := Result + [ncPushButtons, ncCheckBoxes, ncRadioButtons, ncGroupBoxes, ncToolBars];
  if ncInputs in Controls then
    Result := Result + [ncEditFields, ncComboBoxes, ncListBoxes];
  if ncScrollBars in Controls then
    Result := Result + [ncScrollBarsOnly, ncTreeViews, ncListViews];
end;

{$IFDEF LCLWin32}

{$if laz_major < 4}
  {$fatal LazDark requires Lazarus 4.0 or newer}
{$endif}

type
  TPenCacheAccess = class(TPenHandleCache)
    procedure RefreshColors;
  end;

  TAppearanceListeners = array of TNotifyEvent;

  TSystemPen = record
    Original, Replacement: HPEN;
    Color: COLORREF;
    Active: Boolean;
  end;

  TDarkWidgetSet = class(TWin32WidgetSet)
  protected
    function CreateThemeServices: TThemeServices; override;
  public
    procedure AppInit(var ScreenInfo: TScreenInfo); override;
    function GetSysColor(NIndex: Integer): DWORD; override;
    function GetSysColorBrush(NIndex: Integer): HBRUSH; override;
    function SetTextColor(DC: HDC; Color: TColorRef): TColorRef; override;
    function SelectObject(DC: HDC; GDIObj: HGDIOBJ): HGDIOBJ; override;
    function DeleteObject(GDIObject: HGDIOBJ): Boolean; override;
    function Polygon(DC: HDC; Points: PPoint; NumPts: Integer; Winding: Boolean): Boolean; override;
    function FrameRect(DC: HDC; const ARect: TRect; hBr: HBRUSH): Integer; override;
    procedure DrawGrid(DC: HDC; const R: TRect; DX, DY: Integer); override;
    function DrawEdge(DC: HDC; var Rect: TRect; Edge, GrfFlags: Cardinal): Boolean; override;
    function SetProp(Handle: HWND; Str: PChar; Data: Pointer): Boolean; override;
    function RemoveProp(Handle: HWND; Str: PChar): THandle; override;
  end;

var
  Requested: TDarkMode;
  Preferences: TNativeControls = DefaultNativeControls;
  LegacyEnabled: Boolean = True;
  RequestedOptions: TDarkOptions = WindowsOptions;
  ActiveOptions: TDarkOptions = WindowsOptions;
  RequestedFeatures: TDarkFeatures = DefaultDarkFeatures;
  ActiveFeatures: TDarkFeatures = DefaultDarkFeatures;
  AppearanceListeners: TAppearanceListeners;
  Started, Updating, Pending, OwnsInterface: Boolean;
  SystemPens: array of TSystemPen;
  { Low-byte filters keep unrelated GDI selections out of the cache lock.
    Always compare the full handle before substituting a pen. }
  OriginalKeys, ReplacementKeys: set of Byte;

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

function GetDarkFeatures: TDarkFeatures;
begin
  Result := ActiveFeatures;
end;

function SameListener(A, B: TNotifyEvent): Boolean;
begin
  Result := (TMethod(A).Code = TMethod(B).Code) and
    (TMethod(A).Data = TMethod(B).Data);
end;

function ListenerIndex(Handler: TNotifyEvent): Integer;
var
  I: Integer;
begin
  for I := 0 to High(AppearanceListeners) do
    if SameListener(AppearanceListeners[I], Handler) then Exit(I);
  Result := -1;
end;

procedure AddAppearanceListener(Handler: TNotifyEvent);
begin
  if not Assigned(Handler) or (ListenerIndex(Handler) >= 0) then Exit;
  SetLength(AppearanceListeners, Length(AppearanceListeners) + 1);
  AppearanceListeners[High(AppearanceListeners)] := Handler;
end;

procedure RemoveAppearanceListener(Handler: TNotifyEvent);
var
  I, J: Integer;
begin
  I := ListenerIndex(Handler);
  if I < 0 then Exit;
  for J := I to High(AppearanceListeners) - 1 do
    AppearanceListeners[J] := AppearanceListeners[J + 1];
  SetLength(AppearanceListeners, Length(AppearanceListeners) - 1);
end;

procedure NotifyAppearanceListeners;
var
  Snapshot: TAppearanceListeners;
  Handler: TNotifyEvent;
begin
  Snapshot := Copy(AppearanceListeners, 0, Length(AppearanceListeners));
  for Handler in Snapshot do
    if ListenerIndex(Handler) >= 0 then Handler(nil);
end;

function PreferredStyles: TWindowStyles;
const
  Styles: array[TNativeControl] of TWindowStyles = (
    [], [], [wsHeader], [wsTab], [wsStatus], [], [wsUpDown],
    [wsButton], [wsEdit], [wsScrollBar], [wsIndicator], [wsRadio], [wsGroupBox],
    [wsToolBar], [wsCombo], [wsListBox], [wsTreeView], [wsListView]);
var
  Group: TNativeControl;
begin
  Result := [];
  for Group in ExpandNativeControls(Preferences) do Result := Result + Styles[Group];
  { Explicit visual choices only override the necessary Windows parts. }
  if doTabAccent in ActiveOptions then Exclude(Result, wsTab);
  if doEditAccent in ActiveOptions then Exclude(Result, wsEdit);
  if doRoundedTools in ActiveOptions then Exclude(Result, wsToolBar);
end;

procedure ReleaseSystemPens;
var
  I: Integer;
begin
  OriginalKeys := [];
  ReplacementKeys := [];
  for I := 0 to High(SystemPens) do Windows.DeleteObject(SystemPens[I].Replacement);
  SystemPens := nil;
end;

function RecolorPen(Desc: TPenHandleCacheDescriptor; Color: COLORREF): HPEN;
var
  Brush: Windows.TLogBrush;
  Pattern: PDWORD;
begin
  with Desc.ExtPen do
  begin
    if (elpPenStyle and PS_STYLE_MASK = elpPenStyle) and (elpPenStyle <> PS_USERSTYLE) then
      Exit(Windows.CreatePen(elpPenStyle, elpWidth, Color));
    Brush.lbColor := Color;
    Brush.lbStyle := elpBrushStyle;
    Brush.lbHatch := elpHatch;
    Pattern := nil;
    if Length(Desc.Pattern) > 0 then Pattern := @Desc.Pattern[0];
    Result := Windows.ExtCreatePen(elpPenStyle, elpWidth, Brush, Length(Desc.Pattern), Pattern);
  end;
end;

procedure TPenCacheAccess.RefreshColors;
var
  Node: TAVLTreeNode;
  Desc: TPenHandleCacheDescriptor;
  Info: Windows.TLogPen;
  Color: COLORREF;
  Pen: HPEN;
  I, N, Index: Integer;
begin
  { LCL keys pens by TColor but Win32 stores the RGB from creation time.
    Never free a cache item still referenced by a TPen. Keep the LCL cache
    intact and substitute only stale system pens at selection time. }
  Lock;
  try
    { A saved DC can still contain an earlier replacement. Keep its reverse
      mapping until LCL releases the original and reuse it on the next switch. }
    OriginalKeys := [];
    ReplacementKeys := [];
    for I := 0 to High(SystemPens) do
    begin
      SystemPens[I].Active := False;
      Include(OriginalKeys, Byte(SystemPens[I].Original));
      Include(ReplacementKeys, Byte(SystemPens[I].Replacement));
    end;
    Node := FDescriptors.FindLowest;
    while Node <> nil do
    begin
      Desc := TPenHandleCacheDescriptor(Node.Data);
      Node := FDescriptors.FindSuccessor(Node);
      if Desc.ExtPen.elpPenStyle and PS_STYLE_MASK = PS_NULL then Continue;
      Index := SysColorToSysColorIndex(TColor(Desc.ExtPen.elpColor));
      if (Index < 0) or not DarkColor(Index, Color) then Continue;
      if not DarkActive then Color := ColorToRGB(TColor(Desc.ExtPen.elpColor));
      if (Windows.GetObject(Desc.Item.Handle, SizeOf(Info), @Info) = SizeOf(Info)) and
        (Info.lopnColor = Color) then Continue;
      N := Length(SystemPens);
      for I := 0 to High(SystemPens) do
        if (SystemPens[I].Original = Desc.Item.Handle) and (SystemPens[I].Color = Color) then
        begin
          N := I;
          Break;
        end;
      if N < Length(SystemPens) then
      begin
        SystemPens[N].Active := True;
        Continue;
      end;
      Pen := RecolorPen(Desc, Color);
      if Pen = 0 then Continue;
      SetLength(SystemPens, N + 1);
      SystemPens[N].Original := Desc.Item.Handle;
      SystemPens[N].Replacement := Pen;
      SystemPens[N].Color := Color;
      SystemPens[N].Active := True;
      Include(OriginalKeys, Byte(Desc.Item.Handle));
      Include(ReplacementKeys, Byte(Pen));
    end;
  finally
    Unlock;
  end;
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
  Accessible, Dark, PaletteChanged, LegacyDisabled: Boolean;
  Previous: TWindowStyles;
  PreviousPolicy: PtrUInt;
  PreviousOptions: TDarkOptions;
  PreviousFeatures: TDarkFeatures;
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
      LegacyDisabled := IsWindows10 and not LegacyEnabled;
      Dark := not Accessible and not LegacyDisabled and ((Mode = dmDark) or
        ((Mode = dmSystem) and SystemDark));
      Previous := NativeStyles;
      PreviousPolicy := NativePolicyRevision;
      PreviousOptions := ActiveOptions;
      PreviousFeatures := ActiveFeatures;
      ActiveOptions := RequestedOptions;
      ActiveFeatures := RequestedFeatures;
      SelectColors(doOriginalColors in ActiveOptions);
      SetAppAppearance(Dark, (Mode = dmSystem) and not LegacyDisabled, Accessible,
        PreferredStyles, dfNativePopupMenus in ActiveFeatures);
      if (Dark = DarkActive) and (Previous = NativeStyles) and
        (PreviousPolicy = NativePolicyRevision) and
        (not Dark or ((PreviousOptions = ActiveOptions) and
        (PreviousFeatures = ActiveFeatures))) then Continue;
      PaletteChanged := (Dark <> DarkActive) or
        ((doMatchMenuBar in PreviousOptions) <> (doMatchMenuBar in ActiveOptions)) or
        ((doOriginalColors in PreviousOptions) <> (doOriginalColors in ActiveOptions));
      DarkActive := Dark;
      ThemeServices.UpdateThemes;
      if PaletteChanged then TPenCacheAccess(PenResourceCache).RefreshColors;
      RefreshSystemBrushes;
      RefreshWindows;
      ThemeServices.IntfDoOnThemeChange;
      NotifyAppearanceListeners;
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
  Options: TDarkOptions; Windows10Compatibility: Boolean; Features: TDarkFeatures);
begin
  CheckThread;
  Preferences := NativeControls;
  LegacyEnabled := Windows10Compatibility;
  RequestedOptions := Options;
  RequestedFeatures := Features;
  Requested := Mode;
  Started := True;
  UpdateAppearance;
end;

procedure SetMode(Mode: TDarkMode);
begin
  Initialize(Mode, Preferences, RequestedOptions, LegacyEnabled, RequestedFeatures);
end;

procedure SetVisualOptions(Options: TDarkOptions);
begin
  Initialize(Requested, Preferences, Options, LegacyEnabled, RequestedFeatures);
end;

procedure SetDarkFeatures(Features: TDarkFeatures);
begin
  Initialize(Requested, Preferences, RequestedOptions, LegacyEnabled, Features);
end;

procedure SetTealInspectorText(Value: Boolean);
begin
  CheckThread;
  if TealInspectorText = Value then Exit;
  TealInspectorText := Value;
  if DarkActive then RefreshWindows;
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

function TDarkWidgetSet.SetTextColor(DC: HDC; Color: TColorRef): TColorRef;
var
  GridCanvas: TCanvas;
begin
  if DarkActive and TealInspectorText and (Color = clMaroon) and (PaintingInspector <> nil) then
  begin
    GridCanvas := PaintingInspector.Canvas;
    if GridCanvas.HandleAllocated and (GridCanvas.Handle = DC) then
      Color := InspectorTextColor(Color, ColorToRGB(GridCanvas.Brush.Color));
  end;
  Result := inherited SetTextColor(DC, Color);
end;

function DesignerCanvas(DC: HDC): TCanvas;
begin
  Result := nil;
  if not DarkActive or (PaintingDesignerControl = nil) then Exit;
  Result := PaintingDesignerControl.Canvas;
  if not Result.HandleAllocated or (Result.Handle <> DC) then Result := nil;
end;

procedure TDarkWidgetSet.DrawGrid(DC: HDC; const R: TRect; DX, DY: Integer);
var
  Info: Windows.TLogPen;
  GridPen, OldPen: HPEN;
begin
  { The IDE defaults to black dots. Respect other designer grid colors. }
  if not LightDesignerGrid or not DarkActive or
    (Windows.GetObject(GetCurrentObject(DC, OBJ_PEN), SizeOf(Info), @Info) <> SizeOf(Info)) or
    (Info.lopnColor <> 0) then
  begin
    inherited;
    Exit;
  end;
  GridPen := Windows.CreatePen(PS_SOLID, 1, $585858);
  if GridPen = 0 then
  begin
    inherited;
    Exit;
  end;
  OldPen := Windows.SelectObject(DC, GridPen);
  try
    inherited;
  finally
    if OldPen <> 0 then Windows.SelectObject(DC, OldPen);
    Windows.DeleteObject(GridPen);
  end;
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

function MapPen(Handle: HPEN; Reverse: Boolean): HPEN;
var
  I: Integer;
begin
  Result := Handle;
  PenResourceCache.Lock;
  try
    for I := 0 to High(SystemPens) do
      if Reverse then
      begin
        if SystemPens[I].Replacement = Handle then Exit(SystemPens[I].Original);
      end
      else if SystemPens[I].Active and (SystemPens[I].Original = Handle) then
        Exit(SystemPens[I].Replacement);
  finally
    PenResourceCache.Unlock;
  end;
end;

function TDarkWidgetSet.SelectObject(DC: HDC; GDIObj: HGDIOBJ): HGDIOBJ;
begin
  if Byte(GDIObj) in OriginalKeys then GDIObj := MapPen(GDIObj, False);
  Result := inherited SelectObject(DC, GDIObj);
  { Callers save and restore the original LCL handle. }
  if Byte(Result) in ReplacementKeys then Result := MapPen(Result, True);
end;

function TDarkWidgetSet.DeleteObject(GDIObject: HGDIOBJ): Boolean;
var
  I: Integer;
begin
  if Byte(GDIObject) in OriginalKeys then
  begin
    PenResourceCache.Lock;
    try
      for I := High(SystemPens) downto 0 do
        if SystemPens[I].Original = GDIObject then
        begin
          Windows.DeleteObject(SystemPens[I].Replacement);
          SystemPens[I] := SystemPens[High(SystemPens)];
          SetLength(SystemPens, High(SystemPens));
        end;
    finally
      PenResourceCache.Unlock;
    end;
  end;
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
    ReleaseSystemPens;
    if OwnsInterface then FreeWidgetSet;
  end;

{$ELSE}

var
  Requested: TDarkMode;
  RequestedOptions: TDarkOptions = WindowsOptions;
  RequestedFeatures: TDarkFeatures = DefaultDarkFeatures;

procedure Initialize(Mode: TDarkMode; NativeControls: TNativeControls;
  Options: TDarkOptions; Windows10Compatibility: Boolean; Features: TDarkFeatures);
begin
  Requested := Mode;
  RequestedOptions := Options;
  RequestedFeatures := Features;
end;

procedure SetDarkFeatures(Features: TDarkFeatures);
begin
  RequestedFeatures := Features;
end;

function GetDarkFeatures: TDarkFeatures;
begin
  Result := RequestedFeatures;
end;

procedure AddAppearanceListener(Handler: TNotifyEvent);
begin
end;

procedure RemoveAppearanceListener(Handler: TNotifyEvent);
begin
end;

procedure SetMode(Mode: TDarkMode);
begin
  Requested := Mode;
end;

procedure SetVisualOptions(Options: TDarkOptions);
begin
  RequestedOptions := Options;
end;

procedure SetTealInspectorText(Value: Boolean);
begin
end;

function GetVisualOptions: TDarkOptions;
begin
  Result := RequestedOptions;
end;

function GetMode: TDarkMode;
begin
  Result := Requested;
end;

function IsDark: Boolean;
begin
  Result := False;
end;

function IsSupported: Boolean;
begin
  Result := False;
end;

procedure SetDarkFrame(Corners: TDarkCorners; Border, Caption, Text: TColor);
begin
end;

{$ENDIF}

end.
