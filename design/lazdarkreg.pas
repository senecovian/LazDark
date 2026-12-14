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
  SrcEditorIntf, SynEdit, SynGutter, Controls, ComCtrls, TypInfo,
  ObjectInspector, LazDarkVirtualTreeSupport;

{$R lazdarkreg.lfm}

type
  TIDERenderer = TDarkRenderer;

  TEditorAccess = class(TCustomSynEdit);
  TEditorGutterFix = class(TComponent)
  private
    procedure UpdateGutters(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
  end;

  TLazDarkOptionsFrame = class(TAbstractIDEOptionsEditor)
    Pages: TPageControl;
    AppearancePage, RenderingPage, IDEPage: TTabSheet;
    AppearanceLabel, RendererLabel, SchemeLabel, NativeLabel, BehaviorLabel: TLabel;
    AppearanceBox, RendererBox: TComboBox;
    ColorsButton, WindowsButton, ClassicButton: TButton;
    OptionsLabel, ControlsLabel, BarsLabel, OtherLabel: TLabel;
    TabAccent, EditAccent, RoundedTools, FlatBevels, OriginalColors: TCheckBox;
    HideMenuDivider, MatchMenuBar, NoStatusBarFill, LightGridDots: TCheckBox;
    InspectorTeal, BoldCheckBoxMark, Windows10Compatibility: TCheckBox;
    PreferNativePopupMenus, PreferNativeDialogs, UseExplorerTreeGlyphs: TCheckBox;
    NativePushButtons, NativeCheckBoxes, NativeRadioButtons, NativeGroupBoxes, NativeToolBars: TCheckBox;
    NativeEditFields, NativeComboBoxes, NativeListBoxes, NativeHeaders, NativeTabs: TCheckBox;
    NativeStatusBar, NativeScrollBars, NativeTreeViews, NativeListViews, NativeSpinButtons: TCheckBox;
    procedure ChoosePreset(Sender: TObject);
    procedure OpenColors(Sender: TObject);
    procedure SelectionChanged(Sender: TObject);
  private
    FDialog: TAbstractOptionsEditorDialog;
    FChecks: array[TDarkOption] of TCheckBox;
    FNativeChecks: array[TNativeControl] of TCheckBox;
    FFeatureChecks: array[TDarkFeature] of TCheckBox;
    FReading: Boolean;
    FCustomControls: TNativeControls;
    procedure UpdateNativeControls;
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
  OptionKeys: array[TDarkOption] of string = ('TabAccent', 'EditAccent',
    'RoundedTools', 'FlatBevels', 'OriginalColors', 'HideMenuDivider',
    'MatchMenuBar', 'NoStatusBarFill', 'BoldCheckBoxMark');
  FeatureKeys: array[TDarkFeature] of string =
    ('PreferNativePopupMenus', 'PreferNativeDialogs', 'UseExplorerTreeGlyphs');

var
  ModeCommands: array[TDarkMode] of TIDEMenuCommand;
  RendererCommands: array[TIDERenderer] of TIDEMenuCommand;
  IDEMode: TDarkMode = dmSystem;
  IDERenderer: TIDERenderer = drDefault;
  IDEVisualOptions: TDarkOptions = WindowsOptions;
  IDENativeControls: TNativeControls = DefaultIndependentControls;
  IDEFeatures: TDarkFeatures = DefaultDarkFeatures;
  IDEWindows10Compatibility: Boolean = True;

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
  Family: TNativeControl;
  Feature: TDarkFeature;
begin
  if not FileExists(SettingsFile) then Exit;
  Config := TMemIniFile.Create(SettingsFile);
  try
    IDEWindows10Compatibility := Config.ReadBool('IDE', 'Windows10Compatibility', True);
    LightDesignerGrid := Config.ReadBool('IDE', 'LightDesignerGrid', True);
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
    IDENativeControls := [];
    for Family in IndependentNativeControls do
      if Config.ReadBool('NativeControls', GetEnumName(TypeInfo(TNativeControl), Ord(Family)),
        Family in DefaultIndependentControls) then Include(IDENativeControls, Family);
    IDEFeatures := [];
    for Feature in TDarkFeature do
      if Config.ReadBool('Rendering', FeatureKeys[Feature], Feature in DefaultDarkFeatures) then
        Include(IDEFeatures, Feature);
  finally
    Config.Free;
  end;
end;

procedure SaveSettings;
var
  Config: TMemIniFile;
  Option: TDarkOption;
  Family: TNativeControl;
  Feature: TDarkFeature;
begin
  Config := TMemIniFile.Create(SettingsFile);
  try
    Config.WriteString('IDE', 'Mode', ModeNames[IDEMode]);
    Config.WriteBool('IDE', 'Windows10Compatibility', IDEWindows10Compatibility);
    Config.WriteBool('IDE', 'LightDesignerGrid', LightDesignerGrid);
    Config.WriteBool('IDE', 'TealInspectorText', TealInspectorText);
    Config.WriteString('IDE', 'Renderer', RendererNames[IDERenderer]);
    for Option in TDarkOption do
      Config.WriteBool('VisualOptions', OptionKeys[Option], Option in IDEVisualOptions);
    for Family in IndependentNativeControls do
      Config.WriteBool('NativeControls', GetEnumName(TypeInfo(TNativeControl), Ord(Family)),
        Family in IDENativeControls);
    for Feature in TDarkFeature do
      Config.WriteBool('Rendering', FeatureKeys[Feature], Feature in IDEFeatures);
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
  LazDark.Initialize(IDEMode, RendererControls(IDERenderer, IDENativeControls),
    IDEVisualOptions, IDEWindows10Compatibility, IDEFeatures);
  for M in TDarkMode do ModeCommands[M].Checked := M = IDEMode;
  for R := Low(TIDERenderer) to High(TIDERenderer) do
    RendererCommands[R].Checked := R = IDERenderer;
end;

procedure ChangeSettings(Mode: TDarkMode; Renderer: TIDERenderer; Options: TDarkOptions;
  LightGrid, TealInspector, LegacyEnabled: Boolean; NativeControls: TNativeControls;
  Features: TDarkFeatures);
var
  AppearanceChange, IDEChange, CustomChange: Boolean;
begin
  CustomChange := NativeControls <> IDENativeControls;
  AppearanceChange := (Mode <> IDEMode) or (Renderer <> IDERenderer) or (Options <> IDEVisualOptions) or
    (LegacyEnabled <> IDEWindows10Compatibility) or (Features <> IDEFeatures) or
    ((Renderer = drCustom) and CustomChange);
  IDEChange := (LightGrid <> LightDesignerGrid) or (TealInspector <> TealInspectorText);
  if not AppearanceChange and not IDEChange and not CustomChange then Exit;
  IDENativeControls := NativeControls;
  IDEFeatures := Features;
  LightDesignerGrid := LightGrid;
  TealInspectorText := TealInspector;
  if AppearanceChange then
  begin
    IDEVisualOptions := Options;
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

procedure ChooseSetting(Sender: TObject);
var
  M: TDarkMode;
  R: TIDERenderer;
begin
  for M in TDarkMode do
    if Sender = ModeCommands[M] then ChangeSettings(M, IDERenderer, IDEVisualOptions, LightDesignerGrid, TealInspectorText, IDEWindows10Compatibility,
      IDENativeControls, IDEFeatures);
  for R := Low(TIDERenderer) to High(TIDERenderer) do
    if Sender = RendererCommands[R] then ChangeSettings(IDEMode, R, IDEVisualOptions, LightDesignerGrid, TealInspectorText, IDEWindows10Compatibility,
      IDENativeControls, IDEFeatures);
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
  FNativeChecks[ncPushButtons] := NativePushButtons;
  FNativeChecks[ncCheckBoxes] := NativeCheckBoxes;
  FNativeChecks[ncRadioButtons] := NativeRadioButtons;
  FNativeChecks[ncGroupBoxes] := NativeGroupBoxes;
  FNativeChecks[ncToolBars] := NativeToolBars;
  FNativeChecks[ncEditFields] := NativeEditFields;
  FNativeChecks[ncComboBoxes] := NativeComboBoxes;
  FNativeChecks[ncListBoxes] := NativeListBoxes;
  FNativeChecks[ncHeaders] := NativeHeaders;
  FNativeChecks[ncTabs] := NativeTabs;
  FNativeChecks[ncStatusBar] := NativeStatusBar;
  FNativeChecks[ncScrollBarsOnly] := NativeScrollBars;
  FNativeChecks[ncTreeViews] := NativeTreeViews;
  FNativeChecks[ncListViews] := NativeListViews;
  FNativeChecks[ncSpinButtons] := NativeSpinButtons;
  FFeatureChecks[dfNativePopupMenus] := PreferNativePopupMenus;
  FFeatureChecks[dfNativeDialogs] := PreferNativeDialogs;
  FFeatureChecks[dfExplorerTreeGlyphs] := UseExplorerTreeGlyphs;
  FReading := True;
  try
    AppearanceBox.Clear;
    RendererBox.Clear;
    for M in TDarkMode do AppearanceBox.Items.Add(ModeNames[M]);
    for R := Low(TIDERenderer) to High(TIDERenderer) do RendererBox.Items.Add(RendererNames[R]);
  finally
    FReading := False;
  end;
end;

procedure TLazDarkOptionsFrame.ReadSettings(AOptions: TAbstractIDEOptions);
var
  Family: TNativeControl;
  Feature: TDarkFeature;
begin
  FReading := True;
  try
    ColorsButton.Visible := FDialog.FindEditor(GroupEditor, EdtOptionsColors) <> nil;
    SchemeLabel.Visible := ColorsButton.Visible;
    AppearanceBox.ItemIndex := Ord(IDEMode) - Ord(Low(TDarkMode));
    FCustomControls := IDENativeControls;
    RendererBox.ItemIndex := Ord(IDERenderer) - Ord(Low(TIDERenderer));
    for Family in IndependentNativeControls do
      FNativeChecks[Family].Checked := Family in IDENativeControls;
    for Feature in TDarkFeature do
      FFeatureChecks[Feature].Checked := Feature in IDEFeatures;
    LightGridDots.Checked := LightDesignerGrid;
    InspectorTeal.Checked := TealInspectorText;
    Windows10Compatibility.Checked := IDEWindows10Compatibility;
    UpdateNativeControls;
  finally
    FReading := False;
  end;
  DisplayOptions(IDEVisualOptions);
end;

procedure TLazDarkOptionsFrame.DisplayOptions(Options: TDarkOptions);
var
  Option: TDarkOption;
begin
  FReading := True;
  try
    for Option in TDarkOption do FChecks[Option].Checked := Option in Options;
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

procedure TLazDarkOptionsFrame.UpdateNativeControls;
var
  Family: TNativeControl;
  Profile: TNativeControls;
  Custom: Boolean;
begin
  Custom := RendererBox.ItemIndex = Ord(drCustom);
  if (RendererBox.ItemIndex < Ord(Low(TIDERenderer))) or
    (RendererBox.ItemIndex > Ord(High(TIDERenderer))) then Exit;
  Profile := ExpandNativeControls(RendererControls(TIDERenderer(RendererBox.ItemIndex),
    FCustomControls));
  for Family in IndependentNativeControls do
  begin
    FNativeChecks[Family].Enabled := Custom;
    if not Custom then FNativeChecks[Family].Checked := Family in Profile;
  end;
end;

procedure TLazDarkOptionsFrame.SelectionChanged(Sender: TObject);
var
  Family: TNativeControl;
begin
  if FReading then Exit;
  if Sender = RendererBox then
  begin
    FReading := True;
    try
      if RendererBox.ItemIndex = Ord(drCustom) then
        for Family in IndependentNativeControls do
          FNativeChecks[Family].Checked := Family in FCustomControls;
      UpdateNativeControls;
    finally
      FReading := False;
    end;
  end
  else if RendererBox.ItemIndex = Ord(drCustom) then
  begin
    FCustomControls := [];
    for Family in IndependentNativeControls do
      if FNativeChecks[Family].Checked then Include(FCustomControls, Family);
  end;
  DoOnChange;
end;

procedure TLazDarkOptionsFrame.WriteSettings(AOptions: TAbstractIDEOptions);
var
  Option: TDarkOption;
  Feature: TDarkFeature;
  Features: TDarkFeatures;
  Options: TDarkOptions;
begin
  if (AppearanceBox.ItemIndex < 0) or (RendererBox.ItemIndex < 0) then Exit;
  Options := [];
  for Option in TDarkOption do
    if FChecks[Option].Checked then Include(Options, Option);
  Features := [];
  for Feature in TDarkFeature do
    if FFeatureChecks[Feature].Checked then Include(Features, Feature);
  ChangeSettings(TDarkMode(AppearanceBox.ItemIndex + Ord(Low(TDarkMode))),
    TIDERenderer(RendererBox.ItemIndex + Ord(Low(TIDERenderer))), Options,
    LightGridDots.Checked, InspectorTeal.Checked, Windows10Compatibility.Checked,
    FCustomControls, Features);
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
  if (LazarusIDE = nil) or (itmSecondaryTools = nil) or not LazDark.IsSupported then Exit;
  StyleDesigner := True;
  InspectorGridClass := TOICustomPropertyGrid;
  EnableVirtualTreeSupport;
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
      RendererNames[R]);
  RegisterIDEMenuCommand(Root, 'LazDarkEditorColors', 'Editor colors...', nil, @EditorColors);
  RegisterIDEMenuCommand(Root, 'LazDarkOptions', 'LazDark options...', nil, @OpenLazDarkOptions);
  try
    ReadSettings;
  except
    on E: Exception do DebugLn('LazDark could not read IDE settings. ', E.Message);
  end;
  ApplySettings;
end;

initialization
  {$I tlazdark.lrs}

finalization
  InspectorGridClass := nil;

{$ELSE}

uses Classes, LResources, LazDarkComponent;

procedure Register;
begin
  RegisterComponents('LazDark', [TLazDark]);
end;

initialization
  {$I tlazdark.lrs}

{$ENDIF}

end.
