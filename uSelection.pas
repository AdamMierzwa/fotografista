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
    hhMove,
    hhNode,      // wezel wielokata / lassa, indeks: HitNode
    hhSegment    // krawedz segmentu prostego, indeks: HitSegment, punkt: HitSegPt
  );

  THitShape = (
    hsRect,
    hsEllipse,
    hsLasso,
    hsWand,
    hsSmartLasso
  );

  // Tryb wyświetlania zaznaczenia: obrys (marching ants) albo podgląd jak
  // quick mask (wypełnienie kształtu). Tylko reprezentacja widoku - żadne
  // warstwy, maska danych pojawi się dopiero z narzędziami lasso/różdżka.
  TSelectionView = (
    svOutline,
    svMask
  );

  // Nowe zaznaczenie, dodawanie do obecnego albo odejmowanie od niego.
  TSelectionOp = (soNew, soAdd, soSub);

  // Rodzaj segmentu miedzy kolejnymi wezlami zaznaczenia.
  TSegmentKind = (
    skStraight,
    skFreehand,
    skSmart
  );

  // Pojedynczy segment sciezki: wezel poczatkowy, rodzaj i punkty posrednie.
  TPathSegment = record
    Anchor: TPoint;
    Kind: TSegmentKind;
    MidPts: TArray<TPoint>;
  end;

  // Kopia sasiednich segmentow na czas przeciagania wezla.
  TDragBackup = record
    PrevIdx: Integer;
    PrevSeg: TPathSegment;
    CurrSeg: TPathSegment;
  end;

  TSelection = class
  private
    FActive: Boolean;
    FShape: THitShape;             // ksztalt z listy - dla nastepnego zaznaczenia
    FActiveShape: THitShape;       // ksztalt obecnej ramki: hsRect albo hsEllipse
    FView: TSelectionView;
    FX1, FY1, FX2, FY2: Double;
    FDashOffset: Integer;
    FTimer: TTimer;
    FOnChanged: TNotifyEvent;
    FOnRepaintReq: TNotifyEvent;
    FOnCleared: TNotifyEvent;
    // 1 B/px: krycie 0..255; ksztalt (obrys, trafienie, maska 0/1) od 128
    FRegion: TBitmap;
    FSoftRegion: Boolean;          // w FRegion sa wartosci 1..254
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
    // Wezly (2026-12-20): sciezka FRegionPts edytowana przeciaganiem wierzcholkow.
    // Na razie czworokat z prostokata (Ctrl + narozny uchwyt). W trakcie
    // przeciagania zmienia sie tylko sciezka; FRegion przy CommitNodeDrag.
    FNodeEdit: Boolean;
    FNodeDrag: Boolean;
    FNodeIdx: Integer;
    FNodeSave: TPoint;
    FNodeGrabX, FNodeGrabY: Double;  // miejsce chwycenia (koord. obrazu)
    FNodeGrabZoom: Double;
    FNodeMoved: Boolean;             // przekroczony prog ruchu
    FHitNode: Integer;
    FSegments: TArray<TPathSegment>; // lista segmentow dla zaznaczen z wezlami
    FDragBackup: TDragBackup;        // kopia sasiednich segmentow podczas ruchu wezla
    FHitSegment: Integer;            // indeks segmentu trafionego w HitTest
    FHitSegPt: TPoint;               // punkt rzutu na krawedz z HitTest
    FSmartRange: Integer;            // promien pasa szukania krawedzi (5..40 px)
    procedure BoundsFromPts;
    procedure RebuildPtsFromSegments;
    function HitTestSegment(Px, Py: Double; Zoom: Double;
      out SegIdx: Integer; out HitPt: TPoint): Boolean;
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
    function GetHitSegmentKind: TSegmentKind;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Clear;
    procedure SetRect(X1, Y1, X2, Y2: Double);
    // przed przeciaganiem uchwytu
    procedure NoteResizeStart;
    // po SetRect / ResizeHandle: ramka wg Aspect, w granicach obrazu
    procedure KeepAspect(Handle: THitHandle; ImgW, ImgH: Integer);
    procedure KeepAspectRect(var X1, Y1, X2, Y2: Double; ImgW, ImgH: Integer);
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
    // Ustawia region ze sciezki segmentow i wlacza edycje wezlow.
    procedure SetRegionFromSegments(const Segs: TArray<TPathSegment>;
      ImgW, ImgH: Integer);
    procedure ClearRegion;
    function HasRegion: Boolean;
    // region z miekkim kryciem (Zaznacz kolor lub tony)
    function HasSoftRegion: Boolean;
    // przynaleznosc wiersza Y (kolumny X0..X1) do zaznaczenia: Dst[X - X0] = 1/0,
    // jak Contains(X + 0.5, Y + 0.5), ale wiersz regionu pobierany raz
    procedure RowMask(Y, X0, X1: Integer; Dst: PByte);
    procedure SetRegionFromSeed(Bitmap: TBitmap; X, Y, Tolerance: Integer);
    // region z maski 1 B/px (krycie 0..255), np. z maski ochronnej
    procedure SetRegionFromMask(const Mask: TBitmap);
    // dodanie / odjecie kawalka (soAdd, soSub); soNew = nowe zaznaczenie
    procedure CombineWithMask(const Mask: TBitmap; Op: TSelectionOp);
    procedure CombineWithRect(X1, Y1, X2, Y2: Double; Shape: THitShape;
      ImgW, ImgH: Integer; Op: TSelectionOp);
    procedure CombineWithPolygon(const Pts: TArray<TPoint>;
      ImgW, ImgH: Integer; Op: TSelectionOp);
    procedure CombineWithSeed(Bitmap: TBitmap; X, Y, Tolerance: Integer;
      Op: TSelectionOp);
    function ExtractComponentRects: TArray<TRect>;
    // prostokat, na ktory dziala efekt: zaznaczenie poszerzone o Feather
    function EffectRect(ImgW, ImgH: Integer): TRect;
    // krycie 0..255 dla prostokata R (krawedzie wlacznie), wiersz po wierszu;
    // Feather = 0 daje tylko 0 i 255, chyba ze HasSoftRegion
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
    // zaznaczenie z przesuwalnymi wezlami zamiast 8 uchwytow ramki
    function HasNodes: Boolean;
    // 4 wezly i 4 odcinki proste -> rogi TL, TR, BR, BL (Kadruj, Korekta
    // perspektywy); kolejnosc z polozenia, nie z kierunku rysowania
    function TryGetQuadPoints(out Pts: TArray<TPoint>): Boolean;
    // prostokat -> czworokat o 4 wezlach (TL, TR, BR, BL); False = nie prostokat
    function MakeQuad(ImgW, ImgH: Integer): Boolean;
    // indeks wezla czworokata dla naroznego uchwytu prostokata
    function CornerNode(Handle: THitHandle): Integer;
    // Px, Py = miejsce chwycenia; wezel rusza dopiero po 4 px ekranu, wiec
    // samo klikniecie go nie przestawia
    procedure BeginNodeDrag(Index: Integer; Px, Py, Zoom: Double);
    procedure PreviewNodeDrag(Nx, Ny: Double);
    procedure CommitNodeDrag(Bitmap: TBitmap = nil);
    procedure CancelNodeDrag;
    // Wstawia nowy wezel na odcinku prostym SegIdx; zwraca jego indeks lub -1.
    function InsertNodeOnSegment(SegIdx: Integer; const Pt: TPoint): Integer;
    // Usuwa wezel Index (zostaja co najmniej 3); sasiednie odcinki lacza sie
    // w jeden. Bitmap potrzebny do przeliczenia odcinka magnetycznego.
    function DeleteNode(Index: Integer; Bitmap: TBitmap = nil): Boolean;
    // Zamienia segment odreczny SegIdx na serie wezlow (RDP, dokladnosc EpsPx).
    function ConvertFreehandToNodes(SegIdx: Integer; EpsPx: Double;
      ImgW, ImgH: Integer): Boolean;
    procedure Draw(Canvas: TCanvas; Zoom: Double; OffsetX, OffsetY: Integer;
      ShowHandles: Boolean; ImgW: Integer = 0; ImgH: Integer = 0;
      Target: TBitmap = nil);
    property Active: Boolean read FActive write FActive;
    property Shape: THitShape read FShape write FShape;
    property ActiveShape: THitShape read FActiveShape write FActiveShape;
    property View: TSelectionView read FView write FView;
    property HitNode: Integer read FHitNode;
    property HitSegment: Integer read FHitSegment;
    property HitSegPt: TPoint read FHitSegPt;
    property HitSegmentKind: TSegmentKind read GetHitSegmentKind;
    property Feather: Integer read FFeather write FFeather;
    property SmartRange: Integer read FSmartRange write FSmartRange;
    property Aspect: Double read FAspect write FAspect;
    property X1: Double read FX1;
    property Y1: Double read FY1;
    property X2: Double read FX2;
    property Y2: Double read FY2;
    property W: Double read GetW;
    property H: Double read GetH;
    property OnChanged: TNotifyEvent read FOnChanged write FOnChanged;
    property OnRepaintReq: TNotifyEvent read FOnRepaintReq write FOnRepaintReq;
    property OnCleared: TNotifyEvent read FOnCleared write FOnCleared;
  end;

function SelectionCrop(Bitmap: TBitmap; const Sel: TSelection): TBitmap;

procedure MarchingAntsRect(Canvas: TCanvas; const R: TRect; Offset: Integer);
procedure MarchingAntsEllipse(Canvas: TCanvas; const R: TRect; Offset: Integer);

// Liczy najkrotsza droge po krawedziach obrazu (Dijkstra, Sobel RGB) w pasie BandRadius.
function ComputeSmartPath(Bitmap: TBitmap; const StartPt, EndPt: TPoint;
  BandRadius: Integer): TArray<TPoint>;
// Bok ramki na najblizszej granicy miedzy pikselami: ramka pokazuje dokladnie
// te piksele, ktore obejmie efekt. Floor(V + 0.5), nie Round (Round daje
// parzysta przy polowce - przesuwana ramka zmienialaby rozmiar o 1 px).
function SnapToPixelEdge(V: Double): Integer;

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

// Punkty sciezki to numery pikseli, a piksel skrajny tez nalezy do zaznaczenia.
// Obrys idzie wiec po zewnetrznej krawedzi: z prawej i na dole o 1 dalej niz
// numer piksela, z lewej i u gory rowno z nim - jak ramka prostokata. Strone
// wyznacza kierunek "na zewnatrz" z obu odcinkow przy punkcie; wzdluz osi, na
// ktorej punkt nie jest skrajny, zostaje srodek piksela.
function EdgePath(const Pts: array of TPoint): TArray<TPointF>;
var
  I, N, Next: Integer;
  Area, Len, Dx, Dy, Sx, Sy, PrevNx, PrevNy: Double;
  Nx, Ny: TArray<Double>;
begin
  N := Length(Pts);
  SetLength(Result, N);
  if N = 0 then Exit;
  SetLength(Nx, N);
  SetLength(Ny, N);
  Area := 0;
  for I := 0 to N - 1 do
  begin
    Next := (I + 1) mod N;
    Area := Area + 1.0 * Pts[I].X * Pts[Next].Y - 1.0 * Pts[Next].X * Pts[I].Y;
  end;
  // normalne odcinkow, skierowane na zewnatrz
  for I := 0 to N - 1 do
  begin
    Next := (I + 1) mod N;
    Dx := Pts[Next].X - Pts[I].X;
    Dy := Pts[Next].Y - Pts[I].Y;
    Len := Hypot(Dx, Dy);
    if (Len > 0) and (Area <> 0) then
    begin
      Nx[I] := Dy / Len * Sign(Area);
      Ny[I] := -Dx / Len * Sign(Area);
    end
    else
    begin
      Nx[I] := 0;
      Ny[I] := 0;
    end;
  end;
  // poprzedni odcinek o niezerowej dlugosci (punkt moze byc powtorzony)
  PrevNx := 0;
  PrevNy := 0;
  for I := 0 to N - 1 do
    if (Nx[I] <> 0) or (Ny[I] <> 0) then
    begin
      PrevNx := Nx[I];
      PrevNy := Ny[I];
    end;
  for I := 0 to N - 1 do
  begin
    if (Nx[I] = 0) and (Ny[I] = 0) then
    begin
      Sx := PrevNx;
      Sy := PrevNy;
    end
    else
    begin
      Sx := PrevNx + Nx[I];
      Sy := PrevNy + Ny[I];
      PrevNx := Nx[I];
      PrevNy := Ny[I];
    end;
    Len := Hypot(Sx, Sy);
    if Len > 1e-6 then
    begin
      Sx := Sx / Len;
      Sy := Sy / Len;
    end;
    Result[I].X := Pts[I].X + 0.5 + 0.5 * Max(-1.0, Min(1.0, 4 * Sx));
    Result[I].Y := Pts[I].Y + 0.5 + 0.5 * Max(-1.0, Min(1.0, 4 * Sy));
  end;
end;

procedure MarchingAntsPolyline
(Canvas: TCanvas; const Pts: array of TPoint;
  Zoom: Double; OffsetX, OffsetY, DashOffset, PtDx, PtDy: Integer);
var
  DashLen, N, I, J, K, Px, Py, PrevX, PrevY: Integer;
  EP: TArray<TPointF>;
  SP: TArray<TPoint>;
  SegLen, S: Double;
  On, InDash: Boolean;
  V: TRect;
begin
  N := Length(Pts);
  if N < 2 then Exit;
  DashLen := 6;
  V := AntsView(Canvas);

  EP := EdgePath(Pts);
  SetLength(SP, N + 1);
  for I := 0 to N - 1 do
  begin
    SP[I] := System.Types.Point(
      OffsetX + Round((EP[I].X + PtDx) * Zoom),
      OffsetY + Round((EP[I].Y + PtDy) * Zoom));
    // prawa i dolna krawedz: ostatni piksel ekranu w srodku zaznaczenia, jak
    // w MarchingAntsRect (inaczej linia przy brzegu zdjecia bylaby za obrazem)
    if EP[I].X - Pts[I].X > 0.5 then Dec(SP[I].X);
    if EP[I].Y - Pts[I].Y > 0.5 then Dec(SP[I].Y);
  end;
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

// Tworzy gleboka kopie tablicy segmentow (z kopia MidPts).
function CloneSegments(const Segs: TArray<TPathSegment>): TArray<TPathSegment>;
var
  I: Integer;
begin
  SetLength(Result, Length(Segs));
  for I := 0 to High(Segs) do
  begin
    Result[I].Anchor := Segs[I].Anchor;
    Result[I].Kind := Segs[I].Kind;
    Result[I].MidPts := Copy(Segs[I].MidPts);
  end;
end;

// Sklada plaska tablice punktow z listy segmentow.
function FlattenSegments(const Segs: TArray<TPathSegment>): TArray<TPoint>;
var
  I, J, Total, Pos: Integer;
begin
  Total := 0;
  for I := 0 to High(Segs) do
    Inc(Total, 1 + Length(Segs[I].MidPts));
  SetLength(Result, Total);
  Pos := 0;
  for I := 0 to High(Segs) do
  begin
    Result[Pos] := Segs[I].Anchor;
    Inc(Pos);
    for J := 0 to High(Segs[I].MidPts) do
    begin
      Result[Pos] := Segs[I].MidPts[J];
      Inc(Pos);
    end;
  end;
end;

// Przeksztalca punkty posrednie segmentu odrecznego przy zmianie jego koncow
// (przesuniecie, obrot i rownomierna skala bez znieksztalcania proporcji).
procedure TransformFreehandPts(const SrcPts: TArray<TPoint>;
  var DstPts: TArray<TPoint>; const OldA, OldB, NewA, NewB: TPoint);
var
  I: Integer;
  Vx, Vy, NVx, NVy, LenSq, Dx, Dy, U, W: Double;
begin
  SetLength(DstPts, Length(SrcPts));
  if Length(SrcPts) = 0 then Exit;
  Vx := OldB.X - OldA.X;
  Vy := OldB.Y - OldA.Y;
  LenSq := Vx * Vx + Vy * Vy;
  if LenSq < 1e-6 then
  begin
    for I := 0 to High(SrcPts) do
      DstPts[I] := Point(SrcPts[I].X + (NewA.X - OldA.X),
        SrcPts[I].Y + (NewA.Y - OldA.Y));
    Exit;
  end;
  NVx := NewB.X - NewA.X;
  NVy := NewB.Y - NewA.Y;
  for I := 0 to High(SrcPts) do
  begin
    Dx := SrcPts[I].X - OldA.X;
    Dy := SrcPts[I].Y - OldA.Y;
    U := (Dx * Vx + Dy * Vy) / LenSq;
    W := (Dx * Vy - Dy * Vx) / LenSq;
    DstPts[I].X := Round(NewA.X + U * NVx + W * NVy);
    DstPts[I].Y := Round(NewA.Y + U * NVy - W * NVx);
  end;
end;

// Zwraca kwadrat odleglosci punktu (Px, Py) od odcinka AB oraz punkt rzutu Proj.
function DistSqPointToSegment(Px, Py: Double; const A, B: TPoint;
  out Proj: TPoint): Double;
var
  Vx, Vy, LenSq, T, Rx, Ry: Double;
begin
  Vx := B.X - A.X;
  Vy := B.Y - A.Y;
  LenSq := Vx * Vx + Vy * Vy;
  if LenSq < 1e-6 then
  begin
    Proj := A;
    Result := Sqr(Px - A.X) + Sqr(Py - A.Y);
    Exit;
  end;
  T := EnsureRange(((Px - A.X) * Vx + (Py - A.Y) * Vy) / LenSq, 0.0, 1.0);
  Rx := A.X + T * Vx;
  Ry := A.Y + T * Vy;
  Proj := Point(Round(Rx), Round(Ry));
  Result := Sqr(Px - Rx) + Sqr(Py - Ry);
end;

// Rekurencyjny rdzen algorytmu Ramer-Douglas-Peucker oznaczajacy punkty do zachowania.
procedure RDPMark(const Pts: TArray<TPoint>; First, Last: Integer;
  EpsSq: Double; var Keep: TArray<Boolean>);
var
  I, MaxIdx: Integer;
  MaxD2, D2: Double;
  Dummy: TPoint;
begin
  if Last <= First + 1 then Exit;
  MaxD2 := -1.0;
  MaxIdx := First;
  for I := First + 1 to Last - 1 do
  begin
    D2 := DistSqPointToSegment(Pts[I].X, Pts[I].Y, Pts[First], Pts[Last], Dummy);
    if D2 > MaxD2 then
    begin
      MaxD2 := D2;
      MaxIdx := I;
    end;
  end;
  if MaxD2 > EpsSq then
  begin
    Keep[MaxIdx] := True;
    RDPMark(Pts, First, MaxIdx, EpsSq, Keep);
    RDPMark(Pts, MaxIdx, Last, EpsSq, Keep);
  end;
end;

type
  TRGBTripleRow = array[0..MaxInt div SizeOf(TRGBTriple) - 1] of TRGBTriple;
  PRGBTripleRow = ^TRGBTripleRow;

  THeapItem = record
    Idx: Integer;
    Dist: Single;
  end;

// Liczy najkrotsza droge po krawedziach obrazu (Dijkstra, Sobel max RGB)
// w pasie o promieniu BandRadius wokol odcinka [StartPt, EndPt].
function ComputeSmartPath(Bitmap: TBitmap; const StartPt, EndPt: TPoint;
  BandRadius: Integer): TArray<TPoint>;
const
  DX: array[0..7] of Integer = (-1, 0, 1, -1, 1, -1, 0, 1);
  DY: array[0..7] of Integer = (-1, -1, -1, 0, 0, 1, 1, 1);
  StepLen: array[0..7] of Single = (1.4142, 1.0, 1.4142, 1.0, 1.0, 1.4142, 1.0, 1.4142);
var
  MinX, MinY, MaxX, MaxY, RW, RH, I, X, Y, Cur, Nxt, NX, NY, Dir: Integer;
  StartIdx, EndIdx, HeapSize, Parent, Child, BestChild, Cnt: Integer;
  Grad, Dist: TArray<Single>;
  Prev: TArray<Integer>;
  Allowed: TArray<Byte>;
  Heap: TArray<THeapItem>;
  Rows: TArray<PRGBTripleRow>;
  MaxG, InvMaxG, Cost, NewDist: Single;
  Tmp: THeapItem;
  P, Dummy: TPoint;
  RadSq: Double;
  Gx, Gy, Gr, Gg, Gb, Gv: Integer;
  RevPath: TArray<TPoint>;

  procedure HeapPush(AIdx: Integer; ADist: Single);
  var
    Pos, Par: Integer;
  begin
    if HeapSize >= Length(Heap) then
      SetLength(Heap, Max(256, Length(Heap) * 2));
    Pos := HeapSize;
    Inc(HeapSize);
    Heap[Pos].Idx := AIdx;
    Heap[Pos].Dist := ADist;
    while Pos > 0 do
    begin
      Par := (Pos - 1) shr 1;
      if Heap[Par].Dist <= Heap[Pos].Dist then Break;
      Tmp := Heap[Par]; Heap[Par] := Heap[Pos]; Heap[Pos] := Tmp;
      Pos := Par;
    end;
  end;

begin
  Result := nil;
  if (Bitmap = nil) or (Bitmap.PixelFormat <> pf24bit) or
     (Bitmap.Width < 3) or (Bitmap.Height < 3) then Exit;
  if (StartPt.X = EndPt.X) and (StartPt.Y = EndPt.Y) then Exit;
  // Bezpiecznik plynnosci przy bardzo dlugim odcinku na skanach 100 Mpx
  if Hypot(EndPt.X - StartPt.X, EndPt.Y - StartPt.Y) > 1200 then Exit;
  BandRadius := EnsureRange(BandRadius, 5, 40);

  MinX := Max(1, Min(StartPt.X, EndPt.X) - BandRadius);
  MinY := Max(1, Min(StartPt.Y, EndPt.Y) - BandRadius);
  MaxX := Min(Bitmap.Width - 2, Max(StartPt.X, EndPt.X) + BandRadius);
  MaxY := Min(Bitmap.Height - 2, Max(StartPt.Y, EndPt.Y) + BandRadius);
  RW := MaxX - MinX + 1;
  RH := MaxY - MinY + 1;
  if (RW <= 0) or (RH <= 0) then Exit;

  SetLength(Allowed, RW * RH);
  SetLength(Grad, RW * RH);
  SetLength(Rows, Bitmap.Height);
  for Y := MinY - 1 to MaxY + 1 do
    Rows[Y] := Bitmap.ScanLine[Y];

  RadSq := Sqr(BandRadius);
  MaxG := 1.0;
  for Y := 0 to RH - 1 do
    for X := 0 to RW - 1 do
    begin
      P := Point(MinX + X, MinY + Y);
      if DistSqPointToSegment(P.X, P.Y, StartPt, EndPt, Dummy) > RadSq then
        Continue;
      Allowed[Y * RW + X] := 1;

      Gx := -Rows[P.Y-1][P.X-1].rgbtRed + Rows[P.Y-1][P.X+1].rgbtRed
            -2*Rows[P.Y][P.X-1].rgbtRed + 2*Rows[P.Y][P.X+1].rgbtRed
            -Rows[P.Y+1][P.X-1].rgbtRed + Rows[P.Y+1][P.X+1].rgbtRed;
      Gy := -Rows[P.Y-1][P.X-1].rgbtRed - 2*Rows[P.Y-1][P.X].rgbtRed - Rows[P.Y-1][P.X+1].rgbtRed
            +Rows[P.Y+1][P.X-1].rgbtRed + 2*Rows[P.Y+1][P.X].rgbtRed + Rows[P.Y+1][P.X+1].rgbtRed;
      Gr := Abs(Gx) + Abs(Gy);

      Gx := -Rows[P.Y-1][P.X-1].rgbtGreen + Rows[P.Y-1][P.X+1].rgbtGreen
            -2*Rows[P.Y][P.X-1].rgbtGreen + 2*Rows[P.Y][P.X+1].rgbtGreen
            -Rows[P.Y+1][P.X-1].rgbtGreen + Rows[P.Y+1][P.X+1].rgbtGreen;
      Gy := -Rows[P.Y-1][P.X-1].rgbtGreen - 2*Rows[P.Y-1][P.X].rgbtGreen - Rows[P.Y-1][P.X+1].rgbtGreen
            +Rows[P.Y+1][P.X-1].rgbtGreen + 2*Rows[P.Y+1][P.X].rgbtGreen + Rows[P.Y+1][P.X+1].rgbtGreen;
      Gg := Abs(Gx) + Abs(Gy);

      Gx := -Rows[P.Y-1][P.X-1].rgbtBlue + Rows[P.Y-1][P.X+1].rgbtBlue
            -2*Rows[P.Y][P.X-1].rgbtBlue + 2*Rows[P.Y][P.X+1].rgbtBlue
            -Rows[P.Y+1][P.X-1].rgbtBlue + Rows[P.Y+1][P.X+1].rgbtBlue;
      Gy := -Rows[P.Y-1][P.X-1].rgbtBlue - 2*Rows[P.Y-1][P.X].rgbtBlue - Rows[P.Y-1][P.X+1].rgbtBlue
            +Rows[P.Y+1][P.X-1].rgbtBlue + 2*Rows[P.Y+1][P.X].rgbtBlue + Rows[P.Y+1][P.X+1].rgbtBlue;
      Gb := Abs(Gx) + Abs(Gy);

      Gv := Max(Gr, Max(Gg, Gb));
      Grad[Y * RW + X] := Gv;
      if Gv > MaxG then MaxG := Gv;
    end;

  StartIdx := EnsureRange(StartPt.Y - MinY, 0, RH - 1) * RW +
    EnsureRange(StartPt.X - MinX, 0, RW - 1);
  EndIdx := EnsureRange(EndPt.Y - MinY, 0, RH - 1) * RW +
    EnsureRange(EndPt.X - MinX, 0, RW - 1);
  Allowed[StartIdx] := 1;
  Allowed[EndIdx] := 1;

  SetLength(Dist, RW * RH);
  SetLength(Prev, RW * RH);
  for I := 0 to RW * RH - 1 do
  begin
    Dist[I] := 1e30;
    Prev[I] := -1;
  end;

  InvMaxG := 0.92 / MaxG;
  Dist[StartIdx] := 0.0;
  HeapSize := 0;
  HeapPush(StartIdx, 0.0);

  while HeapSize > 0 do
  begin
    Cur := Heap[0].Idx;
    NewDist := Heap[0].Dist;
    Dec(HeapSize);
    if HeapSize > 0 then
    begin
      Heap[0] := Heap[HeapSize];
      Parent := 0;
      while True do
      begin
        Child := (Parent shl 1) + 1;
        if Child >= HeapSize then Break;
        BestChild := Child;
        if (Child + 1 < HeapSize) and (Heap[Child + 1].Dist < Heap[Child].Dist) then
          BestChild := Child + 1;
        if Heap[Parent].Dist <= Heap[BestChild].Dist then Break;
        Tmp := Heap[Parent]; Heap[Parent] := Heap[BestChild]; Heap[BestChild] := Tmp;
        Parent := BestChild;
      end;
    end;

    if Cur = EndIdx then Break;
    if NewDist > Dist[Cur] then Continue;

    X := Cur mod RW;
    Y := Cur div RW;
    for Dir := 0 to 7 do
    begin
      NX := X + DX[Dir];
      NY := Y + DY[Dir];
      if (NX < 0) or (NX >= RW) or (NY < 0) or (NY >= RH) then Continue;
      Nxt := NY * RW + NX;
      if Allowed[Nxt] = 0 then Continue;
      Cost := StepLen[Dir] * (1.0 - Grad[Nxt] * InvMaxG);
      if NewDist + Cost < Dist[Nxt] then
      begin
        Dist[Nxt] := NewDist + Cost;
        Prev[Nxt] := Cur;
        HeapPush(Nxt, Dist[Nxt]);
      end;
    end;
  end;

  if Prev[EndIdx] < 0 then Exit;
  Cnt := 0;
  Cur := Prev[EndIdx];
  while (Cur >= 0) and (Cur <> StartIdx) do
  begin
    if Cnt >= Length(RevPath) then
      SetLength(RevPath, Max(64, Length(RevPath) * 2));
    RevPath[Cnt] := Point(MinX + (Cur mod RW), MinY + (Cur div RW));
    Inc(Cnt);
    Cur := Prev[Cur];
  end;
  SetLength(Result, Cnt);
  for I := 0 to Cnt - 1 do
    Result[I] := RevPath[Cnt - 1 - I];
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
  FActiveShape := hsRect;
  FView := svOutline;
  FSmartRange := 15;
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
  if Assigned(FOnCleared) then FOnCleared(Self);
end;

function SnapToPixelEdge(V: Double): Integer;
begin
  Result := Floor(V + 0.5);
end;

procedure TSelection.SetRect(X1, Y1, X2, Y2: Double);
begin
  FX1 := SnapToPixelEdge(X1); FY1 := SnapToPixelEdge(Y1);
  FX2 := SnapToPixelEdge(X2); FY2 := SnapToPixelEdge(Y2);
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

// KeepAspect dla ramki rysowanego kawalka (naroznik X1, Y1 stoi).
procedure TSelection.KeepAspectRect(var X1, Y1, X2, Y2: Double; ImgW, ImgH: Integer);
var
  A, Ratio, Len: Double;
  AX, AY, SX, SY, NW, NH: Integer;
begin
  A := AspectValue(ImgW, ImgH);
  if A = 0 then Exit;
  AX := EnsureRange(Round(X1), 0, ImgW);
  AY := EnsureRange(Round(Y1), 0, ImgH);
  if X2 >= AX then SX := 1 else SX := -1;
  if Y2 >= AY then SY := 1 else SY := -1;
  if (FAspect < 0) or (Abs(X2 - AX) >= Abs(Y2 - AY)) then Ratio := A
  else Ratio := 1 / A;
  Len := Max(Abs(X2 - AX), Abs(Y2 - AY) * Ratio);
  if SX > 0 then Len := Min(Len, 1.0 * (ImgW - AX))
  else Len := Min(Len, 1.0 * AX);
  if SY > 0 then Len := Min(Len, (ImgH - AY) * Ratio)
  else Len := Min(Len, AY * Ratio);
  NW := Round(Len);
  NH := Round(NW / Ratio);
  X1 := AX;
  Y1 := AY;
  X2 := AX + SX * NW;
  Y2 := AY + SY * NH;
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

// Sprawdza trafienie w krawedz segmentu prostego lub odrecznego (prog 5 px ekranu).
function TSelection.HitTestSegment(Px, Py: Double; Zoom: Double;
  out SegIdx: Integer; out HitPt: TPoint): Boolean;
var
  I, J, N, K, Next: Integer;
  BestSq, D2, Vx, Vy, LenSq, U: Double;
  Pts: TArray<TPoint>;
  EP: TArray<TPointF>;
begin
  Result := False;
  SegIdx := -1;
  HitPt := Point(0, 0);
  N := Length(FSegments);
  if not HasNodes or (N < 1) then Exit;
  BestSq := Sqr(5.0 / Max(Zoom, 0.01));
  // odleglosc od narysowanego obrysu (EdgePath), a punkt nowego wezla w tym
  // samym miejscu odcinka, ale na sciezce pikseli
  Pts := FlattenSegments(FSegments);
  EP := EdgePath(Pts);
  K := 0;
  for I := 0 to N - 1 do
    for J := 0 to Length(FSegments[I].MidPts) do
    begin
      Next := (K + 1) mod Length(Pts);
      Vx := EP[Next].X - EP[K].X;
      Vy := EP[Next].Y - EP[K].Y;
      LenSq := Vx * Vx + Vy * Vy;
      U := 0;
      if LenSq > 1e-6 then
        U := Max(0.0, Min(1.0,
          ((Px - EP[K].X) * Vx + (Py - EP[K].Y) * Vy) / LenSq));
      D2 := Sqr(Px - EP[K].X - U * Vx) + Sqr(Py - EP[K].Y - U * Vy);
      if D2 <= BestSq then
      begin
        BestSq := D2;
        SegIdx := I;
        HitPt := Point(
          Round(Pts[K].X + U * (Pts[Next].X - Pts[K].X)),
          Round(Pts[K].Y + U * (Pts[Next].Y - Pts[K].Y)));
        Result := True;
      end;
      Inc(K);
    end;
end;

function TSelection.HitTest(Px, Py: Double; Zoom: Double): THitHandle;
var
  L, T, R, B, MidX, MidY: Double;
  Thr: Double;
  I, Pos: Integer;
  EP: TArray<TPointF>;
begin
  Result := hhNone;
  if not FActive then Exit;
  L := GetLeft; T := GetTop;
  R := GetRight; B := GetBottom;
  MidX := (L + R) / 2;
  MidY := (T + B) / 2;
  Thr := 6.0 / Zoom;

  // wielokat / lasso z wezlami: wezly -> krawedz prosta -> wnetrze
  if HasNodes then
  begin
    // wezly tam, gdzie sa narysowane (DrawNodes)
    EP := EdgePath(FlattenSegments(FSegments));
    Pos := 0;
    for I := 0 to High(FSegments) do
    begin
      if (Abs(Px - EP[Pos].X) <= Thr) and (Abs(Py - EP[Pos].Y) <= Thr) then
      begin
        FHitNode := I;
        Exit(hhNode);
      end;
      Inc(Pos, 1 + Length(FSegments[I].MidPts));
    end;
    if HitTestSegment(Px, Py, Zoom, FHitSegment, FHitSegPt) then
      Exit(hhSegment);
    if Contains(Px, Py) then Exit(hhMove);
    Exit;
  end;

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
  if (FRegion <> nil) or (FActiveShape = hsEllipse) then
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
    hhNode: Result := crHandPoint;
    hhSegment: Result := crCross;
  else
    Result := crDefault;
  end;
end;

procedure TSelection.SetSizeKeepTopLeft(W, H: Double; ImgW, ImgH: Integer);
begin
  if FX1 < 0 then FX1 := SnapToPixelEdge(Max(0.0, (ImgW - W) / 2.0));
  if FY1 < 0 then FY1 := SnapToPixelEdge(Max(0.0, (ImgH - H) / 2.0));
  FX2 := SnapToPixelEdge(FX1 + W); FY2 := SnapToPixelEdge(FY1 + H);
  FActive := True;
  FTimer.Enabled := True;
end;

procedure TSelection.SetSizeCentered(W, H: Double; ImgW, ImgH: Integer);
begin
  if FShape in [hsRect, hsEllipse] then
    FActiveShape := FShape
  else
    FActiveShape := hsRect;
  FX1 := SnapToPixelEdge(Max(0.0, (ImgW - W) / 2.0));
  FY1 := SnapToPixelEdge(Max(0.0, (ImgH - H) / 2.0));
  FX2 := SnapToPixelEdge(FX1 + W); FY2 := SnapToPixelEdge(FY1 + H);
  FActive := True;
  FTimer.Enabled := True;
end;

procedure TSelection.ResizeHandle(Handle: THitHandle; Nx, Ny: Double; Shift: TShiftState);
var
  L, T, R, B: Double;
begin
  L := GetLeft; T := GetTop;
  R := GetRight; B := GetBottom;
  Nx := SnapToPixelEdge(Nx);
  Ny := SnapToPixelEdge(Ny);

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
  if FActiveShape = hsEllipse then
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
  SetLength(FSegments, 0);
  FHitSegment := -1;
  FNodeEdit := False;
  FNodeDrag := False;
  FSoftRegion := False;
  Inc(FRegionVer);
end;

function TSelection.HasRegion: Boolean;
begin
  Result := FRegion <> nil;
end;

function TSelection.HasSoftRegion: Boolean;
begin
  Result := (FRegion <> nil) and FSoftRegion;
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
  // prog 128 = widoczny obrys; maska twarda ma tylko 0 i 255
  Result := PByte(FRegion.ScanLine[Y])[X] >= 128;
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
      if (RX >= 0) and (RX < FRegion.Width) and (Row[RX] >= 128) then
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
  Segs: TArray<TPathSegment>;
  I, J, ImgW, ImgH: Integer;
  Keep: Boolean;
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
  Keep := FNodeEdit;
  if Length(FSegments) > 0 then
  begin
    Segs := CloneSegments(FSegments);
    for I := 0 to High(Segs) do
    begin
      Inc(Segs[I].Anchor.X, FMoveDx);
      Inc(Segs[I].Anchor.Y, FMoveDy);
      for J := 0 to High(Segs[I].MidPts) do
      begin
        Inc(Segs[I].MidPts[J].X, FMoveDx);
        Inc(Segs[I].MidPts[J].Y, FMoveDy);
      end;
    end;
    FMoveDx := 0;
    FMoveDy := 0;
    SetRegionFromSegments(Segs, ImgW, ImgH);
    FNodeEdit := Keep and FActive and (Length(FSegments) > 0);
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
  FNodeEdit := Keep and FActive;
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
  Nx := SnapToPixelEdge(Nx);
  Ny := SnapToPixelEdge(Ny);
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
  // region bez sciezki: najblizszy sasiad, krycie przepisane bez zmian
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
          DstRow[X] := SrcRow[SX];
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

{ --- Wezly (czworokat z prostokata, 2026-12-20) --- }

function TSelection.HasNodes: Boolean;
begin
  Result := FNodeEdit and (FRegion <> nil) and (Length(FSegments) >= 1) and
    (Length(FRegionPts) >= 3);
end;

// Gorna para = dwa wezly o najmniejszym Y, w niej lewy/prawy po X; tak samo
// dolna. Czworokat narysowany lassem w odwrotnej kolejnosci nie obraca wtedy
// obrazu do gory nogami ani w lustrze.
function TSelection.TryGetQuadPoints(out Pts: TArray<TPoint>): Boolean;
var
  I, J, N, Prv, Nxt: Integer;
  P: TPoint;
  Cr, Len: Double;
  Removed: Boolean;
begin
  Pts := nil;
  Result := False;
  N := Length(FSegments);
  if not HasNodes or (N < 4) then Exit;
  for I := 0 to N - 1 do
    if FSegments[I].Kind <> skStraight then Exit;
  SetLength(Pts, N);
  for I := 0 to N - 1 do
    Pts[I] := FSegments[I].Anchor;
  // Klikniecie w krawedz zamiast w wezel wstawia nowy wezel na prostej:
  // wezly lezace na odcinku miedzy sasiadami (do 2 px) nie sa rogami.
  repeat
    Removed := False;
    N := Length(Pts);
    if N <= 4 then Break;
    for I := 0 to N - 1 do
    begin
      Prv := (I - 1 + N) mod N;
      Nxt := (I + 1) mod N;
      Len := Sqrt(Sqr(Pts[Nxt].X - Pts[Prv].X) + Sqr(Pts[Nxt].Y - Pts[Prv].Y));
      Cr := (Pts[Nxt].X - Pts[Prv].X) * (Pts[I].Y - Pts[Prv].Y)
          - (Pts[Nxt].Y - Pts[Prv].Y) * (Pts[I].X - Pts[Prv].X);
      if (Len < 1) or (Abs(Cr) <= 2 * Len) then
      begin
        Delete(Pts, I, 1);
        Removed := True;
        Break;
      end;
    end;
  until not Removed;
  if Length(Pts) <> 4 then
  begin
    Pts := nil;
    Exit;
  end;
  // po Y, przy rownym Y po X
  for I := 1 to 3 do
  begin
    P := Pts[I];
    J := I - 1;
    while (J >= 0) and ((Pts[J].Y > P.Y) or
      ((Pts[J].Y = P.Y) and (Pts[J].X > P.X))) do
    begin
      Pts[J + 1] := Pts[J];
      Dec(J);
    end;
    Pts[J + 1] := P;
  end;
  // [0] [1] = gora (lewy, prawy); [2] [3] = dol -> BR, BL
  if Pts[0].X > Pts[1].X then
  begin
    P := Pts[0]; Pts[0] := Pts[1]; Pts[1] := P;
  end;
  if Pts[2].X < Pts[3].X then
  begin
    P := Pts[2]; Pts[2] := Pts[3]; Pts[3] := P;
  end;
  Result := True;
end;

// Sklada FRegionPts z FSegments i przelicza ramke FX1..FY2.
procedure TSelection.RebuildPtsFromSegments;
begin
  FRegionPts := FlattenSegments(FSegments);
  BoundsFromPts;
end;

// Rasteryzuje sciezke z segmentow, zapisuje FSegments i wlacza edycje wezlow.
procedure TSelection.SetRegionFromSegments(const Segs: TArray<TPathSegment>;
  ImgW, ImgH: Integer);
var
  Pts: TArray<TPoint>;
begin
  Pts := FlattenSegments(Segs);
  SetRegionFromPolygon(Pts, ImgW, ImgH);
  if FActive and (Length(Segs) >= 1) then
  begin
    FSegments := CloneSegments(Segs);
    FNodeEdit := True;
  end;
end;

// Wierzcholki na srodkach skrajnych pikseli prostokata (Right / Bottom to
// krawedz za ostatnim pikselem) - wypelniony wielokat GDI daje wtedy
// dokladnie te same piksele co prostokat.
function TSelection.MakeQuad(ImgW, ImgH: Integer): Boolean;
var
  Segs: TArray<TPathSegment>;
  L, T, R, B: Integer;
begin
  Result := False;
  if not IsValid or (FRegion <> nil) or (FActiveShape <> hsRect) then Exit;
  L := Round(GetLeft);
  T := Round(GetTop);
  R := Round(GetRight) - 1;
  B := Round(GetBottom) - 1;
  if (R <= L) or (B <= T) then Exit;
  SetLength(Segs, 4);
  Segs[0].Anchor := Point(L, T); Segs[0].Kind := skStraight; Segs[0].MidPts := nil;
  Segs[1].Anchor := Point(R, T); Segs[1].Kind := skStraight; Segs[1].MidPts := nil;
  Segs[2].Anchor := Point(R, B); Segs[2].Kind := skStraight; Segs[2].MidPts := nil;
  Segs[3].Anchor := Point(L, B); Segs[3].Kind := skStraight; Segs[3].MidPts := nil;
  SetRegionFromSegments(Segs, ImgW, ImgH);
  Result := HasNodes;
end;

function TSelection.CornerNode(Handle: THitHandle): Integer;
begin
  case Handle of
    hhTL: Result := 0;
    hhTR: Result := 1;
    hhBR: Result := 2;
    hhBL: Result := 3;
  else
    Result := -1;
  end;
end;

procedure TSelection.BoundsFromPts;
var
  I: Integer;
begin
  if Length(FRegionPts) = 0 then Exit;
  FX1 := FRegionPts[0].X; FX2 := FX1;
  FY1 := FRegionPts[0].Y; FY2 := FY1;
  for I := 1 to High(FRegionPts) do
  begin
    FX1 := Min(FX1, 1.0 * FRegionPts[I].X);
    FX2 := Max(FX2, 1.0 * FRegionPts[I].X);
    FY1 := Min(FY1, 1.0 * FRegionPts[I].Y);
    FY2 := Max(FY2, 1.0 * FRegionPts[I].Y);
  end;
  FX2 := FX2 + 1;
  FY2 := FY2 + 1;
end;

procedure TSelection.BeginNodeDrag(Index: Integer; Px, Py, Zoom: Double);
var
  N: Integer;
begin
  N := Length(FSegments);
  if not HasNodes or (Index < 0) or (Index >= N) then Exit;
  FNodeIdx := Index;
  FNodeSave := FSegments[Index].Anchor;
  FNodeGrabX := Px;
  FNodeGrabY := Py;
  FNodeGrabZoom := Zoom;
  FNodeMoved := False;
  FDragBackup.PrevIdx := (Index - 1 + N) mod N;
  FDragBackup.PrevSeg.Anchor := FSegments[FDragBackup.PrevIdx].Anchor;
  FDragBackup.PrevSeg.Kind := FSegments[FDragBackup.PrevIdx].Kind;
  FDragBackup.PrevSeg.MidPts := Copy(FSegments[FDragBackup.PrevIdx].MidPts);
  FDragBackup.CurrSeg.Anchor := FSegments[Index].Anchor;
  FDragBackup.CurrSeg.Kind := FSegments[Index].Kind;
  FDragBackup.CurrSeg.MidPts := Copy(FSegments[Index].MidPts);
  // ramka z rasteryzacji - wraca, gdy wezel zostanie na miejscu
  FMoveBaseX1 := FX1; FMoveBaseY1 := FY1;
  FMoveBaseX2 := FX2; FMoveBaseY2 := FY2;
  FNodeDrag := True;
end;

procedure TSelection.PreviewNodeDrag(Nx, Ny: Double);
var
  N, PrevIdx, NextIdx: Integer;
  NewPt: TPoint;
begin
  if not FNodeDrag then Exit;
  N := Length(FSegments);
  if (FNodeIdx < 0) or (FNodeIdx >= N) then Exit;
  if not FNodeMoved then
  begin
    if Hypot(Nx - FNodeGrabX, Ny - FNodeGrabY) * FNodeGrabZoom < 4 then Exit;
    FNodeMoved := True;
  end;
  // przesuniecie od miejsca chwycenia - wezel nie skacze pod kursor
  NewPt := Point(FNodeSave.X + Round(Nx - FNodeGrabX),
    FNodeSave.Y + Round(Ny - FNodeGrabY));
  PrevIdx := FDragBackup.PrevIdx;
  NextIdx := (FNodeIdx + 1) mod N;
  FSegments[FNodeIdx].Anchor := NewPt;

  if N = 1 then
  begin
    RebuildPtsFromSegments;
    Exit;
  end;

  if FSegments[PrevIdx].Kind in [skFreehand, skSmart] then
    TransformFreehandPts(FDragBackup.PrevSeg.MidPts, FSegments[PrevIdx].MidPts,
      FDragBackup.PrevSeg.Anchor, FDragBackup.CurrSeg.Anchor,
      FSegments[PrevIdx].Anchor, NewPt);

  if FSegments[FNodeIdx].Kind in [skFreehand, skSmart] then
    TransformFreehandPts(FDragBackup.CurrSeg.MidPts, FSegments[FNodeIdx].MidPts,
      FDragBackup.CurrSeg.Anchor, FSegments[NextIdx].Anchor,
      NewPt, FSegments[NextIdx].Anchor);

  RebuildPtsFromSegments;
end;

procedure TSelection.CommitNodeDrag(Bitmap: TBitmap = nil);
var
  Segs: TArray<TPathSegment>;
  ImgW, ImgH, N, PrevIdx, NextIdx: Integer;
begin
  if not FNodeDrag then Exit;
  FNodeDrag := False;
  if (FSegments[FNodeIdx].Anchor.X = FNodeSave.X) and
     (FSegments[FNodeIdx].Anchor.Y = FNodeSave.Y) then
  begin
    FX1 := FMoveBaseX1; FY1 := FMoveBaseY1;
    FX2 := FMoveBaseX2; FY2 := FMoveBaseY2;
    Exit;
  end;
  ImgW := FRegion.Width;
  ImgH := FRegion.Height;
  Segs := CloneSegments(FSegments);

  // Przeliczenie sasiednich segmentow skSmart po krawedziach obrazu
  N := Length(Segs);
  if (Bitmap <> nil) and (N >= 2) then
  begin
    PrevIdx := (FNodeIdx - 1 + N) mod N;
    NextIdx := (FNodeIdx + 1) mod N;
    if Segs[PrevIdx].Kind = skSmart then
      Segs[PrevIdx].MidPts := ComputeSmartPath(Bitmap,
        Segs[PrevIdx].Anchor, Segs[FNodeIdx].Anchor, FSmartRange);
    if Segs[FNodeIdx].Kind = skSmart then
      Segs[FNodeIdx].MidPts := ComputeSmartPath(Bitmap,
        Segs[FNodeIdx].Anchor, Segs[NextIdx].Anchor, FSmartRange);
  end;

  SetRegionFromSegments(Segs, ImgW, ImgH);
  // wezel przeciagniety tak, ze nic nie zostalo: poprzedni ksztalt
  if not FActive then
  begin
    Segs[FDragBackup.PrevIdx].Anchor := FDragBackup.PrevSeg.Anchor;
    Segs[FDragBackup.PrevIdx].Kind := FDragBackup.PrevSeg.Kind;
    Segs[FDragBackup.PrevIdx].MidPts := Copy(FDragBackup.PrevSeg.MidPts);
    Segs[FNodeIdx].Anchor := FDragBackup.CurrSeg.Anchor;
    Segs[FNodeIdx].Kind := FDragBackup.CurrSeg.Kind;
    Segs[FNodeIdx].MidPts := Copy(FDragBackup.CurrSeg.MidPts);
    SetRegionFromSegments(Segs, ImgW, ImgH);
  end;
end;

procedure TSelection.CancelNodeDrag;
begin
  if not FNodeDrag then Exit;
  FNodeDrag := False;
  FSegments[FDragBackup.PrevIdx].Anchor := FDragBackup.PrevSeg.Anchor;
  FSegments[FDragBackup.PrevIdx].Kind := FDragBackup.PrevSeg.Kind;
  FSegments[FDragBackup.PrevIdx].MidPts := Copy(FDragBackup.PrevSeg.MidPts);
  FSegments[FNodeIdx].Anchor := FDragBackup.CurrSeg.Anchor;
  FSegments[FNodeIdx].Kind := FDragBackup.CurrSeg.Kind;
  FSegments[FNodeIdx].MidPts := Copy(FDragBackup.CurrSeg.MidPts);
  RebuildPtsFromSegments;
  FX1 := FMoveBaseX1; FY1 := FMoveBaseY1;
  FX2 := FMoveBaseX2; FY2 := FMoveBaseY2;
end;

// Odcinek do usuwanego wezla i odcinek od niego staja sie jednym: oba proste
// -> prosty; ktorys magnetyczny -> magnetyczny, przeliczony po krawedziach;
// inaczej odreczny z punktami obu (ksztalt zostaje, znika tylko wezel).
function TSelection.DeleteNode(Index: Integer; Bitmap: TBitmap = nil): Boolean;
var
  Segs, Old: TArray<TPathSegment>;
  N, PrevIdx, I, J: Integer;
  ImgW, ImgH: Integer;
  Merged: TPathSegment;
begin
  Result := False;
  N := Length(FSegments);
  if not HasNodes or FNodeDrag or (N <= 3) or (Index < 0) or (Index >= N) then
    Exit;
  ImgW := FRegion.Width;
  ImgH := FRegion.Height;
  PrevIdx := (Index - 1 + N) mod N;
  Old := CloneSegments(FSegments);

  Merged.Anchor := FSegments[PrevIdx].Anchor;
  if (FSegments[PrevIdx].Kind = skStraight) and
     (FSegments[Index].Kind = skStraight) then
  begin
    Merged.Kind := skStraight;
    Merged.MidPts := nil;
  end
  else if ((FSegments[PrevIdx].Kind = skSmart) or
           (FSegments[Index].Kind = skSmart)) and (Bitmap <> nil) then
  begin
    Merged.Kind := skSmart;
    Merged.MidPts := ComputeSmartPath(Bitmap, FSegments[PrevIdx].Anchor,
      FSegments[(Index + 1) mod N].Anchor, FSmartRange);
  end
  else
  begin
    Merged.Kind := skFreehand;
    Merged.MidPts := Copy(FSegments[PrevIdx].MidPts);
    J := Length(Merged.MidPts);
    SetLength(Merged.MidPts, J + 1 + Length(FSegments[Index].MidPts));
    Merged.MidPts[J] := FSegments[Index].Anchor;
    for I := 0 to High(FSegments[Index].MidPts) do
      Merged.MidPts[J + 1 + I] := FSegments[Index].MidPts[I];
  end;

  SetLength(Segs, 0);
  for I := 0 to N - 1 do
    if I = PrevIdx then
    begin
      SetLength(Segs, Length(Segs) + 1);
      Segs[High(Segs)] := Merged;
    end
    else if I <> Index then
    begin
      SetLength(Segs, Length(Segs) + 1);
      Segs[High(Segs)].Anchor := FSegments[I].Anchor;
      Segs[High(Segs)].Kind := FSegments[I].Kind;
      Segs[High(Segs)].MidPts := Copy(FSegments[I].MidPts);
    end;

  SetRegionFromSegments(Segs, ImgW, ImgH);
  // nic by nie zostalo (np. trojkat w linie): poprzedni ksztalt
  if not FActive then
  begin
    SetRegionFromSegments(Old, ImgW, ImgH);
    Exit;
  end;
  Result := True;
end;

// Wstawia nowy wezel na odcinku prostym SegIdx bez ponownej rasteryzacji maski.
function TSelection.InsertNodeOnSegment(SegIdx: Integer;
  const Pt: TPoint): Integer;
var
  I, N, SplitIdx, OldLen: Integer;
  BestD2, D2: Double;
  OldMid: TArray<TPoint>;
begin
  Result := -1;
  N := Length(FSegments);
  if not HasNodes or (SegIdx < 0) or (SegIdx >= N) then Exit;
  if not (FSegments[SegIdx].Kind in [skStraight, skSmart]) then Exit;

  SetLength(FSegments, N + 1);
  for I := N downto SegIdx + 2 do
    FSegments[I] := FSegments[I - 1];

  if FSegments[SegIdx].Kind = skSmart then
  begin
    OldMid := FSegments[SegIdx].MidPts;
    OldLen := Length(OldMid);
    SplitIdx := 0;
    BestD2 := 1e30;
    for I := 0 to OldLen - 1 do
    begin
      D2 := Sqr(OldMid[I].X - Pt.X) + Sqr(OldMid[I].Y - Pt.Y);
      if D2 < BestD2 then
      begin
        BestD2 := D2;
        SplitIdx := I;
      end;
    end;
    FSegments[SegIdx].MidPts := Copy(OldMid, 0, SplitIdx);
    FSegments[SegIdx + 1].Anchor := Pt;
    FSegments[SegIdx + 1].Kind := skSmart;
    if SplitIdx + 1 < OldLen then
      FSegments[SegIdx + 1].MidPts := Copy(OldMid, SplitIdx + 1, OldLen - SplitIdx - 1)
    else
      FSegments[SegIdx + 1].MidPts := nil;
  end
  else
  begin
    FSegments[SegIdx + 1].Anchor := Pt;
    FSegments[SegIdx + 1].Kind := skStraight;
    FSegments[SegIdx + 1].MidPts := nil;
  end;

  RebuildPtsFromSegments;
  Result := SegIdx + 1;
end;

// Zwraca rodzaj segmentu trafionego w ostatnim HitTest.
function TSelection.GetHitSegmentKind: TSegmentKind;
begin
  if (FHitSegment >= 0) and (FHitSegment < Length(FSegments)) then
    Result := FSegments[FHitSegment].Kind
  else
    Result := skStraight;
end;

// Zamienia segment odreczny SegIdx na serie prostych segmentow (RDP, EpsPx).
function TSelection.ConvertFreehandToNodes(SegIdx: Integer; EpsPx: Double;
  ImgW, ImgH: Integer): Boolean;
var
  N, I, K, NewCount: Integer;
  Chain: TArray<TPoint>;
  Keep: TArray<Boolean>;
  OldSegs, NewSegs: TArray<TPathSegment>;
begin
  Result := False;
  N := Length(FSegments);
  if not HasNodes or (SegIdx < 0) or (SegIdx >= N) then Exit;
  if FSegments[SegIdx].Kind <> skFreehand then Exit;

  // Pelna lamana: Anchor -> MidPts -> nastepny Anchor
  SetLength(Chain, Length(FSegments[SegIdx].MidPts) + 2);
  Chain[0] := FSegments[SegIdx].Anchor;
  for I := 0 to High(FSegments[SegIdx].MidPts) do
    Chain[I + 1] := FSegments[SegIdx].MidPts[I];
  Chain[High(Chain)] := FSegments[(SegIdx + 1) mod N].Anchor;

  SetLength(Keep, Length(Chain));
  Keep[0] := True;
  Keep[High(Chain)] := True;
  RDPMark(Chain, 0, High(Chain), Sqr(EpsPx), Keep);

  NewCount := 0;
  for I := 0 to High(Chain) - 1 do
    if Keep[I] then Inc(NewCount);

  OldSegs := CloneSegments(FSegments);
  SetLength(NewSegs, N - 1 + NewCount);
  K := 0;
  for I := 0 to SegIdx - 1 do
  begin
    NewSegs[K] := OldSegs[I];
    Inc(K);
  end;
  for I := 0 to High(Chain) - 1 do
    if Keep[I] then
    begin
      NewSegs[K].Anchor := Chain[I];
      NewSegs[K].Kind := skStraight;
      NewSegs[K].MidPts := nil;
      Inc(K);
    end;
  for I := SegIdx + 1 to N - 1 do
  begin
    NewSegs[K] := OldSegs[I];
    Inc(K);
  end;

  SetRegionFromSegments(NewSegs, ImgW, ImgH);
  // Gdyby po uproszczeniu i rasteryzacji nic nie zostalo: poprzedni ksztalt
  if not FActive then
  begin
    SetRegionFromSegments(OldSegs, ImgW, ImgH);
    Exit;
  end;
  Result := True;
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
  V: Byte;
  HasPartial: Boolean;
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
  HasPartial := False;
  for Y := 0 to H - 1 do
  begin
    SrcRow := Mask.ScanLine[Y];
    DstRow := FRegion.ScanLine[Y];
    for X := 0 to W - 1 do
    begin
      V := SrcRow[X];
      DstRow[X] := V;
      if V <> 0 then
      begin
        if V < 255 then
          HasPartial := True;
        if X < X1r then X1r := X;
        if X > X2r then X2r := X;
        if Y < Y1r then Y1r := Y;
        Y2r := Y;
      end;
    end;
  end;
  if X2r < X1r then
  begin
    Clear;
    Exit;
  end;
  FSoftRegion := HasPartial;
  Inc(FRegionVer);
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

// Dodawanie i odejmowanie zaznaczen (2026-12-22, klawisze A i S jak
// w PhotoImpakcie 12, s. 137): dodaj = wieksze krycie z obu, odejmij =
// roznica krycia. Wynik to region bez wezlow, z 8 uchwytami wspolnej ramki.
procedure TSelection.CombineWithMask(const Mask: TBitmap; Op: TSelectionOp);
var
  W, H, X, Y, X1r, Y1r, X2r, Y2r, Val: Integer;
  SrcRow, DstRow: PByte;
  NewReg: TBitmap;
  RowBuf: TBytes;
  V, B: Byte;
  HasPartial, Shaped: Boolean;
  C: TRect;
begin
  if Mask = nil then Exit;
  W := Mask.Width;
  H := Mask.Height;
  if (W <= 0) or (H <= 0) then Exit;

  if (Op = soNew) or (not FActive) then
  begin
    if Op = soSub then Exit;
    SetRegionFromMask(Mask);
    Exit;
  end;

  // Prostokat / elipsa -> region, wiersz po wierszu, piksele jak w HardMap
  // (ClampedRect): samo Contains dawalo przy powiekszeniu krawedz o 1 px inna.
  // Stary FRegion zwalniany dopiero po udanym utworzeniu nowego.
  if (FRegion = nil) or (FRegion.Width <> W) or (FRegion.Height <> H) then
  begin
    NewReg := TBitmap.Create;
    try
      NewReg.PixelFormat := pf8bit;
      NewReg.SetSize(W, H);
      SetLength(RowBuf, W);
      C := ClampedRect(W, H);
      Shaped := (FRegion <> nil) or (FActiveShape = hsEllipse);
      for Y := 0 to H - 1 do
      begin
        DstRow := NewReg.ScanLine[Y];
        FillChar(DstRow^, W, 0);
        if (Y < C.Top) or (Y > C.Bottom) then Continue;
        if Shaped then
        begin
          RowMask(Y, C.Left, C.Right, @RowBuf[0]);
          for X := C.Left to C.Right do
            if RowBuf[X - C.Left] <> 0 then
              DstRow[X] := 255;
        end
        else
          FillChar(DstRow[C.Left], C.Right - C.Left + 1, 255);
      end;
    except
      NewReg.Free;
      raise;
    end;
    FRegion.Free;
    FRegion := NewReg;
    FSoftRegion := False;
  end;

  X1r := W; Y1r := H; X2r := -1; Y2r := -1;
  HasPartial := False;
  for Y := 0 to H - 1 do
  begin
    SrcRow := Mask.ScanLine[Y];
    DstRow := FRegion.ScanLine[Y];
    for X := 0 to W - 1 do
    begin
      V := DstRow[X];
      B := SrcRow[X];
      if Op = soAdd then
      begin
        if B > V then V := B;
      end
      else
      begin
        Val := Integer(V) - Integer(B);
        if Val < 0 then V := 0 else V := Byte(Val);
      end;
      DstRow[X] := V;
      if V <> 0 then
      begin
        if V < 255 then HasPartial := True;
        if X < X1r then X1r := X;
        if X > X2r then X2r := X;
        if Y < Y1r then Y1r := Y;
        Y2r := Y;
      end;
    end;
  end;

  if X2r < X1r then
  begin
    Clear;
    if Assigned(FOnChanged) then FOnChanged(Self);
    if Assigned(FOnRepaintReq) then FOnRepaintReq(Self);
    Exit;
  end;

  FSoftRegion := HasPartial;
  SetLength(FRegionPts, 0);
  SetLength(FSegments, 0);
  FHitSegment := -1;
  FNodeEdit := False;
  FNodeDrag := False;
  FSeedX := -1;
  FSeedY := -1;
  Inc(FRegionVer);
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

procedure TSelection.CombineWithRect(X1, Y1, X2, Y2: Double; Shape: THitShape;
  ImgW, ImgH: Integer; Op: TSelectionOp);
var
  Mask: TBitmap;
  L, T, R, B, Cx, Cy, Rx, Ry, Dx, Dy: Double;
  X0, Y0, X1i, Y1i, X, Y: Integer;
  Row: PByte;
begin
  if (ImgW <= 0) or (ImgH <= 0) then Exit;
  L := Min(X1, X2); R := Max(X1, X2);
  T := Min(Y1, Y2); B := Max(Y1, Y2);
  if (Round(R - L) <= 2) or (Round(B - T) <= 2) then Exit;

  // Zaokraglenie identyczne z ClampedRect
  X0 := Max(0, Round(L));
  Y0 := Max(0, Round(T));
  X1i := Min(ImgW - 1, Round(R) - 1);
  Y1i := Min(ImgH - 1, Round(B) - 1);
  if (X1i < X0) or (Y1i < Y0) then Exit;

  Mask := TBitmap.Create;
  try
    Mask.PixelFormat := pf8bit;
    Mask.SetSize(ImgW, ImgH);
    for Y := 0 to ImgH - 1 do
      FillChar(Mask.ScanLine[Y]^, ImgW, 0);

    if Shape = hsEllipse then
    begin
      Cx := (L + R) * 0.5;
      Cy := (T + B) * 0.5;
      Rx := (R - L) * 0.5;
      Ry := (B - T) * 0.5;
      if (Rx > 0) and (Ry > 0) then
        for Y := Y0 to Y1i do
        begin
          Row := Mask.ScanLine[Y];
          Dy := (Y + 0.5 - Cy) / Ry;
          for X := X0 to X1i do
          begin
            Dx := (X + 0.5 - Cx) / Rx;
            if Dx * Dx + Dy * Dy <= 1.0 then
              Row[X] := 255;
          end;
        end;
    end
    else
    begin
      for Y := Y0 to Y1i do
      begin
        Row := Mask.ScanLine[Y];
        FillChar(Row[X0], X1i - X0 + 1, 255);
      end;
    end;

    CombineWithMask(Mask, Op);
  finally
    Mask.Free;
  end;
end;

procedure TSelection.CombineWithPolygon(const Pts: TArray<TPoint>;
  ImgW, ImgH: Integer; Op: TSelectionOp);
var
  Mask, TempBmp: TBitmap;
  Y, X: Integer;
  SrcRow, DstRow: PByte;
begin
  if (Length(Pts) < 3) or (ImgW <= 0) or (ImgH <= 0) then Exit;
  Mask := TBitmap.Create;
  try
    Mask.PixelFormat := pf8bit;
    Mask.SetSize(ImgW, ImgH);
    TempBmp := TBitmap.Create;
    try
      TempBmp.PixelFormat := pf24bit;
      TempBmp.SetSize(ImgW, ImgH);
      TempBmp.Canvas.Brush.Color := clBlack;
      TempBmp.Canvas.FillRect(Rect(0, 0, ImgW, ImgH));
      TempBmp.Canvas.Brush.Color := clWhite;
      TempBmp.Canvas.Pen.Color := clWhite;
      TempBmp.Canvas.Polygon(Pts);

      for Y := 0 to ImgH - 1 do
      begin
        SrcRow := TempBmp.ScanLine[Y];
        DstRow := Mask.ScanLine[Y];
        for X := 0 to ImgW - 1 do
          if SrcRow[X * 3] <> 0 then
            DstRow[X] := 255
          else
            DstRow[X] := 0;
      end;
    finally
      TempBmp.Free;   // przed laczeniem - przy 100 Mpx to ok. 300 MB
    end;

    CombineWithMask(Mask, Op);
  finally
    Mask.Free;
  end;
end;

procedure TSelection.CombineWithSeed(Bitmap: TBitmap; X, Y, Tolerance: Integer;
  Op: TSelectionOp);
var
  Mask: TBitmap;
  X1r, Y1r, X2r, Y2r: Integer;
begin
  if (Bitmap = nil) or (Tolerance < 0) then Exit;
  if (Op = soNew) or (not FActive) then
  begin
    if Op = soSub then Exit;
    SetRegionFromSeed(Bitmap, X, Y, Tolerance);
    Exit;
  end;
  Mask := TBitmap.Create;
  try
    Mask.PixelFormat := pf8bit;
    Mask.SetSize(Bitmap.Width, Bitmap.Height);
    if BuildFillRegion(Bitmap, Mask, X, Y, Tolerance, X1r, Y1r, X2r, Y2r) and
       (X2r >= X1r) and (Y2r >= Y1r) then
      CombineWithMask(Mask, Op);
  finally
    Mask.Free;
  end;
end;

// Ramki spojnych plam regionu (krawedzie wlacznie), np. dwoje oczu osobno.
function TSelection.ExtractComponentRects: TArray<TRect>;
var
  W, H, X, Y, Cur, CX, CY, SP, Cnt: Integer;
  MinX, MinY, MaxX, MaxY: Integer;
  Visited: TBytes;
  Rows: array of PByte;
  Stack: TArray<Integer>;
begin
  Result := nil;
  if (not FActive) or (FRegion = nil) then Exit;
  W := FRegion.Width;
  H := FRegion.Height;
  if (W <= 0) or (H <= 0) then Exit;

  SetLength(Rows, H);
  for Y := 0 to H - 1 do
    Rows[Y] := FRegion.ScanLine[Y];

  SetLength(Visited, W * H);
  SetLength(Stack, 4096);
  Cnt := 0;

  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
    begin
      if (Rows[Y][X] < 128) or (Visited[Y * W + X] <> 0) then Continue;
      MinX := X; MaxX := X;
      MinY := Y; MaxY := Y;
      Visited[Y * W + X] := 1;
      Stack[0] := Y * W + X;
      SP := 1;
      while SP > 0 do
      begin
        Dec(SP);
        Cur := Stack[SP];
        CY := Cur div W;
        CX := Cur - CY * W;
        if CX < MinX then MinX := CX;
        if CX > MaxX then MaxX := CX;
        if CY < MinY then MinY := CY;
        if CY > MaxY then MaxY := CY;

        // 4-spojnosc
        if (CX > 0) and (Visited[Cur - 1] = 0) and (Rows[CY][CX - 1] >= 128) then
        begin
          Visited[Cur - 1] := 1;
          if SP = Length(Stack) then SetLength(Stack, Length(Stack) * 2);
          Stack[SP] := Cur - 1; Inc(SP);
        end;
        if (CX < W - 1) and (Visited[Cur + 1] = 0) and (Rows[CY][CX + 1] >= 128) then
        begin
          Visited[Cur + 1] := 1;
          if SP = Length(Stack) then SetLength(Stack, Length(Stack) * 2);
          Stack[SP] := Cur + 1; Inc(SP);
        end;
        if (CY > 0) and (Visited[Cur - W] = 0) and (Rows[CY - 1][CX] >= 128) then
        begin
          Visited[Cur - W] := 1;
          if SP = Length(Stack) then SetLength(Stack, Length(Stack) * 2);
          Stack[SP] := Cur - W; Inc(SP);
        end;
        if (CY < H - 1) and (Visited[Cur + W] = 0) and (Rows[CY + 1][CX] >= 128) then
        begin
          Visited[Cur + W] := 1;
          if SP = Length(Stack) then SetLength(Stack, Length(Stack) * 2);
          Stack[SP] := Cur + W; Inc(SP);
        end;
      end;

      SetLength(Result, Cnt + 1);
      Result[Cnt] := Rect(MinX, MinY, MaxX, MaxY);
      Inc(Cnt);
    end;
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
  Shaped := (FRegion <> nil) or (FActiveShape = hsEllipse);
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
  W, H, SW, SH, I, X, Y, RX, RY: Integer;
  Row: PByte;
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
  if HasSoftRegion then
  begin
    // miekka maska: krycie wprost z regionu, Feather rozmywa je dodatkowo
    SetLength(Src, SW * SH);   // zera
    for Y := 0 to SH - 1 do
    begin
      RY := S.Top + Y;
      if FMoveActive then RY := RY - FMoveDy;
      if (RY < 0) or (RY >= FRegion.Height) then Continue;
      Row := FRegion.ScanLine[RY];
      for X := 0 to SW - 1 do
      begin
        RX := S.Left + X;
        if FMoveActive then RX := RX - FMoveDx;
        if (RX >= 0) and (RX < FRegion.Width) then
          Src[Y * SW + X] := Row[RX];
      end;
    end;
  end
  else
  begin
    Src := HardMap(S, ImgW, ImgH);
    for I := 0 to High(Src) do
      if Src[I] <> 0 then Src[I] := 255;
  end;
  BlurMap(Src, SW, SH, FFeather);
  SetLength(Result, W * H);
  for Y := 0 to H - 1 do
    Move(Src[(Y + R.Top - S.Top) * SW + R.Left - S.Left], Result[Y * W], W);
end;

// Mapa 0/255 prostokata R staje sie regionem zaznaczenia (reszta obrazu = 0).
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
  Mask: TBitmap;
  I, X, Y: Integer;
  SrcRow, DstRow: PByte;
begin
  Result := False;
  if (not IsValid) or (ImgW <= 0) or (ImgH <= 0) then Exit;
  if HasSoftRegion and (FRegion.Width = ImgW) and (FRegion.Height = ImgH) then
  begin
    Mask := TBitmap.Create;
    try
      Mask.PixelFormat := pf8bit;
      Mask.SetSize(ImgW, ImgH);
      for Y := 0 to ImgH - 1 do
      begin
        SrcRow := FRegion.ScanLine[Y];
        DstRow := Mask.ScanLine[Y];
        for X := 0 to ImgW - 1 do
          DstRow[X] := 255 - SrcRow[X];
      end;
      SetRegionFromMask(Mask);
      Result := IsValid;
    finally
      Mask.Free;
    end;
    Exit;
  end;
  R := Rect(0, 0, ImgW - 1, ImgH - 1);
  Map := HardMap(R, ImgW, ImgH);
  for I := 0 to High(Map) do
    if Map[I] = 0 then Map[I] := 255 else Map[I] := 0;
  Result := ApplyMap(Map, R, ImgW, ImgH);
end;

// Maksimum albo minimum w oknie 2 * Radius + 1 wzdluz jednego wiersza lub
// kolumny (van Herk / Gil-Werman): czas nie zalezy od promienia. Poza obrazem
// wartosc obojetna (0 dla maksimum, 255 dla minimum) - krawedz obrazu nie
// zjada zaznaczenia przy zmniejszaniu, tak samo jak w masce twardej.
procedure Filter1DMinMax(const Src: TBytes; Len, Radius: Integer;
  IsMax: Boolean; var Buf, Prefix, Suffix, Dst: TBytes);
var
  K, PadLen, I, WinEnd: Integer;
  V, Pad: Byte;
begin
  K := 2 * Radius + 1;
  PadLen := Len + 2 * Radius;
  if Length(Buf) < PadLen then
  begin
    SetLength(Buf, PadLen);
    SetLength(Prefix, PadLen);
    SetLength(Suffix, PadLen);
  end;
  if IsMax then Pad := 0 else Pad := 255;
  FillChar(Buf[0], Radius, Pad);
  Move(Src[0], Buf[Radius], Len);
  FillChar(Buf[Radius + Len], Radius, Pad);

  if IsMax then
  begin
    for I := 0 to PadLen - 1 do
      if (I mod K) = 0 then
        Prefix[I] := Buf[I]
      else
      begin
        V := Prefix[I - 1];
        if Buf[I] > V then Prefix[I] := Buf[I] else Prefix[I] := V;
      end;
    for I := PadLen - 1 downto 0 do
      if (I = PadLen - 1) or (((I + 1) mod K) = 0) then
        Suffix[I] := Buf[I]
      else
      begin
        V := Suffix[I + 1];
        if Buf[I] > V then Suffix[I] := Buf[I] else Suffix[I] := V;
      end;
    for I := 0 to Len - 1 do
    begin
      WinEnd := I + K - 1;
      if Suffix[I] > Prefix[WinEnd] then
        Dst[I] := Suffix[I]
      else
        Dst[I] := Prefix[WinEnd];
    end;
  end
  else
  begin
    for I := 0 to PadLen - 1 do
      if (I mod K) = 0 then
        Prefix[I] := Buf[I]
      else
      begin
        V := Prefix[I - 1];
        if Buf[I] < V then Prefix[I] := Buf[I] else Prefix[I] := V;
      end;
    for I := PadLen - 1 downto 0 do
      if (I = PadLen - 1) or (((I + 1) mod K) = 0) then
        Suffix[I] := Buf[I]
      else
      begin
        V := Suffix[I + 1];
        if Buf[I] < V then Suffix[I] := Buf[I] else Suffix[I] := V;
      end;
    for I := 0 to Len - 1 do
    begin
      WinEnd := I + K - 1;
      if Suffix[I] < Prefix[WinEnd] then
        Dst[I] := Suffix[I]
      else
        Dst[I] := Prefix[WinEnd];
    end;
  end;
end;

function TSelection.Grow(Delta, ImgW, ImgH: Integer): Boolean;
var
  R: TRect;
  Map: TBytes;
  W, H, N, Margin, X, Y, Reach: Integer;
  Target: Byte;
  // Dist: Word, nie Integer - odleglosc nie przekracza N + 1 (N najwyzej
  // cEditPxMax z frmSelDlg, ponizej 65535); przy 12000 x 8000 to 192 MB zamiast 384 MB
  // (przeglad Neona, porcja 4)
  Dist: TArray<Word>;
  Half: TArray<Integer>;
  Near: TBytes;
  Mask: TBitmap;
  Rows: array of PByte;
  LineIn, LineOut, Buf, Prefix, Suffix: TBytes;
  IsMax, HasAny: Boolean;
begin
  Result := False;
  N := Min(Abs(Delta), High(Word) - 1);   // Dist to Word
  if (not IsValid) or (N = 0) or (ImgW <= 0) or (ImgH <= 0) then Exit;

  // miekka maska zostaje miekka: maksimum / minimum krycia w kwadracie o boku
  // 2 * N + 1, najpierw wiersze, potem kolumny
  if HasSoftRegion and (FRegion.Width = ImgW) and (FRegion.Height = ImgH) then
  begin
    IsMax := Delta > 0;
    Mask := TBitmap.Create;
    try
      Mask.PixelFormat := pf8bit;
      Mask.SetSize(ImgW, ImgH);
      SetLength(Rows, ImgH);
      SetLength(LineIn, Max(ImgW, ImgH));
      SetLength(LineOut, Max(ImgW, ImgH));
      for Y := 0 to ImgH - 1 do
      begin
        Rows[Y] := Mask.ScanLine[Y];
        Move(FRegion.ScanLine[Y]^, LineIn[0], ImgW);
        Filter1DMinMax(LineIn, ImgW, N, IsMax, Buf, Prefix, Suffix, LineOut);
        Move(LineOut[0], Rows[Y]^, ImgW);
      end;
      HasAny := False;
      for X := 0 to ImgW - 1 do
      begin
        for Y := 0 to ImgH - 1 do
          LineIn[Y] := Rows[Y][X];
        Filter1DMinMax(LineIn, ImgH, N, IsMax, Buf, Prefix, Suffix, LineOut);
        for Y := 0 to ImgH - 1 do
        begin
          Rows[Y][X] := LineOut[Y];
          if LineOut[Y] <> 0 then
            HasAny := True;
        end;
      end;
      if not HasAny then Exit;
      SetRegionFromMask(Mask);
      Result := IsValid;
    finally
      Mask.Free;
    end;
    Exit;
  end;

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
  // SetRegionFromMask bierze krycie 0..255
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
      if Map[Y * W + X] <> 0 then
        Map[Y * W + X] := 255;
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
      if (ColOf[J] >= 0) and (Src[ColOf[J]] >= 128) then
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
    FFeather, Ord(FActiveShape), FRegionVer, OW, OH, Ord(FMoveActive), FMoveDx,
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
            if (RX >= 0) and (RX < FRegion.Width) then
              Map[Y * OW + X] := RP[RX];
          end;
        end
        else if FActiveShape = hsEllipse then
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

  // wezly wielokata: na obrysie, jak mrowki (EdgePath)
  procedure DrawNodes;
  var
    I, Pos: Integer;
    EP: TArray<TPointF>;
  begin
    EP := EdgePath(FlattenSegments(FSegments));
    Pos := 0;
    for I := 0 to High(FSegments) do
    begin
      DrawHandle(Canvas,
        OffsetX + Round(EP[Pos].X * Zoom),
        OffsetY + Round(EP[Pos].Y * Zoom), 7);
      Inc(Pos, 1 + Length(FSegments[I].MidPts));
    end;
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
  if (FView = svMask) and not (FScaleActive and (FRegion <> nil)) and not FNodeDrag then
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
    begin
      if HasNodes then
        DrawNodes
      else
        DrawHandles;
    end;
    Exit;
  end;

  // marching ants
  if FActiveShape = hsEllipse then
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
