unit uTGA;

interface

uses
  System.SysUtils, System.Classes,
  Vcl.Graphics;

// TGA (Truevision Targa) - tylko odczyt. Obsluguje typy 1/2/3 (bez RLE)
// oraz 9/10/11 (RLE), 8/15/16/24/32 bity, mape kolorow i oba kierunki osi.
function LoadTGAImage(const APath: string; AWantAlpha: Boolean;
  out AAlpha: TBitmap): TBitmap;

implementation

uses
  uI18n;

type
  TRGBTriple = packed record
    B: Byte;
    G: Byte;
    R: Byte;
  end;
  PRGBTripleArray = ^TRGBTripleArray;
  TRGBTripleArray = array[0..MaxInt div SizeOf(TRGBTriple) - 1] of TRGBTriple;
  TPalEntry = packed record
    B: Byte;
    G: Byte;
    R: Byte;
    A: Byte;
  end;
  TPixel = array[0..3] of Byte;

function LE16(const B: TBytes; AOfs: Integer): Integer;
begin
  Result := B[AOfs] or (B[AOfs + 1] shl 8);
end;

procedure FailLoad(const APath: string);
begin
  raise Exception.CreateFmt(T('Cannot load: %s'), [APath]);
end;

// 5-bitowe skladowe TGA rozciaga do 8 bitow (0..31 -> 0..255).
function Expand5(AValue: Integer): Byte;
begin
  Result := Byte((AValue shl 3) or (AValue shr 2));
end;

function DecodeTGA(const Data: TBytes; const APath: string;
  AWantAlpha: Boolean; out AAlpha: TBitmap): TBitmap;
var
  DataSize, IdLen, CmType, ImgType, CmFirst, CmCount, CmBits: Integer;
  W, H, Bpp, Desc, AttrBits, MapOfs, Ofs, MapBytes, PixelBytes: Integer;
  V, J, X, Y, Col, RowIdx: Integer;
  R, G, B, A: Byte;
  Map: array of TPalEntry;
  IsRLE, RunRaw, HasAlpha, HasAlphaSource: Boolean;
  RunLeft: Integer;
  RunBuf, P: TPixel;
  Row: PRGBTripleArray;
  MaskRow: PByte;
  NewMask: TBitmap;

  procedure ReadRaw(var ARaw: TPixel);
  begin
    if Ofs + PixelBytes > DataSize then
      FailLoad(APath);
    Move(Data[Ofs], ARaw[0], PixelBytes);
    Inc(Ofs, PixelBytes);
  end;

  // Kolejny piksel w kolejnosci pliku: bez RLE wprost, z RLE przez pakiety.
  procedure NextPixel(var ARaw: TPixel);
  var
    B0: Byte;
  begin
    if IsRLE then
    begin
      if RunLeft = 0 then
      begin
        if Ofs >= DataSize then
          FailLoad(APath);
        B0 := Data[Ofs];
        Inc(Ofs);
        RunLeft := (B0 and $7F) + 1;
        RunRaw := (B0 and $80) = 0;
        if not RunRaw then
          ReadRaw(RunBuf);
      end;
      if RunRaw then
        ReadRaw(ARaw)
      else
        ARaw := RunBuf;
      Dec(RunLeft);
    end
    else
      ReadRaw(ARaw);
  end;

  procedure PixelToRGBA(const ARaw: TPixel; out AR, AG, AB, AA: Byte);
  var
    Idx, V16: Integer;
  begin
    AA := 255;
    if (ImgType = 1) or (ImgType = 9) then
    begin
      Idx := ARaw[0] - CmFirst;
      if (Idx < 0) or (Idx >= CmCount) then
        FailLoad(APath);
      AB := Map[Idx].B;
      AG := Map[Idx].G;
      AR := Map[Idx].R;
      AA := Map[Idx].A;
    end
    else if (ImgType = 3) or (ImgType = 11) then
    begin
      AR := ARaw[0];
      AG := ARaw[0];
      AB := ARaw[0];
      if (Bpp = 16) and (AttrBits >= 8) then
        AA := ARaw[1];
    end
    else
      case Bpp of
        15, 16:
          begin
            V16 := ARaw[0] or (ARaw[1] shl 8);
            AB := Expand5(V16 and $1F);
            AG := Expand5((V16 shr 5) and $1F);
            AR := Expand5((V16 shr 10) and $1F);
            if (Bpp = 16) and (AttrBits > 0) and ((V16 and $8000) = 0) then
              AA := 0;
          end;
        24:
          begin
            AB := ARaw[0];
            AG := ARaw[1];
            AR := ARaw[2];
          end;
        32:
          begin
            AB := ARaw[0];
            AG := ARaw[1];
            AR := ARaw[2];
            if AttrBits > 0 then
              AA := ARaw[3];
          end;
      else
        FailLoad(APath);
      end;
  end;

begin
  AAlpha := nil;
  DataSize := Length(Data);
  if DataSize < 18 then
    FailLoad(APath);

  IdLen := Data[0];
  CmType := Data[1];
  ImgType := Data[2];
  CmFirst := LE16(Data, 3);
  CmCount := LE16(Data, 5);
  CmBits := Data[7];
  W := LE16(Data, 12);
  H := LE16(Data, 14);
  Bpp := Data[16];
  Desc := Data[17];
  AttrBits := Desc and $0F;
  IsRLE := (ImgType = 9) or (ImgType = 10) or (ImgType = 11);

  if (ImgType <> 1) and (ImgType <> 2) and (ImgType <> 3) and
     (ImgType <> 9) and (ImgType <> 10) and (ImgType <> 11) then
    FailLoad(APath);
  if (W <= 0) or (H <= 0) then
    FailLoad(APath);

  if (ImgType = 1) or (ImgType = 9) then
  begin
    // Indeksowany: wymagana mapa kolorow i 8-bitowy indeks.
    if (CmType <> 1) or (CmCount <= 0) or (Bpp <> 8) then
      FailLoad(APath);
  end
  else if (ImgType = 3) or (ImgType = 11) then
  begin
    if (Bpp <> 8) and (Bpp <> 16) then
      FailLoad(APath);
  end
  else if (Bpp <> 15) and (Bpp <> 16) and (Bpp <> 24) and (Bpp <> 32) then
    FailLoad(APath);

  MapOfs := 18 + IdLen;
  if MapOfs > DataSize then
    FailLoad(APath);
  if CmType = 1 then
  begin
    if (CmCount <= 0) or
       ((CmBits <> 15) and (CmBits <> 16) and (CmBits <> 24) and
        (CmBits <> 32)) then
      FailLoad(APath);
    MapBytes := ((CmBits + 7) div 8) * CmCount;
    if MapOfs + MapBytes > DataSize then
      FailLoad(APath);
    SetLength(Map, CmCount);
    for J := 0 to CmCount - 1 do
      case CmBits of
        15, 16:
          begin
            V := LE16(Data, MapOfs + J * 2);
            Map[J].B := Expand5(V and $1F);
            Map[J].G := Expand5((V shr 5) and $1F);
            Map[J].R := Expand5((V shr 10) and $1F);
            Map[J].A := 255;
          end;
        24:
          begin
            Map[J].B := Data[MapOfs + J * 3];
            Map[J].G := Data[MapOfs + J * 3 + 1];
            Map[J].R := Data[MapOfs + J * 3 + 2];
            Map[J].A := 255;
          end;
        32:
          begin
            Map[J].B := Data[MapOfs + J * 4];
            Map[J].G := Data[MapOfs + J * 4 + 1];
            Map[J].R := Data[MapOfs + J * 4 + 2];
            Map[J].A := Data[MapOfs + J * 4 + 3];
            // Bez zadeklarowanych bitow atrybutu alfa w palecie jest smieciem.
            if AttrBits = 0 then
              Map[J].A := 255;
          end;
      end;
    Inc(MapOfs, MapBytes);
  end;
  Ofs := MapOfs;
  PixelBytes := (Bpp + 7) div 8;

  HasAlphaSource :=
    (((ImgType = 1) or (ImgType = 9)) and (CmBits = 32)) or
    (((ImgType = 2) or (ImgType = 10)) and (Bpp = 32)) or
    (((ImgType = 2) or (ImgType = 10)) and (Bpp = 16)) or
    (((ImgType = 3) or (ImgType = 11)) and (Bpp = 16));

  Result := TBitmap.Create;
  NewMask := nil;
  try
    Result.PixelFormat := pf24bit;
    Result.SetSize(W, H);
    if AWantAlpha and HasAlphaSource and (AttrBits > 0) then
    begin
      NewMask := TBitmap.Create;
      NewMask.PixelFormat := pf8bit;
      NewMask.SetSize(W, H);
    end;

    RunLeft := 0;
    RunRaw := False;
    HasAlpha := False;
    for RowIdx := 0 to H - 1 do
    begin
      if (Desc and $20) <> 0 then
        Y := RowIdx
      else
        Y := H - 1 - RowIdx;
      Row := Result.ScanLine[Y];
      if NewMask <> nil then
        MaskRow := NewMask.ScanLine[Y]
      else
        MaskRow := nil;
      for Col := 0 to W - 1 do
      begin
        NextPixel(P);
        PixelToRGBA(P, R, G, B, A);
        if (Desc and $10) <> 0 then
          X := W - 1 - Col
        else
          X := Col;
        Row[X].R := R;
        Row[X].G := G;
        Row[X].B := B;
        if MaskRow <> nil then
        begin
          MaskRow[X] := A;
          if A < 255 then
            HasAlpha := True;
        end;
      end;
    end;
    if (NewMask <> nil) and HasAlpha then
    begin
      AAlpha := NewMask;
      NewMask := nil;
    end;
  except
    FreeAndNil(Result);
    NewMask.Free;
    raise;
  end;
  NewMask.Free;
end;

function LoadTGAImage(const APath: string; AWantAlpha: Boolean;
  out AAlpha: TBitmap): TBitmap;
var
  FS: TFileStream;
  Data: TBytes;
  Size: Int64;
begin
  AAlpha := nil;
  FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyWrite);
  try
    Size := FS.Size;
    if (Size < 18) or (Size > MaxInt) then
      FailLoad(APath);
    SetLength(Data, Integer(Size));
    if Size > 0 then
      FS.ReadBuffer(Data[0], Integer(Size));
  finally
    FS.Free;
  end;
  Result := DecodeTGA(Data, APath, AWantAlpha, AAlpha);
end;

end.
