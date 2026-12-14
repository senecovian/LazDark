{ Copyright (c) 2026 Senecovian <senecovian@gmail.com> }
{ LGPL-2.1-or-later with the linking exception in LICENSE }
unit LazDarkEdges;

{$mode objfpc}{$H+}

interface

{$IFDEF LCLWin32}

uses Windows;

function EdgeMessage(Msg: UINT): Boolean;
function HandleScrollBarPaint(Wnd: HWND; Msg: UINT; W: WPARAM): Boolean;
procedure RefreshScrollBar(Wnd: HWND; Msg: UINT; W: WPARAM; L: LPARAM);
function HandleScrollFramePaint(Wnd: HWND; W: WPARAM; Border, Edit: Boolean): Boolean;
procedure PaintEdges(Wnd: HWND; Msg: UINT; W: WPARAM; L: LPARAM;
  Standalone, Border: Boolean; Edit: Boolean);
procedure PaintBevel(DC: HDC; var Bounds: TRect; Edge, Sides: Cardinal);

{$ENDIF}

implementation

{$IFDEF LCLWin32}

uses Types, Themes, Math, Win32Int, LazDarkNative, LazDarkTheme, LazDark;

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

function ReadBar(Wnd: HWND; ID: Integer; const Origin: TRect;
  out Bar: TScrollBarInfo): Boolean;
begin
  Bar := Default(TScrollBarInfo);
  Bar.Size := SizeOf(Bar);
  Result := GetScrollBarInfo(Wnd, ID, Bar) and
    (Bar.State[0] and STATE_SYSTEM_INVISIBLE = 0) and
    not IsRectEmpty(Bar.Bounds);
  if Result then Windows.OffsetRect(Bar.Bounds, -Origin.Left, -Origin.Top);
end;

procedure DrawBarParts(DC: HDC; const Bar: TScrollBarInfo; const Mouse: TPoint;
  Vertical, Focused: Boolean; Dpi: Integer);
var
  Extent, Arrow, ThumbStart, ThumbEnd, TrackEnd: Integer;
  FirstArrow, LastArrow, Thumb, FirstTrack, LastTrack: TThemedScrollBar;

  procedure Part(Index, A, B: Integer; Kind: TThemedScrollBar);
  var
    R: TRect;
    State: Integer;
  begin
    if (B <= A) or (Bar.State[Index] and STATE_SYSTEM_INVISIBLE <> 0) then Exit;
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
    DrawScrollBarElement(DC, ThemeServices.GetElementDetails(
      TThemedScrollBar(Ord(Kind) + State)), R, nil, Dpi);
    if Focused and (Index = 3) and (State <> 3) then Windows.DrawFocusRect(DC, R);
  end;

begin
  Windows.FillRect(DC, Bar.Bounds, DarkBrush(COLOR_SCROLLBAR));
  if Vertical then
  begin
    Extent := Bar.Bounds.Height;
    FirstArrow := tsArrowBtnUpNormal;
    LastArrow := tsArrowBtnDownNormal;
    Thumb := tsThumbBtnVertNormal;
    FirstTrack := tsUpperTrackVertNormal;
    LastTrack := tsLowerTrackVertNormal;
  end
  else
  begin
    Extent := Bar.Bounds.Width;
    FirstArrow := tsArrowBtnLeftNormal;
    LastArrow := tsArrowBtnRightNormal;
    Thumb := tsThumbBtnHorzNormal;
    FirstTrack := tsUpperTrackHorzNormal;
    LastTrack := tsLowerTrackHorzNormal;
  end;
  Arrow := EnsureRange(Bar.ArrowSize, 0, Extent div 2);
  TrackEnd := Extent - Arrow;
  ThumbStart := EnsureRange(Bar.ThumbStart, Arrow, TrackEnd);
  ThumbEnd := EnsureRange(Bar.ThumbEnd, ThumbStart, TrackEnd);
  if Bar.State[3] and STATE_SYSTEM_INVISIBLE <> 0 then
    ThumbEnd := ThumbStart;
  Part(1, 0, Arrow, FirstArrow);
  Part(2, Arrow, ThumbStart, FirstTrack);
  Part(3, ThumbStart, ThumbEnd, Thumb);
  Part(4, ThumbEnd, TrackEnd, LastTrack);
  Part(5, TrackEnd, Extent, LastArrow);
end;

procedure DrawBar(Wnd: HWND; DC: HDC; const Origin: TRect;
  const Bar: TScrollBarInfo; Vertical, Focused: Boolean);
var
  Buffer: HDC;
  Bitmap: HBITMAP;
  Previous: HGDIOBJ;
  LocalBar: TScrollBarInfo;
  Mouse, LocalMouse: TPoint;
  Dpi: Integer;
begin
  if IsRectEmpty(Bar.Bounds) then Exit;
  if GetCursorPos(Mouse) then
  begin
    Dec(Mouse.X, Origin.Left);
    Dec(Mouse.Y, Origin.Top);
  end
  else Mouse := Point(-1, -1);
  Dpi := Win32Int.GetDpiForWindow(Wnd);
  Buffer := CreateCompatibleDC(DC);
  if Buffer <> 0 then
  try
    Bitmap := CreateCompatibleBitmap(DC, Bar.Bounds.Width, Bar.Bounds.Height);
    if Bitmap <> 0 then
    try
      Previous := Windows.SelectObject(Buffer, Bitmap);
      if Previous <> 0 then
      try
        LocalBar := Bar;
        Windows.OffsetRect(LocalBar.Bounds, -Bar.Bounds.Left, -Bar.Bounds.Top);
        LocalMouse := Point(Mouse.X - Bar.Bounds.Left, Mouse.Y - Bar.Bounds.Top);
        DrawBarParts(Buffer, LocalBar, LocalMouse, Vertical, Focused, Dpi);
        if Windows.BitBlt(DC, Bar.Bounds.Left, Bar.Bounds.Top,
          Bar.Bounds.Width, Bar.Bounds.Height, Buffer, 0, 0, SRCCOPY) then Exit;
      finally
        Windows.SelectObject(Buffer, Previous);
      end;
    finally
      Windows.DeleteObject(Bitmap);
    end;
  finally
    DeleteDC(Buffer);
  end;
  DrawBarParts(DC, Bar, Mouse, Vertical, Focused, Dpi);
end;

function StandaloneBar(Wnd: HWND; out Info: TWindowInfo;
  out Bar: TScrollBarInfo): Boolean;
begin
  Info := Default(TWindowInfo);
  Info.cbSize := SizeOf(Info);
  Result := not (wsScrollBar in NativeStyles) and GetWindowInfo(Wnd, @Info) and
    (Info.dwStyle and WS_CHILD <> 0) and
    (Info.dwStyle and (SBS_SIZEBOX or SBS_SIZEGRIP) = 0) and
    (Info.dwExStyle and WS_EX_LAYOUTRTL = 0) and
    ReadBar(Wnd, OBJID_CLIENT, Info.rcClient, Bar);
end;

function HandleScrollBarPaint(Wnd: HWND; Msg: UINT; W: WPARAM): Boolean;
var
  Info: TWindowInfo;
  Bar: TScrollBarInfo;
  PS: TPaintStruct;
  DC: HDC;
  OwnDC: Boolean;
begin
  Result := False;
  if (Msg <> WM_PAINT) and (Msg <> WM_PRINTCLIENT) and
    (Msg <> WM_ERASEBKGND) then Exit;
  if not StandaloneBar(Wnd, Info, Bar) then Exit;
  if Msg = WM_ERASEBKGND then Exit(True);
  OwnDC := (Msg = WM_PAINT) and (W = 0);
  if OwnDC then DC := BeginPaint(Wnd, @PS) else DC := HDC(W);
  try
    if DC = 0 then Exit;
    DrawBar(Wnd, DC, Info.rcClient, Bar, Info.dwStyle and SBS_VERT <> 0,
      GetFocus = Wnd);
    Result := True;
  finally
    if OwnDC then EndPaint(Wnd, PS);
  end;
end;

procedure RefreshScrollBar(Wnd: HWND; Msg: UINT; W: WPARAM; L: LPARAM);
var
  Track: Windows.TTrackMouseEvent;
begin
  if (wsScrollBar in NativeStyles) or
    (GetWindowLong(Wnd, GWL_STYLE) and (SBS_SIZEBOX or SBS_SIZEGRIP) <> 0) then Exit;
  case Msg of
    WM_MOUSEMOVE:
      begin
        Track := Default(Windows.TTrackMouseEvent);
        Track.cbSize := SizeOf(Track);
        Track.dwFlags := TME_LEAVE;
        Track.hwndTrack := Wnd;
        Windows.TrackMouseEvent(Track);
      end;
    SBM_SETPOS: if L = 0 then Exit;
    SBM_SETRANGE: Exit;
    SBM_SETSCROLLINFO: if W = 0 then Exit;
    SBM_SETRANGEREDRAW, SBM_ENABLE_ARROWS, WM_MOUSELEAVE, WM_LBUTTONDOWN,
    WM_LBUTTONUP, WM_CAPTURECHANGED, WM_ENABLE, WM_SETFOCUS, WM_KILLFOCUS,
    WM_KEYDOWN, WM_KEYUP, WM_SIZE: ;
    else Exit;
  end;
  InvalidateRect(Wnd, nil, False);
end;

function EdgeMessage(Msg: UINT): Boolean;
begin
  case Msg of
    WM_NCPAINT, WM_PRINT, WM_PAINT, WM_ENABLE, WM_SETFOCUS, WM_KILLFOCUS: Result := True;
    WM_PRINTCLIENT, WM_HSCROLL, WM_VSCROLL, WM_MOUSEWHEEL, WM_NCMOUSEMOVE,
    WM_NCMOUSELEAVE, WM_NCLBUTTONDOWN, WM_NCLBUTTONUP, WM_CAPTURECHANGED: Result := not (wsScrollBar in NativeStyles);
    else Result := False;
  end;
end;

function PaintWindowEdges(Wnd: HWND; Msg: UINT; W: WPARAM; L: LPARAM;
  Standalone, Border, Edit, OwnFrame: Boolean): Boolean;
var
  Info: TWindowInfo;
  V, H: TScrollBarInfo;
  HasV, HasH, OwnDC: Boolean;
  DC: HDC;
  Saved, Gaps: Integer;
  R: TRect;
  Color: COLORREF;
  Active: Boolean;
  Region: HRGN;

begin
  Result := False;
  if (Msg = WM_NCMOUSEMOVE) or (Msg = WM_NCMOUSELEAVE) then Border := False;
  if (Msg = WM_PRINTCLIENT) and not Standalone then Exit;
  if (Msg = WM_PRINT) and (L and PRF_NONCLIENT = 0) then Exit;
  if Standalone and (wsScrollBar in NativeStyles) then Exit;
  Info := Default(TWindowInfo);
  Info.cbSize := SizeOf(Info);
  if not GetWindowInfo(Wnd, @Info) or (Info.dwStyle and WS_CHILD = 0) then Exit;
  if Standalone then
  begin
    if (Info.dwStyle and (SBS_SIZEBOX or SBS_SIZEGRIP) <> 0) or
      not ReadBar(Wnd, OBJID_CLIENT, Info.rcWindow, V) then Exit;
    HasV := Info.dwStyle and SBS_VERT <> 0;
    HasH := not HasV;
    if HasH then H := V;
  end
  else
  begin
    Border := Border and ((Info.dwExStyle and WS_EX_CLIENTEDGE <> 0) or
      (Info.dwStyle and WS_BORDER <> 0));
    HasV := (Info.dwStyle and WS_VSCROLL <> 0) and
      ReadBar(Wnd, OBJID_VSCROLL, Info.rcWindow, V);
    HasH := (Info.dwStyle and WS_HSCROLL <> 0) and
      ReadBar(Wnd, OBJID_HSCROLL, Info.rcWindow, H);
    if not Border and not (HasV and HasH) and
      ((wsScrollBar in NativeStyles) or not (HasV or HasH)) then Exit;
  end;

  if OwnFrame then
  begin
    if Standalone or (wsScrollBar in NativeStyles) or not (HasV or HasH) or
      (Info.dwStyle and (WS_DLGFRAME or WS_THICKFRAME) <> 0) or
      (Info.dwExStyle and (WS_EX_DLGMODALFRAME or WS_EX_WINDOWEDGE or
        WS_EX_STATICEDGE or WS_EX_LAYOUTRTL) <> 0) then Exit;
    if not Border and ((Info.dwStyle and WS_BORDER <> 0) or
      (Info.dwExStyle and WS_EX_CLIENTEDGE <> 0)) then Exit;
    if ((Info.dwStyle and WS_VSCROLL <> 0) and not HasV) or
      ((Info.dwStyle and WS_HSCROLL <> 0) and not HasH) then Exit;
  end;

  OwnDC := (Msg <> WM_PRINT) and (Msg <> WM_PRINTCLIENT);
  if OwnFrame then
  begin
    if W = 1 then
      DC := GetDCEx(Wnd, 0, DCX_WINDOW or DCX_CACHE or DCX_CLIPSIBLINGS)
    else
    begin
      if W = 0 then Exit;
      Region := CreateRectRgn(0, 0, 0, 0);
      if Region = 0 then Exit;
      if CombineRgn(Region, HRGN(W), 0, RGN_COPY) = 0 then
      begin
        Windows.DeleteObject(Region);
        Exit;
      end;
      DC := GetDCEx(Wnd, Region, DCX_WINDOW or DCX_CACHE or
        DCX_CLIPSIBLINGS or DCX_INTERSECTRGN);
      if DC = 0 then Windows.DeleteObject(Region);
    end;
  end
  else if OwnDC then DC := GetWindowDC(Wnd)
  else DC := HDC(W);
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
        if OwnFrame then
        begin
          Gaps := SaveDC(DC);
          if Gaps = 0 then Exit;
          try
            if HasV then ExcludeClipRect(DC, V.Bounds.Left, V.Bounds.Top,
              V.Bounds.Right, V.Bounds.Bottom);
            if HasH then ExcludeClipRect(DC, H.Bounds.Left, H.Bounds.Top,
              H.Bounds.Right, H.Bounds.Bottom);
            Windows.FillRect(DC, Rect(0, 0, Info.rcWindow.Width,
              Info.rcWindow.Height), DarkBrush(COLOR_BTNFACE));
          finally
            RestoreDC(DC, Gaps);
          end;
        end;
        if HasV and HasH then
          Windows.FillRect(DC, Rect(V.Bounds.Left, H.Bounds.Top, V.Bounds.Right,
            H.Bounds.Bottom), DarkBrush(COLOR_SCROLLBAR));
        if Border then
        begin
          R := Rect(0, 0, Info.rcWindow.Width, Info.rcWindow.Height);
          Active := IsWindowEnabled(Wnd) and not (Edit and (Info.dwStyle and ES_READONLY <> 0));
          Color := EdgeColor;
          if not IsWindowEnabled(Wnd) then Color := DisabledEdge
          else if Active and (GetFocus = Wnd) then Color := HotEdge;
          SetDCBrushColor(DC, Color);
          Windows.FrameRect(DC, R, GetStockObject(18));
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
        if HasV then DrawBar(Wnd, DC, Info.rcWindow, V, True, Standalone and (GetFocus = Wnd));
        if HasH then DrawBar(Wnd, DC, Info.rcWindow, H, False, Standalone and (GetFocus = Wnd));
      end;
      Result := True;
    finally
      RestoreDC(DC, Saved);
    end;
  finally
    if OwnDC then ReleaseDC(Wnd, DC);
  end;
end;

function HandleScrollFramePaint(Wnd: HWND; W: WPARAM; Border, Edit: Boolean): Boolean;
begin
  Result := PaintWindowEdges(Wnd, WM_NCPAINT, W, 0, False, Border, Edit, True);
end;

procedure PaintEdges(Wnd: HWND; Msg: UINT; W: WPARAM; L: LPARAM;
  Standalone, Border: Boolean; Edit: Boolean);
begin
  PaintWindowEdges(Wnd, Msg, W, L, Standalone, Border, Edit, False);
end;

{$ENDIF}

end.
