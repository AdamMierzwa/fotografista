unit uImageIO;

interface

uses
  System.SysUtils, System.Classes, System.Math,
  Winapi.Windows, Winapi.ActiveX, Winapi.GDIPAPI, Winapi.GDIPOBJ, Winapi.GDIPUTIL,
  Vcl.Graphics, Vcl.Imaging.jpeg, Vcl.Imaging.pngimage, Vcl.Imaging.GIFImg,
  System.Skia,
  uPrefs, uI18n, uILBM;

const
  // Delphi GDI+ translation is missing this enum value
  EncoderValueCompressionJPEG = 7;

type
  // Stan profilu ICC dla obrazu wczytanego z pliku (dla okna informacji).
  // icsNotApplied: plik ma osadzony profil, ale nie zostal zastosowany
  // (opcja wylaczona albo konwersja sie nie udala).
  TICCState = (icsNoProfile, icsConverted, icsNotApplied);

function LoadImageFile(const APath: string; AUseICM: Boolean): TBitmap; overload;
function LoadImageFile(const APath: string; AUseICM: Boolean;
  out AICCState: TICCState): TBitmap; overload;
// AAlpha: przezroczystosc pliku (PNG, GIF, TIFF, WebP, AVIF...) jako maska
// pf8bit, 255 = kryjace, 0 = przezroczyste - format FAlphaMask w fMain.
// nil, gdy plik nie ma kanalu alfa albo wszystkie piksele sa kryjace.
// Zwalnia wolajacy. Obraz zostaje 24-bitowy jak w pozostalych wersjach.
function LoadImageFile(const APath: string; AUseICM: Boolean;
  out AICCState: TICCState; out AAlpha: TBitmap): TBitmap; overload;
// AExifSource: plik (JPEG, TIFF, HEIC, WebP), z ktorego przy zapisie JPEG/TIFF/WebP
// przenosi sie EXIF
// (data, aparat, ekspozycja, GPS) - zwykle plik otwarty; '' = bez metadanych.
procedure SaveImageFile(ABitmap: TBitmap; const APath: string;
  const AExifSource: string = '');
// True, gdy zapis pod ta sciezka zachowa kanal alfa obrazu pf32bit: PNG, WebP
// i TIFF bez kompresji JPEG. Inne formaty (i TIFF z JPEG) - bez przezroczystosci.
function SaveFormatKeepsAlpha(const APath: string): Boolean;
procedure ApplyMaxResolution(ABitmap: TBitmap);
function GetImageFilter: string;
function GetSaveImageFilter: string;

implementation

uses
  System.ZLib, Winapi.Wincodec, uColorICM;

type
  // Przestrzen danych profilu ICC (bajty 16-19 naglowka). GDI+ przelicza tylko
  // 'RGB '; 'CMYK' i 'GRAY' ignoruje - ICM i bez ICM daja identyczne piksele
  // (probe8.txt, w tym profil GRAY o gamie 1.0, ktory lcms przesuwa o 60).
  TICCProfileSpace = (ipsNone, ipsRGB, ipsOther);

procedure SaveBitmapAsPNG(ABmp: TBitmap; const APath: string);
var
  PNG: TPngImage;
  Y, X: Integer;
  SrcRow: PByteArray;
  DstRow: PByteArray;
  AlphaRow: PByteArray;
begin
  if ABmp.PixelFormat = pf32bit then
  begin
    // wiersz TPngImage (COLOR_RGBALPHA) to 3 bajty BGR na piksel, alfa w
    // osobnej tablicy (Vcl.Imaging.pngimage.pas: SetInfo(24), GetAlphaScanline);
    // zrodlo pf32bit ma 4 bajty BGRA - kopiowanie piksel po pikselu
    PNG := TPngImage.CreateBlank(COLOR_RGBALPHA, 8, ABmp.Width, ABmp.Height);
    try
      for Y := 0 to ABmp.Height - 1 do
      begin
        SrcRow := ABmp.ScanLine[Y];
        DstRow := PNG.Scanline[Y];
        AlphaRow := PNG.AlphaScanline[Y];
        for X := 0 to ABmp.Width - 1 do
        begin
          DstRow[X * 3] := SrcRow[X * 4];
          DstRow[X * 3 + 1] := SrcRow[X * 4 + 1];
          DstRow[X * 3 + 2] := SrcRow[X * 4 + 2];
          AlphaRow[X] := SrcRow[X * 4 + 3];
        end;
      end;
      PNG.SaveToFile(APath);
    finally
      PNG.Free;
    end;
  end
  else
  begin
    PNG := TPngImage.Create;
    try
      PNG.Assign(ABmp);
      PNG.SaveToFile(APath);
    finally
      PNG.Free;
    end;
  end;
end;

// Piksele pf32bit (BGRA) jako ciagly bufor od gornego wiersza, Width*4 bajtow
// na wiersz - wejscie dla GDI+ (PixelFormat32bppARGB) i Skia (BGRA8888).
// TBitmap trzyma DIB zwykle od dolu, wiec kopiowanie wierszami przez ScanLine.
function BitmapToTopDownBGRA(ABmp: TBitmap): TBytes;
var
  Y, RowBytes: Integer;
begin
  RowBytes := ABmp.Width * 4;
  SetLength(Result, RowBytes * ABmp.Height);
  for Y := 0 to ABmp.Height - 1 do
    Move(ABmp.ScanLine[Y]^, Result[Y * RowBytes], RowBytes);
end;

procedure SaveBitmapAsWebP(ABmp: TBitmap; const APath: string; AQuality: Integer);
var
  Stream: TMemoryStream;
  Img: ISkImage;
  Pix: TBytes;
begin
  if ABmp.PixelFormat = pf32bit then
  begin
    // kanal alfa: bezposrednio z pikseli, bez posredniego BMP
    Pix := BitmapToTopDownBGRA(ABmp);
    Img := TSkImage.MakeRasterCopy(TSkImageInfo.Create(ABmp.Width, ABmp.Height,
      TSkColorType.BGRA8888, TSkAlphaType.Unpremul), @Pix[0], ABmp.Width * 4);
  end
  else
  begin
    Stream := TMemoryStream.Create;
    try
      ABmp.SaveToStream(Stream);
      Stream.Position := 0;
      Img := TSkImage.MakeFromEncodedStream(Stream);
    finally
      Stream.Free;
    end;
  end;
  // EncodeToFile nie rzuca wyjatku - zwraca False (np. brak folderu, brak
  // miejsca). Bez sprawdzenia nieudany zapis uchodzil za udany (2026-12-02).
  if (Img = nil) or not Img.EncodeToFile(APath, TSkEncodedImageFormat.WebP, AQuality) then
    raise Exception.Create(T('WebP save error'));
end;

function ReadExifOrientation(GPBmp: TGPImage): Integer;
var
  BufSize: Cardinal;
  Prop: PPropertyItem;
begin
  Result := 1;
  BufSize := GPBmp.GetPropertyItemSize(274);
  if BufSize = 0 then Exit;
  GetMem(Prop, BufSize);
  try
    if GPBmp.GetPropertyItem(274, BufSize, Prop) = Ok then
      Result := PByte(Prop^.value)^;
  finally
    FreeMem(Prop);
  end;
end;

procedure ApplyExifOrientation(GPBmp: TGPImage; AOrientation: Integer);
begin
  case AOrientation of
    2: GPBmp.RotateFlip(RotateNoneFlipX);
    3: GPBmp.RotateFlip(Rotate180FlipNone);
    4: GPBmp.RotateFlip(RotateNoneFlipY);
    5: GPBmp.RotateFlip(Rotate90FlipX);
    6: GPBmp.RotateFlip(Rotate90FlipNone);
    7: GPBmp.RotateFlip(Rotate270FlipX);
    8: GPBmp.RotateFlip(Rotate270FlipNone);
  end;
end;

// Przestrzen danych profilu ICC z osadzonego naglowka (bajty 16-19).
// ipsNone: brak profilu; ipsOther: profil jest, ale nie 'RGB ' albo jest
// niekompletny (GDI+ go nie przelicza); ipsRGB: profil RGB, jedyny przeliczany.
// Odczyt dziala takze po wczytaniu z ICM (probe7.txt, probe8.txt).
function ReadProfileSpace(GPBmp: TGPBitmap): TICCProfileSpace;
var
  BufSize: Cardinal;
  Prop: PPropertyItem;
  P: PByte;
  Declared: Cardinal;
begin
  Result := ipsNone;
  BufSize := GPBmp.GetPropertyItemSize($8773);
  if BufSize = 0 then Exit;

  GetMem(Prop, BufSize);
  try
    if GPBmp.GetPropertyItem($8773, BufSize, Prop) <> Ok then
    begin
      Result := ipsOther;   // profil zgloszony, ale nieczytelny
      Exit;
    end;
    if (Prop^.value = nil) or (Prop^.length < 132) then
    begin
      Result := ipsOther;   // profil obciety - nie ma nawet naglowka i tabeli tagow
      Exit;
    end;
    P := PByte(Prop^.value);
    // Deklarowany rozmiar profilu (bajty 0-3, big-endian). Wiekszy od liczby
    // faktycznie osadzonych bajtow = profil obciety; GDI+ takiego nie stosuje
    // (trunc40.jpg: 40 B przy naglowku 560 B, ICM nie zmienia pikseli).
    Declared := (Cardinal(P[0]) shl 24) or (Cardinal(P[1]) shl 16) or
      (Cardinal(P[2]) shl 8) or Cardinal(P[3]);
    // 132 B = 128 B naglowka + 4 B liczby tagow; mniejszy rozmiar to smieci.
    if (Declared > Prop^.length) or (Declared < 132) then
    begin
      Result := ipsOther;
      Exit;
    end;
    if (P[16] = Ord('R')) and (P[17] = Ord('G')) and
       (P[18] = Ord('B')) and (P[19] = Ord(' ')) then
      Result := ipsRGB
    else
      Result := ipsOther;
  finally
    FreeMem(Prop);
  end;
end;

// Wspolne dla sciezki GDI+ i Skia: bitmapa GDI+ -> TBitmap 24-bit.
// Zwraca nil, gdy nie da sie zablokowac pikseli - wtedy NIE wolno wolac
// UnlockBits. AProfileSpace: jaki profil ICC ma plik (0x8773).
// AWantAlpha: plik z kanalem alfa czytany jako 32bppARGB (kolory bez
// przemnozenia), alfa do AAlpha (pf8bit); AAlpha = nil, gdy wszystko kryjace.
function DecodeGPBitmap(GPBmp: TGPBitmap; out AProfileSpace: TICCProfileSpace;
  AWantAlpha: Boolean; out AAlpha: TBitmap): TBitmap;
var
  W, H, Y, X: Integer;
  Data: TBitmapData;
  SrcRow, DstRow, MaskRow: PByte;
  Mask: TBitmap;
  HasAlpha: Boolean;
begin
  Result := nil;
  AAlpha := nil;
  AProfileSpace := ReadProfileSpace(GPBmp);

  ApplyExifOrientation(GPBmp, ReadExifOrientation(GPBmp));

  W := Integer(GPBmp.GetWidth);
  H := Integer(GPBmp.GetHeight);
  if (W <= 0) or (H <= 0) then Exit;

  if AWantAlpha and IsAlphaPixelFormat(GPBmp.GetPixelFormat) then
  begin
    if GPBmp.LockBits(MakeRect(0, 0, W, H), ImageLockModeRead,
      PixelFormat32bppARGB, Data) <> Ok then
      Exit;
    Mask := nil;
    try
      try
        Result := TBitmap.Create;
        Result.PixelFormat := pf24bit;
        Result.SetSize(W, H);
        Mask := TBitmap.Create;
        Mask.PixelFormat := pf8bit;
        Mask.SetSize(W, H);
        HasAlpha := False;
        for Y := 0 to H - 1 do
        begin
          SrcRow := PByte(NativeUInt(Data.Scan0) + NativeUInt(Y) * NativeUInt(Data.Stride));
          DstRow := Result.ScanLine[Y];
          MaskRow := Mask.ScanLine[Y];
          for X := 0 to W - 1 do
          begin
            DstRow[0] := SrcRow[0];
            DstRow[1] := SrcRow[1];
            DstRow[2] := SrcRow[2];
            MaskRow^ := SrcRow[3];
            if SrcRow[3] < 255 then
              HasAlpha := True;
            Inc(SrcRow, 4);
            Inc(DstRow, 3);
            Inc(MaskRow);
          end;
        end;
        if HasAlpha then
        begin
          AAlpha := Mask;
          Mask := nil;
        end;
      except
        FreeAndNil(Result);
        raise;
      end;
    finally
      Mask.Free;
      GPBmp.UnlockBits(Data);
    end;
    Exit;
  end;

  if GPBmp.LockBits(MakeRect(0, 0, W, H), ImageLockModeRead,
    PixelFormat24bppRGB, Data) <> Ok then
    Exit;
  try
    Result := TBitmap.Create;
    try
      Result.PixelFormat := pf24bit;
      Result.Width := W;
      Result.Height := H;

      for Y := 0 to H - 1 do
      begin
        SrcRow := PByte(NativeUInt(Data.Scan0) + NativeUInt(Y) * NativeUInt(Data.Stride));
        DstRow := Result.ScanLine[Y];
        Move(SrcRow^, DstRow^, W * 3);
      end;
    except
      FreeAndNil(Result);
      raise;
    end;
  finally
    GPBmp.UnlockBits(Data);
  end;
end;

// Sciezka Skia (WebP/HEIC/AVIF): dekoder Skia -> PNG w pamieci -> GDI+ (ICM).
// Jedno podejscie. Strumien jest tylko wypozyczony (soReference), wiec bitmapa
// GDI+ MUSI byc zwolniona przed powrotem - inaczej zostalby wskaznik na
// strumien zwolniony przez wywolujacego.
function DecodeSkiaStream(AStream: TMemoryStream; AUseICM: Boolean;
  out AProfileSpace: TICCProfileSpace; AWantAlpha: Boolean;
  out AAlpha: TBitmap): TBitmap;
var
  GPBmp: TGPBitmap;
begin
  Result := nil;
  AAlpha := nil;
  AProfileSpace := ipsNone;
  AStream.Position := 0;
  GPBmp := TGPBitmap.Create(TStreamAdapter.Create(AStream, soReference), AUseICM);
  try
    if GPBmp.GetWidth = 0 then Exit;
    Result := DecodeGPBitmap(GPBmp, AProfileSpace, AWantAlpha, AAlpha);
  finally
    GPBmp.Free;
  end;
end;

// Zapas dla HEIC/HEIF/AVIF, gdy Skia pliku nie dekoduje (sk4d.dll na Windows
// nie ma dekodera HEIC - sprawdzone 2026-12-02 na plikach z iPhone): kodek
// Windows (WIC, rozszerzenia obrazow ze Sklepu, te same co w Eksploratorze).
// WIC oddaje obraz juz obrocony wg kontenera (irot) - bez ApplyExifOrientation.
// Profil ICC (color context, w HEIC z iPhone: Display P3) przy wlaczonej
// opcji: obraz z profilem do PNG w pamieci (koder PNG WIC zapisuje iCCP)
// i ta sama droga co Skia -> PNG -> GDI+ ICM (DecodeSkiaStream), z zapasem bez
// ICM. Sprawdzone 2026-12-02 na IMG_0331.HEIC: PNG z iCCP, GDI+ przelicza.
// Bez profilu albo przy wylaczonej opcji: piksele 32bppBGRA (bez przemnozenia
// alfy) wprost, kopiowane wierszami - bez bufora na caly obraz (HEIC 48 MP);
// profil w pliku, ale nieprzeliczony = AProfileSpace ipsOther (okno
// informacji: profil niezastosowany). nil = WIC nie odczytal pliku.

// Obraz z WIC do PNG w AStream z pierwszym profilem kolorow ramki.
function WicToPngWithProfile(const AFactory: IWICImagingFactory;
  const AFrame: IWICBitmapFrameDecode; const ASrc: IWICBitmapSource;
  AWidth, AHeight: UINT; AStream: TStream): Boolean;
var
  Ctx: IWICColorContext;
  Enc: IWICBitmapEncoder;
  FrameEnc: IWICBitmapFrameEncode;
  Bag: IPropertyBag2;
  Actual: UINT;
  Fmt: WICPixelFormatGUID;
begin
  Result := False;
  if Failed(AFactory.CreateColorContext(Ctx)) then Exit;
  Actual := 0;
  if Failed(AFrame.GetColorContexts(1, @Ctx, Actual)) or (Actual = 0) then Exit;
  if Failed(AFactory.CreateEncoder(GUID_ContainerFormatPng, GUID_NULL, Enc)) then Exit;
  if Failed(Enc.Initialize(TStreamAdapter.Create(AStream, soReference),
    WICBitmapEncoderNoCache)) then Exit;
  Bag := nil;
  if Failed(Enc.CreateNewFrame(FrameEnc, Bag)) then Exit;
  if Failed(FrameEnc.Initialize(Bag)) then Exit;
  if Failed(FrameEnc.SetSize(AWidth, AHeight)) then Exit;
  Fmt := GUID_WICPixelFormat32bppBGRA;
  if Failed(FrameEnc.SetPixelFormat(Fmt)) then Exit;
  if Failed(FrameEnc.SetColorContexts(1, @Ctx)) then Exit;
  if Failed(FrameEnc.WriteSource(ASrc, nil)) then Exit;
  if Failed(FrameEnc.Commit) or Failed(Enc.Commit) then Exit;
  Result := AStream.Size > 0;
end;

function TryDecodeWIC(const APath: string; AUseICM, AWantAlpha: Boolean;
  out AProfileSpace: TICCProfileSpace; out AICMApplied: Boolean;
  out AAlpha: TBitmap): TBitmap;

  function Decode: TBitmap;
  var
    Factory: IWICImagingFactory;
    Decoder: IWICBitmapDecoder;
    Frame: IWICBitmapFrameDecode;
    Src: IWICBitmapSource;
    W, H, CtxCount: UINT;
    R: WICRect;
    Row: TBytes;
    Mask: TBitmap;
    Y, X: Integer;
    SrcRow, DstRow, MaskRow: PByte;
    HasAlpha: Boolean;
    Png: TMemoryStream;
    Space: TICCProfileSpace;
  begin
    Result := nil;
    if Failed(CoCreateInstance(CLSID_WICImagingFactory, nil,
      CLSCTX_INPROC_SERVER, IID_IWICImagingFactory, Factory)) then Exit;
    if Failed(Factory.CreateDecoderFromFilename(PWideChar(APath), GUID_NULL,
      GENERIC_READ, WICDecodeMetadataCacheOnDemand, Decoder)) then Exit;
    if Failed(Decoder.GetFrame(0, Frame)) then Exit;
    CtxCount := 0;
    if Succeeded(Frame.GetColorContexts(0, nil, CtxCount)) and (CtxCount > 0) then
      AProfileSpace := ipsOther;
    if Failed(WICConvertBitmapSource(GUID_WICPixelFormat32bppBGRA, Frame, Src)) then Exit;
    W := 0;
    H := 0;
    if Failed(Src.GetSize(W, H)) or (W = 0) or (H = 0) then Exit;

    // profil: PNG z iCCP -> GDI+ ICM; nieudane - dalej piksele bez ICM
    if AUseICM and (CtxCount > 0) then
    begin
      Png := TMemoryStream.Create;
      try
        if WicToPngWithProfile(Factory, Frame, Src, W, H, Png) then
        begin
          Result := DecodeSkiaStream(Png, True, Space, AWantAlpha, AAlpha);
          if Result <> nil then
          begin
            AProfileSpace := Space;
            AICMApplied := True;
            Exit;
          end;
        end;
      finally
        Png.Free;
      end;
    end;

    SetLength(Row, W * 4);
    Mask := nil;
    Result := TBitmap.Create;
    try
      Result.PixelFormat := pf24bit;
      Result.SetSize(Integer(W), Integer(H));
      if AWantAlpha then
      begin
        Mask := TBitmap.Create;
        Mask.PixelFormat := pf8bit;
        Mask.SetSize(Integer(W), Integer(H));
      end;
      HasAlpha := False;
      R.X := 0;
      R.Width := Integer(W);
      R.Height := 1;
      for Y := 0 to Integer(H) - 1 do
      begin
        R.Y := Y;
        if Failed(Src.CopyPixels(@R, W * 4, W * 4, @Row[0])) then
          raise Exception.Create(T('No codec to read the file.'));
        SrcRow := @Row[0];
        DstRow := Result.ScanLine[Y];
        MaskRow := nil;
        if Mask <> nil then
          MaskRow := Mask.ScanLine[Y];
        for X := 0 to Integer(W) - 1 do
        begin
          DstRow[0] := SrcRow[0];
          DstRow[1] := SrcRow[1];
          DstRow[2] := SrcRow[2];
          if MaskRow <> nil then
          begin
            MaskRow^ := SrcRow[3];
            if SrcRow[3] < 255 then
              HasAlpha := True;
            Inc(MaskRow);
          end;
          Inc(SrcRow, 4);
          Inc(DstRow, 3);
        end;
      end;
      // maska tylko, gdy plik ma choc jeden niekryjacy piksel (jak GDI+/Skia)
      if HasAlpha then
      begin
        AAlpha := Mask;
        Mask := nil;
      end;
    except
      FreeAndNil(Result);
      Mask.Free;
      raise;
    end;
    Mask.Free;
  end;

var
  Hr: HRESULT;
begin
  AAlpha := nil;
  AProfileSpace := ipsNone;
  AICMApplied := False;
  // COM w watku wolajacego (glowny watek VCL ma go juz zainicjalizowanego -
  // wtedy S_FALSE, para z CoUninitialize). RPC_E_CHANGED_MODE: watek ma COM
  // w innym trybie - dziala, ale bez CoUninitialize.
  Hr := CoInitializeEx(nil, COINIT_APARTMENTTHREADED);
  try
    // interfejsy WIC zwalniane w Decode, przed CoUninitialize
    Result := Decode;
  finally
    if Succeeded(Hr) then
      CoUninitialize;
  end;
end;

// Skia nie ma wlasnego ICM: obraz idzie do PNG (Skia zapisuje w nim osadzony
// profil jako iCCP - probe5/probe6), a konwersje robi GDI+ na strumieniu.
// Zapas bez ICM: powtorna proba na tym samym strumieniu (Position := 0 robi
// DecodeSkiaStream). AICMApplied mowi, ktore podejscie dalo bitmapy - bez tego
// nie da sie odroznic "przeliczono" od "zapas bez ICM".
function TryDecodeSkia(const APath: string; AUseICM: Boolean;
  out AProfileSpace: TICCProfileSpace; out AICMApplied: Boolean;
  AWantAlpha: Boolean; out AAlpha: TBitmap): TBitmap;
var
  Img: ISkImage;
  Bytes: TBytes;
  Stream: TMemoryStream;
begin
  Result := nil;
  AAlpha := nil;
  AProfileSpace := ipsNone;
  AICMApplied := False;

  Img := TSkImage.MakeFromEncodedFile(APath);
  if Img = nil then
  begin
    // Skia bez dekodera (HEIC na Windows) - kodek Windows; komunikat o braku
    // kodeka dopiero, gdy i on zawiedzie
    Result := TryDecodeWIC(APath, AUseICM, AWantAlpha, AProfileSpace,
      AICMApplied, AAlpha);
    if Result = nil then
      raise Exception.Create(T('No codec to read the file.') + #13#10 +
        T('Install the appropriate image extension from Microsoft Store.'));
    Exit;
  end;
  Bytes := Img.Encode(TSkEncodedImageFormat.Png, 100);
  // Raster Skia nie jest juz potrzebny - zwolnic przed dekodowaniem GDI+
  // (HEIC 48 MP to ~190 MB; istotne w wersji 32-bit).
  Img := nil;
  if Length(Bytes) = 0 then
    raise Exception.Create(T('No codec to read the file.'));

  // TBytesStream pracuje na Bytes bez kopiowania calego PNG.
  Stream := TBytesStream.Create(Bytes);
  try
    if AUseICM then
    begin
      Result := DecodeSkiaStream(Stream, True, AProfileSpace, AWantAlpha, AAlpha);
      AICMApplied := Result <> nil;
    end;
    if Result = nil then
      Result := DecodeSkiaStream(Stream, False, AProfileSpace, AWantAlpha, AAlpha);
  finally
    Stream.Free;
  end;
end;

// Jedno podejscie: dekodowanie GDI+ z ICM albo bez. nil = nie udalo sie.
function TryDecodeGDI(const APath: string; AUseICM: Boolean;
  out AProfileSpace: TICCProfileSpace; AWantAlpha: Boolean;
  out AAlpha: TBitmap): TBitmap;
var
  GPBmp: TGPBitmap;
begin
  Result := nil;
  AAlpha := nil;
  AProfileSpace := ipsNone;
  GPBmp := TGPBitmap.Create(WideString(APath), AUseICM);
  try
    if GPBmp.GetWidth = 0 then Exit;
    Result := DecodeGPBitmap(GPBmp, AProfileSpace, AWantAlpha, AAlpha);
  finally
    GPBmp.Free;
  end;
end;

// True, gdy bajty to kompletny profil ICC o przestrzeni danych ASig
// ('CMYK', 'GRAY'; bajty 16-19). Te same kontrole rozmiaru co ReadProfileSpace.
function ProfileHasSpace(const AProfile: TBytes; const ASig: AnsiString): Boolean;
var
  Declared: Cardinal;
begin
  Result := False;
  if Length(AProfile) < 132 then Exit;
  Declared := (Cardinal(AProfile[0]) shl 24) or (Cardinal(AProfile[1]) shl 16) or
    (Cardinal(AProfile[2]) shl 8) or Cardinal(AProfile[3]);
  if (Declared < 132) or (Declared > Cardinal(Length(AProfile))) then Exit;
  Result := (AProfile[16] = Ord(ASig[1])) and (AProfile[17] = Ord(ASig[2])) and
    (AProfile[18] = Ord(ASig[3])) and (AProfile[19] = Ord(ASig[4]));
end;

// Obrot/odbicie wg EXIF Orientation 2..8 dla bitmapy pf24bit - nowa bitmapa.
// Te same przeksztalcenia co ApplyExifOrientation na bitmapie GDI+.
function OrientBitmap(ASrc: TBitmap; AOrientation: Integer): TBitmap;
var
  W, H, DW, DH, X, Y, SX, SY: Integer;
  Rows: array of PByte;
  S, D: PByte;
begin
  W := ASrc.Width;
  H := ASrc.Height;
  if AOrientation >= 5 then
  begin
    DW := H;
    DH := W;
  end
  else
  begin
    DW := W;
    DH := H;
  end;
  SetLength(Rows, H);
  for Y := 0 to H - 1 do
    Rows[Y] := ASrc.ScanLine[Y];
  Result := TBitmap.Create;
  try
    Result.PixelFormat := pf24bit;
    Result.SetSize(DW, DH);
    for Y := 0 to DH - 1 do
    begin
      D := Result.ScanLine[Y];
      for X := 0 to DW - 1 do
      begin
        case AOrientation of
          2: begin SX := W - 1 - X; SY := Y; end;
          3: begin SX := W - 1 - X; SY := H - 1 - Y; end;
          4: begin SX := X; SY := H - 1 - Y; end;
          5: begin SX := Y; SY := X; end;
          6: begin SX := Y; SY := H - 1 - X; end;
          7: begin SX := W - 1 - Y; SY := H - 1 - X; end;
        else
          begin SX := W - 1 - Y; SY := X; end;   // 8
        end;
        S := Rows[SY];
        Inc(S, SX * 3);
        D[0] := S[0];
        D[1] := S[1];
        D[2] := S[2];
        Inc(D, 3);
      end;
    end;
  except
    Result.Free;
    raise;
  end;
end;

// CMYK i skala szarosci z osadzonym profilem (JPEG, TIFF; 2026-12-05).
// GDI+ takich profili nie stosuje (probe8.txt), a CMYK zamienia na RGB po
// swojemu jeszcze przy dekodowaniu, wiec piksele ida z WIC w postaci
// surowej: 32bppCMYK (C,M,Y,K; odwrocony CMYK z Photoshopa dekoder sam
// odwraca) albo 8bppGray - sprawdzone bajt w bajt z PIL
// (tools\tmp\icm_win\test_wic_cmyk.py). Przeliczenie do sRGB robi modul
// kolorow Windows (uColorICM), wiersz po wierszu, wprost do pf24bit.
// nil = plik nie jest CMYK/GRAY z takim profilem albo cos sie nie udalo;
// wtedy zwykla droga GDI+ i stan "profil niezastosowany".
function TryDecodeCMYKGray(const APath: string): TBitmap;

  function Decode: TBitmap;
  var
    Factory: IWICImagingFactory;
    Decoder: IWICBitmapDecoder;
    Frame: IWICBitmapFrameDecode;
    Ctx: IWICColorContext;
    CtxType: WICColorContextType;
    Fmt: WICPixelFormatGUID;
    Kind: TICMSourceKind;
    Sig: AnsiString;
    Bpp, Count, Size, W, H: UINT;
    Profile, Row: TBytes;
    Conv: TICMConverter;
    R: WICRect;
    Y: Integer;
  begin
    Result := nil;
    if Failed(CoCreateInstance(CLSID_WICImagingFactory, nil,
      CLSCTX_INPROC_SERVER, IID_IWICImagingFactory, Factory)) then Exit;
    if Failed(Factory.CreateDecoderFromFilename(PWideChar(APath), GUID_NULL,
      GENERIC_READ, WICDecodeMetadataCacheOnDemand, Decoder)) then Exit;
    if Failed(Decoder.GetFrame(0, Frame)) then Exit;
    if Failed(Frame.GetPixelFormat(Fmt)) then Exit;
    if IsEqualGUID(Fmt, GUID_WICPixelFormat32bppCMYK) then
    begin
      Kind := iskCMYK;
      Sig := 'CMYK';
      Bpp := 4;
    end
    else if IsEqualGUID(Fmt, GUID_WICPixelFormat8bppGray) then
    begin
      Kind := iskGray;
      Sig := 'GRAY';
      Bpp := 1;
    end
    else
      Exit;

    if Failed(Factory.CreateColorContext(Ctx)) then Exit;
    Count := 0;
    if Failed(Frame.GetColorContexts(1, @Ctx, Count)) or (Count = 0) then Exit;
    if Failed(Ctx.GetType(CtxType)) or (CtxType <> WICColorContextProfile) then Exit;
    Size := 0;
    if Failed(Ctx.GetProfileBytes(0, nil, Size)) or (Size = 0) then Exit;
    SetLength(Profile, Size);
    if Failed(Ctx.GetProfileBytes(Size, @Profile[0], Size)) then Exit;
    if not ProfileHasSpace(Profile, Sig) then Exit;

    W := 0;
    H := 0;
    if Failed(Frame.GetSize(W, H)) or (W = 0) or (H = 0) then Exit;
    Conv := TICMConverter.CreateFor(Profile, Kind);
    if Conv = nil then Exit;
    try
      SetLength(Row, W * Bpp);
      Result := TBitmap.Create;
      try
        Result.PixelFormat := pf24bit;
        Result.SetSize(Integer(W), Integer(H));
        R.X := 0;
        R.Width := Integer(W);
        R.Height := 1;
        for Y := 0 to Integer(H) - 1 do
        begin
          R.Y := Y;
          if Failed(Frame.CopyPixels(@R, W * Bpp, W * Bpp, @Row[0])) or
             not Conv.ConvertRow(@Row[0], Result.ScanLine[Y], Integer(W)) then
          begin
            FreeAndNil(Result);
            Exit;
          end;
        end;
      except
        // np. brak pamieci na bitmape - zwykla droga GDI+ zglosi to sama
        FreeAndNil(Result);
      end;
    finally
      Conv.Free;
    end;
  end;

var
  Hr: HRESULT;
  GP: TGPImage;
  Orientation: Integer;
  Tmp: TBitmap;
begin
  // COM jak w TryDecodeWIC; interfejsy WIC zwalniane w Decode
  Hr := CoInitializeEx(nil, COINIT_APARTMENTTHREADED);
  try
    Result := Decode;
  finally
    if Succeeded(Hr) then
      CoUninitialize;
  end;
  if Result = nil then Exit;

  // WIC nie obraca wg EXIF - orientacja z GDI+ (sam odczyt naglowka)
  GP := TGPImage.Create(WideString(APath));
  try
    Orientation := ReadExifOrientation(GP);
  finally
    GP.Free;
  end;
  if (Orientation >= 2) and (Orientation <= 8) then
  begin
    Tmp := Result;
    try
      Result := OrientBitmap(Tmp, Orientation);
    finally
      Tmp.Free;
    end;
  end;
end;

function LoadImageFileEx(const APath: string; AUseICM: Boolean;
  out AICCState: TICCState; AWantAlpha: Boolean; out AAlpha: TBitmap): TBitmap; forward;

function LoadImageFile(const APath: string; AUseICM: Boolean): TBitmap;
var
  State: TICCState;
  Alpha: TBitmap;
begin
  Result := LoadImageFileEx(APath, AUseICM, State, False, Alpha);
end;

function LoadImageFile(const APath: string; AUseICM: Boolean;
  out AICCState: TICCState): TBitmap;
var
  Alpha: TBitmap;
begin
  Result := LoadImageFileEx(APath, AUseICM, AICCState, False, Alpha);
end;

function LoadImageFile(const APath: string; AUseICM: Boolean;
  out AICCState: TICCState; out AAlpha: TBitmap): TBitmap;
begin
  Result := LoadImageFileEx(APath, AUseICM, AICCState, True, AAlpha);
end;

// AWantAlpha = False: maska nie powstaje (AAlpha zawsze nil) - wsad,
// Timelapse, porownania nie placa za odczyt 32-bit.
function LoadImageFileEx(const APath: string; AUseICM: Boolean;
  out AICCState: TICCState; AWantAlpha: Boolean; out AAlpha: TBitmap): TBitmap;
var
  Ext: string;
  Bmp: TBitmap;
  Space: TICCProfileSpace;
  ICMApplied: Boolean;
begin
  AAlpha := nil;
  if not FileExists(APath) then
    raise Exception.CreateFmt(T('File not found: %s'), [APath]);

  Ext := LowerCase(ExtractFileExt(APath));

  if (Ext = '.webp') or (Ext = '.heic') or (Ext = '.heif') or (Ext = '.avif') then
  begin
    Bmp := TryDecodeSkia(APath, AUseICM, Space, ICMApplied, AWantAlpha, AAlpha);
    if Bmp = nil then
      raise Exception.CreateFmt(T('Cannot load: %s'), [APath]);
    if ICMApplied and (Space = ipsRGB) then
      AICCState := icsConverted
    else if Space = ipsNone then
      AICCState := icsNoProfile
    else
      AICCState := icsNotApplied;
    Exit(Bmp);
  end;

  if (Ext = '.iff') or (Ext = '.ilbm') or (Ext = '.lbm') then
  begin
    AICCState := icsNoProfile;  // IFF/ILBM nie przenosi profilu ICC
    Result := LoadILBM(APath);
    Exit;
  end;

  if AUseICM then
  begin
    // CMYK i GRAY z profilem: modul kolorow Windows (GDI+ ich nie przelicza)
    Bmp := TryDecodeCMYKGray(APath);
    if Bmp <> nil then
    begin
      AICCState := icsConverted;
      Exit(Bmp);
    end;
    Bmp := TryDecodeGDI(APath, True, Space, AWantAlpha, AAlpha);
    if Bmp <> nil then
    begin
      // 'icsConverted' tylko dla profilu RGB - CMYK i GRAY GDI+ ignoruje,
      // wiec piksele sa nieprzeliczone i komunikat musi to mowic.
      if Space = ipsRGB then
        AICCState := icsConverted
      else if Space = ipsNone then
        AICCState := icsNoProfile
      else
        AICCState := icsNotApplied;
      Exit(Bmp);
    end;
  end;

  // Bez ICM: jedyna droga przy wylaczonej opcji, zapas po nieudanej konwersji.
  Bmp := TryDecodeGDI(APath, False, Space, AWantAlpha, AAlpha);
  if Bmp = nil then
    raise Exception.CreateFmt(T('Cannot load: %s'), [APath]);

  if Space = ipsNone then
    AICCState := icsNoProfile
  else
    AICCState := icsNotApplied;
  Result := Bmp;
end;

procedure ApplyMaxResolution(ABitmap: TBitmap);
var
  Limit, NW, NH: Integer;
  Scale: Double;
  Tmp: TBitmap;
begin
  if ABitmap = nil then Exit;
  if (ABitmap.Width = 0) or (ABitmap.Height = 0) then Exit;
  if Prefs.MaxResolution = 'original' then Exit;
  if Prefs.MaxResolution = 'fhd' then Limit := 1920
  else if Prefs.MaxResolution = '4k' then Limit := 3840
  else if Prefs.MaxResolution = 'svga' then Limit := 800
  else Exit;
  if (ABitmap.Width <= Limit) and (ABitmap.Height <= Limit) then Exit;
  if ABitmap.Width >= ABitmap.Height then
    Scale := Limit / ABitmap.Width
  else
    Scale := Limit / ABitmap.Height;
  NW := Max(1, Round(ABitmap.Width * Scale));
  NH := Max(1, Round(ABitmap.Height * Scale));
  Tmp := TBitmap.Create;
  try
    Tmp.PixelFormat := pf24bit;
    Tmp.Width := NW;
    Tmp.Height := NH;
    // HALFTONE bezposrednio przez StretchBlt: Canvas.StretchDraw -> TBitmap.Draw
    // sam przestawia tryb na STRETCH_DELETESCANS (Vcl.Graphics.pas:8448-8460),
    // czyli wyrzucanie kolumn i wierszy bez usredniania (mora, schodki)
    SetStretchBltMode(Tmp.Canvas.Handle, HALFTONE);
    SetBrushOrgEx(Tmp.Canvas.Handle, 0, 0, nil);
    Winapi.Windows.StretchBlt(Tmp.Canvas.Handle, 0, 0, NW, NH,
      ABitmap.Canvas.Handle, 0, 0, ABitmap.Width, ABitmap.Height, SRCCOPY);
    ABitmap.Assign(Tmp);
  finally
    Tmp.Free;
  end;
end;

// --- EXIF przy zapisie ------------------------------------------------------
// Biala lista: dane o zdjeciu, ktore maja sens po edycji. Pomijane celowo:
// orientacja (piksele sa juz obrocone - zapisywana 1), wymiary, miniatura,
// tablice kwantyzacji JPEG (0x5090/0x5091, GDI+ dopisuje wlasne), profil ICC
// (piksele po konwersji sa w sRGB), MakerNote (wewnetrzne offsety producenta),
// wskazniki IFD. Sonda: tools/tmp/exif_test/exif_probe.ps1.
function IsCopiedExifTag(AId: PROPID; AStripGPS: Boolean): Boolean;
begin
  if AId <= $001F then
    Exit(not AStripGPS);   // GPS (PropertyTagGpsVer..PropertyTagGpsDestDist)
  case AId of
    $010E, $010F, $0110, $0132, $013B,          // opis, aparat, model, data, autor
    $8298, $829A, $829D, $8822, $8827,          // copyright, czas, przyslona, program, ISO
    $9000, $9003, $9004, $9010, $9011, $9012,   // wersja EXIF, daty, strefy czasowe
    $9201..$920A,                               // migawka..ogniskowa, lampa
    $9290..$9292,                               // ulamki sekund
    $A402, $A403, $A405, $A406,                 // tryb ekspozycji, WB, ogn. 35 mm, scena
    $A432..$A434:                               // obiektyw
      Result := True;
  else
    Result := False;
  end;
end;

// --- Surowy blok EXIF (HEIC -> GDI+, GDI+ -> WebP) ---------------------------
// Blok przenoszony jako bajty od naglowka TIFF ('II*'#0 albo 'MM'#0'*'), bez
// prefiksu 'Exif'#0#0 - tak jak w chunku EXIF WebP (libwebp wycina prefiks
// z APP1 JPEG). Do GDI+ blok wraca jako segment APP1 malego JPEG w pamieci,
// wiec biala lista IsCopiedExifTag i opcja bez GPS dzialaja jak dla JPEG.

type
  EHeicExif = class(Exception);

function IsTiffHeader(const B: TBytes; P: Integer): Boolean;
begin
  Result := (P >= 0) and (P + 8 <= Length(B)) and
    (((B[P] = $49) and (B[P + 1] = $49) and (B[P + 2] = $2A) and (B[P + 3] = 0)) or
     ((B[P] = $4D) and (B[P + 1] = $4D) and (B[P + 2] = 0) and (B[P + 3] = $2A)));
end;

// Element 'Exif' z HEIC/HEIF (ISOBMFF): skrzynka meta (FullBox) z iinf/infe
// (typ elementu), iloc (polozenie danych) i idat (dane wewnatrz meta). Uklad
// pol jak w libheif box.cc (Box_iinf, Box_infe, Box_iloc::parse). Dane
// elementu: 4 bajty BE exif_tiff_header_offset, naglowek TIFF pod 4 + offset
// (ImageMagick coders/heic.c). Pliki z iPhone: offset 6 i 'Exif'#0#0 przed
// TIFF; inne: offset 0. Kazdy blad struktury = pusty wynik, bez wyjatku.
function HeicExifTiff(const APath: string): TBytes;
const
  cMaxMeta = 16 * 1024 * 1024;
  cMaxExif = 1024 * 1024;
  cIinf = $69696E66;   // 'iinf'
  cInfe = $696E6665;   // 'infe'
  cIloc = $696C6F63;   // 'iloc'
  cIdat = $69646174;   // 'idat'
  cExif = $45786966;   // 'Exif'
var
  Meta: TBytes;

  // N bajtow big-endian z Meta (N = 0, 1, 2, 4 albo 8; 8 tylko gdy starsze
  // 4 bajty sa zerowe); poza zakresem - EHeicExif
  function U(P, N: Integer): Cardinal;
  var
    K: Integer;
  begin
    if (P < 0) or (N < 0) or (P + N > Length(Meta)) then
      raise EHeicExif.Create('HEIC');
    if N = 8 then
    begin
      if U(P, 4) <> 0 then
        raise EHeicExif.Create('HEIC');
      Exit(U(P + 4, 4));
    end;
    if N > 4 then
      raise EHeicExif.Create('HEIC');
    Result := 0;
    for K := 0 to N - 1 do
      Result := (Result shl 8) or Meta[P + K];
  end;

  // naglowek skrzynki w Meta od P, w granicy ALimit: typ, poczatek danych, koniec
  procedure BoxAt(P, ALimit: Integer; out ATyp: Cardinal; out AData, AEnd: Integer);
  var
    Sz: Int64;
  begin
    Sz := U(P, 4);
    ATyp := U(P + 4, 4);
    AData := P + 8;
    if Sz = 1 then
    begin
      Sz := U(P + 8, 8);
      AData := P + 16;
    end
    else if Sz = 0 then
      Sz := ALimit - P;
    if (Sz < AData - P) or (P + Sz > ALimit) then
      raise EHeicExif.Create('HEIC');
    AEnd := P + Integer(Sz);
  end;

var
  FS: TFileStream;
  Data: TBytes;
  Head: array[0..15] of Byte;
  FilePos, FileLen, Sz, TiffAt: Int64;
  HLen, P, D, E, P2, D2, E2, Ver, Q, J, K: Integer;
  OffSz, LenSz, BaseSz, IdxSz: Integer;
  IlocD, IlocE, IdatD, IdatE: Integer;
  Typ, Typ2, X, Cnt, N, ItemId, ExifId, Cm, Base, ExtCnt, Off: Cardinal;
  ExtOff, ExtLen: TArray<Cardinal>;
  HaveExif, Found: Boolean;
begin
  Result := nil;
  try
    FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyWrite);
    try
      // 1. skrzynka 'meta' na najwyzszym poziomie pliku
      FileLen := FS.Size;
      FilePos := 0;
      Meta := nil;
      while FilePos + 8 <= FileLen do
      begin
        FS.Position := FilePos;
        FS.ReadBuffer(Head, 8);
        Sz := (Int64(Head[0]) shl 24) or (Int64(Head[1]) shl 16) or
          (Int64(Head[2]) shl 8) or Int64(Head[3]);
        HLen := 8;
        if Sz = 1 then
        begin
          FS.ReadBuffer(Head[8], 8);
          Sz := 0;
          for K := 8 to 15 do
            Sz := (Sz shl 8) or Int64(Head[K]);
          HLen := 16;
        end
        else if Sz = 0 then
          Sz := FileLen - FilePos;
        if (Sz < HLen) or (FilePos + Sz > FileLen) then Exit;
        if (Head[4] = Ord('m')) and (Head[5] = Ord('e')) and
           (Head[6] = Ord('t')) and (Head[7] = Ord('a')) then
        begin
          if (Sz - HLen < 4) or (Sz - HLen > cMaxMeta) then Exit;
          SetLength(Meta, Sz - HLen);
          FS.Position := FilePos + HLen;
          FS.ReadBuffer(Meta[0], Length(Meta));
          Break;
        end;
        Inc(FilePos, Sz);
      end;
      if Length(Meta) < 4 then Exit;

      // 2. skrzynki wewnatrz meta (po 4 bajtach wersji i flag): numer elementu
      //    'Exif' z iinf, polozenie iloc i idat do kroku 3
      ExifId := 0;
      HaveExif := False;
      IlocD := -1;
      IlocE := -1;
      IdatD := -1;
      IdatE := -1;
      P := 4;
      while P + 8 <= Length(Meta) do
      begin
        BoxAt(P, Length(Meta), Typ, D, E);
        if Typ = cIinf then
        begin
          // wersja 0: entry_count 16 bitow, wyzsze: 32 bity
          if U(D, 1) = 0 then
            P2 := D + 6
          else
            P2 := D + 8;
          while (P2 + 8 <= E) and not HaveExif do
          begin
            BoxAt(P2, E, Typ2, D2, E2);
            // infe od wersji 2: item_ID (16 bitow w v2, 32 w v3),
            // item_protection_index (16), item_type (4CC)
            if (Typ2 = cInfe) and (U(D2, 1) >= 2) then
            begin
              Q := D2 + 4;
              if U(D2, 1) = 2 then
              begin
                ItemId := U(Q, 2);
                Inc(Q, 2);
              end
              else
              begin
                ItemId := U(Q, 4);
                Inc(Q, 4);
              end;
              Inc(Q, 2);
              if U(Q, 4) = cExif then
              begin
                ExifId := ItemId;
                HaveExif := True;
              end;
            end;
            P2 := E2;
          end;
        end
        else if Typ = cIloc then
        begin
          IlocD := D;
          IlocE := E;
        end
        else if Typ = cIdat then
        begin
          IdatD := D;
          IdatE := E;
        end;
        P := E;
      end;
      if (not HaveExif) or (IlocD < 0) then Exit;

      // 3. iloc: wersje 0-2; rozmiary pol po 4 bity, construction_method
      //    od wersji 1 (0 = przesuniecie w pliku, 1 = w idat)
      Ver := U(IlocD, 1);
      if Ver > 2 then Exit;
      Q := IlocD + 4;
      X := U(Q, 2);
      Inc(Q, 2);
      OffSz := (X shr 12) and $F;
      LenSz := (X shr 8) and $F;
      BaseSz := (X shr 4) and $F;
      if Ver >= 1 then
        IdxSz := X and $F
      else
        IdxSz := 0;
      if Ver < 2 then
      begin
        Cnt := U(Q, 2);
        Inc(Q, 2);
      end
      else
      begin
        Cnt := U(Q, 4);
        Inc(Q, 4);
      end;
      Found := False;
      Cm := 0;
      Base := 0;
      N := 0;
      while (N < Cnt) and not Found do
      begin
        if Ver < 2 then
        begin
          ItemId := U(Q, 2);
          Inc(Q, 2);
        end
        else
        begin
          ItemId := U(Q, 4);
          Inc(Q, 4);
        end;
        Cm := 0;
        if Ver >= 1 then
        begin
          Cm := U(Q, 2) and $F;
          Inc(Q, 2);
        end;
        Inc(Q, 2);   // data_reference_index
        Base := U(Q, BaseSz);
        Inc(Q, BaseSz);
        ExtCnt := U(Q, 2);
        Inc(Q, 2);
        SetLength(ExtOff, ExtCnt);
        SetLength(ExtLen, ExtCnt);
        for J := 0 to Integer(ExtCnt) - 1 do
        begin
          Inc(Q, IdxSz);   // extent_index
          ExtOff[J] := U(Q, OffSz);
          Inc(Q, OffSz);
          ExtLen[J] := U(Q, LenSz);
          Inc(Q, LenSz);
        end;
        if Q > IlocE then Exit;
        Found := ItemId = ExifId;
        Inc(N);
      end;
      if not Found then Exit;

      // 4. dane elementu z kolejnych zakresow (dlugosc 0 = "do konca" - pomijane)
      Data := nil;
      for J := 0 to High(ExtOff) do
      begin
        if (ExtLen[J] = 0) or (Length(Data) + Int64(ExtLen[J]) > cMaxExif) then Exit;
        P := Length(Data);
        SetLength(Data, P + Integer(ExtLen[J]));
        if Cm = 0 then
        begin
          if Int64(Base) + ExtOff[J] + ExtLen[J] > FileLen then Exit;
          FS.Position := Int64(Base) + ExtOff[J];
          FS.ReadBuffer(Data[P], ExtLen[J]);
        end
        else if Cm = 1 then
        begin
          if (IdatD < 0) or (Int64(IdatD) + Base + ExtOff[J] + ExtLen[J] > IdatE) then Exit;
          Move(Meta[IdatD + Integer(Base + ExtOff[J])], Data[P], ExtLen[J]);
        end
        else
          Exit;
      end;

      // 5. naglowek TIFF pod 4 + exif_tiff_header_offset
      if Length(Data) < 12 then Exit;
      Off := (Cardinal(Data[0]) shl 24) or (Cardinal(Data[1]) shl 16) or
        (Cardinal(Data[2]) shl 8) or Cardinal(Data[3]);
      TiffAt := 4 + Int64(Off);
      if (TiffAt > Length(Data) - 8) or not IsTiffHeader(Data, Integer(TiffAt)) then Exit;
      Result := Copy(Data, Integer(TiffAt), Length(Data) - Integer(TiffAt));
    finally
      FS.Free;
    end;
  except
    // plik nieczytelny albo nietypowy: bez EXIF, zapis obrazu idzie dalej
    Result := nil;
  end;
end;

// Chunk 'EXIF' z kontenera RIFF WebP: chunki FourCC + rozmiar LE32, bajt
// dopelnienia przy nieparzystej dlugosci (specyfikacja Google). Payload wg
// specyfikacji zaczyna sie od naglowka TIFF; wariant z prefiksem 'Exif'#0#0
// (niektore programy) tez przyjmowany. Blad struktury = pusty wynik.
function WebPExifTiff(const APath: string): TBytes;
const
  cMaxExif = 1024 * 1024;
var
  FS: TFileStream;
  Head: array[0..11] of Byte;
  FilePos, FileLen: Int64;
  Sz: Cardinal;
  Data: TBytes;
  S: Integer;
begin
  Result := nil;
  try
    FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyWrite);
    try
      FileLen := FS.Size;
      if FileLen < 20 then Exit;
      FS.ReadBuffer(Head, 12);
      if (Head[0] <> Ord('R')) or (Head[1] <> Ord('I')) or (Head[2] <> Ord('F')) or
         (Head[3] <> Ord('F')) or (Head[8] <> Ord('W')) or (Head[9] <> Ord('E')) or
         (Head[10] <> Ord('B')) or (Head[11] <> Ord('P')) then Exit;
      FilePos := 12;
      while FilePos + 8 <= FileLen do
      begin
        FS.Position := FilePos;
        FS.ReadBuffer(Head, 8);
        Sz := Cardinal(Head[4]) or (Cardinal(Head[5]) shl 8) or
          (Cardinal(Head[6]) shl 16) or (Cardinal(Head[7]) shl 24);
        if FilePos + 8 + Sz > FileLen then Exit;
        if (Head[0] = Ord('E')) and (Head[1] = Ord('X')) and (Head[2] = Ord('I')) and
           (Head[3] = Ord('F')) then
        begin
          if (Sz < 8) or (Sz > cMaxExif) then Exit;
          SetLength(Data, Sz);
          FS.ReadBuffer(Data[0], Sz);
          S := 0;
          if (Sz >= 14) and (Data[0] = Ord('E')) and (Data[1] = Ord('x')) and
             (Data[2] = Ord('i')) and (Data[3] = Ord('f')) and (Data[4] = 0) and
             (Data[5] = 0) then
            S := 6;
          if IsTiffHeader(Data, S) then
            Result := Copy(Data, S, Length(Data) - S);
          Exit;
        end;
        FilePos := FilePos + 8 + Sz + (Sz and 1);
      end;
    finally
      FS.Free;
    end;
  except
    // plik nieczytelny: bez EXIF, zapis obrazu idzie dalej
    Result := nil;
  end;
end;

// Maly JPEG w pamieci z blokiem TIFF jako APP1 (za JFIF APP0) - GDI+ czyta
// z niego wlasciwosci jak z pliku JPEG. nil, gdy blok nie miesci sie
// w segmencie (64 KB). Zwalnia wolajacy.
function JpegWithExifTiff(const ATiff: TBytes): TMemoryStream;
var
  Bmp: TBitmap;
  JPEGImg: TJPEGImage;
  Base: TMemoryStream;
  B: TBytes;
  P, SegLen: Integer;
  Hdr: array[0..9] of Byte;
begin
  Result := nil;
  SegLen := 2 + 6 + Length(ATiff);
  if (Length(ATiff) = 0) or (SegLen > $FFFF) then Exit;
  Base := TMemoryStream.Create;
  try
    Bmp := TBitmap.Create;
    try
      Bmp.PixelFormat := pf24bit;
      Bmp.SetSize(8, 8);
      JPEGImg := TJPEGImage.Create;
      try
        JPEGImg.Assign(Bmp);
        JPEGImg.SaveToStream(Base);
      finally
        JPEGImg.Free;
      end;
    finally
      Bmp.Free;
    end;
    SetLength(B, Base.Size);
    if Length(B) < 4 then Exit;
    Base.Position := 0;
    Base.ReadBuffer(B[0], Length(B));
  finally
    Base.Free;
  end;
  if (B[0] <> $FF) or (B[1] <> $D8) then Exit;
  P := 2;
  if (Length(B) >= 6) and (B[2] = $FF) and (B[3] = $E0) then
    P := 4 + ((B[4] shl 8) or B[5]);
  if P > Length(B) then Exit;
  Hdr[0] := $FF;
  Hdr[1] := $E1;
  Hdr[2] := Byte(SegLen shr 8);
  Hdr[3] := Byte(SegLen);
  Hdr[4] := Ord('E');
  Hdr[5] := Ord('x');
  Hdr[6] := Ord('i');
  Hdr[7] := Ord('f');
  Hdr[8] := 0;
  Hdr[9] := 0;
  Result := TMemoryStream.Create;
  Result.WriteBuffer(B[0], P);
  Result.WriteBuffer(Hdr, SizeOf(Hdr));
  Result.WriteBuffer(ATiff[0], Length(ATiff));
  Result.WriteBuffer(B[P], Length(B) - P);
  Result.Position := 0;
end;

// Wybrane wlasciwosci (biala lista) z otwartej bitmapy GDI+.
function CollectExifItems(GPBmp: TGPBitmap; AStripGPS: Boolean): TArray<Pointer>;
var
  Count, Sz: UINT;
  Ids: array of PROPID;
  I: Integer;
  P: PPropertyItem;
begin
  Result := nil;
  if GPBmp.GetWidth = 0 then Exit;
  Count := GPBmp.GetPropertyCount;
  if Count = 0 then Exit;
  SetLength(Ids, Count);
  if GPBmp.GetPropertyIdList(Count, @Ids[0]) <> Ok then Exit;
  for I := 0 to Integer(Count) - 1 do
  begin
    if not IsCopiedExifTag(Ids[I], AStripGPS) then Continue;
    Sz := GPBmp.GetPropertyItemSize(Ids[I]);
    if Sz = 0 then Continue;
    GetMem(P, Sz);
    if GPBmp.GetPropertyItem(Ids[I], Sz, P) = Ok then
      Result := Result + [Pointer(P)]
    else
      FreeMem(P);
  end;
end;

// Odczyt wybranych wlasciwosci z pliku zrodlowego, PRZED zapisem (zrodlo moze
// byc tym samym plikiem). Bitmapa GDI+ jest zwalniana od razu, wiec plik nie
// zostaje zablokowany. JPEG/TIFF czyta GDI+; HEIC/HEIF - blok EXIF z kontenera
// (HeicExifTiff), WebP - chunk EXIF (WebPExifTiff); oba przez maly JPEG
// w pamieci.
function ReadExifForCopy(const ASrc: string; AStripGPS: Boolean): TArray<Pointer>;
var
  Ext: string;
  GPBmp: TGPBitmap;
  MS: TMemoryStream;
begin
  Result := nil;
  if (ASrc = '') or not FileExists(ASrc) then Exit;
  Ext := LowerCase(ExtractFileExt(ASrc));
  if (Ext = '.heic') or (Ext = '.heif') or (Ext = '.webp') then
  begin
    if Ext = '.webp' then
      MS := JpegWithExifTiff(WebPExifTiff(ASrc))
    else
      MS := JpegWithExifTiff(HeicExifTiff(ASrc));
    if MS = nil then Exit;
    try
      GPBmp := TGPBitmap.Create(TStreamAdapter.Create(MS, soReference));
      try
        Result := CollectExifItems(GPBmp, AStripGPS);
      finally
        GPBmp.Free;   // bitmapa przed strumieniem (soReference)
      end;
    finally
      MS.Free;
    end;
    Exit;
  end;
  if not ((Ext = '.jpg') or (Ext = '.jpeg') or (Ext = '.tif') or (Ext = '.tiff')) then
    Exit;
  GPBmp := TGPBitmap.Create(WideString(ASrc));
  try
    Result := CollectExifItems(GPBmp, AStripGPS);
  finally
    GPBmp.Free;
  end;
end;

procedure FreeExifCopy(var AItems: TArray<Pointer>);
var
  P: Pointer;
begin
  for P in AItems do
    FreeMem(P);
  AItems := nil;
end;

// Wlasciwosci na bitmape GDI+ przed Save; orientacja zawsze 1 (normalna).
procedure ApplyExifCopy(GPBmp: TGPBitmap; const AItems: TArray<Pointer>);
var
  P: Pointer;
  Orient: Word;
  Item: TPropertyItem;
begin
  for P in AItems do
    GPBmp.SetPropertyItem(PPropertyItem(P)^);
  Orient := 1;
  Item.id := $0112;
  Item.length := SizeOf(Orient);
  Item.type_ := PropertyTagTypeShort;
  Item.value := @Orient;
  GPBmp.SetPropertyItem(Item);
end;

// Blok TIFF z wybranych wlasciwosci: GDI+ zapisuje je w malym JPEG w pamieci,
// z ktorego wycinany jest segment APP1 bez prefiksu 'Exif'#0#0. nil, gdy
// GDI+ nie zapisal APP1.
function BuildExifTiff(const AItems: TArray<Pointer>): TBytes;
var
  GPBmp: TGPBitmap;
  EncoderClsid: TGUID;
  MS: TMemoryStream;
  B: TBytes;
  P, SegLen: Integer;
begin
  Result := nil;
  if Length(AItems) = 0 then Exit;
  if GetEncoderClsid('image/jpeg', EncoderClsid) < 0 then Exit;
  MS := TMemoryStream.Create;
  try
    GPBmp := TGPBitmap.Create(8, 8, PixelFormat24bppRGB);
    try
      ApplyExifCopy(GPBmp, AItems);
      if GPBmp.Save(TStreamAdapter.Create(MS, soReference), EncoderClsid) <> Ok then Exit;
    finally
      GPBmp.Free;
    end;
    SetLength(B, MS.Size);
    if Length(B) < 4 then Exit;
    MS.Position := 0;
    MS.ReadBuffer(B[0], Length(B));
  finally
    MS.Free;
  end;
  // segmenty od SOI do SOS: FF xx, dlugosc BE (z polem dlugosci)
  P := 2;
  while P + 4 <= Length(B) do
  begin
    if (B[P] <> $FF) or (B[P + 1] = $DA) or (B[P + 1] = $D9) then Exit;
    SegLen := (B[P + 2] shl 8) or B[P + 3];
    if (SegLen < 2) or (P + 2 + SegLen > Length(B)) then Exit;
    if (B[P + 1] = $E1) and (SegLen >= 2 + 6 + 8) and
       (B[P + 4] = Ord('E')) and (B[P + 5] = Ord('x')) and (B[P + 6] = Ord('i')) and
       (B[P + 7] = Ord('f')) and (B[P + 8] = 0) and (B[P + 9] = 0) then
    begin
      if IsTiffHeader(B, P + 10) then
        Result := Copy(B, P + 10, SegLen - 8);
      Exit;
    end;
    Inc(P, 2 + SegLen);
  end;
end;

function SameFourCC(const B: TBytes; P: Integer; const S: string): Boolean;
var
  K: Integer;
begin
  Result := (P >= 0) and (P + 4 <= Length(B));
  if not Result then Exit;
  for K := 0 to 3 do
    if B[P + K] <> Ord(S[K + 1]) then
      Exit(False);
end;

function ReadLE32(const B: TBytes; P: Integer): Cardinal;
begin
  Result := Cardinal(B[P]) or (Cardinal(B[P + 1]) shl 8) or
    (Cardinal(B[P + 2]) shl 16) or (Cardinal(B[P + 3]) shl 24);
end;

procedure WriteLE32(AStream: TStream; AValue: Cardinal);
var
  V: array[0..3] of Byte;
begin
  V[0] := Byte(AValue);
  V[1] := Byte(AValue shr 8);
  V[2] := Byte(AValue shr 16);
  V[3] := Byte(AValue shr 24);
  AStream.WriteBuffer(V, 4);
end;

procedure WriteFourCC(AStream: TStream; const S: string);
var
  V: array[0..3] of Byte;
  K: Integer;
begin
  for K := 0 to 3 do
    V[K] := Ord(S[K + 1]);
  AStream.WriteBuffer(V, 4);
end;

// Blok EXIF dopisany do pliku WebP zapisanego przez Skia (Skia nie zapisuje
// metadanych). Kontener RIFF wg specyfikacji Google: VP8X z flaga EXIF ($08),
// chunk 'EXIF' za danymi obrazu, bajt dopelnienia przy nieparzystej dlugosci,
// rozmiar RIFF = plik - 8. Prosty WebP (sam VP8 albo VP8L) dostaje VP8X
// z wymiarami z naglowka strumienia; flaga alfa ($10) z bitu alpha_is_used
// VP8L. Nietypowy plik albo blad zapisu - plik bez zmian (obraz zostaje,
// tylko bez EXIF). Zapis przez plik tymczasowy i podmiane.
procedure AddExifToWebP(const APath: string; const ATiff: TBytes);
var
  B: TBytes;
  FS: TFileStream;
  Res: TMemoryStream;
  P: Int64;
  W, H: Cardinal;
  Flags: Byte;
  Simple: Boolean;
  V: Cardinal;
  X: array[0..9] of Byte;
  TmpPath: string;
begin
  if Length(ATiff) = 0 then Exit;
  TmpPath := APath + '.exif.tmp';
  try
    FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyWrite);
    try
      SetLength(B, FS.Size);
      if Length(B) < 30 then Exit;
      FS.ReadBuffer(B[0], Length(B));
    finally
      FS.Free;
    end;
    if not (SameFourCC(B, 0, 'RIFF') and SameFourCC(B, 8, 'WEBP')) then Exit;
    if Int64(ReadLE32(B, 4)) + 8 <> Length(B) then Exit;
    // chunki: spojna struktura i brak wlasnego EXIF
    P := 12;
    while P < Length(B) do
    begin
      if P + 8 > Length(B) then Exit;
      if SameFourCC(B, Integer(P), 'EXIF') then Exit;
      V := ReadLE32(B, Integer(P) + 4);
      P := P + 8 + V + (V and 1);
    end;
    if P <> Length(B) then Exit;

    W := 0;
    H := 0;
    Flags := $08;
    Simple := True;
    if SameFourCC(B, 12, 'VP8X') then
    begin
      Simple := False;
      B[20] := B[20] or $08;
    end
    else if SameFourCC(B, 12, 'VP8L') then
    begin
      // sygnatura $2F, potem 14 bitow szer.-1, 14 bitow wys.-1, alpha_is_used
      if B[20] <> $2F then Exit;
      V := ReadLE32(B, 21);
      W := (V and $3FFF) + 1;
      H := ((V shr 14) and $3FFF) + 1;
      if ((V shr 28) and 1) <> 0 then
        Flags := Flags or $10;
    end
    else if SameFourCC(B, 12, 'VP8 ') then
    begin
      // ramka kluczowa: 3 bajty znacznika, kod startu 9D 01 2A, wymiary 14 bitow LE
      if (B[23] <> $9D) or (B[24] <> $01) or (B[25] <> $2A) then Exit;
      W := (Cardinal(B[26]) or (Cardinal(B[27]) shl 8)) and $3FFF;
      H := (Cardinal(B[28]) or (Cardinal(B[29]) shl 8)) and $3FFF;
    end
    else
      Exit;
    if Simple and ((W = 0) or (H = 0)) then Exit;

    Res := TMemoryStream.Create;
    try
      Res.WriteBuffer(B[0], 4);   // 'RIFF', rozmiar poprawiany nizej
      WriteLE32(Res, 0);
      Res.WriteBuffer(B[8], 4);   // 'WEBP'
      if Simple then
      begin
        WriteFourCC(Res, 'VP8X');
        WriteLE32(Res, 10);
        FillChar(X, SizeOf(X), 0);
        X[0] := Flags;
        X[4] := Byte(W - 1);
        X[5] := Byte((W - 1) shr 8);
        X[6] := Byte((W - 1) shr 16);
        X[7] := Byte(H - 1);
        X[8] := Byte((H - 1) shr 8);
        X[9] := Byte((H - 1) shr 16);
        Res.WriteBuffer(X, SizeOf(X));
      end;
      Res.WriteBuffer(B[12], Length(B) - 12);
      WriteFourCC(Res, 'EXIF');
      WriteLE32(Res, Length(ATiff));
      Res.WriteBuffer(ATiff[0], Length(ATiff));
      if Odd(Length(ATiff)) then
      begin
        X[0] := 0;
        Res.WriteBuffer(X, 1);
      end;
      Res.Position := 4;
      WriteLE32(Res, Cardinal(Res.Size - 8));
      Res.SaveToFile(TmpPath);
    finally
      Res.Free;
    end;
    if not MoveFileEx(PChar(TmpPath), PChar(APath), MOVEFILE_REPLACE_EXISTING) then
      System.SysUtils.DeleteFile(TmpPath);
  except
    // np. brak miejsca na dysku: obraz zapisany przez Skia zostaje bez EXIF
    if FileExists(TmpPath) then
      System.SysUtils.DeleteFile(TmpPath);
  end;
end;

// Koder TIFF w GDI+ zapisuje znaczniki EXIF plasko w IFD0 (bez podkatalogu
// 0x8769), a znaczniki GPS (numery 0..31 koliduja z numeracja TIFF) pomija.
// Eksplorator czyta date wykonania, ekspozycje i GPS tylko z podkatalogow
// (proba: tools/tmp/exif_webp/fix_tiff_ifd.py, shell_props.ps1). Po zapisie na
// koncu pliku dopisywane sa: wartosci GPS, podkatalog GPS (0x8825) z AItems,
// podkatalog EXIF (kopie wpisow EXIF z IFD0, wartosci zostaja na miejscu)
// i nowy IFD0 = stary + oba wskazniki; naglowek wskazuje nowy IFD0, stary
// zostaje jako nieuzywane bajty. Wpisy EXIF zostaja tez w IFD0, bo dekoder
// TIFF w GDI+ czyta wlasciwosci tylko z IFD0 (bez nich zapis TIFF -> JPEG
// zgubilby date). Tylko TIFF 'II' z jednym obrazem (tak zapisuje GDI+).
// Nietypowy plik albo blad zapisu - plik bez zmian.
type
  TIfdEntry = array[0..11] of Byte;
  TIfdEntries = array of TIfdEntry;

procedure AddTiffExifIfds(const APath: string; const AItems: TArray<Pointer>);
const
  cTypeSize: array[1..10] of Integer = (1, 1, 2, 4, 8, 0, 1, 0, 4, 8);
var
  Res: TMemoryStream;

  function EntryTag(const E: TIfdEntry): Word;
  begin
    Result := E[0] or (E[1] shl 8);
  end;

  function MakeEntry(ATag, AType: Word; ACount, AValue: Cardinal): TIfdEntry;
  var
    K: Integer;
  begin
    Result[0] := Byte(ATag);
    Result[1] := Byte(ATag shr 8);
    Result[2] := Byte(AType);
    Result[3] := Byte(AType shr 8);
    for K := 0 to 3 do
    begin
      Result[4 + K] := Byte(ACount shr (8 * K));
      Result[8 + K] := Byte(AValue shr (8 * K));
    end;
  end;

  // wpisy katalogu TIFF rosnaco wg numeru znacznika (wymog specyfikacji)
  procedure SortEntries(var A: TIfdEntries);
  var
    K, M: Integer;
    T: TIfdEntry;
  begin
    for K := 1 to High(A) do
    begin
      T := A[K];
      M := K - 1;
      while (M >= 0) and (EntryTag(A[M]) > EntryTag(T)) do
      begin
        A[M + 1] := A[M];
        Dec(M);
      end;
      A[M + 1] := T;
    end;
  end;

  // wyrownanie do parzystego przesuniecia (wymog TIFF dla katalogow i wartosci)
  procedure AlignEven;
  var
    Z: Byte;
  begin
    if Odd(Res.Size) then
    begin
      Z := 0;
      Res.WriteBuffer(Z, 1);
    end;
  end;

  function WriteIfd(var A: TIfdEntries): Cardinal;
  var
    K: Integer;
    Cnt: Word;
  begin
    SortEntries(A);
    AlignEven;
    Result := Cardinal(Res.Size);
    Cnt := Length(A);
    Res.WriteBuffer(Cnt, 2);
    for K := 0 to High(A) do
      Res.WriteBuffer(A[K], SizeOf(TIfdEntry));
    WriteLE32(Res, 0);   // brak kolejnego katalogu
  end;

var
  B: TBytes;
  FS: TFileStream;
  O, N, I: Integer;
  Tag: Word;
  Main, Ex, Gps: TIfdEntries;
  E: TIfdEntry;
  P: Pointer;
  Item: PPropertyItem;
  Off: Cardinal;
  TmpPath: string;
begin
  if Length(AItems) = 0 then Exit;
  TmpPath := APath + '.exif.tmp';
  try
    FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyWrite);
    try
      SetLength(B, FS.Size);
      if Length(B) < 16 then Exit;
      FS.ReadBuffer(B[0], Length(B));
    finally
      FS.Free;
    end;
    if (B[0] <> $49) or (B[1] <> $49) or (B[2] <> $2A) or (B[3] <> 0) then Exit;
    O := Integer(ReadLE32(B, 4));
    if (O < 8) or (O > Length(B) - 2) then Exit;
    N := B[O] or (B[O + 1] shl 8);
    if O + 2 + 12 * N + 4 > Length(B) then Exit;
    if ReadLE32(B, O + 2 + 12 * N) <> 0 then Exit;   // wiecej stron - bez zmian

    Main := nil;
    Ex := nil;
    for I := 0 to N - 1 do
    begin
      Move(B[O + 2 + 12 * I], E, SizeOf(E));
      Tag := EntryTag(E);
      if (Tag = $8769) or (Tag = $8825) then Exit;   // podkatalogi juz sa
      Main := Main + [E];
      if (Tag = $829A) or (Tag = $829D) or ((Tag >= $8822) and (Tag <= $8830)) or
         ((Tag >= $9000) and (Tag <= $A4FF)) then
        Ex := Ex + [E];
    end;

    Res := TMemoryStream.Create;
    try
      Res.WriteBuffer(B[0], Length(B));
      // GPS z wlasciwosci GDI+ (wartosci w kolejnosci bajtow 'II'); wartosc
      // do 4 bajtow w samym wpisie, dluzsza - na koncu pliku
      Gps := nil;
      for P in AItems do
      begin
        Item := PPropertyItem(P);
        if (Item.id > $1F) or (Item.type_ < 1) or (Item.type_ > 10) or
           (cTypeSize[Item.type_] = 0) or (Item.length = 0) or
           (Item.length mod Cardinal(cTypeSize[Item.type_]) <> 0) then
          Continue;
        if Item.length <= 4 then
        begin
          E := MakeEntry(Item.id, Item.type_,
            Item.length div Cardinal(cTypeSize[Item.type_]), 0);
          Move(Item.value^, E[8], Item.length);
        end
        else
        begin
          AlignEven;
          Off := Cardinal(Res.Size);
          Res.WriteBuffer(Item.value^, Item.length);
          E := MakeEntry(Item.id, Item.type_,
            Item.length div Cardinal(cTypeSize[Item.type_]), Off);
        end;
        Gps := Gps + [E];
      end;
      if (Length(Ex) = 0) and (Length(Gps) = 0) then Exit;
      if Length(Gps) > 0 then
        Main := Main + [MakeEntry($8825, PropertyTagTypeLong, 1, WriteIfd(Gps))];
      if Length(Ex) > 0 then
        Main := Main + [MakeEntry($8769, PropertyTagTypeLong, 1, WriteIfd(Ex))];
      Off := WriteIfd(Main);
      Res.Position := 4;
      WriteLE32(Res, Off);
      Res.SaveToFile(TmpPath);
    finally
      Res.Free;
    end;
    if not MoveFileEx(PChar(TmpPath), PChar(APath), MOVEFILE_REPLACE_EXISTING) then
      System.SysUtils.DeleteFile(TmpPath);
  except
    // np. brak miejsca na dysku: TIFF zostaje taki, jak zapisal GDI+
    if FileExists(TmpPath) then
      System.SysUtils.DeleteFile(TmpPath);
  end;
end;

// JPEG przez koder GDI+ - tylko gdy sa metadane do przeniesienia (TJPEGImage
// ich nie zapisuje). Bez metadanych zapis idzie jak dotad przez TJPEGImage.
procedure SaveJPEGWithExif(ABitmap: TBitmap; const APath: string;
  const AItems: TArray<Pointer>);
var
  EncoderClsid: TGUID;
  MemStream: TMemoryStream;
  GPBmp: TGPBitmap;
  Params: TEncoderParameters;
  QualityVal: Cardinal;
begin
  if GetEncoderClsid('image/jpeg', EncoderClsid) < 0 then
    raise Exception.Create(T('JPEG save error'));
  MemStream := TMemoryStream.Create;
  try
    ABitmap.SaveToStream(MemStream);
    MemStream.Position := 0;
    GPBmp := TGPBitmap.Create(TStreamAdapter.Create(MemStream, soReference));
    try
      ApplyExifCopy(GPBmp, AItems);
      QualityVal := Prefs.JPGQuality;
      Params.Count := 1;
      Params.Parameter[0].Guid := EncoderQuality;
      Params.Parameter[0].NumberOfValues := 1;
      Params.Parameter[0].Type_ := EncoderParameterValueTypeLong;
      Params.Parameter[0].Value := @QualityVal;
      if GPBmp.Save(PChar(APath), EncoderClsid, @Params) <> Ok then
        raise Exception.Create(T('JPEG save error'));
    finally
      GPBmp.Free;   // bitmapa przed strumieniem (soReference)
    end;
  finally
    MemStream.Free;
  end;
end;

// --- Profil sRGB w zapisanym pliku -------------------------------------------
// Piksele programu sa w sRGB (profil z pliku jest przeliczany przy odczycie),
// wiec zapis oznacza to wprost: JPEG, TIFF i WebP dostaja systemowy profil
// sRGB (3144 bajty), PNG - chunk 'sRGB' (13 bajtow, ten sam sens). Dopisywane
// do gotowego pliku jak EXIF, przez plik tymczasowy i podmiane. Plik z wlasnym
// profilem, nietypowy albo blad zapisu - plik bez zmian.

// Caly plik do pamieci; nil, gdy krotszy niz AMin bajtow.
function ReadWholeFile(const APath: string; AMin: Integer): TBytes;
var
  FS: TFileStream;
begin
  Result := nil;
  FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyWrite);
  try
    if FS.Size < AMin then Exit;
    SetLength(Result, FS.Size);
    FS.ReadBuffer(Result[0], Length(Result));
  finally
    FS.Free;
  end;
end;

// Zapis ARes do pliku tymczasowego i podmiana APath.
procedure ReplaceFileWith(ARes: TMemoryStream; const APath: string);
var
  TmpPath: string;
begin
  TmpPath := APath + '.icc.tmp';
  try
    ARes.SaveToFile(TmpPath);
    if not MoveFileEx(PChar(TmpPath), PChar(APath), MOVEFILE_REPLACE_EXISTING) then
      System.SysUtils.DeleteFile(TmpPath);
  except
    if FileExists(TmpPath) then
      System.SysUtils.DeleteFile(TmpPath);
  end;
end;

// JPEG: segment APP2 'ICC_PROFILE'#0 (numer czesci 1 z 1) za APP0/APP1.
procedure AddICCToJPEG(const APath: string; const AProfile: TBytes);
const
  cSig: AnsiString = 'ICC_PROFILE'#0;
var
  B: TBytes;
  P, Ins, SegLen, L: Integer;
  M: Byte;
  H: array[0..17] of Byte;
  Res: TMemoryStream;
begin
  L := Length(AProfile);
  if (L = 0) or (L > 65535 - 2 - 14) then Exit;
  try
    B := ReadWholeFile(APath, 4);
    if (Length(B) = 0) or (B[0] <> $FF) or (B[1] <> $D8) then Exit;
    // segmenty do SOS: spojna struktura i brak wlasnego profilu
    P := 2;
    Ins := 2;
    while True do
    begin
      if (P + 4 > Length(B)) or (B[P] <> $FF) then Exit;
      M := B[P + 1];
      if (M = $DA) or (M = $D9) then Break;
      SegLen := (B[P + 2] shl 8) or B[P + 3];
      if (SegLen < 2) or (P + 2 + SegLen > Length(B)) then Exit;
      if (M = $E2) and (SegLen >= 2 + 12) and CompareMem(@B[P + 4], PAnsiChar(cSig), 12) then
        Exit;
      if ((M = $E0) or (M = $E1)) and (Ins = P) then
        Ins := P + 2 + SegLen;
      Inc(P, 2 + SegLen);
    end;

    H[0] := $FF;
    H[1] := $E2;
    H[2] := Byte((2 + 14 + L) shr 8);
    H[3] := Byte(2 + 14 + L);
    Move(PAnsiChar(cSig)^, H[4], 12);
    H[16] := 1;
    H[17] := 1;
    Res := TMemoryStream.Create;
    try
      Res.WriteBuffer(B[0], Ins);
      Res.WriteBuffer(H, SizeOf(H));
      Res.WriteBuffer(AProfile[0], L);
      Res.WriteBuffer(B[Ins], Length(B) - Ins);
      ReplaceFileWith(Res, APath);
    finally
      Res.Free;
    end;
  except
    // plik zostaje bez profilu
  end;
end;

// PNG: chunk 'sRGB' (intencja 0 = percepcyjna) zaraz za IHDR.
procedure AddSRGBToPNG(const APath: string);
const
  cPngSig: array[0..7] of Byte = ($89, $50, $4E, $47, $0D, $0A, $1A, $0A);
var
  B: TBytes;
  P, L: Int64;
  Q: Integer;
  C: array[0..12] of Byte;
  Crc: UInt32;
  Res: TMemoryStream;
begin
  try
    B := ReadWholeFile(APath, 33 + 12);
    if Length(B) = 0 then Exit;
    if not CompareMem(@B[0], @cPngSig, 8) then Exit;
    if not SameFourCC(B, 12, 'IHDR') or (B[8] or B[9] or B[10] <> 0) or (B[11] <> 13) then
      Exit;
    // chunki: spojna struktura i brak wlasnego 'sRGB'/'iCCP'
    P := 8;
    while True do
    begin
      if P + 12 > Length(B) then Exit;
      Q := Integer(P);
      L := (Int64(B[Q]) shl 24) or (B[Q + 1] shl 16) or (B[Q + 2] shl 8) or B[Q + 3];
      if SameFourCC(B, Q + 4, 'sRGB') or SameFourCC(B, Q + 4, 'iCCP') then
        Exit;
      if SameFourCC(B, Q + 4, 'IEND') then Break;
      P := P + 12 + L;
    end;

    C[0] := 0; C[1] := 0; C[2] := 0; C[3] := 1;
    C[4] := Ord('s'); C[5] := Ord('R'); C[6] := Ord('G'); C[7] := Ord('B');
    C[8] := 0;
    Crc := System.ZLib.crc32(0, @C[4], 5);
    C[9] := Byte(Crc shr 24);
    C[10] := Byte(Crc shr 16);
    C[11] := Byte(Crc shr 8);
    C[12] := Byte(Crc);
    Res := TMemoryStream.Create;
    try
      Res.WriteBuffer(B[0], 33);
      Res.WriteBuffer(C, SizeOf(C));
      Res.WriteBuffer(B[33], Length(B) - 33);
      ReplaceFileWith(Res, APath);
    finally
      Res.Free;
    end;
  except
    // plik zostaje bez chunku sRGB
  end;
end;

// TIFF: znacznik 34675 (0x8773, UNDEFINED) w IFD0; profil na koncu pliku, nowy
// IFD0 = stary + wpis, naglowek wskazuje nowy (jak w AddTiffExifIfds - stare
// przesuniecia zostaja wazne). Tylko TIFF 'II' z jednym obrazem.
procedure AddICCToTIFF(const APath: string; const AProfile: TBytes);
var
  B: TBytes;
  O, N, I, K: Integer;
  E: TIfdEntry;
  A: TIfdEntries;
  Off: Cardinal;
  Cnt: Word;
  Z: Byte;
  Res: TMemoryStream;
begin
  if Length(AProfile) = 0 then Exit;
  try
    B := ReadWholeFile(APath, 16);
    if Length(B) = 0 then Exit;
    if (B[0] <> $49) or (B[1] <> $49) or (B[2] <> $2A) or (B[3] <> 0) then Exit;
    O := Integer(ReadLE32(B, 4));
    if (O < 8) or (O > Length(B) - 2) then Exit;
    N := B[O] or (B[O + 1] shl 8);
    if O + 2 + 12 * N + 4 > Length(B) then Exit;
    if ReadLE32(B, O + 2 + 12 * N) <> 0 then Exit;   // wiecej stron - bez zmian

    Z := 0;
    Res := TMemoryStream.Create;
    try
      Res.WriteBuffer(B[0], Length(B));
      if Odd(Res.Size) then Res.WriteBuffer(Z, 1);
      Off := Cardinal(Res.Size);
      Res.WriteBuffer(AProfile[0], Length(AProfile));
      FillChar(E, SizeOf(E), 0);
      E[0] := $73;
      E[1] := $87;
      E[2] := 7;   // UNDEFINED
      for K := 0 to 3 do
      begin
        E[4 + K] := Byte(Cardinal(Length(AProfile)) shr (8 * K));
        E[8 + K] := Byte(Off shr (8 * K));
      end;
      // wpisy rosnaco wg numeru znacznika; wlasny profil - bez zmian
      A := nil;
      for I := 0 to N - 1 do
      begin
        if (B[O + 2 + 12 * I] = $73) and (B[O + 3 + 12 * I] = $87) then Exit;
        if (E[0] <> 0) and ((B[O + 2 + 12 * I] or (B[O + 3 + 12 * I] shl 8)) > $8773) then
        begin
          A := A + [E];
          E[0] := 0;   // juz wstawiony
        end;
        SetLength(A, Length(A) + 1);
        Move(B[O + 2 + 12 * I], A[High(A)], SizeOf(TIfdEntry));
      end;
      if E[0] <> 0 then
        A := A + [E];
      if Odd(Res.Size) then Res.WriteBuffer(Z, 1);
      Off := Cardinal(Res.Size);
      Cnt := Length(A);
      Res.WriteBuffer(Cnt, 2);
      for I := 0 to High(A) do
        Res.WriteBuffer(A[I], SizeOf(TIfdEntry));
      WriteLE32(Res, 0);   // brak kolejnego katalogu
      Res.Position := 4;
      WriteLE32(Res, Off);
      ReplaceFileWith(Res, APath);
    finally
      Res.Free;
    end;
  except
    // plik zostaje bez profilu
  end;
end;

// WebP: chunk 'ICCP' zaraz za VP8X, flaga ICC ($20) w VP8X. Prosty WebP (sam
// VP8 albo VP8L) dostaje VP8X z wymiarami, jak w AddExifToWebP.
procedure AddICCToWebP(const APath: string; const AProfile: TBytes);
var
  B: TBytes;
  P: Int64;
  S: Integer;
  V, W, H: Cardinal;
  Flags: Byte;
  X: array[0..9] of Byte;
  Res: TMemoryStream;
begin
  if Length(AProfile) = 0 then Exit;
  try
    B := ReadWholeFile(APath, 30);
    if Length(B) = 0 then Exit;
    if not (SameFourCC(B, 0, 'RIFF') and SameFourCC(B, 8, 'WEBP')) then Exit;
    if Int64(ReadLE32(B, 4)) + 8 <> Length(B) then Exit;
    // chunki: spojna struktura i brak wlasnego ICCP
    P := 12;
    while P < Length(B) do
    begin
      if P + 8 > Length(B) then Exit;
      if SameFourCC(B, Integer(P), 'ICCP') then Exit;
      V := ReadLE32(B, Integer(P) + 4);
      P := P + 8 + V + (V and 1);
    end;
    if P <> Length(B) then Exit;

    Res := TMemoryStream.Create;
    try
      Res.WriteBuffer(B[0], 4);   // 'RIFF', rozmiar poprawiany nizej
      WriteLE32(Res, 0);
      Res.WriteBuffer(B[8], 4);   // 'WEBP'
      if SameFourCC(B, 12, 'VP8X') then
      begin
        if ReadLE32(B, 16) <> 10 then Exit;
        B[20] := B[20] or $20;
        Res.WriteBuffer(B[12], 18);
        S := 30;
      end
      else
      begin
        Flags := $20;
        if SameFourCC(B, 12, 'VP8L') then
        begin
          // sygnatura $2F, potem 14 bitow szer.-1, 14 bitow wys.-1, alpha_is_used
          if B[20] <> $2F then Exit;
          V := ReadLE32(B, 21);
          W := (V and $3FFF) + 1;
          H := ((V shr 14) and $3FFF) + 1;
          if ((V shr 28) and 1) <> 0 then
            Flags := Flags or $10;
        end
        else if SameFourCC(B, 12, 'VP8 ') then
        begin
          // ramka kluczowa: 3 bajty znacznika, kod startu 9D 01 2A, wymiary 14 bitow LE
          if (B[23] <> $9D) or (B[24] <> $01) or (B[25] <> $2A) then Exit;
          W := (Cardinal(B[26]) or (Cardinal(B[27]) shl 8)) and $3FFF;
          H := (Cardinal(B[28]) or (Cardinal(B[29]) shl 8)) and $3FFF;
        end
        else
          Exit;
        if (W = 0) or (H = 0) then Exit;
        WriteFourCC(Res, 'VP8X');
        WriteLE32(Res, 10);
        FillChar(X, SizeOf(X), 0);
        X[0] := Flags;
        X[4] := Byte(W - 1);
        X[5] := Byte((W - 1) shr 8);
        X[6] := Byte((W - 1) shr 16);
        X[7] := Byte(H - 1);
        X[8] := Byte((H - 1) shr 8);
        X[9] := Byte((H - 1) shr 16);
        Res.WriteBuffer(X, SizeOf(X));
        S := 12;
      end;
      WriteFourCC(Res, 'ICCP');
      WriteLE32(Res, Length(AProfile));
      Res.WriteBuffer(AProfile[0], Length(AProfile));
      if Odd(Length(AProfile)) then
      begin
        X[0] := 0;
        Res.WriteBuffer(X, 1);
      end;
      Res.WriteBuffer(B[S], Length(B) - S);
      Res.Position := 4;
      WriteLE32(Res, Cardinal(Res.Size - 8));
      ReplaceFileWith(Res, APath);
    finally
      Res.Free;
    end;
  except
    // plik zostaje bez profilu
  end;
end;

procedure SaveImageFile(ABitmap: TBitmap; const APath: string;
  const AExifSource: string);
var
  Ext: string;
  Exif: TArray<Pointer>;
  JPEGImg: TJPEGImage;
  GIFImg: TGIFImage;
  GPBmp: TGPBitmap;
  EncoderClsid: TGUID;
  MemStream: TMemoryStream;
  P: Pointer;
  Params: PEncoderParameters;
  P2: PEncoderParameter;
  CompVal: Cardinal;
  QualityVal: Cardinal;
  Pix: TBytes;
begin
  Ext := LowerCase(ExtractFileExt(APath));
  Exif := nil;
  // metadane czytane przed zapisem - zrodlo moze byc tym samym plikiem
  if Prefs.KeepMetadata and ((Ext = '.jpg') or (Ext = '.jpeg') or
     (Ext = '.tif') or (Ext = '.tiff') or (Ext = '.webp')) then
    Exif := ReadExifForCopy(AExifSource, Prefs.StripGPS);
  try

  if (Ext = '.jpg') or (Ext = '.jpeg') then
  begin
    if Length(Exif) > 0 then
      SaveJPEGWithExif(ABitmap, APath, Exif)
    else
    begin
      JPEGImg := TJPEGImage.Create;
      try
        JPEGImg.Assign(ABitmap);
        JPEGImg.CompressionQuality := Prefs.JPGQuality;
        JPEGImg.SaveToFile(APath);
      finally
        JPEGImg.Free;
      end;
    end;
  end
  else if Ext = '.png' then
    SaveBitmapAsPNG(ABitmap, APath)
  else if Ext = '.gif' then
  begin
    GIFImg := TGIFImage.Create;
    try
      GIFImg.Assign(ABitmap);
      GIFImg.SaveToFile(APath);
    finally
      GIFImg.Free;
    end;
  end
  else if Ext = '.bmp' then
  begin
    ABitmap.SaveToFile(APath);
  end
  else if (Ext = '.tif') or (Ext = '.tiff') then
  begin
    if GetEncoderClsid('image/tiff', EncoderClsid) < 0 then
      raise Exception.Create(T('No TIFF encoder in the system.'));
    MemStream := TMemoryStream.Create;
    try
      if ABitmap.PixelFormat = pf32bit then
      begin
        // kanal alfa: GDI+ bitmapa ARGB na buforze Pix (zyje do konca procedury)
        Pix := BitmapToTopDownBGRA(ABitmap);
        GPBmp := TGPBitmap.Create(ABitmap.Width, ABitmap.Height,
          ABitmap.Width * 4, PixelFormat32bppARGB, @Pix[0]);
      end
      else
      begin
        ABitmap.SaveToStream(MemStream);
        MemStream.Position := 0;
        GPBmp := TGPBitmap.Create(TStreamAdapter.Create(MemStream, soReference));
      end;
      try
        // Allocate space for TEncoderParameters (aligned, 1 slot) + 1 extra slot
        P := AllocMem(SizeOf(TEncoderParameters) + SizeOf(TEncoderParameter));
        try
          Params := PEncoderParameters(P);
          Params.Count := 1;
          Params.Parameter[0].Guid := EncoderCompression;
          Params.Parameter[0].NumberOfValues := 1;
          Params.Parameter[0].Type_ := EncoderParameterValueTypeLong;
          case Prefs.TIFFCompression of
            0: CompVal := Ord(EncoderValueCompressionLZW);
            1: CompVal := Ord(EncoderValueCompressionNone);
            2: CompVal := EncoderValueCompressionJPEG;
          else
            CompVal := Ord(EncoderValueCompressionLZW);
          end;
          Params.Parameter[0].Value := @CompVal;

          if Prefs.TIFFCompression = 2 then
          begin
            Params.Count := 2;
            P2 := @Params.Parameter[0];
            Inc(P2);
            P2.Guid := EncoderQuality;
            P2.NumberOfValues := 1;
            P2.Type_ := EncoderParameterValueTypeLong;
            QualityVal := Prefs.TIFFJPEGQuality;
            P2.Value := @QualityVal;
          end;

          if Length(Exif) > 0 then
            ApplyExifCopy(GPBmp, Exif);
          if GPBmp.Save(PChar(APath), EncoderClsid, Params) <> Ok then
            raise Exception.Create(T('TIFF save error'));
        finally
          FreeMem(P);
        end;
      finally
        GPBmp.Free;
      end;
      // GDI+ nie zapisuje podkatalogow EXIF/GPS - dopisywane do gotowego pliku
      if Length(Exif) > 0 then
        AddTiffExifIfds(APath, Exif);
    finally
      MemStream.Free;
    end;
  end
  else if Ext = '.webp' then
  begin
    SaveBitmapAsWebP(ABitmap, APath, Prefs.WebPQuality);
    // Skia nie zapisuje metadanych - blok EXIF dopisywany do gotowego pliku
    if Length(Exif) > 0 then
      AddExifToWebP(APath, BuildExifTiff(Exif));
  end
  else
    raise Exception.CreateFmt(T('Unsupported save format: %s'), [Ext]);

  // profil sRGB w gotowym pliku (BMP i GIF bez zmian)
  if (Ext = '.jpg') or (Ext = '.jpeg') then
    AddICCToJPEG(APath, SRGBProfileBytes)
  else if Ext = '.png' then
    AddSRGBToPNG(APath)
  else if (Ext = '.tif') or (Ext = '.tiff') then
    AddICCToTIFF(APath, SRGBProfileBytes)
  else if Ext = '.webp' then
    AddICCToWebP(APath, SRGBProfileBytes);

  finally
    FreeExifCopy(Exif);
  end;
end;

function SaveFormatKeepsAlpha(const APath: string): Boolean;
var
  Ext: string;
begin
  Ext := LowerCase(ExtractFileExt(APath));
  Result := (Ext = '.png') or (Ext = '.webp') or
    (((Ext = '.tif') or (Ext = '.tiff')) and (Prefs.TIFFCompression <> 2));
end;

function GetImageFilter: string;
begin
  Result :=
    T('All supported') + '|*.bmp;*.jpg;*.jpeg;*.png;*.gif;*.tif;*.tiff;*.webp;*.heic;*.heif;*.avif;*.iff;*.ilbm;*.lbm|' +
    'PNG|*.png|' +
    'JPEG|*.jpg;*.jpeg|' +
    'BMP|*.bmp|' +
    'GIF|*.gif|' +
    'TIFF|*.tif;*.tiff|' +
    'WebP|*.webp|' +
    'HEIC/HEIF|*.heic;*.heif|' +
    'AVIF|*.avif|' +
    'IFF ILBM|*.iff;*.ilbm;*.lbm';
end;

function GetSaveImageFilter: string;
begin
  Result :=
    'PNG|*.png|' +
    'JPEG|*.jpg;*.jpeg|' +
    'BMP|*.bmp|' +
    'GIF|*.gif|' +
    'TIFF|*.tif;*.tiff|' +
    'WebP|*.webp';
end;

initialization

finalization

end.
