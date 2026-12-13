{ Copyright (c) 2026 Senecovian <senecovian@gmail.com> }
{ LGPL-2.1-or-later with the linking exception in LICENSE }
unit LazDarkReg;

{$mode objfpc}{$H+}

interface

procedure Register;

implementation

uses Classes, SysUtils, IniFiles, LazIDEIntf, MenuIntf, LazLoggerBase, LResources,
  IDEOptionsIntf, IDEOptEditorIntf, StdCtrls, LazDark, LazDarkComponent, LazDarkControls,
  SrcEditorIntf, SynEdit, SynGutter, Controls, Graphics, Types, Math,
  Laz.VirtualTrees, LazDarkTheme, ObjectInspector;

{$R lazdarkreg.lfm}

type
  TIDERenderer = drDefault..drWin32;

  TEditorAccess = class(TCustomSynEdit);
  TVirtualTreeAccess = class(TBaseVirtualTree);
  TVirtualTreeOptionsAccess = class(TCustomVirtualTreeOptions);

  TEditorGutterFix = class(TComponent)
  private
    procedure UpdateGutters(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
  end;

  TLazDarkOptionsFrame = class(TAbstractIDEOptionsEditor)
    AppearanceLabel, RendererLabel, SchemeLabel: TLabel;
    AppearanceBox, RendererBox: TComboBox;
    ColorsButton, WindowsButton, ClassicButton: TButton;
    OptionsLabel, ControlsLabel, BarsLabel, OtherLabel: TLabel;
    TabAccent, EditAccent, RoundedTools, FlatBevels, OriginalColors: TCheckBox;
    HideMenuDivider, StyleFileDialogs, MatchMenuBar, NoStatusBarFill, LightGridDots: TCheckBox;
    InspectorTeal: TCheckBox;
    procedure ChoosePreset(Sender: TObject);
    procedure OpenColors(Sender: TObject);
    procedure SelectionChanged(Sender: TObject);
  private
    FDialog: TAbstractOptionsEditorDialog;
    FChecks: array[TDarkOption] of TCheckBox;
    FReading: Boolean;
    procedure DisplayOptions(Options: TDarkOptions);
  public
    function GetTitle: string; override;
    procedure Setup(ADialog: TAbstractOptionsEditorDialog); override;
    procedure ReadSettings(AOptions: TAbstractIDEOptions); override;
    procedure WriteSettings(AOptions: TAbstractIDEOptions); override;
    class function SupportedOptionsClass: TAbstractIDEOptionsClass; override;
  end;

const
  TreeGlyphKey = TColor($030201);
  ModeNames: array[TDarkMode] of string = ('System', 'Light', 'Dark');
  RendererNames: array[TIDERenderer] of string = ('Default', 'Native', 'Win32');
  OptionKeys: array[TDarkOption] of string = ('TabAccent', 'EditAccent',
    'RoundedTools', 'FlatBevels', 'OriginalColors', 'HideMenuDivider', 'StyleFileDialogs',
    'MatchMenuBar', 'NoStatusBarFill');

var
  ModeCommands: array[TDarkMode] of TIDEMenuCommand;
  RendererCommands: array[TIDERenderer] of TIDEMenuCommand;
  IDEMode: TDarkMode = dmSystem;
  IDERenderer: TIDERenderer = drDefault;
  IDEVisualOptions: TDarkOptions = WindowsOptions;

procedure UpdateTreeBitmap(Bitmap: TBitmap; Expanded, Hot: Boolean);
var
  Image: TBitmap;
  W, H, Stroke, X, Y, Pad: Integer;
  Border, Ink: TColor;
begin
  if Bitmap = nil then Exit;
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W < 7) or (H < 7) then Exit;
  Stroke := Max(1, (Min(W, H) + 4) div 9);
  X := (W - Stroke) div 2;
  Y := (H - Stroke) div 2;
  Pad := 2 * Stroke;
  Border := TColor(EdgeColor);
  Ink := TColor(ItemText);
  if Hot then
  begin
    Border := HotEdge;
    Ink := TColor(Foreground);
  end;
  if (Bitmap.TransparentColor = TreeGlyphKey) and
    (Bitmap.Canvas.Pixels[X, 0] = Border) and
    (Bitmap.Canvas.Pixels[X, Y] = Ink) then Exit;

  Image := TBitmap.Create;
  try
    Image.PixelFormat := pf24bit;
    Image.SetSize(W, H);
    with Image.Canvas do
    begin
      Brush.Color := TreeGlyphKey;
      FillRect(Rect(0, 0, W, H));
      Brush.Color := Border;
      FillRect(Rect(Stroke, 0, W - Stroke, H));
      FillRect(Rect(0, Stroke, W, H - Stroke));
      Brush.Color := Surface;
      FillRect(Rect(Stroke, Stroke, W - Stroke, H - Stroke));
      Brush.Color := Ink;
      FillRect(Rect(Pad, Y, W - Pad, Y + Stroke));
      if not Expanded then FillRect(Rect(X, Pad, X + Stroke, H - Pad));
    end;
    Image.TransparentColor := TreeGlyphKey;
    Image.Transparent := True;
    Image.Mask(TreeGlyphKey);
    Bitmap.Assign(Image);
  finally
    Image.Free;
  end;
end;

procedure StyleVirtualTreeGlyphs(Control: TWinControl; Dark: Boolean);
var
  Tree: TVirtualTreeAccess;
  Style: TVTButtonStyle;
begin
  if not (Control is TBaseVirtualTree) or
    (csDesigning in Control.ComponentState) or (csDestroying in Control.ComponentState) then Exit;
  Tree := TVirtualTreeAccess(Control);
  if Tree.PlusBM = nil then Exit;
  if Dark and (Tree.ButtonStyle = bsRectangle) and (Tree.ButtonFillMode = fmTreeColor) and
    (toThemeAware in TVirtualTreeOptionsAccess(Tree.TreeOptions).PaintOptions) and
    not (toUseExplorerTheme in TVirtualTreeOptionsAccess(Tree.TreeOptions).PaintOptions) then
  begin
    UpdateTreeBitmap(Tree.PlusBM, False, False);
    UpdateTreeBitmap(Tree.MinusBM, True, False);
    UpdateTreeBitmap(Tree.HotPlusBM, False, True);
    UpdateTreeBitmap(Tree.HotMinusBM, True, True);
  end
  else if Tree.PlusBM.TransparentColor = TreeGlyphKey then
  begin
    Style := Tree.ButtonStyle;
    if Style = bsRectangle then Tree.ButtonStyle := bsTriangle
    else Tree.ButtonStyle := bsRectangle;
    Tree.ButtonStyle := Style;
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
begin
  if not FileExists(SettingsFile) then Exit;
  Config := TMemIniFile.Create(SettingsFile);
  try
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
  finally
    Config.Free;
  end;
end;

procedure SaveSettings;
var
  Config: TMemIniFile;
  Option: TDarkOption;
begin
  Config := TMemIniFile.Create(SettingsFile);
  try
    Config.WriteString('IDE', 'Mode', ModeNames[IDEMode]);
    Config.WriteBool('IDE', 'LightDesignerGrid', LightDesignerGrid);
    Config.WriteBool('IDE', 'TealInspectorText', TealInspectorText);
    Config.WriteString('IDE', 'Renderer', RendererNames[IDERenderer]);
    for Option in TDarkOption do
      Config.WriteBool('VisualOptions', OptionKeys[Option], Option in IDEVisualOptions);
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
  LazDark.Initialize(IDEMode, RendererControls(IDERenderer, DefaultNativeControls),
    IDEVisualOptions);
  for M in TDarkMode do ModeCommands[M].Checked := M = IDEMode;
  for R := Low(TIDERenderer) to High(TIDERenderer) do
    RendererCommands[R].Checked := R = IDERenderer;
end;

procedure ChangeSettings(Mode: TDarkMode; Renderer: TIDERenderer; Options: TDarkOptions;
  LightGrid, TealInspector: Boolean);
var
  AppearanceChange, IDEChange: Boolean;
begin
  AppearanceChange := (Mode <> IDEMode) or (Renderer <> IDERenderer) or (Options <> IDEVisualOptions);
  IDEChange := (LightGrid <> LightDesignerGrid) or (TealInspector <> TealInspectorText);
  if not AppearanceChange and not IDEChange then Exit;
  LightDesignerGrid := LightGrid;
  TealInspectorText := TealInspector;
  if AppearanceChange then
  begin
    IDEVisualOptions := Options;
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
    if Sender = ModeCommands[M] then ChangeSettings(M, IDERenderer, IDEVisualOptions, LightDesignerGrid, TealInspectorText);
  for R := Low(TIDERenderer) to High(TIDERenderer) do
    if Sender = RendererCommands[R] then ChangeSettings(IDEMode, R, IDEVisualOptions, LightDesignerGrid, TealInspectorText);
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
  FChecks[doStyleFileDialogs] := StyleFileDialogs;
  FChecks[doMatchMenuBar] := MatchMenuBar;
  FChecks[doNoStatusBarFill] := NoStatusBarFill;
  AppearanceBox.Clear;
  RendererBox.Clear;
  for M in TDarkMode do AppearanceBox.Items.Add(ModeNames[M]);
  for R := Low(TIDERenderer) to High(TIDERenderer) do RendererBox.Items.Add(RendererNames[R]);
end;

procedure TLazDarkOptionsFrame.ReadSettings(AOptions: TAbstractIDEOptions);
begin
  { A caller may open the Environment group alone. Only offer navigation
    when this dialog actually contains the editor pages. }
  ColorsButton.Visible := FDialog.FindEditor(GroupEditor, EdtOptionsColors) <> nil;
  SchemeLabel.Visible := ColorsButton.Visible;
  AppearanceBox.ItemIndex := Ord(IDEMode) - Ord(Low(TDarkMode));
  RendererBox.ItemIndex := Ord(IDERenderer) - Ord(Low(TIDERenderer));
  DisplayOptions(IDEVisualOptions);
  LightGridDots.Checked := LightDesignerGrid;
  InspectorTeal.Checked := TealInspectorText;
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

procedure TLazDarkOptionsFrame.SelectionChanged(Sender: TObject);
begin
  if not FReading then DoOnChange;
end;

procedure TLazDarkOptionsFrame.WriteSettings(AOptions: TAbstractIDEOptions);
var
  Option: TDarkOption;
  Options: TDarkOptions;
begin
  if (AppearanceBox.ItemIndex < 0) or (RendererBox.ItemIndex < 0) then Exit;
  Options := [];
  for Option in TDarkOption do
    if FChecks[Option].Checked then Include(Options, Option);
  ChangeSettings(TDarkMode(AppearanceBox.ItemIndex + Ord(Low(TDarkMode))),
    TIDERenderer(RendererBox.ItemIndex + Ord(Low(TIDERenderer))), Options,
    LightGridDots.Checked, InspectorTeal.Checked);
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
  UpdateVirtualTreeGlyphs := @StyleVirtualTreeGlyphs;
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
  UpdateVirtualTreeGlyphs := nil;
  InspectorGridClass := nil;

end.
