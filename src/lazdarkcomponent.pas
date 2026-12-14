{ Copyright (c) 2026 Senecovian <senecovian@gmail.com> }
{ LGPL-2.1-or-later with the linking exception in LICENSE }
unit LazDarkComponent;

{$mode objfpc}{$H+}

interface

uses Classes, Graphics, LazDark;

type
  TDarkRenderer = (drDefault, drNative, drWin32, drCustom);

  { One configuration per application. The runtime owns all theme handling.
    This component only transfers settings on load or an explicit change. }
  TLazDark = class(TComponent)
  private
    FMode: TDarkMode;
    FRenderer: TDarkRenderer;
    FNativeControls: TNativeControls;
    FVisualOptions: TDarkOptions;
    FFeatures: TDarkFeatures;
    FAutoApply, FPending, FListening: Boolean;
    FUpdateCount: Integer;
    FOnAppearanceChanged: TNotifyEvent;
    FTealInspectorText, FWindows10Compatibility: Boolean;
    FCorners: TDarkCorners;
    FColors: array[0..2] of TColor;
    FFrameApplied: Boolean;
    function CanApply: Boolean;
    function GetActiveDark: Boolean;
    function GetSupported: Boolean;
    procedure Changed(FrameOnly: Boolean = False);
    procedure AppearanceChanged(Sender: TObject);
    procedure SetAutoApply(Value: Boolean);
    function GetFeature(Index: Integer): Boolean;
    procedure SetFeature(Index: Integer; Value: Boolean);
    procedure ApplyAppearance;
    procedure ApplyFrame;
    procedure SetMode(Value: TDarkMode);
    procedure SetRenderer(Value: TDarkRenderer);
    procedure SetNativeControls(Value: TNativeControls);
    procedure SetVisualOptions(Value: TDarkOptions);
    procedure SetTealInspectorText(Value: Boolean);
    procedure SetWindows10Compatibility(Value: Boolean);
    procedure SetCorners(Value: TDarkCorners);
    function GetColor(Index: Integer): TColor;
    procedure SetColor(Index: Integer; Value: TColor);
  protected
    procedure Loaded; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure BeginUpdate;
    procedure EndUpdate;
    procedure Apply;
    property ActiveDark: Boolean read GetActiveDark;
    property Supported: Boolean read GetSupported;
  published
    property Mode: TDarkMode read FMode write SetMode default dmSystem;
    property Renderer: TDarkRenderer read FRenderer write SetRenderer default drDefault;
    property NativeControls: TNativeControls read FNativeControls write SetNativeControls
      default DefaultIndependentControls;
    property VisualOptions: TDarkOptions read FVisualOptions write SetVisualOptions default WindowsOptions;
    property TealInspectorText: Boolean read FTealInspectorText write SetTealInspectorText default True;
    property Windows10Compatibility: Boolean read FWindows10Compatibility
      write SetWindows10Compatibility default True;
    property PreferNativePopupMenus: Boolean index 0 read GetFeature write SetFeature default True;
    property PreferNativeDialogs: Boolean index 1 read GetFeature write SetFeature default True;
    property UseExplorerTreeGlyphs: Boolean index 2 read GetFeature write SetFeature default True;
    property AutoApply: Boolean read FAutoApply write SetAutoApply default True;
    property OnAppearanceChanged: TNotifyEvent read FOnAppearanceChanged write FOnAppearanceChanged;
    property Corners: TDarkCorners read FCorners write SetCorners default dcSystem;
    property BorderColor: TColor index 0 read GetColor write SetColor default clDefault;
    property CaptionColor: TColor index 1 read GetColor write SetColor default clDefault;
    property TitleTextColor: TColor index 2 read GetColor write SetColor default clDefault;
  end;

function RendererControls(Renderer: TDarkRenderer; Custom: TNativeControls): TNativeControls;

implementation

function RendererControls(Renderer: TDarkRenderer; Custom: TNativeControls): TNativeControls;
begin
  case Renderer of
    drNative: Result := IndependentNativeControls;
    drWin32: Result := PreferWin32;
    drCustom: Result := Custom;
    else Result := DefaultIndependentControls;
  end;
end;

constructor TLazDark.Create(AOwner: TComponent);
var
  I: Integer;
begin
  inherited Create(AOwner);
  FNativeControls := DefaultIndependentControls;
  FFeatures := DefaultDarkFeatures;
  FAutoApply := True;
  FVisualOptions := WindowsOptions;
  FTealInspectorText := True;
  FWindows10Compatibility := True;
  for I := Low(FColors) to High(FColors) do FColors[I] := clDefault;
end;

destructor TLazDark.Destroy;
begin
  if FListening then LazDark.RemoveAppearanceListener(@AppearanceChanged);
  inherited Destroy;
end;

function TLazDark.GetActiveDark: Boolean;
begin
  Result := LazDark.IsDark;
end;

function TLazDark.GetSupported: Boolean;
begin
  Result := LazDark.IsSupported;
end;

procedure TLazDark.AppearanceChanged(Sender: TObject);
begin
  if CanApply and Assigned(FOnAppearanceChanged) then FOnAppearanceChanged(Self);
end;

procedure TLazDark.BeginUpdate;
begin
  Inc(FUpdateCount);
end;

procedure TLazDark.EndUpdate;
begin
  if FUpdateCount = 0 then Exit;
  Dec(FUpdateCount);
  if (FUpdateCount = 0) and FAutoApply and FPending then Apply;
end;

procedure TLazDark.Changed(FrameOnly: Boolean);
begin
  if not CanApply then Exit;
  if not FAutoApply or (FUpdateCount <> 0) then
  begin
    FPending := True;
    Exit;
  end;
  if FPending then Apply
  else if FrameOnly then ApplyFrame
  else ApplyAppearance;
end;

procedure TLazDark.SetAutoApply(Value: Boolean);
begin
  if FAutoApply = Value then Exit;
  FAutoApply := Value;
  if Value and (FUpdateCount = 0) and FPending then Apply;
end;

function TLazDark.GetFeature(Index: Integer): Boolean;
begin
  Result := TDarkFeature(Index) in FFeatures;
end;

procedure TLazDark.SetFeature(Index: Integer; Value: Boolean);
begin
  if GetFeature(Index) = Value then Exit;
  if Value then Include(FFeatures, TDarkFeature(Index))
  else Exclude(FFeatures, TDarkFeature(Index));
  Changed;
end;

function TLazDark.CanApply: Boolean;
begin
  Result := ComponentState * [csDesigning, csLoading, csReading, csDestroying] = [];
end;

procedure TLazDark.Loaded;
begin
  inherited Loaded;
  if FAutoApply then Apply
  else FPending := True;
end;

procedure TLazDark.Apply;
begin
  if not CanApply then Exit;
  if FUpdateCount <> 0 then
  begin
    FPending := True;
    Exit;
  end;
  FPending := False;
  ApplyAppearance;
  ApplyFrame;
end;

procedure TLazDark.ApplyAppearance;
begin
  if CanApply then
  begin
    if not FListening then
    begin
      LazDark.AddAppearanceListener(@AppearanceChanged);
      FListening := True;
    end;
    LazDark.SetTealInspectorText(FTealInspectorText);
    LazDark.Initialize(FMode, RendererControls(FRenderer, FNativeControls), FVisualOptions,
      FWindows10Compatibility, FFeatures);
  end;
end;

procedure TLazDark.ApplyFrame;
begin
  if not CanApply then Exit;
  if not FFrameApplied and (FCorners = dcSystem) and (FColors[0] = clDefault)
    and (FColors[1] = clDefault) and (FColors[2] = clDefault) then Exit;
  LazDark.SetDarkFrame(FCorners, FColors[0], FColors[1], FColors[2]);
  FFrameApplied := True;
end;

procedure TLazDark.SetMode(Value: TDarkMode);
begin
  if FMode = Value then Exit;
  FMode := Value;
  Changed;
end;

procedure TLazDark.SetRenderer(Value: TDarkRenderer);
begin
  if FRenderer = Value then Exit;
  FRenderer := Value;
  Changed;
end;

procedure TLazDark.SetNativeControls(Value: TNativeControls);
begin
  if FNativeControls = Value then Exit;
  FNativeControls := Value;
  if FRenderer = drCustom then Changed;
end;

procedure TLazDark.SetVisualOptions(Value: TDarkOptions);
begin
  if FVisualOptions = Value then Exit;
  FVisualOptions := Value;
  Changed;
end;

procedure TLazDark.SetTealInspectorText(Value: Boolean);
begin
  if FTealInspectorText = Value then Exit;
  FTealInspectorText := Value;
  Changed;
end;

procedure TLazDark.SetWindows10Compatibility(Value: Boolean);
begin
  if FWindows10Compatibility = Value then Exit;
  FWindows10Compatibility := Value;
  Changed;
end;

procedure TLazDark.SetCorners(Value: TDarkCorners);
begin
  if FCorners = Value then Exit;
  FCorners := Value;
  Changed(True);
end;

function TLazDark.GetColor(Index: Integer): TColor;
begin
  Result := FColors[Index];
end;

procedure TLazDark.SetColor(Index: Integer; Value: TColor);
begin
  if FColors[Index] = Value then Exit;
  FColors[Index] := Value;
  Changed(True);
end;

end.
