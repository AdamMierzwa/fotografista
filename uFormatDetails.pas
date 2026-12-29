unit uFormatDetails;

// Szczegoly formatu dla okna informacji o obrazie (2026-12-19): dane, ktore
// zapisuja programy graficzne i skanery, a nie aparat - PNG, GIF i TIFF.
// Czytane tylko naglowki i bloki tekstowe, bez dekodowania obrazu.
//
// PNG (specyfikacja W3C PNG): IHDR (przeplot), tEXt/zTXt/iTXt (slowa
// kluczowe Title, Author, Description, Copyright, Creation Time, Software,
// Comment, Source i dowolne inne), tIME (data ostatniej zmiany), acTL/fcTL
// (animacja APNG: liczba klatek, powtorzenia, opoznienia).
// GIF (GIF89a): wersja, deskryptory obrazow (klatki, przeplot), rozszerzenia
// Graphic Control (opoznienie, przezroczystosc), Comment, Application
// NETSCAPE2.0 / ANIMEXTS1.0 (liczba powtorzen).
// TIFF 6.0: liczba katalogow IFD (strony) oraz znaczniki tekstowe IFD0:
// DocumentName, ImageDescription, PageName, Software, DateTime, Artist,
// HostComputer, Copyright.
//
// Druga grupa (2026-12-19): BMP (wersja naglowka DIB, kanal alfa, przestrzen
// kolorow V4/V5 i sciezka profilu LINK), TGA 2.0 (identyfikator obrazu,
// stopka TRUEVISION-XFILE i obszar rozszerzen: autor, komentarz, data,
// zadanie, program z wersja, proporcje piksela, typ alfy), IFF ILBM (BMHD,
// CMAP, CAMG wg graphics/view.h, CRNG/CCRT, NAME, AUTH, (c), ANNO), retro
// (ZX Spectrum .scr, Koala .koa, DEGAS .pi1-.pc3, NEOchrome .neo, MacPaint .pntg) i SVG (atrybuty
// elementu svg, title/desc, metadane Dublin Core, generator).

interface

const
  // tryb kolorow z naglowka wlasnego czytnika (TFormatDetails.HdrMode)
  fdmNone = 0;
  fdmRGB = 1;
  fdmRGBA = 2;
  fdmGray = 3;
  fdmPalette = 4;

type
  TFormatTextItem = record
    Key, Value: string;
  end;

  TFormatDetails = record
    Container: string;        // nazwa formatu do naglowka Opis zdjecia
    Version: string;          // GIF: 87a/89a; BMP: wersja naglowka; SVG
    Pages: Integer;           // TIFF: liczba stron (katalogow IFD), 0 - nie TIFF
    Frames: Integer;          // animacja GIF/APNG; 0 albo 1 - obraz pojedynczy
    Loops: Integer;           // -1 - brak/jedno odtworzenie, 0 - bez konca, N
    DurationMs: Int64;        // laczny czas klatek
    Interlace: string;        // 'Adam7' (PNG), '*' - tak (GIF), '' - nie
    Transparency: Boolean;    // GIF: kolor przezroczysty
    Software, Computer, Source, DocumentName, PageName: string;
    DateCreated, DateSaved, Comment: string;
    // do sekcji Opis zdjecia, gdy plik nie ma XMP ani IPTC
    Title, Description, Author, Copyright: string;
    Others: TArray<TFormatTextItem>;   // pozostale teksty PNG
    ImageId, Job: string;     // TGA
    ScreenMode: string;       // IFF (CAMG), retro
    Bitplanes: Integer;       // IFF, Atari ST; 0 - brak
    PixelAspect: string;      // TGA, IFF: 'x:y'; '' - kwadratowy albo brak
    ColourCycles: Integer;    // IFF: aktywne zakresy CRNG/CCRT
    MaskKind: Integer;        // IFF: 0 brak, 1 maska, 2 kolor przezroczysty
    TransparentIndex: Integer;
    ColourSpace: string;      // BMP V4/V5: sRGB, Windows, ICC, calibrated, linked
    LinkedProfile: string;    // BMP V5: sciezka profilu w osobnym pliku
    SizeInFile: string;       // SVG: szerokosc i wysokosc z jednostkami
    // z naglowka wlasnego czytnika (TGA, IFF, retro) dla ReadFileImageInfo
    HdrMode: Integer;         // fdm*
    HdrBitDepth, HdrColors: Integer;
    HdrComp: string;          // 'none', 'RLE', 'ByteRun1'...; '' - nieznana
  end;

// Pusty rekord (Loops = -1), gdy plik nie ma takich danych albo jego formatu
// modul nie zna. Bledy odczytu nie sa zglaszane.
function ReadFormatDetails(const APath: string): TFormatDetails;

// True, gdy rekord ma cokolwiek do pokazania w sekcji Szczegoly formatu.
function HasFormatDetails(const D: TFormatDetails): Boolean;

implementation

uses
  System.SysUtils, System.Classes, System.ZLib, System.StrUtils,
  System.RegularExpressions, uRetro;

const
  cMaxText = 64 * 1024;      // dluzsze bloki tekstowe pomijane
  cMaxShown = 500;           // tyle znakow wartosci trafia do okna
  cMaxOthers = 20;
  cMaxGif = 256 * 1024 * 1024;

// Wartosc do jednego wiersza okna: bez znakow sterujacych, przycieta.
function CleanText(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(Result) do
    if Result[I] < ' ' then
      Result[I] := ' ';
  Result := Trim(Result);
  if Length(Result) > cMaxShown then
    Result := Copy(Result, 1, cMaxShown) + '...';
end;

// Poprawny UTF-8 (bez sprawdzania nadmiarowych kodowan).
function IsUtf8(const B: TBytes; AOfs, ALen: Integer): Boolean;
var
  I, N, K: Integer;
begin
  Result := False;
  I := AOfs;
  while I < AOfs + ALen do
  begin
    if B[I] < $80 then N := 0
    else if (B[I] and $E0) = $C0 then N := 1
    else if (B[I] and $F0) = $E0 then N := 2
    else if (B[I] and $F8) = $F0 then N := 3
    else Exit;
    for K := 1 to N do
      if (I + K >= AOfs + ALen) or ((B[I + K] and $C0) <> $80) then Exit;
    Inc(I, N + 1);
  end;
  Result := True;
end;

function Latin1(const B: TBytes; AOfs, ALen: Integer): string;
var
  I: Integer;
begin
  SetLength(Result, ALen);
  for I := 0 to ALen - 1 do
    Result[I + 1] := Char(B[AOfs + I]);
end;

// Tekst z pliku: UTF-8, gdy poprawny, inaczej Latin-1 (PNG tEXt, TIFF ASCII).
function BytesText(const B: TBytes; AOfs, ALen: Integer): string;
begin
  if ALen <= 0 then
    Exit('');
  if IsUtf8(B, AOfs, ALen) then
    Result := TEncoding.UTF8.GetString(B, AOfs, ALen)
  else
    Result := Latin1(B, AOfs, ALen);
end;

function Inflate(const B: TBytes; AOfs: Integer): TBytes;
var
  Src, Dst: TBytesStream;
  Z: TZDecompressionStream;
  Buf: array[0..4095] of Byte;
  N: Integer;
begin
  Result := nil;
  if AOfs >= Length(B) then Exit;
  Src := TBytesStream.Create(Copy(B, AOfs, Length(B) - AOfs));
  Dst := TBytesStream.Create;
  try
    try
      Z := TZDecompressionStream.Create(Src);
      try
        repeat
          N := Z.Read(Buf, SizeOf(Buf));
          if N > 0 then
            Dst.WriteBuffer(Buf, N);
        until (N <= 0) or (Dst.Size > cMaxText);
      finally
        Z.Free;
      end;
      Result := Copy(Dst.Bytes, 0, Dst.Size);
    except
      Result := nil;
    end;
  finally
    Dst.Free;
    Src.Free;
  end;
end;

function IndexOfZero(const B: TBytes; AFrom: Integer): Integer;
begin
  Result := AFrom;
  while (Result < Length(B)) and (B[Result] <> 0) do
    Inc(Result);
  if Result >= Length(B) then
    Result := -1;
end;

procedure AppendTo(var ADst: string; const AValue: string);
begin
  if AValue = '' then Exit;
  if ADst = '' then
    ADst := AValue
  else if Pos(AValue, ADst) = 0 then
    ADst := ADst + '; ' + AValue;
end;

// Tekst ze slowem kluczowym (PNG) w odpowiednie pole.
procedure AddText(var D: TFormatDetails; const AKey, AValue: string);
var
  V: string;
  Item: TFormatTextItem;
begin
  V := CleanText(AValue);
  if (V = '') or (AKey = '') then Exit;
  if SameText(AKey, 'XML:com.adobe.xmp') or StartsText('Raw profile type', AKey) then
    Exit;   // XMP czyta ReadPhotoDescription; surowe profile ImageMagick
  if SameText(AKey, 'Title') then AppendTo(D.Title, V)
  else if SameText(AKey, 'Author') then AppendTo(D.Author, V)
  else if SameText(AKey, 'Description') then AppendTo(D.Description, V)
  else if SameText(AKey, 'Copyright') then AppendTo(D.Copyright, V)
  else if SameText(AKey, 'Creation Time') then AppendTo(D.DateCreated, V)
  else if SameText(AKey, 'Software') then AppendTo(D.Software, V)
  else if SameText(AKey, 'Comment') then AppendTo(D.Comment, V)
  else if SameText(AKey, 'Source') then AppendTo(D.Source, V)
  else if Length(D.Others) < cMaxOthers then
  begin
    Item.Key := CleanText(AKey);
    Item.Value := V;
    D.Others := D.Others + [Item];
  end;
end;

function BE16(const B: TBytes; AOfs: Integer): Integer;
begin
  Result := (B[AOfs] shl 8) or B[AOfs + 1];
end;

function BE32(const B: TBytes; AOfs: Integer): Cardinal;
begin
  Result := (Cardinal(B[AOfs]) shl 24) or (Cardinal(B[AOfs + 1]) shl 16) or
    (Cardinal(B[AOfs + 2]) shl 8) or B[AOfs + 3];
end;

function LE16(const B: TBytes; AOfs: Integer): Integer;
begin
  Result := B[AOfs] or (B[AOfs + 1] shl 8);
end;

function LE32(const B: TBytes; AOfs: Integer): Cardinal;
begin
  Result := B[AOfs] or (Cardinal(B[AOfs + 1]) shl 8) or
    (Cardinal(B[AOfs + 2]) shl 16) or (Cardinal(B[AOfs + 3]) shl 24);
end;

// Tekst o stalej dlugosci zakonczony zerem (TGA, IFF, NEOchrome).
function FixedText(const B: TBytes; AOfs, AMax: Integer): string;
var
  L: Integer;
begin
  L := 0;
  while (L < AMax) and (AOfs + L < Length(B)) and (B[AOfs + L] <> 0) do
    Inc(L);
  Result := CleanText(BytesText(B, AOfs, L));
end;

{ PNG }

procedure ReadPngChunk(var D: TFormatDetails; const AType: string;
  const B: TBytes; var ADelayMs: Int64; var AFcTL: Integer);
var
  Z, Z2, Z3, Num, Den, Plays: Integer;
  Txt: TBytes;
begin
  if AType = 'IHDR' then
  begin
    if (Length(B) >= 13) and (B[12] = 1) then
      D.Interlace := 'Adam7';
  end
  else if AType = 'tEXt' then
  begin
    Z := IndexOfZero(B, 0);
    if Z > 0 then
      AddText(D, Latin1(B, 0, Z), BytesText(B, Z + 1, Length(B) - Z - 1));
  end
  else if AType = 'zTXt' then
  begin
    Z := IndexOfZero(B, 0);
    if (Z > 0) and (Z + 2 < Length(B)) and (B[Z + 1] = 0) then
    begin
      Txt := Inflate(B, Z + 2);
      AddText(D, Latin1(B, 0, Z), BytesText(Txt, 0, Length(Txt)));
    end;
  end
  else if AType = 'iTXt' then
  begin
    // slowo\0 flaga metoda jezyk\0 slowo_przetlumaczone\0 tekst (UTF-8)
    Z := IndexOfZero(B, 0);
    if (Z <= 0) or (Z + 3 > Length(B)) then Exit;
    Z2 := IndexOfZero(B, Z + 3);
    if Z2 < 0 then Exit;
    Z3 := IndexOfZero(B, Z2 + 1);
    if Z3 < 0 then Exit;
    if B[Z + 1] = 1 then
    begin
      if B[Z + 2] <> 0 then Exit;
      Txt := Inflate(B, Z3 + 1);
    end
    else
      Txt := Copy(B, Z3 + 1, Length(B) - Z3 - 1);
    AddText(D, Latin1(B, 0, Z), BytesText(Txt, 0, Length(Txt)));
  end
  else if AType = 'tIME' then
  begin
    if Length(B) >= 7 then
      D.DateSaved := Format('%.4d-%.2d-%.2d %.2d:%.2d:%.2d',
        [BE16(B, 0), B[2], B[3], B[4], B[5], B[6]]);
  end
  else if AType = 'acTL' then
  begin
    if Length(B) >= 8 then
    begin
      D.Frames := Integer(BE32(B, 0));
      Plays := Integer(BE32(B, 4));
      if Plays = 0 then
        D.Loops := 0
      else if Plays > 1 then
        D.Loops := Plays - 1;
    end;
  end
  else if AType = 'fcTL' then
  begin
    if Length(B) >= 26 then
    begin
      Num := BE16(B, 20);
      Den := BE16(B, 22);
      if Den = 0 then Den := 100;
      Inc(ADelayMs, Round(Num * 1000 / Den));
      Inc(AFcTL);
    end;
  end;
end;

procedure ReadPng(FS: TStream; var D: TFormatDetails);
var
  H: array[0..7] of Byte;
  Len: Cardinal;
  Typ: string;
  B: TBytes;
  Size, ChunkPos: Int64;
  DelayMs: Int64;
  FcTL, I: Integer;
begin
  D.Container := 'PNG';
  Size := FS.Size;
  ChunkPos := 8;
  DelayMs := 0;
  FcTL := 0;
  while ChunkPos + 12 <= Size do
  begin
    FS.Position := ChunkPos;
    if FS.Read(H, 8) <> 8 then Break;
    Len := (Cardinal(H[0]) shl 24) or (Cardinal(H[1]) shl 16) or
      (Cardinal(H[2]) shl 8) or H[3];
    SetLength(Typ, 4);
    for I := 0 to 3 do
      Typ[I + 1] := Char(H[4 + I]);
    if Int64(Len) > Size - ChunkPos - 12 then Break;
    if Typ = 'IEND' then Break;
    if ((Typ = 'IHDR') or (Typ = 'tEXt') or (Typ = 'zTXt') or (Typ = 'iTXt') or
        (Typ = 'tIME') or (Typ = 'acTL') or (Typ = 'fcTL')) and (Len <= cMaxText) then
    begin
      SetLength(B, Len);
      if Len > 0 then
        FS.ReadBuffer(B[0], Len);
      ReadPngChunk(D, Typ, B, DelayMs, FcTL);
    end;
    ChunkPos := ChunkPos + 12 + Len;
  end;
  if (D.Frames > 1) and (FcTL > 0) then
    D.DurationMs := DelayMs;
end;

{ GIF }

procedure ReadGif(const B: TBytes; var D: TFormatDetails);
var
  P, N, Flags, Delay, Frames: Integer;
  Total: Int64;
  Ext: Byte;
  Txt: TBytes;
  AppId: string;

  // przeskok podblokow; ACollect - zebranie ich tresci (komentarz)
  function SkipBlocks(var AP: Integer; ACollect: Boolean; var AData: TBytes): Boolean;
  var
    L: Integer;
  begin
    Result := False;
    while AP < Length(B) do
    begin
      L := B[AP];
      Inc(AP);
      if L = 0 then Exit(True);
      if AP + L > Length(B) then Exit;
      if ACollect and (Length(AData) < cMaxText) then
        AData := AData + Copy(B, AP, L);
      Inc(AP, L);
    end;
  end;

begin
  if Length(B) < 13 then Exit;
  D.Version := Latin1(B, 3, 3);
  P := 13;
  Flags := B[10];
  if (Flags and $80) <> 0 then
    Inc(P, 3 * (1 shl ((Flags and 7) + 1)));
  Frames := 0;
  Total := 0;
  Txt := nil;
  while P < Length(B) do
  begin
    case B[P] of
      $2C:   // obraz
        begin
          if P + 10 > Length(B) then Break;
          Inc(Frames);
          Flags := B[P + 9];
          if (Flags and $40) <> 0 then
            D.Interlace := '*';
          Inc(P, 10);
          if (Flags and $80) <> 0 then
            Inc(P, 3 * (1 shl ((Flags and 7) + 1)));
          Inc(P);   // minimalny rozmiar kodu LZW
          if not SkipBlocks(P, False, Txt) then Break;
        end;
      $21:   // rozszerzenie
        begin
          if P + 2 > Length(B) then Break;
          Ext := B[P + 1];
          Inc(P, 2);
          if (Ext = $F9) and (P + 5 <= Length(B)) and (B[P] >= 4) then
          begin
            Delay := B[P + 2] or (B[P + 3] shl 8);
            Inc(Total, Delay * 10);
            if (B[P + 1] and 1) <> 0 then
              D.Transparency := True;
          end
          else if Ext = $FE then
          begin
            Txt := nil;
            N := P;
            if not SkipBlocks(N, True, Txt) then Break;
            AppendTo(D.Comment, CleanText(BytesText(Txt, 0, Length(Txt))));
            P := N;
            Continue;
          end
          else if (Ext = $FF) and (P + 12 <= Length(B)) and (B[P] = 11) then
          begin
            AppId := Latin1(B, P + 1, 11);
            N := P + 12;
            if ((AppId = 'NETSCAPE2.0') or (AppId = 'ANIMEXTS1.0')) and
               (N + 4 <= Length(B)) and (B[N] >= 3) and (B[N + 1] = 1) then
              D.Loops := B[N + 2] or (B[N + 3] shl 8);
          end;
          if not SkipBlocks(P, False, Txt) then Break;
        end;
      $3B: Break;
    else
      Break;
    end;
  end;
  if Frames > 1 then
  begin
    D.Frames := Frames;
    if Total > 0 then
      D.DurationMs := Total;
  end
  else
    D.Loops := -1;   // pojedynczy obraz: powtorzenia bez znaczenia
end;

{ TIFF }

procedure ReadTiff(FS: TStream; var D: TFormatDetails);
var
  H: array[0..7] of Byte;
  BE: Boolean;
  Size, Off: Int64;
  Cnt, I, Tag, Typ, Pages: Integer;
  Count, ValOff: Cardinal;
  Ent, Val: TBytes;
  W: array[0..3] of Byte;
  S: string;

  function U16(const A: TBytes; AOfs: Integer): Integer;
  begin
    if BE then
      Result := (A[AOfs] shl 8) or A[AOfs + 1]
    else
      Result := A[AOfs] or (A[AOfs + 1] shl 8);
  end;

  function U32(const A: TBytes; AOfs: Integer): Cardinal;
  begin
    if BE then
      Result := (Cardinal(A[AOfs]) shl 24) or (Cardinal(A[AOfs + 1]) shl 16) or
        (Cardinal(A[AOfs + 2]) shl 8) or A[AOfs + 3]
    else
      Result := A[AOfs] or (Cardinal(A[AOfs + 1]) shl 8) or
        (Cardinal(A[AOfs + 2]) shl 16) or (Cardinal(A[AOfs + 3]) shl 24);
  end;

  // tekst ASCII z wieloma czesciami rozdzielonymi zerem (Copyright: fotograf\0redakcja)
  function AsciiValue(const A: TBytes): string;
  var
    K, Start: Integer;
    Part: string;
  begin
    Result := '';
    Start := 0;
    for K := 0 to Length(A) do
      if (K = Length(A)) or (A[K] = 0) then
      begin
        Part := CleanText(BytesText(A, Start, K - Start));
        if Part <> '' then
          AppendTo(Result, Part);
        Start := K + 1;
      end;
  end;

begin
  Size := FS.Size;
  FS.Position := 0;
  if FS.Read(H, 8) <> 8 then Exit;
  BE := H[0] = Ord('M');
  SetLength(Val, 8);
  Move(H, Val[0], 8);
  if U16(Val, 2) <> 42 then Exit;   // BigTIFF (43) pomijany
  D.Container := 'TIFF';
  Off := U32(Val, 4);
  Pages := 0;
  while (Off >= 8) and (Off + 6 <= Size) and (Pages < 10000) do
  begin
    FS.Position := Off;
    SetLength(Val, 2);
    FS.ReadBuffer(Val[0], 2);
    Cnt := U16(Val, 0);
    if Off + 2 + Int64(Cnt) * 12 + 4 > Size then Break;
    Inc(Pages);
    if Pages = 1 then
    begin
      SetLength(Ent, Cnt * 12);
      if Cnt > 0 then
        FS.ReadBuffer(Ent[0], Cnt * 12);
      for I := 0 to Cnt - 1 do
      begin
        Tag := U16(Ent, I * 12);
        Typ := U16(Ent, I * 12 + 2);
        Count := U32(Ent, I * 12 + 4);
        if (Typ <> 2) or (Count = 0) or (Count > cMaxText) then Continue;
        if not ((Tag = $010D) or (Tag = $010E) or (Tag = $011D) or (Tag = $0131) or
                (Tag = $0132) or (Tag = $013B) or (Tag = $013C) or (Tag = $8298)) then
          Continue;
        if Count <= 4 then
          Val := Copy(Ent, I * 12 + 8, Count)
        else
        begin
          ValOff := U32(Ent, I * 12 + 8);
          if Int64(ValOff) + Count > Size then Continue;
          SetLength(Val, Count);
          FS.Position := ValOff;
          FS.ReadBuffer(Val[0], Count);
        end;
        S := AsciiValue(Val);
        if S = '' then Continue;
        case Tag of
          $010D: D.DocumentName := S;
          $010E: D.Description := S;
          $011D: D.PageName := S;
          $0131: D.Software := S;
          $0132:
            begin
              // 'RRRR:MM:DD GG:MM:SS' -> 'RRRR-MM-DD GG:MM:SS'
              if (Length(S) >= 10) and (S[5] = ':') and (S[8] = ':') then
              begin
                S[5] := '-';
                S[8] := '-';
              end;
              D.DateSaved := S;
            end;
          $013B: D.Author := S;
          $013C: D.Computer := S;
          $8298: D.Copyright := S;
        end;
      end;
    end;
    FS.Position := Off + 2 + Int64(Cnt) * 12;
    FS.ReadBuffer(W, 4);
    SetLength(Val, 4);
    Move(W, Val[0], 4);
    if Int64(U32(Val, 0)) = Off then Break;
    Off := U32(Val, 0);
  end;
  D.Pages := Pages;
end;

{ BMP }

procedure ReadBmp(FS: TStream; var D: TFormatDetails);
var
  B, P: TBytes;
  N, HSize, Comp: Integer;
  Cs, PData, PSize: Cardinal;
begin
  SetLength(B, 14 + 124);
  FS.Position := 0;
  N := FS.Read(B[0], Length(B));
  if N < 18 then Exit;
  HSize := Integer(LE32(B, 14));
  case HSize of
    12: D.Version := 'OS/2 1.x';
    16, 64: D.Version := 'OS/2 2.x';
    40: D.Version := 'Windows 3';
    52: D.Version := 'Windows 3 (V2)';
    56: D.Version := 'Windows 3 (V3)';
    108: D.Version := 'Windows 4';
    124: D.Version := 'Windows 5';
  end;
  if (HSize < 40) or (N < 14 + HSize) then Exit;
  // kanal alfa: maska alfy po maskach RGB (BI_BITFIELDS od V3,
  // BI_ALPHABITFIELDS przy dowolnym naglowku) - w obu razach bajty 66..69
  Comp := Integer(LE32(B, 30));
  if (((HSize >= 56) and (Comp = 3)) or (Comp = 6)) and (N >= 70) and
     (LE32(B, 66) <> 0) then
    D.Transparency := True;
  if HSize < 108 then Exit;
  Cs := LE32(B, 70);
  case Cs of
    0: D.ColourSpace := 'calibrated';             // LCS_CALIBRATED_RGB
    $73524742: D.ColourSpace := 'sRGB';           // 'sRGB'
    $57696E20: D.ColourSpace := 'Windows';        // 'Win '
    $4D424544: D.ColourSpace := 'ICC';            // 'MBED'
    $4C494E4B:                                    // 'LINK'
      begin
        D.ColourSpace := 'linked';
        if HSize >= 124 then
        begin
          PData := LE32(B, 14 + 112);
          PSize := LE32(B, 14 + 116);
          if (PSize > 0) and (PSize <= 1024) and
             (14 + Int64(PData) + PSize <= FS.Size) then
          begin
            SetLength(P, PSize);
            FS.Position := 14 + Int64(PData);
            FS.ReadBuffer(P[0], PSize);
            D.LinkedProfile := FixedText(P, 0, PSize);
          end;
        end;
      end;
  end;
end;

{ TGA }

procedure ReadTga(FS: TStream; var D: TFormatDetails);
var
  H, F, E, Id: TBytes;
  Size, ExtOff: Int64;
  IdLen, Typ, Depth, AlphaBits, Ver, Num, Den, K: Integer;
  S, Lines: string;
begin
  Size := FS.Size;
  if Size < 18 then Exit;
  SetLength(H, 18);
  FS.Position := 0;
  FS.ReadBuffer(H[0], 18);
  Typ := H[2];
  if not (Typ in [1, 2, 3, 9, 10, 11]) then Exit;
  D.Container := 'TGA';
  IdLen := H[0];
  Depth := H[16];
  AlphaBits := H[17] and $0F;
  case Typ of
    1, 9:
      begin
        D.HdrMode := fdmPalette;
        D.HdrColors := LE16(H, 5);
      end;
    2, 10:
      if (AlphaBits > 0) and ((Depth = 32) or (Depth = 16)) then
        D.HdrMode := fdmRGBA
      else
        D.HdrMode := fdmRGB;
    3, 11: D.HdrMode := fdmGray;
  end;
  D.HdrBitDepth := Depth;
  if Typ >= 9 then
    D.HdrComp := 'RLE'
  else
    D.HdrComp := 'none';

  // identyfikator obrazu: tylko tekst (bywa w nim zapisany kod binarny)
  if (IdLen > 0) and (18 + IdLen <= Size) then
  begin
    SetLength(Id, IdLen);
    FS.ReadBuffer(Id[0], IdLen);
    K := 0;
    while (K < IdLen) and (Id[K] >= 32) do
      Inc(K);
    if (K = IdLen) or (Id[K] = 0) then
      D.ImageId := FixedText(Id, 0, K);
  end;

  // stopka TGA 2.0 i obszar rozszerzen (495 B)
  if Size >= 18 + 26 then
  begin
    SetLength(F, 26);
    FS.Position := Size - 26;
    FS.ReadBuffer(F[0], 26);
    if Latin1(F, 8, 16) = 'TRUEVISION-XFILE' then
    begin
      ExtOff := LE32(F, 0);
      if (ExtOff >= 18) and (ExtOff + 495 <= Size - 26) then
      begin
        SetLength(E, 495);
        FS.Position := ExtOff;
        FS.ReadBuffer(E[0], 495);
        if LE16(E, 0) >= 495 then
        begin
          D.Author := FixedText(E, 2, 41);
          // komentarz: cztery wiersze po 80 znakow i zero
          Lines := '';
          for K := 0 to 3 do
          begin
            S := FixedText(E, 43 + K * 81, 81);
            if S <> '' then
              if Lines = '' then Lines := S else Lines := Lines + ' ' + S;
          end;
          D.Comment := CleanText(Lines);
          // data: miesiac, dzien, rok, godzina, minuta, sekunda
          if (LE16(E, 371) > 0) and (LE16(E, 367) in [1..12]) then
            D.DateSaved := Format('%.4d-%.2d-%.2d %.2d:%.2d:%.2d',
              [LE16(E, 371), LE16(E, 367), LE16(E, 369), LE16(E, 373),
               LE16(E, 375), LE16(E, 377)]);
          D.Job := FixedText(E, 379, 41);
          if (D.Job <> '') and ((LE16(E, 420) > 0) or (LE16(E, 422) > 0) or
             (LE16(E, 424) > 0)) then
            D.Job := D.Job + Format(' (%d:%.2d:%.2d)',
              [LE16(E, 420), LE16(E, 422), LE16(E, 424)]);
          // program: nazwa, wersja x100 i litera
          S := FixedText(E, 426, 41);
          Ver := LE16(E, 467);
          if (S <> '') and (Ver > 0) then
          begin
            S := S + Format(' %d.%.2d', [Ver div 100, Ver mod 100]);
            if CharInSet(Char(E[469]), ['a'..'z', 'A'..'Z']) then
              S := S + Char(E[469]);
          end;
          D.Software := S;
          Num := LE16(E, 474);
          Den := LE16(E, 476);
          if (Num > 0) and (Den > 0) and (Num <> Den) then
            D.PixelAspect := Format('%d:%d', [Num, Den]);
          // typ alfy: 3 - alfa, 4 - alfa przemnozona; 0..2 - bajty bez znaczenia
          if (D.HdrMode = fdmRGBA) and (E[494] < 3) then
            D.HdrMode := fdmRGB;
        end;
      end;
    end;
  end;
  D.Transparency := D.HdrMode = fdmRGBA;
end;

{ IFF ILBM }

procedure ReadIff(FS: TStream; var D: TFormatDetails);
var
  H: array[0..11] of Byte;
  B: TBytes;
  Size, Limit, P: Int64;
  Len, Camg: Cardinal;
  Id, S: string;
  Planes, Masking, Comp, XAsp, YAsp, Colors, Cycles, K: Integer;
  HasBmhd, HasCamg, Ham, Ehb: Boolean;
begin
  Size := FS.Size;
  FS.Position := 0;
  if FS.Read(H, 12) <> 12 then Exit;
  if (Chr(H[8]) + Chr(H[9]) + Chr(H[10]) + Chr(H[11])) <> 'ILBM' then Exit;
  D.Container := 'IFF';
  Limit := 8 + Int64((Cardinal(H[4]) shl 24) or (Cardinal(H[5]) shl 16) or
    (Cardinal(H[6]) shl 8) or H[7]);
  if Limit > Size then
    Limit := Size;
  Planes := 0;
  Masking := 0;
  Comp := 0;
  XAsp := 0;
  YAsp := 0;
  Colors := 0;
  Cycles := 0;
  Camg := 0;
  HasBmhd := False;
  HasCamg := False;
  P := 12;
  while P + 8 <= Limit do
  begin
    FS.Position := P;
    FS.ReadBuffer(H, 8);
    Id := Chr(H[0]) + Chr(H[1]) + Chr(H[2]) + Chr(H[3]);
    Len := (Cardinal(H[4]) shl 24) or (Cardinal(H[5]) shl 16) or
      (Cardinal(H[6]) shl 8) or H[7];
    if Int64(Len) > Limit - P - 8 then Break;
    if Id = 'CMAP' then
      Colors := Integer(Len div 3)
    else if (Len <= cMaxText) and ((Id = 'BMHD') or (Id = 'CAMG') or
            (Id = 'CRNG') or (Id = 'CCRT') or (Id = 'NAME') or (Id = 'AUTH') or
            (Id = '(c) ') or (Id = 'ANNO')) then
    begin
      SetLength(B, Len);
      if Len > 0 then
        FS.ReadBuffer(B[0], Len);
      if (Id = 'BMHD') and (Len >= 20) then
      begin
        HasBmhd := True;
        Planes := B[8];
        Masking := B[9];
        Comp := B[10];
        D.TransparentIndex := BE16(B, 12);
        XAsp := B[14];
        YAsp := B[15];
      end
      else if (Id = 'CAMG') and (Len >= 4) then
      begin
        HasCamg := True;
        Camg := BE32(B, 0);
      end
      else if (Id = 'CRNG') and (Len >= 8) then
      begin
        // RNG_ACTIVE = 1; szybkosc 0 i 36 to zakres wylaczony
        if ((BE16(B, 4) and 1) <> 0) and (BE16(B, 2) <> 0) and
           (BE16(B, 2) <> 36) and (B[6] < B[7]) then
          Inc(Cycles);
      end
      else if (Id = 'CCRT') and (Len >= 4) then
      begin
        if (BE16(B, 0) <> 0) and (B[2] < B[3]) then
          Inc(Cycles);
      end
      else
      begin
        S := FixedText(B, 0, Integer(Len));
        if Id = 'NAME' then AppendTo(D.Title, S)
        else if Id = 'AUTH' then AppendTo(D.Author, S)
        else if Id = '(c) ' then AppendTo(D.Copyright, S)
        else AppendTo(D.Comment, S);
      end;
    end;
    P := P + 8 + Len + (Len and 1);
  end;
  if not HasBmhd then Exit;

  // tryb ekranu z CAMG (graphics/view.h): tylko monitory Amigi (identyfikator
  // monitora 0..$A w starszym slowie), inne tryby to karty graficzne
  Ham := False;
  Ehb := False;
  if HasCamg and ((Camg shr 16) <= $A) then
  begin
    Ham := (Camg and $800) <> 0;
    Ehb := (Camg and $80) <> 0;
    S := '';
    if Ham then
      AppendTo(S, 'HAM' + IntToStr(Planes));
    if Ehb then
      AppendTo(S, 'EHB');
    if (Camg and $8000) <> 0 then
      AppendTo(S, 'Hires')
    else if (Camg and $20) <> 0 then
      AppendTo(S, 'SuperHires')
    else
      AppendTo(S, 'Lores');
    if (Camg and $4) <> 0 then
      AppendTo(S, 'Lace');
    D.ScreenMode := StringReplace(S, '; ', ', ', [rfReplaceAll]);
  end;
  D.Bitplanes := Planes;
  case Masking of
    1, 3: D.MaskKind := 1;
    2: D.MaskKind := 2;
  end;
  if (XAsp > 0) and (YAsp > 0) and (XAsp <> YAsp) then
    D.PixelAspect := Format('%d:%d', [XAsp, YAsp]);
  D.ColourCycles := Cycles;

  if Ham or (Planes > 8) then
    D.HdrMode := fdmRGB
  else
  begin
    D.HdrMode := fdmPalette;
    K := 1 shl Planes;
    if Ehb then
      D.HdrColors := 64
    else if (Colors > 0) and (Colors < K) then
      D.HdrColors := Colors
    else
      D.HdrColors := K;
  end;
  D.HdrBitDepth := Planes;
  case Comp of
    0: D.HdrComp := 'none';
    1: D.HdrComp := 'ByteRun1';
    2: D.HdrComp := 'Vertical RLE';
  end;
end;

{ Retro }

procedure ReadRetro(FS: TStream; const AExt: string; var D: TFormatDetails);
var
  B: TBytes;
  Res: Integer;
  S: string;
  Compressed: Boolean;
begin
  Compressed := False;
  if AExt = '.scr' then
  begin
    if FS.Size <> 6912 then Exit;
    D.Computer := 'ZX Spectrum';
    D.ScreenMode := '256 × 192';
    D.HdrColors := 15;   // 8 kolorow w dwoch jasnosciach, czarny wspolny
  end
  else if AExt = '.koa' then
  begin
    if (FS.Size < 10002) or (FS.Size > 10240) then Exit;
    D.Computer := 'Commodore 64';
    D.ScreenMode := 'Multicolor 160 × 200';
    D.Software := 'Koala Painter';
    D.HdrColors := 16;
  end
  else
  begin
    // DEGAS: slowo rozdzielczosci na poczatku; NEOchrome: po slowie flagi
    if FS.Size < 128 then Exit;
    SetLength(B, 128);
    FS.Position := 0;
    FS.ReadBuffer(B[0], 128);
    if IsDegasExt(AExt) then
    begin
      Res := BE16(B, 0);
      Compressed := Res >= $8000;   // DEGAS Elite
      Res := Res and 3;
      D.Software := 'DEGAS';
    end
    else
    begin
      Res := BE16(B, 2);
      D.Software := 'NEOchrome';
      // nazwa pliku 8+3 zapisana przez program; zwykle same spacje i kropka
      S := Trim(FixedText(B, 36, 12));
      if (S <> '') and (S <> '.') then
        D.DocumentName := S;
    end;
    D.Computer := 'Atari ST';
    case Res of
      0: begin D.ScreenMode := 'ST Low 320 × 200'; D.Bitplanes := 4; end;
      1: begin D.ScreenMode := 'ST Medium 640 × 200'; D.Bitplanes := 2; D.PixelAspect := '1:2'; end;
      2: begin D.ScreenMode := 'ST High 640 × 400'; D.Bitplanes := 1; end;
    end;
    if D.Bitplanes > 0 then
    begin
      D.HdrColors := 1 shl D.Bitplanes;
      D.HdrBitDepth := D.Bitplanes;
    end;
  end;
  if D.HdrColors > 0 then
  begin
    D.HdrMode := fdmPalette;
    if Compressed then
      D.HdrComp := 'PackBits'
    else
      D.HdrComp := 'none';
  end;
end;

{ SVG }

// Tekst elementu XML: bez znacznikow i CDATA, z rozwinietymi encjami.
function XmlText(const S: string): string;
var
  M: TMatch;
  R: string;
  Code: Integer;
begin
  R := TRegEx.Replace(S, '<!\[CDATA\[([\s\S]*?)\]\]>', '$1');
  R := TRegEx.Replace(R, '<[^>]*>', ' ');
  M := TRegEx.Match(R, '&#(x[0-9A-Fa-f]+|[0-9]+);');
  while M.Success do
  begin
    if StartsText('x', M.Groups[1].Value) then
      Code := StrToIntDef('$' + Copy(M.Groups[1].Value, 2, MaxInt), 32)
    else
      Code := StrToIntDef(M.Groups[1].Value, 32);
    if (Code < 32) or (Code > $FFFF) then
      Code := 32;
    R := StringReplace(R, M.Value, Char(Code), [rfReplaceAll]);
    M := TRegEx.Match(R, '&#(x[0-9A-Fa-f]+|[0-9]+);');
  end;
  R := StringReplace(R, '&lt;', '<', [rfReplaceAll]);
  R := StringReplace(R, '&gt;', '>', [rfReplaceAll]);
  R := StringReplace(R, '&quot;', '"', [rfReplaceAll]);
  R := StringReplace(R, '&apos;', '''', [rfReplaceAll]);
  R := StringReplace(R, '&amp;', '&', [rfReplaceAll]);
  Result := CleanText(TRegEx.Replace(R, '\s+', ' '));
end;

procedure ReadSvg(FS: TStream; var D: TFormatDetails);
const
  cMaxSvgHead = 512 * 1024;
var
  B: TBytes;
  Txt, Root, W, H, Meta: string;
  M: TMatch;

  function Attr(const AName: string): string;
  var
    AM: TMatch;
  begin
    // wartosc w cudzyslowie albo w apostrofach - osobno, bez grup opcjonalnych
    AM := TRegEx.Match(Root, '\s' + AName + '\s*=\s*"([^"]*)"');
    if not AM.Success then
      AM := TRegEx.Match(Root, '\s' + AName + '\s*=\s*''([^'']*)''');
    if not AM.Success then
      Exit('');
    Result := XmlText(AM.Groups[1].Value);
  end;

  function Element(const ASrc, APattern: string): string;
  var
    EM: TMatch;
  begin
    EM := TRegEx.Match(ASrc, APattern);
    if EM.Success then
      Result := XmlText(EM.Groups[1].Value)
    else
      Result := '';
  end;

  // jednostka inna niz piksel: wymiary w pliku maja sens obok wymiarow obrazu
  function HasUnit(const AValue: string): Boolean;
  begin
    Result := TRegEx.IsMatch(AValue, '^[0-9.]+\s*(mm|cm|in|pt|pc|em|ex)$');
  end;

begin
  SetLength(B, FS.Size);
  if Length(B) > cMaxSvgHead then
    SetLength(B, cMaxSvgHead);
  if Length(B) = 0 then Exit;
  FS.Position := 0;
  FS.ReadBuffer(B[0], Length(B));
  Txt := BytesText(B, 0, Length(B));
  M := TRegEx.Match(Txt, '<svg\b[^>]*>');
  if not M.Success then Exit;
  D.Container := 'SVG';
  Root := M.Value;
  D.Version := Attr('version');
  W := Attr('width');
  H := Attr('height');
  if (W <> '') and (H <> '') and (HasUnit(W) or HasUnit(H)) then
    D.SizeInFile := W + ' × ' + H;
  D.DocumentName := Attr('sodipodi:docname');

  // program: Inkscape w atrybucie, Illustrator i inne w komentarzu Generator
  W := Attr('inkscape:version');
  if W <> '' then
    D.Software := 'Inkscape ' + Trim(Copy(W + ' ', 1, Pos(' ', W + ' ') - 1))
  else
  begin
    W := Element(Txt, '<!--\s*Generator:\s*([^,>]*?)\s*(?:,|-->)');
    if W <> '' then
      D.Software := W
    else if ContainsText(Txt, 'Created with Inkscape') then
      D.Software := 'Inkscape';
  end;

  D.Title := Element(Txt, '<title\b[^>]*>([\s\S]*?)</title>');
  D.Description := Element(Txt, '<desc\b[^>]*>([\s\S]*?)</desc>');

  // metadane Dublin Core (Inkscape: Metadane dokumentu)
  M := TRegEx.Match(Txt, '<metadata\b[^>]*>([\s\S]*?)</metadata>');
  if M.Success then
  begin
    Meta := M.Groups[1].Value;
    D.Author := Element(Meta, '<dc:creator\b[^>]*>[\s\S]*?<dc:title>([\s\S]*?)</dc:title>');
    D.Copyright := Element(Meta, '<dc:rights\b[^>]*>[\s\S]*?<dc:title>([\s\S]*?)</dc:title>');
    if D.Description = '' then
      D.Description := Element(Meta, '<dc:description>([\s\S]*?)</dc:description>');
    D.DateCreated := Element(Meta, '<dc:date>([\s\S]*?)</dc:date>');
    if D.Title = '' then
    begin
      // tytul dziela, nie nazwa autora (dc:title w cc:Agent)
      Meta := TRegEx.Replace(Meta, '<cc:Agent\b[\s\S]*?</cc:Agent>', '');
      D.Title := Element(Meta, '<dc:title>([\s\S]*?)</dc:title>');
    end;
  end;
end;

function ReadFormatDetails(const APath: string): TFormatDetails;
var
  FS: TFileStream;
  Sig: array[0..7] of Byte;
  N: Integer;
  B: TBytes;
  Ext: string;
begin
  Result := Default(TFormatDetails);
  Result.Loops := -1;
  if (APath = '') or not FileExists(APath) then Exit;
  Ext := LowerCase(ExtractFileExt(APath));
  try
    FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
    try
      N := FS.Read(Sig, SizeOf(Sig));
      if N < 6 then Exit;
      if (Ext = '.scr') or (Ext = '.koa') or IsDegasExt(Ext) or (Ext = '.neo') then
        ReadRetro(FS, Ext, Result)
      else if Ext = '.tga' then
        ReadTga(FS, Result)
      else if Ext = '.svg' then
        ReadSvg(FS, Result)
      else if (N = 8) and (Sig[0] = $89) and (Sig[1] = Ord('P')) and (Sig[2] = Ord('N')) and
         (Sig[3] = Ord('G')) then
        ReadPng(FS, Result)
      else if (Sig[0] = Ord('G')) and (Sig[1] = Ord('I')) and (Sig[2] = Ord('F')) then
      begin
        if FS.Size <= cMaxGif then
        begin
          SetLength(B, FS.Size);
          FS.Position := 0;
          FS.ReadBuffer(B[0], Length(B));
          ReadGif(B, Result);
        end;
      end
      else if (N = 8) and (((Sig[0] = Ord('I')) and (Sig[1] = Ord('I'))) or
              ((Sig[0] = Ord('M')) and (Sig[1] = Ord('M')))) then
        ReadTiff(FS, Result)
      else if (Sig[0] = Ord('B')) and (Sig[1] = Ord('M')) then
        ReadBmp(FS, Result)
      else if (N = 8) and (Sig[0] = Ord('F')) and (Sig[1] = Ord('O')) and
              (Sig[2] = Ord('R')) and (Sig[3] = Ord('M')) then
        ReadIff(FS, Result)
      else if IsMacPaintExt(Ext) or IsMacPaintFile(APath) then
      begin
        Result.Computer := 'Macintosh';
        Result.Software := 'MacPaint';
        Result.HdrMode := fdmPalette;
        Result.HdrColors := 2;
        Result.HdrBitDepth := 1;
        Result.HdrComp := 'PackBits';
      end;
    finally
      FS.Free;
    end;
  except
    // uszkodzony plik: to, co udalo sie odczytac
  end;
end;

function HasFormatDetails(const D: TFormatDetails): Boolean;
begin
  Result := (D.Version <> '') or (D.Pages > 0) or (D.Frames > 1) or
    (D.Interlace <> '') or D.Transparency or (D.Software <> '') or
    (D.Computer <> '') or (D.Source <> '') or (D.DocumentName <> '') or
    (D.PageName <> '') or (D.DateCreated <> '') or (D.DateSaved <> '') or
    (D.Comment <> '') or (Length(D.Others) > 0) or (D.ImageId <> '') or
    (D.Job <> '') or (D.ScreenMode <> '') or (D.Bitplanes > 0) or
    (D.PixelAspect <> '') or (D.ColourCycles > 0) or (D.MaskKind > 0) or
    (D.ColourSpace <> '') or (D.SizeInFile <> '');
end;

end.
