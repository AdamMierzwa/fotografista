unit uPhotoExtras;

// Dodatki schowane w pliku zdjecia (2026-12-25), dla okna Informacja o obrazie:
// film (Motion Photo), mapa HDR (gain map) i zapis o pochodzeniu (C2PA oraz
// DigitalSourceType z XMP). Zapis w programie filmu, mapy ani C2PA nie przenosi.
// Liczy sie sama tresc pliku, nie opis w XMP: inne programy zostawiaja opis
// filmu albo mapy, ktorych juz nie ma. Podpis C2PA nie jest sprawdzany.
//
// JPEG: film i mapa leza za koncem glownego obrazu (FF D9). Drugi obraz bez
// znacznika mapy to zwykly podglad (Canon, Sony, Fuji). Film Samsunga bez
// opisu w XMP jest rozpoznawany po naglowku MP4.
// HEIC, AVIF: film w pudelku mpvd (Samsung takze sefd), mapa jako tmap
// (ISO 21496-1) albo obraz pomocniczy Apple, C2PA w pudelku uuid.
// JPEG XL: jhgm i jumb. PNG: caBX. WebP: C2PA.

interface

uses
  System.SysUtils;

const
  // TPhotoExtras.Origin
  poNone = 0;      // plik nic nie podaje
  poCamera = 1;
  poPartAI = 2;
  poAI = 3;

type
  TPhotoExtras = record
    HdrMap: Boolean;
    VideoPos, VideoSize: Integer;   // VideoSize = 0 - bez filmu
    C2PA: Boolean;
    Origin: Integer;                // po*
  end;

// Pusty rekord, gdy plik nie ma dodatkow albo nie da sie go odczytac.
function ReadPhotoExtras(const APath: string): TPhotoExtras;

function HasPhotoExtras(const E: TPhotoExtras): Boolean;

implementation

uses
  System.Classes;

const
  cMaxFile = 256 * 1024 * 1024;

function ParsePhotoExtras(const B: TBytes): TPhotoExtras;
var
  Len: Integer;
  HdrMap, C2PA: Boolean;
  VideoPos, VideoSize, Origin: Integer;

  function IsAt(P: Integer; const AText: AnsiString): Boolean;
  var
    K: Integer;
  begin
    Result := False;
    if (P < 0) or (P + Length(AText) > Len) then Exit;
    for K := 1 to Length(AText) do
      if B[P + K - 1] <> Ord(AText[K]) then Exit;
    Result := True;
  end;

  // pozycja AText miedzy AFrom a ATo; -1 = brak
  function Find(AFrom, ATo: Integer; const AText: AnsiString): Integer;
  var
    P, First: Integer;
  begin
    First := Ord(AText[1]);
    P := AFrom;
    while P + Length(AText) <= ATo do
    begin
      if (B[P] = First) and IsAt(P, AText) then
        Exit(P);
      Inc(P);
    end;
    Result := -1;
  end;

  function BE32(P: Integer): Int64;
  begin
    Result := Int64(B[P]) * 16777216 + B[P + 1] * 65536 + B[P + 2] * 256 + B[P + 3];
  end;

  // koniec pudelka ISO (ftyp, mdat...) od P; -1 = to nie pudelko
  function BoxEnd(P: Integer): Integer;
  var
    Size: Int64;
    K, C: Integer;
  begin
    Result := -1;
    if P + 8 > Len then Exit;
    for K := 4 to 7 do
    begin
      C := B[P + K];
      if (C < 32) or (C > 126) then Exit;
    end;
    Size := BE32(P);
    if Size = 0 then
      Size := Len - P
    else if Size = 1 then
    begin
      if P + 16 > Len then Exit;
      if BE32(P + 8) <> 0 then Exit;
      Size := BE32(P + 12);
      if Size < 16 then Exit;
    end;
    if (Size < 8) or (Size > Len - P) then Exit;
    Result := P + Integer(Size);
  end;

  // pozycja za obrazem JPEG zaczynajacym sie w P; -1 = uszkodzony. Segmenty
  // sa przeskakiwane po dlugosci, wiec miniatura w EXIF nie myli.
  function JpegEnd(P: Integer): Integer;
  var
    Q, M, L: Integer;
    InScan: Boolean;
  begin
    Result := -1;
    Q := P + 2;
    while Q + 2 <= Len do
    begin
      if B[Q] <> $FF then Exit;
      M := B[Q + 1];
      if M = $D9 then
        Exit(Q + 2);
      if M = $FF then
        Inc(Q)
      else if (M = 1) or ((M >= $D0) and (M <= $D7)) then
        Inc(Q, 2)
      else
      begin
        if Q + 4 > Len then Exit;
        L := B[Q + 2] * 256 + B[Q + 3];
        if L < 2 then Exit;
        Q := Q + 2 + L;
        if M = $DA then
        begin
          InScan := True;
          while InScan and (Q + 2 <= Len) do
          begin
            M := B[Q + 1];
            if (B[Q] = $FF) and (M <> 0) and (M <> $FF) and
               ((M < $D0) or (M > $D7)) then
              InScan := False
            else
              Inc(Q);
          end;
        end;
      end;
    end;
  end;

  // pozycja pierwszego SOS, czyli koniec metadanych JPEG; po drodze C2PA
  function JpegHead(P: Integer; AMain: Boolean): Integer;
  var
    Q, M, L: Integer;
  begin
    Q := P + 2;
    while Q + 4 <= Len do
    begin
      if B[Q] <> $FF then
        Exit(Q);
      M := B[Q + 1];
      if (M = $DA) or (M = $D9) then
        Exit(Q);
      if M = $FF then
        Inc(Q)
      else if (M = 1) or ((M >= $D0) and (M <= $D7)) then
        Inc(Q, 2)
      else
      begin
        L := B[Q + 2] * 256 + B[Q + 3];
        if (L < 2) or (Q + 2 + L > Len) then
          Exit(Q);
        if AMain and (M = $EB) and IsAt(Q + 4, 'JP') and
           (Find(Q + 4, Q + 2 + L, 'c2pa') >= 0) then
          C2PA := True;
        Q := Q + 2 + L;
      end;
    end;
    Result := Q;
  end;

  function HasHdrMark(AFrom, ATo: Integer): Boolean;
  begin
    Result := (Find(AFrom, ATo, 'urn:iso:std:iso:ts:21496:-1') >= 0) or
      (Find(AFrom, ATo, 'http://ns.adobe.com/hdr-gain-map/') >= 0) or
      (Find(AFrom, ATo, 'http://ns.apple.com/HDRGainMap/') >= 0);
  end;

  // Film od P: ftyp i dalsze pudelka MP4, az do stopki Samsunga albo konca.
  function FindVideoAt(P: Integer): Boolean;
  var
    Q, N: Integer;
    Media: Boolean;
  begin
    Result := False;
    if not IsAt(P + 4, 'ftyp') then Exit;
    N := BoxEnd(P);
    if (N < 0) or (N - P < 16) or (N - P > 1024) then Exit;
    Q := N;
    Media := False;
    while N > 0 do
    begin
      Q := N;
      N := BoxEnd(Q);
      if (N > 0) and (IsAt(Q + 4, 'mdat') or IsAt(Q + 4, 'moov')) then
        Media := True;
    end;
    if not Media then Exit;
    VideoPos := P;
    VideoSize := Q - P;
    Result := True;
  end;

  // to, co lezy za glownym obrazem: kolejne obrazy JPEG i film
  procedure ScanTail(P: Integer; AMainMark: Boolean);
  var
    E: Integer;
  begin
    while P + 8 <= Len do
    begin
      E := -1;
      if (B[P] = $FF) and (B[P + 1] = $D8) and (B[P + 2] = $FF) then
      begin
        E := JpegEnd(P);
        if (E > 0) and (AMainMark or HasHdrMark(P, JpegHead(P, False))) then
          HdrMap := True;
      end
      else if FindVideoAt(P) then
        Exit;
      if E > 0 then
        P := E
      else
        Inc(P);
    end;
  end;

  // HEIC, AVIF i JPEG XL w kontenerze: pudelka najwyzszego poziomu
  procedure ScanBoxes;
  var
    P, E: Integer;
  begin
    P := 0;
    E := BoxEnd(P);
    while E > 0 do
    begin
      if IsAt(P + 4, 'mpvd') then
      begin
        VideoPos := P + 8;
        VideoSize := E - P - 8;
      end
      else if IsAt(P + 4, 'sefd') then
      begin
        if VideoSize = 0 then
          ScanTail(P + 8, False);
      end
      else if IsAt(P + 4, 'jhgm') then
        HdrMap := True
      else if IsAt(P + 4, 'meta') then
      begin
        if (Find(P, E, 'tmap') >= 0) or
           (Find(P, E, 'urn:com:apple:photo:2020:aux:hdrgainmap') >= 0) then
          HdrMap := True;
      end
      else if IsAt(P + 4, 'uuid') or IsAt(P + 4, 'jumb') then
      begin
        if Find(P, E, 'c2pa') >= 0 then
          C2PA := True;
      end;
      P := E;
      E := BoxEnd(P);
    end;
  end;

  procedure ScanPng;
  var
    P: Integer;
    Size: Int64;
  begin
    P := 8;
    while P + 12 <= Len do
    begin
      if IsAt(P + 4, 'caBX') then
        C2PA := True;
      Size := BE32(P) + 12;
      if Size > Len - P then Exit;
      P := P + Integer(Size);
    end;
  end;

  procedure ScanWebP;
  var
    P: Integer;
    Size: Int64;
  begin
    P := 12;
    while P + 8 <= Len do
    begin
      if IsAt(P, 'C2PA') then
        C2PA := True;
      Size := Int64(B[P + 7]) * 16777216 + B[P + 6] * 65536 + B[P + 5] * 256 + B[P + 4] + 8;
      if Odd(Size) then
        Size := Size + 1;
      if Size > Len - P then Exit;
      P := P + Integer(Size);
    end;
  end;

  // IPTC Digital Source Type z C2PA albo XMP. Edytowane zdjecie ma tu tez
  // wpisy obrazow skladowych, wiec aparat razem z AI = czesciowo AI.
  procedure ScanOrigin(ATo: Integer);
  const
    cKey: AnsiString = 'digitalsourcetype/';
  var
    P: Integer;
    Camera, Part, Whole: Boolean;
  begin
    Camera := False;
    Part := False;
    Whole := False;
    P := Find(0, ATo, cKey);
    while P >= 0 do
    begin
      P := P + Length(cKey);
      if IsAt(P, 'trainedAlgorithmicMedia') then
        Whole := True
      else if IsAt(P, 'compositeWithTrainedAlgorithmicMedia') then
        Part := True
      else if IsAt(P, 'digitalCapture') or IsAt(P, 'computationalCapture') then
        Camera := True;
      P := Find(P, ATo, cKey);
    end;
    if Part or (Whole and Camera) then
      Origin := poPartAI
    else if Whole then
      Origin := poAI
    else if Camera then
      Origin := poCamera;
  end;

  procedure ScanJpeg;
  var
    Head, Tail: Integer;
  begin
    Head := JpegHead(0, True);
    ScanOrigin(Head);
    Tail := JpegEnd(0);
    if Tail > 0 then
      ScanTail(Tail, HasHdrMark(0, Head));
  end;

begin
  Len := Length(B);
  HdrMap := False;
  C2PA := False;
  VideoPos := 0;
  VideoSize := 0;
  Origin := poNone;
  if Len >= 16 then
  begin
    if (B[0] = $FF) and (B[1] = $D8) then
      ScanJpeg
    else if IsAt(1, 'PNG') then
    begin
      ScanPng;
      ScanOrigin(Len);
    end
    else if IsAt(0, 'RIFF') and IsAt(8, 'WEBP') then
    begin
      ScanWebP;
      ScanOrigin(Len);
    end
    else if IsAt(4, 'ftyp') or IsAt(4, 'JXL ') then
    begin
      ScanBoxes;
      ScanOrigin(Len);
    end;
  end;
  Result.HdrMap := HdrMap;
  Result.VideoPos := VideoPos;
  Result.VideoSize := VideoSize;
  Result.C2PA := C2PA;
  Result.Origin := Origin;
end;

function ReadPhotoExtras(const APath: string): TPhotoExtras;
var
  FS: TFileStream;
  B: TBytes;
begin
  Result := Default(TPhotoExtras);
  if (APath = '') or not FileExists(APath) then Exit;
  try
    FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
    try
      if (FS.Size < 16) or (FS.Size > cMaxFile) then Exit;
      SetLength(B, FS.Size);
      FS.ReadBuffer(B[0], Length(B));
    finally
      FS.Free;
    end;
    Result := ParsePhotoExtras(B);
  except
    // nieczytelny plik - bez dodatkow
  end;
end;

function HasPhotoExtras(const E: TPhotoExtras): Boolean;
begin
  Result := E.HdrMap or (E.VideoSize > 0) or E.C2PA or (E.Origin <> poNone);
end;

end.
