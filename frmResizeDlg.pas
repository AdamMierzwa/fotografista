unit frmResizeDlg;

interface

uses
  Winapi.Windows,
  System.SysUtils, System.UITypes, System.Classes, System.Math,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, uTitleBar, uI18n, uTransform;

type
  TResizeDlg = class(TFotoForm)
    pnlRadio: TPanel;
    pnlInput: TPanel;
    pnlBottom: TPanel;
    rbManual: TRadioButton;
    rbAutoPct: TRadioButton;
    lblMethod: TLabel;
    lblWidth: TLabel;
    lblHeight: TLabel;
    edWidth: TEdit;
    edHeight: TEdit;
    chkAspect: TCheckBox;
    lblPercent: TLabel;
    tbPercent: TTrackBar;
    lblPctValue: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    pnlSampling: TPanel;
    lblSampling: TLabel;
    rbNearest: TRadioButton;
    rbBilinear: TRadioButton;
    rbBicubic: TRadioButton;
    rbLanczos: TRadioButton;
    procedure rbManualClick(Sender: TObject);
    procedure rbAutoPctClick(Sender: TObject);
    procedure edWidthChange(Sender: TObject);
    procedure edHeightChange(Sender: TObject);
    procedure tbPercentChange(Sender: TObject);
    procedure chkAspectClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
  private
    FOrigW, FOrigH: Integer;
    FUpdating: Boolean;
    procedure SetMode(IsAuto: Boolean);
    procedure SyncFromPercent;
    procedure SyncAspectFromWidth;
    procedure SyncAspectFromHeight;
    function GetSampling: TResampleMethod;
    procedure CheckSize(Sender: TObject; var CanClose: Boolean);
  public
    procedure LayoutDialog;
    property OrigWidth: Integer read FOrigW write FOrigW;
    property OrigHeight: Integer read FOrigH write FOrigH;
  end;

var
  ResizeSourceBmp: TBitmap = nil;

function ShowResizeDlg(out NewW, NewH: Integer;
  out Sampling: TResampleMethod): Boolean;

implementation

{$R *.dfm}

procedure TResizeDlg.FormCreate(Sender: TObject);
begin
  { Podmiana napisow musi sie odbyc przed LayoutDialog - tam sa mierzone
    szerokosci. Wzorzec: frmAmigaBGDlg, frmLauncherDlg. }
  TranslateForm(Self);
end;

// OK z rozmiarem, ktorego program nie policzy (literowka w polu): komunikat,
// okno zostaje. Granica jak w TCustomBitmap32.ChangeSize (4 bajty na piksel).
procedure TResizeDlg.CheckSize(Sender: TObject; var CanClose: Boolean);
const
  cMaxPixels = MaxInt div 4;
begin
  if ModalResult <> mrOk then Exit;
  if Int64(Max(1, StrToIntDef(edWidth.Text, FOrigW))) *
     Max(1, StrToIntDef(edHeight.Text, FOrigH)) > cMaxPixels then
  begin
    CanClose := False;
    MessageDlg(Format(T('The image size is too large. The maximum is %d megapixels.'),
      [cMaxPixels div 1000000]), mtWarning, [mbOK], 0);
  end;
end;

function TResizeDlg.GetSampling: TResampleMethod;
begin
  if rbNearest.Checked then Result := rsmNearest
  else if rbBilinear.Checked then Result := rsmBilinear
  else if rbLanczos.Checked then Result := rsmLanczos
  else Result := rsmBicubic;
end;

{ Jawny layout liczony z fontu, wzorzec frmStereogramDlg.LayoutDialog.
  Panele nie maja Align - inaczej FitToContent mierzylby panel rozciagniety
  do ClientWidth i okno roslo by o margines przy kazdym wywolaniu. }
procedure TResizeDlg.LayoutDialog;
var
  Margin, ColLeft, ColW, LblColW, PadT, W: Integer;
  SmpLeft, SmpW, I: Integer;
  SmpRadios: array[0..3] of TRadioButton;
begin
  Margin := CtrlGap * 3;
  ColLeft := Margin;
  PadT := CtrlGap * 2;

  { Radio i checkbox nie skaluja sie automatycznie - liczymy szerokosc
    z przetlumaczonego captiona plus ButtonPad na kółko i odstep. }
  Self.Canvas.Font.Assign(rbManual.Font);
  rbManual.Width := Self.Canvas.TextWidth(rbManual.Caption) + ButtonPad;
  Self.Canvas.Font.Assign(rbAutoPct.Font);
  rbAutoPct.Width := Self.Canvas.TextWidth(rbAutoPct.Caption) + ButtonPad;
  Self.Canvas.Font.Assign(chkAspect.Font);
  chkAspect.Width := Self.Canvas.TextWidth(chkAspect.Caption) + ButtonPad;
  // wysokosc z czcionki - w .dfm 17 px, przy 12 pt tekst ma 21 px (kontrola
  // ukladu 2026-11-08)
  chkAspect.Height := Self.Canvas.TextHeight('Wg') + 4;
  rbManual.Height := chkAspect.Height;
  rbAutoPct.Height := chkAspect.Height;

  FitButtonGroup([btnOK, btnCancel]);

  { TLabel ma AutoSize = True, wiec po TranslateForm jego Width jest juz
    zmierzone przez VCL - tutaj tylko czytamy. }
  LblColW := Max(lblWidth.Width, lblHeight.Width);

  ColW := LblColW + CtrlGap * 2 + edWidth.Width;
  W := rbManual.Width + CtrlGap * 2 + rbAutoPct.Width;
  if W > ColW then ColW := W;
  if chkAspect.Width > ColW then ColW := chkAspect.Width;
  if lblPercent.Width > ColW then ColW := lblPercent.Width;

  pnlRadio.Left := 0;
  pnlRadio.Top := 0;
  pnlRadio.Width := ColLeft + ColW;
  lblMethod.Left := ColLeft;
  lblMethod.Top := PadT;
  rbManual.Left := ColLeft;
  rbManual.Top := StackBelow(lblMethod, RowGap);
  rbAutoPct.Left := ColLeft + rbManual.Width + CtrlGap * 2;
  rbAutoPct.Top := rbManual.Top;
  pnlRadio.Height := StackBelow(rbManual, PadT);

  pnlInput.Left := 0;
  pnlInput.Top := pnlRadio.Height;
  pnlInput.Width := ColLeft + ColW;
  edWidth.Left := ColLeft + LblColW + CtrlGap * 2;
  edHeight.Left := edWidth.Left;
  lblWidth.Left := ColLeft;
  lblHeight.Left := ColLeft;
  edWidth.Top := PadT;
  edHeight.Top := PadT + edWidth.Height + RowGap;
  lblWidth.Top := PadT + (edWidth.Height - lblWidth.Height) div 2;
  lblHeight.Top := PadT + edWidth.Height + RowGap + (edHeight.Height - lblHeight.Height) div 2;
  pnlInput.Height := StackBelow(edHeight, PadT);

  chkAspect.Left := ColLeft;
  chkAspect.Top := StackBelow(pnlInput, SectionGap);
  lblPercent.Left := ColLeft;
  lblPercent.Top := StackBelow(chkAspect, RowGap);
  tbPercent.Left := ColLeft;
  tbPercent.Top := StackBelow(lblPercent, RowGap);
  tbPercent.Width := ColW;
  lblPctValue.Left := ColLeft + (ColW - lblPctValue.Width) div 2;
  lblPctValue.Top := StackBelow(tbPercent, RowGap);

  { Prawa kolumna - Probkowanie. Panel bez Align, za lewa kolumna z odstepem
    SectionGap * 2; szerokosc z najdluzszego radia lub naglowka, wiec przy
    12 pt i dlugich jezykach kolumny nie zachodza na siebie. Radia w panelu
    tworza osobna grupe (Recznie/Automatycznie sa w pnlRadio). }
  SmpRadios[0] := rbNearest;
  SmpRadios[1] := rbBilinear;
  SmpRadios[2] := rbBicubic;
  SmpRadios[3] := rbLanczos;
  SmpW := lblSampling.Width;
  for I := 0 to High(SmpRadios) do
  begin
    Self.Canvas.Font.Assign(SmpRadios[I].Font);
    SmpRadios[I].Width := Self.Canvas.TextWidth(SmpRadios[I].Caption) + ButtonPad;
    SmpRadios[I].Height := chkAspect.Height;
    if SmpRadios[I].Width > SmpW then SmpW := SmpRadios[I].Width;
  end;
  SmpLeft := ColLeft + ColW + SectionGap * 2;
  pnlSampling.Left := SmpLeft;
  pnlSampling.Top := 0;
  pnlSampling.Width := SmpW;
  lblSampling.Left := 0;
  lblSampling.Top := PadT;
  rbNearest.Left := 0;
  rbNearest.Top := StackBelow(lblSampling, RowGap);
  for I := 1 to High(SmpRadios) do
  begin
    SmpRadios[I].Left := 0;
    SmpRadios[I].Top := StackBelow(SmpRadios[I - 1], RowGap);
  end;
  pnlSampling.Height := StackBelow(rbLanczos, PadT);

  pnlBottom.Left := 0;
  pnlBottom.Top := Max(StackBelow(lblPctValue, SectionGap),
    StackBelow(pnlSampling, SectionGap));
  pnlBottom.Width := SmpLeft + SmpW;
  btnCancel.Top := PadT;
  btnOK.Top := PadT;
  pnlBottom.Height := StackBelow(btnOK, PadT);

  FitToContent(CtrlGap * 3, CtrlGap * 3);
  AlignButtonsRight([btnOK, btnCancel], CtrlGap * 3);
  FitHeight(CtrlGap * 3);
end;

function ShowResizeDlg(out NewW, NewH: Integer;
  out Sampling: TResampleMethod): Boolean;
var
  Dlg: TResizeDlg;
begin
  Result := False;
  Sampling := rsmBicubic;
  if ResizeSourceBmp = nil then Exit;
  Dlg := TResizeDlg.Create(Application);
  try
    Dlg.FOrigW := ResizeSourceBmp.Width;
    Dlg.FOrigH := ResizeSourceBmp.Height;
    Dlg.edWidth.Text := IntToStr(Dlg.FOrigW);
    Dlg.edHeight.Text := IntToStr(Dlg.FOrigH);
    Dlg.chkAspect.Checked := True;
    Dlg.tbPercent.Position := 100;
    Dlg.lblPctValue.Caption := '100%';
    Dlg.rbManual.Checked := True;
    Dlg.rbBicubic.Checked := True;
    Dlg.SetMode(False);
    Dlg.LayoutDialog;
    Dlg.OnCloseQuery := Dlg.CheckSize;
    Result := Dlg.ShowModal = mrOk;
    if Result then
    begin
      NewW := StrToIntDef(Dlg.edWidth.Text, Dlg.FOrigW);
      NewH := StrToIntDef(Dlg.edHeight.Text, Dlg.FOrigH);
      if NewW < 1 then NewW := 1;
      if NewH < 1 then NewH := 1;
      Sampling := Dlg.GetSampling;
    end;
  finally
    Dlg.Free;
  end;
end;

procedure TResizeDlg.SetMode(IsAuto: Boolean);
begin
  edWidth.Enabled := not IsAuto;
  edHeight.Enabled := not IsAuto;
  chkAspect.Enabled := not IsAuto;
  tbPercent.Enabled := IsAuto;
end;

procedure TResizeDlg.rbManualClick(Sender: TObject);
begin
  SetMode(False);
end;

procedure TResizeDlg.rbAutoPctClick(Sender: TObject);
begin
  SetMode(True);
  SyncFromPercent;
end;

procedure TResizeDlg.SyncFromPercent;
var
  Pct: Double;
begin
  Pct := tbPercent.Position / 100.0;
  edWidth.Text := IntToStr(Max(1, Round(FOrigW * Pct)));
  edHeight.Text := IntToStr(Max(1, Round(FOrigH * Pct)));
end;

procedure TResizeDlg.tbPercentChange(Sender: TObject);
begin
  if not tbPercent.Enabled then Exit;
  lblPctValue.Caption := IntToStr(tbPercent.Position) + '%';
  SyncFromPercent;
end;

procedure TResizeDlg.SyncAspectFromWidth;
var
  W, H: Integer;
begin
  if FUpdating then Exit;
  FUpdating := True;
  try
    W := StrToIntDef(edWidth.Text, 0);
    if W > 0 then
    begin
      H := Max(1, Round(W * (FOrigH / FOrigW)));
      edHeight.Text := IntToStr(H);
    end;
  finally
    FUpdating := False;
  end;
end;

procedure TResizeDlg.SyncAspectFromHeight;
var
  W, H: Integer;
begin
  if FUpdating then Exit;
  FUpdating := True;
  try
    H := StrToIntDef(edHeight.Text, 0);
    if H > 0 then
    begin
      W := Max(1, Round(H * (FOrigW / FOrigH)));
      edWidth.Text := IntToStr(W);
    end;
  finally
    FUpdating := False;
  end;
end;

procedure TResizeDlg.edWidthChange(Sender: TObject);
begin
  if edWidth.Enabled and chkAspect.Checked then
    SyncAspectFromWidth;
end;

procedure TResizeDlg.edHeightChange(Sender: TObject);
begin
  if edHeight.Enabled and chkAspect.Checked then
    SyncAspectFromHeight;
end;

procedure TResizeDlg.chkAspectClick(Sender: TObject);
begin
  if chkAspect.Checked then
    SyncAspectFromWidth;
end;

end.
