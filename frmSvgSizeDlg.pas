unit frmSvgSizeDlg;

// Okno przy otwieraniu pliku SVG: rozmiar docelowy w pikselach (domyslnie
// rozmiar z pliku, proporcje zachowane), tlo - biale albo przezroczyste, i
// wycinanie linii konturowych. Z prawej podglad na zywo (do 400 px): po kazdej
// zmianie opcji, takze w trakcie ruchu suwaka, plik jest rysowany od nowa w
// zmniejszonym rozmiarze, tymi samymi funkcjami co obraz po OK.
// Podpiete w uSVG.SvgPrompt (initialization); pyta tylko przy otwieraniu pliku
// z menu/okna Otworz (patrz fMain.LoadImage).

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls,
  uTitleBar, uSVG;

type
  TSvgSizeDlg = class(TFotoForm)
    lblWidth: TLabel;
    lblHeight: TLabel;
    edtWidth: TEdit;
    edtHeight: TEdit;
    chkRatio: TCheckBox;
    rbWhite: TRadioButton;
    rbTransparent: TRadioButton;
    chkLines: TCheckBox;
    chkDark: TCheckBox;
    lblGap: TLabel;
    tbGap: TTrackBar;
    lblGapVal: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    pbPreview: TPaintBox;
    tmrPreview: TTimer;
    procedure FormShow(Sender: TObject);
    procedure pbPreviewPaint(Sender: TObject);
    procedure tmrPreviewTimer(Sender: TObject);
    procedure OptionChange(Sender: TObject);
    procedure edtWidthChange(Sender: TObject);
    procedure edtHeightChange(Sender: TObject);
    procedure chkLinesClick(Sender: TObject);
    procedure tbGapChange(Sender: TObject);
  private
    FNatW, FNatH: Integer;
    FUpdating: Boolean;
    FPath: string;
    FPreview: TBitmap;
    FFirstPreview: Boolean;
    FGapSide: Integer;     // dluzszy bok, do ktorego odnosi sie suwak
    FGapRel: Double;       // grubosc linii z suwaka / dluzszy bok
    FGapSync: Boolean;     // suwak ustawiany z kodu - FGapRel bez zmian
    function CurrentOpts: TSvgOptions;
    procedure UpdateGapRange;
    procedure SchedulePreview;
    procedure RenderPreview;
    procedure SizeExit(Sender: TObject);
  public
    StartW, StartH: Integer;
    StartOpts: TSvgOptions;
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure RefitButtons; override;
  end;

function ShowSvgSizeDlg(const AFileName: string; ANaturalW, ANaturalH: Integer;
  var AW, AH: Integer; var AOpts: TSvgOptions): Boolean;

implementation

{$R *.dfm}

uses
  System.Types, Vcl.Imaging.pngimage, uPreviewFit;

constructor TSvgSizeDlg.Create(AOwner: TComponent);
begin
  inherited;
  FFirstPreview := True;
  edtWidth.OnExit := SizeExit;
  edtHeight.OnExit := SizeExit;
end;

// Po wyjsciu z pola widac rozmiar, jaki naprawde powstanie (granica
// ClampSvgSize: 100 milionow pikseli, bok do 16384). Nie w OnChange -
// przeszkadzaloby w pisaniu.
procedure TSvgSizeDlg.SizeExit(Sender: TObject);
var
  W, H, CW, CH: Integer;
begin
  W := StrToIntDef(edtWidth.Text, 0);
  H := StrToIntDef(edtHeight.Text, 0);
  if (W < 1) or (H < 1) then Exit;
  CW := W;
  CH := H;
  ClampSvgSize(CW, CH);
  if (CW = W) and (CH = H) then Exit;
  FUpdating := True;
  try
    edtWidth.Text := IntToStr(CW);
    edtHeight.Text := IntToStr(CH);
  finally
    FUpdating := False;
  end;
  UpdateGapRange;
  SchedulePreview;
end;

// Suwak pokazuje grubosc linii w pikselach obrazu wynikowego. Po zmianie
// rozmiaru zakres rosnie z dluzszym bokiem (uSVG.SvgMaxGap), a pozycja
// przechodzi tak, by wycinane byly te same linie rysunku (FGapRel) - przy
// stalym zakresie 2-40 duzy rozmiar zostawial kontury (2026-12-13).
procedure TSvgSizeDlg.UpdateGapRange;
var
  W, H, Side: Integer;
begin
  W := StrToIntDef(edtWidth.Text, 0);
  H := StrToIntDef(edtHeight.Text, 0);
  if (W < 1) or (H < 1) then Exit;
  ClampSvgSize(W, H);
  Side := Max(W, H);
  if Side = FGapSide then Exit;
  FGapSide := Side;
  FGapSync := True;
  try
    tbGap.Max := Max(tbGap.Min + 1, 2 * SvgMaxGap(W, H));
    tbGap.Position := EnsureRange(Round(FGapRel * Side), tbGap.Min, tbGap.Max);
  finally
    FGapSync := False;
  end;
  lblGapVal.Caption := IntToStr(tbGap.Position);
end;

destructor TSvgSizeDlg.Destroy;
begin
  FPreview.Free;
  inherited;
end;

function ShowSvgSizeDlg(const AFileName: string; ANaturalW, ANaturalH: Integer;
  var AW, AH: Integer; var AOpts: TSvgOptions): Boolean;
var
  Dlg: TSvgSizeDlg;
  W, H: Integer;
begin
  Dlg := TSvgSizeDlg.Create(Application);
  try
    Dlg.FNatW := Max(1, ANaturalW);
    Dlg.FNatH := Max(1, ANaturalH);
    Dlg.StartW := AW;
    Dlg.StartH := AH;
    Dlg.StartOpts := AOpts;
    Dlg.FPath := AFileName;
    Result := Dlg.ShowModal = mrOk;
    if Result then
    begin
      W := StrToIntDef(Dlg.edtWidth.Text, 0);
      H := StrToIntDef(Dlg.edtHeight.Text, 0);
      if W < 1 then W := ANaturalW;
      if H < 1 then H := ANaturalH;
      ClampSvgSize(W, H);
      AW := W;
      AH := H;
      AOpts := Dlg.CurrentOpts;
    end;
  finally
    Dlg.Free;
  end;
end;

// Uklad z zawartosci, odstepy z czcionki (jak frmSelSizeDlg): dwie kolumny
// etykieta + pole, pod nimi pole wyboru i dwa przyciski opcji, OK/Anuluj
// do prawej. Szerokosci opcji z napisu + znacznik wyboru.
procedure TSvgSizeDlg.RefitButtons;
var
  Margin, ColW, TH, Y, SpanW, PW, PH: Integer;
  Scale: Double;

  procedure PlaceOption(C: TWinControl; const ACaption: string);
  begin
    C.SetBounds(Margin, Y,
      Canvas.TextWidth(ACaption) + GetSystemMetrics(SM_CXMENUCHECK) + CtrlGap * 3,
      TH + CtrlGap * 2);
    Y := C.Top + C.Height + CtrlGap;
  end;

begin
  inherited;
  Margin := CtrlGap * 3;
  TH := Canvas.TextHeight('Wg');
  ColW := Max(Canvas.TextWidth(lblWidth.Caption), Canvas.TextWidth(lblHeight.Caption));
  ColW := Max(ColW, Canvas.TextWidth('000000') + CtrlGap * 4);

  lblWidth.Left := Margin;
  lblWidth.Top := Margin;
  edtWidth.SetBounds(Margin, lblWidth.Top + TH + CtrlGap, ColW, edtWidth.Height);
  lblHeight.Left := Margin + ColW + SectionGap;
  lblHeight.Top := lblWidth.Top;
  edtHeight.SetBounds(lblHeight.Left, edtWidth.Top, ColW, edtHeight.Height);

  Y := edtWidth.Top + edtWidth.Height + SectionGap;
  PlaceOption(chkRatio, chkRatio.Caption);
  Y := Y + CtrlGap;
  PlaceOption(rbWhite, rbWhite.Caption);
  PlaceOption(rbTransparent, rbTransparent.Caption);
  Y := Y + CtrlGap;
  PlaceOption(chkLines, chkLines.Caption);
  PlaceOption(chkDark, chkDark.Caption);
  SpanW := Max(ColW * 2 + SectionGap, chkDark.Width);
  Y := PlaceSliderColumn(Self, Margin, Y + CtrlGap, SpanW,
    [lblGap], [tbGap], [lblGapVal]);

  // podglad z prawej: rozmiar z proporcji obrazu (limit 400 px), jak FitPreviewToDialog
  Scale := Min(400 / Max(1, StartW), 400 / Max(1, StartH));
  if Scale > 1 then Scale := 1;
  PW := Max(1, Round(Max(1, StartW) * Scale));
  PH := Max(1, Round(Max(1, StartH) * Scale));
  pbPreview.SetBounds(Margin + SpanW + Margin * 4, Margin, PW, PH);
  pbPreview.ControlStyle := pbPreview.ControlStyle + [csOpaque];
  DoubleBuffered := True;

  btnOK.Top := Max(Y, StackBelow(pbPreview, SectionGap));
  btnCancel.Top := btnOK.Top;
  ButtonsToLeft([btnOK, btnCancel], Margin);
  FitToContent(SectionGap, Margin);
  if ClientWidth < btnOK.Width + btnCancel.Width + CtrlGap * 2 + Margin * 2 then
    ClientWidth := btnOK.Width + btnCancel.Width + CtrlGap * 2 + Margin * 2;
  AlignButtonsRight([btnOK, btnCancel], Margin);
end;

procedure TSvgSizeDlg.FormShow(Sender: TObject);
begin
  FUpdating := True;
  try
    edtWidth.Text := IntToStr(StartW);
    edtHeight.Text := IntToStr(StartH);
  finally
    FUpdating := False;
  end;
  rbTransparent.Checked := StartOpts.Transparent;
  rbWhite.Checked := not StartOpts.Transparent;
  chkLines.Checked := StartOpts.RemoveLines;
  chkDark.Checked := StartOpts.RemoveDark;
  // suwak pokazuje grubosc linii (2R), w opcjach zapisany jest promien R;
  // zakres zalezy od rozmiaru (UpdateGapRange)
  FGapSide := Max(1, Max(StartW, StartH));
  FGapSync := True;
  try
    tbGap.Max := Max(tbGap.Min + 1, 2 * SvgMaxGap(StartW, StartH));
    tbGap.Position := EnsureRange(StartOpts.Gap * 2, tbGap.Min, tbGap.Max);
  finally
    FGapSync := False;
  end;
  FGapRel := tbGap.Position / FGapSide;
  tbGapChange(nil);
  chkLinesClick(nil);
  edtWidth.SelectAll;
  edtWidth.SetFocus;
  SchedulePreview;
end;

function TSvgSizeDlg.CurrentOpts: TSvgOptions;
begin
  Result := DefaultSvgOptions;
  Result.Transparent := rbTransparent.Checked;
  Result.RemoveLines := chkLines.Checked;
  Result.RemoveDark := chkLines.Checked and chkDark.Checked;
  // suwak pokazuje grubosc linii (2R), w opcjach zapisany jest promien R
  Result.Gap := (tbGap.Position + 1) div 2;
end;

procedure TSvgSizeDlg.SchedulePreview;
begin
  if FUpdating then Exit;
  tmrPreview.Enabled := True;
end;

procedure TSvgSizeDlg.OptionChange(Sender: TObject);
begin
  SchedulePreview;
end;

procedure TSvgSizeDlg.tmrPreviewTimer(Sender: TObject);
begin
  tmrPreview.Enabled := False;
  RenderPreview;
end;

// Rysuje plik w zmniejszonym rozmiarze, tak jak po OK (te same opcje); promien
// wypelniania liczony od rozmiaru docelowego jest przeskalowany do podgladu.
procedure TSvgSizeDlg.RenderPreview;
var
  W, H, PW, PH, X, Y: Integer;
  Scale: Double;
  Opts: TSvgOptions;
  Bytes: TBytes;
  Stream: TBytesStream;
  Png: TPngImage;
  OldCursor: TCursor;
begin
  W := StrToIntDef(edtWidth.Text, StartW);
  H := StrToIntDef(edtHeight.Text, StartH);
  if W < 1 then W := Max(1, StartW);
  if H < 1 then H := Max(1, StartH);
  ClampSvgSize(W, H);   // jak UpdateGapRange i obraz po OK
  Scale := Min(pbPreview.Width / W, pbPreview.Height / H);
  PW := Max(1, Round(W * Scale));
  PH := Max(1, Round(H * Scale));
  Opts := CurrentOpts;
  Opts.Gap := Max(1, Round(Opts.Gap * Scale));
  OldCursor := Screen.Cursor;
  if FFirstPreview then
    Screen.Cursor := crHourGlass;   // pierwszy raz wczytuje caly plik
  try
    FFirstPreview := False;
    try
      Bytes := RenderSvgPng(FPath, PW, PH, Opts);
    except
      Bytes := nil;
    end;
  finally
    Screen.Cursor := OldCursor;
  end;
  FreeAndNil(FPreview);
  if Length(Bytes) > 0 then
  begin
    Stream := TBytesStream.Create(Bytes);
    Png := TPngImage.Create;
    try
      Png.LoadFromStream(Stream);
      FPreview := TBitmap.Create;
      FPreview.PixelFormat := pf24bit;
      FPreview.SetSize(Png.Width, Png.Height);
      FPreview.Canvas.Brush.Color := clWhite;
      FPreview.Canvas.FillRect(Rect(0, 0, FPreview.Width, FPreview.Height));
      if Opts.Transparent then
      begin
        // szachownica pod przezroczystymi miejscami
        FPreview.Canvas.Brush.Color := RGB(204, 204, 204);
        for Y := 0 to (FPreview.Height - 1) div 8 do
          for X := 0 to (FPreview.Width - 1) div 8 do
            if (X + Y) and 1 = 1 then
              FPreview.Canvas.FillRect(Rect(X * 8, Y * 8, X * 8 + 8, Y * 8 + 8));
      end;
      FPreview.Canvas.Draw(0, 0, Png);
    finally
      Png.Free;
      Stream.Free;
    end;
  end;
  pbPreview.Invalidate;
end;

procedure TSvgSizeDlg.pbPreviewPaint(Sender: TObject);
begin
  pbPreview.Canvas.Brush.Color := ThemeFace;
  pbPreview.Canvas.FillRect(pbPreview.ClientRect);
  if FPreview <> nil then
    pbPreview.Canvas.Draw((pbPreview.Width - FPreview.Width) div 2,
      (pbPreview.Height - FPreview.Height) div 2, FPreview);
end;

// Zmiana szerokosci (albo wlaczenie "Zachowaj proporcje") przelicza wysokosc
// wg proporcji rozmiaru naturalnego z pliku.
procedure TSvgSizeDlg.edtWidthChange(Sender: TObject);
var
  W: Integer;
begin
  if FUpdating then Exit;
  if not chkRatio.Checked then
  begin
    UpdateGapRange;
    SchedulePreview;
    Exit;
  end;
  W := StrToIntDef(edtWidth.Text, 0);
  if W < 1 then Exit;
  FUpdating := True;
  try
    edtHeight.Text := IntToStr(Max(1, Round(W * FNatH / FNatW)));
  finally
    FUpdating := False;
  end;
  UpdateGapRange;
  SchedulePreview;
end;

procedure TSvgSizeDlg.edtHeightChange(Sender: TObject);
var
  H: Integer;
begin
  if FUpdating then Exit;
  if not chkRatio.Checked then
  begin
    UpdateGapRange;
    SchedulePreview;
    Exit;
  end;
  H := StrToIntDef(edtHeight.Text, 0);
  if H < 1 then Exit;
  FUpdating := True;
  try
    edtWidth.Text := IntToStr(Max(1, Round(H * FNatW / FNatH)));
  finally
    FUpdating := False;
  end;
  UpdateGapRange;
  SchedulePreview;
end;

// Dwa pola i suwak dotycza tylko wycinania linii - bez niego sa nieaktywne.
procedure TSvgSizeDlg.chkLinesClick(Sender: TObject);
begin
  chkDark.Enabled := chkLines.Checked;
  lblGap.Enabled := chkLines.Checked;
  tbGap.Enabled := chkLines.Checked;
  lblGapVal.Enabled := chkLines.Checked;
  SchedulePreview;
end;

procedure TSvgSizeDlg.tbGapChange(Sender: TObject);
begin
  lblGapVal.Caption := IntToStr(tbGap.Position);
  if not FGapSync and (FGapSide > 0) then
    FGapRel := tbGap.Position / FGapSide;
  SchedulePreview;
end;

initialization
  SvgPrompt := ShowSvgSizeDlg;

end.
