unit uDistortOld;

// Znieksztalcenia wedlug wzorow z wersji 1.3 i 1.4, gdy okna mialy listy wyboru
// zamiast suwakow. Tylko dla krokow makr zapisanych do 2026-10-31: stare makro
// ma dawac ten sam obraz co dawniej (AGENTS.md, zasady .fmacro). Okna programu
// uzywaja uDistort. Miejsca poza zdjeciem sa czarne, jak wtedy.

interface

uses
  Winapi.Windows, System.SysUtils, System.Math, Vcl.Graphics;

type
  TOldPolar = record
    Angle, Radius, Hole: Integer;   // stopnie, % przekatnej, % promienia
  end;

const
  // plus = poduszka, minus = beczka (skala suwaka Dystorsji)
  cOldBarrel: array[0..5] of Integer = (-25, -60, -100, 25, 60, 100);
  cOldArcAngle: array[0..5] of Integer = (45, 90, 180, 360, 90, 180);
  cOldArcTurn: array[0..5] of Integer = (0, 0, 0, 0, 45, 90);
  cOldSwirl: array[0..5] of Integer = (45, 90, 180, 270, 360, -180);
  cOldPolar: array[0..11] of TOldPolar = (
    (Angle: 360; Radius: 100; Hole: 0),    // pelne kolo
    (Angle: 180; Radius: 100; Hole: 0),
    (Angle: 90; Radius: 100; Hole: 0),
    (Angle: 360; Radius: 100; Hole: 50),   // pierscien
    (Angle: 360; Radius: 50; Hole: 0),
    (Angle: 360; Radius: 100; Hole: 0),
    (Angle: 360; Radius: 100; Hole: 80),   // tunel
    (Angle: 720; Radius: 100; Hole: 0),
    (Angle: 360; Radius: 60; Hole: 0),
    (Angle: 360; Radius: 100; Hole: 60),
    (Angle: 1080; Radius: 100; Hole: 0),
    (Angle: 30; Radius: 100; Hole: 0));

// Numer z listy, spoza niej jak dawniej: pierwsza Dystorsja, Luk i Wir 90 stopni.
function OldBarrelIndex(N: Integer): Integer;
function OldArcIndex(N: Integer): Integer;
function OldSwirlIndex(N: Integer): Integer;
// Biegunowa: sam numer 0..11. Nowy zapis ma zawsze 5 wartosci, a kat od 15.
function IsOldPolar(const Params: string; out Preset: Integer): Boolean;
// Fale wodne: gestosc w % (25..400), nowy zapis to liczba fal 3..60. Wartosci
// 25..60 sa niejednoznaczne i licza sie jako nowe.
function IsOldRipple(const Params: string): Boolean;

procedure ApplyOldBarrel(Bmp: Vcl.Graphics.TBitmap; Preset: Integer);
procedure ApplyOldArc(Bmp: Vcl.Graphics.TBitmap; Preset: Integer);
procedure ApplyOldSwirl(Bmp: Vcl.Graphics.TBitmap; Preset: Integer);
procedure ApplyOldPolar(Bmp: Vcl.Graphics.TBitmap; Preset: Integer);
procedure ApplyOldRipple(Bmp: Vcl.Graphics.TBitmap; Preset, StrengthPct, DensityPct: Integer);

implementation

type
  // miejsce na zrodlowym zdjeciu dla piksela wyniku
  TOldMap = reference to procedure(X, Y: Integer; out SrcX, SrcY: Double);

function OldBarrelIndex(N: Integer): Integer;
begin
  if (N >= Low(cOldBarrel)) and (N <= High(cOldBarrel)) then
    Result := N
  else
    Result := 0;
end;

function OldArcIndex(N: Integer): Integer;
begin
  if (N >= Low(cOldArcAngle)) and (N <= High(cOldArcAngle)) then
    Result := N
  else
    Result := 1;
end;

function OldSwirlIndex(N: Integer): Integer;
begin
  if (N >= Low(cOldSwirl)) and (N <= High(cOldSwirl)) then
    Result := N
  else
    Result := 1;
end;

function IsOldPolar(const Params: string; out Preset: Integer): Boolean;
begin
  Preset := StrToIntDef(Params, -1);
  Result := (Preset >= Low(cOldPolar)) and (Preset <= High(cOldPolar));
end;

function IsOldRipple(const Params: string): Boolean;
var
  P: TArray<string>;
begin
  P := Params.Split(['|']);
  Result := (Length(P) = 3) and (StrToIntDef(P[2], 0) > 60);
end;

procedure RemapOld(Bmp: Vcl.Graphics.TBitmap; const Map: TOldMap);
var
  W, H, X, Y, C, X0, Y0: Integer;
  SrcX, SrcY, Dx, Dy, Top, Bottom: Double;
  Tmp: Vcl.Graphics.TBitmap;
  SrcLines: TArray<PByte>;
  P0, P1, Dst: PByte;
begin
  W := Bmp.Width;
  H := Bmp.Height;
  Tmp := Vcl.Graphics.TBitmap.Create;
  try
    Tmp.PixelFormat := pf24bit;
    Tmp.SetSize(W, H);
    SetLength(SrcLines, H);
    for Y := 0 to H - 1 do
      SrcLines[Y] := Bmp.ScanLine[Y];
    for Y := 0 to H - 1 do
    begin
      Dst := Tmp.ScanLine[Y];
      for X := 0 to W - 1 do
      begin
        Map(X, Y, SrcX, SrcY);
        X0 := Floor(SrcX);
        Y0 := Floor(SrcY);
        if (X0 < 0) or (Y0 < 0) or (X0 + 1 >= W) or (Y0 + 1 >= H) then
        begin
          Dst[0] := 0;
          Dst[1] := 0;
          Dst[2] := 0;
        end
        else
        begin
          Dx := SrcX - X0;
          Dy := SrcY - Y0;
          P0 := SrcLines[Y0];
          Inc(P0, X0 * 3);
          P1 := SrcLines[Y0 + 1];
          Inc(P1, X0 * 3);
          for C := 0 to 2 do
          begin
            Top := P0[C] * (1 - Dx) + P0[C + 3] * Dx;
            Bottom := P1[C] * (1 - Dx) + P1[C + 3] * Dx;
            Dst[C] := Byte(EnsureRange(Round(Top * (1 - Dy) + Bottom * Dy), 0, 255));
          end;
        end;
        Inc(Dst, 3);
      end;
    end;
    Bmp.Assign(Tmp);
  finally
    Tmp.Free;
  end;
end;

procedure ApplyOldBarrel(Bmp: Vcl.Graphics.TBitmap; Preset: Integer);
var
  Cx, Cy, MaxR, A, B, D: Double;
begin
  if (Bmp.Width = 0) or (Bmp.Height = 0) then Exit;
  Bmp.PixelFormat := pf24bit;
  Cx := Bmp.Width / 2.0;
  Cy := Bmp.Height / 2.0;
  MaxR := Sqrt(Cx * Cx + Cy * Cy);
  D := cOldBarrel[OldBarrelIndex(Preset)] / 500.0;
  A := Min(D, 0.0);   // beczka: R^3
  B := Max(D, 0.0);   // poduszka: R^2
  D := 1.0 - D;
  RemapOld(Bmp,
    procedure(X, Y: Integer; out SrcX, SrcY: Double)
    var
      R, R2, Scale: Double;
    begin
      R2 := (Sqr(X - Cx) + Sqr(Y - Cy)) / (MaxR * MaxR);
      R := Sqrt(R2);
      Scale := A * R2 * R + B * R2 + D;
      SrcX := Cx + (X - Cx) / Scale;
      SrcY := Cy + (Y - Cy) / Scale;
    end);
end;

procedure ApplyOldArc(Bmp: Vcl.Graphics.TBitmap; Preset: Integer);
var
  Cx, Cy, R0, Turn: Double;
  H: Integer;
begin
  if (Bmp.Width = 0) or (Bmp.Height = 0) then Exit;
  Bmp.PixelFormat := pf24bit;
  Preset := OldArcIndex(Preset);
  H := Bmp.Height;
  R0 := Bmp.Width / (cOldArcAngle[Preset] * Pi / 180.0);
  Turn := cOldArcTurn[Preset] * Pi / 180.0;
  Cx := Bmp.Width / 2.0;
  Cy := H + R0;
  RemapOld(Bmp,
    procedure(X, Y: Integer; out SrcX, SrcY: Double)
    var
      Dx, Dy: Double;
    begin
      Dx := X - Cx;
      Dy := Cy - Y;
      SrcX := Cx + (ArcTan2(Dx, Dy) - Turn) * R0;
      SrcY := H - (Sqrt(Dx * Dx + Dy * Dy) - R0);
    end);
end;

procedure ApplyOldSwirl(Bmp: Vcl.Graphics.TBitmap; Preset: Integer);
var
  Cx, Cy, MaxR, Rad: Double;
begin
  if (Bmp.Width = 0) or (Bmp.Height = 0) then Exit;
  Bmp.PixelFormat := pf24bit;
  Cx := Bmp.Width / 2.0;
  Cy := Bmp.Height / 2.0;
  MaxR := Min(Cx, Cy);
  Rad := cOldSwirl[OldSwirlIndex(Preset)] * Pi / 180.0;
  RemapOld(Bmp,
    procedure(X, Y: Integer; out SrcX, SrcY: Double)
    var
      Dx, Dy, R, Theta: Double;
    begin
      Dx := X - Cx;
      Dy := Y - Cy;
      R := Sqrt(Dx * Dx + Dy * Dy);
      SrcX := X;
      SrcY := Y;
      if R < MaxR then
      begin
        Theta := ArcTan2(Dy, Dx) - Rad * Sqr(1.0 - R / MaxR);
        SrcX := Cx + R * Cos(Theta);
        SrcY := Cy + R * Sin(Theta);
      end;
    end);
end;

procedure ApplyOldPolar(Bmp: Vcl.Graphics.TBitmap; Preset: Integer);
var
  Cx, Cy, Rmax, Rmin, Angle: Double;
  W, H: Integer;
begin
  if (Bmp.Width = 0) or (Bmp.Height = 0) then Exit;
  if (Preset < Low(cOldPolar)) or (Preset > High(cOldPolar)) then Preset := 0;
  Bmp.PixelFormat := pf24bit;
  W := Bmp.Width;
  H := Bmp.Height;
  Cx := W / 2.0;
  Cy := H / 2.0;
  Rmax := Sqrt(Cx * Cx + Cy * Cy) * cOldPolar[Preset].Radius / 100.0;
  Rmin := Rmax * cOldPolar[Preset].Hole / 100.0;
  Angle := cOldPolar[Preset].Angle;
  RemapOld(Bmp,
    procedure(X, Y: Integer; out SrcX, SrcY: Double)
    var
      Dx, Dy: Double;
    begin
      Dx := X - Cx;
      Dy := Y - Cy;
      SrcX := (ArcTan2(Dy, Dx) * 180.0 / Pi + Angle / 2.0) / Angle * (W - 1);
      SrcY := (Sqrt(Dx * Dx + Dy * Dy) - Rmin) / (Rmax - Rmin) * (H - 1);
    end);
end;

// Fala gasnie szybko od zrodla. Pozycje listy: delikatne, srednie, mocne,
// koncentryczne, z naroznika, geste.
procedure ApplyOldRipple(Bmp: Vcl.Graphics.TBitmap; Preset, StrengthPct, DensityPct: Integer);
const
  cWaves: array[0..5] of Double = (6.0, 10.0, 15.0, 20.0, 10.0, 30.0);
  cAmp: array[0..5] of Double = (120.0, 100.0, 80.0, 60.0, 100.0, 300.0);
var
  Base, Cx, Cy, Wavelength, Peak, Decay: Double;
begin
  if (Bmp.Width = 0) or (Bmp.Height = 0) or (DensityPct <= 0) then Exit;
  if (Preset < 0) or (Preset > High(cWaves)) then Preset := 1;
  Bmp.PixelFormat := pf24bit;
  Base := Max(Bmp.Width, Bmp.Height);
  if Preset = 4 then
  begin
    Cx := Bmp.Width * 0.1;
    Cy := Bmp.Height * 0.1;
  end
  else
  begin
    Cx := Bmp.Width * 0.5;
    Cy := Bmp.Height * 0.5;
  end;
  Wavelength := Base / cWaves[Preset] / (DensityPct / 100.0);
  Peak := 3.0 * Base / cAmp[Preset] * (StrengthPct / 100.0);
  Decay := Wavelength * 1.5;
  RemapOld(Bmp,
    procedure(X, Y: Integer; out SrcX, SrcY: Double)
    var
      Dx, Dy, R, K: Double;
    begin
      Dx := X - Cx;
      Dy := Y - Cy;
      R := Sqrt(Dx * Dx + Dy * Dy);
      SrcX := X;
      SrcY := Y;
      if R > 0.0001 then
      begin
        K := (R + Peak * Exp(-R / Decay) * Sin(2.0 * Pi * R / Wavelength)) / R;
        SrcX := Cx + Dx * K;
        SrcY := Cy + Dy * K;
      end;
    end);
end;

end.
