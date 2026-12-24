unit uHiddenMessage;

// Ukryta wiadomosc (steganografia LSB, 2026-12-21). Tekst UTF-8 zapisany
// w najmlodszych bitach skladowych R, G, B - kolor zmienia sie najwyzej o 1.
// Wymaga zapisu bezstratnego (PNG, BMP); JPEG i zmiana rozmiaru niszcza
// wiadomosc.
//
// Ramka: dlugosc tekstu (4 bajty LE) + tekst + CRC32 (z dlugosci i tekstu).
// Klucz K = SHA-256('FotografistaMsg1' + haslo w UTF-8 po NFC); puste haslo
// to zwykle haslo (kazdy je zna). Ramka jest XOR-owana strumieniem
// SHA-256(K + 'data' + licznik), a bit nr i trafia do skladowej
// (a*i + b) mod N, N = 3*W*H, a i b z SHA-256(K + 'perm'), NWD(a, N) = 1 -
// bity rozsiane po calym obrazie w kolejnosci zaleznej od hasla.
// Zle haslo albo obraz bez wiadomosci: dlugosc poza zakresem albo zla suma.
// Prototyp i testy: tools/tmp/steg_proto.py (ten sam algorytm).

interface

uses
  System.SysUtils, Vcl.Graphics;

// Ile bajtow UTF-8 tekstu zmiesci sie w obrazie (0 = obraz za maly).
function HiddenMessageCapacity(AWidth, AHeight: Integer): Int64;
// Zapisuje tekst w obrazie (pf24bit). False = pusty tekst albo za dlugi.
function HideMessage(ABmp: TBitmap; const AText, APassword: string): Boolean;
// Odczytuje tekst. False = brak wiadomosci albo zle haslo.
function ReadHiddenMessage(ABmp: TBitmap; const APassword: string;
  out AText: string): Boolean;

implementation

uses
  System.Hash;

const
  cKeyPrefix = 'FotografistaMsg1';
  cFrameExtra = 8;   // dlugosc + CRC32

// NormalizeString z normaliz.dll (Windows Vista i nowsze); NormalizationC = 1.
function FmNormalizeString(NormForm: Integer; lpSrcString: PWideChar;
  cwSrcLength: Integer; lpDstString: PWideChar; cwDstLength: Integer): Integer;
  stdcall; external 'normaliz.dll' name 'NormalizeString';

// Postac NFC: "a" z laczacym ogonkiem i gotowe "a z ogonkiem" daja ten sam
// klucz. Przy bledzie - tekst bez zmian.
function ToNFC(const S: string): string;
var
  Len: Integer;
begin
  Result := S;
  if S = '' then Exit;
  Len := FmNormalizeString(1, PWideChar(S), Length(S), nil, 0);
  if Len <= 0 then Exit;
  SetLength(Result, Len);
  Len := FmNormalizeString(1, PWideChar(S), Length(S), PWideChar(Result), Len);
  if Len <= 0 then
    Result := S
  else
    SetLength(Result, Len);
end;

function Sha256(const A, B: TBytes): TBytes;
var
  H: THashSHA2;
begin
  H := THashSHA2.Create(THashSHA2.TSHA2Version.SHA256);
  if Length(A) > 0 then H.Update(A[0], Length(A));
  if Length(B) > 0 then H.Update(B[0], Length(B));
  Result := H.HashAsBytes;
end;

function AsciiBytes(const S: string): TBytes;
begin
  Result := TEncoding.ASCII.GetBytes(S);
end;

function MakeKey(const APassword: string): TBytes;
begin
  Result := Sha256(AsciiBytes(cKeyPrefix), TEncoding.UTF8.GetBytes(ToNFC(APassword)));
end;

function U64LE(const B: TBytes; AOfs: Integer): UInt64;
var
  I: Integer;
begin
  Result := 0;
  for I := 7 downto 0 do
    Result := (Result shl 8) or B[AOfs + I];
end;

function Gcd64(A, B: UInt64): UInt64;
var
  T: UInt64;
begin
  while B <> 0 do
  begin
    T := A mod B;
    A := B;
    B := T;
  end;
  Result := A;
end;

procedure PermParams(const AKey: TBytes; N: UInt64; out A, B: UInt64);
var
  H: TBytes;
begin
  H := Sha256(AKey, AsciiBytes('perm'));
  A := U64LE(H, 0) mod N;
  B := U64LE(H, 8) mod N;
  if A = 0 then A := 1;
  while Gcd64(A, N) <> 1 do
  begin
    A := (A + 1) mod N;
    if A = 0 then A := 1;
  end;
end;

function KeyStream(const AKey: TBytes; ACount: Integer): TBytes;
var
  J: Cardinal;
  Blk, Lbl: TBytes;
  Pos, Take: Integer;
begin
  SetLength(Result, ACount);
  Lbl := AsciiBytes('data');
  SetLength(Lbl, 8);
  J := 0;
  Pos := 0;
  while Pos < ACount do
  begin
    Lbl[4] := Byte(J);
    Lbl[5] := Byte(J shr 8);
    Lbl[6] := Byte(J shr 16);
    Lbl[7] := Byte(J shr 24);
    Blk := Sha256(AKey, Lbl);
    Take := ACount - Pos;
    if Take > Length(Blk) then Take := Length(Blk);
    Move(Blk[0], Result[Pos], Take);
    Inc(Pos, Take);
    Inc(J);
  end;
end;

var
  CrcTable: array[0..255] of Cardinal;
  CrcReady: Boolean = False;

// CRC32 jak w zlib (wielomian EDB88320).
function Crc32(const B: TBytes; ACount: Integer): Cardinal;
var
  I, K: Integer;
  C: Cardinal;
begin
  if not CrcReady then
  begin
    for I := 0 to 255 do
    begin
      C := Cardinal(I);
      for K := 0 to 7 do
        if (C and 1) <> 0 then C := $EDB88320 xor (C shr 1) else C := C shr 1;
      CrcTable[I] := C;
    end;
    CrcReady := True;
  end;
  C := $FFFFFFFF;
  for I := 0 to ACount - 1 do
    C := CrcTable[(C xor B[I]) and $FF] xor (C shr 8);
  Result := C xor $FFFFFFFF;
end;

function HiddenMessageCapacity(AWidth, AHeight: Integer): Int64;
var
  N: Int64;
begin
  N := Int64(AWidth) * AHeight * 3;
  // limit: indeks skladowej w Cardinal (ok. 1,4 mld pikseli)
  if (AWidth <= 0) or (AHeight <= 0) or (N > High(Cardinal)) then Exit(0);
  Result := N div 8 - cFrameExtra;
  if Result < 0 then Result := 0;
  if Result > MaxInt div 2 then Result := MaxInt div 2;
end;

type
  // Dostep do skladowej nr S (piksel S div 3; 0 = R, 1 = G, 2 = B).
  TSlotAccess = record
    Rows: TArray<PByte>;
    W: Integer;
    procedure Init(ABmp: TBitmap);
    function Ptr(S: UInt64): PByte; inline;
  end;

procedure TSlotAccess.Init(ABmp: TBitmap);
var
  Y: Integer;
begin
  W := ABmp.Width;
  SetLength(Rows, ABmp.Height);
  for Y := 0 to ABmp.Height - 1 do
    Rows[Y] := ABmp.ScanLine[Y];
end;

function TSlotAccess.Ptr(S: UInt64): PByte;
var
  P: UInt64;
begin
  P := S div 3;
  // pf24bit w pamieci: B, G, R
  Result := Rows[NativeInt(P div UInt64(W))] + NativeInt(P mod UInt64(W)) * 3 +
    NativeInt(2 - S mod 3);
end;

function HideMessage(ABmp: TBitmap; const AText, APassword: string): Boolean;
var
  Data, Frame, Key, KS: TBytes;
  Len, I: Integer;
  Crc: Cardinal;
  N, A, B: UInt64;
  Acc: TSlotAccess;
  Bit: Byte;
  P: PByte;
begin
  Result := False;
  if (ABmp = nil) or (AText = '') then Exit;
  Data := TEncoding.UTF8.GetBytes(AText);
  Len := Length(Data);
  if (Len = 0) or (Len > HiddenMessageCapacity(ABmp.Width, ABmp.Height)) then Exit;
  if ABmp.PixelFormat <> pf24bit then ABmp.PixelFormat := pf24bit;

  SetLength(Frame, Len + cFrameExtra);
  Frame[0] := Byte(Len);
  Frame[1] := Byte(Len shr 8);
  Frame[2] := Byte(Len shr 16);
  Frame[3] := Byte(Len shr 24);
  Move(Data[0], Frame[4], Len);
  Crc := Crc32(Frame, Len + 4);
  Frame[Len + 4] := Byte(Crc);
  Frame[Len + 5] := Byte(Crc shr 8);
  Frame[Len + 6] := Byte(Crc shr 16);
  Frame[Len + 7] := Byte(Crc shr 24);

  Key := MakeKey(APassword);
  KS := KeyStream(Key, Length(Frame));
  for I := 0 to High(Frame) do
    Frame[I] := Frame[I] xor KS[I];

  N := UInt64(ABmp.Width) * UInt64(ABmp.Height) * 3;
  PermParams(Key, N, A, B);
  Acc.Init(ABmp);
  for I := 0 to Length(Frame) * 8 - 1 do
  begin
    Bit := (Frame[I shr 3] shr (7 - (I and 7))) and 1;
    P := Acc.Ptr((A * UInt64(I) + B) mod N);
    P^ := (P^ and $FE) or Bit;
  end;
  ABmp.Modified := True;
  Result := True;
end;

// Bajty ramki AFirst..AFirst+ACount-1 odczytane z obrazu i odszyfrowane.
function ReadFrameBytes(var Acc: TSlotAccess; N, A, B: UInt64;
  const KS: TBytes; AFirst, ACount: Integer): TBytes;
var
  I, K: Integer;
  V: Byte;
  Idx: UInt64;
begin
  SetLength(Result, ACount);
  for I := 0 to ACount - 1 do
  begin
    V := 0;
    for K := 0 to 7 do
    begin
      Idx := UInt64(AFirst + I) * 8 + UInt64(K);
      V := (V shl 1) or (Acc.Ptr((A * Idx + B) mod N)^ and 1);
    end;
    Result[I] := V xor KS[AFirst + I];
  end;
end;

function ReadHiddenMessage(ABmp: TBitmap; const APassword: string;
  out AText: string): Boolean;
var
  Key, KS, Head, Frame: TBytes;
  Len: Cardinal;
  Cap: Int64;
  N, A, B: UInt64;
  Acc: TSlotAccess;
  Crc: Cardinal;
begin
  Result := False;
  AText := '';
  if ABmp = nil then Exit;
  Cap := HiddenMessageCapacity(ABmp.Width, ABmp.Height);
  if Cap <= 0 then Exit;
  if ABmp.PixelFormat <> pf24bit then ABmp.PixelFormat := pf24bit;

  Key := MakeKey(APassword);
  N := UInt64(ABmp.Width) * UInt64(ABmp.Height) * 3;
  PermParams(Key, N, A, B);
  Acc.Init(ABmp);

  KS := KeyStream(Key, 4);
  Head := ReadFrameBytes(Acc, N, A, B, KS, 0, 4);
  Len := Cardinal(Head[0]) or (Cardinal(Head[1]) shl 8) or
    (Cardinal(Head[2]) shl 16) or (Cardinal(Head[3]) shl 24);
  if (Len = 0) or (Int64(Len) > Cap) then Exit;

  KS := KeyStream(Key, Integer(Len) + cFrameExtra);
  Frame := ReadFrameBytes(Acc, N, A, B, KS, 0, Integer(Len) + cFrameExtra);
  Crc := Cardinal(Frame[Len + 4]) or (Cardinal(Frame[Len + 5]) shl 8) or
    (Cardinal(Frame[Len + 6]) shl 16) or (Cardinal(Frame[Len + 7]) shl 24);
  if Crc <> Crc32(Frame, Integer(Len) + 4) then Exit;

  AText := TEncoding.UTF8.GetString(Frame, 4, Integer(Len));
  Result := True;
end;

end.
