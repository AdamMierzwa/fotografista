unit frmRisoDlg;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math, System.Diagnostics,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ExtCtrls, uRiso, uI18n, uTitleBar;

type
  TRisoVersion = (rvV1, rvV2, rvColors);

  // Sitodruk wielobarwny (2026-12-07: dawne Risografia v1 i v2 w jednym oknie).
  // Ten sam raster i te same zestawy farb; rvV1 dzieli obraz na farby wedlug
  // jasnosci, rvV2 wedlug barwy (kroki makr RISO1/RISO2 bez zmian), rvColors
  // wedlug kolorow - farby nalozone daja kolor piksela (uRiso.DoRisoV4Cell,
  // krok RISO4).
  // Dwa podglady (2026-12-07): caly obraz z miniatury (wskazanie miejsca,
  // ramka) i 100% liczony na pikselach zdjecia z komorka rastra calego
  // zdjecia - na miniaturze kropka i przesuniecie warstw wychodzily kilka razy
  // za duze. Wzor: frmScreenPrintDlg.
  TRisoDlg = class(TFotoForm)
    lblSep: TLabel;
    rbBright: TRadioButton;
    rbHue: TRadioButton;
    rbColors: TRadioButton;
    lstPalettes: TListBox;
    pboxPreview: TPaintBox;
    pboxZoom: TPaintBox;
    chkZoom2: TCheckBox;
    btnOK: TButton;
    btnCancel: TButton;
    procedure pboxPreviewPaint(Sender: TObject);
    procedure pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure pboxZoomPaint(Sender: TObject);
    procedure chkZoom2Click(Sender: TObject);
    procedure lstPalettesClick(Sender: TObject);
    procedure rbSepClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FOriginalPreview: TBitmap;
    FWorkingPreview: TBitmap;
    FSourceBmp: TBitmap;
    FVersion: TRisoVersion;
    FPrevW, FPrevH: Integer;   // rozmiar podgladu z proporcji zdjecia (limit 400)
    // podglad 100%: zrodlo FZoomW x FZoomH od (FZoomX, FZoomY) w FSourceBmp
    // (przy 200% polowa pola - uPreviewFit.ToggleZoom2)
    FZoomW, FZoomH: Integer;
    FZoomX, FZoomY: Integer;
    FZoomBmp: TBitmap;
    FZoomTimer: TTimer;
    FZoomDirty: Boolean;
    function CurrentPalette: TRisoPalette;
    procedure FitPreview(pw, ph: Integer);
    procedure ApplyPreview;
    procedure ApplyFull;
    procedure RenderFragment;
    procedure RebuildZoom(X, Y: Integer);
    procedure ZoomTimerTick(Sender: TObject);
    function CursorRect: TRect;
  public
    procedure RefitButtons; override;
  end;

function ShowRisoDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;

implementation

uses
  uMacros, uEffectScale, uPreviewFit;

{$R *.dfm}

var
  // podzial na farby z ostatniego otwarcia okna (do zamkniecia programu)
  gLastRisoVersion: TRisoVersion = rvV1;

function ShowRisoDlg(Bitmap: TBitmap; out ElapsedSec: Double): Boolean;
var
  Dlg: TRisoDlg;
  Scale: Double;
  pw, ph: Integer;
  Scaled: TBitmap;
  SW: TStopwatch;
begin
  ElapsedSec := 0;
  Result := False;
  if (Bitmap = nil) or (Bitmap.Width = 0) then Exit;
  Dlg := TRisoDlg.Create(Application);
  try
    Dlg.FSourceBmp := Bitmap;
    Dlg.FVersion := gLastRisoVersion;
    case Dlg.FVersion of
      rvV1: Dlg.rbBright.Checked := True;
      rvV2: Dlg.rbHue.Checked := True;
    else
      Dlg.rbColors.Checked := True;
    end;

    Scale := Min(400.0 / Bitmap.Width, 400.0 / Bitmap.Height);
    if Scale > 1.0 then Scale := 1.0;
    pw := Max(1, Round(Bitmap.Width * Scale));
    ph := Max(1, Round(Bitmap.Height * Scale));

    Scaled := TBitmap.Create;
    try
      Scaled.PixelFormat := pf24bit;
      Scaled.SetSize(pw, ph);
      Scaled.Canvas.StretchDraw(Rect(0, 0, pw, ph), Bitmap);

      Dlg.FOriginalPreview := TBitmap.Create;
      Dlg.FOriginalPreview.PixelFormat := pf24bit;
      Dlg.FOriginalPreview.SetSize(pw, ph);
      Dlg.FOriginalPreview.Canvas.Draw(0, 0, Scaled);

      Dlg.FWorkingPreview := TBitmap.Create;
      Dlg.FWorkingPreview.PixelFormat := pf24bit;
      Dlg.FWorkingPreview.SetSize(pw, ph);
    finally
      Scaled.Free;
    end;

    Dlg.FitPreview(pw, ph);

    // Podglad 100%: pole tej wielkosci co podglad calosci, fragment 1:1
    // pikseli zdjecia, na poczatek ze srodka.
    Dlg.FZoomW := pw;
    Dlg.FZoomH := ph;
    Dlg.FZoomBmp := TBitmap.Create;
    Dlg.FZoomBmp.PixelFormat := pf24bit;
    Dlg.FZoomBmp.SetSize(pw, ph);
    Dlg.FZoomX := Max(0, (Bitmap.Width - pw) div 2);
    Dlg.FZoomY := Max(0, (Bitmap.Height - ph) div 2);
    // polozenie obu podgladow i pola 200%: RefitButtons

    Dlg.ApplyPreview;

    if Dlg.ShowModal = mrOk then
    begin
      SW := TStopwatch.StartNew;
      // krok makra: numer palety (ta sama lista w v1 i v2)
      gLastRisoVersion := Dlg.FVersion;
      case Dlg.FVersion of
        rvV1: gMacroPending.Code := 'RISO1';
        rvV2: gMacroPending.Code := 'RISO2';
      else
        gMacroPending.Code := 'RISO4';
      end;
      gMacroPending.Params := IntToStr(Dlg.lstPalettes.ItemIndex);
      Dlg.ApplyFull;
      ElapsedSec := SW.Elapsed.TotalSeconds;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TRisoDlg }

procedure TRisoDlg.FormCreate(Sender: TObject);
var
  I: Integer;
begin
  DoubleBuffered := True;
  lstPalettes.Clear;
  for I := 0 to GetRisoPaletteCount - 1 do
    lstPalettes.Items.Add(GetRisoPaletteName(I));
  lstPalettes.ItemIndex := 0;
  // rozmiar listy, podgladu i okna: RefitButtons
  FZoomTimer := TTimer.Create(Self);
  FZoomTimer.Interval := 60;
  FZoomTimer.Enabled := False;
  FZoomTimer.OnTimer := ZoomTimerTick;
end;

procedure TRisoDlg.FormDestroy(Sender: TObject);
begin
  FOriginalPreview.Free;
  FWorkingPreview.Free;
  FZoomBmp.Free;
end;

function TRisoDlg.CurrentPalette: TRisoPalette;
begin
  Result := GetRisoPalette(lstPalettes.ItemIndex);
end;

procedure TRisoDlg.FitPreview(pw, ph: Integer);
// Podgląd: rozmiar z proporcji zdjęcia (pw x ph, już ograniczone do 400 px
// w ShowRisoDlg). Położenie i rozmiar okna liczy RefitButtons (wcześniej
// obszar podglądu brany ze sztywnego ClientWidth z DFM).
begin
  if (pw <= 0) or (ph <= 0) then Exit;
  FPrevW := pw;
  FPrevH := ph;
  pboxPreview.Width := pw;
  pboxPreview.Height := ph;
end;

// Uklad z zawartosci (2026-10-21; wczesniej sztywne 640x465, lista 395 px
// wysokosci, szerokosc listy z zapasem 30 px liczona raz w FormCreate).
// U gory wiersz „Podzial na farby:” z dwoma polami wyboru obok etykiety
// (2026-12-07). Pod nim lista po lewej pokazuje wszystkie zestawy (bez
// przewijania), szerokosc z najdluzszej nazwy; po prawej podglad calosci
// i obok podglad 100% z polem 200% pod spodem (2026-12-07), lista i para
// podgladow wysrodkowane w pionie wzgledem siebie; OK/Anuluj do prawej.
// Odstepy z czcionki.
procedure TRisoDlg.RefitButtons;
var
  Margin, I, W, IH, AreaH, X2, TH, RowH, Top0, PrevAreaH, PrevTop: Integer;
begin
  inherited;
  Margin := CtrlGap * 3;

  // wiersz podzialu na farby: wysokosc pol wyboru z czcionki (jak Duplikator)
  TH := Canvas.TextHeight('Wg');
  rbBright.Height := TH + 4;
  rbHue.Height := TH + 4;
  rbColors.Height := TH + 4;
  rbBright.Width := Canvas.TextWidth(rbBright.Caption) +
    GetSystemMetrics(SM_CXMENUCHECK) + 12;
  rbHue.Width := Canvas.TextWidth(rbHue.Caption) +
    GetSystemMetrics(SM_CXMENUCHECK) + 12;
  rbColors.Width := Canvas.TextWidth(rbColors.Caption) +
    GetSystemMetrics(SM_CXMENUCHECK) + 12;
  RowH := Max(lblSep.Height, rbBright.Height);
  lblSep.SetBounds(Margin, Margin + (RowH - lblSep.Height) div 2,
    lblSep.Width, lblSep.Height);
  rbBright.Left := lblSep.Left + lblSep.Width + CtrlGap * 2;
  rbBright.Top := Margin + (RowH - rbBright.Height) div 2;
  rbHue.Left := rbBright.Left + rbBright.Width + CtrlGap * 2;
  rbHue.Top := rbBright.Top;
  rbColors.Left := rbHue.Left + rbHue.Width + CtrlGap * 2;
  rbColors.Top := rbBright.Top;
  Top0 := Margin + RowH + SectionGap;

  W := 0;
  for I := 0 to lstPalettes.Items.Count - 1 do
    W := Max(W, Canvas.TextWidth(lstPalettes.Items[I]));
  // rzeczywista wysokosc pozycji listy: dla lbStandard z uchwytem ItemHeight
  // zwraca wysokosc z GetItemRect (Vcl.StdCtrls.pas:7595-7604)
  if lstPalettes.HandleAllocated then
    IH := lstPalettes.ItemHeight
  else
    IH := Canvas.TextHeight('Wg');
  lstPalettes.Left := Margin;
  lstPalettes.ClientWidth := W + CtrlGap * 4;
  lstPalettes.ClientHeight := Max(1, lstPalettes.Items.Count) * IH;

  // para podgladow + pole 200% pod podgladem 100% (wysokosc z PlaceZoom2Check)
  PrevAreaH := 0;
  if FPrevW > 0 then
  begin
    pboxZoom.SetBounds(0, 0, FPrevW, FPrevH);
    PlaceZoom2Check(Self, chkZoom2, pboxZoom);
    PrevAreaH := FPrevH + RowGap + chkZoom2.Height;
  end;
  AreaH := Max(lstPalettes.Height, PrevAreaH);
  lstPalettes.Top := Top0 + (AreaH - lstPalettes.Height) div 2;
  X2 := lstPalettes.Left + lstPalettes.Width + SectionGap;
  if FPrevW > 0 then
  begin
    PrevTop := Top0 + (AreaH - PrevAreaH) div 2;
    pboxPreview.SetBounds(X2, PrevTop, FPrevW, FPrevH);
    pboxZoom.SetBounds(X2 + FPrevW + CtrlGap * 2, PrevTop, FPrevW, FPrevH);
    PlaceZoom2Check(Self, chkZoom2, pboxZoom);
  end;

  btnOK.Top := Top0 + AreaH + SectionGap;
  btnCancel.Top := btnOK.Top;
  ButtonsToLeft([btnOK, btnCancel], Margin);
  FitToContent(SectionGap, Margin);
  if ClientWidth < btnOK.Width + btnCancel.Width + CtrlGap * 2 + Margin * 2 then
    ClientWidth := btnOK.Width + btnCancel.Width + CtrlGap * 2 + Margin * 2;
  AlignButtonsRight([btnOK, btnCancel], Margin);
end;

procedure TRisoDlg.lstPalettesClick(Sender: TObject);
begin
  if lstPalettes.ItemIndex >= 0 then ApplyPreview;
end;

procedure TRisoDlg.rbSepClick(Sender: TObject);
begin
  if rbColors.Checked then
    FVersion := rvColors
  else if rbHue.Checked then
    FVersion := rvV2
  else
    FVersion := rvV1;
  // ustawienie pola w ShowRisoDlg - przed utworzeniem podgladu
  if FWorkingPreview <> nil then ApplyPreview;
end;

procedure TRisoDlg.ApplyPreview;
begin
  FWorkingPreview.Assign(FOriginalPreview);
  case FVersion of
    rvV1: DoRisoV1(FWorkingPreview, CurrentPalette);
    rvV2: DoRisoV2(FWorkingPreview, CurrentPalette);
  else
    DoRisoV4(FWorkingPreview, CurrentPalette);
  end;
  RenderFragment;
  pboxPreview.Invalidate;
  pboxZoom.Invalidate;
end;

// Pozycja ramki podgladu 100% w pikselach podgladu calosci.
function TRisoDlg.CursorRect: TRect;
var
  Sx, Sy: Double;
begin
  Sx := FPrevW / FSourceBmp.Width;
  Sy := FPrevH / FSourceBmp.Height;
  Result.Left := Max(0, Round(FZoomX * Sx));
  Result.Top := Max(0, Round(FZoomY * Sy));
  Result.Right := Min(FPrevW, Round((FZoomX + FZoomW) * Sx));
  Result.Bottom := Min(FPrevH, Round((FZoomY + FZoomH) * Sy));
end;

procedure TRisoDlg.RebuildZoom(X, Y: Integer);
var
  MaxX, MaxY: Integer;
begin
  if (FZoomBmp = nil) or (FSourceBmp = nil) then Exit;
  MaxX := Max(0, FSourceBmp.Width - FZoomW);
  MaxY := Max(0, FSourceBmp.Height - FZoomH);
  X := EnsureRange(X, 0, MaxX);
  Y := EnsureRange(Y, 0, MaxY);
  if (FZoomX = X) and (FZoomY = Y) then Exit;
  FZoomX := X;
  FZoomY := Y;
  // ramka od razu, ciezkie przeliczenie fragmentu przez FZoomTimer
  pboxPreview.Invalidate;
  FZoomDirty := True;
  if (FZoomTimer <> nil) and (not FZoomTimer.Enabled) then
    FZoomTimer.Enabled := True;
end;

// Podglad 100%: fragment zdjecia z komorka rastra i rogiem siatki calego
// zdjecia (jak po OK). Margines cMargin pikseli: warstwy biora piksel
// przesuniety o Dx/Dy zestawu (do 2 px), bez marginesu brzeg fragmentu
// zostawalby bez farby.
procedure TRisoDlg.RenderFragment;
const
  cMargin = 4;
var
  X0, Y0, X1, Y1, CW, CH, MX, MY, MW, MH, Cell: Integer;
  Region: TBitmap;
begin
  if (FZoomBmp = nil) or (FSourceBmp = nil) then Exit;
  X0 := Max(0, FZoomX);
  Y0 := Max(0, FZoomY);
  X1 := Min(FSourceBmp.Width, FZoomX + FZoomW);
  Y1 := Min(FSourceBmp.Height, FZoomY + FZoomH);
  CW := X1 - X0;
  CH := Y1 - Y0;
  if (CW <= 0) or (CH <= 0) then Exit;
  MX := Max(0, X0 - cMargin);
  MY := Max(0, Y0 - cMargin);
  MW := Min(FSourceBmp.Width, X1 + cMargin) - MX;
  MH := Min(FSourceBmp.Height, Y1 + cMargin) - MY;
  Cell := RisoCell(FSourceBmp.Width, FSourceBmp.Height);
  Region := TBitmap.Create;
  try
    Region.PixelFormat := pf24bit;
    Region.SetSize(MW, MH);
    Region.Canvas.CopyRect(Rect(0, 0, MW, MH), FSourceBmp.Canvas,
      Rect(MX, MY, MX + MW, MY + MH));
    case FVersion of
      rvV1: DoRisoV1Cell(Region, CurrentPalette, Cell,
        MX + EffectOrgX(FSourceBmp.Width), MY + EffectOrgY(FSourceBmp.Height));
      rvV2: DoRisoV2Cell(Region, CurrentPalette, Cell,
        MX + EffectOrgX(FSourceBmp.Width), MY + EffectOrgY(FSourceBmp.Height));
    else
      DoRisoV4Cell(Region, CurrentPalette, Cell,
        MX + EffectOrgX(FSourceBmp.Width), MY + EffectOrgY(FSourceBmp.Height));
    end;
    FZoomBmp.Canvas.CopyRect(Rect(0, 0, CW, CH), Region.Canvas,
      Rect(X0 - MX, Y0 - MY, X0 - MX + CW, Y0 - MY + CH));
  finally
    Region.Free;
  end;
  FZoomDirty := False;
end;

procedure TRisoDlg.ZoomTimerTick(Sender: TObject);
begin
  FZoomTimer.Enabled := False;
  if FZoomDirty and (FZoomBmp <> nil) then
  begin
    RenderFragment;
    pboxZoom.Invalidate;
  end;
end;

procedure TRisoDlg.pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
begin
  if (FSourceBmp = nil) or (FPrevW <= 0) or (FPrevH <= 0) then Exit;
  // srodek kursora = srodek podgladu 100% (jak w Sitodruku)
  RebuildZoom(Round(X * FSourceBmp.Width / FPrevW) - FZoomW div 2,
    Round(Y * FSourceBmp.Height / FPrevH) - FZoomH div 2);
end;

procedure TRisoDlg.pboxZoomPaint(Sender: TObject);
begin
  with pboxZoom.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxZoom.ClientRect);
  end;
  // poza zaznaczeniem oryginal, jak w Photoshopie (uEffectScale)
  EffectMaskZoom(FZoomBmp, FSourceBmp, FZoomX, FZoomY);
  if Assigned(FZoomBmp) then
    DrawZoomBitmap(pboxZoom.Canvas,
        BeforeZoom(FZoomBmp, FSourceBmp, FZoomX, FZoomY),
        FZoomW, FZoomH, chkZoom2.Checked);
end;

// Pole 200%: zrodlo podgladu = polowa pola, fragment rysowany dwukrotnie
// wiekszy (uPreviewFit.ToggleZoom2 / DrawZoomBitmap).
procedure TRisoDlg.chkZoom2Click(Sender: TObject);
begin
  if FSourceBmp = nil then Exit;
  ToggleZoom2(chkZoom2, pboxZoom, FSourceBmp, FZoomX, FZoomY, FZoomW, FZoomH);
  RenderFragment;
  pboxPreview.Invalidate;
  pboxZoom.Invalidate;
end;

procedure TRisoDlg.ApplyFull;
begin
  case FVersion of
    rvV1: DoRisoV1(FSourceBmp, CurrentPalette);
    rvV2: DoRisoV2(FSourceBmp, CurrentPalette);
  else
    DoRisoV4(FSourceBmp, CurrentPalette);
  end;
end;

procedure TRisoDlg.pboxPreviewPaint(Sender: TObject);
var
  SrcW, SrcH: Integer;
  NewW, NewH: Integer;
  TargetW, TargetH: Integer;
  Scale: Double;
  DestRect: TRect;
begin
  with pboxPreview.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxPreview.ClientRect);

    // poza zaznaczeniem oryginal, jak w Photoshopie (uEffectScale)
    EffectMaskPreview(FWorkingPreview, FOriginalPreview);
    if Assigned(FWorkingPreview) then
    begin
      SrcW := FWorkingPreview.Width;
      SrcH := FWorkingPreview.Height;
      if (SrcW = 0) or (SrcH = 0) then Exit;

      TargetW := pboxPreview.ClientWidth;
      TargetH := pboxPreview.ClientHeight;

      Scale := Min(TargetW / SrcW, TargetH / SrcH);
      NewW := Round(SrcW * Scale);
      NewH := Round(SrcH * Scale);

      DestRect := Rect(
        (TargetW - NewW) div 2,
        (TargetH - NewH) div 2,
        (TargetW - NewW) div 2 + NewW,
        (TargetH - NewH) div 2 + NewH
      );

      StretchDraw(DestRect, BeforeView(FWorkingPreview, FOriginalPreview));
    end;

    if (FSourceBmp <> nil) and (FZoomBmp <> nil) and (FPrevW > 0) then
    begin
      // ramka obszaru podgladu 100% (czarna z biala obwodka, jak w Sitodruku)
      DestRect := CursorRect;
      Brush.Style := bsClear;
      Pen.Style := psSolid;
      Pen.Color := clBlack;
      Pen.Width := 1;
      Rectangle(DestRect);
      Pen.Color := clWhite;
      FrameRect(Rect(DestRect.Left - 1, DestRect.Top - 1,
        DestRect.Right + 1, DestRect.Bottom + 1));
      Brush.Style := bsSolid;
    end;
  end;
end;

end.
