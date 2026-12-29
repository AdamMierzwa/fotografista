unit frmPhotoPrintDlg;

// Odbitka (2026-12-25): okno zamawiania odbitki jak dawniej u fotografa -
// format, papier i brzeg; "Utnij jeszcze raz" przesuwa kartke pod gilotyna.
// Liczenie w uPhotoPrint. Podglad calej odbitki z prawej, pod ustawieniami
// lewy gorny rog z bliska (tam widac papier i zabki). Krok makra PHOTOPRINT:
// format|papier|brzeg|ciecie. Ustawienia pamietane do zamkniecia programu.
// Okno tworzone w kodzie (wzorzec frmExifFrameDlg).

interface

uses
  Winapi.Windows, System.SysUtils, System.Types, System.Classes, System.Math,
  System.UITypes, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls,
  Vcl.ExtCtrls, uI18n, uTitleBar, uPhotoPrint;

type
  TPhotoPrintForm = class(TFotoForm)
    pboxPreview: TPaintBox;
    pboxDetail: TPaintBox;
    lblFormat: TLabel;
    cbFormat: TComboBox;
    lblPaper: TLabel;
    cbPaper: TComboBox;
    lblEdge: TLabel;
    cbEdge: TComboBox;
    btnCut: TButton;
    btnOK: TButton;
    btnCancel: TButton;
  private
    FBase: TBitmap;          // zdjecie z wymazanymi miejscami na bialo
    FSmall: TBitmap;         // pomniejszone do podgladu calosci
    FWhole, FCorner: TBitmap;
    FParams: TPhotoPrintParams;
    procedure ControlChange(Sender: TObject);
    procedure CutClick(Sender: TObject);
    procedure PreviewPaint(Sender: TObject);
    procedure RenderPart(Dst, Source: TBitmap; ASourceScale, APpm: Double;
      AWidth, AHeight: Integer);
    procedure ApplyPreview;
  public
    constructor Create(AOwner: TComponent; ABmp, AAlpha: TBitmap); reintroduce;
    destructor Destroy; override;
    procedure AfterConstruction; override;
    procedure RefitButtons; override;
  end;

function PhotoPrintToParams(const AParams: TPhotoPrintParams): string;
function PhotoPrintFromParams(const Params: string): TPhotoPrintParams;
function PhotoPrintMacroDetails(const Params: string): TArray<string>;
// Okno; True = OK. AAlpha = maska przezroczystosci zdjecia albo nil.
function ShowPhotoPrintDlg(ABmp, AAlpha: TBitmap;
  out AParams: TPhotoPrintParams): Boolean;

implementation

const
  cPreviewLong = 400;
  cPreviewShort = 300;
  cSmallSide = 1000;
  cDetailPpm = 16.0;       // pikseli na milimetr w podgladzie z bliska
  cCutMax = 9999;

var
  gPrintParams: TPhotoPrintParams = (Size: 1; Paper: 0; Edge: 1; Cut: 1);

function SizeName(AIndex: Integer): string;
begin
  case AIndex of
    0: Result := FormatFloat('0.0', 4.5) + ' × 6 cm';
    1: Result := '6 × 9 cm';
  else
    Result := '9 × 14 cm';
  end;
end;

function PaperName(AIndex: Integer): string;
begin
  if AIndex = 0 then
    Result := T('Smooth semi-matte')
  else
    Result := T('Heavy textured');
end;

function EdgeName(AIndex: Integer): string;
begin
  if AIndex = 0 then
    Result := T('Straight')
  else
    Result := T('Deckled');
end;

function PhotoPrintToParams(const AParams: TPhotoPrintParams): string;
begin
  Result := IntToStr(AParams.Size) + '|' + IntToStr(AParams.Paper) + '|' +
    IntToStr(AParams.Edge) + '|' + IntToStr(AParams.Cut);
end;

function PhotoPrintFromParams(const Params: string): TPhotoPrintParams;
var
  P: TArray<string>;

  function Value(AIndex, ADefault, AMin, AMax: Integer): Integer;
  begin
    Result := ADefault;
    if AIndex <= High(P) then
      Result := EnsureRange(StrToIntDef(P[AIndex], ADefault), AMin, AMax);
  end;

begin
  P := Params.Split(['|']);
  Result.Size := Value(0, 1, 0, cPrintSizeCount - 1);
  Result.Paper := Value(1, 0, 0, 1);
  Result.Edge := Value(2, 1, 0, 1);
  Result.Cut := Value(3, 1, 1, cCutMax);
end;

function PhotoPrintMacroDetails(const Params: string): TArray<string>;
var
  P: TPhotoPrintParams;
begin
  P := PhotoPrintFromParams(Params);
  SetLength(Result, 3);
  Result[0] := T('Format') + LabelColon + SizeName(P.Size);
  Result[1] := T('Paper') + LabelColon + PaperName(P.Paper);
  Result[2] := T('Edge') + LabelColon + EdgeName(P.Edge);
end;

{ TPhotoPrintForm }

function NewLabel(AOwner: TWinControl; const ACaption: string): TLabel;
begin
  Result := TLabel.Create(AOwner);
  Result.Parent := AOwner;
  Result.StyleElements := [seClient, seBorder];
  Result.Caption := ACaption;
end;

function NewCombo(AOwner: TWinControl; const AItems: array of string;
  AIndex: Integer; AEvent: TNotifyEvent): TComboBox;
var
  S: string;
begin
  Result := TComboBox.Create(AOwner);
  Result.Parent := AOwner;
  Result.Style := csDropDownList;
  for S in AItems do
    Result.Items.Add(S);
  Result.ItemIndex := AIndex;
  Result.OnChange := AEvent;
end;

function NewButton(AOwner: TWinControl; const ACaption: string): TButton;
begin
  Result := TButton.Create(AOwner);
  Result.Parent := AOwner;
  Result.Caption := ACaption;
end;

constructor TPhotoPrintForm.Create(AOwner: TComponent; ABmp, AAlpha: TBitmap);
var
  Scale: Double;
begin
  inherited CreateNew(AOwner);
  Caption := T('Photo print');
  DoubleBuffered := True;
  BorderStyle := bsDialog;
  BorderIcons := [biSystemMenu];
  Position := poScreenCenter;
  FParams := gPrintParams;

  FBase := TBitmap.Create;
  FBase.Assign(ABmp);
  if FBase.PixelFormat <> pf24bit then
    FBase.PixelFormat := pf24bit;
  FlattenOnPaper(FBase, AAlpha);
  Scale := Min(1.0, cSmallSide / Max(FBase.Width, FBase.Height));
  FSmall := TBitmap.Create;
  FSmall.PixelFormat := pf24bit;
  FSmall.SetSize(Max(1, Round(FBase.Width * Scale)),
    Max(1, Round(FBase.Height * Scale)));
  SetStretchBltMode(FSmall.Canvas.Handle, HALFTONE);
  SetBrushOrgEx(FSmall.Canvas.Handle, 0, 0, nil);
  FSmall.Canvas.StretchDraw(Rect(0, 0, FSmall.Width, FSmall.Height), FBase);
  FWhole := TBitmap.Create;
  FCorner := TBitmap.Create;

  pboxPreview := TPaintBox.Create(Self);
  pboxPreview.Parent := Self;
  pboxPreview.OnPaint := PreviewPaint;
  pboxDetail := TPaintBox.Create(Self);
  pboxDetail.Parent := Self;
  pboxDetail.OnPaint := PreviewPaint;

  lblFormat := NewLabel(Self, T('Format') + LabelColon);
  cbFormat := NewCombo(Self, [SizeName(0), SizeName(1), SizeName(2)],
    FParams.Size, ControlChange);
  lblFormat.FocusControl := cbFormat;
  lblPaper := NewLabel(Self, T('Paper') + LabelColon);
  cbPaper := NewCombo(Self, [PaperName(0), PaperName(1)], FParams.Paper,
    ControlChange);
  lblPaper.FocusControl := cbPaper;
  lblEdge := NewLabel(Self, T('Edge') + LabelColon);
  cbEdge := NewCombo(Self, [EdgeName(0), EdgeName(1)], FParams.Edge,
    ControlChange);
  lblEdge.FocusControl := cbEdge;
  btnCut := NewButton(Self, T('Cut again'));
  btnCut.OnClick := CutClick;
  btnCut.Enabled := FParams.Edge <> 0;

  btnOK := NewButton(Self, T('OK'));
  btnOK.ModalResult := mrOk;
  btnOK.Default := True;
  btnCancel := NewButton(Self, T('Cancel'));
  btnCancel.ModalResult := mrCancel;
  btnCancel.Cancel := True;
end;

destructor TPhotoPrintForm.Destroy;
begin
  FBase.Free;
  FSmall.Free;
  FWhole.Free;
  FCorner.Free;
  inherited;
end;

procedure TPhotoPrintForm.AfterConstruction;
begin
  inherited;
  RefitButtons;
end;

procedure TPhotoPrintForm.ControlChange(Sender: TObject);
begin
  FParams.Size := Max(0, cbFormat.ItemIndex);
  FParams.Paper := Max(0, cbPaper.ItemIndex);
  FParams.Edge := Max(0, cbEdge.ItemIndex);
  btnCut.Enabled := FParams.Edge <> 0;
  ApplyPreview;
end;

procedure TPhotoPrintForm.CutClick(Sender: TObject);
begin
  FParams.Cut := FParams.Cut mod cCutMax + 1;
  ApplyPreview;
end;

// Lewy gorny kawalek odbitki AWidth x AHeight (najwyzej cala) w skali APpm.
// Source = zdjecie pomniejszone ASourceScale razy. Poza zabkami szachownica,
// jak w oknie glownym: tam wynik jest przezroczysty.
procedure TPhotoPrintForm.RenderPart(Dst, Source: TBitmap;
  ASourceScale, APpm: Double; AWidth, AHeight: Integer);
var
  Print: TPhotoPrint;
  Part, Mask: TBitmap;
  FullPicW, FullPicH, PartW, PartH, X, Y, A, C, Seed: Integer;
  RatioX, RatioY: Double;
  D: PPrintRow;
  M: PPrintBytes;
begin
  Part := nil;
  Mask := nil;
  Print := TPhotoPrint.Create;
  try
    Seed := PhotoPrintSeed(FBase, FParams.Cut);
    Print.Layout(FBase.Width, FBase.Height, FParams, 0, Seed);
    FullPicW := Print.PicW;
    FullPicH := Print.PicH;
    Print.Layout(FBase.Width, FBase.Height, FParams, Min(APpm, Print.Ppm),
      Seed);
    AWidth := Min(AWidth, Print.FullW);
    AHeight := Min(AHeight, Print.FullH);
    PartW := EnsureRange(AWidth - Print.PicX, 1, Print.PicW);
    PartH := EnsureRange(AHeight - Print.PicY, 1, Print.PicH);
    RatioX := FullPicW / Print.PicW * ASourceScale;
    RatioY := FullPicH / Print.PicH * ASourceScale;

    Part := TBitmap.Create;
    Part.PixelFormat := pf24bit;
    Part.SetSize(PartW, PartH);
    SetStretchBltMode(Part.Canvas.Handle, HALFTONE);
    SetBrushOrgEx(Part.Canvas.Handle, 0, 0, nil);
    StretchBlt(Part.Canvas.Handle, 0, 0, PartW, PartH, Source.Canvas.Handle,
      Round(Print.CropX * ASourceScale), Round(Print.CropY * ASourceScale),
      Max(1, Round(PartW * RatioX)), Max(1, Round(PartH * RatioY)), SRCCOPY);
    Print.CropX := 0;
    Print.CropY := 0;

    Dst.PixelFormat := pf24bit;
    Dst.SetSize(AWidth, AHeight);
    if FParams.Edge <> 0 then
    begin
      Mask := TBitmap.Create;
      Mask.PixelFormat := pf8bit;
      Mask.SetSize(AWidth, AHeight);
    end;
    Print.Render(Part, Dst, Mask, FParams);
    if Mask <> nil then
      for Y := 0 to AHeight - 1 do
      begin
        D := Dst.ScanLine[Y];
        M := Mask.ScanLine[Y];
        for X := 0 to AWidth - 1 do
        begin
          A := M[X];
          if A = 255 then Continue;
          C := 120;
          if Odd(X div 6 + Y div 6) then C := 150;
          D[X].B := (D[X].B * A + C * (255 - A)) div 255;
          D[X].G := (D[X].G * A + C * (255 - A)) div 255;
          D[X].R := (D[X].R * A + C * (255 - A)) div 255;
        end;
      end;
  finally
    Part.Free;
    Mask.Free;
    Print.Free;
  end;
end;

procedure TPhotoPrintForm.ApplyPreview;
var
  Print: TPhotoPrint;
  WholePpm: Double;
begin
  if (pboxDetail = nil) or (pboxDetail.Width < 2) or (FCorner = nil) then Exit;
  // skala, przy ktorej cala odbitka miesci sie w polu podgladu
  Print := TPhotoPrint.Create;
  try
    Print.Layout(FBase.Width, FBase.Height, FParams, 0,
      PhotoPrintSeed(FBase, FParams.Cut));
    WholePpm := Print.Ppm * Min((pboxPreview.Width - 3) / Print.FullW,
      (pboxPreview.Height - 3) / Print.FullH);
  finally
    Print.Free;
  end;
  RenderPart(FWhole, FSmall, FSmall.Width / FBase.Width, WholePpm,
    pboxPreview.Width, pboxPreview.Height);
  RenderPart(FCorner, FBase, 1.0, cDetailPpm, pboxDetail.Width,
    pboxDetail.Height);
  pboxPreview.Invalidate;
  pboxDetail.Invalidate;
end;

procedure TPhotoPrintForm.PreviewPaint(Sender: TObject);
var
  Box: TPaintBox;
  Bmp: TBitmap;
  X, Y: Integer;
begin
  Box := Sender as TPaintBox;
  if Box = pboxDetail then
    Bmp := FCorner
  else
    Bmp := FWhole;
  X := 0;
  Y := 0;
  if Box = pboxPreview then
  begin
    X := (Box.Width - Bmp.Width) div 2;
    Y := (Box.Height - Bmp.Height) div 2;
  end;
  Box.Canvas.Draw(X, Y, Bmp);
  // tlo tylko wokol obrazu - bez zamalowania calego pola (migniecie)
  ExcludeClipRect(Box.Canvas.Handle, X, Y, X + Bmp.Width, Y + Bmp.Height);
  Box.Canvas.Brush.Color := ThemeFace;
  Box.Canvas.FillRect(Box.ClientRect);
end;

// Uklad zwarty: etykiety obok list, pod nimi przycisk ciecia i rog z bliska;
// cala odbitka z prawej.
procedure TPhotoPrintForm.RefitButtons;
var
  M, Y, TH, CbX, CbW, ColW, I: Integer;
  Combo: TComboBox;

  procedure PlaceRow(ALabel: TLabel; ACombo: TComboBox);
  begin
    ACombo.SetBounds(M + CbX, Y, CbW, ACombo.Height);
    ALabel.SetBounds(M, Y + (ACombo.Height - TH) div 2,
      Canvas.TextWidth(ALabel.Caption), TH);
    Y := Y + ACombo.Height + RowGap;
  end;

begin
  inherited;
  if btnCancel = nil then Exit;
  M := CtrlGap * 3;
  Canvas.Font.Assign(Font);
  TH := Canvas.TextHeight('Wg');
  CbX := Max(Canvas.TextWidth(lblFormat.Caption),
    Max(Canvas.TextWidth(lblPaper.Caption), Canvas.TextWidth(lblEdge.Caption))) +
    CtrlGap * 2;
  CbW := 0;
  for Combo in TArray<TComboBox>.Create(cbFormat, cbPaper, cbEdge) do
    for I := 0 to Combo.Items.Count - 1 do
      CbW := Max(CbW, Canvas.TextWidth(Combo.Items[I]));
  CbW := CbW + TH * 2 + CtrlGap * 2;
  FitButton(btnCut);
  CbW := Max(CbW, btnCut.Width);
  ColW := CbX + CbW;

  Y := M;
  PlaceRow(lblFormat, cbFormat);
  PlaceRow(lblPaper, cbPaper);
  PlaceRow(lblEdge, cbEdge);
  btnCut.Left := M + CbX;
  btnCut.Top := Y;
  Y := Y + btnCut.Height + SectionGap;
  pboxDetail.SetBounds(M, Y, ColW, Max(TH * 5, M + cPreviewShort - Y));
  Y := Y + pboxDetail.Height + SectionGap;

  if FBase.Width >= FBase.Height then
    pboxPreview.SetBounds(M + ColW + M * 2, M, cPreviewLong, cPreviewShort)
  else
    pboxPreview.SetBounds(M + ColW + M * 2, M, cPreviewShort, cPreviewLong);
  FitButtonGroup([btnOK, btnCancel]);
  btnOK.Top := Max(Y, StackBelow(pboxPreview, SectionGap));
  btnCancel.Top := btnOK.Top;
  ButtonsToLeft([btnOK, btnCancel], M);
  FitToContent(SectionGap, M);
  AlignButtonsRight([btnOK, btnCancel], M);
  ApplyPreview;
end;

function ShowPhotoPrintDlg(ABmp, AAlpha: TBitmap;
  out AParams: TPhotoPrintParams): Boolean;
var
  F: TPhotoPrintForm;
begin
  Result := False;
  AParams := gPrintParams;
  if (ABmp = nil) or (ABmp.Width = 0) then Exit;
  F := TPhotoPrintForm.Create(nil, ABmp, AAlpha);
  try
    if F.ShowModal <> mrOk then Exit;
    gPrintParams := F.FParams;
    AParams := gPrintParams;
    Result := True;
  finally
    F.Free;
  end;
end;

end.
