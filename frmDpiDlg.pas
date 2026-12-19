unit frmDpiDlg;

// Korektor > Zmien DPI: gestosc obrazu do zapisu i druku, bez przeliczania
// pikseli. Pole z liczba, szybki wybor 72-600, podglad wymiarow w druku.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ExtCtrls, uTitleBar;

const
  cDpiMin = 1;
  cDpiMax = 2400;

type
  TDpiDlg = class(TFotoForm)
    lblDpi: TLabel;
    edtDpi: TEdit;
    btn72: TButton;
    btn96: TButton;
    btn150: TButton;
    btn300: TButton;
    btn600: TButton;
    lblDims: TLabel;
    lblDimsVal: TLabel;
    lblPrint: TLabel;
    lblPrintVal: TLabel;
    lblNote: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure edtDpiChange(Sender: TObject);
    procedure btnPresetClick(Sender: TObject);
    procedure FormShow(Sender: TObject);
  private
    FImgW, FImgH: Integer;
    function CurrentDpi: Integer;
    procedure UpdatePrintSize;
  public
    procedure RefitButtons; override;
  end;

// AW, AH: wymiary obrazu w pikselach; ADpi: na wejsciu biezace DPI, po OK nowe.
function ShowDpiDlg(AW, AH: Integer; var ADpi: Integer): Boolean;

implementation

{$R *.dfm}

uses
  uI18n;

function ShowDpiDlg(AW, AH: Integer; var ADpi: Integer): Boolean;
var
  Dlg: TDpiDlg;
begin
  Dlg := TDpiDlg.Create(Application);
  try
    Dlg.FImgW := AW;
    Dlg.FImgH := AH;
    Dlg.edtDpi.Text := IntToStr(ADpi);
    // OK jest wylaczone przy zlej wartosci; CurrentDpi = 0 tylko na wszelki wypadek
    Result := (Dlg.ShowModal = mrOk) and (Dlg.CurrentDpi > 0);
    if Result then
      ADpi := Dlg.CurrentDpi;
  finally
    Dlg.Free;
  end;
end;

// 0, gdy pole puste albo poza zakresem
function TDpiDlg.CurrentDpi: Integer;
begin
  Result := StrToIntDef(Trim(edtDpi.Text), 0);
  if (Result < cDpiMin) or (Result > cDpiMax) then
    Result := 0;
end;

procedure TDpiDlg.UpdatePrintSize;
var
  Dpi: Integer;
  FS: TFormatSettings;
begin
  // separator jak w Informacji o obrazie (wymiary w druku)
  FS := TFormatSettings.Create;
  FS.DecimalSeparator := '.';
  lblDimsVal.Caption := Format('%d × %d px', [FImgW, FImgH]);
  Dpi := CurrentDpi;
  if Dpi > 0 then
    lblPrintVal.Caption := FormatFloat('0.0', FImgW / Dpi * 25.4, FS) + ' × ' +
      FormatFloat('0.0', FImgH / Dpi * 25.4, FS) + ' mm'
  else
    lblPrintVal.Caption := '—';
  btnOK.Enabled := Dpi > 0;
end;

procedure TDpiDlg.edtDpiChange(Sender: TObject);
begin
  UpdatePrintSize;
end;

// Tag przycisku = wartosc DPI
procedure TDpiDlg.btnPresetClick(Sender: TObject);
begin
  edtDpi.Text := IntToStr(TButton(Sender).Tag);
  edtDpi.SelectAll;
  UpdatePrintSize;
end;

procedure TDpiDlg.FormShow(Sender: TObject);
begin
  UpdatePrintSize;
  edtDpi.SelectAll;
  edtDpi.SetFocus;
end;

// Uklad z czcionki: wiersz pola, rzad przyciskow szybkiego wyboru, dwa wiersze
// podgladu (etykiety w jednej kolumnie), zawijana uwaga, OK/Anuluj do prawej.
procedure TDpiDlg.RefitButtons;
var
  Margin, LblW, ContentW, X, Y, I: Integer;
  Presets: array[0..4] of TButton;
begin
  inherited;
  Margin := CtrlGap * 3;
  Presets[0] := btn72;
  Presets[1] := btn96;
  Presets[2] := btn150;
  Presets[3] := btn300;
  Presets[4] := btn600;

  lblDpi.Caption := T('Resolution') + ' (DPI)' + LabelColon;
  lblDims.Caption := T('Dimensions') + LabelColon;
  lblPrint.Caption := T('Print size') + LabelColon;
  lblNote.Caption := T('Changing DPI does not resample pixels; it only changes the print size.');

  // kolumna etykiet: pole i wartosci podgladu zaczynaja sie w jednym miejscu
  LblW := Max(Canvas.TextWidth(lblDpi.Caption),
    Max(Canvas.TextWidth(lblDims.Caption), Canvas.TextWidth(lblPrint.Caption)));

  // wiersz 1: etykieta i pole
  edtDpi.SetBounds(Margin + LblW + CtrlGap, Margin,
    Canvas.TextWidth('00000') + CtrlGap * 4, edtDpi.Height);
  lblDpi.Left := Margin;
  lblDpi.Top := edtDpi.Top + (edtDpi.Height - lblDpi.Height) div 2;

  // wiersz 2: szybki wybor, wspolna szerokosc z najszerszego napisu
  FitButtonGroup(Presets, 0);
  X := Margin;
  Y := edtDpi.Top + edtDpi.Height + RowGap;
  for I := 0 to High(Presets) do
  begin
    Presets[I].Left := X;
    Presets[I].Top := Y;
    Inc(X, Presets[I].Width + CtrlGap);
  end;

  // wiersze 3-4: podglad wymiarow (szerokosc wartosci na najwiekszy obraz)
  Y := btn72.Top + btn72.Height + SectionGap;
  lblDims.SetBounds(Margin, Y, LblW, lblDims.Height);
  lblDimsVal.Left := edtDpi.Left;
  lblDimsVal.Top := Y;
  Y := Y + Canvas.TextHeight('Wg') + CtrlGap;
  lblPrint.SetBounds(Margin, Y, LblW, lblPrint.Height);
  lblPrintVal.Left := edtDpi.Left;
  lblPrintVal.Top := Y;

  ContentW := Max(X - CtrlGap - Margin, edtDpi.Left + edtDpi.Width - Margin);
  ContentW := Max(ContentW, edtDpi.Left - Margin +
    Canvas.TextWidth('99999.9 × 99999.9 mm'));

  // uwaga zawijana do szerokosci tresci
  lblNote.AutoSize := False;
  lblNote.WordWrap := True;
  lblNote.SetBounds(Margin, Y + Canvas.TextHeight('Wg') + SectionGap, ContentW, 0);
  lblNote.AutoSize := True;

  btnOK.Top := lblNote.Top + lblNote.Height + SectionGap;
  btnCancel.Top := btnOK.Top;
  ButtonsToLeft([btnOK, btnCancel], Margin);
  FitToContent(SectionGap, Margin);
  if ClientWidth < ContentW + Margin * 2 then
    ClientWidth := ContentW + Margin * 2;
  if ClientWidth < btnOK.Width + btnCancel.Width + CtrlGap * 2 + Margin * 2 then
    ClientWidth := btnOK.Width + btnCancel.Width + CtrlGap * 2 + Margin * 2;
  AlignButtonsRight([btnOK, btnCancel], Margin);
end;

end.
