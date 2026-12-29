unit uEffectScale;

// Skala efektu wzgledem calego zdjecia (2026-11-24, efekty na wycinku zaznaczenia).
// Gdy okno efektu dostaje wycinek, fMain.RunOnSelectionCrop ustawia
// gEffectRefScale = szerokosc zdjecia / szerokosc wycinka na czas okna, a efekty
// z promieniem liczonym z szerokosci (ScaledRadius) mnoza przez nia - kreska,
// promien i komorka sa wtedy takie jak na calym zdjeciu. Poza tym zawsze 1
// (cale zdjecie, makra).

interface

uses
  // Windows przed Graphics: TBitmap = Vcl.Graphics.TBitmap
  Winapi.Windows, System.SysUtils, Vcl.Graphics;

var
  gEffectRefScale: Double = 1.0;   // szerokosc zdjecia / szerokosc wycinka
  gEffectRefScaleY: Double = 1.0;  // wysokosc zdjecia / wysokosc wycinka
  // prostokat zaznaczenia w obrazie efektu, ulamki szerokosci/wysokosci (0..1);
  // efekty zalezne od polozenia (Bokeh, Makieta) licza z niego srodek i pas.
  // Domyslnie caly obraz; ustawia RunOnSelectionCrop(AtSelection) przy marginesie.
  gEffectGeomL: Double = 0.0;
  gEffectGeomT: Double = 0.0;
  gEffectGeomR: Double = 1.0;
  gEffectGeomB: Double = 1.0;
  // maska wycinka zaznaczenia (krycie efektu: 255 = efekt, 0 = oryginal - poza
  // ksztaltem albo chronione, posrednie = wtapianie krawedzi), gEffectSelW x gEffectSelH = wymiary wycinka; pusta = brak
  gEffectSelMask: TArray<Byte>;
  gEffectSelW: Integer = 0;
  gEffectSelH: Integer = 0;
  // samo zaznaczenie bez ochrony (te same wymiary), tylko przy
  // RunOnSelectionCrop(FreeOutside): efekt sam pyta, co lezy w zaznaczeniu,
  // a jego wynik wychodzi poza nie (Filtr gwiazdkowy); pusta = brak
  gEffectSrcMask: TArray<Byte>;
  // rog wycinka w calym zdjeciu jako ulamek wymiarow wycinka (X0 / szer. wycinka);
  // 0 = obraz od rogu zdjecia (cale zdjecie, makra). Siatki rastrow i kafelkow
  // licza sie od rogu zdjecia - wynik w zaznaczeniu jak na calym zdjeciu.
  gEffectOrgFX: Double = 0.0;
  gEffectOrgFY: Double = 0.0;

// mnoznik dla wielkosci liczonych z Sqrt(W * H) - powierzchni obrazu
function EffectAreaScale: Double;
// krotszy bok calego zdjecia odpowiadajacy obrazowi W x H (wycinek, podglad)
function EffectMinSide(W, H: Integer): Double;
// Podglad jak w Photoshopie: poza zaznaczeniem oryginal. Work = caly wycinek w
// skali podgladu; Orig = ten sam obraz bez efektu (ten sam rozmiar albo wycinek
// w innej skali - probkowanie). Bez maski nic nie robi. Mozna wolac przy kazdym
// malowaniu: Work juz zmieszany zostaje bez zmian (inaczej wtapiana krawedz
// znikalaby z kazdym odmalowaniem).
procedure EffectMaskPreview(Work, Orig: TBitmap);
// Fragment 1:1 (podglad 100%): piksel (X, Y) Work = piksel (X0 + X, Y0 + Y)
// wycinka Src.
procedure EffectMaskZoom(Work, Src: TBitmap; X0, Y0: Integer);
// Zapomina zmieszane podglady (koniec okna efektu).
procedure EffectMaskReset;
// Mieszanie piksela 24-bit: Dst = Dst * Alpha + Src * (255 - Alpha).
procedure BlendPixel(Dst, Src: PByte; Alpha: Byte);
// Rog wycinka w pikselach obrazu W x H (wycinek albo jego podglad).
function EffectOrgX(W: Integer): Integer;
function EffectOrgY(H: Integer): Integer;
// Przesuniecie siatki o okresie PeriodX x PeriodY: PX/PY = ile kolumn/wierszy
// dolozyc z lewej/z gory, zeby siatka obrazu zaczynala sie od rogu zdjecia.
function EffectGridPad(W, H, PeriodX, PeriodY: Integer; out PX, PY: Integer): Boolean;
// Nowa bitmapa: Src przesuniety o (PX, PY), pasy z lewej i z gory z krawedzi.
function EffectPadBitmap(Src: TBitmap; PX, PY: Integer): TBitmap;
// Proc na bitmapie poszerzonej o EffectGridPad (siatka od rogu zdjecia), wynik
// wraca do Bitmap. W trakcie Proc rog = 0 (bitmapa juz wyrownana).
procedure EffectAlignedRun(Bitmap: TBitmap; PeriodX, PeriodY: Integer;
  const Proc: TProc<TBitmap>);

implementation

uses
  System.Math, System.Types;

type
  // wynik ostatniego mieszania: po nim widac, ze bitmapa jest juz zmieszana
  TMaskedCopy = record
    W, H, X0, Y0: Integer;
    Data: TBytes;
  end;

var
  gMaskedPreview, gMaskedZoom: TMaskedCopy;

procedure EffectMaskReset;
begin
  gMaskedPreview := Default(TMaskedCopy);
  gMaskedZoom := Default(TMaskedCopy);
end;

function AlreadyMasked(const C: TMaskedCopy; Work: TBitmap; X0, Y0: Integer): Boolean;
var
  Y, RowLen: Integer;
begin
  Result := False;
  if (Length(C.Data) = 0) or (C.W <> Work.Width) or (C.H <> Work.Height) or
     (C.X0 <> X0) or (C.Y0 <> Y0) then Exit;
  RowLen := C.W * 3;
  for Y := 0 to C.H - 1 do
    if not CompareMem(Work.ScanLine[Y], @C.Data[Y * RowLen], RowLen) then Exit;
  Result := True;
end;

procedure KeepMasked(var C: TMaskedCopy; Work: TBitmap; X0, Y0: Integer);
var
  Y, RowLen: Integer;
begin
  C.W := Work.Width;
  C.H := Work.Height;
  C.X0 := X0;
  C.Y0 := Y0;
  RowLen := C.W * 3;
  SetLength(C.Data, RowLen * C.H);
  for Y := 0 to C.H - 1 do
    Move(Work.ScanLine[Y]^, C.Data[Y * RowLen], RowLen);
end;

function EffectAreaScale: Double;
begin
  Result := Sqrt(gEffectRefScale * gEffectRefScaleY);
end;

function EffectMinSide(W, H: Integer): Double;
begin
  Result := Min(W * gEffectRefScale, H * gEffectRefScaleY);
end;

procedure BlendPixel(Dst, Src: PByte; Alpha: Byte);
var
  I: Integer;
begin
  if Alpha = 255 then Exit;
  for I := 0 to 2 do
    Dst[I] := (Dst[I] * Alpha + Src[I] * (255 - Alpha) + 127) div 255;
end;

procedure EffectMaskPreview(Work, Orig: TBitmap);
var
  X, Y, MX, MY, OX, OY: Integer;
  WP, OP: PByte;
  Same: Boolean;
begin
  if (Length(gEffectSelMask) = 0) or (Work = nil) or (Orig = nil) then Exit;
  if (Work.Width = 0) or (Work.Height = 0) or (Orig.Width = 0) or (Orig.Height = 0) then Exit;
  if Work.PixelFormat <> pf24bit then Work.PixelFormat := pf24bit;
  if Orig.PixelFormat <> pf24bit then Orig.PixelFormat := pf24bit;
  if AlreadyMasked(gMaskedPreview, Work, 0, 0) then Exit;
  Same := (Orig.Width = Work.Width) and (Orig.Height = Work.Height);
  for Y := 0 to Work.Height - 1 do
  begin
    MY := Min(gEffectSelH - 1, Trunc((Y + 0.5) * gEffectSelH / Work.Height));
    if Same then
      OY := Y
    else
      OY := Min(Orig.Height - 1, Trunc((Y + 0.5) * Orig.Height / Work.Height));
    WP := Work.ScanLine[Y];
    OP := Orig.ScanLine[OY];
    for X := 0 to Work.Width - 1 do
    begin
      MX := Min(gEffectSelW - 1, Trunc((X + 0.5) * gEffectSelW / Work.Width));
      if gEffectSelMask[MY * gEffectSelW + MX] < 255 then
      begin
        if Same then
          OX := X
        else
          OX := Min(Orig.Width - 1, Trunc((X + 0.5) * Orig.Width / Work.Width));
        BlendPixel(@WP[X * 3], @OP[OX * 3], gEffectSelMask[MY * gEffectSelW + MX]);
      end;
    end;
  end;
  KeepMasked(gMaskedPreview, Work, 0, 0);
end;

procedure EffectMaskZoom(Work, Src: TBitmap; X0, Y0: Integer);
var
  X, Y, SX, SY: Integer;
  WP, SP: PByte;
begin
  if (Length(gEffectSelMask) = 0) or (Work = nil) or (Src = nil) then Exit;
  if (Src.Width <> gEffectSelW) or (Src.Height <> gEffectSelH) or (Work.Width = 0) then Exit;
  if Work.PixelFormat <> pf24bit then Work.PixelFormat := pf24bit;
  if Src.PixelFormat <> pf24bit then Src.PixelFormat := pf24bit;
  if AlreadyMasked(gMaskedZoom, Work, X0, Y0) then Exit;
  for Y := 0 to Work.Height - 1 do
  begin
    SY := Y0 + Y;
    if (SY < 0) or (SY >= gEffectSelH) then Continue;
    WP := Work.ScanLine[Y];
    SP := Src.ScanLine[SY];
    for X := 0 to Work.Width - 1 do
    begin
      SX := X0 + X;
      if (SX < 0) or (SX >= gEffectSelW) then Continue;
      BlendPixel(@WP[X * 3], @SP[SX * 3], gEffectSelMask[SY * gEffectSelW + SX]);
    end;
  end;
  KeepMasked(gMaskedZoom, Work, X0, Y0);
end;

function EffectOrgX(W: Integer): Integer;
begin
  Result := Round(gEffectOrgFX * W);
end;

function EffectOrgY(H: Integer): Integer;
begin
  Result := Round(gEffectOrgFY * H);
end;

function EffectGridPad(W, H, PeriodX, PeriodY: Integer; out PX, PY: Integer): Boolean;
begin
  PX := 0;
  PY := 0;
  if PeriodX > 1 then PX := EffectOrgX(W) mod PeriodX;
  if PeriodY > 1 then PY := EffectOrgY(H) mod PeriodY;
  Result := (PX > 0) or (PY > 0);
end;

function EffectPadBitmap(Src: TBitmap; PX, PY: Integer): TBitmap;
var
  W, H: Integer;
begin
  W := Src.Width;
  H := Src.Height;
  Result := TBitmap.Create;
  Result.PixelFormat := pf24bit;
  Result.SetSize(W + PX, H + PY);
  Result.Canvas.Draw(PX, PY, Src);
  // pasy z krawedzi (lezy w marginesie wycinka - poza zaznaczeniem)
  if (PX > 0) and (H > 0) then
    StretchBlt(Result.Canvas.Handle, 0, PY, PX, H, Result.Canvas.Handle, PX, PY, 1, H, SRCCOPY);
  if (PY > 0) and (W > 0) then
    StretchBlt(Result.Canvas.Handle, 0, 0, W + PX, PY, Result.Canvas.Handle, 0, PY, W + PX, 1, SRCCOPY);
end;

procedure EffectAlignedRun(Bitmap: TBitmap; PeriodX, PeriodY: Integer;
  const Proc: TProc<TBitmap>);
var
  PX, PY: Integer;
  Tmp: TBitmap;
  SX, SY: Double;
begin
  if not EffectGridPad(Bitmap.Width, Bitmap.Height, PeriodX, PeriodY, PX, PY) then
  begin
    Proc(Bitmap);
    Exit;
  end;
  Tmp := EffectPadBitmap(Bitmap, PX, PY);
  try
    SX := gEffectOrgFX;
    SY := gEffectOrgFY;
    gEffectOrgFX := 0.0;
    gEffectOrgFY := 0.0;
    try
      Proc(Tmp);
    finally
      gEffectOrgFX := SX;
      gEffectOrgFY := SY;
    end;
    if Bitmap.PixelFormat <> pf24bit then Bitmap.PixelFormat := pf24bit;
    Bitmap.Canvas.CopyRect(Rect(0, 0, Bitmap.Width, Bitmap.Height), Tmp.Canvas,
      Rect(PX, PY, PX + Bitmap.Width, PY + Bitmap.Height));
  finally
    Tmp.Free;
  end;
end;

end.
