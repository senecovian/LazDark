{ Copyright (c) 2026 Senecovian <senecovian@gmail.com> }
{ LGPL-2.1-or-later with the linking exception in LICENSE }
unit LazDarkVirtualTreeSupport;

{$mode objfpc}{$H+}

interface

procedure EnableVirtualTreeSupport;

implementation

{$IFDEF LCLWin32}

uses Classes, SysUtils, Controls, Windows, UxTheme, Win32Int,
  Laz.VirtualTrees, TmSchema, LazDark, LazDarkControls, LazDarkTheme, LazDarkNative;

type
  TVirtualTreeAccess = class(TBaseVirtualTree);
  TVirtualTreeOptionsAccess = class(TCustomVirtualTreeOptions);

  TNativeTreeTracker = class(TComponent)
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  end;

var
  NativeGlyphTrees, NativeGlyphThemes, NativeExplorerThemes: TFPList;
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
      if Result <> 0 then NativeExplorerThemes.Add(Pointer(PtrUInt(Result)))
      else Result := PreviousOpenTheme(Wnd, ClassName);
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
  if (Result = S_OK) and (GetCurrentThreadId = MainThreadID) and
    (NativeGlyphThemes <> nil) then
  begin
    NativeGlyphThemes.Remove(Pointer(PtrUInt(Theme)));
    NativeExplorerThemes.Remove(Pointer(PtrUInt(Theme)));
  end;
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
    if not IsWindows10 and (dfExplorerTreeGlyphs in GetDarkFeatures) and
      (NativeExplorerThemes.IndexOf(Pointer(PtrUInt(Theme))) >= 0) then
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
    (IsWindows10 or not (dfExplorerTreeGlyphs in GetDarkFeatures) or
    not (toUseExplorerTheme in Options.PaintOptions)) then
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

procedure EnableVirtualTreeSupport;
begin
  if (NativeGlyphTrees <> nil) or (GetCurrentThreadId <> MainThreadID) then Exit;
  if Assigned(UxTheme.OpenThemeData) and Assigned(UxTheme.CloseThemeData) and
    Assigned(UxTheme.DrawThemeBackground) and Assigned(UxTheme.GetThemePartSize) then
  begin
    NativeGlyphTrees := TFPList.Create;
    NativeGlyphThemes := TFPList.Create;
    NativeExplorerThemes := TFPList.Create;
    NativeTreeTracker := TNativeTreeTracker.Create(nil);
    PreviousOpenTheme := UxTheme.OpenThemeData;
    PreviousCloseTheme := UxTheme.CloseThemeData;
    PreviousDrawTheme := UxTheme.DrawThemeBackground;
    UxTheme.OpenThemeData := @OpenNativeTreeTheme;
    UxTheme.CloseThemeData := @CloseNativeTreeTheme;
    UxTheme.DrawThemeBackground := @DrawNativeTreeTheme;
    UpdateVirtualTreeGlyphs := @StyleVirtualTreeGlyphs;
  end;
end;

finalization
  if NativeGlyphTrees <> nil then
  begin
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
    FreeAndNil(NativeExplorerThemes);
  end;

{$ELSE}

procedure EnableVirtualTreeSupport;
begin
end;

{$ENDIF}

end.
