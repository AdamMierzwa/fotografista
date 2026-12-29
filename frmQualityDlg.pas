unit frmQualityDlg;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls,
  uPrefs, uTitleBar;

type
  TQualityDlg = class(TFotoForm)
    gbJPEG: TGroupBox;
    lblJPGQuality: TLabel;
    tbJPGQuality: TTrackBar;
    lblJPGValue: TLabel;

    gbWebP: TGroupBox;
    lblWebPQuality: TLabel;
    tbWebPQuality: TTrackBar;
    lblWebPValue: TLabel;

    gbGIF: TGroupBox;
    chkGIFDither: TCheckBox;

    gbTIFF: TGroupBox;
    lblTIFFCompression: TLabel;
    rbLZW: TRadioButton;
    rbNone: TRadioButton;
    rbJPEG: TRadioButton;
    lblTIFFJPEG: TLabel;
    tbTIFFJPEGQuality: TTrackBar;
    lblTIFFJPEGValue: TLabel;

    gbMeta: TGroupBox;
    lblMetaFormats: TLabel;
    chkKeepMetadata: TCheckBox;
    chkStripGPS: TCheckBox;

    btnOK: TButton;
    btnCancel: TButton;
    procedure tbJPGQualityChange(Sender: TObject);
    procedure tbWebPQualityChange(Sender: TObject);
    procedure tbTIFFJPEGQualityChange(Sender: TObject);
    procedure rbTIFFCompressionClick(Sender: TObject);
    procedure chkKeepMetadataClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
  private
    function GetTIFFCompression: Integer;
    procedure UpdateJPGDisplay;
    procedure UpdateWebPDisplay;
    procedure UpdateTIFFJPEGDisplay;
    procedure UpdateTIFFJPEGState;
    procedure LayoutGroups;
    procedure LayoutVertical;
    function WrappedCheckHeight(Chk: TCheckBox): Integer;
    procedure FitSlider(TB: TTrackBar; Readout: TLabel);
  public
    procedure RefitButtons; override;
  end;

function ShowQualityDlg: Boolean;

implementation

{$R *.dfm}

function ShowQualityDlg: Boolean;
var
  Dlg: TQualityDlg;
begin
  Result := False;
  Dlg := TQualityDlg.Create(Application);
  try
    Dlg.tbJPGQuality.Position := Prefs.JPGQuality;
    Dlg.tbWebPQuality.Position := Prefs.WebPQuality;
    Dlg.tbTIFFJPEGQuality.Position := Prefs.TIFFJPEGQuality;
    case Prefs.TIFFCompression of
      0: Dlg.rbLZW.Checked := True;
      1: Dlg.rbNone.Checked := True;
      2: Dlg.rbJPEG.Checked := True;
    else
      Dlg.rbLZW.Checked := True;
    end;
    Dlg.chkKeepMetadata.Checked := Prefs.KeepMetadata;
    Dlg.chkStripGPS.Checked := Prefs.StripGPS;
    Dlg.chkGIFDither.Checked := Prefs.GIFDither;
    Dlg.chkKeepMetadataClick(nil);
    Dlg.UpdateTIFFJPEGState;
    Dlg.UpdateJPGDisplay;
    Dlg.UpdateWebPDisplay;
    Dlg.UpdateTIFFJPEGDisplay;
    if Dlg.ShowModal = mrOk then
    begin
      Prefs.JPGQuality := Dlg.tbJPGQuality.Position;
      Prefs.WebPQuality := Dlg.tbWebPQuality.Position;
      Prefs.TIFFCompression := Dlg.GetTIFFCompression;
      Prefs.TIFFJPEGQuality := Dlg.tbTIFFJPEGQuality.Position;
      Prefs.KeepMetadata := Dlg.chkKeepMetadata.Checked;
      Prefs.StripGPS := Dlg.chkStripGPS.Checked;
      Prefs.GIFDither := Dlg.chkGIFDither.Checked;
      SavePrefs;
      Result := True;
    end;
  finally
    Dlg.Free;
  end;
end;

{ TQualityDlg }

function TQualityDlg.GetTIFFCompression: Integer;
begin
  if rbLZW.Checked then Result := 0
  else if rbNone.Checked then Result := 1
  else Result := 2;
end;

procedure TQualityDlg.FormCreate(Sender: TObject);
begin
  tbJPGQuality.Min := 1;
  tbJPGQuality.Max := 100;
  tbWebPQuality.Min := 1;
  tbWebPQuality.Max := 100;
  tbTIFFJPEGQuality.Min := 1;
  tbTIFFJPEGQuality.Max := 100;
  LayoutGroups;
end;

// ReflowTrackBarRows patrzy tylko na bezposrednie dzieci hosta, a trzy suwaki
// tego okna siedza w TGroupBox (gbJPEG/gbWebP/gbTIFF) — w wywolaniu z
// TFotoForm.AfterConstruction Host = Self, wiec N = 0 i procedura wychodzi
// zanim cokolwiek policzy. Dlatego reflow idzie tu pojedynczo na kazda grupe
// (kazda ma plaski uklad, wiec algorytm helpera ma zastosowanie).
// Wysokosc kazdej grupy liczona jest z realnego konturu jej ostatniego
// dziecka, a Top kolejnych grup akumulatorem: Poprzedni.Top + Poprzedni.Height
// + SectionGap. Zero stalych 105/198 — przy innej czcionce i innych
// tlumaczeniach wszystko wynika z tresci.
// Dwie kolumny (okno zwarte, 2026-12-19): z lewej JPEG, WebP, GIF, z prawej
// TIFF i Informacje o zdjeciu (pola metadanych dotycza czterech formatow,
// wiec nie stoja w ramce JPEG). Szerokosc kolumn ustawia RefitButtons - po
// tlumaczeniu; uklad w pionie (LayoutVertical) po kazdej zmianie szerokosci,
// bo dlugie napisy pol wyboru lamia sie na kilka wierszy.
procedure TQualityDlg.LayoutGroups;
var
  I, J, Y, Shift, FirstTop, MinTop: Integer;
  Groups: array[0..4] of TGroupBox;
  Radios: array[0..2] of TRadioButton;
begin
  Groups[0] := gbJPEG;
  Groups[1] := gbWebP;
  Groups[2] := gbGIF;
  Groups[3] := gbTIFF;
  Groups[4] := gbMeta;

  // Pierwszy wiersz ramki pod jej tytulem: wysokosc tekstu + RowGap. Top z
  // .dfm (16-20 px) liczony byl dla 9 pt - przy 12 pt tytul ramki ma 16 px
  // i pierwszy wiersz przylegal do niego (6 px zamiast odstepu miedzy
  // wierszami, zrzut 2026-12-19). Cala zawartosc ramki w dol o roznice.
  Canvas.Font.Assign(Font);
  FirstTop := Canvas.TextHeight('Wg') + RowGap;
  for I := Low(Groups) to High(Groups) do
  begin
    if Groups[I].ControlCount = 0 then Continue;
    MinTop := MaxInt;
    for J := 0 to Groups[I].ControlCount - 1 do
      MinTop := Min(MinTop, Groups[I].Controls[J].Top);
    if MinTop < FirstTop then
      for J := 0 to Groups[I].ControlCount - 1 do
        Groups[I].Controls[J].Top := Groups[I].Controls[J].Top + FirstTop - MinTop;
  end;

  // lblTIFFCompression ma AutoSize, wiec przy wiekszej czcionce jego dolna
  // krawedz dochodzi do Top rbLZW i oba wiersze sie kleja (0 px przy 12 pt).
  // ReflowTrackBarRows tego nie rusza: druga seria (uTitleBar.pas:474) przesuwa
  // tylko kontrolki z Top > LastLabelOrigTop, a radia sa wyzej niz ostatnia
  // etykieta. Przesuwamy caly blok radia o brakujacy odstep liczony z tresci -
  // ta sama idematma co CumShift (uTitleBar.pas:479). Dolna granica grupy
  // wyznacza i tak czytnik suwaka (178-184 px vs 100-104 px radia), wiec
  // Height grupy i ClientHeight pozostaja bez zmian.
  Radios[0] := rbLZW;
  Radios[1] := rbNone;
  Radios[2] := rbJPEG;
  // Przelaczniki: wysokosc z czcionki (TH + 4, jak pola wyboru w
  // frmPerformanceDlg) i krok z tresci - z .dfm 20 px / krok 22 px, przy 12 pt
  // tekst 21 px (kontrola ukladu: TEKST-H). Wiersz Jakosc JPEG w TIFF pod nimi.
  Canvas.Font.Assign(rbLZW.Font);
  Y := lblTIFFCompression.Top + lblTIFFCompression.Height + RowGap;
  for I := Low(Radios) to High(Radios) do
  begin
    Radios[I].Height := Canvas.TextHeight('Wg') + 4;
    Radios[I].Top := Y;
    Inc(Y, Radios[I].Height + RowGap);
  end;
  Canvas.Font.Assign(Font);
  Shift := Max(0, Y - RowGap + SectionGap - lblTIFFJPEG.Top);
  lblTIFFJPEG.Top := lblTIFFJPEG.Top + Shift;
  tbTIFFJPEGQuality.Top := tbTIFFJPEGQuality.Top + Shift;
  lblTIFFJPEGValue.Top := lblTIFFJPEGValue.Top + Shift;

  ReflowTrackBarRows(gbJPEG);
  ReflowTrackBarRows(gbWebP);
  ReflowTrackBarRows(gbTIFF);

  LayoutVertical;
end;

// Wysokosc pola wyboru z lamaniem: tekst w szerokosci pola bez kwadracika
// (DT_WORDBREAK jak TCheckBoxStyleHook przy WordWrap); zapas na kwadracik
// raczej za duzy niz za maly - wtedy co najwyzej pusty wiersz, nie uciety.
function TQualityDlg.WrappedCheckHeight(Chk: TCheckBox): Integer;
var
  R: TRect;
  TH: Integer;
begin
  Canvas.Font.Assign(Chk.Font);
  TH := Canvas.TextHeight('Wg');
  R := Rect(0, 0, Max(TH, Chk.Width - GetSystemMetrics(SM_CXMENUCHECK) - CtrlGap * 2), 0);
  Winapi.Windows.DrawText(Canvas.Handle, PChar(Chk.Caption), -1, R,
    DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
  Canvas.Font.Assign(Font);
  Result := Max(TH, R.Bottom - R.Top) + 4;
end;

// Pola w ramkach GIF i Informacje o zdjeciu (wysokosc po zlamaniu), wysokosc
// ramek z zawartosci, dwie kolumny, przyciski i wysokosc okna.
procedure TQualityDlg.LayoutVertical;
var
  I, J, Y, Bottom, ColBottom: Integer;
  Groups: array[0..4] of TGroupBox;
begin
  Groups[0] := gbJPEG;
  Groups[1] := gbWebP;
  Groups[2] := gbGIF;
  Groups[3] := gbTIFF;
  Groups[4] := gbMeta;

  // pierwszy wiersz tam, gdzie etykieta suwaka JPEG; GPS wciete pod
  // pierwszym polem
  chkGIFDither.Height := WrappedCheckHeight(chkGIFDither);
  chkGIFDither.Top := lblJPGQuality.Top;
  lblMetaFormats.Top := lblJPGQuality.Top;
  chkKeepMetadata.Height := WrappedCheckHeight(chkKeepMetadata);
  chkKeepMetadata.Top := lblMetaFormats.Top + lblMetaFormats.Height + RowGap;
  chkStripGPS.Height := WrappedCheckHeight(chkStripGPS);
  chkStripGPS.Top := chkKeepMetadata.Top + chkKeepMetadata.Height + RowGap;

  for I := Low(Groups) to High(Groups) do
  begin
    Bottom := 0;
    for J := 0 to Groups[I].ControlCount - 1 do
      Bottom := Max(Bottom, Groups[I].Controls[J].Top + Groups[I].Controls[J].Height);
    Groups[I].Height := Bottom + CtrlGap * 2;
  end;

  // lewa kolumna: grupy 0..2, prawa: 3..4
  Y := Groups[0].Left;
  for I := 0 to 2 do
  begin
    Groups[I].Top := Y;
    Inc(Y, Groups[I].Height + SectionGap);
  end;
  ColBottom := Y;
  Y := Groups[0].Left;
  for I := 3 to 4 do
  begin
    Groups[I].Top := Y;
    Inc(Y, Groups[I].Height + SectionGap);
  end;
  ColBottom := Max(ColBottom, Y);

  btnOK.Top := ColBottom;
  btnCancel.Top := ColBottom;
  AlignButtonsRight([btnOK, btnCancel], CtrlGap * 3);
  FitHeight(CtrlGap * 3);
end;

procedure TQualityDlg.UpdateJPGDisplay;
begin
  lblJPGValue.Caption := IntToStr(tbJPGQuality.Position);
end;

procedure TQualityDlg.UpdateWebPDisplay;
begin
  lblWebPValue.Caption := IntToStr(tbWebPQuality.Position);
end;

procedure TQualityDlg.UpdateTIFFJPEGDisplay;
begin
  lblTIFFJPEGValue.Caption := IntToStr(tbTIFFJPEGQuality.Position);
end;

procedure TQualityDlg.UpdateTIFFJPEGState;
var
  Enab: Boolean;
begin
  Enab := rbJPEG.Checked;
  lblTIFFJPEG.Enabled := Enab;
  tbTIFFJPEGQuality.Enabled := Enab;
  lblTIFFJPEGValue.Enabled := Enab;
end;

procedure TQualityDlg.tbJPGQualityChange(Sender: TObject);
begin
  UpdateJPGDisplay;
end;

procedure TQualityDlg.tbWebPQualityChange(Sender: TObject);
begin
  UpdateWebPDisplay;
end;

procedure TQualityDlg.tbTIFFJPEGQualityChange(Sender: TObject);
begin
  UpdateTIFFJPEGDisplay;
end;

procedure TQualityDlg.rbTIFFCompressionClick(Sender: TObject);
begin
  UpdateTIFFJPEGState;
end;

// Szerokosc kolumny z czcionki, nie z najdluzszego napisu (2026-12-19:
// tytul i pole metadanych rozpychaly okno do 885 px przy 12 pt). Miara:
// napisy, ktorych nie da sie lamac (etykiety suwakow, przelaczniki TIFF,
// tytuly ramek), i minimum 28 cyfr szerokosci; dlugie pola wyboru i etykieta
// Dotyczy lamia sie (WordWrap), ramki rosna w pionie. Wolane przy pokazaniu
// okna, zmianie czcionki i jezyka (TFotoForm.RefitButtons) - po
// TranslateForm, wiec mierzy juz przetlumaczone napisy.
procedure TQualityDlg.RefitButtons;
var
  Check, M, Need, I: Integer;
  Groups: array[0..4] of TGroupBox;
  Radios: array[0..2] of TRadioButton;
  Labels: array[0..3] of TLabel;
begin
  inherited;
  Groups[0] := gbJPEG;
  Groups[1] := gbWebP;
  Groups[2] := gbGIF;
  Groups[3] := gbTIFF;
  Groups[4] := gbMeta;
  Radios[0] := rbLZW;
  Radios[1] := rbNone;
  Radios[2] := rbJPEG;
  Labels[0] := lblJPGQuality;
  Labels[1] := lblWebPQuality;
  Labels[2] := lblTIFFCompression;
  Labels[3] := lblTIFFJPEG;

  Canvas.Font.Assign(Font);
  M := lblJPGQuality.Left;   // margines w ramce
  Check := GetSystemMetrics(SM_CXMENUCHECK) + CtrlGap * 2;
  Need := Canvas.TextWidth('0') * 28;
  for I := Low(Labels) to High(Labels) do
    Need := Max(Need, Labels[I].Left + Canvas.TextWidth(Labels[I].Caption) + M);
  for I := Low(Radios) to High(Radios) do
    Need := Max(Need, Radios[I].Left + Check + Canvas.TextWidth(Radios[I].Caption) + M);
  // tytul ramki na obramowaniu: tekst + margines z obu stron
  for I := Low(Groups) to High(Groups) do
    Need := Max(Need, Canvas.TextWidth(Groups[I].Caption) + M * 3);

  for I := Low(Groups) to High(Groups) do
    Groups[I].Width := Need + (Groups[I].Width - Groups[I].ClientWidth);
  gbTIFF.Left := gbJPEG.Left + gbJPEG.Width + SectionGap;
  gbMeta.Left := gbTIFF.Left;
  ClientWidth := gbTIFF.Left + gbTIFF.Width + gbJPEG.Left;

  for I := Low(Radios) to High(Radios) do
    Radios[I].Width := gbTIFF.ClientWidth - Radios[I].Left - M;
  chkGIFDither.Width := gbGIF.ClientWidth - chkGIFDither.Left - M;
  // sama zmiana Width nie przelicza wysokosci etykiety z AutoSize - drugi
  // wiersz byl uciety; ponowne wlaczenie AutoSize liczy ja od nowa
  lblMetaFormats.AutoSize := False;
  lblMetaFormats.Width := gbMeta.ClientWidth - lblMetaFormats.Left - M;
  lblMetaFormats.AutoSize := True;
  chkKeepMetadata.Width := gbMeta.ClientWidth - chkKeepMetadata.Left - M;
  chkStripGPS.Width := gbMeta.ClientWidth - chkStripGPS.Left - M;
  // suwaki na cala szerokosc ramki, odczyt wysrodkowany pod suwakiem
  FitSlider(tbJPGQuality, lblJPGValue);
  FitSlider(tbWebPQuality, lblWebPValue);
  FitSlider(tbTIFFJPEGQuality, lblTIFFJPEGValue);

  // nowe szerokosci = inne lamanie, wiec uklad w pionie od nowa
  LayoutVertical;
end;

procedure TQualityDlg.FitSlider(TB: TTrackBar; Readout: TLabel);
begin
  TB.Width := TB.Parent.ClientWidth - TB.Left * 2;
  Readout.Left := TB.Left + (TB.Width - Readout.Width) div 2;
end;

procedure TQualityDlg.chkKeepMetadataClick(Sender: TObject);
begin
  chkStripGPS.Enabled := chkKeepMetadata.Checked;
end;

end.
