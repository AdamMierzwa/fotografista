unit frmPerspectiveDlg;

interface

uses
  Winapi.Windows,
  System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Vcl.StdCtrls, Vcl.ExtCtrls, uTitleBar, uTransform;

type
  TPerspectiveDlg = class(TFotoForm)
    pboxSrc: TPaintBox;
    pboxDst: TPaintBox;
    lblHint: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure pboxSrcPaint(Sender: TObject);
    procedure pboxDstPaint(Sender: TObject);
    procedure pboxSrcMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure pboxSrcMouseMove(Sender: TObject; Shift: TShiftState;
      X, Y: Integer);
    procedure pboxSrcMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
  private
    FPreviewBmp: TBitmap;
    FWarpedBmp: TBitmap;
    FImgW: Integer;
    FImgH: Integer;
    FScale: Double;
    FQuad: TQuad;
    FDragIdx: Integer;
    FHoverIdx: Integer;
    FDpiScale: Double;
    FPad: Integer;
    function PreviewQuad: TQuad;
    function HitTest(X, Y: Integer): Integer;
    procedure LayoutDialog;
    procedure UpdateWarp;
    procedure DrawHandle(ACanvas: TCanvas; X, Y: Integer; Highlight: Boolean);
  end;

var
  PerspectiveSourceBmp: TBitmap = nil;
  // rogi startowe z zaznaczenia-czworokata (krawedzie pikseli, w obrazie);
  // False = uchwyty w rogach obrazu
  PerspectiveHasStartQuad: Boolean = False;
  PerspectiveStartQuad: TQuad;

function ShowPerspectiveDlg(out Quad: TQuad): Boolean;

implementation

{$R *.dfm}

const
  cPreviewMax = 340;
  cHandleSize = 11;   // rozmiar uchwytu w px @96 DPI (skalowany)
  cHitRadius  = 16;   // promien chwytania w px @96 DPI (skalowany)

function ShowPerspectiveDlg(out Quad: TQuad): Boolean;
var
  Dlg: TPerspectiveDlg;
begin
  Result := False;
  if PerspectiveSourceBmp = nil then Exit;
  Dlg := TPerspectiveDlg.Create(Application);
  try
    Result := Dlg.ShowModal = mrOk;
    if Result then Quad := Dlg.FQuad;
  finally
    Dlg.Free;
  end;
end;

procedure TPerspectiveDlg.FormCreate(Sender: TObject);
begin
  FDragIdx := -1;
  FHoverIdx := -1;
  FDpiScale := Screen.PixelsPerInch / 96;
  if FDpiScale <= 0 then FDpiScale := 1;
  if (PerspectiveSourceBmp = nil) or (PerspectiveSourceBmp.Width = 0) then Exit;

  FImgW := PerspectiveSourceBmp.Width;
  FImgH := PerspectiveSourceBmp.Height;

  FQuad[0] := TPointF.Create(0, 0);
  FQuad[1] := TPointF.Create(FImgW, 0);
  FQuad[2] := TPointF.Create(FImgW, FImgH);
  FQuad[3] := TPointF.Create(0, FImgH);
  if PerspectiveHasStartQuad then
    FQuad := PerspectiveStartQuad;

  LayoutDialog;
  UpdateWarp;
end;

procedure TPerspectiveDlg.FormDestroy(Sender: TObject);
begin
  FPreviewBmp.Free;
  FWarpedBmp.Free;
end;

procedure TPerspectiveDlg.LayoutDialog;
var
  PW, PH, Margin: Integer;
begin
  Margin := CtrlGap * 3;

  if FImgW >= FImgH then
  begin
    PW := cPreviewMax;
    PH := Max(1, Round(FImgH / FImgW * cPreviewMax));
  end
  else
  begin
    PH := cPreviewMax;
    PW := Max(1, Round(FImgW / FImgH * cPreviewMax));
  end;
  // od dluzszego boku: przy pasku 1 x 5000 PW obciete do 1 px dawaloby skale 1
  FScale := cPreviewMax / Max(FImgW, FImgH);

  FPad := (Round((cHandleSize + 2) * FDpiScale) div 2) + 1;
  if FPad < 2 then FPad := 2;

  FPreviewBmp := TBitmap.Create;
  FPreviewBmp.PixelFormat := pf24bit;
  FPreviewBmp.SetSize(PW, PH);
  SetStretchBltMode(FPreviewBmp.Canvas.Handle, HALFTONE);
  FPreviewBmp.Canvas.StretchDraw(Rect(0, 0, PW, PH), PerspectiveSourceBmp);

  pboxSrc.SetBounds(Margin, Margin, PW + 2 * FPad, PH + 2 * FPad);
  pboxDst.SetBounds(Margin + FPad + PW + CtrlGap * 4, Margin + FPad, PW, PH);

  lblHint.Left := Margin;
  lblHint.Width := PW * 2 + FPad + CtrlGap * 4;
  lblHint.Top := Margin + PH + 2 * FPad + RowGap;
  lblHint.Height := Canvas.TextHeight('Wg') * 2 + 2;

  ButtonsToLeft([btnOK, btnCancel], CtrlGap * 3);
  FitToContent(CtrlGap * 3, CtrlGap * 3);
  btnOK.Top := lblHint.Top + lblHint.Height + CtrlGap * 3;
  btnCancel.Top := btnOK.Top;
  AlignButtonsRight([btnOK, btnCancel], CtrlGap * 3);
  FitHeight(CtrlGap * 3);
end;

function TPerspectiveDlg.PreviewQuad: TQuad;
var
  I: Integer;
begin
  for I := 0 to 3 do
  begin
    Result[I].X := FQuad[I].X * FScale;
    Result[I].Y := FQuad[I].Y * FScale;
  end;
end;

procedure TPerspectiveDlg.UpdateWarp;
var
  PQ: TQuad;
  OW, OH: Integer;
  NewBmp: TBitmap;
begin
  if (FPreviewBmp = nil) or (FPreviewBmp.Width = 0) then Exit;

  btnOK.Enabled := QuadIsConvex(FQuad);
  if not btnOK.Enabled then
  begin
    pboxDst.Invalidate;
    Exit;
  end;

  PQ := PreviewQuad;
  PerspectiveOutputSize(PQ, OW, OH);
  if (OW < 1) or (OH < 1) then Exit;

  NewBmp := PerspectiveWarp(FPreviewBmp, PQ, OW, OH);
  if NewBmp <> nil then
  begin
    FWarpedBmp.Free;
    FWarpedBmp := NewBmp;
  end;
  pboxDst.Invalidate;
end;

function TPerspectiveDlg.HitTest(X, Y: Integer): Integer;
var
  I, PX, PY, R, D, Best: Integer;
begin
  Result := -1;
  R := Round(cHitRadius * FDpiScale);
  Best := Sqr(R);
  for I := 0 to 3 do
  begin
    PX := FPad + Round(FQuad[I].X * FScale);
    PY := FPad + Round(FQuad[I].Y * FScale);
    D := Sqr(X - PX) + Sqr(Y - PY);
    if D <= Best then
    begin
      Best := D;
      Result := I;
    end;
  end;
end;

procedure TPerspectiveDlg.DrawHandle(ACanvas: TCanvas; X, Y: Integer;
  Highlight: Boolean);
var
  HS, HH: Integer;
begin
  if Highlight then HS := Round((cHandleSize + 2) * FDpiScale)
  else HS := Round(cHandleSize * FDpiScale);
  if HS < 3 then HS := 3;
  HH := HS div 2;
  ACanvas.Brush.Color := clWhite;
  ACanvas.FillRect(Rect(X - HH - 1, Y - HH - 1, X + HH + 2, Y + HH + 2));
  ACanvas.Brush.Color := clRed;
  ACanvas.FillRect(Rect(X - HH, Y - HH, X + HH + 1, Y + HH + 1));
end;

// Oba podglady rysowane najpierw do bitmapy w pamieci, potem jednym Draw na
// ekran: bez tego przy przeciaganiu naroznika na ekranie bylo widac szare tlo
// z FillRect przed obrazem (migotanie; samo csOpaque nie wystarczylo).
procedure TPerspectiveDlg.pboxSrcPaint(Sender: TObject);
var
  I, J: Integer;
  PX, PY: array[0..3] of Integer;
  Buf: TBitmap;
begin
  Buf := TBitmap.Create;
  try
  Buf.PixelFormat := pf24bit;
  Buf.SetSize(Max(1, pboxSrc.ClientWidth), Max(1, pboxSrc.ClientHeight));
  with Buf.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxSrc.ClientRect);
    if FPreviewBmp <> nil then
      Draw(FPad, FPad, FPreviewBmp);

    for I := 0 to 3 do
    begin
      PX[I] := FPad + Round(FQuad[I].X * FScale);
      PY[I] := FPad + Round(FQuad[I].Y * FScale);
      if FQuad[I].X <= 0 then Dec(PX[I]);
      if FQuad[I].Y <= 0 then Dec(PY[I]);
    end;

    Pen.Color := clBlack;
    Pen.Width := 3;
    for I := 0 to 3 do
    begin
      J := (I + 1) mod 4;
      MoveTo(PX[I], PY[I]);
      LineTo(PX[J], PY[J]);
    end;

    Pen.Color := clWhite;
    Pen.Width := 1;
    for I := 0 to 3 do
    begin
      J := (I + 1) mod 4;
      MoveTo(PX[I], PY[I]);
      LineTo(PX[J], PY[J]);
    end;

    for I := 0 to 3 do
      DrawHandle(Buf.Canvas,
        FPad + Round(FQuad[I].X * FScale),
        FPad + Round(FQuad[I].Y * FScale),
        (I = FDragIdx) or ((FDragIdx < 0) and (I = FHoverIdx)));
  end;
  pboxSrc.Canvas.Draw(0, 0, Buf);
  finally
    Buf.Free;
  end;
end;

procedure TPerspectiveDlg.pboxDstPaint(Sender: TObject);
var
  Sc: Double;
  RW, RH, DX, DY: Integer;
  Buf: TBitmap;
begin
  Buf := TBitmap.Create;
  try
  Buf.PixelFormat := pf24bit;
  Buf.SetSize(Max(1, pboxDst.ClientWidth), Max(1, pboxDst.ClientHeight));
  with Buf.Canvas do
  begin
    Brush.Color := ThemeFace;
    FillRect(pboxDst.ClientRect);
    if (FWarpedBmp <> nil) and (FWarpedBmp.Width > 0) and
       (FWarpedBmp.Height > 0) then
    begin
      Sc := Min(pboxDst.ClientWidth / FWarpedBmp.Width,
                pboxDst.ClientHeight / FWarpedBmp.Height);
      RW := Max(1, Round(FWarpedBmp.Width * Sc));
      RH := Max(1, Round(FWarpedBmp.Height * Sc));
      DX := (pboxDst.ClientWidth - RW) div 2;
      DY := (pboxDst.ClientHeight - RH) div 2;

      SetStretchBltMode(Buf.Canvas.Handle, HALFTONE);
      SetBrushOrgEx(Buf.Canvas.Handle, 0, 0, nil);
      StretchDraw(Rect(DX, DY, DX + RW, DY + RH), FWarpedBmp);
    end;
  end;
  pboxDst.Canvas.Draw(0, 0, Buf);
  finally
    Buf.Free;
  end;
end;

procedure TPerspectiveDlg.pboxSrcMouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if Button <> mbLeft then Exit;
  FDragIdx := HitTest(X, Y);
  if FDragIdx >= 0 then
  begin
    FHoverIdx := FDragIdx;
    pboxSrc.Cursor := crSizeAll;
  end;
  pboxSrc.Invalidate;
end;

procedure TPerspectiveDlg.pboxSrcMouseMove(Sender: TObject;
  Shift: TShiftState; X, Y: Integer);
var
  IX, IY: Double;
  NewHover: Integer;
begin
  if not (ssLeft in Shift) then
  begin
    FDragIdx := -1;
    NewHover := HitTest(X, Y);
    if NewHover <> FHoverIdx then
    begin
      FHoverIdx := NewHover;
      pboxSrc.Invalidate;
    end;
    if FHoverIdx >= 0 then pboxSrc.Cursor := crSizeAll
    else pboxSrc.Cursor := crDefault;
    Exit;
  end;
  if FDragIdx < 0 then Exit;

  IX := (X - FPad) / FScale;
  IY := (Y - FPad) / FScale;
  if IX < 0 then IX := 0 else if IX > FImgW then IX := FImgW;
  if IY < 0 then IY := 0 else if IY > FImgH then IY := FImgH;

  FQuad[FDragIdx] := TPointF.Create(IX, IY);
  pboxSrc.Cursor := crSizeAll;
  UpdateWarp;
  pboxSrc.Invalidate;
end;

procedure TPerspectiveDlg.pboxSrcMouseUp(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  FDragIdx := -1;
  FHoverIdx := HitTest(X, Y);
  if FHoverIdx >= 0 then pboxSrc.Cursor := crSizeAll
  else pboxSrc.Cursor := crDefault;
  pboxSrc.Invalidate;
end;

end.
