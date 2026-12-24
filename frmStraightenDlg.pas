unit frmStraightenDlg;

// Obrot o dowolny kat (2026-12-20; dawniej Prostuj skan, +/-10 stopni).
// Kat suwakiem albo wpisany, albo z linii przeciagnietej po podgladzie wzdluz
// czegos, co ma byc poziome lub pionowe (wzor: PhotoImpact 12, s. 149-150).
// Rogi: przyciecie do prostokata albo caly obraz z przezroczystymi rogami.

interface

uses
  Winapi.Windows, Winapi.GDIPAPI, Winapi.GDIPOBJ,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, Vcl.Themes, uTitleBar;

type
  TStraightenDlg = class(TFotoForm)
    pboxPreview: TPaintBox;
    lblHint: TLabel;
    lblAngle: TLabel;
    tbAngle: TTrackBar;
    edAngle: TEdit;
    rbCrop: TRadioButton;
    rbExpand: TRadioButton;
    btnOK: TButton;
    btnCancel: TButton;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure tbAngleChange(Sender: TObject);
    procedure edAngleChange(Sender: TObject);
    procedure rbCornersClick(Sender: TObject);
    procedure pboxPreviewPaint(Sender: TObject);
    procedure pboxPreviewMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure pboxPreviewMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
  private
    FSourcePreview: TBitmap;
    FSrcGP: TGPBitmap;
    FUpdating: Boolean;
    FDragging: Boolean;
    FDragA, FDragB: TPoint;
    function Angle: Double;
    procedure SetAngle(Value: Double);
    procedure InitPreview;
  public
    procedure RefitButtons; override;
  end;

var
  StraightenSourceBmp: TBitmap = nil;

// Angle w stopniach (-180..180, krok 0,1); Expand = caly obraz z
// przezroczystymi rogami, inaczej przyciecie do prostokata.
function ShowStraightenDlg(out Angle: Double; out Expand: Boolean): Boolean;

implementation

{$R *.dfm}

uses
  uI18n, uPreviewFit, uTransform;

var
  GdiPlusToken: ULONG_PTR = 0;
  // ostatni wybor rogow, do zamkniecia programu
  gRotateExpand: Boolean = False;

function ShowStraightenDlg(out Angle: Double; out Expand: Boolean): Boolean;
var
  Dlg: TStraightenDlg;
begin
  Result := False;
  Angle := 0;
  Expand := False;
  if (StraightenSourceBmp = nil) or (StraightenSourceBmp.Width = 0) then Exit;
  Dlg := TStraightenDlg.Create(Application);
  try
    Dlg.InitPreview;
    FitPreviewToDialog(Dlg, Dlg.pboxPreview, Dlg.FSourcePreview.Width,
      Dlg.FSourcePreview.Height);
    Result := Dlg.ShowModal = mrOk;
    if Result then
    begin
      Angle := Dlg.Angle;
      Expand := Dlg.rbExpand.Checked;
      gRotateExpand := Expand;
    end;
  finally
    Dlg.Free;
  end;
end;

procedure TStraightenDlg.FormCreate(Sender: TObject);
var
  SI: TGDIPlusStartupInput;
begin
  if GdiPlusToken = 0 then
  begin
    SI.GdiplusVersion := 1;
    SI.DebugEventCallback := nil;
    SI.SuppressBackgroundThread := False;
    SI.SuppressExternalCodecs := False;
    GdiplusStartup(GdiPlusToken, @SI, nil);
  end;
  FUpdating := True;
  try
    tbAngle.Min := -1800;
    tbAngle.Max := 1800;
    tbAngle.Position := 0;
    edAngle.Text := FormatFloat('0.0', 0);
    rbExpand.Checked := gRotateExpand;
    rbCrop.Checked := not gRotateExpand;
  finally
    FUpdating := False;
  end;
end;

procedure TStraightenDlg.FormDestroy(Sender: TObject);
begin
  FreeAndNil(FSrcGP);
  FSourcePreview.Free;
end;

// podglad ze zdjecia, dluzszy bok 400 px (jak inne okna)
procedure TStraightenDlg.InitPreview;
var
  SrcW, SrcH, PW, PH: Integer;
  Scale: Double;
begin
  SrcW := StraightenSourceBmp.Width;
  SrcH := StraightenSourceBmp.Height;
  Scale := Min(1.0, Min(400.0 / SrcW, 400.0 / SrcH));
  PW := Max(1, Round(SrcW * Scale));
  PH := Max(1, Round(SrcH * Scale));
  FSourcePreview := TBitmap.Create;
  FSourcePreview.PixelFormat := pf24bit;
  FSourcePreview.SetSize(PW, PH);
  SetStretchBltMode(FSourcePreview.Canvas.Handle, HALFTONE);
  SetBrushOrgEx(FSourcePreview.Canvas.Handle, 0, 0, nil);
  FSourcePreview.Canvas.StretchDraw(Rect(0, 0, PW, PH), StraightenSourceBmp);
  FSrcGP := TGPBitmap.Create(FSourcePreview.Handle, FSourcePreview.Palette);
end;

function TStraightenDlg.Angle: Double;
begin
  Result := tbAngle.Position / 10;
end;

// kat zawiniety do -180..180
procedure TStraightenDlg.SetAngle(Value: Double);
begin
  while Value > 180 do Value := Value - 360;
  while Value < -180 do Value := Value + 360;
  tbAngle.Position := Round(Value * 10);
end;

procedure TStraightenDlg.tbAngleChange(Sender: TObject);
begin
  if not FUpdating then
  begin
    FUpdating := True;
    try
      edAngle.Text := FormatFloat('0.0', Angle);
    finally
      FUpdating := False;
    end;
  end;
  pboxPreview.Invalidate;
end;

// wpisany kat: przecinek albo kropka, znak stopnia dozwolony; poza zakresem
// albo niepelna liczba (np. sam minus) - suwak bez zmian
procedure TStraightenDlg.edAngleChange(Sender: TObject);
var
  S: string;
  V: Double;
begin
  if FUpdating then Exit;
  S := Trim(StringReplace(edAngle.Text, '°', '', [rfReplaceAll]));
  S := StringReplace(S, ',', '.', [rfReplaceAll]);
  if not TryStrToFloat(S, V, TFormatSettings.Invariant) then Exit;
  if (V < -180) or (V > 180) then Exit;
  FUpdating := True;
  try
    tbAngle.Position := Round(V * 10);
  finally
    FUpdating := False;
  end;
  pboxPreview.Invalidate;
end;

procedure TStraightenDlg.rbCornersClick(Sender: TObject);
begin
  pboxPreview.Invalidate;
end;

procedure TStraightenDlg.pboxPreviewMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if Button <> mbLeft then Exit;
  FDragging := True;
  FDragA := Point(X, Y);
  FDragB := FDragA;
  pboxPreview.Invalidate;
end;

procedure TStraightenDlg.pboxPreviewMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
begin
  if not FDragging then Exit;
  FDragB := Point(X, Y);
  pboxPreview.Invalidate;
end;

// Linia na podgladzie (juz obroconym): kat poprawki, ktory ja wyprostuje -
// do poziomu, a gdy blizej jej do pionu, do pionu. Poprawka dochodzi do
// biezacego kata, bo podglad pokazuje obraz po obrocie.
procedure TStraightenDlg.pboxPreviewMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  Dx, Dy: Integer;
  A, Corr: Double;
begin
  if not FDragging then Exit;
  FDragging := False;
  Dx := FDragB.X - FDragA.X;
  Dy := FDragB.Y - FDragA.Y;
  if Hypot(Dx, Dy) >= 10 then
  begin
    A := RadToDeg(ArcTan2(Dy, Dx));     // os Y w dol: dodatni = w prawo w dol
    if A > 90 then A := A - 180
    else if A <= -90 then A := A + 180;
    if Abs(A) <= 45 then
      Corr := -A
    else if A > 0 then
      Corr := 90 - A
    else
      Corr := -90 - A;
    SetAngle(Angle + Corr);
  end;
  pboxPreview.Invalidate;
end;

procedure TStraightenDlg.pboxPreviewPaint(Sender: TObject);
var
  Buf: TBitmap;
  G: TGPGraphics;
  M: TGPMatrix;
  Attr: TGPImageAttributes;
  Pen: TGPPen;
  Br: TGPSolidBrush;
  BW, BH, PW, PH, OW, OH, CX, CY, I, J, Cell: Integer;
  Crop: TRect;
  Sc, Dx, Dy, DW, DH, L, T: Single;
  Expand: Boolean;
begin
  BW := pboxPreview.Width;
  BH := pboxPreview.Height;
  if (BW <= 0) or (BH <= 0) then Exit;
  Buf := TBitmap.Create;
  try
    Buf.PixelFormat := pf24bit;
    Buf.SetSize(BW, BH);
    // tlo jak okno na biezacym motywie (samo Color daje jasny szary)
    Buf.Canvas.Brush.Color := ThemeFace;
    Buf.Canvas.FillRect(Rect(0, 0, BW, BH));
    if FSrcGP <> nil then
    begin
      PW := FSourcePreview.Width;
      PH := FSourcePreview.Height;
      Expand := rbExpand.Checked;
      RotateGeometry(PW, PH, Angle, Expand, OW, OH, Crop);
      Sc := Min(BW / Crop.Width, BH / Crop.Height);
      DW := Crop.Width * Sc;
      DH := Crop.Height * Sc;
      L := (BW - DW) / 2;
      T := (BH - DH) / 2;
      // przezroczyste rogi jak w programie: szachownica pod obrazem
      if Expand then
      begin
        Cell := Max(4, CtrlGap * 2);
        for J := 0 to Ceil(DH / Cell) do
          for I := 0 to Ceil(DW / Cell) do
          begin
            if Odd(I + J) then Buf.Canvas.Brush.Color := $00C0C0C0
            else Buf.Canvas.Brush.Color := clWhite;
            CX := Round(L) + I * Cell;
            CY := Round(T) + J * Cell;
            Buf.Canvas.FillRect(Rect(CX, CY,
              Min(CX + Cell, Round(L + DW)), Min(CY + Cell, Round(T + DH))));
          end;
      end;
      // srodek przyciecia wzgledem srodka obroconego obrazu
      Dx := (Crop.Left + Crop.Width / 2) - OW / 2;
      Dy := (Crop.Top + Crop.Height / 2) - OH / 2;
      G := TGPGraphics.Create(Buf.Canvas.Handle);
      try
        G.SetInterpolationMode(InterpolationModeHighQualityBilinear);
        G.SetPixelOffsetMode(PixelOffsetModeHalf);
        G.SetSmoothingMode(SmoothingModeAntiAlias);
        G.SetClip(MakeRect(L, T, DW, DH));
        M := TGPMatrix.Create;
        try
          M.Translate(BW / 2 - Dx * Sc, BH / 2 - Dy * Sc);
          M.Scale(Sc, Sc);
          M.Rotate(Angle);
          M.Translate(-PW / 2, -PH / 2);
          G.SetTransform(M);
        finally
          M.Free;
        end;
        Attr := nil;
        if not Expand then
        begin
          Attr := TGPImageAttributes.Create;
          Attr.SetWrapMode(WrapModeTileFlipXY);
        end;
        try
          G.DrawImage(FSrcGP, MakeRect(0.0, 0.0, PW, PH), 0, 0, PW, PH, UnitPixel, Attr);
        finally
          Attr.Free;
        end;
        G.ResetTransform;
        G.ResetClip;
        // linia prostowania: czarna pod biala, widoczna na kazdym tle
        if FDragging then
        begin
          Pen := TGPPen.Create(MakeColor(255, 0, 0, 0), 3);
          try
            G.DrawLine(Pen, FDragA.X, FDragA.Y, FDragB.X, FDragB.Y);
          finally
            Pen.Free;
          end;
          Pen := TGPPen.Create(MakeColor(255, 255, 255, 255), 1);
          try
            G.DrawLine(Pen, FDragA.X, FDragA.Y, FDragB.X, FDragB.Y);
          finally
            Pen.Free;
          end;
          Br := TGPSolidBrush.Create(MakeColor(255, 255, 255, 255));
          try
            G.FillEllipse(Br, FDragA.X - 3, FDragA.Y - 3, 6, 6);
          finally
            Br.Free;
          end;
        end;
      finally
        G.Free;
      end;
    end;
    pboxPreview.Canvas.Draw(0, 0, Buf);
  finally
    Buf.Free;
  end;
end;

// Uklad zwarty: kontrolki z lewej, podglad z prawej z podpowiedzia pod nim
// (wzorzec TGradFilterDlg.RefitButtons); odstepy z czcionki, okno z tresci.
procedure TStraightenDlg.RefitButtons;
var
  M, Y, ColW, EdW, TH, X: Integer;

  function RadioWidth(R: TRadioButton): Integer;
  begin
    Result := Canvas.TextWidth(R.Caption) + GetSystemMetrics(SM_CXMENUCHECK) + CtrlGap * 3;
  end;

begin
  inherited;
  if pboxPreview = nil then Exit;
  M := CtrlGap * 3;
  Canvas.Font.Assign(Font);
  TH := Canvas.TextHeight('Wg');
  lblAngle.Caption := T('Angle') + LabelColon;

  ColW := SliderColumnW(Self);
  ColW := Max(ColW, RadioWidth(rbCrop));
  ColW := Max(ColW, RadioWidth(rbExpand));
  EdW := Canvas.TextWidth('-180,0') + CtrlGap * 4;

  Y := M;
  lblAngle.Left := M;
  lblAngle.Top := Y;
  Y := StackBelow(lblAngle, CtrlGap);
  tbAngle.SetBounds(M, Y, ColW - EdW - CtrlGap * 2, TH + CtrlGap * 2);
  edAngle.Width := EdW;
  edAngle.Left := M + ColW - EdW;
  edAngle.Top := tbAngle.Top + (tbAngle.Height - edAngle.Height) div 2;
  Y := StackBelow(tbAngle, SectionGap);

  rbCrop.SetBounds(M, Y, RadioWidth(rbCrop), TH + CtrlGap);
  Y := StackBelow(rbCrop, RowGap);
  rbExpand.SetBounds(M, Y, RadioWidth(rbExpand), TH + CtrlGap);
  Y := StackBelow(rbExpand, SectionGap);

  // prawa kolumna: podglad, pod nim podpowiedz wysrodkowana wzgledem podgladu
  X := M + ColW + M * 4;
  pboxPreview.Left := X;
  pboxPreview.Top := M;
  lblHint.WordWrap := False;
  lblHint.Left := X + Max(0, (pboxPreview.Width - lblHint.Width) div 2);
  lblHint.Top := StackBelow(pboxPreview, CtrlGap * 2);

  btnOK.Top := Max(Y, StackBelow(lblHint, SectionGap));
  btnCancel.Top := btnOK.Top;
  btnOK.Left := M;
  btnCancel.Left := btnOK.Left + btnOK.Width + CtrlGap * 2;
  FitToContent(SectionGap, M);
  AlignButtonsRight([btnOK, btnCancel], M);
end;

end.
