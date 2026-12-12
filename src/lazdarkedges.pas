{ Copyright (c) 2026 Senecovian <senecovian@gmail.com> }
{ LGPL-2.1-or-later with the linking exception in LICENSE }
unit LazDarkEdges;

{$mode objfpc}{$H+}

interface

uses Windows;

function EdgeMessage(Msg: UINT): Boolean;
procedure PaintEdges(Wnd: HWND; Msg: UINT; W: WPARAM; L: LPARAM;
  Standalone, Border: Boolean; Edit: Boolean);
procedure PaintBevel(DC: HDC; var Bounds: TRect; Edge, Sides: Cardinal);

implementation

uses Types, Themes, LazDarkNative, LazDarkTheme, LazDark;

const
  OBJID_HSCROLL = -6;
  OBJID_VSCROLL = -5;
  OBJID_CLIENT = -4;
  STATE_SYSTEM_UNAVAILABLE = 1;
  STATE_SYSTEM_PRESSED = 8;
  STATE_SYSTEM_INVISIBLE = $8000;
  WM_NCMOUSELEAVE = $02A2;

type
  TScrollBarInfo = record
    Size: DWORD;
    Bounds: TRect;
    ArrowSize, ThumbStart, ThumbEnd, Reserved: Integer;
    State: array[0..5] of DWORD;
  end;

function GetScrollBarInfo(Wnd: HWND; ObjectID: LongInt; var Info: TScrollBarInfo): BOOL;
  stdcall; external 'user32' name 'GetScrollBarInfo';

procedure PaintBevel(DC: HDC; var Bounds: TRect; Edge, Sides: Cardinal);
var
  Interior: TRect;

  procedure Band(Raised: Boolean; FlatColor: Integer);
  var
    Leading, Trailing: HBRUSH;
  begin
    if doFlatBevels in GetVisualOptions then
    begin
      Leading := DarkBrush(FlatColor);
      Trailing := Leading;
    end
    else if Raised then
    begin
      Leading := DarkBrush(COLOR_MENUHILIGHT);
      Trailing := DarkBrush(COLOR_3DDKSHADOW);
    end
    else
    begin
      Leading := DarkBrush(COLOR_3DDKSHADOW);
      Trailing := DarkBrush(COLOR_MENUHILIGHT);
    end;
    with Interior do
    begin
      if Sides and BF_LEFT <> 0 then Windows.FillRect(DC, Rect(Left, Top, Left+1, Bottom), Leading);
      if Sides and BF_RIGHT <> 0 then Windows.FillRect(DC, Rect(Right-1, Top, Right, Bottom), Trailing);
      if Sides and BF_TOP <> 0 then Windows.FillRect(DC, Rect(Left, Top, Right, Top+1), Leading);
      if Sides and BF_BOTTOM <> 0 then Windows.FillRect(DC, Rect(Left, Bottom-1, Right, Bottom), Trailing);
      if Sides and BF_LEFT <> 0 then Inc(Left);
      if Sides and BF_RIGHT <> 0 then Dec(Right);
      if Sides and BF_TOP <> 0 then Inc(Top);
      if Sides and BF_BOTTOM <> 0 then Dec(Bottom);
    end;
  end;

begin
  Interior := Bounds;
  if Edge and (BDR_RAISEDOUTER or BDR_SUNKENOUTER) <> 0 then
    Band(Edge and BDR_RAISEDOUTER <> 0, COLOR_BTNSHADOW);
  if Edge and (BDR_RAISEDINNER or BDR_SUNKENINNER) <> 0 then
    Band(Edge and BDR_RAISEDINNER <> 0, COLOR_WINDOW);
  if Sides and BF_MIDDLE <> 0 then Windows.FillRect(DC, Interior, DarkBrush(COLOR_BTNFACE));
  if Sides and BF_ADJUST <> 0 then Bounds := Interior;
end;

{ Ask USER32 for the actual thumb and arrow rectangles. Windows still owns
  hit testing, capture, auto-repeat, ranges and scrolling notifications. }
procedure DrawBar(DC: HDC; const Origin: TRect; const Bar: TScrollBarInfo; Vertical, Focused: Boolean);
var
  Mouse: TPoint;
  Extent: Integer;

  procedure Part(Index, A, B: Integer; Kind: TThemedScrollBar);
  var
    R: TRect;
    State: Integer;
  begin
    if (B <= A) or (A < 0) or (B > Extent) then Exit;
    R := Bar.Bounds;
    if Vertical then
    begin
      R.Bottom := R.Top + B;
      Inc(R.Top, A);
    end
    else
    begin
      R.Right := R.Left + B;
      Inc(R.Left, A);
    end;
    if (Bar.State[Index] or Bar.State[0]) and STATE_SYSTEM_UNAVAILABLE <> 0 then State := 3
    else if Bar.State[Index] and STATE_SYSTEM_PRESSED <> 0 then State := 2
    else if PtInRect(R, Mouse) then State := 1
    else State := 0;
    ThemeServices.DrawElement(DC, ThemeServices.GetElementDetails(
      TThemedScrollBar(Ord(Kind) + State)), R);
    if Focused and (Index = 3) then DrawFocusRect(DC, R);
  end;

begin
  GetCursorPos(Mouse);
  Dec(Mouse.X, Origin.Left);
  Dec(Mouse.Y, Origin.Top);
  Windows.FillRect(DC, Bar.Bounds, DarkBrush(COLOR_SCROLLBAR));
  if Vertical then
  begin
    Extent := Bar.Bounds.Height;
    Part(1, 0, Bar.ArrowSize, tsArrowBtnUpNormal);
    Part(5, Extent - Bar.ArrowSize, Extent, tsArrowBtnDownNormal);
    Part(3, Bar.ThumbStart, Bar.ThumbEnd, tsThumbBtnVertNormal);
  end
  else
  begin
    Extent := Bar.Bounds.Width;
    Part(1, 0, Bar.ArrowSize, tsArrowBtnLeftNormal);
    Part(5, Extent - Bar.ArrowSize, Extent, tsArrowBtnRightNormal);
    Part(3, Bar.ThumbStart, Bar.ThumbEnd, tsThumbBtnHorzNormal);
  end;
end;

function EdgeMessage(Msg: UINT): Boolean;
begin
  case Msg of
    WM_NCPAINT, WM_PRINT, WM_PAINT, WM_ENABLE, WM_SETFOCUS, WM_KILLFOCUS,
    WM_MOUSEMOVE, WM_MOUSELEAVE: Result := True;
    WM_PRINTCLIENT, WM_HSCROLL, WM_VSCROLL, WM_MOUSEWHEEL, WM_NCMOUSEMOVE,
    WM_NCMOUSELEAVE, WM_CAPTURECHANGED: Result := not (wsScrollBar in NativeStyles);
    else Result := False;
  end;
end;

procedure PaintEdges(Wnd: HWND; Msg: UINT; W: WPARAM; L: LPARAM;
  Standalone, Border: Boolean; Edit: Boolean);
var
  Info: TWindowInfo;
  V, H: TScrollBarInfo;
  HasV, HasH, OwnDC: Boolean;
  DC: HDC;
  Saved: Integer;
  R: TRect;
  Track: TTrackMouseEvent;
  Cursor: TPoint;
  Color: COLORREF;
  Active: Boolean;

  function ReadBar(ID: Integer; out Bar: TScrollBarInfo): Boolean;
  begin
    Bar := Default(TScrollBarInfo);
    Bar.Size := SizeOf(Bar);
    Result := GetScrollBarInfo(Wnd, ID, Bar) and
      (Bar.State[0] and STATE_SYSTEM_INVISIBLE = 0);
    if Result then Windows.OffsetRect(Bar.Bounds, -Info.rcWindow.Left, -Info.rcWindow.Top);
  end;

begin
  if (Msg = WM_MOUSEMOVE) or (Msg = WM_MOUSELEAVE) then
  begin
    if not Border then Exit;
    if Msg = WM_MOUSEMOVE then
    begin
      if GetPropW(Wnd, 'LazDark.HotBorder') <> 0 then Exit;
      Track := Default(TTrackMouseEvent);
      Track.cbSize := SizeOf(Track);
      Track.dwFlags := TME_LEAVE;
      Track.hwndTrack := Wnd;
      if TrackMouseEvent(Track) then SetPropW(Wnd, 'LazDark.HotBorder', 1);
    end
    else RemovePropW(Wnd, 'LazDark.HotBorder');
  end;
  if (Msg = WM_PRINTCLIENT) and not Standalone then Exit;
  if (Msg = WM_PRINT) and (L and PRF_NONCLIENT = 0) then Exit;
  if Standalone and (wsScrollBar in NativeStyles) then Exit;
  Info := Default(TWindowInfo);
  Info.cbSize := SizeOf(Info);
  if not GetWindowInfo(Wnd, @Info) or (Info.dwStyle and WS_CHILD = 0) then Exit;
  if Standalone then
  begin
    if (Info.dwStyle and (SBS_SIZEBOX or SBS_SIZEGRIP) <> 0) or
      not ReadBar(OBJID_CLIENT, V) then Exit;
    HasV := Info.dwStyle and SBS_VERT <> 0;
    HasH := not HasV;
    if HasH then H := V;
  end
  else
  begin
    Border := Border and ((Info.dwExStyle and WS_EX_CLIENTEDGE <> 0) or
      (Info.dwStyle and WS_BORDER <> 0));
    HasV := (Info.dwStyle and WS_VSCROLL <> 0) and ReadBar(OBJID_VSCROLL, V);
    HasH := (Info.dwStyle and WS_HSCROLL <> 0) and ReadBar(OBJID_HSCROLL, H);
    if not Border and not (HasV and HasH) and ((wsScrollBar in NativeStyles) or not (HasV or HasH)) then Exit;
  end;
  OwnDC := (Msg <> WM_PRINT) and (Msg <> WM_PRINTCLIENT);
  if OwnDC then DC := GetWindowDC(Wnd) else DC := HDC(W);
  if DC = 0 then Exit;
  try
    Saved := SaveDC(DC);
    if Saved = 0 then Exit;
    try
      if not Standalone then
      begin
        R := Info.rcClient;
        Windows.OffsetRect(R, -Info.rcWindow.Left, -Info.rcWindow.Top);
        ExcludeClipRect(DC, R.Left, R.Top, R.Right, R.Bottom);
        if HasV and HasH then
          Windows.FillRect(DC, Rect(V.Bounds.Left, H.Bounds.Top, V.Bounds.Right,
            H.Bounds.Bottom), DarkBrush(COLOR_SCROLLBAR));
        if Border then
        begin
          R := Rect(0, 0, Info.rcWindow.Width, Info.rcWindow.Height);
          Active := IsWindowEnabled(Wnd) and not (Edit and (Info.dwStyle and ES_READONLY <> 0));
          Color := EdgeColor;
          if not IsWindowEnabled(Wnd) then Color := DisabledEdge
          else if Active and ((GetFocus = Wnd) or
            (GetCursorPos(Cursor) and PtInRect(Info.rcWindow, Cursor))) then Color := HotEdge;
          SetDCBrushColor(DC, Color);
          Windows.FrameRect(DC, R, GetStockObject(18)); // DC_BRUSH
          if Info.dwExStyle and WS_EX_CLIENTEDGE <> 0 then
          begin
            InflateRect(R, -1, -1);
            Windows.FrameRect(DC, R, DarkBrush(COLOR_BTNFACE));
            if Active and Edit and (doEditAccent in GetVisualOptions) and (GetFocus = Wnd) then
            begin
              R.Top := R.Bottom - 1;
              Windows.FillRect(DC, R, DarkBrush(COLOR_HOTLIGHT));
            end;
          end;
        end;
      end;
      if not (wsScrollBar in NativeStyles) then
      begin
        if HasV then DrawBar(DC, Info.rcWindow, V, True, Standalone and (GetFocus = Wnd));
        if HasH then DrawBar(DC, Info.rcWindow, H, False, Standalone and (GetFocus = Wnd));
      end;
    finally
      RestoreDC(DC, Saved);
    end;
  finally
    if OwnDC then ReleaseDC(Wnd, DC);
  end;
end;

end.
