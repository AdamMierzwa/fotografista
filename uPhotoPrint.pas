unit uPhotoPrint;

// Odbitka (2026-12-25): zdjecie na dawnym papierze fotograficznym - format,
// papier gladki albo z wytloczona faktura, brzeg prosty albo zabkowany.
// Wymiary sa fizyczne: format w milimetrach daje liczbe pikseli na milimetr,
// a zabki i faktura maja stala wielkosc na papierze, nie na zdjeciu.
// Ostrza gilotyn odtworzone z brzegow prawdziwych odbitek (skany 600 dpi,
// tools/tmp/zabki): male formaty ciela gilotyna z powtarzalnym wzorem,
// pocztowkowy dluzsza, z plytszymi zabkami. Gilotyna nie miala ogranicznika:
// kazdy bok zaczyna sie w innym miejscu ostrza, a lamowka wychodzi nierowna
// i lekko krzywa (rozrzut zmierzony na 96 bokach, zabki/lamowka.py).
// Zdjecie nie jest skalowane, tylko kadrowane do proporcji formatu.
// Modul nie zna okien.

interface

uses
  System.SysUtils, System.Classes, System.Math, Vcl.Graphics;

const
  cPrintSizeCount = 3;

type
  TPrintBgr = packed record
    B, G, R: Byte;
  end;
  PPrintRow = ^TPrintRow;
  TPrintRow = array[0..MaxInt div 3 - 1] of TPrintBgr;
  PPrintBytes = ^TPrintBytes;
  TPrintBytes = array[0..MaxInt - 1] of Byte;

  TPhotoPrintParams = record
    Size: Integer;        // 0 = 4,5 x 6, 1 = 6 x 9, 2 = 9 x 14 cm
    Paper: Integer;       // 0 = gladki polmatowy, 1 = twardy z faktura
    Edge: Integer;        // 0 = prosty, 1 = zabkowany
    Cut: Integer;         // numer ciecia: inne miejsca ostrza
  end;

  TPhotoPrint = class
  private
    FTop, FBottom, FLeft, FRight: TArray<Single>; // brzeg papieru, 4 na piksel
    FShade, FGlint: TArray<Single>;               // faktura: jedna komorka
    FColTex: TArray<Integer>;
    FRough: TArray<Single>;                       // chropowatosc ciecia
    FSoftX: TArray<Single>;                       // miekki brzeg zdjecia
    FToneB, FToneG, FToneR: TArray<Integer>;      // poziom -> poziom na papierze
    FShadeAmt, FGlintAmt: TArray<Single>;
    FSeed: Int64;
    // boki: 0 gora, 1 prawy, 2 dol, 3 lewy
    FLen: TArray<Double>;           // dlugosc boku w mm
    FStart: TArray<Double>;         // poczatek kartki na ostrzu w mm
    FShift: TArray<Double>;         // o ile mm szersza lamowka w polowie boku
    FSlant: TArray<Double>;         // krzywo: zmiana szerokosci na calym boku
    FPad: TArray<Integer>;          // piksele od brzegu wyniku do rownego boku
    FBand: TArray<Integer>;         // pas, w ktorym moze lezec brzeg
    function NextRandom(ALimit: Double): Double;
    function BladeAt(ASize: Integer; AMm: Double): Double;
    procedure PlanCuts(const AParams: TPhotoPrintParams; AMmW, AMmH: Double;
      ASeed: Integer);
    procedure BuildEdge(var AEdge: TArray<Single>; ASide, ACount, AOrigin: Integer;
      const AParams: TPhotoPrintParams);
    procedure SmoothTile(var ATile: TArray<Single>; AWidth, AHeight: Integer);
    procedure BuildTexture;
    procedure BuildRough;
    function RoughAt(ASide: Integer; AMm: Double): Double;
    function SoftEdge(APos, AStart, ACount: Integer): Double;
    procedure BuildTones;
    function EdgeCover(const AEdge: TArray<Single>; AAlong: Integer;
      AAcross: Double): Double;
    function EdgeDepth(const AEdge: TArray<Single>; AAlong: Integer;
      AAcross: Double): Double;
  public
    Ppm: Double;                    // pikseli na milimetr papieru
    FullW, FullH: Integer;          // caly wynik
    PicX, PicY, PicW, PicH: Integer; // zdjecie na papierze
    CropX, CropY: Integer;          // poczatek kadru w zrodle
    // APpm = 0: zdjecie w pelnym rozmiarze; inaczej podglad w tej skali
    procedure Layout(ASrcW, ASrcH: Integer; const AParams: TPhotoPrintParams;
      APpm: Double; ASeed: Integer);
    // Src 24 bity, od piksela (CropX, CropY); wynik moze byc sama czescia
    // papieru od lewego gornego rogu. Mask 8 bitow albo nil.
    procedure Render(Src, Dst, Mask: TBitmap; const AParams: TPhotoPrintParams);
  end;

  // gdzie zdjecie trafilo na papier - do masek w edytorze
  TPhotoPrintPlace = record
    FullW, FullH, PicX, PicY, PicW, PicH, CropX, CropY: Integer;
    Dpi: Integer;
  end;

// Ziarno ciecia: numer ciecia i tresc zdjecia, zeby seria zdjec z jednego
// makra nie miala jednakowych brzegow, a to samo zdjecie zawsze to samo.
function PhotoPrintSeed(Bmp: TBitmap; ACut: Integer): Integer;
// Miejsca wymazane (Alpha 8 albo 24 bity) staja sie bialym papierem.
procedure FlattenOnPaper(Bmp, Alpha: TBitmap);
// Mask = przezroczystosc poza zabkami (8 bitow, oddawana na wlasnosc),
// nil przy brzegu prostym.
procedure DoPhotoPrint(Bitmap, Alpha: TBitmap; const AParams: TPhotoPrintParams;
  out Mask: TBitmap; out Place: TPhotoPrintPlace);

implementation

const
  cTexW = 96;                 // komorka faktury w probkach
  cTexH = 166;
  cTexCell = 0.35;            // szerokosc komorki w mm (pomiar ze skanu)
  cEdgeMax = 0.46;            // najdalszy zabek od sredniego brzegu w mm
  cShiftMax = 1.0;            // nierowna lamowka w mm
  cSlantMax = 1.5;            // krzywe ciecie w mm na dlugosci boku
  cKeepMm = 0.40;             // tyle lamowki zostaje zawsze przy zdjeciu
  cRimMm = 0.20;              // cien na grubosci papieru
  cRoughMm = 0.05;            // wlokna papieru na linii ciecia, najwiecej
  cRoughStep = 0.07;          // co tyle mm nowa wartosc
  cSoftMm = 0.20;             // miekkie przejscie zdjecia w lamowke
  cBlade1Mm = 57.291;
  cBlade2Step = 0.2;

  // wysokosc ostrza w setnych milimetra; pierwsze powtarza sie co cBlade1Mm
  cBlade1: array[0..286] of SmallInt = (
    11, 6, 0, -6, -12, -16, -17, -14, -9, -2, 8, 19, 24, 28, 33, 37, 39, 40,
    41, 40, 35, 30, 23, 15, 7, -1, -8, -14, -18, -13, -4, 7, 15, 21, 22, 22,
    21, 18, 12, 5, -4, -12, -17, -21, -26, -26, -30, -33, -35, -37, -40, -41,
    -43, -43, -44, -44, -41, -37, -35, -31, -25, -21, -16, -9, -3, 3, 9, 16,
    21, 25, 28, 28, 26, 22, 14, 5, -4, -12, -18, -20, -18, -11, -4, 0, 4, 8,
    12, 17, 23, 28, 30, 32, 33, 34, 35, 37, 38, 38, 38, 36, 34, 30, 27, 23,
    19, 13, 8, 3, -2, -7, -11, -15, -16, -17, -19, -21, -18, -10, 2, 13, 23,
    28, 29, 25, 18, 10, 2, -5, -5, -1, 6, 12, 15, 17, 17, 14, 9, 1, -6, -11,
    -18, -25, -30, -34, -37, -40, -42, -43, -43, -42, -42, -41, -39, -37, -34,
    -31, -28, -23, -19, -15, -10, -4, 2, 7, 12, 16, 19, 20, 19, 17, 14, 10, 4,
    -2, -10, -16, -20, -20, -14, -5, 5, 15, 23, 29, 31, 28, 21, 12, 4, -2, -3,
    -2, 4, 12, 18, 21, 19, 13, 4, -6, -16, -24, -27, -25, -19, -11, -5, 1, 7,
    13, 19, 24, 27, 28, 28, 29, 30, 31, 31, 30, 28, 26, 23, 19, 14, 7, 0, -7,
    -15, -24, -30, -33, -36, -33, -26, -15, -1, 9, 14, 16, 15, 9, 0, -10, -17,
    -18, -13, -5, 4, 11, 17, 21, 23, 23, 22, 17, 14, 10, 5, -2, -8, -14, -19,
    -22, -24, -25, -25, -26, -26, -27, -27, -27, -26, -24, -20, -16, -14, -12,
    -11, -8, -5, 0, 3, 6, 7, 7, 6);
  cBlade2: array[0..1026] of SmallInt = (
    -6, 1, 9, 14, 13, 11, 7, 2, -3, -8, -12, -15, -15, -10, -5, -3, 3, 13, 13,
    15, 18, 19, 18, 16, 12, 6, -2, -7, -10, -11, -13, -12, -10, -6, 0, 6, 11,
    16, 16, 13, 5, -4, -11, -17, -20, -21, -19, -16, -9, -2, 2, 7, 10, 10, 6,
    -4, -12, -15, -13, -10, -7, -3, 1, 3, 4, 5, 7, 9, 10, 9, 8, 7, 6, 3, 1,
    -3, -7, -12, -14, -14, -11, -5, 4, 10, 12, 11, 2, -9, -14, -13, -10, -4,
    5, 10, 11, 8, 0, -8, -13, -13, -11, -7, -2, 2, 5, 9, 14, 18, 21, 23, 24,
    24, 24, 24, 24, 24, 24, 22, 21, 18, 15, 11, 7, 1, -4, -10, -16, -22, -27,
    -30, -31, -28, -21, -12, -3, 2, 5, 4, -2, -9, -16, -21, -21, -11, 1, 9,
    12, 15, 12, 2, -8, -15, -16, -15, -11, -6, -2, 2, 4, 7, 8, 9, 11, 12, 13,
    13, 13, 11, 8, 7, 5, 1, -5, -10, -14, -15, -12, -8, -2, 3, 7, 8, 4, -3,
    -9, -12, -13, -15, -15, -15, -15, -11, -6, -1, 5, 9, 13, 15, 17, 18, 18,
    17, 16, 13, 9, 5, -2, -8, -12, -15, -16, -13, -11, -7, -2, 3, 8, 13, 16,
    17, 17, 16, 14, 11, 8, 2, -4, -9, -12, -14, -14, -13, -11, -6, -2, 3, 7,
    12, 15, 17, 17, 16, 15, 13, 12, 8, 4, -2, -7, -13, -16, -18, -18, -16,
    -13, -7, 1, 9, 13, 14, 10, 1, -8, -15, -20, -22, -22, -20, -15, -10, -3,
    5, 11, 16, 19, 18, 13, 5, -3, -9, -12, -14, -15, -13, -10, -5, 2, 7, 11,
    14, 15, 11, 4, -3, -8, -7, -1, 8, 16, 24, 26, 26, 25, 22, 18, 14, 9, 4, 0,
    -4, -7, -10, -12, -15, -18, -19, -19, -19, -18, -17, -15, -12, -8, -3, 2,
    10, 17, 20, 19, 12, 2, -6, -9, -6, 0, 7, 16, 21, 21, 16, 10, 3, -3, -9,
    -14, -18, -20, -21, -22, -24, -25, -25, -22, -21, -18, -15, -12, -10, -7,
    -4, 1, 5, 10, 16, 22, 28, 32, 34, 31, 25, 16, 7, -1, -4, -2, 2, 7, 11, 11,
    8, 1, -6, -13, -15, -15, -13, -12, -9, -4, 1, 6, 8, 9, 9, 8, 5, 0, -6,
    -10, -13, -16, -16, -13, -10, -4, 2, 7, 10, 12, 11, 8, 3, -2, -7, -12,
    -16, -16, -15, -12, -7, -1, 3, 8, 10, 11, 9, 6, 3, -5, -12, -15, -21, -23,
    -24, -22, -14, -5, 5, 15, 21, 23, 23, 21, 16, 7, 0, -7, -16, -25, -29,
    -27, -23, -16, -11, -8, -3, 3, 7, 12, 17, 21, 24, 25, 28, 29, 29, 28, 27,
    25, 23, 19, 15, 11, 5, 0, -5, -11, -18, -25, -30, -34, -35, -34, -32, -29,
    -25, -18, -10, 1, 11, 17, 22, 20, 15, 9, 1, -7, -13, -15, -12, -6, 4, 14,
    22, 27, 30, 30, 27, 21, 14, 7, 1, -5, -10, -15, -20, -25, -29, -32, -34,
    -34, -33, -32, -30, -28, -25, -21, -17, -12, -6, 0, 6, 13, 19, 24, 27, 30,
    29, 25, 21, 15, 8, 0, -4, -3, 1, 6, 9, 13, 16, 18, 16, 12, 7, 0, -7, -13,
    -18, -22, -24, -22, -20, -16, -10, -4, 3, 9, 12, 13, 13, 8, 3, -1, -5, -9,
    -12, -14, -13, -11, -9, -6, -2, 2, 7, 12, 15, 17, 16, 13, 8, 3, 3, 7, 13,
    19, 23, 24, 20, 15, 9, 7, 8, 12, 12, 10, 6, -1, -9, -12, -11, -8, -2, 5,
    8, 7, 5, 0, -4, -7, -10, -12, -14, -15, -17, -17, -17, -16, -16, -17, -17,
    -16, -16, -17, -16, -13, -10, -6, -1, 4, 9, 13, 19, 22, 26, 26, 19, 7, -4,
    -13, -15, -11, -4, 5, 11, 15, 17, 13, 6, -3, -13, -18, -19, -19, -14, -6,
    1, 7, 12, 15, 14, 12, 8, 2, -5, -12, -18, -22, -22, -19, -12, -6, 1, 6,
    10, 11, 11, 9, 6, -1, -8, -14, -20, -23, -24, -19, -11, -2, 6, 11, 14, 16,
    17, 15, 11, 4, -3, -12, -20, -24, -26, -25, -19, -11, -1, 7, 14, 17, 19,
    19, 15, 10, 3, -4, -10, -15, -19, -21, -23, -22, -20, -15, -9, -4, 1, 7,
    12, 16, 20, 23, 25, 27, 28, 28, 28, 26, 24, 20, 17, 14, 11, 8, 4, 0, -4,
    -8, -13, -16, -19, -20, -19, -17, -15, -11, -6, 2, 11, 19, 22, 23, 19, 14,
    7, -4, -14, -16, -12, -5, 5, 16, 23, 27, 28, 26, 22, 17, 11, 4, -3, -10,
    -15, -20, -22, -24, -25, -27, -29, -29, -30, -29, -28, -26, -23, -18, -14,
    -10, -7, -1, 6, 11, 17, 23, 28, 30, 26, 19, 12, 5, -2, -7, -8, -4, 3, 11,
    22, 24, 26, 23, 16, 6, -3, -9, -13, -16, -17, -18, -17, -16, -12, -8, -2,
    5, 11, 15, 16, 12, 8, 2, -4, -9, -12, -15, -17, -17, -13, -9, -5, 1, 7,
    13, 18, 21, 22, 18, 9, 3, -2, 3, 14, 16, 22, 25, 21, 10, -1, -3, 5, 15,
    18, 13, 2, -10, -20, -25, -22, -13, -2, 7, 14, 17, 15, 8, 2, -6, -14, -19,
    -24, -27, -30, -31, -31, -31, -31, -31, -29, -27, -25, -21, -17, -14, -10,
    -6, 0, 6, 13, 22, 28, 34, 37, 32, 24, 14, -1, -14, -15, -8, 1, 9, 14, 14,
    11, 4, -6, -18, -29, -32, -28, -22, -14, -5, 3, 9, 14, 16, 16, 11, 4, -4,
    -12, -20, -27, -30, -28, -21, -11, -1, 10, 16, 20, 20, 17, 13, 6, -3, -14,
    -24, -31, -30, -22, -12, -2, 6, 14, 20, 22, 21, 19, 14, 8, -1, -10, -20,
    -26, -26, -24, -17, -9, 0, 8, 15, 21, 25, 25, 23, 18, 10, 0, -12, -22,
    -29, -33, -34, -32, -27, -21, -16, -10, -2, 4, 10, 16, 23, 28, 32, 34, 35,
    35, 34, 34, 32, 29, 26, 22, 17, 12, 6, -2, -9);

function PaperLong(ASize: Integer): Double;
begin
  case ASize of
    0: Result := 63.0;
    1: Result := 87.0;
  else
    Result := 138.0;
  end;
end;

function PaperShort(ASize: Integer): Double;
begin
  case ASize of
    0: Result := 43.0;
    1: Result := 58.0;
  else
    Result := 89.0;
  end;
end;

function PaperMargin(ASize: Integer): Double;
begin
  if ASize < 2 then
    Result := 2.2
  else
    Result := 3.0;
end;

procedure TPhotoPrint.Layout(ASrcW, ASrcH: Integer;
  const AParams: TPhotoPrintParams; APpm: Double; ASeed: Integer);
var
  MmW, MmH, PicMmW, PicMmH, Scale: Double;
  PaperW, PaperH: Integer;
begin
  if ASrcW >= ASrcH then
  begin
    MmW := PaperLong(AParams.Size);
    MmH := PaperShort(AParams.Size);
  end
  else
  begin
    MmW := PaperShort(AParams.Size);
    MmH := PaperLong(AParams.Size);
  end;
  PicMmW := MmW - 2.0 * PaperMargin(AParams.Size);
  PicMmH := MmH - 2.0 * PaperMargin(AParams.Size);
  Scale := Min(ASrcW / PicMmW, ASrcH / PicMmH);
  PicW := EnsureRange(Round(PicMmW * Scale), 1, ASrcW);
  PicH := EnsureRange(Round(PicMmH * Scale), 1, ASrcH);
  CropX := (ASrcW - PicW) div 2;
  CropY := (ASrcH - PicH) div 2;
  if APpm > 0.0 then
  begin
    Scale := APpm;
    PicW := Max(1, Round(PicMmW * Scale));
    PicH := Max(1, Round(PicMmH * Scale));
  end;
  Ppm := Scale;
  PaperW := Max(PicW, Round(MmW * Ppm));
  PaperH := Max(PicH, Round(MmH * Ppm));
  PlanCuts(AParams, MmW, MmH, ASeed);
  FullW := FPad[3] + PaperW + FPad[1];
  FullH := FPad[0] + PaperH + FPad[2];
  PicX := FPad[3] + (PaperW - PicW) div 2;
  PicY := FPad[0] + (PaperH - PicH) div 2;
end;

function TPhotoPrint.NextRandom(ALimit: Double): Double;
begin
  FSeed := (FSeed * 48271) mod 2147483647;
  Result := FSeed / 2147483647.0 * ALimit;
end;

// Cztery ciecia na oko. Zdjecie nie jest nadcinane: zawsze zostaje cKeepMm
// lamowki. Losowanie nie zalezy od skali, wiec podglad ma te same zabki.
procedure TPhotoPrint.PlanCuts(const AParams: TPhotoPrintParams;
  AMmW, AMmH: Double; ASeed: Integer);
var
  Side: Integer;
  Inside, Tilt: Double;
begin
  SetLength(FLen, 4);
  SetLength(FStart, 4);
  SetLength(FShift, 4);
  SetLength(FSlant, 4);
  SetLength(FPad, 4);
  SetLength(FBand, 4);
  FSeed := 1 + ASeed;
  for Side := 0 to 3 do
  begin
    if Side mod 2 = 0 then
      FLen[Side] := AMmW
    else
      FLen[Side] := AMmH;
    FStart[Side] := 0.0;
    FShift[Side] := 0.0;
    FSlant[Side] := 0.0;
    FPad[Side] := 0;
    FBand[Side] := Ceil(Max(1.0, cRimMm * Ppm)) + 1;
    if AParams.Edge <> 0 then
    begin
      if AParams.Size < 2 then
        FStart[Side] := NextRandom(cBlade1Mm)
      else
        FStart[Side] := 4.0 + NextRandom((Length(cBlade2) - 1) * cBlade2Step -
          FLen[Side] - 8.0);
      FSlant[Side] := NextRandom(cSlantMax) - NextRandom(cSlantMax);
      FShift[Side] := NextRandom(cShiftMax) - NextRandom(cShiftMax);
      Tilt := Abs(FSlant[Side]) * 0.5;
      Inside := PaperMargin(AParams.Size) - cEdgeMax - cKeepMm;
      FShift[Side] := Max(FShift[Side], Tilt - Inside);
      FPad[Side] := Ceil((FShift[Side] + Tilt + cEdgeMax) * Ppm) + 1;
      FBand[Side] := FBand[Side] +
        Ceil((2.0 * Tilt + 2.0 * cEdgeMax) * Ppm) + 2;
    end;
  end;
end;

// Wysokosc ostrza w mm w podanym miejscu ramienia.
function TPhotoPrint.BladeAt(ASize: Integer; AMm: Double): Double;
var
  Pos, Part: Double;
  I, N: Integer;
begin
  if ASize < 2 then
  begin
    N := Length(cBlade1);
    Pos := AMm / cBlade1Mm;
    Pos := (Pos - Floor(Pos)) * N;
    I := Min(Floor(Pos), N - 1);
    Part := Pos - I;
    Result := (cBlade1[I] * (1.0 - Part) + cBlade1[(I + 1) mod N] * Part) / 100.0;
  end
  else
  begin
    N := Length(cBlade2);
    Pos := EnsureRange(AMm / cBlade2Step, 0.0, N - 1.001);
    I := Floor(Pos);
    Part := Pos - I;
    Result := (cBlade2[I] * (1.0 - Part) + cBlade2[I + 1] * Part) / 100.0;
  end;
end;

// Wlokna papieru: przewaznie prawie nic, czasem wyrazniejsze wyrwanie. Liczone
// w mm, wiec podglad i wynik maja te same miejsca.
procedure TPhotoPrint.BuildRough;
var
  I: Integer;
  Next: Int64;
  V: Double;
begin
  SetLength(FRough, 4096);
  Next := 7717;
  for I := 0 to 4095 do
  begin
    Next := (Next * 48271) mod 2147483647;
    V := Next / 2147483647.0 * 2.0 - 1.0;
    FRough[I] := V * V * V * cRoughMm;
  end;
end;

function TPhotoPrint.RoughAt(ASide: Integer; AMm: Double): Double;
var
  Pos, Part: Double;
  I: Integer;
begin
  Pos := AMm / cRoughStep / 4096.0 + ASide * 0.27;
  Pos := (Pos - Floor(Pos)) * 4096.0;
  I := Floor(Pos);
  Part := Pos - I;
  Result := FRough[I mod 4096] * (1.0 - Part) + FRough[(I + 1) mod 4096] * Part;
end;

// 1 = zdjecie, 0 = lamowka; przejscie jak spod maskownicy powiekszalnika
function TPhotoPrint.SoftEdge(APos, AStart, ACount: Integer): Double;
var
  D: Double;
begin
  D := Min(APos + 0.5 - AStart, AStart + ACount - APos - 0.5);
  Result := EnsureRange(D / Max(1.0, cSoftMm * Ppm) + 0.5, 0.0, 1.0);
  Result := Result * Result * (3.0 - 2.0 * Result);
end;

// Jedno ciecie: brzeg papieru liczony od krawedzi wyniku w glab. Kartka jest
// obracana, wiec dolny i lewy bok biegna wzdluz ostrza w przeciwna strone.
// AOrigin = piksel, od ktorego zaczyna sie bok.
procedure TPhotoPrint.BuildEdge(var AEdge: TArray<Single>;
  ASide, ACount, AOrigin: Integer; const AParams: TPhotoPrintParams);
var
  I: Integer;
  Mm, Wide: Double;
begin
  SetLength(AEdge, ACount * 4);
  for I := 0 to ACount * 4 - 1 do
  begin
    if AParams.Edge = 0 then
      AEdge[I] := 0.0
    else
    begin
      Mm := ((I + 0.5) / 4.0 - AOrigin) / Ppm;
      if ASide >= 2 then
        Mm := FLen[ASide] - Mm;
      Wide := FShift[ASide] + FSlant[ASide] *
        EnsureRange(Mm / FLen[ASide] - 0.5, -0.5, 0.5);
      AEdge[I] := FPad[ASide] - (Wide + EnsureRange(
        BladeAt(AParams.Size, FStart[ASide] + Mm) +
        RoughAt(ASide, FStart[ASide] + Mm), -cEdgeMax, cEdgeMax)) * Ppm;
    end;
  end;
end;

// Srednia z pola jednego piksela obrazu, z zawinieciem: przy malej liczbie
// pikseli na milimetr faktura lagodnie znika zamiast tworzyc more.
procedure TPhotoPrint.SmoothTile(var ATile: TArray<Single>;
  AWidth, AHeight: Integer);
var
  X, Y, K: Integer;
  Sum: Double;
  Pass: TArray<Single>;
begin
  SetLength(Pass, cTexW * cTexH);
  for Y := 0 to cTexH - 1 do
    for X := 0 to cTexW - 1 do
    begin
      Sum := 0.0;
      for K := 0 to AWidth - 1 do
        Sum := Sum + ATile[Y * cTexW + (X + K) mod cTexW];
      Pass[Y * cTexW + X] := Sum / AWidth;
    end;
  for Y := 0 to cTexH - 1 do
    for X := 0 to cTexW - 1 do
    begin
      Sum := 0.0;
      for K := 0 to AHeight - 1 do
        Sum := Sum + Pass[((Y + K) mod cTexH) * cTexW + X];
      ATile[Y * cTexW + X] := Sum / AHeight;
    end;
end;

// Plaster miodu: dwa rzedy komorek przesuniete o pol. Rowki ciemne z jednej
// strony (swiatlo z gory), na wypuklosci maly odblask.
procedure TPhotoPrint.BuildTexture;
var
  X, Y: Integer;
  High2, PX, PY, X1, Y1, X2, Y2, Rim, Groove: Double;
begin
  SetLength(FShade, cTexW * cTexH);
  SetLength(FGlint, cTexW * cTexH);
  High2 := Sqrt(3.0);           // wysokosc pola; szerokosc = 1
  for Y := 0 to cTexH - 1 do
    for X := 0 to cTexW - 1 do
    begin
      PX := (X + 0.5) / cTexW;
      PY := (Y + 0.5) / cTexH * High2;
      X1 := PX - 0.5;
      Y1 := PY - High2 * 0.5;
      X2 := PX;
      if X2 > 0.5 then X2 := X2 - 1.0;
      Y2 := PY;
      if Y2 > High2 * 0.5 then Y2 := Y2 - High2;
      if X2 * X2 + Y2 * Y2 < X1 * X1 + Y1 * Y1 then
      begin
        X1 := X2;
        Y1 := Y2;
      end;
      Rim := 2.0 * Max(Abs(X1), Abs(X1) * 0.5 + Abs(Y1) * High2 * 0.5);
      Groove := EnsureRange((Rim - 0.70) / 0.30, 0.0, 1.0);
      FShade[Y * cTexW + X] := Groove * EnsureRange(0.40 + 2.0 * Y1, 0.0, 1.0);
      FGlint[Y * cTexW + X] :=
        Exp(-(Sqr(X1 / 0.19) + Sqr((Y1 + 0.33) / 0.13)));
    end;
  X := EnsureRange(Round(cTexW / (cTexCell * Ppm)), 1, cTexW);
  Y := EnsureRange(Round(cTexW / (cTexCell * Ppm)), 1, cTexH);
  SmoothTile(FShade, X, Y);
  SmoothTile(FGlint, X, Y);
end;

// Biel zdjecia to biel papieru, a czern polmatowej odbitki nie jest zupelnie
// czarna. Odcienie szarosci i barwy poza tym bez zmian.
procedure TPhotoPrint.BuildTones;
var
  I: Integer;
  V: Double;
begin
  SetLength(FToneB, 256);
  SetLength(FToneG, 256);
  SetLength(FToneR, 256);
  SetLength(FShadeAmt, 256);
  SetLength(FGlintAmt, 256);
  for I := 0 to 255 do
  begin
    V := I / 255.0;
    FToneB[I] := Round(17.0 + V * 211.0);
    FToneG[I] := Round(18.0 + V * 220.0);
    FToneR[I] := Round(19.0 + V * 223.0);
    FShadeAmt[I] := 14.0 + 44.0 * V;
    FGlintAmt[I] := 6.0 + 80.0 * Power(1.0 - V, 1.2);
  end;
end;

// Jaka czesc piksela lezy za brzegiem (1 = caly na papierze).
function TPhotoPrint.EdgeCover(const AEdge: TArray<Single>; AAlong: Integer;
  AAcross: Double): Double;
var
  K: Integer;
begin
  Result := 0.0;
  for K := 0 to 3 do
    Result := Result + EnsureRange(AAcross + 1.0 - AEdge[AAlong * 4 + K], 0.0, 1.0);
  Result := Result * 0.25;
end;

function TPhotoPrint.EdgeDepth(const AEdge: TArray<Single>; AAlong: Integer;
  AAcross: Double): Double;
begin
  Result := AAcross + 0.5 - AEdge[AAlong * 4 + 2];
end;

procedure TPhotoPrint.Render(Src, Dst, Mask: TBitmap;
  const AParams: TPhotoPrintParams);
var
  X, Y, SX, SY, TexRow, VB, VG, VR, FromRight, FromBottom: Integer;
  S, D: PPrintRow;
  M: PPrintBytes;
  Cover, Depth, Mm, Add, Rim, Soft, SoftY: Double;
begin
  BuildRough;
  BuildEdge(FTop, 0, FullW, FPad[3], AParams);
  BuildEdge(FRight, 1, FullH, FPad[0], AParams);
  BuildEdge(FBottom, 2, FullW, FPad[3], AParams);
  BuildEdge(FLeft, 3, FullH, FPad[0], AParams);
  BuildTones;
  if AParams.Paper <> 0 then
    BuildTexture;
  SetLength(FColTex, Dst.Width);
  SetLength(FSoftX, Dst.Width);
  for X := 0 to Dst.Width - 1 do
  begin
    Mm := X / Ppm / cTexCell;
    FColTex[X] := Min(Floor((Mm - Floor(Mm)) * cTexW), cTexW - 1);
    FSoftX[X] := SoftEdge(X, PicX, PicW);
  end;
  Rim := Max(1.0, cRimMm * Ppm);

  for Y := 0 to Dst.Height - 1 do
  begin
    D := Dst.ScanLine[Y];
    if Mask <> nil then
      M := Mask.ScanLine[Y]
    else
      M := nil;
    SoftY := SoftEdge(Y, PicY, PicH);
    SY := EnsureRange(Y - PicY + CropY, 0, Src.Height - 1);
    S := Src.ScanLine[SY];
    Mm := Y / Ppm / (cTexCell * Sqrt(3.0));
    TexRow := Min(Floor((Mm - Floor(Mm)) * cTexH), cTexH - 1) * cTexW;
    FromBottom := FullH - 1 - Y;
    for X := 0 to Dst.Width - 1 do
    begin
      Soft := SoftY * FSoftX[X];
      if Soft > 0.0 then
      begin
        SX := EnsureRange(X - PicX + CropX, 0, Src.Width - 1);
        VB := S[SX].B;
        VG := S[SX].G;
        VR := S[SX].R;
        if Soft < 1.0 then
        begin
          VB := Round(255.0 - (255 - VB) * Soft);
          VG := Round(255.0 - (255 - VG) * Soft);
          VR := Round(255.0 - (255 - VR) * Soft);
        end;
      end
      else
      begin
        VB := 255;
        VG := 255;
        VR := 255;
      end;
      Add := 0.0;
      if AParams.Paper <> 0 then
        Add := FGlint[TexRow + FColTex[X]] * FGlintAmt[VG] -
          FShade[TexRow + FColTex[X]] * FShadeAmt[VG];
      VB := FToneB[VB];
      VG := FToneG[VG];
      VR := FToneR[VR];

      FromRight := FullW - 1 - X;
      Cover := 1.0;
      if (X < FBand[3]) or (Y < FBand[0]) or (FromRight < FBand[1]) or
        (FromBottom < FBand[2]) then
      begin
        Depth := Rim;
        if Y < FBand[0] then
        begin
          Cover := Cover * EdgeCover(FTop, X, Y);
          Depth := Min(Depth, EdgeDepth(FTop, X, Y));
        end;
        if FromBottom < FBand[2] then
        begin
          Cover := Cover * EdgeCover(FBottom, X, FromBottom);
          Depth := Min(Depth, EdgeDepth(FBottom, X, FromBottom));
        end;
        if X < FBand[3] then
        begin
          Cover := Cover * EdgeCover(FLeft, Y, X);
          Depth := Min(Depth, EdgeDepth(FLeft, Y, X));
        end;
        if FromRight < FBand[1] then
        begin
          Cover := Cover * EdgeCover(FRight, Y, FromRight);
          Depth := Min(Depth, EdgeDepth(FRight, Y, FromRight));
        end;
        Add := Add - 34.0 * (1.0 - EnsureRange(Depth / Rim, 0.0, 1.0));
      end;
      D[X].B := EnsureRange(Round(VB + Add), 0, 255);
      D[X].G := EnsureRange(Round(VG + Add), 0, 255);
      D[X].R := EnsureRange(Round(VR + Add), 0, 255);
      if Mask <> nil then
        M[X] := EnsureRange(Round(Cover * 255.0), 0, 255);
    end;
  end;
end;

function PhotoPrintSeed(Bmp: TBitmap; ACut: Integer): Integer;
var
  I, J: Integer;
  Sum: Int64;
  S: PPrintRow;
begin
  Sum := 17;
  for J := 0 to 15 do
  begin
    S := Bmp.ScanLine[(J * 2 + 1) * Bmp.Height div 32];
    for I := 0 to 15 do
      Sum := (Sum * 31 + S[(I * 2 + 1) * Bmp.Width div 32].G) mod 1000003;
  end;
  Sum := (Sum * 7919 + Int64(ACut) * 104729) mod 2147483000;
  Result := Integer(Sum);
end;

procedure FlattenOnPaper(Bmp, Alpha: TBitmap);
var
  X, Y, A, Step: Integer;
  D: PPrintRow;
  S: PPrintBytes;
begin
  if (Alpha = nil) or (Alpha.Width <> Bmp.Width) or
    (Alpha.Height <> Bmp.Height) then Exit;
  if Alpha.PixelFormat = pf8bit then
    Step := 1
  else if Alpha.PixelFormat = pf24bit then
    Step := 3
  else
    Exit;
  for Y := 0 to Bmp.Height - 1 do
  begin
    D := Bmp.ScanLine[Y];
    S := Alpha.ScanLine[Y];
    for X := 0 to Bmp.Width - 1 do
    begin
      A := S[X * Step];
      if A < 255 then
      begin
        D[X].B := (D[X].B * A + 255 * (255 - A) + 127) div 255;
        D[X].G := (D[X].G * A + 255 * (255 - A) + 127) div 255;
        D[X].R := (D[X].R * A + 255 * (255 - A) + 127) div 255;
      end;
    end;
  end;
end;

procedure DoPhotoPrint(Bitmap, Alpha: TBitmap; const AParams: TPhotoPrintParams;
  out Mask: TBitmap; out Place: TPhotoPrintPlace);
var
  Print: TPhotoPrint;
  Dst: TBitmap;
begin
  Mask := nil;
  Place := Default(TPhotoPrintPlace);
  if (Bitmap = nil) or (Bitmap.Width = 0) or (Bitmap.Height = 0) then Exit;
  if Bitmap.PixelFormat <> pf24bit then
    Bitmap.PixelFormat := pf24bit;
  Dst := nil;
  Print := TPhotoPrint.Create;
  try
    try
      // przed ziarnem ciecia: okno liczy je z tak samo wybielonego zdjecia
      FlattenOnPaper(Bitmap, Alpha);
      Print.Layout(Bitmap.Width, Bitmap.Height, AParams, 0,
        PhotoPrintSeed(Bitmap, AParams.Cut));
      Dst := TBitmap.Create;
      Dst.PixelFormat := pf24bit;
      Dst.SetSize(Print.FullW, Print.FullH);
      if AParams.Edge <> 0 then
      begin
        Mask := TBitmap.Create;
        Mask.PixelFormat := pf8bit;
        Mask.SetSize(Print.FullW, Print.FullH);
      end;
      Print.Render(Bitmap, Dst, Mask, AParams);
    except
      FreeAndNil(Mask);
      raise;
    end;
    Place.FullW := Print.FullW;
    Place.FullH := Print.FullH;
    Place.PicX := Print.PicX;
    Place.PicY := Print.PicY;
    Place.PicW := Print.PicW;
    Place.PicH := Print.PicH;
    Place.CropX := Print.CropX;
    Place.CropY := Print.CropY;
    Place.Dpi := Max(1, Round(Print.Ppm * 25.4));
    Bitmap.Assign(Dst);
  finally
    Dst.Free;
    Print.Free;
  end;
end;

end.
