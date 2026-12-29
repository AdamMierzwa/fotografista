unit uPixelEngine;

interface

uses
  System.Math;

const
  // Domyślny kąt rastra: 45°.
  // Dlaczego 45°: standard techniki druku. Siatka kropki skręcona o 45° nie
  // koreluje z osiowymi strukturami zdjęć (szczebelki, żaluzje, horyzont,
  // rzędy pikseli przy 100% zoomu). UWAGA: NIE usuwa aliasingu drobnego,
  // gęstego detalu o wysokim kontraście przy agresywnym Cell/T — to inherentna
  // cecha rastra (intermodulacja kropki × detalu daje dodatkowy wzór), nie
  // błąd. 45° obniża widoczność zjawiska (testy: syf ~17.8% -> ~16.2%), nie
  // eliminuje go. Kąt 0.0 = stara geometria (X mod T, Y mod T) — służy do
  // testów porównawczych / regresji bit-po-bicie.
  cScreenAngleDefault = 45.0;

type
  // Pre-komputowany kafelek rastra radialnego. Wspólny dla Riso V1/V2,
  // ScreenPrint i TshirtRender; zastępuje 4 identyczne kopie budowania
  // tabeli Thresh[T*T] (mod -> analityczny obrót bez interpolacji).
  TScreenTile = record
    T: Double;       // okres rastra (w px); przy sicie w lpi bywa ulamkowy
    Center: Double;  // (T - 1) / 2  — środek kafelka
    Dmax2: Double;   // Sqr(Center) + Sqr(Center) — kwadrat promienia narożnego
    SinA: Double;    // pre-komputowane funkcje trygonometryczne kąta
    CosA: Double;
  end;

  // Kat sita, sito w lpi i kartka (2026-12-28): Sitodruk, Sitodruk wielobarwny
  // i Tworzenie nadruku. Lpi = 0: wielkosc kropki ze zdjecia, jak przed 2.1
  // (kartka bez znaczenia). Zapis w makrach: Angle10|Lpi|Paper.
  TScreenSetup = record
    Angle10: Integer;   // kat w dziesiatych stopnia
    Lpi: Integer;       // 0 = automatyczne
    Paper: Integer;     // 0 = A4, 1 = A3, 2 = A2
  end;

const
  cScreenSetupAuto: TScreenSetup = (Angle10: 450; Lpi: 0; Paper: 0);
  cScreenAngles: array[0..6] of Integer = (0, 150, 225, 300, 450, 600, 750);
  cScreenLpis: array[0..6] of Integer = (0, 15, 25, 35, 45, 55, 65);
  // krotszy i dluzszy bok kartki w mm
  cScreenPaperMm: array[0..2, 0..1] of Integer = ((210, 297), (297, 420), (420, 594));
  // ponizej tylu pikseli na oczko kropka nie ma ksztaltu (8 px z zaokragleniem)
  cScreenMinPeriod = 7.95;

// Buduje kafelek dla okresu T i kąta rastra w stopniach.
// AngleDeg = 0 -> u = X, v = Y, daje bit-po-bicie identyczne wyniki co stara
// dyskretna tabela Thresh[(Y mod T) * T + (X mod T)].
function InitScreenTile(T: Integer; AngleDeg: Double = cScreenAngleDefault): TScreenTile;

// Okres sita Setup.Lpi w pikselach obrazu W x H (wycinek zaznaczenia: z wymiarow
// calego zdjecia, uEffectScale). Zdjecie wpisane w cala kartke, pionowo albo
// poziomo jak zdjecie. Dziala tez na pomniejszonej kopii - okres maleje z nia.
function ScreenLpiPeriod(W, H: Integer; const Setup: TScreenSetup): Double;
// Najdrobniejsze sito z listy, na ktore zdjecie ma dosc pikseli; 0 = zadne.
function ScreenFinestLpi(W, H, Paper: Integer): Integer;
// Kafelek dla obrazu W x H: sito automatyczne = okres AutoT jak dotad.
function ScreenTileFor(W, H, AutoT: Integer; const Setup: TScreenSetup): TScreenTile;

// Próg pokrycia w pikselu (X, Y) obrazu (przy przesunięciu rastra Sx/Sy odjąć
// od X/Y PRZED wywołaniem). Wartość 0..1; piksel drukowany gdy pokrycie >= próg.
function ScreenThresh(const Tile: TScreenTile; X, Y: Integer): Double;

implementation

uses
  uEffectScale;

function InitScreenTile(T: Integer; AngleDeg: Double): TScreenTile;
begin
  Result.T := T;
  Result.Center := (T - 1) / 2.0;
  Result.Dmax2 := Sqr(Result.Center) + Sqr(Result.Center);
  Result.SinA := Sin(DegToRad(AngleDeg));
  Result.CosA := Cos(DegToRad(AngleDeg));
end;

function ScreenLpiPeriod(W, H: Integer; const Setup: TScreenSetup): Double;
var
  FW, FH, Dpi: Double;
  P: Integer;
begin
  if Setup.Lpi <= 0 then Exit(0);
  FW := W * gEffectRefScale;
  FH := H * gEffectRefScaleY;
  P := EnsureRange(Setup.Paper, 0, High(cScreenPaperMm));
  Dpi := Max(Max(FW, FH) * 25.4 / cScreenPaperMm[P, 1],
    Min(FW, FH) * 25.4 / cScreenPaperMm[P, 0]);
  Result := Dpi / Setup.Lpi;
end;

function ScreenFinestLpi(W, H, Paper: Integer): Integer;
var
  I: Integer;
  S: TScreenSetup;
begin
  Result := 0;
  S := cScreenSetupAuto;
  S.Paper := Paper;
  for I := 1 to High(cScreenLpis) do
  begin
    S.Lpi := cScreenLpis[I];
    if ScreenLpiPeriod(W, H, S) >= cScreenMinPeriod then
      Result := S.Lpi;
  end;
end;

function ScreenTileFor(W, H, AutoT: Integer; const Setup: TScreenSetup): TScreenTile;
begin
  Result := InitScreenTile(AutoT, Setup.Angle10 / 10);
  if Setup.Lpi <= 0 then Exit;
  Result.T := Max(2.0, ScreenLpiPeriod(W, H, Setup));
  // srodek i promien dokladne: pelne krycie = pelna plama farby
  Result.Center := Result.T / 2;
  Result.Dmax2 := Sqr(Result.Center) + Sqr(Result.Center);
end;

function ScreenThresh(const Tile: TScreenTile; X, Y: Integer): Double;
var
  U, V, Fu, Fv: Double;
begin
  // Obrót układu (X, Y) o kąt rastra: wiersze/kolumny kropki biegną wzdłuż osi
  // U (diagonala /) i V (diagonala \). Bez interpolacji — analityczny okres.
  U := Tile.CosA * X + Tile.SinA * Y;
  V := -Tile.SinA * X + Tile.CosA * Y;
  // Faza w kafelku: (U, V) modulo okres; Floor zamiast mod, bo V < 0 dla X > Y.
  // Dla 0°: Fu = X mod T, Fv = Y mod T (dokładne, integer w double).
  Fu := U - Tile.T * Floor(U / Tile.T);
  Fv := V - Tile.T * Floor(V / Tile.T);
  // Radialny gradient: mierzy odległość od środka kafelka, unormowaną do 0..1.
  Result := (Sqr(Fu - Tile.Center) + Sqr(Fv - Tile.Center)) / Tile.Dmax2;
end;

end.
