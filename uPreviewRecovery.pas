unit uPreviewRecovery;

// Odzyskiwanie podgladow JPEG zapisanych w pliku przez aparat (2026-12-26):
// z plikow uszkodzonych, ucietych i takich, ktorych program nie otwiera.
// Modul nie zna okien ani drogi otwierania obrazow (WIC, Skia, GDI+); podglad
// sprawdza TJPEGImage, czyli dekoder wbudowany w VCL.
//   1. JPEG: miniatura z EXIF (IFD1) i podglady z MPF (APP2)
//   2. TIFF i RAW: lancuch IFD i SubIFD
//   3. skan bajtow: kazdy kompletny JPEG w pliku poza glownym obrazem
// Kolejnosc wynikow: obrazy tego zdjecia, potem niepewne i okladki; w RAW
// miniatury za wiekszymi obrazami; najpierw
// wskazane w naglowku, potem ze skanu; w grupie
// kompletne przed ucietymi, dalej wedlug liczby pikseli. Rozdzielczosc nie moze
// decydowac sama: w pliku nadpisanym cudzymi danymi (Zdjecie0003.jpg: od polowy
// kawalek MP3) skan znajduje tez cudze obrazy, np. okladke plyty z ID3.
// Pierwszy wynik jest wiec tym, ktory zapisuje tryb folderu.
// Mapa HDR (osobny JPEG w MPF) nie jest podgladem i jest pomijana.

interface

uses
  System.SysUtils, System.Classes, System.Math, System.Generics.Collections,
  System.Generics.Defaults, Vcl.Graphics, Vcl.Imaging.jpeg;

const
  cThumbSide = 320;              // do tego rozmiaru obraz nazywa sie miniatura

type
  TPreviewSourceKind = (pkExifIFD1, pkMpfApp2, pkTiffRawPreview, pkRawCarve);

  // Czyj to obraz. poUnsure: znaleziony za miejscem, w ktorym koncza sie dane
  // zdjecia, wiec moze pochodzic z innego pliku. poCover: okladka plyty, tuz
  // przed nia stoi znacznik APIC z MP3 (ID3v2)
  TPreviewOrigin = (poPhoto, poUnsure, poCover);

  TRecoveredPreview = record
    SourceKind: TPreviewSourceKind;
    Origin: TPreviewOrigin;
    Offset, Length: Int64;       // polozenie w pliku zrodlowym
    Width, Height: Integer;
    // obrot: z samego podgladu, gdy go ma, inaczej z IFD0 pliku; 1 = brak
    ExifOrientation: Integer;
    OwnOrientation: Boolean;     // obrot zapisany w samym podgladzie
    Complete: Boolean;           // False: JPEG bez znacznika konca
    Partial: Boolean;            // miniatura ucieta razem z plikiem
    RawBytes: TBytes;            // bajty z pliku, bez zmian
  end;
  TRecoveredPreviews = TArray<TRecoveredPreview>;

  // jstUnknown: nie da sie orzec (nietypowy naglowek, plik ponad limit)
  // jstTruncated: dane zdjecia koncza sie bez znacznika konca
  // jstForeign: w danych zdjecia jest znacznik, ktorego JPEG tam nie ma
  TJpegState = (jstNotJpeg, jstUnknown, jstWhole, jstTruncated, jstForeign);

  TPreviewScanInfo = record
    FileSize, LoadedSize: Int64;
    PartialRead: Boolean;        // blad odczytu nosnika przed koncem pliku
    LimitReached: Boolean;       // plik wiekszy niz cScanLimit
    State: TJpegState;           // glowny obraz, jak CheckJpegFile
    RawHeader: Boolean;          // poczatek pliku TIFF, CR3 albo RAF jest zdrowy
    CutOff: Boolean;             // dane wskazane w RAW leza za koncem pliku
    ErrorText: string;           // pliku nie dalo sie otworzyc
  end;

// Podglady z pliku; nie rzuca wyjatkow. ACarveAlways = False: skan bajtow tylko
// wtedy, gdy naglowek nie dal calego obrazu (tryb folderu, liczy sie pierwszy wynik).
function RecoverPreviews(const APath: string; out AInfo: TPreviewScanInfo;
  ACarveAlways: Boolean = True): TRecoveredPreviews;
function RecoverPreviewsFromBytes(const AData: TBytes;
  ACarveAlways: Boolean = True): TRecoveredPreviews;
// Czy glowny obraz JPEG jest w pliku caly. GDI+ otwiera uciete i nadpisane
// pliki bez bledu, z szarym dolem.
function CheckJpegFile(const APath: string): TJpegState;
function CheckJpegBytes(const AData: TBytes): TJpegState;
// Rozmiar zdjecia JPEG przed obrotem, blok zapisu (8 albo 16 pikseli) i obrot
// z EXIF (1 - brak). False: nie JPEG albo uszkodzony naglowek.
function JpegGeometry(const APath: string; out AWidth, AHeight, ABlockW, ABlockH,
  AOrientation: Integer): Boolean;
// Tryb wiersza polecen do prob: Fotografista.exe /odzysk <plik> <folder>.
// Zapisuje podglady 1:1 i raport.txt. 0 - sa podglady, 1 - brak, 2 - blad.
function CmdLineRecover(const ASrc, ADstDir: string): Integer;

implementation

uses
  uImageIO;   // tylko IsRawFile

const
  cScanLimit = Int64(64) * 1024 * 1024;   // tyle pliku trafia do pamieci
  cBlock = 64 * 1024;
  cSmallBlock = 4 * 1024;                 // po bledzie odczytu bloku
  cMaxPreview = Int64(128) * 1024 * 1024; // najwiekszy podglad w bajtach
  cMinPreview = 100;
  cMinPart = 4;                           // z ucietej miniatury min. 1/4 bajtow
  cMinSide = 16;
  cMaxPixels = Int64(200) * 1000 * 1000;
  cMaxIfdEntries = 256;
  cMaxIfdChain = 16;
  cMaxIfds = 64;                          // razem z SubIFD
  cMaxCarveTries = 60;
  cMaxCarved = 20;
  // laczna droga skanu po danych JPEG; chroni przed plikiem z tysiacami
  // falszywych poczatkow
  cWalkBudget = Int64(512) * 1024 * 1024;

type
  TJpegWalk = record
    State: TJpegState;
    EndPos: Int64;               // za ostatnim bajtem obrazu (jstWhole)
    SosPos: Int64;               // poczatek danych zdjecia; 0 - nie ma
    Width, Height: Integer;
    Decodable: Boolean;          // zwykly albo progresywny, z tablicami
  end;

  // Plik (albo bufor): poczatek w pamieci, dalsze miejsca czytane na zadanie.
  TPreviewSource = class
  private
    FData: TBytes;
    FStream: TFileStream;
    FSize: Int64;
  public
    constructor Create(const AData: TBytes);
    constructor CreateFromFile(const APath: string; var AInfo: TPreviewScanInfo);
    destructor Destroy; override;
    // False, gdy zakres wychodzi poza plik albo nosnik go nie oddaje
    function Grab(AOffset, ACount: Int64; out ABytes: TBytes): Boolean;
    property Data: TBytes read FData;
    property Size: Int64 read FSize;
  end;

  TIfdRef = record
    Offset: Int64;
    Index: Integer;              // numer w lancuchu; -1 = SubIFD
  end;

  TPreviewFinder = class
  private
    FSource: TPreviewSource;
    FFound: TList<TRecoveredPreview>;
    FOrientation: Integer;       // z IFD0 pliku, 0 - brak
    FState: TJpegState;
    FContainer: Boolean;         // TIFF albo RAW: obrazy w srodku sa jego
    FRawHeader, FCutOff: Boolean;
    FMainEnd: Int64;             // dotad siegaja dane glownego JPEG
    function IsSmall(const AItem: TRecoveredPreview): Boolean;
    procedure CheckBoxes;
    function CarveOrigin(AOffset: Int64): TPreviewOrigin;
    function Add(AKind: TPreviewSourceKind; AOffset, ACount: Int64): Boolean;
    procedure ScanJpegHeader;
    procedure ScanTiff(ABase: Int64; AInJpeg: Boolean);
    procedure ScanMpf(ABase: Int64);
    procedure Carve;
  public
    constructor Create(ASource: TPreviewSource);
    destructor Destroy; override;
    function Run(ACarveAlways, ARawFile: Boolean): TRecoveredPreviews;
    property State: TJpegState read FState;
    property RawHeader: Boolean read FRawHeader;
    property CutOff: Boolean read FCutOff;
  end;

// --- odczyt liczb ------------------------------------------------------------

// Wolajacy sprawdza granice; wynik Int64, zeby suma polozen sie nie przepelnila.
function Get16(const B: TBytes; P: Int64; ABig: Boolean): Int64;
begin
  if ABig then
    Result := (Int64(B[P]) shl 8) or B[P + 1]
  else
    Result := (Int64(B[P + 1]) shl 8) or B[P];
end;

function Get32(const B: TBytes; P: Int64; ABig: Boolean): Int64;
begin
  if ABig then
    Result := (Get16(B, P, True) shl 16) or Get16(B, P + 2, True)
  else
    Result := (Get16(B, P + 2, False) shl 16) or Get16(B, P, False);
end;

// Naglowek TIFF: II albo MM i liczba 42; ORF ma tam 'RO' albo 'RS', RW2 $55.
function TiffByteOrder(const B: TBytes; P: Int64; out ABig: Boolean): Boolean;
var
  Magic: Int64;
begin
  Result := False;
  ABig := False;
  if (P < 0) or (P + 8 > System.Length(B)) then Exit;
  if (B[P] = $49) and (B[P + 1] = $49) then
    ABig := False
  else if (B[P] = $4D) and (B[P + 1] = $4D) then
    ABig := True
  else
    Exit;
  Magic := Get16(B, P + 2, ABig);
  Result := (Magic = 42) or (Magic = $4F52) or (Magic = $5352) or (Magic = $55);
end;

function HasText(const B: TBytes; P: Int64; const AText: AnsiString): Boolean;
var
  I: Integer;
begin
  Result := False;
  if (P < 0) or (P + System.Length(AText) > System.Length(B)) then Exit;
  for I := 1 to System.Length(AText) do
    if B[P + I - 1] <> Ord(AText[I]) then Exit;
  Result := True;
end;

function FindText(const B: TBytes; AFrom, ATo: Int64; const AText: AnsiString): Int64;
var
  P: Int64;
begin
  P := AFrom;
  while P + System.Length(AText) <= ATo do
  begin
    if (B[P] = Ord(AText[1])) and HasText(B, P, AText) then Exit(P);
    Inc(P);
  end;
  Result := -1;
end;

// Orientation (0x0112) z IFD0 naglowka TIFF na pozycji ABase; 0 - brak.
function TiffOrientation(const B: TBytes; ABase: Int64): Integer;
var
  Big: Boolean;
  P, N, I, V: Int64;
begin
  Result := 0;
  if not TiffByteOrder(B, ABase, Big) then Exit;
  P := ABase + Get32(B, ABase + 4, Big);
  if P + 2 > System.Length(B) then Exit;
  N := Min(Get16(B, P, Big), Int64(cMaxIfdEntries));
  Inc(P, 2);
  I := 0;
  while (I < N) and (P + 12 <= System.Length(B)) do
  begin
    if (Get16(B, P, Big) = $0112) and (Get16(B, P + 2, Big) = 3) then
    begin
      V := Get16(B, P + 8, Big);
      if (V >= 1) and (V <= 8) then
        Result := Integer(V);
      Exit;
    end;
    Inc(P, 12);
    Inc(I);
  end;
end;

// --- budowa JPEG -------------------------------------------------------------

// Przejscie po segmentach JPEG od AStart do znacznika konca obrazu.
function WalkJpeg(const B: TBytes; AStart: Int64): TJpegWalk;
var
  N, Q, SegLen: Int64;
  M: Byte;
  Quant, Huff, Frame, Scan: Boolean;

  procedure Finish(AInScan, AInHeader: TJpegState);
  begin
    if Scan then
      Result.State := AInScan
    else
      Result.State := AInHeader;
  end;

begin
  Result := Default(TJpegWalk);
  Result.State := jstNotJpeg;
  N := System.Length(B);
  if (AStart < 0) or (AStart + 4 > N) then Exit;
  if (B[AStart] <> $FF) or (B[AStart + 1] <> $D8) or (B[AStart + 2] <> $FF) then Exit;
  Quant := False;
  Huff := False;
  Frame := False;
  Scan := False;
  Q := AStart + 2;
  while True do
  begin
    // przed znacznikiem wolno powtorzyc bajt FF
    while (Q + 1 < N) and (B[Q] = $FF) and (B[Q + 1] = $FF) do
      Inc(Q);
    if Q + 2 > N then
    begin
      Finish(jstTruncated, jstUnknown);
      Break;
    end;
    if B[Q] <> $FF then
    begin
      Finish(jstForeign, jstUnknown);
      Break;
    end;
    M := B[Q + 1];
    if M = $D9 then
    begin
      Finish(jstWhole, jstUnknown);
      Result.EndPos := Q + 2;
      Break;
    end;
    // po danych zdjecia tylko tablice, nastepny przebieg, DNL, APP i COM
    if Scan and not (M in [$C4, $CC, $DA..$DD, $E0..$EF, $FE]) then
    begin
      Result.State := jstForeign;
      Break;
    end;
    if M in [$00, $01, $D0..$D8] then
    begin
      Result.State := jstUnknown;
      Break;
    end;
    if Q + 4 > N then
    begin
      Finish(jstTruncated, jstUnknown);
      Break;
    end;
    SegLen := Get16(B, Q + 2, True);
    if SegLen < 2 then
    begin
      Finish(jstForeign, jstUnknown);
      Break;
    end;
    case M of
      $DB: Quant := True;
      $C4: Huff := True;
      $C0..$C3, $C5..$C7, $C9..$CB, $CD..$CF:
        if (SegLen >= 8) and (Q + 10 <= N) and not Frame then
        begin
          Frame := True;
          Result.Height := Integer(Get16(B, Q + 5, True));
          Result.Width := Integer(Get16(B, Q + 7, True));
          // 8 bitow; szary albo trzy skladowe. C3 to bezstratny JPEG z RAW
          Result.Decodable := (M in [$C0..$C2]) and (B[Q + 4] = 8) and
            (B[Q + 9] in [1, 3]);
        end;
    end;
    Q := Q + 2 + SegLen;
    if M <> $DA then Continue;

    if not Scan then
      Result.SosPos := Min(Q, N);
    Scan := True;
    // dane zdjecia: FF 00 to zwykly bajt FF, FF D0..D7 to znaczniki restartu
    while Q < N do
    begin
      if B[Q] <> $FF then
        Inc(Q)
      else if Q + 1 >= N then
        Q := N
      else if (B[Q + 1] = 0) or (B[Q + 1] in [$D0..$D7]) then
        Inc(Q, 2)
      else if B[Q + 1] = $FF then
        Inc(Q)
      else
        Break;
    end;
    if Q >= N then
    begin
      Result.State := jstTruncated;
      Break;
    end;
  end;
  Result.Decodable := Result.Decodable and Quant and Huff and Scan;
  if Result.EndPos = 0 then
    Result.EndPos := Min(Q, N);
end;

// Segmenty naglowka JPEG do poczatku danych zdjecia. AData: pozycja za dlugoscia
// segmentu, ANext: nastepny segment. Zaczynac od Q = polozenie JPEG + 2.
function NextSegment(const B: TBytes; var Q: Int64; out AMarker: Byte;
  out AData, ANext: Int64): Boolean;
var
  N: Int64;
begin
  Result := False;
  AMarker := 0;
  AData := 0;
  ANext := 0;
  N := System.Length(B);
  while (Q + 1 < N) and (B[Q] = $FF) and (B[Q + 1] = $FF) do
    Inc(Q);
  if (Q + 4 > N) or (B[Q] <> $FF) then Exit;
  AMarker := B[Q + 1];
  if AMarker in [$00, $01, $D0..$DA] then Exit;
  AData := Q + 4;
  ANext := Q + 2 + Get16(B, Q + 2, True);
  if ANext < AData then Exit;
  Q := ANext;
  Result := True;
end;

function JpegOrientation(const B: TBytes): Integer;
var
  Q, D, Next: Int64;
  M: Byte;
begin
  Result := 0;
  Q := 2;
  while NextSegment(B, Q, M, D, Next) do
    if (M = $E1) and HasText(B, D, 'Exif'#0#0) then
      Exit(TiffOrientation(B, D + 6));
end;

// Mapa HDR: XMP z opisem mapy (Google, Adobe), XMP albo typ pomocniczy Apple,
// ISO 21496-1. Zdjecie glowne ma w XMP spis obrazow (Container:Directory),
// a w segmencie ISO sam numer wersji.
function IsGainMap(const B: TBytes; AHeaderEnd: Int64): Boolean;
var
  Q, D, Next: Int64;
  M: Byte;
begin
  Result := False;
  if AHeaderEnd > System.Length(B) then
    AHeaderEnd := System.Length(B);
  if FindText(B, 0, AHeaderEnd, 'Container:Directory') >= 0 then Exit;
  if (FindText(B, 0, AHeaderEnd, 'hdrgm:GainMapMax') >= 0) or
     (FindText(B, 0, AHeaderEnd, 'http://ns.apple.com/HDRGainMap/') >= 0) or
     (FindText(B, 0, AHeaderEnd, 'aux:hdrgainmap') >= 0) then
    Exit(True);
  Q := 2;
  while NextSegment(B, Q, M, D, Next) do
    if (M = $E2) and HasText(B, D, 'urn:iso:std:iso:ts:21496:-1') and
       (Next - D > 40) then
      Exit(True);
end;

// Wlasciwa proba: dekodowanie w pamieci, w 1/8 rozmiaru (dane czytane sa cale).
function DecodesAsJpeg(const B: TBytes): Boolean;
var
  Mem: TMemoryStream;
  Jpg: TJPEGImage;
begin
  Result := False;
  if System.Length(B) = 0 then Exit;
  try
    Mem := TMemoryStream.Create;
    try
      Mem.WriteBuffer(B[0], System.Length(B));
      Mem.Position := 0;
      Jpg := TJPEGImage.Create;
      try
        Jpg.LoadFromStream(Mem);
        Jpg.Scale := jsEighth;
        Jpg.DIBNeeded;
        Result := (Jpg.Width > 0) and (Jpg.Height > 0);
      finally
        Jpg.Free;
      end;
    finally
      Mem.Free;
    end;
  except
    Result := False;
  end;
end;

// --- TPreviewSource ----------------------------------------------------------

constructor TPreviewSource.Create(const AData: TBytes);
begin
  inherited Create;
  FData := AData;
  FSize := System.Length(AData);
end;

constructor TPreviewSource.CreateFromFile(const APath: string;
  var AInfo: TPreviewScanInfo);
var
  Want, Pos: Int64;
  Block, Got: Integer;
begin
  inherited Create;
  FStream := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
  FSize := FStream.Size;
  AInfo.FileSize := FSize;
  AInfo.LimitReached := FSize > cScanLimit;
  Want := Min(FSize, cScanLimit);
  SetLength(FData, Want);
  Pos := 0;
  Block := cBlock;
  while Pos < Want do
  begin
    // THandleStream.Read przy bledzie nosnika nie rzuca wyjatku, tylko oddaje 0
    // (System.Classes.pas), dlatego liczy sie takze ilosc wczytanych bajtow
    try
      FStream.Position := Pos;
      Got := FStream.Read(FData[Pos], Integer(Min(Int64(Block), Want - Pos)));
    except
      Got := 0;
    end;
    if Got > 0 then
      Inc(Pos, Got)
    else if Block > cSmallBlock then
      Block := cSmallBlock     // jeszcze to, co przed zlym sektorem
    else
    begin
      AInfo.PartialRead := True;
      Break;
    end;
  end;
  SetLength(FData, Pos);
  AInfo.LoadedSize := Pos;
end;

destructor TPreviewSource.Destroy;
begin
  FStream.Free;
  inherited;
end;

function TPreviewSource.Grab(AOffset, ACount: Int64; out ABytes: TBytes): Boolean;
begin
  Result := False;
  ABytes := nil;
  if (AOffset < 0) or (ACount <= 0) or (ACount > cMaxPreview) or
     (AOffset > FSize - ACount) then Exit;
  if AOffset + ACount <= System.Length(FData) then
  begin
    ABytes := Copy(FData, AOffset, ACount);
    Exit(True);
  end;
  if FStream = nil then Exit;
  try
    SetLength(ABytes, ACount);
    FStream.Position := AOffset;
    FStream.ReadBuffer(ABytes[0], ACount);
    Result := True;
  except
    ABytes := nil;
  end;
end;

// --- TPreviewFinder ----------------------------------------------------------

constructor TPreviewFinder.Create(ASource: TPreviewSource);
begin
  inherited Create;
  FSource := ASource;
  FFound := TList<TRecoveredPreview>.Create;
end;

destructor TPreviewFinder.Destroy;
begin
  FFound.Free;
  inherited;
end;

function TPreviewFinder.Add(AKind: TPreviewSourceKind;
  AOffset, ACount: Int64): Boolean;
var
  Head, Other: TBytes;
  Item: TRecoveredPreview;
  Walk: TJpegWalk;
  I: Integer;
  Partial: Boolean;
begin
  Result := False;
  if ACount < cMinPreview then Exit;
  // plik konczy sie w srodku miniatury: tyle, ile z niej zostalo
  Partial := (AKind = pkExifIFD1) and (AOffset >= 0) and
    (AOffset < FSource.Size) and (AOffset + ACount > FSource.Size);
  if Partial then
  begin
    if (FSource.Size - AOffset) < ACount div cMinPart then Exit;
    ACount := FSource.Size - AOffset;
    if ACount < cMinPreview then Exit;
  end;
  for I := 0 to FFound.Count - 1 do
    if FFound[I].Offset = AOffset then Exit;
  // najpierw poczatek: pasek TIFF bywa surowym obrazem na sto megabajtow
  if not FSource.Grab(AOffset, 3, Head) then Exit;
  if (Head[0] <> $FF) or (Head[1] <> $D8) or (Head[2] <> $FF) then Exit;

  Item := Default(TRecoveredPreview);
  if not FSource.Grab(AOffset, ACount, Item.RawBytes) then Exit;
  Walk := WalkJpeg(Item.RawBytes, 0);
  // bez znacznika konca zostaje (tak zapisywaly niektore aparaty), ale na
  // dalszym miejscu; z obcymi danymi w srodku - nie
  if not Walk.Decodable or not (Walk.State in [jstWhole, jstTruncated]) then Exit;
  if (Walk.Width < cMinSide) or (Walk.Height < cMinSide) or
     (Int64(Walk.Width) * Walk.Height > cMaxPixels) then Exit;
  if IsGainMap(Item.RawBytes, Walk.SosPos) then Exit;
  for I := 0 to FFound.Count - 1 do
  begin
    Other := FFound[I].RawBytes;
    if (System.Length(Other) = ACount) and
       CompareMem(@Other[0], @Item.RawBytes[0], ACount) then Exit;
  end;
  if not DecodesAsJpeg(Item.RawBytes) then Exit;

  Item.SourceKind := AKind;
  if AKind = pkRawCarve then
    Item.Origin := CarveOrigin(AOffset);
  Item.Offset := AOffset;
  Item.Length := ACount;
  Item.Width := Walk.Width;
  Item.Height := Walk.Height;
  Item.Complete := Walk.State = jstWhole;
  Item.Partial := Partial and not Item.Complete;
  Item.ExifOrientation := JpegOrientation(Item.RawBytes);   // 0: ustala Run
  Item.OwnOrientation := Item.ExifOrientation > 0;
  FFound.Add(Item);
  Result := True;
end;

function TPreviewFinder.CarveOrigin(AOffset: Int64): TPreviewOrigin;
begin
  // ramka APIC: naglowek 10 bajtow, typ MIME, rodzaj obrazu i krotki opis
  if FindText(FSource.Data, Max(Int64(0), AOffset - 200), AOffset, 'APIC') >= 0 then
    Result := poCover
  else if FContainer or (AOffset < FMainEnd) then
    Result := poPhoto
  else
    Result := poUnsure;
end;

procedure TPreviewFinder.ScanJpegHeader;
var
  B: TBytes;
  Q, D, Next: Int64;
  M: Byte;
begin
  B := FSource.Data;
  Q := 2;
  while NextSegment(B, Q, M, D, Next) do
    if (M = $E1) and HasText(B, D, 'Exif'#0#0) then
      ScanTiff(D + 6, True)
    else if (M = $E2) and HasText(B, D, 'MPF'#0) then
      ScanMpf(D + 4);
end;

// Lancuch IFD od naglowka TIFF na pozycji ABase. AInJpeg: EXIF w pliku JPEG,
// podglad jest wtedy tylko w IFD1.
procedure TPreviewFinder.ScanTiff(ABase: Int64; AInJpeg: Boolean);
var
  Big: Boolean;
  Head, Dir, Tmp: TBytes;
  Queue: TList<TIfdRef>;
  Seen: TList<Int64>;
  Cur: TIfdRef;
  Kind: TPreviewSourceKind;
  Next, SubCount, V: Int64;
  Count, Total, I, K: Integer;

  procedure Enqueue(AOffset: Int64; AIndex: Integer);
  var
    R: TIfdRef;
  begin
    // zapetlony lancuch: kazde miejsce tylko raz
    if (AOffset < 8) or (Seen.Count >= cMaxIfds) or Seen.Contains(AOffset) then Exit;
    Seen.Add(AOffset);
    R.Offset := AOffset;
    R.Index := AIndex;
    Queue.Add(R);
  end;

  // Wartosc AItem znacznika ATag (SHORT, LONG, IFD); -1 - brak
  function TagValue(ATag: Integer; AItem: Int64; out ACount: Int64): Int64;
  var
    J: Integer;
    P, Size, Typ: Int64;
    Cell: TBytes;
  begin
    Result := -1;
    ACount := 0;
    for J := 0 to Count - 1 do
    begin
      P := Int64(J) * 12;
      if Get16(Dir, P, Big) <> ATag then Continue;
      Typ := Get16(Dir, P + 2, Big);
      if Typ = 3 then
        Size := 2
      else if (Typ = 4) or (Typ = 13) then
        Size := 4
      else
        Exit;
      ACount := Get32(Dir, P + 4, Big);
      if AItem >= ACount then Exit;
      if ACount * Size <= 4 then
        Cell := Copy(Dir, P + 8 + AItem * Size, Size)
      else if not FSource.Grab(ABase + Get32(Dir, P + 8, Big) + AItem * Size,
        Size, Cell) then
        Exit;
      if Size = 2 then
        Result := Get16(Cell, 0, Big)
      else
        Result := Get32(Cell, 0, Big);
      Exit;
    end;
  end;

  // Podglad wskazany para znacznikow polozenie-dlugosc. Kilka paskow to nie
  // jeden plik JPEG. Kompresji (0x0103) nie trzeba tu sprawdzac: Canon jej
  // w IFD1 nie wpisuje, a o wyniku i tak decyduja same bajty.
  procedure TryPair(AOffsetTag, ALengthTag: Integer);
  var
    Off, Len, N1, N2: Int64;
  begin
    Off := TagValue(AOffsetTag, 0, N1);
    Len := TagValue(ALengthTag, 0, N2);
    if (N1 = 1) and (N2 = 1) and (Off > 0) and (Len > 0) then
      Add(Kind, ABase + Off, Len);
  end;

  // Czy dane obrazu mieszcza sie w pliku; wystarcza pierwszy i ostatni kawalek
  procedure CheckRange(AOffsetTag, ALengthTag: Integer);
  var
    Off, Len, N1, N2: Int64;
    J: Integer;
  begin
    for J := 0 to 1 do
    begin
      Off := TagValue(AOffsetTag, 0, N1);
      Len := TagValue(ALengthTag, 0, N2);
      if (N1 = 0) or (N1 <> N2) then Exit;
      if J = 1 then
      begin
        Off := TagValue(AOffsetTag, N1 - 1, N1);
        Len := TagValue(ALengthTag, N2 - 1, N2);
      end;
      // -1: sama lista polozen lezy za koncem; RW2 wpisuje polozenie FFFFFFFF
      if (Off < 0) or (Len < 0) or
         ((Off < $FFFFFFFF) and (ABase + Off + Len > FSource.Size)) then
        FCutOff := True;
    end;
  end;

  // JpgFromRaw (0x002E, Panasonic RW2): dlugosc to liczba bajtow znacznika
  procedure TryJpgFromRaw;
  var
    J: Integer;
    P: Int64;
  begin
    for J := 0 to Count - 1 do
    begin
      P := Int64(J) * 12;
      if (Get16(Dir, P, Big) = $002E) and (Get16(Dir, P + 2, Big) = 7) then
        Add(Kind, ABase + Get32(Dir, P + 8, Big), Get32(Dir, P + 4, Big));
    end;
  end;

begin
  if not FSource.Grab(ABase, 8, Head) then Exit;
  if not TiffByteOrder(Head, 0, Big) then Exit;
  if AInJpeg then
    Kind := pkExifIFD1
  else
    Kind := pkTiffRawPreview;
  Queue := nil;
  Seen := nil;
  try
    Queue := TList<TIfdRef>.Create;
    Seen := TList<Int64>.Create;
    Enqueue(Get32(Head, 4, Big), 0);
    I := 0;
    while I < Queue.Count do
    begin
      Cur := Queue[I];
      Inc(I);
      if not FSource.Grab(ABase + Cur.Offset, 2, Tmp) then Continue;
      Total := Integer(Get16(Tmp, 0, Big));
      // uciety katalog: tyle wpisow, ile jest w pliku
      Count := Integer(Min(Int64(Min(Total, cMaxIfdEntries)),
        (FSource.Size - ABase - Cur.Offset - 2) div 12));
      if Count <= 0 then Continue;
      if not FSource.Grab(ABase + Cur.Offset + 2, Int64(Count) * 12, Dir) then Continue;

      if (Cur.Index = 0) and (FOrientation = 0) then
      begin
        V := TagValue($0112, 0, SubCount);
        if (V >= 1) and (V <= 8) then
          FOrientation := Integer(V);
      end;
      if not AInJpeg or (Cur.Index = 1) then
      begin
        TryPair($0201, $0202);
        TryPair($0111, $0117);
        if not AInJpeg then
          TryJpgFromRaw;
      end;
      if not AInJpeg then
      begin
        CheckRange($0111, $0117);
        CheckRange($0144, $0145);
        CheckRange($0201, $0202);
        TagValue($014A, 0, SubCount);
        for K := 0 to Integer(Min(SubCount, Int64(cMaxIfdChain))) - 1 do
          Enqueue(TagValue($014A, K, V), -1);
      end;
      if (Cur.Index >= 0) and (Cur.Index + 1 < cMaxIfdChain) and (Count = Total) and
         FSource.Grab(ABase + Cur.Offset + 2 + Int64(Count) * 12, 4, Tmp) then
      begin
        Next := Get32(Tmp, 0, Big);
        Enqueue(Next, Cur.Index + 1);
      end;
    end;
  finally
    Seen.Free;
    Queue.Free;
  end;
end;

// MPF (CIPA DC-007): tablica obrazow, polozenia wzgledem naglowka MPF. Pierwszy
// obraz to zdjecie glowne, z polozeniem 0.
procedure TPreviewFinder.ScanMpf(ABase: Int64);
var
  Big: Boolean;
  Head, Dir, List: TBytes;
  Off, Bytes, P: Int64;
  Count, I, J: Integer;
begin
  if not FSource.Grab(ABase, 8, Head) then Exit;
  if not TiffByteOrder(Head, 0, Big) then Exit;
  Off := ABase + Get32(Head, 4, Big);
  if not FSource.Grab(Off, 2, Dir) then Exit;
  Count := Integer(Min(Get16(Dir, 0, Big), Int64(cMaxIfdEntries)));
  if (Count = 0) or not FSource.Grab(Off + 2, Int64(Count) * 12, Dir) then Exit;
  for I := 0 to Count - 1 do
  begin
    P := Int64(I) * 12;
    if Get16(Dir, P, Big) <> $B002 then Continue;
    Bytes := Min(Get32(Dir, P + 4, Big), Int64(16 * cMaxIfdChain));
    if (Bytes < 16) or
       not FSource.Grab(ABase + Get32(Dir, P + 8, Big), Bytes, List) then Exit;
    for J := 0 to Integer(Bytes div 16) - 1 do
      if Get32(List, Int64(J) * 16 + 8, Big) > 0 then
        Add(pkMpfApp2, ABase + Get32(List, Int64(J) * 16 + 8, Big),
          Get32(List, Int64(J) * 16 + 4, Big));
    Exit;
  end;
end;

type
  TCarveHit = record
    Offset, Count, Pixels: Int64;
  end;

// Skan bajtow. Bierze tylko kompletne obrazy; dekodowane od najwiekszego.
procedure TPreviewFinder.Carve;
var
  B: TBytes;
  P, N, Walked: Int64;
  Hits: TList<TCarveHit>;
  Hit: TCarveHit;
  Walk: TJpegWalk;
  I, Tries, Good: Integer;
begin
  B := FSource.Data;
  N := System.Length(B);
  Walked := 0;
  Hits := TList<TCarveHit>.Create;
  try
    P := 1;   // pozycja 0 to glowny obraz
    while (P + 4 <= N) and (Walked < cWalkBudget) do
    begin
      if (B[P] <> $FF) or (B[P + 1] <> $D8) or (B[P + 2] <> $FF) or
         not (B[P + 3] in [$C0, $C2, $C4, $DB, $DD, $E0..$EF, $FE]) then
      begin
        Inc(P);
        Continue;
      end;
      Walk := WalkJpeg(B, P);
      Walked := Walked + Walk.EndPos - P;
      if (Walk.State = jstWhole) and Walk.Decodable and
         (Walk.Width >= cMinSide) and (Walk.Height >= cMinSide) then
      begin
        Hit.Offset := P;
        Hit.Count := Walk.EndPos - P;
        Hit.Pixels := Int64(Walk.Width) * Walk.Height;
        Hits.Add(Hit);
      end;
      // dalej od srodka: podglad miewa w EXIF wlasna miniature
      Inc(P, 2);
    end;
    Hits.Sort(TComparer<TCarveHit>.Construct(
      function(const L, R: TCarveHit): Integer
      begin
        Result := CompareValue(R.Pixels, L.Pixels);
        if Result = 0 then
          Result := CompareValue(L.Offset, R.Offset);
      end));
    Tries := 0;
    Good := 0;
    for I := 0 to Hits.Count - 1 do
    begin
      if (Tries >= cMaxCarveTries) or (Good >= cMaxCarved) then Break;
      Inc(Tries);
      if Add(pkRawCarve, Hits[I].Offset, Hits[I].Count) then
        Inc(Good);
    end;
  finally
    Hits.Free;
  end;
end;

// W RAW i TIFF duzy obraz ma pierwszenstwo przed miniatura, takze gdy nic go
// w pliku nie wskazuje. W JPEG nie: tam skan znajduje okladki plyt.
function TPreviewFinder.IsSmall(const AItem: TRecoveredPreview): Boolean;
begin
  Result := FContainer and (Max(AItem.Width, AItem.Height) <= cThumbSide);
end;

// CR3: dlugosci pudelek od poczatku pliku; ostatnie wystaje - plik jest uciety
procedure TPreviewFinder.CheckBoxes;
var
  Head: TBytes;
  P, Len: Int64;
  I: Integer;
begin
  P := 0;
  for I := 1 to 64 do
  begin
    if P >= FSource.Size then Exit;
    FCutOff := True;
    if not FSource.Grab(P, 8, Head) then Exit;
    Len := Get32(Head, 0, True);
    if Len = 1 then
    begin
      if not FSource.Grab(P + 8, 8, Head) then Exit;
      if Get32(Head, 0, True) > $FFFF then Exit;
      Len := (Get32(Head, 0, True) shl 32) or Get32(Head, 4, True);
    end;
    FCutOff := P + Len > FSource.Size;
    if FCutOff or (Len < 8) then Exit;
    P := P + Len;
  end;
end;

function TPreviewFinder.Run(ACarveAlways, ARawFile: Boolean): TRecoveredPreviews;
var
  B: TBytes;
  P: Int64;
  I: Integer;
  Big, Enough: Boolean;
  Walk: TJpegWalk;
begin
  B := FSource.Data;
  Walk := WalkJpeg(B, 0);
  FState := Walk.State;
  FMainEnd := Walk.EndPos;
  FRawHeader := TiffByteOrder(B, 0, Big) or HasText(B, 4, 'ftypcrx') or
    HasText(B, 0, 'FUJIFILMCCD-RAW');
  // RAW ze zniszczonym poczatkiem poznaje sie juz tylko po rozszerzeniu
  FContainer := FRawHeader or (ARawFile and (Walk.State = jstNotJpeg));
  // blad jednego etapu nie zabiera wynikow pozostalych
  try
    if (System.Length(B) >= 2) and (B[0] = $FF) and (B[1] = $D8) then
      ScanJpegHeader
    else if TiffByteOrder(B, 0, Big) then
      ScanTiff(0, False)
    else if HasText(B, 4, 'ftypcrx') then
    begin
      // CR3: IFD0 lezy w pudelku CMT1 na poczatku pliku
      CheckBoxes;
      P := FindText(B, 0, Min(Int64(System.Length(B)), Int64(cBlock)), 'CMT1');
      if P >= 0 then
        FOrientation := TiffOrientation(B, P + 4);
    end;
  except
    on Exception do ;
  end;
  try
    Enough := False;
    for I := 0 to FFound.Count - 1 do
      Enough := Enough or not (FFound[I].Partial or IsSmall(FFound[I]));
    if ACarveAlways or not Enough then
      Carve;
  except
    on Exception do ;
  end;

  Result := FFound.ToArray;
  TArray.Sort<TRecoveredPreview>(Result, TComparer<TRecoveredPreview>.Construct(
    function(const L, R: TRecoveredPreview): Integer
    begin
      Result := Ord(L.Origin) - Ord(R.Origin);
      if Result = 0 then
        Result := Ord(L.Partial) - Ord(R.Partial);
      if Result = 0 then
        Result := Ord(IsSmall(L)) - Ord(IsSmall(R));
      if Result = 0 then
        Result := Ord(L.SourceKind = pkRawCarve) - Ord(R.SourceKind = pkRawCarve);
      if Result = 0 then
        Result := Ord(R.Complete) - Ord(L.Complete);
      if Result = 0 then
        Result := CompareValue(Int64(R.Width) * R.Height, Int64(L.Width) * L.Height);
      if Result = 0 then
        Result := CompareValue(L.Offset, R.Offset);
    end));

  // obrot z IFD0 pliku; gdy go nie ma (RAF), z najwiekszego podgladu, ktory
  // zapisal wlasny
  if FOrientation = 0 then
    for I := 0 to High(Result) do
      if Result[I].ExifOrientation > 0 then
      begin
        FOrientation := Result[I].ExifOrientation;
        Break;
      end;
  if FOrientation = 0 then
    FOrientation := 1;
  for I := 0 to High(Result) do
    if Result[I].ExifOrientation = 0 then
      Result[I].ExifOrientation := FOrientation;
end;

// --- wejscia modulu ----------------------------------------------------------

// Koniec obrazu moze lezec za czescia wczytana do pamieci.
function LimitedState(AState: TJpegState; const AInfo: TPreviewScanInfo): TJpegState;
begin
  Result := AState;
  if (Result = jstTruncated) and AInfo.LimitReached and not AInfo.PartialRead then
    Result := jstUnknown;
end;

function RunFinder(ASource: TPreviewSource; ACarveAlways, ARawFile: Boolean;
  var AInfo: TPreviewScanInfo): TRecoveredPreviews;
var
  Finder: TPreviewFinder;
begin
  Finder := TPreviewFinder.Create(ASource);
  try
    Result := Finder.Run(ACarveAlways, ARawFile);
    AInfo.State := Finder.State;
    AInfo.RawHeader := Finder.RawHeader;
    AInfo.CutOff := Finder.CutOff;
  finally
    Finder.Free;
  end;
end;

function RecoverPreviews(const APath: string; out AInfo: TPreviewScanInfo;
  ACarveAlways: Boolean): TRecoveredPreviews;
var
  Source: TPreviewSource;
begin
  Result := nil;
  AInfo := Default(TPreviewScanInfo);
  try
    Source := TPreviewSource.CreateFromFile(APath, AInfo);
    try
      Result := RunFinder(Source, ACarveAlways, IsRawFile(APath), AInfo);
      AInfo.State := LimitedState(AInfo.State, AInfo);
    finally
      Source.Free;
    end;
  except
    on E: Exception do
      AInfo.ErrorText := E.Message;
  end;
end;

function RecoverPreviewsFromBytes(const AData: TBytes;
  ACarveAlways: Boolean): TRecoveredPreviews;
var
  Source: TPreviewSource;
  Info: TPreviewScanInfo;
begin
  Result := nil;
  Info := Default(TPreviewScanInfo);
  try
    Source := TPreviewSource.Create(AData);
    try
      Result := RunFinder(Source, ACarveAlways, False, Info);
    finally
      Source.Free;
    end;
  except
    on Exception do
      Result := nil;
  end;
end;

function CheckJpegBytes(const AData: TBytes): TJpegState;
begin
  Result := WalkJpeg(AData, 0).State;
end;

function CheckJpegFile(const APath: string): TJpegState;
var
  Source: TPreviewSource;
  Info: TPreviewScanInfo;
  FS: TFileStream;
  Head: array[0..1] of Byte;
begin
  Info := Default(TPreviewScanInfo);
  try
    // plik innego rodzaju: bez wczytywania calego
    FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
    try
      if (FS.Read(Head, 2) < 2) or (Head[0] <> $FF) or (Head[1] <> $D8) then
        Exit(jstNotJpeg);
    finally
      FS.Free;
    end;
    Source := TPreviewSource.CreateFromFile(APath, Info);
    try
      Result := LimitedState(CheckJpegBytes(Source.Data), Info);
    finally
      Source.Free;
    end;
  except
    on Exception do
      Result := jstUnknown;
  end;
end;

function JpegGeometry(const APath: string; out AWidth, AHeight, ABlockW, ABlockH,
  AOrientation: Integer): Boolean;
var
  Source: TPreviewSource;
  Info: TPreviewScanInfo;
  B: TBytes;
  Q, D, Next: Int64;
  M: Byte;
  I, N, V: Integer;
begin
  Result := False;
  AWidth := 0;
  AHeight := 0;
  ABlockW := 8;
  ABlockH := 8;
  AOrientation := 1;
  Info := Default(TPreviewScanInfo);
  try
    Source := TPreviewSource.CreateFromFile(APath, Info);
    try
      B := Source.Data;
    finally
      Source.Free;
    end;
    if (System.Length(B) < 4) or (B[0] <> $FF) or (B[1] <> $D8) then Exit;
    AOrientation := Max(1, JpegOrientation(B));
    Q := 2;
    while NextSegment(B, Q, M, D, Next) do
    begin
      if not (M in [$C0..$C2]) then Continue;
      if D + 6 > System.Length(B) then Exit;
      AHeight := Integer(Get16(B, D + 1, True));
      AWidth := Integer(Get16(B, D + 3, True));
      N := B[D + 5];
      if D + 6 + N * 3 > System.Length(B) then Exit;
      // jedna skladowa: blok zawsze 8 x 8
      if N > 1 then
        for I := 0 to N - 1 do
        begin
          V := B[D + 7 + I * 3];
          ABlockW := Max(ABlockW, (V shr 4) * 8);
          ABlockH := Max(ABlockH, (V and 15) * 8);
        end;
      Exit((AWidth > 0) and (AHeight > 0));
    end;
  except
    on Exception do
      Result := False;
  end;
end;

function CmdLineRecover(const ASrc, ADstDir: string): Integer;
const
  cKind: array[TPreviewSourceKind] of string = ('IFD1', 'MPF', 'TIFF/RAW', 'skan');
  cOrigin: array[TPreviewOrigin] of string = ('zdjecie', 'niepewny', 'okladka');
  cPart: array[Boolean] of string = ('', ' niepelny');
  cState: array[TJpegState] of string = ('nie JPEG', 'nieznany', 'caly',
    'uciety', 'obce dane');
var
  Info: TPreviewScanInfo;
  Items: TRecoveredPreviews;
  Log: TStringList;
  FS: TFileStream;
  I: Integer;
  Name: string;
begin
  try
    ForceDirectories(ADstDir);
    Log := TStringList.Create;
    try
      Items := RecoverPreviews(ASrc, Info);
      Log.Add(Format('plik=%d wczytano=%d blad_odczytu=%d limit=%d poczatek=%d uciety_raw=%d stan=%s',
        [Info.FileSize, Info.LoadedSize, Ord(Info.PartialRead),
         Ord(Info.LimitReached), Ord(Info.RawHeader), Ord(Info.CutOff), cState[Info.State]]));
      if Info.ErrorText <> '' then
        Log.Add('blad=' + Info.ErrorText);
      for I := 0 to High(Items) do
      begin
        Name := Format('%s_odzysk_%d.jpg',
          [ChangeFileExt(ExtractFileName(ASrc), ''), I + 1]);
        FS := TFileStream.Create(IncludeTrailingPathDelimiter(ADstDir) + Name, fmCreate);
        try
          FS.WriteBuffer(Items[I].RawBytes[0], System.Length(Items[I].RawBytes));
        finally
          FS.Free;
        end;
        Log.Add(Format('%s|%d|%d|%dx%d|obrot=%d|caly=%d|%s|%s', [cKind[Items[I].SourceKind],
          Items[I].Offset, Items[I].Length, Items[I].Width, Items[I].Height,
          Items[I].ExifOrientation, Ord(Items[I].Complete),
          cOrigin[Items[I].Origin] + cPart[Items[I].Partial], Name]));
      end;
      Log.SaveToFile(IncludeTrailingPathDelimiter(ADstDir) + 'raport.txt', TEncoding.UTF8);
      if Info.ErrorText <> '' then
        Result := 2
      else if System.Length(Items) = 0 then
        Result := 1
      else
        Result := 0;
    finally
      Log.Free;
    end;
  except
    on Exception do
      Result := 2;
  end;
end;

end.
