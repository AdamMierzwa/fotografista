unit uSelection;

interface

uses
  Winapi.Windows, System.Types, System.Math, System.Classes, System.SysUtils,
  Vcl.Graphics, Vcl.ExtCtrls, Vcl.Controls;

type
  PRGBTripleArray = ^TRGBTripleArray;
  TRGBTripleArray = array[0..MaxInt div SizeOf(TRGBTriple) - 1] of TRGBTriple;
  THitHandle = (
    hhNone,
    hhTL, hhTM, hhTR,
    hhML, hhMR,
    hhBL, hhBM, hhBR,
    hhMove
  );

  THitShape = (
    hsRect,
    hsEllipse,
    hsLasso,
    hsWand
  );

  // Tryb wyświetlania zaznaczenia: obrys (marching ants) albo podgląd jak
  // quick mask (wypełnienie kształtu). Tylko reprezentacja widoku - żadne
  // warstwy, maska danych pojawi się dopiero z narzędziami lasso/różdżka.
  TSelectionView = (
    svOutline,
    svMask
  );

  TSelection = class
  private
    FActive: Boolean;
    FShape: THitShape;
    FView: TSelectionView;
    FX1, FY1, FX2, FY2: Double;
    FDashOffset: Integer;
    FTimer: TTimer;
    FOnChanged: TNotifyEvent;
    FOnRepaintReq: TNotifyEvent;
    FRegion: TBitmap;              // hsLasso/hsWand: 1 B/px, <>0 = zaznaczone
    FRegionPts: TArray<TPoint>;    // bieżąca ścieżka lassa (koord. obrazu)
    FMoveActive: Boolean;          // trwa przesuwanie regionu (podgląd)
    FMoveDx, FMoveDy: Integer;     // bieżąca delta przesuwania (koord. obrazu)
    FMoveBaseX1, FMoveBaseY1, FMoveBaseX2, FMoveBaseY2: Double;
    FMoveImgW, FMoveImgH: Integer;
    FSeedX, FSeedY: Integer;       // punkt zalewania - do ponownego przeliczenia z tolerancji
    FFeather: Integer;             // wtapianie krawedzi w px, 0 = ostra; Clear nie zeruje
    // widok Maska: krycie w skali ekranu, przeliczane tylko po zmianie (klucz)
    FRegionVer: Integer;           // zmiana pikseli regionu
    // proporcje prostokata / elipsy: dluzszy : krotszy bok, 0 = dowolne,
    // -1 = jak zdjecie (razem z orientacja); Clear nie zeruje
    FAspect: Double;
    FTall: Boolean;                // uchwyt boczny: orientacja i srodek z chwili
    FCtrX, FCtrY: Double;          // chwycenia uchwytu
    // rozmiar sprzed przyciecia lista Proporcje (od niego liczy sie kazdy
    // wybor) i rozmiar po przycieciu; inny biezacy = zmienil go uzytkownik
    FBaseW, FBaseH: Double;
    FDoneW, FDoneH: Integer;
    FDoneL, FDoneT: Integer;
    FMidX, FMidY: Double;          // srodek bez zaokraglen - nie dryfuje
    FOverlay: TBitmap;
    FOverlayKey: string;
    // skalowanie regionu uchwytami: podglad zmienia tylko ramke FX1..FY2,
    // FRegion / FRegionPts przeliczane przy CommitRegionScale. FScaleS* =
    // krawedzie ramki wyjsciowej odpowiadajace FX1/FX2/FY1/FY2 (zaleza od
    // uchwytu, bo ResizeHandle przestawia kotwice).
    FScaleActive: Boolean;
    FScaleSX1, FScaleSX2, FScaleSY1, FScaleSY2: Double;
    FScaleHandle: THitHandle;
    procedure TimerTick(Sender: TObject);
    function ScaledRegionPts: TArray<TPoint>;
    function RegionAt(Px, Py: Double): Boolean;
    function AspectValue(ImgW, ImgH: Integer): Double;
    function HardMap(const R: TRect; ImgW, ImgH: Integer): TBytes;
    function ApplyMap(const Map: TBytes; const R: TRect; ImgW, ImgH: Integer): Boolean;
    procedure DrawMaskOverlay(Canvas: TCanvas; Zoom: Double;
      OffsetX, OffsetY, ImgW, ImgH: Integer);
    procedure DrawRegionOutline(Target: TBitmap; Zoom: Double; OffsetX, OffsetY: Integer);
    procedure ShiftRegion(Dx, Dy: Integer);
    function GetW: Double;
    function GetH: Double;
    function GetLeft: Double;
    function GetTop: Double;
    function GetRight: Double;
    function GetBottom: Double;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Clear;
    procedure SetRect(X1, Y1, X2, Y2: Double);
    // przed przeciaganiem uchwytu
    procedure NoteResizeStart;
    // po SetRect / ResizeHandle: ramka wg Aspect, w granicach obrazu
    procedure KeepAspect(Handle: THitHandle; ImgW, ImgH: Integer);
    // po zmianie Aspect (wybor z listy): ramka pozioma o tym samym polu i srodku
    // co zaznaczenie uzytkownika, przy "dowolne" przywrocone
    procedure ApplyAspect(ImgW, ImgH: Integer);
    function HitTest(Px, Py: Double; Zoom: Double): THitHandle;
    function CursorForHandle(Handle: THitHandle): TCursor;
    procedure ResizeHandle(Handle: THitHandle; Nx, Ny: Double; Shift: TShiftState);
    procedure SetSizeKeepTopLeft(W, H: Double; ImgW, ImgH: Integer);
    procedure SetSizeCentered(W, H: Double; ImgW, ImgH: Integer);
    function Contains(Px, Py: Double): Boolean;
    function ClampedRect(ImgW, ImgH: Integer): TRect;
    function IsValid: Boolean;
    procedure SetRegionFromPolygon(const Pts: array of TPoint; ImgW, ImgH: Integer);
    procedure ClearRegion;
    function HasRegion: Boolean;
    // przynaleznosc wiersza Y (kolumny X0..X1) do zaznaczenia: Dst[X - X0] = 1/0,
    // jak Contains(X + 0.5, Y + 0.5), ale wiersz regionu pobierany raz
    procedure RowMask(Y, X0, X1: Integer; Dst: PByte);
    procedure SetRegionFromSeed(Bitmap: TBitmap; X, Y, Tolerance: Integer);
    // region z maski 1 B/px (<> 0 = zaznaczone), np. z maski ochronnej
    procedure SetRegionFromMask(const Mask: TBitmap);
    // prostokat, na ktory dziala efekt: zaznaczenie poszerzone o Feather
    function EffectRect(ImgW, ImgH: Integer): TRect;
    // krycie 0..255 dla prostokata R (krawedzie wlacznie), wiersz po wierszu;
    // Feather = 0 daje tylko 0 i 255
    function AlphaMap(const R: TRect; ImgW, ImgH: Integer): TBytes;
    // False = nic by nie zostalo, zaznaczenie bez zmian
    function Invert(ImgW, ImgH: Integer): Boolean;
    // Delta > 0 powieksza, < 0 zmniejsza (o tyle pikseli, rogi zaokraglone);
    // krawedz obrazu nie zweza zaznaczenia
    function Grow(Delta, ImgW, ImgH: Integer): Boolean;
    function HasValidSeed: Boolean;
    procedure RecomputeFromSeed(Bitmap: TBitmap; Tolerance: Integer);
    procedure BeginRegionMove;
    procedure PreviewRegionMove(Dx, Dy: Integer);
    procedure CommitRegionMove;
    procedure CancelRegionMove;
    procedure BeginRegionScale(Handle: THitHandle);
    procedure PreviewRegionScale(Nx, Ny: Double);
    procedure CommitRegionScale;
    procedure CancelRegionScale;
    procedure Draw(Canvas: TCanvas; Zoom: Double; OffsetX, OffsetY: Integer;
      ShowHandles: Boolean; ImgW: Integer = 0; ImgH: Integer = 0;
      Target: TBitmap = nil);
    property Active: Boolean read FActive write FActive;
    property Shape: THitShape read FShape write FShape;
    property View: TSelectionView read FView write FView;
    property Feather: Integer read FFeather write FFeather;
    property Aspect: Double read FAspect write FAspect;
    property X1: Double read FX1;
    property Y1: Double read FY1;
    property X2: Double read FX2;
    property Y2: Double read FY2;
    property W: Double read GetW;
    property H: Double read GetH;
    property OnChanged: TNotifyEvent read FOnChanged write FOnChanged;
    property OnRepaintReq: TNotifyEvent read FOnRepaintReq write FOnRepaintReq;
  end;

function SelectionCrop(Bitmap: TBitmap; const Sel: TSelection): TBitmap;

var
  // Siatka kompozycyjna w ramce zaznaczenia (panel Zaznaczenie, 2026-12-16):
  // 0 bez siatki, 1 trojpodzial, 2 zloty podzial, 3 przekatne. Tylko na
  // ekranie; pamietana do zamkniecia programu.
  gSelGrid: Integer = 0;

implementation

{ helpers }

// Mrowki tylko w widoku (2026-12-15): przy duzym powiekszeniu obwod
// zaznaczenia ma setki tysiecy pikseli ekranu, a odrysowanie idzie co 150 ms.
// Kreski poza widokiem bez wywolan GDI, odcinki poza widokiem bez liczenia
// po pikselu - faza kresek liczona jak wczesniej, wiec obraz ten sam.
// Widok = obszar rysowania plotna z zapasem na grubosc linii.
function AntsView(Canvas: TCanvas): TRect;
begin
  Result := Canvas.ClipRect;
  InflateRect(Result, 2, 2);
end;

// odcinek w calosci poza widokiem
function SegOutside(X1, Y1, X2, Y2: Integer; const V: TRect): Boolean;
begin
  Result := (Max(X1, X2) < V.Left) or (Min(X1, X2) > V.Right) or
    (Max(Y1, Y2) < V.Top) or (Min(Y1, Y2) > V.Bottom);
end;

procedure MarchingAntsRect
(Canvas: TCanvas; const R: TRect; Offset: Integer);
var
  DashLen: Integer;
  Phase, X, Y, Rem, E: Integer;
  Drawing: Boolean;
  V: TRect;
begin
  // white base
  Canvas.Pen.Width := 1;
  Canvas.Pen.Color := clWhite;
  Canvas.Brush.Style := bsClear;
  Canvas.Rectangle(R);

  // black dashes on top
  DashLen := 6;
  Canvas.Pen.Color := clBlack;
  Canvas.Pen.Width := 1;
  Canvas.Pen.Style := psSolid;
  V := AntsView(Canvas);

  // Top edge
  Phase := Offset mod (DashLen * 2);
  if Phase >= DashLen then Phase := Phase - DashLen;
  Drawing := Phase < DashLen;
  X := R.Left + Phase;
  Rem := DashLen - Phase;
  if (R.Top < V.Top) or (R.Top > V.Bottom) then X := R.Right;
  while (X < R.Right) and (X <= V.Right) do
  begin
    if Drawing then
    begin
      E := Min(X + Rem, R.Right);
      if E >= V.Left then
      begin
        Canvas.MoveTo(X, R.Top);
        Canvas.LineTo(E, R.Top);
      end;
      X := E;
    end;
    Inc(X, DashLen);
    Drawing := not Drawing;
    Rem := DashLen;
  end;

  // Bottom edge
  Phase := (Offset + (R.Right - R.Left)) mod (DashLen * 2);
  if Phase >= DashLen then Phase := Phase - DashLen;
  Drawing := Phase < DashLen;
  X := R.Left + Phase;
  Rem := DashLen - Phase;
  if (R.Bottom - 1 < V.Top) or (R.Bottom - 1 > V.Bottom) then X := R.Right;
  while (X < R.Right) and (X <= V.Right) do
  begin
    if Drawing then
    begin
      E := Min(X + Rem, R.Right);
      if E >= V.Left then
      begin
        Canvas.MoveTo(X, R.Bottom - 1);
        Canvas.LineTo(E, R.Bottom - 1);
      end;
      X := E;
    end;
    Inc(X, DashLen);
    Drawing := not Drawing;
    Rem := DashLen;
  end;

  // Left edge
  Phase := (Offset + (R.Bottom - R.Top)) mod (DashLen * 2);
  if Phase >= DashLen then Phase := Phase - DashLen;
  Drawing := Phase < DashLen;
  Y := R.Top + Phase;
  Rem := DashLen - Phase;
  if (R.Left < V.Left) or (R.Left > V.Right) then Y := R.Bottom;
  while (Y < R.Bottom) and (Y <= V.Bottom) do
  begin
    if Drawing then
    begin
      E := Min(Y + Rem, R.Bottom);
      if E >= V.Top then
      begin
        Canvas.MoveTo(R.Left, Y);
        Canvas.LineTo(R.Left, E);
      end;
      Y := E;
    end;
    Inc(Y, DashLen);
    Drawing := not Drawing;
    Rem := DashLen;
  end;

  // Right edge
  Phase := (Offset + (R.Bottom - R.Top) + (R.Right - R.Left)) mod (DashLen * 2);
  if Phase >= DashLen then Phase := Phase - DashLen;
  Drawing := Phase < DashLen;
  Y := R.Top + Phase;
  Rem := DashLen - Phase;
  if (R.Right - 1 < V.Left) or (R.Right - 1 > V.Right) then Y := R.Bottom;
  while (Y < R.Bottom) and (Y <= V.Bottom) do
  begin
    if Drawing then
    begin
      E := Min(Y + Rem, R.Bottom);
      if E >= V.Top then
      begin
        Canvas.MoveTo(R.Right - 1, Y);
        Canvas.LineTo(R.Right - 1, E);
      end;
      Y := E;
    end;
    Inc(Y, DashLen);
    Drawing := not Drawing;
    Rem := DashLen;
  end;
end;

procedure MarchingAntsEllipse
(Canvas: TCanvas; const R: TRect; Offset: Integer);
var
  DashLen: Integer;
  N, I, J, K: Integer;
  CX, CY, RX, RY: Integer;
  Px, Py, PrevX, PrevY, CurX, CurY: Integer;
  Angle, Step, SegLen, S: Double;
  On, InDash: Boolean;
  V: TRect;
begin
  // white base
  Canvas.Pen.Width := 1;
  Canvas.Pen.Color := clWhite;
  Canvas.Brush.Style := bsClear;
  Canvas.Ellipse(R);
  V := AntsView(Canvas);

  DashLen := 6;
  CX := (R.Left + R.Right) div 2;
  CY := (R.Top + R.Bottom) div 2;
  RX := (R.Right - R.Left) div 2;
  RY := (R.Bottom - R.Top) div 2;
  if (RX <= 0) or (RY <= 0) then Exit;

  // Punkty obwodu gęste (~krok 4px), czarne kreski nakładane na beli
  // z przesunięciem fazy FDashOffset - ten sam wzorzec co MarchingAntsRect.
  N := Max(96, Round(2.0 * Pi * Max(RX, RY) / 4.0));
  Step := 2.0 * Pi / N;
  Canvas.Pen.Color := clBlack;
  Canvas.Pen.Width := 1;
  Canvas.Pen.Style := psSolid;

  PrevX := CX + RX;
  PrevY := CY;
  S := 0.0;
  InDash := False;
  for I := 1 to N do
  begin
    Angle := I * Step;
    Px := CX + Round(RX * Cos(Angle));
    Py := CY + Round(RY * Sin(Angle));
    SegLen := Hypot(Px - PrevX, Py - PrevY);
    if SegOutside(PrevX, PrevY, Px, Py, V) then
    begin
      // poza widokiem: sama droga dla fazy kresek
      S := S + SegLen;
      if InDash then Canvas.LineTo(PrevX, PrevY);
      InDash := False;
    end
    else
    begin
      K := Max(1, Round(SegLen));
      for J := 1 to K do
      begin
        S := S + SegLen / K;
        CurX := PrevX + Round((Px - PrevX) * J / K);
        CurY := PrevY + Round((Py - PrevY) * J / K);
        On := (Round(Offset + S) mod (DashLen * 2)) < DashLen;
        if On then
        begin
          if not InDash then Canvas.MoveTo(CurX, CurY);
          InDash := True;
        end
        else
        begin
          if InDash then Canvas.LineTo(CurX, CurY);
          InDash := False;
        end;
      end;
    end;
    PrevX := Px;
    PrevY := Py;
  end;
  if InDash then Canvas.LineTo(PrevX, PrevY);
end;

procedure MarchingAntsPolyline
(Canvas: TCanvas; const Pts: array of TPoint;
  Zoom: Double; OffsetX, OffsetY, DashOffset, PtDx, PtDy: Integer);
var
  DashLen, N, I, J, K, Px, Py, PrevX, PrevY: Integer;
  SP: TArray<TPoint>;
  SegLen, S: Double;
  On, InDash: Boolean;
  V: TRect;
begin
  N := Length(Pts);
  if N < 2 then Exit;
  DashLen := 6;
  V := AntsView(Canvas);

  SetLength(SP, N + 1);
  for I := 0 to N - 1 do
    SP[I] := System.Types.Point(
      OffsetX + Round((Pts[I].X + PtDx) * Zoom),
      OffsetY + Round((Pts[I].Y + PtDy) * Zoom));
  SP[N] := SP[0];

  Canvas.Pen.Width := 1;
  Canvas.Pen.Style := psSolid;
  Canvas.Brush.Style := bsClear;

  // white base (zamknięty wielokąt)
  Canvas.Pen.Color := clWhite;
  Canvas.Polyline(SP);

  // black dashes na wierzchu
  Canvas.Pen.Color := clBlack;
  S := 0.0;
  InDash := False;
  for I := 0 to N - 1 do
  begin
    PrevX := SP[I].X;
    PrevY := SP[I].Y;
    SegLen := Hypot(SP[I + 1].X - PrevX, SP[I + 1].Y - PrevY);
    if SegOutside(PrevX, PrevY, SP[I + 1].X, SP[I + 1].Y, V) then
    begin
      // poza widokiem: sama droga dla fazy kresek
      S := S + SegLen;
      if InDash then Canvas.LineTo(PrevX, PrevY);
      InDash := False;
      Continue;
    end;
    K := Max(1, Round(SegLen));
    for J := 1 to K do
    begin
      S := S + SegLen / K;
      Px := PrevX + Round((SP[I + 1].X - PrevX) * J / K);
      Py := PrevY + Round((SP[I + 1].Y - PrevY) * J / K);
      On := (Round(DashOffset + S) mod (DashLen * 2)) < DashLen;
      if On then
      begin
        if not InDash then Canvas.MoveTo(Px, Py);
        InDash := True;
      end
      else
      begin
        if InDash then Canvas.LineTo(Px, Py);
        InDash := False;
      end;
    end;
  end;
  if InDash then Canvas.LineTo(SP[N].X, SP[N].Y);
end;

procedure DrawHandle(Canvas: TCanvas; CX, CY, Size: Integer);
begin
  Canvas.Pen.Style := psClear;
  Canvas.Brush.Color := clWhite;
  Canvas.FillRect(Rect(CX - Size div 2, CY - Size div 2,
    CX - Size div 2 + Size, CY - Size div 2 + Size));
  Canvas.Pen.Style := psSolid;
  Canvas.Pen.Color := clBlack;
  Canvas.Pen.Width := 1;
  Canvas.Brush.Style := bsClear;
  Canvas.Rectangle(CX - Size div 2, CY - Size div 2,
    CX - Size div 2 + Size, CY - Size div 2 + Size);
end;

// Wypelnianie odcinkami poziomymi, jak Wiaderko (TFloodFillTool.FloodFill,
// fMain.pas): na stosie jeden punkt na ciagly odcinek, a za "odwiedzone"
// sluzy sama maska. Wczesniej osobna tablica Visited (bajt na piksel) i stos
// z punktem na kazdy piksel - przy 12000 x 8000 kilkaset MB naraz, w wersji
// 32-bitowej brak pamieci (przeglad Neona, porcja 4, 2026-12-13).
// 2026-12-15 (Neon): wynik wprost w Dst (pf8bit W x H, 255 = zaznaczone) -
// bez posredniej tablicy i kopii bajt po bajcie; warunek tolerancji wpisany
// w petle zamiast lokalnej funkcji wolanej kilka razy na piksel; bez kontroli
// zakresu w tej procedurze (Debug liczyl zalewanie sekundami). Indeksy
// pilnowane recznie: X w 0..W-1, Y w 0..H-1.
// False = nic nie zaznaczone (zle wymiary albo punkt poza obrazem).
{$IFOPT Q+}{$DEFINE FILL_QON}{$ENDIF}
{$IFOPT R+}{$DEFINE FILL_RON}{$ENDIF}
{$Q-}{$R-}
function BuildFillRegion(Src, Dst: TBitmap; SX, SY, Tol: Integer;
  out MinX, MinY, MaxX, MaxY: Integer): Boolean;
var
  W, H, I, SP, Cur, X, Y, L, Rt, XX, NY, Pass: Integer;
  SR, SG, SB: Integer;
  SrcRows: array of PRGBTripleArray;
  DstRows: array of PByteArray;
  RowSrc: PRGBTripleArray;
  RowDst: PByteArray;
  Stack: array of Integer;
  InRun: Boolean;
begin
  Result := False;
  MinX := 0; MinY := 0; MaxX := -1; MaxY := -1;
  if (Src = nil) or (Dst = nil) then Exit;
  W := Src.Width;
  H := Src.Height;
  if (W <= 0) or (H <= 0) then Exit;
  if (Dst.Width <> W) or (Dst.Height <> H) or (Dst.PixelFormat <> pf8bit) then Exit;
  if (SX < 0) or (SY < 0) or (SX >= W) or (SY >= H) then Exit;

  // Wiersze jako wskaźniki ScanLine (bez kopii) — zalewanie wykonuje się
  // synchronicznie w głównym wątku, obraz nie zmienia się w trakcie.
  SetLength(SrcRows, H);
  SetLength(DstRows, H);
  for I := 0 to H - 1 do
  begin
    SrcRows[I] := Src.ScanLine[I];
    DstRows[I] := Dst.ScanLine[I];
    FillChar(DstRows[I]^, W, 0);
  end;

  SR := SrcRows[SY][SX].rgbtRed;
  SG := SrcRows[SY][SX].rgbtGreen;
  SB := SrcRows[SY][SX].rgbtBlue;

  SetLength(Stack, 4096);
  MinX := SX; MinY := SY; MaxX := SX; MaxY := SY;
  // ziarno zawsze czescia regionu (pasuje samo do siebie)
  Stack[0] := SY * W + SX;
  SP := 1;
  while SP > 0 do
  begin
    Dec(SP);
    Cur := Stack[SP];
    Y := Cur div W;
    X := Cur - Y * W;
    RowDst := DstRows[Y];
    RowSrc := SrcRows[Y];
    // punkt mogl zostac zalany od czasu wlozenia na stos
    if RowDst[X] <> 0 then Continue;

    // caly ciagly odcinek w wierszu Y (punkt na stosie zawsze pasuje)
    L := X;
    while (L > 0) and (RowDst[L - 1] = 0) and
      (Abs(RowSrc[L - 1].rgbtRed - SR) <= Tol) and
      (Abs(RowSrc[L - 1].rgbtGreen - SG) <= Tol) and
      (Abs(RowSrc[L - 1].rgbtBlue - SB) <= Tol) do
      Dec(L);
    Rt := X;
    while (Rt < W - 1) and (RowDst[Rt + 1] = 0) and
      (Abs(RowSrc[Rt + 1].rgbtRed - SR) <= Tol) and
      (Abs(RowSrc[Rt + 1].rgbtGreen - SG) <= Tol) and
      (Abs(RowSrc[Rt + 1].rgbtBlue - SB) <= Tol) do
      Inc(Rt);
    FillChar(RowDst[L], Rt - L + 1, 255);
    if L < MinX then MinX := L;
    if Rt > MaxX then MaxX := Rt;
    if Y < MinY then MinY := Y;
    if Y > MaxY then MaxY := Y;

    // wiersz wyzej i nizej: jeden punkt na kazdy ciagly kawalek pasujacych
    for Pass := 0 to 1 do
    begin
      NY := Y - 1 + Pass * 2;
      if (NY < 0) or (NY >= H) then Continue;
      RowDst := DstRows[NY];
      RowSrc := SrcRows[NY];
      InRun := False;
      for XX := L to Rt do
        if (RowDst[XX] = 0) and
          (Abs(RowSrc[XX].rgbtRed - SR) <= Tol) and
          (Abs(RowSrc[XX].rgbtGreen - SG) <= Tol) and
          (Abs(RowSrc[XX].rgbtBlue - SB) <= Tol) then
        begin
          if not InRun then
          begin
            if SP = Length(Stack) then
              SetLength(Stack, Length(Stack) * 2);
            Stack[SP] := NY * W + XX;
            Inc(SP);
          end;
          InRun := True;
        end
        else
          InRun := False;
    end;
  end;
  Result := True;
end;
{$IFDEF FILL_QON}{$Q+}{$UNDEF FILL_QON}{$ENDIF}
{$IFDEF FILL_RON}{$R+}{$UNDEF FILL_RON}{$ENDIF}

// Rozmycie prostokatne jednej linii (Count probek co Step), krance powielone.
procedure BoxLine(P: PByte; Count, Step, Radius: Integer; var Line: TBytes);
var
  I, Sum, D: Integer;
begin
  for I := 0 to Count - 1 do
    Line[I] := P[I * Step];
  D := 2 * Radius + 1;
  Sum := 0;
  for I := -Radius to Radius do
    Inc(Sum, Line[EnsureRange(I, 0, Count - 1)]);
  for I := 0 to Count - 1 do
  begin
    P[I * Step] := (Sum + D div 2) div D;
    Inc(Sum, Line[Min(I + Radius + 1, Count - 1)] - Line[Max(I - Radius, 0)]);
  end;
end;

// Rozmycie mapy SW x SH: trzy przebiegi (ksztalt zblizony do Gaussa), promienie
// sumuja sie do Feather.
procedure BlurMap(var Map: TBytes; SW, SH, Feather: Integer);
var
  X, Y, Pass, Radius: Integer;
  Line: TBytes;
begin
  if Feather <= 0 then Exit;
  SetLength(Line, Max(SW, SH));
  for Pass := 0 to 2 do
  begin
    Radius := (Feather + Pass) div 3;
    if Radius = 0 then Continue;
    for Y := 0 to SH - 1 do
      BoxLine(@Map[Y * SW], SW, 1, Radius, Line);
    for X := 0 to SW - 1 do
      BoxLine(@Map[X], SH, SW, Radius, Line);
  end;
end;

{ TSelection }

constructor TSelection.Create;
begin
  inherited;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := 150;
  FTimer.Enabled := False;
  FTimer.OnTimer := TimerTick;
  FDashOffset := 0;
  FShape := hsRect;
  FView := svOutline;
  Clear;
end;

destructor TSelection.Destroy;
begin
  FRegion.Free;
  FOverlay.Free;
  FTimer.Free;
  inherited;
end;

procedure TSelection.TimerTick(Sender: TObject);
begin
  Inc(FDashOffset);
  if Assigned(FOnRepaintReq) then FOnRepaintReq(Self);
end;

procedure TSelection.Clear;
begin
  FActive := False;
  FX1 := -1; FY1 := -1;
  FX2 := -1; FY2 := -1;
  ClearRegion;
  FMoveActive := False;
  FMoveDx := 0; FMoveDy := 0;
  FScaleActive := False;
  FSeedX := -1; FSeedY := -1;
  FDoneW := -1;
  if FTimer <> nil then FTimer.Enabled := False;
end;

procedure TSelection.SetRect(X1, Y1, X2, Y2: Double);
begin
  FX1 := X1; FY1 := Y1;
  FX2 := X2; FY2 := Y2;
  if (GetW > 0) and (GetH > 0) then
    FTimer.Enabled := FActive;
end;

function TSelection.AspectValue(ImgW, ImgH: Integer): Double;
begin
  Result := FAspect;
  if (FAspect < 0) and (ImgW > 0) and (ImgH > 0) then
    Exit(ImgW / ImgH);
  if Result < 0 then Result := 0;
end;

procedure TSelection.NoteResizeStart;
begin
  FDoneW := -1;   // po przeciagnieciu uchwytu nowa baza
  FTall := GetH > GetW;
  FCtrX := (FX1 + FX2) / 2;
  FCtrY := (FY1 + FY2) / 2;
end;

procedure TSelection.KeepAspect(Handle: THitHandle; ImgW, ImgH: Integer);
var
  A, Ratio, Len, Cross, MaxLen, Anchor: Double;
  AX, AY, SX, SY, NW, NH: Integer;
begin
  A := AspectValue(ImgW, ImgH);
  if (A = 0) or (FRegion <> nil) then Exit;
  case Handle of
    hhML, hhMR:
      begin
        // szerokosc / wysokosc
        if FTall and (FAspect > 0) then Ratio := 1 / A else Ratio := A;
        Anchor := EnsureRange(Round(FX1), 0, ImgW);
        if FX2 >= Anchor then SX := 1 else SX := -1;
        if SX > 0 then MaxLen := ImgW - Anchor else MaxLen := Anchor;
        Cross := 2 * Max(0.0, Min(FCtrY, ImgH - FCtrY));
        Len := Min(Min(Abs(FX2 - Anchor), MaxLen), Cross * Ratio);
        NW := Round(Len);
        NH := Round(NW / Ratio);
        FX1 := Anchor;
        FX2 := Anchor + SX * NW;
        FY1 := Round(FCtrY - NH / 2);
        FY2 := FY1 + NH;
      end;
    hhTM, hhBM:
      begin
        if FTall and (FAspect > 0) then Ratio := 1 / A else Ratio := A;
        Anchor := EnsureRange(Round(FY1), 0, ImgH);
        if FY2 >= Anchor then SY := 1 else SY := -1;
        if SY > 0 then MaxLen := ImgH - Anchor else MaxLen := Anchor;
        Cross := 2 * Max(0.0, Min(FCtrX, ImgW - FCtrX));
        Len := Min(Min(Abs(FY2 - Anchor), MaxLen), Cross / Ratio);
        NH := Round(Len);
        NW := Round(NH * Ratio);
        FY1 := Anchor;
        FY2 := Anchor + SY * NH;
        FX1 := Round(FCtrX - NW / 2);
        FX2 := FX1 + NW;
      end;
  else
    // naroznik i nowe zaznaczenie: (FX1, FY1) stoi, poziom / pion z kierunku
    AX := EnsureRange(Round(FX1), 0, ImgW);
    AY := EnsureRange(Round(FY1), 0, ImgH);
    if FX2 >= AX then SX := 1 else SX := -1;
    if FY2 >= AY then SY := 1 else SY := -1;
    if (FAspect < 0) or (Abs(FX2 - AX) >= Abs(FY2 - AY)) then Ratio := A
    else Ratio := 1 / A;
    Len := Max(Abs(FX2 - AX), Abs(FY2 - AY) * Ratio);
    if SX > 0 then Len := Min(Len, 1.0 * (ImgW - AX))
    else Len := Min(Len, 1.0 * AX);
    if SY > 0 then Len := Min(Len, (ImgH - AY) * Ratio)
    else Len := Min(Len, AY * Ratio);
    NW := Round(Len);
    NH := Round(NW / Ratio);
    FX1 := AX;
    FY1 := AY;
    FX2 := AX + SX * NW;
    FY2 := AY + SY * NH;
  end;
end;

procedure TSelection.ApplyAspect(ImgW, ImgH: Integer);
var
  A, W, H, CX, CY, Area, Fit: Double;
  L, T: Integer;
begin
  A := AspectValue(ImgW, ImgH);
  if (FRegion <> nil) or not IsValid then Exit;
  W := Min(GetRight, 1.0 * ImgW) - Max(GetLeft, 0.0);
  H := Min(GetBottom, 1.0 * ImgH) - Max(GetTop, 0.0);
  if (W <= 0) or (H <= 0) then Exit;
  CX := Max(GetLeft, 0.0) + W / 2;
  CY := Max(GetTop, 0.0) + H / 2;
  if (Round(Max(GetLeft, 0.0)) = FDoneL) and (Round(Max(GetTop, 0.0)) = FDoneT) and
     (Round(GetW) = FDoneW) and (Round(GetH) = FDoneH) then
  begin
    CX := FMidX;
    CY := FMidY;
  end;
  // samo przesuniecie ramki nie zmienia rozmiaru - baza zostaje
  if (Round(GetW) <> FDoneW) or (Round(GetH) <> FDoneH) then
  begin
    FBaseW := W;
    FBaseH := H;
  end;
  W := FBaseW;
  H := FBaseH;
  if A > 0 then
  begin
    Area := W * H;
    W := Sqrt(Area * A);
    H := W / A;
  end;
  // srodek stoi: co nie miesci sie symetrycznie, zmniejsza sie (bez przesuwania)
  Fit := Min(1.0, Min(2 * Min(CX, ImgW - CX) / W, 2 * Min(CY, ImgH - CY) / H));
  W := W * Fit;
  H := H * Fit;
  L := Max(0, Round(CX - W / 2));
  T := Max(0, Round(CY - H / 2));
  FDoneL := L;
  FDoneT := T;
  FDoneW := Min(Round(W), ImgW - L);
  FDoneH := Min(Round(H), ImgH - T);
  FMidX := CX;
  FMidY := CY;
  SetRect(L, T, L + FDoneW, T + FDoneH);
end;

function TSelection.GetLeft: Double; begin Result := Min(FX1, FX2); end;
function TSelection.GetTop: Double; begin Result := Min(FY1, FY2); end;
function TSelection.GetRight: Double; begin Result := Max(FX1, FX2); end;
function TSelection.GetBottom: Double; begin Result := Max(FY1, FY2); end;
function TSelection.GetW: Double; begin Result := Abs(FX2 - FX1); end;
function TSelection.GetH: Double; begin Result := Abs(FY2 - FY1); end;

function TSelection.IsValid: Boolean;
begin
  Result := FActive and (GetW > 0) and (GetH > 0);
end;

function TSelection.HitTest(Px, Py: Double; Zoom: Double): THitHandle;
var
  L, T, R, B, MidX, MidY: Double;
  Thr: Double;
begin
  Result := hhNone;
  if not FActive then Exit;
  L := GetLeft; T := GetTop;
  R := GetRight; B := GetBottom;
  MidX := (L + R) / 2;
  MidY := (T + B) / 2;
  Thr := 6.0 / Zoom;

  // corners
  if (Abs(Px - L) <= Thr) and (Abs(Py - T) <= Thr) then Exit(hhTL);
  if (Abs(Px - R) <= Thr) and (Abs(Py - T) <= Thr) then Exit(hhTR);
  if (Abs(Px - L) <= Thr) and (Abs(Py - B) <= Thr) then Exit(hhBL);
  if (Abs(Px - R) <= Thr) and (Abs(Py - B) <= Thr) then Exit(hhBR);
  // midpoints
  if (Abs(Px - MidX) <= Thr) and (Abs(Py - T) <= Thr) then Exit(hhTM);
  if (Abs(Px - MidX) <= Thr) and (Abs(Py - B) <= Thr) then Exit(hhBM);
  if (Abs(Px - L) <= Thr) and (Abs(Py - MidY) <= Thr) then Exit(hhML);
  if (Abs(Px - R) <= Thr) and (Abs(Py - MidY) <= Thr) then Exit(hhMR);
  // body — dla elipsy i regionu tylko wnętrze (prostokąt bounding box
  // pozostaje dla uchwytów)
  if (FRegion <> nil) or (FShape = hsEllipse) then
  begin
    if Contains(Px, Py) then Exit(hhMove);
  end
  else if (Px >= L) and (Px <= R) and (Py >= T) and (Py <= B) then
    Exit(hhMove);
end;

function TSelection.CursorForHandle(Handle: THitHandle): TCursor;
begin
  case Handle of
    hhTL: Result := crSizeNWSE;
    hhTM: Result := crSizeNS;
    hhTR: Result := crSizeNESW;
    hhML: Result := crSizeWE;
    hhMR: Result := crSizeWE;
    hhBL: Result := crSizeNESW;
    hhBM: Result := crSizeNS;
    hhBR: Result := crSizeNWSE;
    hhMove: Result := crSizeAll;
  else
    Result := crDefault;
  end;
end;

procedure TSelection.SetSizeKeepTopLeft(W, H: Double; ImgW, ImgH: Integer);
begin
  if FX1 < 0 then FX1 := Max(0.0, (ImgW - W) / 2.0);
  if FY1 < 0 then FY1 := Max(0.0, (ImgH - H) / 2.0);
  FX2 := FX1 + W; FY2 := FY1 + H;
  FActive := True;
  FTimer.Enabled := True;
end;

procedure TSelection.SetSizeCentered(W, H: Double; ImgW, ImgH: Integer);
begin
  FX1 := Max(0.0, (ImgW - W) / 2.0);
  FY1 := Max(0.0, (ImgH - H) / 2.0);
  FX2 := FX1 + W; FY2 := FY1 + H;
  FActive := True;
  FTimer.Enabled := True;
end;

procedure TSelection.ResizeHandle(Handle: THitHandle; Nx, Ny: Double; Shift: TShiftState);
var
  L, T, R, B: Double;
begin
  L := GetLeft; T := GetTop;
  R := GetRight; B := GetBottom;

  case Handle of
    hhTL: begin FX1 := R; FY1 := B; FX2 := Nx; FY2 := Ny; end;
    hhTM: begin FY1 := B; FY2 := Ny; end;
    hhTR: begin FX1 := L; FY1 := B; FX2 := Nx; FY2 := Ny; end;
    hhML: begin FX1 := R; FX2 := Nx; end;
    hhMR: begin FX1 := L; FX2 := Nx; end;
    hhBL: begin FX1 := R; FY1 := T; FX2 := Nx; FY2 := Ny; end;
    hhBM: begin FY1 := T; FY2 := Ny; end;
    hhBR: begin FX1 := L; FY1 := T; FX2 := Nx; FY2 := Ny; end;
  end;

  if ssShift in Shift then
  begin
    // constrain to square
    // (keep the larger dimension)
  end;
end;

function TSelection.Contains(Px, Py: Double): Boolean;
var
  Rx, Ry: Double;
begin
  Result := False;
  if not FActive then Exit;
  // rodzaj zaznaczenia z samego zaznaczenia (region istnieje), nie z ksztaltu
  // narzedzia wybranego na liscie - ten dotyczy dopiero nastepnego zaznaczenia
  if FRegion <> nil then
  begin
    Result := RegionAt(Px, Py);
    Exit;
  end;
  if FShape = hsEllipse then
  begin
    Rx := GetW / 2;
    Ry := GetH / 2;
    if (Rx <= 0) or (Ry <= 0) then Exit;
    Result := Sqr((Px - (GetLeft + GetRight) / 2) / Rx) +
      Sqr((Py - (GetTop + GetBottom) / 2) / Ry) <= 1.0;
  end
  else
    Result := (Px >= GetLeft) and (Px <= GetRight)
      and (Py >= GetTop) and (Py <= GetBottom);
end;

function TSelection.ClampedRect(ImgW, ImgH: Integer): TRect;
var
  L, T, R, B: Integer;
begin
  L := Round(GetLeft);
  T := Round(GetTop);
  // Right / Bottom ramki to krawedz za ostatnim pikselem (tak liczy Contains);
  // wynik ma krawedzie wlacznie - ramka 300 x 200 to dokladnie 300 x 200 px
  R := Round(GetRight) - 1;
  B := Round(GetBottom) - 1;

  if (R < L) or (B < T) then
  begin
    // Odwrócone/puste zaznaczenie — brak obszaru do zastosowania
    Result := Rect(0, 0, -1, -1);
    Exit;
  end;

  // Przycięcie do granic bufora (współrzędne włączne: 0..ImgW-1, 0..ImgH-1)
  if L < 0 then L := 0;
  if T < 0 then T := 0;
  if R > ImgW - 1 then R := ImgW - 1;
  if B > ImgH - 1 then B := ImgH - 1;

  if (L > R) or (T > B) then
  begin
    // Zaznaczenie całkowicie poza krawędzią obrazu — brak przecięcia
    Result := Rect(0, 0, -1, -1);
  end
  else
    Result := Rect(L, T, R, B);
end;

{ --- Region (lasso / różdżka) --- }

procedure TSelection.ClearRegion;
begin
  FRegion.Free;
  FRegion := nil;
  SetLength(FRegionPts, 0);
  Inc(FRegionVer);
end;

function TSelection.HasRegion: Boolean;
begin
  Result := FRegion <> nil;
end;

function TSelection.RegionAt(Px, Py: Double): Boolean;
var
  X, Y: Integer;
begin
  Result := False;
  if FRegion = nil then Exit;
  // Podczas przesuwania region nie jest jeszcze przerasteryzowany — odejmujemy
  // bieżącą deltę, by Contains/HitTest widziały region w nowym położeniu.
  if FMoveActive then
  begin
    Px := Px - FMoveDx;
    Py := Py - FMoveDy;
  end;
  X := Floor(Px);
  Y := Floor(Py);
  if (X < 0) or (Y < 0) or (X >= FRegion.Width) or (Y >= FRegion.Height) then Exit;
  Result := PByte(FRegion.ScanLine[Y])[X] <> 0;
end;

procedure TSelection.RowMask(Y, X0, X1: Integer; Dst: PByte);
var
  X, RX, RY: Integer;
  Row: PByte;
begin
  if X1 < X0 then Exit;
  FillChar(Dst^, X1 - X0 + 1, 0);
  if not FActive then Exit;
  if FRegion <> nil then
  begin
    // jak RegionAt: Floor(X + 0.5 - delta) = X - delta dla calkowitych X
    RY := Y;
    if FMoveActive then RY := Y - FMoveDy;
    if (RY < 0) or (RY >= FRegion.Height) then Exit;
    Row := FRegion.ScanLine[RY];
    for X := X0 to X1 do
    begin
      RX := X;
      if FMoveActive then RX := X - FMoveDx;
      if (RX >= 0) and (RX < FRegion.Width) and (Row[RX] <> 0) then
        Dst[X - X0] := 1;
    end;
    Exit;
  end;
  // prostokat / elipsa - sama matematyka, bez ScanLine
  for X := X0 to X1 do
    if Contains(X + 0.5, Y + 0.5) then
      Dst[X - X0] := 1;
end;

procedure TSelection.BeginRegionMove;
begin
  if FRegion = nil then Exit;
  FMoveActive := True;
  FMoveDx := 0;
  FMoveDy := 0;
  FMoveBaseX1 := FX1;
  FMoveBaseY1 := FY1;
  FMoveBaseX2 := FX2;
  FMoveBaseY2 := FY2;
  FMoveImgW := FRegion.Width;
  FMoveImgH := FRegion.Height;
end;

procedure TSelection.PreviewRegionMove(Dx, Dy: Integer);
begin
  if not FMoveActive then Exit;
  FMoveDx := Dx;
  FMoveDy := Dy;
  FX1 := FMoveBaseX1 + Dx;
  FY1 := FMoveBaseY1 + Dy;
  FX2 := FMoveBaseX2 + Dx;
  FY2 := FMoveBaseY2 + Dy;
end;

procedure TSelection.CommitRegionMove;
var
  Pts: TArray<TPoint>;
  I, ImgW, ImgH: Integer;
begin
  if not FMoveActive then Exit;
  FMoveActive := False;
  ImgW := FMoveImgW;
  ImgH := FMoveImgH;
  if (FMoveDx = 0) and (FMoveDy = 0) then
  begin
    FMoveDx := 0;
    FMoveDy := 0;
    Exit;
  end;
  // region bez sciezki (z maski ochronnej): przesuwamy piksele - wczesniej
  // ponizszy kod robil Clear i zaznaczenie znikalo po przesunieciu
  if Length(FRegionPts) < 3 then
  begin
    ShiftRegion(FMoveDx, FMoveDy);
    FMoveDx := 0;
    FMoveDy := 0;
    Exit;
  end;
  SetLength(Pts, Length(FRegionPts));
  for I := 0 to High(FRegionPts) do
  begin
    Pts[I].X := FRegionPts[I].X + FMoveDx;
    Pts[I].Y := FRegionPts[I].Y + FMoveDy;
  end;
  FMoveDx := 0;
  FMoveDy := 0;
  if Length(Pts) >= 3 then
    SetRegionFromPolygon(Pts, ImgW, ImgH)
  else
    Clear;
end;

procedure TSelection.CancelRegionMove;
begin
  if not FMoveActive then Exit;
  FX1 := FMoveBaseX1;
  FY1 := FMoveBaseY1;
  FX2 := FMoveBaseX2;
  FY2 := FMoveBaseY2;
  FMoveActive := False;
  FMoveDx := 0;
  FMoveDy := 0;
end;

// Skalowanie regionu (lasso, rozdzka, region z maski ochronnej) uchwytami
// ramki, 2026-10-24. Kotwica = krawedz naprzeciw uchwytu (FX1/FY1 stale),
// uchwyt przesuwa FX2/FY2; przeciagniecie za kotwice odbija ksztalt.
procedure TSelection.BeginRegionScale(Handle: THitHandle);
var
  L, T, R, B: Double;
begin
  if FRegion = nil then Exit;
  L := GetLeft; T := GetTop;
  R := GetRight; B := GetBottom;
  if Handle in [hhTL, hhML, hhBL] then
  begin
    FScaleSX1 := R; FScaleSX2 := L;
  end
  else
  begin
    FScaleSX1 := L; FScaleSX2 := R;
  end;
  if Handle in [hhTL, hhTM, hhTR] then
  begin
    FScaleSY1 := B; FScaleSY2 := T;
  end
  else
  begin
    FScaleSY1 := T; FScaleSY2 := B;
  end;
  FX1 := FScaleSX1; FX2 := FScaleSX2;
  FY1 := FScaleSY1; FY2 := FScaleSY2;
  FScaleHandle := Handle;
  FScaleActive := True;
end;

procedure TSelection.PreviewRegionScale(Nx, Ny: Double);
begin
  if not FScaleActive then Exit;
  case FScaleHandle of
    hhTL, hhTR, hhBL, hhBR:
      begin
        FX2 := Nx;
        FY2 := Ny;
      end;
    hhTM, hhBM: FY2 := Ny;
    hhML, hhMR: FX2 := Nx;
  end;
end;

// Sciezka lassa przeniesiona z ramki wyjsciowej (FScaleS*) do biezacej.
function TSelection.ScaledRegionPts: TArray<TPoint>;
var
  I: Integer;
  KX, KY: Double;
begin
  SetLength(Result, Length(FRegionPts));
  KX := (FX2 - FX1) / (FScaleSX2 - FScaleSX1);
  KY := (FY2 - FY1) / (FScaleSY2 - FScaleSY1);
  for I := 0 to High(FRegionPts) do
  begin
    Result[I].X := Round(FX1 + (FRegionPts[I].X - FScaleSX1) * KX);
    Result[I].Y := Round(FY1 + (FRegionPts[I].Y - FScaleSY1) * KY);
  end;
end;

procedure TSelection.CommitRegionScale;
var
  ImgW, ImgH, NL, NT, NR, NB, X, Y, SX, SY: Integer;
  X1r, Y1r, X2r, Y2r: Integer;
  KX, KY: Double;
  Cols: TArray<Integer>;
  Scaled: TBitmap;
  SrcRow, DstRow: PByte;
begin
  if not FScaleActive then Exit;
  if (Abs(FX2 - FX1) < 1) or (Abs(FY2 - FY1) < 1) then
  begin
    CancelRegionScale;
    Exit;
  end;
  FScaleActive := False;
  ImgW := FRegion.Width;
  ImgH := FRegion.Height;
  // lasso: skalowana sciezka i ponowna rasteryzacja (krawedz jak przy rysowaniu)
  if Length(FRegionPts) >= 3 then
  begin
    SetRegionFromPolygon(ScaledRegionPts, ImgW, ImgH);
    Exit;
  end;
  // region bez sciezki: najblizszy sasiad, bez wartosci posrednich (0 / 255)
  KX := (FScaleSX2 - FScaleSX1) / (FX2 - FX1);
  KY := (FScaleSY2 - FScaleSY1) / (FY2 - FY1);
  NL := Max(0, Floor(Min(FX1, FX2)));
  NR := Min(ImgW, Ceil(Max(FX1, FX2)));
  NT := Max(0, Floor(Min(FY1, FY2)));
  NB := Min(ImgH, Ceil(Max(FY1, FY2)));
  SetLength(Cols, Max(0, NR - NL));
  for X := NL to NR - 1 do
    Cols[X - NL] := Floor(FScaleSX1 + (X + 0.5 - FX1) * KX);
  X1r := ImgW; Y1r := ImgH; X2r := -1; Y2r := -1;
  Scaled := TBitmap.Create;
  try
    Scaled.PixelFormat := pf8bit;
    Scaled.SetSize(ImgW, ImgH);
    for Y := 0 to ImgH - 1 do
    begin
      DstRow := Scaled.ScanLine[Y];
      FillChar(DstRow^, ImgW, 0);
      if (Y < NT) or (Y >= NB) then Continue;
      SY := Floor(FScaleSY1 + (Y + 0.5 - FY1) * KY);
      if (SY < 0) or (SY >= ImgH) then Continue;
      SrcRow := FRegion.ScanLine[SY];
      for X := NL to NR - 1 do
      begin
        SX := Cols[X - NL];
        if (SX >= 0) and (SX < ImgW) and (SrcRow[SX] <> 0) then
        begin
          DstRow[X] := 255;
          if X < X1r then X1r := X;
          if X > X2r then X2r := X;
          if Y < Y1r then Y1r := Y;
          Y2r := Y;
        end;
      end;
    end;
    FRegion.Assign(Scaled);
    FRegion.PixelFormat := pf8bit;
    Inc(FRegionVer);
  finally
    Scaled.Free;
  end;
  if X2r < X1r then
  begin
    Clear;
    Exit;
  end;
  FX1 := X1r; FY1 := Y1r;
  FX2 := X2r + 1; FY2 := Y2r + 1;
  // przeskalowany region rozdzki nie odpowiada juz punktowi zalewania -
  // zmiana tolerancji nie moze go nadpisac
  FSeedX := -1; FSeedY := -1;
end;

procedure TSelection.CancelRegionScale;
begin
  if not FScaleActive then Exit;
  FX1 := Min(FScaleSX1, FScaleSX2); FX2 := Max(FScaleSX1, FScaleSX2);
  FY1 := Min(FScaleSY1, FScaleSY2); FY2 := Max(FScaleSY1, FScaleSY2);
  FScaleActive := False;
end;

procedure TSelection.SetRegionFromPolygon(const Pts: array of TPoint; ImgW, ImgH: Integer);
var
  X, Y: Integer;
  Tmp: TBitmap;
  TmpRow, MaskRow: PByte;
  MinX, MinY, MaxX, MaxY: Integer;
begin
  Clear;
  if (ImgW <= 0) or (ImgH <= 0) then Exit;
  if Length(Pts) < 3 then Exit;

  // Rasteryzacja zamkniętego wielokąta do tymczasowej bitmapy 24-bit (GDI fill),
  // potem progowanie jasności do maski 1 B/px. Kolor tła = czarny, wypełnienie
  // = biały, więc test "piksel <> 0" jednoznacznie rozstrzyga przynależność.
  Tmp := TBitmap.Create;
  try
    Tmp.PixelFormat := pf24bit;
    Tmp.SetSize(ImgW, ImgH);
    Tmp.Canvas.Brush.Style := bsSolid;
    Tmp.Canvas.Brush.Color := clBlack;
    Tmp.Canvas.FillRect(Rect(0, 0, ImgW, ImgH));
    Tmp.Canvas.Brush.Color := clWhite;
    Tmp.Canvas.Pen.Color := clWhite;
    Tmp.Canvas.Pen.Style := psSolid;
    Tmp.Canvas.Pen.Width := 1;
    Tmp.Canvas.Polygon(Pts);

    // brak pamieci na maske - bez pustego regionu 0 x 0
    FRegion := TBitmap.Create;
    try
      FRegion.PixelFormat := pf8bit;
      FRegion.SetSize(ImgW, ImgH);
    except
      ClearRegion;
      raise;
    end;
    MinX := ImgW; MinY := ImgH; MaxX := -1; MaxY := -1;
    for Y := 0 to ImgH - 1 do
    begin
      TmpRow := Tmp.ScanLine[Y];
      MaskRow := FRegion.ScanLine[Y];
      for X := 0 to ImgW - 1 do
        if TmpRow[X * 3] <> 0 then
        begin
          MaskRow[X] := 255;
          if X < MinX then MinX := X;
          if X > MaxX then MaxX := X;
          if Y < MinY then MinY := Y;
          if Y > MaxY then MaxY := Y;
        end
        else
          MaskRow[X] := 0;
    end;
  finally
    Tmp.Free;
  end;

  if MaxX < 0 then
  begin
    ClearRegion;
    Exit;
  end;
  FX1 := MinX; FY1 := MinY;
  FX2 := MaxX + 1; FY2 := MaxY + 1;
  SetLength(FRegionPts, Length(Pts));
  if Length(Pts) > 0 then
    Move(Pts[0], FRegionPts[0], Length(Pts) * SizeOf(TPoint));
  FActive := True;
  FTimer.Enabled := True;
end;

procedure TSelection.SetRegionFromSeed(Bitmap: TBitmap; X, Y, Tolerance: Integer);
var
  W, H: Integer;
  X1r, Y1r, X2r, Y2r: Integer;
  Keep: TBitmap;
begin
  if (Bitmap = nil) or (Tolerance < 0) then Exit;
  W := Bitmap.Width;
  H := Bitmap.Height;
  if (W <= 0) or (H <= 0) then Exit;
  if (X < 0) or (Y < 0) or (X >= W) or (Y >= H) then Exit;
  // Clear zwalnia FRegion - przy kazdym ruchu suwaka tolerancji byloby to
  // zwolnienie i nowa bitmapa W x H; ta sama bitmapa wraca, gdy pasuje
  // (BuildFillRegion i tak ja zeruje). Przeglad Neona 2026-12-15.
  Keep := FRegion;
  FRegion := nil;
  Clear;
  if (Keep = nil) or (Keep.Width <> W) or (Keep.Height <> H) or
     (Keep.PixelFormat <> pf8bit) then
  begin
    Keep.Free;
    Keep := TBitmap.Create;
    Keep.PixelFormat := pf8bit;
    Keep.SetSize(W, H);
  end;

  FSeedX := X;
  FSeedY := Y;

  // Synchroniczne zalewanie - wynik wprost w bitmape regionu z bboxem.
  if not BuildFillRegion(Bitmap, Keep, X, Y, Tolerance, X1r, Y1r, X2r, Y2r) or
     (X2r < X1r) or (Y2r < Y1r) then
  begin
    Keep.Free;
    Clear;
    Exit;
  end;
  FRegion := Keep;

  SetLength(FRegionPts, 0);
  FX1 := X1r;
  FY1 := Y1r;
  FX2 := X2r + 1;
  FY2 := Y2r + 1;
  FActive := True;
  FMoveActive := False;
  FTimer.Enabled := False;

  if Assigned(FOnChanged) then FOnChanged(Self);
  if Assigned(FOnRepaintReq) then FOnRepaintReq(Self);
end;

// Zaznaczenie z maski (2026-10-24, "Zaznacz obszar chroniony"): dowolny
// ksztalt pikseli, takze kilka oddzielnych plam - jak region rozdzki, ale bez
// punktu zalewania (tolerancja go nie przelicza). Ramka = zasieg maski.
procedure TSelection.SetRegionFromMask(const Mask: TBitmap);
var
  W, H, X, Y, X1r, Y1r, X2r, Y2r: Integer;
  SrcRow, DstRow: PByte;
begin
  if Mask = nil then Exit;
  W := Mask.Width;
  H := Mask.Height;
  if (W <= 0) or (H <= 0) then Exit;
  Clear;
  if (FRegion = nil) or (FRegion.Width <> W) or (FRegion.Height <> H) then
  begin
    FRegion.Free;
    FRegion := TBitmap.Create;
    FRegion.PixelFormat := pf8bit;
    FRegion.SetSize(W, H);
  end;
  X1r := W; Y1r := H; X2r := -1; Y2r := -1;
  for Y := 0 to H - 1 do
  begin
    SrcRow := Mask.ScanLine[Y];
    DstRow := FRegion.ScanLine[Y];
    for X := 0 to W - 1 do
      if SrcRow[X] <> 0 then
      begin
        DstRow[X] := 255;
        if X < X1r then X1r := X;
        if X > X2r then X2r := X;
        if Y < Y1r then Y1r := Y;
        Y2r := Y;
      end
      else
        DstRow[X] := 0;
  end;
  if X2r < X1r then
  begin
    Clear;
    Exit;
  end;
  SetLength(FRegionPts, 0);
  FX1 := X1r;
  FY1 := Y1r;
  FX2 := X2r + 1;
  FY2 := Y2r + 1;
  FActive := True;
  FMoveActive := False;
  FTimer.Enabled := False;
  if Assigned(FOnChanged) then FOnChanged(Self);
  if Assigned(FOnRepaintReq) then FOnRepaintReq(Self);
end;

// Przesuniecie regionu bez sciezki lassa (z maski / rozdzki) o Dx, Dy: piksele
// FRegion przesuniete, poza obrazem obciete; ramka z FMoveBase* + delta.
procedure TSelection.ShiftRegion(Dx, Dy: Integer);
var
  W, H, X, Y, SX, SY: Integer;
  Moved: TBitmap;
  SrcRow, DstRow: PByte;
begin
  if FRegion = nil then Exit;
  W := FRegion.Width;
  H := FRegion.Height;
  Moved := TBitmap.Create;
  try
    Moved.PixelFormat := pf8bit;
    Moved.SetSize(W, H);
    for Y := 0 to H - 1 do
    begin
      DstRow := Moved.ScanLine[Y];
      FillChar(DstRow^, W, 0);
      SY := Y - Dy;
      if (SY < 0) or (SY >= H) then Continue;
      SrcRow := FRegion.ScanLine[SY];
      for X := 0 to W - 1 do
      begin
        SX := X - Dx;
        if (SX >= 0) and (SX < W) then
          DstRow[X] := SrcRow[SX];
      end;
    end;
    FRegion.Assign(Moved);
    FRegion.PixelFormat := pf8bit;
    Inc(FRegionVer);
  finally
    Moved.Free;
  end;
  FX1 := Max(0.0, FMoveBaseX1 + Dx);
  FY1 := Max(0.0, FMoveBaseY1 + Dy);
  FX2 := Min(1.0 * W, FMoveBaseX2 + Dx);
  FY2 := Min(1.0 * H, FMoveBaseY2 + Dy);
  if (FX2 <= FX1) or (FY2 <= FY1) then
    Clear;
end;

{ --- Operacje na zaznaczeniu i wtapianie krawedzi --- }

// Ksztalt zaznaczenia w prostokacie R: 1 = zaznaczone. Prostokat jak w efektach
// (caly ClampedRect), elipsa i region wg RowMask.
function TSelection.HardMap(const R: TRect; ImgW, ImgH: Integer): TBytes;
var
  C: TRect;
  W, Y, X0, X1: Integer;
  Shaped: Boolean;
begin
  W := R.Right - R.Left + 1;
  SetLength(Result, Max(0, W) * Max(0, R.Bottom - R.Top + 1));   // zera
  C := ClampedRect(ImgW, ImgH);
  X0 := Max(R.Left, C.Left);
  X1 := Min(R.Right, C.Right);
  if X1 < X0 then Exit;
  Shaped := (FRegion <> nil) or (FShape = hsEllipse);
  for Y := Max(R.Top, C.Top) to Min(R.Bottom, C.Bottom) do
    if Shaped then
      RowMask(Y, X0, X1, @Result[(Y - R.Top) * W + X0 - R.Left])
    else
      FillChar(Result[(Y - R.Top) * W + X0 - R.Left], X1 - X0 + 1, 1);
end;

function TSelection.EffectRect(ImgW, ImgH: Integer): TRect;
begin
  Result := ClampedRect(ImgW, ImgH);
  if (FFeather <= 0) or (Result.Right < Result.Left) or
     (Result.Bottom < Result.Top) then Exit;
  Result.Left := Max(0, Result.Left - FFeather);
  Result.Top := Max(0, Result.Top - FFeather);
  Result.Right := Min(ImgW - 1, Result.Right + FFeather);
  Result.Bottom := Min(ImgH - 1, Result.Bottom + FFeather);
end;

function TSelection.AlphaMap(const R: TRect; ImgW, ImgH: Integer): TBytes;
var
  S: TRect;
  Src: TBytes;
  W, H, SW, SH, I, Y: Integer;
begin
  Result := nil;
  W := R.Right - R.Left + 1;
  H := R.Bottom - R.Top + 1;
  if (W <= 0) or (H <= 0) then Exit;
  // zrodlo z zapasem Feather, przyciete do obrazu - na krawedzi obrazu
  // zaznaczenie zostaje pelne
  S := Rect(Max(0, R.Left - FFeather), Max(0, R.Top - FFeather),
    Min(ImgW - 1, R.Right + FFeather), Min(ImgH - 1, R.Bottom + FFeather));
  SW := S.Right - S.Left + 1;
  SH := S.Bottom - S.Top + 1;
  Src := HardMap(S, ImgW, ImgH);
  for I := 0 to High(Src) do
    if Src[I] <> 0 then Src[I] := 255;
  BlurMap(Src, SW, SH, FFeather);
  SetLength(Result, W * H);
  for Y := 0 to H - 1 do
    Move(Src[(Y + R.Top - S.Top) * SW + R.Left - S.Left], Result[Y * W], W);
end;

// Mapa 0/1 prostokata R staje sie regionem zaznaczenia (reszta obrazu = 0).
function TSelection.ApplyMap(const Map: TBytes; const R: TRect;
  ImgW, ImgH: Integer): Boolean;
var
  Mask: TBitmap;
  W, I, Y: Integer;
  Row: PByte;
begin
  Result := False;
  for I := 0 to High(Map) do
    if Map[I] <> 0 then
    begin
      Result := True;
      Break;
    end;
  if not Result then Exit;
  W := R.Right - R.Left + 1;
  Mask := TBitmap.Create;
  try
    Mask.PixelFormat := pf8bit;
    Mask.SetSize(ImgW, ImgH);
    for Y := 0 to ImgH - 1 do
    begin
      Row := Mask.ScanLine[Y];
      FillChar(Row^, ImgW, 0);
      if (Y >= R.Top) and (Y <= R.Bottom) then
        Move(Map[(Y - R.Top) * W], Row[R.Left], W);
    end;
    SetRegionFromMask(Mask);
  finally
    Mask.Free;
  end;
end;

function TSelection.Invert(ImgW, ImgH: Integer): Boolean;
var
  R: TRect;
  Map: TBytes;
  I: Integer;
begin
  Result := False;
  if (not IsValid) or (ImgW <= 0) or (ImgH <= 0) then Exit;
  R := Rect(0, 0, ImgW - 1, ImgH - 1);
  Map := HardMap(R, ImgW, ImgH);
  for I := 0 to High(Map) do
    Map[I] := Ord(Map[I] = 0);
  Result := ApplyMap(Map, R, ImgW, ImgH);
end;

function TSelection.Grow(Delta, ImgW, ImgH: Integer): Boolean;
var
  R: TRect;
  Map: TBytes;
  W, H, N, Margin, X, Y, Reach: Integer;
  Target: Byte;
  // Dist: Word, nie Integer - odleglosc nie przekracza N + 1 (N najwyzej
  // TfrmMain.SelectionPxMax, ponizej 65535); przy 12000 x 8000 to 192 MB zamiast 384 MB
  // (przeglad Neona, porcja 4)
  Dist: TArray<Word>;
  Half: TArray<Integer>;
  Near: TBytes;
begin
  Result := False;
  N := Min(Abs(Delta), High(Word) - 1);   // Dist to Word
  if (not IsValid) or (N = 0) or (ImgW <= 0) or (ImgH <= 0) then Exit;
  R := ClampedRect(ImgW, ImgH);
  if (R.Right < R.Left) or (R.Bottom < R.Top) then Exit;
  if Delta > 0 then Margin := N else Margin := 1;
  R := Rect(Max(0, R.Left - Margin), Max(0, R.Top - Margin),
    Min(ImgW - 1, R.Right + Margin), Min(ImgH - 1, R.Bottom + Margin));
  W := R.Right - R.Left + 1;
  H := R.Bottom - R.Top + 1;
  Map := HardMap(R, ImgW, ImgH);
  // powiekszanie: piksele blisko zaznaczonych; zmniejszanie: blisko niezaznaczonych
  Target := Ord(Delta > 0);
  // Dist = odleglosc w pionie do najblizszego piksela Target (N + 1 = dalej)
  SetLength(Dist, W * H);
  for X := 0 to W - 1 do
  begin
    Reach := N + 1;
    for Y := 0 to H - 1 do
    begin
      if Map[Y * W + X] = Target then Reach := 0
      else if Reach <= N then Inc(Reach);
      Dist[Y * W + X] := Reach;
    end;
    Reach := N + 1;
    for Y := H - 1 downto 0 do
    begin
      if Map[Y * W + X] = Target then Reach := 0
      else if Reach <= N then Inc(Reach);
      if Reach < Dist[Y * W + X] then Dist[Y * W + X] := Reach;
    end;
  end;
  // kolo o promieniu N: polowa szerokosci dla odleglosci pionowej
  SetLength(Half, N + 1);
  for Y := 0 to N do
    Half[Y] := Trunc(Sqrt(N * N - Y * Y));
  SetLength(Near, W);
  for Y := 0 to H - 1 do
  begin
    FillChar(Near[0], W, 0);
    Reach := -1;
    for X := 0 to W - 1 do
    begin
      if Dist[Y * W + X] <= N then
        Reach := Max(Reach, X + Half[Dist[Y * W + X]]);
      if X <= Reach then Near[X] := 1;
    end;
    Reach := W;
    for X := W - 1 downto 0 do
    begin
      if Dist[Y * W + X] <= N then
        Reach := Min(Reach, X - Half[Dist[Y * W + X]]);
      if X >= Reach then Near[X] := 1;
    end;
    for X := 0 to W - 1 do
      if Near[X] <> 0 then
        Map[Y * W + X] := Target;
  end;
  Result := ApplyMap(Map, R, ImgW, ImgH);
end;

function TSelection.HasValidSeed: Boolean;
begin
  Result := (FSeedX >= 0) and (FSeedY >= 0);
end;

procedure TSelection.RecomputeFromSeed(Bitmap: TBitmap; Tolerance: Integer);
begin
  // Ponowne zalewanie od zapamiętanego punktu - bez nowego kliknięcia.
  // Omija walkę z wątkami: wykonuje się synchronicznie i natychmiast.
  if not HasValidSeed then Exit;
  SetRegionFromSeed(Bitmap, FSeedX, FSeedY, Tolerance);
end;

// Obrys regionu (rozdzka, lasso bez sciezki, region z maski) rysowany wprost
// w pikselach widoku (Target = FBacking, pf24bit, rozmiar widocznej czesci):
// piksel zaznaczony z niezaznaczonym sasiadem - czarny, niezaznaczony
// z zaznaczonym sasiadem - bialy. Widoczny na kazdym tle.
// 2026-12-15: wczesniej region GDI z calego obrazu i FrameRgn, potem
// PolyPolyline piorem 3 px - przy rozdzce na zdjeciu (tysiace plamek) jedno
// i drugie liczylo sie sekundami przy kazdym odrysowaniu i program przestawal
// odpowiadac. Teraz koszt zalezy tylko od wielkosci widoku (pomysl Neona).
// Przynaleznosc piksela ekranu: srodek piksela, jak RowMask / Contains.
procedure TSelection.DrawRegionOutline(Target: TBitmap; Zoom: Double; OffsetX, OffsetY: Integer);
var
  W, H, VW, VH, K, SX, SY, IX, CurImgY, NextImgY: Integer;
  ColOf: TArray<Integer>;
  Prev, Cur, Next, Tmp: TBytes;
  Line: PRGBTripleArray;
  C: Byte;

  // wiersz obrazu pod wierszem ekranu AScrY, -1 = poza obrazem
  function ImgRowOf(AScrY: Integer): Integer;
  begin
    Result := Floor((AScrY + 0.5 - OffsetY) / Zoom);
    if (Result < 0) or (Result >= H) then
      Result := -1;
  end;

  // ADst[K] = przynaleznosc kolumny ekranu K - 1 (K = 0..VW + 1)
  procedure SampleRow(AImgY: Integer; var ADst: TBytes);
  var
    J: Integer;
    Src: PByte;
  begin
    if AImgY < 0 then
    begin
      FillChar(ADst[0], VW + 2, 0);
      Exit;
    end;
    Src := FRegion.ScanLine[AImgY];
    for J := 0 to VW + 1 do
      if (ColOf[J] >= 0) and (Src[ColOf[J]] <> 0) then
        ADst[J] := 1
      else
        ADst[J] := 0;
  end;

begin
  if (FRegion = nil) or (Target = nil) or (Zoom <= 0) then Exit;
  if Target.PixelFormat <> pf24bit then Exit;
  W := FRegion.Width;
  H := FRegion.Height;
  VW := Target.Width;
  VH := Target.Height;
  if (W <= 0) or (H <= 0) or (VW <= 0) or (VH <= 0) then Exit;

  SetLength(ColOf, VW + 2);
  for K := 0 to VW + 1 do
  begin
    IX := Floor((K - 1 + 0.5 - OffsetX) / Zoom);
    if (IX >= 0) and (IX < W) then
      ColOf[K] := IX
    else
      ColOf[K] := -1;
  end;

  SetLength(Prev, VW + 2);
  SetLength(Cur, VW + 2);
  SetLength(Next, VW + 2);
  SampleRow(ImgRowOf(-1), Prev);
  CurImgY := ImgRowOf(0);
  SampleRow(CurImgY, Cur);

  for SY := 0 to VH - 1 do
  begin
    // przy powiekszeniu kolejne wiersze ekranu to czesto ten sam wiersz obrazu
    NextImgY := ImgRowOf(SY + 1);
    if NextImgY = CurImgY then
      Move(Cur[0], Next[0], VW + 2)
    else
      SampleRow(NextImgY, Next);

    Line := Target.ScanLine[SY];
    for SX := 0 to VW - 1 do
    begin
      C := Cur[SX + 1];
      if (Prev[SX + 1] <> C) or (Next[SX + 1] <> C) or
         (Cur[SX] <> C) or (Cur[SX + 2] <> C) then
        if C <> 0 then
        begin
          Line[SX].rgbtBlue := 0;
          Line[SX].rgbtGreen := 0;
          Line[SX].rgbtRed := 0;
        end
        else
        begin
          Line[SX].rgbtBlue := 255;
          Line[SX].rgbtGreen := 255;
          Line[SX].rgbtRed := 255;
        end;
    end;

    Tmp := Prev;
    Prev := Cur;
    Cur := Next;
    Next := Tmp;
    CurImgY := NextImgY;
  end;
end;

// Widok Maska (quick mask): niebieskie polprzezroczyste krycie, przy wtapianiu
// zanikajace ku brzegom - to samo, co dostanie efekt. Liczone w skali ekranu
// (dluzszy bok do cOverlayMax), bo marsz mrowek odrysowuje obraz co 150 ms.
procedure TSelection.DrawMaskOverlay(Canvas: TCanvas; Zoom: Double;
  OffsetX, OffsetY, ImgW, ImgH: Integer);
const
  cOverlayMax = 1600;
  cOpacity = 130;       // krycie w srodku zaznaczenia (0..255)
var
  R: TRect;
  K, L, T, Rt, B, CX, CY: Double;
  RW, RH, OW, OH, X, Y, SY, A, DX, DY, RX, RY: Integer;
  Key: string;
  Map: TBytes;
  Cols: TArray<Integer>;
  P, RP: PByte;
  WasActive: Boolean;
  BF: TBlendFunction;
begin
  if (ImgW <= 0) or (ImgH <= 0) then Exit;
  R := EffectRect(ImgW, ImgH);
  RW := R.Right - R.Left + 1;
  RH := R.Bottom - R.Top + 1;
  if (RW <= 0) or (RH <= 0) then Exit;
  K := Min(Min(1.0, Zoom), cOverlayMax / Max(RW, RH));
  OW := Max(1, Round(RW * K));
  OH := Max(1, Round(RH * K));
  Key := Format('%g %g %g %g %d %d %d %d %d %d %d %d %d', [FX1, FY1, FX2, FY2,
    FFeather, Ord(FShape), FRegionVer, OW, OH, Ord(FMoveActive), FMoveDx,
    FMoveDy, ImgW]);
  if (FOverlay = nil) or (Key <> FOverlayKey) then
  begin
    FOverlayKey := Key;
    SetLength(Map, OW * OH);
    SetLength(Cols, OW);
    for X := 0 to OW - 1 do
      Cols[X] := Min(RW - 1, Trunc((X + 0.5) * RW / OW));
    L := GetLeft; T := GetTop; Rt := GetRight; B := GetBottom;
    // w trakcie przeciagania nowego zaznaczenia Active = False
    WasActive := FActive;
    FActive := True;
    try
      // Tylko kolumny podgladu (Cols), nie cala szerokosc zaznaczenia
      // (2026-12-15): przy przeciaganiu na zdjeciu 100 Mpx kazdy ruch myszy
      // liczyl do 12 000 pikseli na wiersz, z ktorych brany byl co kilkunasty.
      // Przynaleznosc piksela jak w RowMask (region z przesunieciem) i Contains.
      for Y := 0 to OH - 1 do
      begin
        SY := R.Top + Min(RH - 1, Trunc((Y + 0.5) * RH / OH));
        if FRegion <> nil then
        begin
          RY := SY;
          if FMoveActive then RY := SY - FMoveDy;
          if (RY < 0) or (RY >= FRegion.Height) then Continue;
          RP := FRegion.ScanLine[RY];
          for X := 0 to OW - 1 do
          begin
            RX := R.Left + Cols[X];
            if FMoveActive then RX := RX - FMoveDx;
            if (RX >= 0) and (RX < FRegion.Width) and (RP[RX] <> 0) then
              Map[Y * OW + X] := 255;
          end;
        end
        else if FShape = hsEllipse then
        begin
          for X := 0 to OW - 1 do
            if Contains(R.Left + Cols[X] + 0.5, SY + 0.5) then
              Map[Y * OW + X] := 255;
        end
        else
        begin
          // prostokat: jak Contains, bez wywolania na kazdy piksel
          CY := SY + 0.5;
          for X := 0 to OW - 1 do
          begin
            CX := R.Left + Cols[X] + 0.5;
            if (CX >= L) and (CX <= Rt) and (CY >= T) and (CY <= B) then
              Map[Y * OW + X] := 255;
          end;
        end;
      end;
    finally
      FActive := WasActive;
    end;
    if FFeather > 0 then
      BlurMap(Map, OW, OH, Round(FFeather * OW / RW));
    if FOverlay = nil then
    begin
      FOverlay := TBitmap.Create;
      FOverlay.PixelFormat := pf32bit;
    end;
    FOverlay.SetSize(OW, OH);
    for Y := 0 to OH - 1 do
    begin
      P := FOverlay.ScanLine[Y];
      for X := 0 to OW - 1 do
      begin
        // BGRA z kolorem przemnozonym przez alfe (wymog AlphaBlend)
        A := Map[Y * OW + X] * cOpacity div 255;
        P[X * 4] := A;
        P[X * 4 + 1] := A div 2;
        P[X * 4 + 2] := 0;
        P[X * 4 + 3] := A;
      end;
    end;
  end;
  BF.BlendOp := AC_SRC_OVER;
  BF.BlendFlags := 0;
  BF.SourceConstantAlpha := 255;
  BF.AlphaFormat := AC_SRC_ALPHA;
  DX := OffsetX + Round(R.Left * Zoom);
  DY := OffsetY + Round(R.Top * Zoom);
  Winapi.Windows.AlphaBlend(Canvas.Handle, DX, DY,
    OffsetX + Round((R.Right + 1) * Zoom) - DX,
    OffsetY + Round((R.Bottom + 1) * Zoom) - DY,
    FOverlay.Canvas.Handle, 0, 0, OW, OH, BF);
end;

procedure TSelection.Draw(Canvas: TCanvas; Zoom: Double;
  OffsetX, OffsetY: Integer; ShowHandles: Boolean;
  ImgW, ImgH: Integer; Target: TBitmap);
var
  L, T, R, B: Integer;
  vx, vy, vw, vh: Integer;

  procedure DrawHandles;
  var
    MidX, MidY: Integer;
  begin
    MidX := vx + vw div 2;
    MidY := vy + vh div 2;
    DrawHandle(Canvas, vx, vy, 8);       // TL
    DrawHandle(Canvas, MidX, vy, 8);     // TM
    DrawHandle(Canvas, vx + vw, vy, 8);  // TR
    DrawHandle(Canvas, vx, MidY, 8);     // ML
    DrawHandle(Canvas, vx + vw, MidY, 8);// MR
    DrawHandle(Canvas, vx, vy + vh, 8);  // BL
    DrawHandle(Canvas, MidX, vy + vh, 8);// BM
    DrawHandle(Canvas, vx + vw, vy + vh, 8);// BR
  end;

begin
  L := Round(GetLeft * Zoom);
  T := Round(GetTop * Zoom);
  R := Round(GetRight * Zoom);
  B := Round(GetBottom * Zoom);
  vx := OffsetX + L;
  vy := OffsetY + T;
  vw := R - L;
  vh := B - T;
  if (vw <= 0) or (vh <= 0) then Exit;

  // skalowany region nie jest jeszcze przeliczony - wtedy sam obrys
  if (FView = svMask) and not (FScaleActive and (FRegion <> nil)) then
    DrawMaskOverlay(Canvas, Zoom, OffsetX, OffsetY, ImgW, ImgH);

  // Lasso/różdżka: dowolny region.
  //  - lasso ze ścieżką: obrys (przerywana linia po ścieżce),
  //  - podczas przesuwania: obrys w nowym położeniu (podgląd),
  //  - różdżka (region z maski): solidny obrys regionu — bez ścieżki, więc
  //    bez marching ants. Krycie w widoku Maska: DrawMaskOverlay (wyżej).
  //  - podczas skalowania uchwytami: lasso = przeskalowana ścieżka, region
  //    bez ścieżki = ramka (piksele przeliczane dopiero przy puszczeniu).
  // Rodzaj z samego zaznaczenia (region istnieje), nie z listy kształtów.
  if FRegion <> nil then
  begin
    if FScaleActive then
    begin
      if Length(FRegionPts) >= 3 then
        MarchingAntsPolyline(Canvas, ScaledRegionPts, Zoom, OffsetX, OffsetY,
          FDashOffset, 0, 0)
      else
        MarchingAntsRect(Canvas, Rect(vx, vy, vx + vw, vy + vh), FDashOffset);
    end
    else if Length(FRegionPts) >= 3 then
    begin
      if not FMoveActive then
      begin
        MarchingAntsPolyline(Canvas, FRegionPts, Zoom, OffsetX, OffsetY,
          FDashOffset, 0, 0);
      end
      else
        MarchingAntsPolyline(Canvas, FRegionPts, Zoom, OffsetX, OffsetY,
          FDashOffset, FMoveDx, FMoveDy);
    end
    else
    begin
      // Różdżka: solidny obrys regionu.
      // Region bez sciezki w trakcie przesuwania (z maski ochronnej): sam
      // obrys przesuniety o delte - FRegion przesuwa sie dopiero przy puszczeniu.
      if FMoveActive then
        DrawRegionOutline(Target, Zoom, OffsetX + Round(FMoveDx * Zoom),
          OffsetY + Round(FMoveDy * Zoom))
      else
        DrawRegionOutline(Target, Zoom, OffsetX, OffsetY);
    end;
    if ShowHandles and not FMoveActive then
      DrawHandles;
    Exit;
  end;

  // marching ants
  if FShape = hsEllipse then
    MarchingAntsEllipse(Canvas, Rect(vx, vy, vx + vw, vy + vh), FDashOffset)
  else
    MarchingAntsRect(Canvas, Rect(vx, vy, vx + vw, vy + vh), FDashOffset);

  // handles
  if ShowHandles then
    DrawHandles;
end;

{ --- Crop --- }

function SelectionCrop(Bitmap: TBitmap; const Sel: TSelection): TBitmap;
var
  R: TRect;
  W, H: Integer;
  SrcRow, DstRow: PRGBTripleArray;
  Y: Integer;
begin
  Result := nil;
  if (Bitmap = nil) or (Sel = nil) or (not Sel.IsValid) then Exit;
  R := Sel.ClampedRect(Bitmap.Width, Bitmap.Height);
  W := R.Right - R.Left + 1;
  H := R.Bottom - R.Top + 1;
  if (W < 1) or (H < 1) then Exit;

  Result := TBitmap.Create;
  Result.PixelFormat := pf24bit;
  Result.SetSize(W, H);

  for Y := 0 to H - 1 do
  begin
    SrcRow := Bitmap.ScanLine[R.Top + Y];
    DstRow := Result.ScanLine[Y];
    Move(SrcRow[R.Left], DstRow[0], W * 3);
  end;
end;

end.
