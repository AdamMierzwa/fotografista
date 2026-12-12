unit uPreviewFit;

interface

uses
  Winapi.Windows, System.SysUtils, System.Math, System.Classes,
  System.Generics.Collections,
  Vcl.Controls, Vcl.Forms, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Graphics,
  Vcl.StdCtrls, uTitleBar;

type
  // Wspolny timer suwakow podgladu: OnChange suwaka nie przelicza podgladu
  // od razu, tylko najwyzej co 30 ms (ok. 30 klatek/s); po puszczeniu suwaka
  // ostatnia pozycja zawsze zostaje pokazana. Bez tego przy szybkim ruchu
  // podglad trzepotal (przeliczenie przy kazdym kroku, rysowanie nierowno).
  // Podpinany automatycznie przez FitPreviewToDialog - okna nie wymagaja zmian.
  TPreviewThrottle = class(TComponent)
  private
    FTimer: TTimer;
    FPB: TPaintBox;
    FHandlers: TDictionary<TTrackBar, TNotifyEvent>;
    FPending: TList<TTrackBar>;
    procedure TrackChange(Sender: TObject);
    procedure Tick(Sender: TObject);
    procedure HookIn(Root: TWinControl);
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Hook(Root: TWinControl; PB: TPaintBox);
  end;

procedure FitPreviewToDialog(Dlg: TForm; PB: TPaintBox; ImgW, ImgH: Integer); overload;
procedure FitPreviewToDialog(Dlg: TForm; Host: TWinControl; PB: TPaintBox; ImgW, ImgH: Integer); overload;
// Podpina wspolny timer suwakow w oknie (idempotentne). PB moze byc nil -
// wtedy po przeliczeniu odswiezane jest cale okno. Wolane tez z TFotoForm.DoShow.
procedure HookPreviewThrottle(Dlg: TForm; PB: TPaintBox);
// Podglad do narysowania w korektach tonalnych. Przy Prefs.ShowClipping kopia
// Work z czysta biela (R=G=B=255) na czerwono i czernia (R=G=B=0) na niebiesko;
// inaczej sam Work. Work i wynik efektu zostaja nietkniete.
function ClipMarkedPreview(Work: TBitmap): TBitmap;
// Pole wyboru w osobnym wierszu pod reszta tresci, przyciski pod nim, okno
// dopasowane do zawartosci - wg AGENTS.md: odstepy z CtrlGap, wysokosc pola
// z czcionki (jak frmDistortDlg), AlignButtonsRight + FitHeight (wzorzec
// frmWaterRippleDlg). Extra = przycisk z lewej w rzedzie OK/Anuluj albo nil.
// Wolac po FitPreviewToDialog.
procedure PlaceCheckRow(Dlg: TFotoForm; Chk: TCheckBox;
  BtnOK, BtnCancel: TButton; Extra: TButton = nil);
// Kolumna suwakow od (X, Y), szerokosc ColW: etykieta nad suwakiem, odczyt
// w tym samym wierszu co suwak, wyrownany do prawej (wzorzec
// TWatermarkDlg.RefitButtons). Zwraca Y pod ostatnim suwakiem.
function PlaceSliderColumn(Dlg: TFotoForm; X, Y, ColW: Integer;
  const Lbls: array of TLabel; const Bars: array of TTrackBar;
  const Vals: array of TLabel): Integer;
// Uklad zwarty (2026-12-07): suwaki z lewej, podglad z prawej (jak Risografia,
// Stereogram, Tworzenie nadruku, Znak wodny), OK/Anuluj pod nizsza z kolumn,
// okno z zawartosci. Wolac z RefitButtons po inherited (po FitPreviewToDialog,
// ktory ustala rozmiar podgladu). Chk (albo nil) - pole wyboru pod suwakami;
// Extra (albo nil) - przycisk z lewej w rzedzie OK/Anuluj (np. Auto).
procedure LayoutSlidersPreviewRight(Dlg: TFotoForm; PB: TPaintBox;
  const Lbls: array of TLabel; const Bars: array of TTrackBar;
  const Vals: array of TLabel; BtnOK, BtnCancel: TButton;
  Chk: TCheckBox = nil; Extra: TButton = nil);
// Pole 200% pod podgladem 100% (2026-12-07): z lewej krawedzi podgladu PB,
// RowGap pod nim; wysokosc z czcionki, szerokosc z napisu + pole zaznaczenia.
// Wolac po ustawieniu PB i ponownie (sam Left) po wysrodkowaniu podgladow.
procedure PlaceZoom2Check(Dlg: TFotoForm; Chk: TCheckBox; PB: TPaintBox);
// Przelaczenie 100% / 200%: zrodlo podgladu ZoomW x ZoomH = pole PB (100%)
// albo jego polowa (200%), srodek fragmentu zostaje. Po wywolaniu okno
// przelicza fragment i odswieza oba podglady.
procedure ToggleZoom2(Chk: TCheckBox; PB: TPaintBox; Src: TBitmap;
  var ZoomX, ZoomY, ZoomW, ZoomH: Integer);
// Rysuje fragment SrcW x SrcH z Bmp w (0, 0): przy Zoom2 dwukrotnie wiekszy,
// bez wygladzania (piksel = kwadrat 2 x 2), jak 200% w programach graficznych.
procedure DrawZoomBitmap(C: TCanvas; Bmp: TBitmap; SrcW, SrcH: Integer;
  Zoom2: Boolean);
// Najmniejsza szerokosc kolumny kontrolek pod para podgladow: najszersza
// etykieta, suwak nie wezszy niz 25 cyfr (jak SliderMinW w frmComicDlg).
// Przy malym wycinku para podgladow bywa wezsza niz napisy.
function MinControlColumnW(Dlg: TFotoForm; const Lbls: array of TLabel): Integer;

implementation

uses
  uPrefs;

var
  gClipBuf: TBitmap = nil;

function ClipMarkedPreview(Work: TBitmap): TBitmap;
var
  X, Y: Integer;
  P: PByte;
begin
  Result := Work;
  if not Prefs.ShowClipping then Exit;
  if (Work = nil) or (Work.Width = 0) or (Work.Height = 0) then Exit;
  if gClipBuf = nil then
    gClipBuf := TBitmap.Create;
  gClipBuf.Assign(Work);
  gClipBuf.PixelFormat := pf24bit;
  for Y := 0 to gClipBuf.Height - 1 do
  begin
    P := gClipBuf.ScanLine[Y];
    for X := 0 to gClipBuf.Width - 1 do
    begin
      // kolejnosc bajtow B, G, R
      if (P[0] = 255) and (P[1] = 255) and (P[2] = 255) then
      begin
        P[0] := 0; P[1] := 0;
      end
      else if (P[0] = 0) and (P[1] = 0) and (P[2] = 0) then
        P[0] := 255;
      Inc(P, 3);
    end;
  end;
  Result := gClipBuf;
end;

procedure PlaceCheckRow(Dlg: TFotoForm; Chk: TCheckBox;
  BtnOK, BtnCancel: TButton; Extra: TButton);
var
  Host: TWinControl;
  I, Bottom: Integer;
  C: TControl;
begin
  Host := Chk.Parent;
  Bottom := 0;
  for I := 0 to Host.ControlCount - 1 do
  begin
    C := Host.Controls[I];
    if (C = Chk) or (C is TButton) or not C.Visible then Continue;
    if C.Top + C.Height > Bottom then
      Bottom := C.Top + C.Height;
  end;

  Dlg.Canvas.Font.Assign(Chk.Font);
  Chk.Height := Dlg.Canvas.TextHeight('Wg') + Dlg.CtrlGap;
  Dlg.Canvas.Font.Assign(Dlg.Font);
  Chk.Top := Bottom + Dlg.CtrlGap * 3;

  BtnOK.Top := Chk.Top + Chk.Height + Dlg.CtrlGap * 3;
  BtnCancel.Top := BtnOK.Top;
  if Extra <> nil then
    Extra.Top := BtnOK.Top;
  Dlg.AlignButtonsRight([BtnOK, BtnCancel], Dlg.CtrlGap * 3);
  Dlg.FitHeight(Dlg.CtrlGap * 3);
end;

function PlaceSliderColumn(Dlg: TFotoForm; X, Y, ColW: Integer;
  const Lbls: array of TLabel; const Bars: array of TTrackBar;
  const Vals: array of TLabel): Integer;
var
  I, TH, ValW: Integer;
begin
  Dlg.Canvas.Font.Assign(Dlg.Font);
  TH := Dlg.Canvas.TextHeight('Wg');
  ValW := Dlg.Canvas.TextWidth('359' + #176) + Dlg.CtrlGap * 2;  // plik bez BOM: stopien jako #176
  for I := 0 to High(Vals) do
    ValW := Max(ValW, Dlg.Canvas.TextWidth(Vals[I].Caption) + Dlg.CtrlGap * 2);
  for I := 0 to High(Bars) do
  begin
    Lbls[I].Left := X;
    Lbls[I].Top := Y;
    Y := Dlg.StackBelow(Lbls[I], Dlg.CtrlGap);
    Bars[I].SetBounds(X, Y, ColW - ValW - Dlg.CtrlGap, TH + Dlg.CtrlGap * 2);
    Vals[I].AutoSize := False;
    Vals[I].Alignment := taRightJustify;
    Vals[I].SetBounds(X + ColW - ValW, Y + (Bars[I].Height - TH) div 2, ValW, TH + 2);
    Y := Dlg.StackBelow(Bars[I], Dlg.RowGap * 2);
  end;
  Result := Y;
end;

procedure LayoutSlidersPreviewRight(Dlg: TFotoForm; PB: TPaintBox;
  const Lbls: array of TLabel; const Bars: array of TTrackBar;
  const Vals: array of TLabel; BtnOK, BtnCancel: TButton;
  Chk: TCheckBox; Extra: TButton);
var
  M, ColW, Y, I, ChkW: Integer;
begin
  M := Dlg.CtrlGap * 3;
  Dlg.Canvas.Font.Assign(Dlg.Font);
  ChkW := 0;
  if Chk <> nil then
    ChkW := Dlg.Canvas.TextWidth(Chk.Caption) + GetSystemMetrics(SM_CXMENUCHECK) + Dlg.CtrlGap * 3;
  // kolumna: co najmniej 18 liter W, inaczej najdluzsza etykieta / pole wyboru
  ColW := Max(Dlg.Canvas.TextWidth('W') * 18, ChkW);
  for I := 0 to High(Lbls) do
    ColW := Max(ColW, Dlg.Canvas.TextWidth(Lbls[I].Caption));
  Y := PlaceSliderColumn(Dlg, M, M, ColW, Lbls, Bars, Vals);
  if Chk <> nil then
  begin
    Chk.SetBounds(M, Y, ChkW, Dlg.Canvas.TextHeight('Wg') + Dlg.CtrlGap);
    Y := Dlg.StackBelow(Chk, Dlg.SectionGap);
  end;
  // odstep kolumn poczworny jak w Znaku wodnym (odczyty nie stykaja sie z podgladem)
  PB.Left := M + ColW + M * 4;
  PB.Top := M;
  BtnOK.Top := Max(Y, Dlg.StackBelow(PB, Dlg.SectionGap));
  BtnCancel.Top := BtnOK.Top;
  BtnOK.Left := M;
  BtnCancel.Left := BtnOK.Left + BtnOK.Width + Dlg.CtrlGap * 2;
  if Extra <> nil then
  begin
    // dodatkowy przycisk z lewej; OK/Anuluj za nim, zeby szerokosc okna je objela
    Dlg.FitButton(Extra);
    Extra.Left := M;
    Extra.Top := BtnOK.Top;
    BtnOK.Left := Extra.Left + Extra.Width + Dlg.CtrlGap * 4;
    BtnCancel.Left := BtnOK.Left + BtnOK.Width + Dlg.CtrlGap * 2;
  end;
  Dlg.FitToContent(Dlg.SectionGap, M);
  Dlg.AlignButtonsRight([BtnOK, BtnCancel], M);
end;

{ TPreviewThrottle }

constructor TPreviewThrottle.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FHandlers := TDictionary<TTrackBar, TNotifyEvent>.Create;
  FPending := TList<TTrackBar>.Create;
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := 30;
  FTimer.OnTimer := Tick;
end;

destructor TPreviewThrottle.Destroy;
begin
  FTimer.Enabled := False;
  FreeAndNil(FPending);
  FreeAndNil(FHandlers);
  inherited;
end;

procedure TPreviewThrottle.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if Operation = opRemove then
  begin
    if AComponent = FPB then
      FPB := nil;
    if (AComponent is TTrackBar) and Assigned(FHandlers) then
    begin
      FHandlers.Remove(TTrackBar(AComponent));
      FPending.Remove(TTrackBar(AComponent));
    end;
  end;
end;

procedure TPreviewThrottle.Hook(Root: TWinControl; PB: TPaintBox);
begin
  if Assigned(PB) and (FPB <> PB) then
  begin
    FPB := PB;
    if Assigned(PB) then
      PB.FreeNotification(Self);
  end;
  HookIn(Root);
end;

procedure TPreviewThrottle.HookIn(Root: TWinControl);
var
  I: Integer;
  C: TControl;
  TB: TTrackBar;
  M: TNotifyEvent;
begin
  M := TrackChange;
  for I := 0 to Root.ControlCount - 1 do
  begin
    C := Root.Controls[I];
    if C is TTrackBar then
    begin
      TB := TTrackBar(C);
      // tylko suwaki z wlasna obsluga, i nie podpiete drugi raz
      if Assigned(TB.OnChange) and
         (TMethod(TB.OnChange).Data <> TMethod(M).Data) then
      begin
        FHandlers.AddOrSetValue(TB, TB.OnChange);
        TB.FreeNotification(Self);
        TB.OnChange := TrackChange;
      end;
    end
    else if C is TWinControl then
      HookIn(TWinControl(C));
  end;
end;

procedure TPreviewThrottle.TrackChange(Sender: TObject);
begin
  if (Sender is TTrackBar) and not FPending.Contains(TTrackBar(Sender)) then
    FPending.Add(TTrackBar(Sender));
  FTimer.Enabled := True;
end;

procedure TPreviewThrottle.Tick(Sender: TObject);
var
  List: TArray<TTrackBar>;
  TB: TTrackBar;
  H: TNotifyEvent;
begin
  FTimer.Enabled := False;
  List := FPending.ToArray;
  FPending.Clear;
  for TB in List do
    if FHandlers.TryGetValue(TB, H) and Assigned(H) then
      H(TB);
  // rysuj od razu, nie czekaj az Windows znajdzie czas
  if Assigned(FPB) then
    FPB.Update;
  // pozostale podglady okna (np. powiekszenie 100%, okna bez FitPreviewToDialog)
  if (Owner is TWinControl) and TWinControl(Owner).HandleAllocated then
    RedrawWindow(TWinControl(Owner).Handle, nil, 0, RDW_UPDATENOW or RDW_ALLCHILDREN);
end;

procedure HookPreviewThrottle(Dlg: TForm; PB: TPaintBox);
var
  I: Integer;
  T: TPreviewThrottle;
begin
  T := nil;
  for I := 0 to Dlg.ComponentCount - 1 do
    if Dlg.Components[I] is TPreviewThrottle then
    begin
      T := TPreviewThrottle(Dlg.Components[I]);
      Break;
    end;
  if T = nil then
    T := TPreviewThrottle.Create(Dlg);
  T.Hook(Dlg, PB);
end;

procedure FitPreviewToDialog(Dlg: TForm; PB: TPaintBox; ImgW, ImgH: Integer);
var
  ParentCtrl: TWinControl;
begin
  if Dlg is TFotoForm then
  begin
    ParentCtrl := TFotoForm(Dlg).ContentParent;
    if ParentCtrl.ControlCount = 0 then
      ParentCtrl := Dlg;
  end else
    ParentCtrl := Dlg;
  FitPreviewToDialog(Dlg, ParentCtrl, PB, ImgW, ImgH);
end;

procedure FitPreviewToDialog(Dlg: TForm; Host: TWinControl; PB: TPaintBox; ImgW, ImgH: Integer);
var
  Scale: Double;
  PW, PH, Delta, I, MaxBottom, Gap: Integer;
  C: TControl;
begin
  if (ImgW <= 0) or (ImgH <= 0) then Exit;
  if Host = nil then Exit;

  Dlg.DoubleBuffered := True;
  // Podglad nieprzezroczysty: Invalidate bez wymazywania tla - inaczej panel
  // tresci (ParentBackground) rysuje tlo formy prosto na ekranie przed
  // buforowanym malowaniem i podglad miga przy ruchu suwakiem
  // (TWinControl.WMEraseBkgnd). Kazdy pboxPreviewPaint zaczyna od
  // FillRect(ClientRect), wiec zamalowuje caly obszar; jak w fMain.pas:2751.
  PB.ControlStyle := PB.ControlStyle + [csOpaque];
  HookPreviewThrottle(Dlg, PB);

  if Dlg is TFotoForm then
    Gap := TFotoForm(Dlg).TitleBarGap
  else
    Gap := 0;

  Scale := Min(400.0 / ImgW, 400.0 / ImgH);
  if Scale > 1.0 then Scale := 1.0;
  PW := Max(1, Round(ImgW * Scale));
  PH := Max(1, Round(ImgH * Scale));

  Delta := PH - PB.Height;
  PB.Width := PW;
  PB.Height := PH;

  if PW < Host.Width - 30 then
    PB.Left := (Host.Width - PW) div 2
  else
    PB.Left := 15;

  MaxBottom := PB.Top + PH;

  for I := 0 to Host.ControlCount - 1 do
  begin
    C := Host.Controls[I];
    if C = PB then Continue;
    if C.Top > PB.Top + (PB.Height - Delta) then
      C.Top := C.Top + Delta;
    if C.Top + C.Height > MaxBottom then
      MaxBottom := C.Top + C.Height;
  end;

  Dlg.ClientHeight := MaxBottom + 10 + Gap;
end;

procedure PlaceZoom2Check(Dlg: TFotoForm; Chk: TCheckBox; PB: TPaintBox);
begin
  Dlg.Canvas.Font.Assign(Chk.Font);
  Chk.Height := Dlg.Canvas.TextHeight('Wg') + Dlg.CtrlGap;
  Chk.Width := Dlg.Canvas.TextWidth(Chk.Caption)
    + GetSystemMetrics(SM_CXMENUCHECK) + Dlg.CtrlGap * 2;
  Dlg.Canvas.Font.Assign(Dlg.Font);
  Chk.Left := PB.Left;
  Chk.Top := PB.Top + PB.Height + Dlg.RowGap;
end;

procedure ToggleZoom2(Chk: TCheckBox; PB: TPaintBox; Src: TBitmap;
  var ZoomX, ZoomY, ZoomW, ZoomH: Integer);
var
  F, CX, CY: Integer;
begin
  if Src = nil then Exit;
  CX := ZoomX + ZoomW div 2;
  CY := ZoomY + ZoomH div 2;
  if Chk.Checked then F := 2 else F := 1;
  ZoomW := Max(1, PB.Width div F);
  ZoomH := Max(1, PB.Height div F);
  ZoomX := EnsureRange(CX - ZoomW div 2, 0, Max(0, Src.Width - ZoomW));
  ZoomY := EnsureRange(CY - ZoomH div 2, 0, Max(0, Src.Height - ZoomH));
end;

procedure DrawZoomBitmap(C: TCanvas; Bmp: TBitmap; SrcW, SrcH: Integer;
  Zoom2: Boolean);
begin
  if Bmp = nil then Exit;
  if not Zoom2 then
    C.Draw(0, 0, Bmp)
  else
  begin
    SetStretchBltMode(C.Handle, COLORONCOLOR);
    StretchBlt(C.Handle, 0, 0, SrcW * 2, SrcH * 2,
      Bmp.Canvas.Handle, 0, 0, SrcW, SrcH, SRCCOPY);
  end;
end;

function MinControlColumnW(Dlg: TFotoForm; const Lbls: array of TLabel): Integer;
var
  I: Integer;
begin
  Dlg.Canvas.Font.Assign(Dlg.Font);
  Result := Dlg.Canvas.TextWidth('0') * 25;
  for I := Low(Lbls) to High(Lbls) do
    Result := Max(Result, Lbls[I].Width);
end;

initialization

finalization
  FreeAndNil(gClipBuf);

end.
