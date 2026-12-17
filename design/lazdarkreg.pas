{ Copyright (c) 2026 Senecovian <senecovian@gmail.com> }
{ LGPL-2.1-or-later with the linking exception in LICENSE }
unit LazDarkReg;

{$mode objfpc}{$H+}

interface

procedure Register;

implementation

{$IFDEF LCLWin32}

uses Classes, SysUtils, IniFiles, LazIDEIntf, MenuIntf, LazLoggerBase, LResources,
  IDEOptionsIntf, IDEOptEditorIntf, StdCtrls, LazDark, LazDarkComponent, LazDarkControls,
  SrcEditorIntf, SynEdit, SynGutter, Controls, Windows, UxTheme, Win32Int,
  Laz.VirtualTrees, ObjectInspector, TmSchema, LazDarkTheme, LazDarkNative,
  Forms, CheckLst, TypInfo, PropEdits;

{$R lazdarkreg.lfm}

type
  TIDERenderer = drDefault..drCustom;

  TEditorAccess = class(TCustomSynEdit);
  TVirtualTreeAccess = class(TBaseVirtualTree);
  TVirtualTreeOptionsAccess = class(TCustomVirtualTreeOptions);

  TNativeTreeTracker = class(TComponent)
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  end;

  TEditorGutterFix = class(TComponent)
  private
    procedure UpdateGutters(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
  end;

  TLazDarkOptionsFrame = class(TAbstractIDEOptionsEditor)
    AppearanceLabel, RendererLabel, SchemeLabel: TLabel;
    AppearanceBox, RendererBox: TComboBox;
    ColorsButton, WindowsButton, ClassicButton, CustomizeButton: TButton;
    OptionsLabel, ControlsLabel, BarsLabel, OtherLabel: TLabel;
    TabAccent, EditAccent, RoundedTools, FlatBevels, OriginalColors: TCheckBox;
    HideMenuDivider, MatchMenuBar, NoStatusBarFill, LightGridDots: TCheckBox;
    InspectorTeal, BoldCheckBoxMark, Windows10Compatibility, LightFormEditorBox: TCheckBox;
    procedure ChoosePreset(Sender: TObject);
    procedure OpenColors(Sender: TObject);
    procedure SelectionChanged(Sender: TObject);
    procedure CustomizeRenderer(Sender: TObject);
  private
    FDialog: TAbstractOptionsEditorDialog;
    FChecks: array[TDarkOption] of TCheckBox;
    FReading: Boolean;
    FCustomFamilies: TRenderFamilies;
    procedure DisplayOptions(Options: TDarkOptions);
  public
    function GetTitle: string; override;
    procedure Setup(ADialog: TAbstractOptionsEditorDialog); override;
    procedure ReadSettings(AOptions: TAbstractIDEOptions); override;
    procedure WriteSettings(AOptions: TAbstractIDEOptions); override;
    class function SupportedOptionsClass: TAbstractIDEOptionsClass; override;
  end;

const
  ModeNames: array[TDarkMode] of string = ('System', 'Light', 'Dark');
  RendererNames: array[TIDERenderer] of string = ('Default', 'Native', 'Win32', 'Custom');
  RendererCaptions: array[TIDERenderer] of string = ('Default', 'Native preferred', 'LazDark (compatibility)', 'Custom');
  FamilyCaptions: array[TRenderFamily] of string = ('Standard buttons', 'Bit buttons',
    'Speed buttons', 'Checkboxes and radio buttons', 'Toolbars', 'Input fields',
    'Headers', 'Tabs', 'Status bars', 'Scrollbars', 'Spin buttons',
    'Main menu dropdowns', 'Context menus');
  OptionKeys: array[TDarkOption] of string = ('TabAccent', 'EditAccent',
    'RoundedTools', 'FlatBevels', 'OriginalColors', 'HideMenuDivider',
    'MatchMenuBar', 'NoStatusBarFill', 'BoldCheckBoxMark',
    'CustomMainMenus', 'CustomContextMenus');

var
  ModeCommands: array[TDarkMode] of TIDEMenuCommand;
  RendererCommands: array[TIDERenderer] of TIDEMenuCommand;
  LightFormCommand: TIDEMenuCommand;
  IDEMode: TDarkMode = dmSystem;
  IDERenderer: TIDERenderer = drDefault;
  IDEVisualOptions: TDarkOptions = WindowsOptions;
  IDECustomFamilies: TRenderFamilies = DefaultNativeFamilies;
  IDEWindows10Compatibility: Boolean = True;
  NativeGlyphTrees, NativeGlyphThemes: TFPList;
  NativeTreeTracker: TNativeTreeTracker;
  PreviousOpenTheme: function(Wnd: HWND; ClassName: LPCWSTR): HTHEME; stdcall;
  PreviousCloseTheme: function(Theme: HTHEME): HRESULT; stdcall;
  PreviousDrawTheme: function(Theme: HTHEME; DC: HDC; Part, State: Integer;
    const R: TRect; ClipRect: PRect): HRESULT; stdcall;

procedure TNativeTreeTracker.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  if (Operation = opRemove) and (NativeGlyphTrees <> nil) then
    NativeGlyphTrees.Remove(AComponent);
end;

function OpenNativeTreeTheme(Wnd: HWND; ClassName: LPCWSTR): HTHEME; stdcall;
var
  Control: TWinControl;
begin
  if LazDark.IsDark and (Wnd <> 0) and (GetCurrentThreadId = MainThreadID) and
    (ClassName <> nil) and (lstrcmpiW(ClassName, 'TREEVIEW') = 0) then
  begin
    Control := FindControl(Wnd);
    if (NativeGlyphTrees <> nil) and (Control <> nil) and
      (NativeGlyphTrees.IndexOf(Control) >= 0) and
      (tsPainting in TVirtualTreeAccess(Control).TreeStates) then
    begin
      Result := Win32Int.OpenThemeDataForDpi(0, 'DarkMode_Explorer::TreeView',
        Win32Int.GetDpiForWindow(Wnd));
      if (Result = 0) and IsWindows10 then Result := PreviousOpenTheme(Wnd, ClassName);
      if Result <> 0 then
      begin
        NativeGlyphThemes.Add(Pointer(PtrUInt(Result)));
        Exit;
      end;
    end;
  end;
  Result := PreviousOpenTheme(Wnd, ClassName);
end;

function CloseNativeTreeTheme(Theme: HTHEME): HRESULT; stdcall;
begin
  Result := PreviousCloseTheme(Theme);
  if (Result = S_OK) and (GetCurrentThreadId = MainThreadID) then
    NativeGlyphThemes.Remove(Pointer(PtrUInt(Theme)));
end;

function DrawNativeTreeTheme(Theme: HTHEME; DC: HDC; Part, State: Integer;
  const R: TRect; ClipRect: PRect): HRESULT; stdcall;
var
  Bounds: TRect;
  Size: TSize;
begin
  if LazDark.IsDark and (GetCurrentThreadId = MainThreadID) and
    (NativeGlyphThemes <> nil) and
    (NativeGlyphThemes.IndexOf(Pointer(PtrUInt(Theme))) >= 0) and
    (Part in [TVP_GLYPH, TVP_HOTGLYPH]) and
    (State in [GLPS_CLOSED, GLPS_OPENED]) then
  begin
    if not IsWindows10 then
    begin
      Bounds := R;
      Size := Default(TSize);
      if (GetThemePartSize(Theme, DC, Part, State, nil, TS_TRUE, Size) = S_OK) and
        (Size.cx > 0) and (Size.cy > 0) then
      begin
        Bounds.Left := R.Left + (R.Right - R.Left - Size.cx) div 2;
        Bounds.Top := R.Top + (R.Bottom - R.Top - Size.cy) div 2;
        Bounds.Right := Bounds.Left + Size.cx;
        Bounds.Bottom := Bounds.Top + Size.cy;
      end;
      Result := PreviousDrawTheme(Theme, DC, Part, State, Bounds, ClipRect);
      if Result = S_OK then Exit;
    end;
    if DrawTreeExpandGlyph(DC, Part, State, R, ClipRect) then Exit(S_OK);
  end;
  Result := PreviousDrawTheme(Theme, DC, Part, State, R, ClipRect);
end;

procedure StyleVirtualTreeGlyphs(Control: TWinControl; Dark: Boolean);
var
  Tree: TVirtualTreeAccess;
  Options: TVirtualTreeOptionsAccess;
  Index: Integer;
begin
  if not (Control is TBaseVirtualTree) or
    (Control.ComponentState * [csDesigning, csDestroying, csLoading] <> []) then Exit;
  Tree := TVirtualTreeAccess(Control);
  if not Tree.HandleAllocated or (tsWindowCreating in Tree.TreeStates) then Exit;
  Options := TVirtualTreeOptionsAccess(Tree.TreeOptions);
  Index := NativeGlyphTrees.IndexOf(Tree);
  if Dark and (Tree.ButtonStyle = bsRectangle) and (Tree.ButtonFillMode = fmTreeColor) and
    (toThemeAware in Options.PaintOptions) and
    (IsWindows10 or not (toUseExplorerTheme in Options.PaintOptions)) then
  begin
    if Index < 0 then
    begin
      NativeGlyphTrees.Add(Tree);
      Tree.FreeNotification(NativeTreeTracker);
    end;
    if not (tsUseExplorerTheme in Tree.TreeStates) then
      Tree.TreeStates := Tree.TreeStates + [tsUseExplorerTheme];
  end
  else if Index >= 0 then
  begin
    NativeGlyphTrees.Delete(Index);
    Tree.RemoveFreeNotification(NativeTreeTracker);
    if not (toUseExplorerTheme in Options.PaintOptions) then
      Tree.TreeStates := Tree.TreeStates - [tsUseExplorerTheme];
  end;
end;

constructor TEditorGutterFix.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  with TSourceEditorManagerInterface(AOwner) do
  begin
    RegisterChangeEvent(semEditorCreate, @UpdateGutters);
    RegisterChangeEvent(semEditorCloned, @UpdateGutters);
    RegisterChangeEvent(semEditorReConfigured, @UpdateGutters);
    RegisterChangeEvent(semEditorOptsChanged, @UpdateGutters);
  end;
  UpdateGutters(nil);
end;

procedure TEditorGutterFix.UpdateGutters(Sender: TObject);
var
  Manager: TSourceEditorManagerInterface;
  Editor: TEditorAccess;
  Left, Right: TSynGutterSeparator;
  I, J: Integer;
begin
  Manager := TSourceEditorManagerInterface(Owner);
  for I := 0 to Manager.SourceEditorCount - 1 do
  begin
    if not (Manager.SourceEditors[I].EditorControl is TCustomSynEdit) then Continue;
    Editor := TEditorAccess(Manager.SourceEditors[I].EditorControl);
    Left := Editor.Gutter.SeparatorPart;
    if Left = nil then Continue;
    for J := 0 to Editor.RightGutter.Parts.ByClassCount[TSynGutterSeparator] - 1 do
    begin
      Right := Editor.RightGutter.SeparatorPart(J);
      Right.MarkupInfo.Background := Left.MarkupInfo.Background;
      Right.MarkupInfo.Foreground := Left.MarkupInfo.Foreground;
    end;
  end;
end;

function SettingsFile: string;
begin
  Result := IncludeTrailingPathDelimiter(LazarusIDE.GetPrimaryConfigPath) + 'lazdark.ini';
end;

procedure ReadSettings;
var
  Config: TMemIniFile;
  M: TDarkMode;
  R: TIDERenderer;
  Value: string;
  Option: TDarkOption;
  Family: TRenderFamily;
begin
  if not FileExists(SettingsFile) then Exit;
  Config := TMemIniFile.Create(SettingsFile);
  try
    IDEWindows10Compatibility := Config.ReadBool('IDE', 'Windows10Compatibility', True);
    LightDesignerGrid := Config.ReadBool('IDE', 'LightDesignerGrid', True);
    LightFormEditor := Config.ReadBool('IDE', 'LightFormEditor', False);
    TealInspectorText := Config.ReadBool('IDE', 'TealInspectorText', True);
    Value := Config.ReadString('IDE', 'Mode', '');
    for M in TDarkMode do
      if SameText(Value, ModeNames[M]) then IDEMode := M;
    Value := Config.ReadString('IDE', 'Renderer', '');
    for R := Low(TIDERenderer) to High(TIDERenderer) do
      if SameText(Value, RendererNames[R]) then IDERenderer := R;
    IDEVisualOptions := [];
    for Option in TDarkOption do
      if Config.ReadBool('VisualOptions', OptionKeys[Option], Option in WindowsOptions) then
        Include(IDEVisualOptions, Option);
    if Config.ValueExists('NativeFamilies', 'rfButtons') then
    begin
      IDECustomFamilies := [];
      for Family in TRenderFamily do
        if Config.ReadBool('NativeFamilies', GetEnumName(TypeInfo(TRenderFamily), Ord(Family)),
          Family in DefaultNativeFamilies) then Include(IDECustomFamilies, Family);
    end
    else if (IDERenderer = drWin32) or
      (IDEVisualOptions * [doCustomMainMenus, doCustomContextMenus] <> []) then
    begin
      IDECustomFamilies := LegacyNativeFamilies(RendererControls(IDERenderer, DefaultNativeControls));
      if doCustomMainMenus in IDEVisualOptions then Exclude(IDECustomFamilies, rfMainMenus);
      if doCustomContextMenus in IDEVisualOptions then Exclude(IDECustomFamilies, rfContextMenus);
      IDERenderer := drCustom;
    end;
    IDEVisualOptions := IDEVisualOptions - [doCustomMainMenus, doCustomContextMenus];
  finally
    Config.Free;
  end;
end;

procedure SaveSettings;
var
  Config: TMemIniFile;
  Option: TDarkOption;
  Family: TRenderFamily;
begin
  Config := TMemIniFile.Create(SettingsFile);
  try
    Config.WriteString('IDE', 'Mode', ModeNames[IDEMode]);
    Config.WriteBool('IDE', 'Windows10Compatibility', IDEWindows10Compatibility);
    Config.WriteBool('IDE', 'LightDesignerGrid', LightDesignerGrid);
    Config.WriteBool('IDE', 'LightFormEditor', LightFormEditor);
    Config.WriteBool('IDE', 'TealInspectorText', TealInspectorText);
    Config.WriteString('IDE', 'Renderer', RendererNames[IDERenderer]);
    for Option in TDarkOption do
      Config.WriteBool('VisualOptions', OptionKeys[Option], Option in IDEVisualOptions);
    for Family in TRenderFamily do
      Config.WriteBool('NativeFamilies', GetEnumName(TypeInfo(TRenderFamily), Ord(Family)),
        Family in IDECustomFamilies);
    Config.UpdateFile;
  finally
    Config.Free;
  end;
end;

procedure ApplySettings;
var
  M: TDarkMode;
  R: TIDERenderer;
begin
  LazDark.InitializeFamilies(IDEMode, RendererFamilies(IDERenderer, IDECustomFamilies),
    IDEVisualOptions, IDEWindows10Compatibility);
  for M in TDarkMode do ModeCommands[M].Checked := M = IDEMode;
  for R := Low(TIDERenderer) to High(TIDERenderer) do
    RendererCommands[R].Checked := R = IDERenderer;
end;

procedure ChangeSettings(Mode: TDarkMode; Renderer: TIDERenderer; Families: TRenderFamilies;
  Options: TDarkOptions;
  LightGrid, TealInspector, LegacyEnabled, LightForm: Boolean);
var
  AppearanceChange, IDEChange: Boolean;
begin
  AppearanceChange := (Mode <> IDEMode) or (Renderer <> IDERenderer) or (Options <> IDEVisualOptions) or
    (LegacyEnabled <> IDEWindows10Compatibility) or (Families <> IDECustomFamilies);
  IDEChange := (LightGrid <> LightDesignerGrid) or (TealInspector <> TealInspectorText) or
    (LightForm <> LightFormEditor);
  if not AppearanceChange and not IDEChange then Exit;
  LightDesignerGrid := LightGrid;
  LightFormEditor := LightForm;
  LightFormCommand.Checked := LightFormEditor;
  TealInspectorText := TealInspector;
  if AppearanceChange then
  begin
    IDEVisualOptions := Options;
    IDECustomFamilies := Families;
    IDEWindows10Compatibility := LegacyEnabled;
    IDEMode := Mode;
    IDERenderer := Renderer;
    ApplySettings;
  end;
  if IDEChange and LazDark.IsDark then RefreshWindows;
  try
    SaveSettings;
  except
    on E: Exception do DebugLn('LazDark could not save IDE settings. ', E.Message);
  end;
end;

procedure ToggleLightFormEditor(Sender: TObject);
begin
  ChangeSettings(IDEMode, IDERenderer, IDECustomFamilies, IDEVisualOptions, LightDesignerGrid,
    TealInspectorText, IDEWindows10Compatibility, not LightFormEditor);
end;

procedure ChooseSetting(Sender: TObject);
var
  M: TDarkMode;
  R: TIDERenderer;
begin
  for M in TDarkMode do
    if Sender = ModeCommands[M] then ChangeSettings(M, IDERenderer, IDECustomFamilies, IDEVisualOptions, LightDesignerGrid, TealInspectorText, IDEWindows10Compatibility, LightFormEditor);
  for R := Low(TIDERenderer) to High(TIDERenderer) do
    if Sender = RendererCommands[R] then ChangeSettings(IDEMode, R, IDECustomFamilies, IDEVisualOptions, LightDesignerGrid, TealInspectorText, IDEWindows10Compatibility, LightFormEditor);
end;

function TLazDarkOptionsFrame.GetTitle: string;
begin
  Result := 'LazDark';
end;

class function TLazDarkOptionsFrame.SupportedOptionsClass: TAbstractIDEOptionsClass;
begin
  Result := IDEEditorGroups.GetByIndex(GroupEnvironment)^.GroupClass;
end;

procedure TLazDarkOptionsFrame.Setup(ADialog: TAbstractOptionsEditorDialog);
var
  M: TDarkMode;
  R: TIDERenderer;
begin
  FDialog := ADialog;
  FChecks[doTabAccent] := TabAccent;
  FChecks[doEditAccent] := EditAccent;
  FChecks[doRoundedTools] := RoundedTools;
  FChecks[doFlatBevels] := FlatBevels;
  FChecks[doOriginalColors] := OriginalColors;
  FChecks[doHideMenuDivider] := HideMenuDivider;
  FChecks[doMatchMenuBar] := MatchMenuBar;
  FChecks[doNoStatusBarFill] := NoStatusBarFill;
  FChecks[doBoldCheckBoxMark] := BoldCheckBoxMark;
  AppearanceBox.Clear;
  RendererBox.Clear;
  for M in TDarkMode do AppearanceBox.Items.Add(ModeNames[M]);
  for R := Low(TIDERenderer) to High(TIDERenderer) do RendererBox.Items.Add(RendererCaptions[R]);
end;

procedure TLazDarkOptionsFrame.ReadSettings(AOptions: TAbstractIDEOptions);
begin
  { A caller may open the Environment group alone. Only offer navigation
    when this dialog actually contains the editor pages. }
  ColorsButton.Visible := FDialog.FindEditor(GroupEditor, EdtOptionsColors) <> nil;
  SchemeLabel.Visible := ColorsButton.Visible;
  AppearanceBox.ItemIndex := Ord(IDEMode) - Ord(Low(TDarkMode));
  RendererBox.ItemIndex := Ord(IDERenderer) - Ord(Low(TIDERenderer));
  FCustomFamilies := IDECustomFamilies;
  CustomizeButton.Enabled := True;
  DisplayOptions(IDEVisualOptions);
  LightGridDots.Checked := LightDesignerGrid;
  LightFormEditorBox.Checked := LightFormEditor;
  InspectorTeal.Checked := TealInspectorText;
  Windows10Compatibility.Checked := IDEWindows10Compatibility;
end;

procedure TLazDarkOptionsFrame.DisplayOptions(Options: TDarkOptions);
var
  Option: TDarkOption;
begin
  FReading := True;
  try
    for Option in TDarkOption do
      if FChecks[Option] <> nil then FChecks[Option].Checked := Option in Options;
  finally
    FReading := False;
  end;
end;

procedure TLazDarkOptionsFrame.ChoosePreset(Sender: TObject);
begin
  if Sender = ClassicButton then DisplayOptions(ClassicOptions)
  else DisplayOptions(WindowsOptions);
  DoOnChange;
end;

procedure TLazDarkOptionsFrame.SelectionChanged(Sender: TObject);
begin
  CustomizeButton.Enabled := RendererBox.ItemIndex >= 0;
  if not FReading then DoOnChange;
end;

procedure TLazDarkOptionsFrame.CustomizeRenderer(Sender: TObject);
var
  Dialog: TForm;
  Choices: TCheckListBox;
  Info, Status: TLabel;
  AcceptButton, CancelButton: TButton;
  Family: TRenderFamily;
  Effective, Initial, Selected: TRenderFamilies;
  CaptionText: string;
begin
  if RendererBox.ItemIndex < 0 then Exit;
  Initial := RendererFamilies(TIDERenderer(RendererBox.ItemIndex), FCustomFamilies);
  Dialog := TForm.CreateNew(Self);
  try
    Dialog.Caption := 'LazDark rendering preferences';
    Dialog.BorderStyle := bsDialog;
    Dialog.Position := poScreenCenter;
    Dialog.Font.Assign(Font);
    Dialog.ClientWidth := 420;
    Dialog.ClientHeight := 400;
    Info := TLabel.Create(Dialog);
    Info.Parent := Dialog;
    Info.SetBounds(12, 12, 396, 36);
    Info.AutoSize := False;
    Info.WordWrap := True;
    Info.Caption := 'Checked: prefer native Windows rendering. Unchecked: use compatibility rendering.';
    Choices := TCheckListBox.Create(Dialog);
    Choices.Parent := Dialog;
    Choices.SetBounds(12, 52, 396, 274);
    Effective := GetEffectiveNativeFamilies;
    for Family in TRenderFamily do
    begin
      CaptionText := FamilyCaptions[Family];
      if Family in Effective then CaptionText := CaptionText + ' (native active)';
      Choices.Items.Add(CaptionText);
      Choices.Checked[Ord(Family)] := Family in Initial;
    end;
    Status := TLabel.Create(Dialog);
    Status.Parent := Dialog;
    Status.SetBounds(12, 332, 396, 28);
    Status.AutoSize := False;
    Status.WordWrap := True;
    Status.Caption := 'Active status refers to current IDE settings; Windows and visual options may require fallbacks.';
    AcceptButton := TButton.Create(Dialog);
    AcceptButton.Parent := Dialog;
    AcceptButton.SetBounds(236, 366, 82, 27);
    AcceptButton.Caption := 'OK';
    AcceptButton.Default := True;
    AcceptButton.ModalResult := mrOK;
    CancelButton := TButton.Create(Dialog);
    CancelButton.Parent := Dialog;
    CancelButton.SetBounds(326, 366, 82, 27);
    CancelButton.Caption := 'Cancel';
    CancelButton.Cancel := True;
    CancelButton.ModalResult := mrCancel;
    if Dialog.ShowModal <> mrOK then Exit;
    Selected := [];
    for Family in TRenderFamily do
      if Choices.Checked[Ord(Family)] then Include(Selected, Family);
    if Selected = Initial then Exit;
    FCustomFamilies := Selected;
    RendererBox.ItemIndex := Ord(drCustom);
    DoOnChange;
  finally
    Dialog.Free;
  end;
end;

procedure TLazDarkOptionsFrame.WriteSettings(AOptions: TAbstractIDEOptions);
var
  Option: TDarkOption;
  Options: TDarkOptions;
begin
  if (AppearanceBox.ItemIndex < 0) or (RendererBox.ItemIndex < 0) then Exit;
  Options := [];
  for Option in TDarkOption do
    if (FChecks[Option] <> nil) and FChecks[Option].Checked then Include(Options, Option);
  ChangeSettings(TDarkMode(AppearanceBox.ItemIndex + Ord(Low(TDarkMode))),
    TIDERenderer(RendererBox.ItemIndex + Ord(Low(TIDERenderer))), FCustomFamilies, Options,
    LightGridDots.Checked, InspectorTeal.Checked, Windows10Compatibility.Checked,
    LightFormEditorBox.Checked);
end;

procedure TLazDarkOptionsFrame.OpenColors(Sender: TObject);
begin
  FDialog.ResetFilter;
  FDialog.OpenEditor(GroupEditor, EdtOptionsColors);
end;

{ Editor schemes include per-language syntax, gutter and markup colors.
  Let the IDE manage those together and preserve existing custom schemes. }
procedure EditorColors(Sender: TObject);
var
  Group: PIDEOptionsGroupRec;
  I: Integer;
begin
  Group := IDEEditorGroups.GetByIndex(GroupEditor);
  if Group = nil then Exit;
  for I := 0 to Group^.Items.Count - 1 do
    if Group^.Items[I]^.Index = EdtOptionsColors then
    begin
      LazarusIDE.DoOpenIDEOptions(Group^.Items[I]^.EditorClass);
      Exit;
    end;
end;

procedure OpenLazDarkOptions(Sender: TObject);
begin
  LazarusIDE.DoOpenIDEOptions(TLazDarkOptionsFrame);
end;

function Choice(Parent: TIDEMenuSection; const Name, Caption: string): TIDEMenuCommand;
begin
  Result := RegisterIDEMenuCommand(Parent, Name, Caption, nil, @ChooseSetting);
  Result.RadioItem := True;
  Result.GroupIndex := 1;
end;

procedure Register;
var
  Root, RendererSection, Renderers: TIDEMenuSection;
  M: TDarkMode;
  R: TIDERenderer;
begin
  RegisterComponents('LazDark', [TLazDark]);
  RegisterPropertyEditor(TypeInfo(TNativeControls), TLazDark, 'NativeControls', THiddenPropertyEditor);
  if (LazarusIDE = nil) or (itmSecondaryTools = nil) or not LazDark.IsSupported then Exit;
  StyleDesigner := True;
  InspectorGridClass := TOICustomPropertyGrid;
  if Assigned(UxTheme.OpenThemeData) and Assigned(UxTheme.CloseThemeData) and
    Assigned(UxTheme.DrawThemeBackground) and Assigned(UxTheme.GetThemePartSize) then
  begin
    NativeGlyphTrees := TFPList.Create;
    NativeGlyphThemes := TFPList.Create;
    NativeTreeTracker := TNativeTreeTracker.Create(nil);
    PreviousOpenTheme := UxTheme.OpenThemeData;
    PreviousCloseTheme := UxTheme.CloseThemeData;
    PreviousDrawTheme := UxTheme.DrawThemeBackground;
    UxTheme.OpenThemeData := @OpenNativeTreeTheme;
    UxTheme.CloseThemeData := @CloseNativeTreeTheme;
    UxTheme.DrawThemeBackground := @DrawNativeTreeTheme;
    UpdateVirtualTreeGlyphs := @StyleVirtualTreeGlyphs;
  end;
  if SourceEditorManagerIntf <> nil then TEditorGutterFix.Create(SourceEditorManagerIntf);
  LightDesignerGrid := True;
  RegisterIDEOptionsEditor(GroupEnvironment, TLazDarkOptionsFrame, 1000);
  Root := RegisterIDESubMenu(itmSecondaryTools, 'LazDarkIDE', 'LazDark');
  for M in TDarkMode do
    ModeCommands[M] := Choice(Root, 'LazDarkMode' + ModeNames[M], ModeNames[M]);
  RendererSection := RegisterIDEMenuSection(Root, 'LazDarkRendererSection');
  Renderers := RegisterIDESubMenu(RendererSection, 'LazDarkRenderer', 'Renderer');
  for R := Low(TIDERenderer) to High(TIDERenderer) do
    RendererCommands[R] := Choice(Renderers, 'LazDarkRenderer' + RendererNames[R],
      RendererCaptions[R]);
  LightFormCommand := RegisterIDEMenuCommand(RendererSection, 'LazDarkLightFormEditor',
    'Light form editor (Experimental)', nil, @ToggleLightFormEditor);
  RegisterIDEMenuCommand(Root, 'LazDarkEditorColors', 'Editor colors...', nil, @EditorColors);
  RegisterIDEMenuCommand(Root, 'LazDarkOptions', 'LazDark options...', nil, @OpenLazDarkOptions);
  try
    ReadSettings;
  except
    on E: Exception do DebugLn('LazDark could not read IDE settings. ', E.Message);
  end;
  LightFormCommand.Checked := LightFormEditor;
  ApplySettings;
end;

initialization
  {$I tlazdark.lrs}

finalization
  UpdateVirtualTreeGlyphs := nil;
  if Pointer(UxTheme.OpenThemeData) = Pointer(@OpenNativeTreeTheme) then
    UxTheme.OpenThemeData := PreviousOpenTheme;
  if Pointer(UxTheme.CloseThemeData) = Pointer(@CloseNativeTreeTheme) then
    UxTheme.CloseThemeData := PreviousCloseTheme;
  if Pointer(UxTheme.DrawThemeBackground) = Pointer(@DrawNativeTreeTheme) then
    UxTheme.DrawThemeBackground := PreviousDrawTheme;
  FreeAndNil(NativeTreeTracker);
  FreeAndNil(NativeGlyphTrees);
  FreeAndNil(NativeGlyphThemes);
  InspectorGridClass := nil;

{$ELSE}

uses Classes, LResources, LazDark, LazDarkComponent, TypInfo, PropEdits;

procedure Register;
begin
  RegisterComponents('LazDark', [TLazDark]);
  RegisterPropertyEditor(TypeInfo(TNativeControls), TLazDark, 'NativeControls', THiddenPropertyEditor);
end;

initialization
  {$I tlazdark.lrs}

{$ENDIF}

end.
