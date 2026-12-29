unit uImageIO;

interface

uses
  System.SysUtils, System.Classes, System.Math,
  Winapi.Windows, Winapi.ActiveX, Winapi.GDIPAPI, Winapi.GDIPOBJ, Winapi.GDIPUTIL,
  Vcl.Graphics, Vcl.Imaging.jpeg, Vcl.Imaging.pngimage, Vcl.Imaging.GIFImg,
  System.Skia,
  uPrefs, uI18n, uILBM, uRetro, uTGA, uSVG;

const
  // Delphi GDI+ translation is missing this enum value
  EncoderValueCompressionJPEG = 7;

type
  // Stan profilu ICC dla obrazu wczytanego z pliku (dla okna informacji).
  // icsNotApplied: plik ma osadzony profil, ale nie zostal zastosowany
  // (opcja wylaczona albo konwersja sie nie udala).
  TICCState = (icsNoProfile, icsConverted, icsNotApplied);

  // Brak kodeka ze Sklepu Microsoft (HEIC, AVIF, JPEG XL, RAW). StoreId - produkt
  // w Sklepie, ktory trzeba doinstalowac.
  ENoCodec = class(Exception)
  public
    StoreId: string;
  end;

function LoadImageFile(const APath: string; AUseICM: Boolean): TBitmap; overload;
function LoadImageFile(const APath: string; AUseICM: Boolean;
  out AICCState: TICCState): TBitmap; overload;
// AAlpha: przezroczystosc pliku (PNG, GIF, TIFF, WebP, AVIF...) jako maska
// pf8bit, 255 = kryjace, 0 = przezroczyste - format FAlphaMask w fMain.
// nil, gdy plik nie ma kanalu alfa albo wszystkie piksele sa kryjace.
// Zwalnia wolajacy. Obraz zostaje 24-bitowy jak w pozostalych wersjach.
function LoadImageFile(const APath: string; AUseICM: Boolean;
  out AICCState: TICCState; out AAlpha: TBitmap): TBitmap; overload;
// Miniatura SVG (biale tlo, dluzszy bok AMaxSide) do okna Otworz; nil - blad.
function LoadSvgThumbnail(const APath: string; AMaxSide: Integer): TBitmap;
// AExifSource: plik (JPEG, TIFF, PNG, HEIC, AVIF, WebP), z ktorego przy zapisie
// JPEG/TIFF/PNG/WebP przenosi sie EXIF
// (data, aparat, ekspozycja, GPS) - zwykle plik otwarty; '' = bez metadanych.
// Z niego tez gestosc (DPI) dla kazdego formatu; '' albo brak DPI - 96.
// ADpi > 0: ta gestosc zamiast DPI z AExifSource (DPI obrazu w programie,
// Korektor > Zmien DPI); dotyczy tez SVG (wymiary w mm).
procedure SaveImageFile(ABitmap: TBitmap; const APath: string;
  const AExifSource: string = ''; AICCState: TICCState = icsNoProfile;
  ADpi: Integer = 0);
// True, gdy zapis pod ta sciezka zachowa kanal alfa obrazu pf32bit: PNG, WebP,
// TIFF bez kompresji JPEG i GIF (jednym kolorem palety, bez stopniowania).
// Inne formaty (i TIFF z JPEG) - bez przezroczystosci.
function SaveFormatKeepsAlpha(const APath: string): Boolean;
// Eksport CMYK do druku (BR-20): TIFF (LZW) albo JPEG w CMYK, przeliczony
// profilem druku AProfilePath (ICC, przestrzen CMYK), ktory zostaje osadzony.
// Metadane i DPI z AExifSource jak w SaveImageFile (ADpi > 0 - ta gestosc).
// AIntent/ABPC: metoda przeliczania i kompensacja czerni (BR-15, LittleCMS);
// fMain podaje wartosci z ustawien Podgladu wydruku.
// Inne rozszerzenie - wyjatek.
procedure ExportCMYKFile(ABitmap: TBitmap; const APath, AProfilePath: string;
  const AExifSource: string = ''; ADpi: Integer = 0;
  AIntent: Integer = 1; ABPC: Boolean = False);
// Podmiana ADst gotowym plikiem ASrc z tego samego folderu (opis przy kodzie).
procedure MoveOver(const ASrc, ADst: string);
// Nazwa pliku tymczasowego w folderze APath (opis przy kodzie).
function TempBeside(const APath, AExt: string): string;
// True, gdy bajty to kompletny profil ICC o przestrzeni danych ASig
// ('RGB ', 'CMYK', 'GRAY').
function ProfileHasSpace(const AProfile: TBytes; const ASig: AnsiString): Boolean;
// Przelicza pf24bit w miejscu profilem RGB -> sRGB, tak jak przy otwieraniu
// pliku z osadzonym profilem (metoda i BPC z ustawien). False = bez zmian.
// Uzywa tez Korektor > Przypisz profil kolorow (BR-16).
function ApplyICCToBitmapRGB(ABmp: TBitmap; const AProfile: TBytes): Boolean;
// Tryb wiersza polecen do testow: Fotografista.exe /zapisz <wejscie> <wyjscie>.
// Otwiera i zapisuje jak program (EXIF i DPI z pliku wejsciowego), bez okien.
// Wynik: 0 - zapisano, 1 - blad odczytu, 2 - blad zapisu (tresc w
// <wyjscie>.blad.txt). AProfile <> '' - eksport CMYK tym profilem
// (Fotografista.exe /zapisz <wejscie> <wyjscie> <profil.icc>).
function CmdLineSave(const ASrc, ADst: string; const AProfile: string = ''): Integer;
procedure ApplyMaxResolution(ABitmap: TBitmap);
function GetImageFilter: string;
function GetSaveImageFilter: string;
// DPI pliku źródłowego (96, gdy brak); dla WebP/HEIC/AVIF czytane z EXIF
// (GDI+ nie otwiera tych formatów). Dla okna informacji o obrazie.
function ReadSourceDpi(const ASrc: string): Integer;
// EXIF WebP/HEIC/AVIF/PNG/TIFF jako mały JPEG z APP1 - GDI+ odczytuje z niego
// właściwości w oknie informacji. nil, gdy plik nie ma EXIF. Zwalnia wołający.
function ReadExifTiffStream(const APath: string): TMemoryStream;

type
  // Opis zdjecia z XMP i IPTC pliku; pusty napis / 0 = brak w pliku
  TPhotoDescription = record
    Title, Description, Keywords, Author, Copyright, Location: string;
    Rating: Integer;
    // skad opis: blok XMP / IPTC dal choc jedna z wartosci
    FromXmp, FromIptc: Boolean;
  end;

// Opis zdjecia dla okna informacji: wartosc z XMP, gdy jej brak - z IPTC;
// slowa kluczowe z obu bez powtorzen. Formaty jak przy zapisie (BR-17).
function ReadPhotoDescription(const APath: string): TPhotoDescription;
// Wymiary obrazu w pliku przez kodek Windows (WIC), bez dekodowania pikseli.
// False, gdy kodek nie zna formatu - wołający bierze wtedy wymiary bitmapy.
function ReadImageSize(const APath: string; out AW, AH: Integer): Boolean;

type
  TFileColorMode = (fcmUnknown, fcmRGB, fcmRGBA, fcmCMYK, fcmGray, fcmPalette,
    fcmPhotoYCC);
  // Informacje o pliku dla okna informacji (2026-12-15): to, co jest w pliku,
  // nie w obrazie programu (ten jest zawsze 24-bitowy RGB w sRGB).
  TFileImageInfo = record
    FormatName: string;     // JPEG, PNG, TIFF... ('' - nieznany)
    Mode: TFileColorMode;
    BitDepth: Integer;      // bity na piksel (0 - nieznane)
    PaletteColors: Integer; // fcmPalette
    ProfileName: string;    // opis z profilu ICC ('' - brak profilu)
    ProfileSpace: string;   // 'RGB', 'CMYK', 'GRAY' ('' - brak)
    // kompresja: nazwa techniczna (LZW, Deflate, JPEG...), czy stratna,
    // czy JPEG progresywny; CompName = '' - nieznana, 'none' - bez kompresji
    CompName: string;
    CompLossy, CompProgressive: Boolean;
    Dpi: Integer;           // z naglowka wlasnego czytnika (PCX), 0 - brak
  end;

// Odczyt przez kodek Windows (WIC) i z naglowka pliku. False - WIC nie zna
// pliku (pola jak dalo sie ustalic z naglowka).
function ReadFileImageInfo(const APath: string; out AInfo: TFileImageInfo): Boolean;

// RAW z aparatu (DNG, CR2, NEF...) - odczyt kodekiem Windows, bez zapisu.
function IsRawFile(const APath: string): Boolean;
// '._nazwa' - dodatkowe dane pliku z Macintosha (AppleDouble), nie obraz, choc
// ma rozszerzenie zdjecia, przy ktorym lezy. Pomijane na listach z folderu.
function IsMacSidecar(const APath: string): Boolean;
// Obrot/odbicie wg EXIF Orientation 2..8, nowa bitmapa pf24bit.
function OrientBitmap(ASrc: TBitmap; AOrientation: Integer): TBitmap;
// Rozszerzenie zgodne z zawartoscia pliku: obraz z internetu bywa WebP albo AVIF
// z koncowka .jpg. Tylko do odczytu; przy zapisie format wybiera nazwa.
function ContentExt(const APath: string): string;
// True: zawartosc pliku jest w innym formacie, niz mowi rozszerzenie. ANewExt:
// wlasciwe rozszerzenie z kropka, AFormat: nazwa formatu do komunikatu
function WrongExtension(const APath: string; out ANewExt, AFormat: string): Boolean;

implementation

uses
  System.ZLib, System.DateUtils, System.TimeSpan, System.RegularExpressions,
  Winapi.Wincodec,
  Vcl.Controls, Vcl.Forms, uColorICM, uLinocut, uPcdPcx, uPict, uFormatDetails,
  uMediaFoundation;

// Rozszerzenie pliku malymi literami, z aliasami sprowadzonymi do nazwy
// glownej: .jpe i .jfif -> .jpg, .dib -> .bmp (2026-12-19), .pct i .pic
// -> .pict, .mac i .pnt -> .pntg (2026-12-26). Dla zapisu,
// metadanych i DPI - te pliki sa zwyklym JPEG albo BMP.
function ImageExt(const APath: string): string;
begin
  Result := LowerCase(ExtractFileExt(APath));
  if (Result = '.jpe') or (Result = '.jfif') then
    Result := '.jpg'
  else if Result = '.dib' then
    Result := '.bmp'
  else if (Result = '.pct') or (Result = '.pic') then
    Result := '.pict'
  else if IsMacPaintExt(Result) then
    Result := '.pntg';
end;

function ContentExt(const APath: string): string;
var
  FS: TFileStream;
  H: array[0..63] of Byte;
  N, I: Integer;

  function Sig(APos: Integer; const S: AnsiString): Boolean;
  var
    K: Integer;
  begin
    Result := APos + Length(S) <= N;
    if Result then
      for K := 1 to Length(S) do
        if H[APos + K - 1] <> Ord(S[K]) then
          Exit(False);
  end;

begin
  Result := ImageExt(APath);
  // pliki z Macintosha zwykle nie maja rozszerzenia, a kropka w nazwie
  // ('Plan 1.2') daje przypadkowe - wtedy PICT i MacPaint po zawartosci
  if (Pos('*' + Result + ';', LowerCase(GetImageFilter.Split(['|'])[1]) + ';') = 0) and
     IsPictFile(APath) then
    Exit('.pict');
  // .pic miewaja tez obrazy MacPaint
  if ((Result = '.pict') and not IsPictFile(APath)) or
     (Pos('*' + Result + ';', LowerCase(GetImageFilter.Split(['|'])[1]) + ';') = 0) then
    if IsMacPaintFile(APath) then
      Exit('.pntg');
  // RAW i formaty bez wlasnej sygnatury - tylko po rozszerzeniu
  if (Result <> '.jpg') and (Result <> '.jpeg') and (Result <> '.png') and
     (Result <> '.gif') and (Result <> '.bmp') and (Result <> '.tif') and
     (Result <> '.tiff') and (Result <> '.webp') and (Result <> '.heic') and
     (Result <> '.heif') and (Result <> '.avif') and (Result <> '.jxl') and
     (Result <> '.tga') then Exit;
  try
    FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
    try
      N := FS.Read(H, SizeOf(H));
    finally
      FS.Free;
    end;
  except
    Exit;   // brak dostepu zglosi samo wczytanie
  end;
  if N < 12 then Exit;
  // bajty powyzej 127 porownywane liczbami, nie w tekscie AnsiString
  if (H[0] = $FF) and (H[1] = $D8) and (H[2] = $FF) then Result := '.jpg'
  else if (H[0] = $89) and Sig(1, 'PNG') then Result := '.png'
  else if Sig(0, 'GIF8') then Result := '.gif'
  else if Sig(0, 'BM') then Result := '.bmp'
  else if Sig(0, 'II*'#0) or Sig(0, 'MM'#0'*') then Result := '.tif'
  else if Sig(0, 'RIFF') and Sig(8, 'WEBP') then Result := '.webp'
  else if ((H[0] = $FF) and (H[1] = $0A)) or Sig(4, 'JXL ') then Result := '.jxl'
  else if Sig(4, 'ftyp') then
  begin
    // marka glowna (8), potem zgodne (od 16): AVIF bywa zapisany jako 'mif1'
    if (H[0] or H[1] or H[2]) = 0 then
      N := Min(N, H[3]);
    I := 8;
    while I + 4 <= N do
    begin
      if Sig(I, 'avif') or Sig(I, 'avis') then
        Exit('.avif');
      if Sig(I, 'hei') or Sig(I, 'hev') or Sig(I, 'mif1') or Sig(I, 'msf1') then
        Result := '.heic';
      I := I + 4;
    end;
  end;
end;

function WrongExtension(const APath: string; out ANewExt, AFormat: string): Boolean;
var
  Old: string;
begin
  Old := ImageExt(APath);
  if Old = '.jpeg' then
    Old := '.jpg'
  else if Old = '.tiff' then
    Old := '.tif';
  ANewExt := ContentExt(APath);
  if ANewExt = '.jpeg' then
    ANewExt := '.jpg'
  else if ANewExt = '.tiff' then
    ANewExt := '.tif';
  Result := ANewExt <> Old;
  // HEIF to wspolny kontener HEIC i AVIF - miedzy nimi nazwa nie jest bledem
  if Result and ((ANewExt = '.heic') or (ANewExt = '.avif')) and
     ((Old = '.heic') or (Old = '.heif') or (Old = '.avif')) then
    Result := False;
  if ANewExt = '.jpg' then AFormat := 'JPEG'
  else if ANewExt = '.tif' then AFormat := 'TIFF'
  else if ANewExt = '.webp' then AFormat := 'WebP'
  else if ANewExt = '.jxl' then AFormat := 'JPEG XL'
  else if ANewExt = '.pntg' then AFormat := 'MacPaint'
  else AFormat := UpperCase(Copy(ANewExt, 2, MaxInt));
end;

type
  // Przestrzen danych profilu ICC (bajty 16-19 naglowka). GDI+ przelicza tylko
  // 'RGB '; 'CMYK' i 'GRAY' ignoruje - ICM i bez ICM daja identyczne piksele
  // (probe8.txt, w tym profil GRAY o gamie 1.0, ktory lcms przesuwa o 60).
  TICCProfileSpace = (ipsNone, ipsRGB, ipsOther);

// Gotowy plik z pamieci na dysk. TMemoryStream.SaveToFile zglasza niepelny zapis
// wyjatkiem; SaveToFile z TJPEGImage i TPngImage pomija wynik Stream.Write, wiec
// przy pelnym dysku pusty albo uciety plik uchodzil za zapisany i zastepowal
// poprzedni (2026-12-24).
procedure SaveGraphicChecked(AGraphic: TGraphic; const APath: string);
var
  Mem: TMemoryStream;
begin
  Mem := TMemoryStream.Create;
  try
    AGraphic.SaveToStream(Mem);
    Mem.SaveToFile(APath);
  finally
    Mem.Free;
  end;
end;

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
      SaveGraphicChecked(PNG, APath);
    finally
      PNG.Free;
    end;
  end
  else
  begin
    PNG := TPngImage.Create;
    try
      PNG.Assign(ABmp);
      SaveGraphicChecked(PNG, APath);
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

// GIF: przezroczystosc jednym kolorem palety - format nie zna alfy
// stopniowanej, wiec piksel z alfa < 128 jest przezroczysty, reszta kryjaca.
// 2026-12-08 (audyt metadanych): wczesniej GIF zawsze dostawal biale tlo,
// choc przezroczystosc obsluguje. Paleta robi TGIFImage jak dotad; kolor
// przezroczysty to nowy wpis, a przy pelnej palecie (256) najrzadziej uzyty
// kolor przechodzi na najblizszy i jego miejsce dostaje przezroczystosc.
procedure SaveBitmapAsGIF(ABmp: TBitmap; const APath: string);
var
  GIFImg: TGIFImage;
  Rgb: TBitmap;
  Frame: TGIFFrame;
  Map: TGIFColorMap;
  GCE: TGIFGraphicControlExtension;
  Mask: array of Boolean;
  Hist: array[0..255] of Int64;
  W, H, X, Y, K, TIdx, Least, Nearest, D, Best: Integer;
  Src, Dst, Row: PByte;
  AnyT: Boolean;
  C0, C1: TColor;
begin
  GIFImg := TGIFImage.Create;
  Rgb := nil;
  // paleta 256 kolorow z obrazu (rmQuantize); roztrzasanie Floyda-Steinberga
  // (domyslne VCL) daje gladkie przejscia na zdjeciach, najblizszy kolor -
  // czyste plamy na grafice z wygladzonymi krawedziami (Jakosc zapisu)
  if Prefs.GIFDither then
    GIFImg.DitherMode := dmFloydSteinberg
  else
    GIFImg.DitherMode := dmNearest;
  try
    if ABmp.PixelFormat <> pf32bit then
    begin
      GIFImg.Assign(ABmp);
      GIFImg.SaveToFile(APath);
      Exit;
    end;
    W := ABmp.Width;
    H := ABmp.Height;
    // kryjace piksele bez zmian, przezroczyste na bialo - paleta nie traci
    // kolorow na wymazane miejsca
    Rgb := TBitmap.Create;
    Rgb.PixelFormat := pf24bit;
    Rgb.SetSize(W, H);
    SetLength(Mask, W * H);
    AnyT := False;
    for Y := 0 to H - 1 do
    begin
      Src := ABmp.ScanLine[Y];
      Dst := Rgb.ScanLine[Y];
      for X := 0 to W - 1 do
      begin
        if Src[3] < 128 then
        begin
          Mask[Y * W + X] := True;
          AnyT := True;
          Dst[0] := 255;
          Dst[1] := 255;
          Dst[2] := 255;
        end
        else
        begin
          Dst[0] := Src[0];
          Dst[1] := Src[1];
          Dst[2] := Src[2];
        end;
        Inc(Src, 4);
        Inc(Dst, 3);
      end;
    end;
    GIFImg.Assign(Rgb);

    if AnyT and (GIFImg.Images.Count > 0) then
    begin
      Frame := GIFImg.Images[0];
      Map := Frame.ActiveColorMap;
      if (Map <> nil) and (Map.Count > 0) and (Frame.Width = W) and (Frame.Height = H) then
      begin
        if Map.Count < 256 then
          TIdx := Map.Add(clWhite)
        else
        begin
          FillChar(Hist, SizeOf(Hist), 0);
          for Y := 0 to H - 1 do
          begin
            Row := Frame.Scanline[Y];
            for X := 0 to W - 1 do
              if not Mask[Y * W + X] then
                Inc(Hist[Row[X]]);
          end;
          Least := 0;
          for K := 1 to 255 do
            if Hist[K] < Hist[Least] then
              Least := K;
          C0 := Map.Colors[Least];
          Nearest := -1;
          Best := MaxInt;
          for K := 0 to 255 do
            if K <> Least then
            begin
              C1 := Map.Colors[K];
              D := Sqr((C0 and $FF) - (C1 and $FF)) +
                Sqr(((C0 shr 8) and $FF) - ((C1 shr 8) and $FF)) +
                Sqr(((C0 shr 16) and $FF) - ((C1 shr 16) and $FF));
              if D < Best then
              begin
                Best := D;
                Nearest := K;
              end;
            end;
          for Y := 0 to H - 1 do
          begin
            Row := Frame.Scanline[Y];
            for X := 0 to W - 1 do
              if Row[X] = Least then
                Row[X] := Byte(Nearest);
          end;
          TIdx := Least;
          Map.Colors[TIdx] := clWhite;
        end;
        for Y := 0 to H - 1 do
        begin
          Row := Frame.Scanline[Y];
          for X := 0 to W - 1 do
            if Mask[Y * W + X] then
              Row[X] := Byte(TIdx);
        end;
        GCE := Frame.GraphicControlExtension;
        if GCE = nil then
          GCE := TGIFGraphicControlExtension.Create(Frame);
        GCE.Transparent := True;
        GCE.TransparentColorIndex := Byte(TIdx);
      end;
    end;
    GIFImg.SaveToFile(APath);
  finally
    Rgb.Free;
    GIFImg.Free;
  end;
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
  // EncodeToStream nie rzuca wyjatku - zwraca False (np. za duzy obraz). Na dysk
  // przez TMemoryStream: EncodeToFile nie zauwazal, gdy na pelnym dysku zabraklo
  // miejsca na ostatnie bajty, i uciety plik zastepowal dobry (2026-12-24).
  Stream := TMemoryStream.Create;
  try
    if (Img = nil) or
       not Img.EncodeToStream(Stream, TSkEncodedImageFormat.WebP, AQuality) then
      raise Exception.Create(T('WebP save error'));
    Stream.SaveToFile(APath);
  finally
    Stream.Free;
  end;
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
    // uszkodzony znacznik bez wartosci - bez obrotu zamiast Access Violation
    if (GPBmp.GetPropertyItem(274, BufSize, Prop) = Ok) and (Prop^.value <> nil) and
       (Prop^.length >= 1) then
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
// GIF i PNG z paleta: GDI+ podaje je jako 8bppIndexed bez znacznika alfy,
// a przezroczystosc trzyma w palecie (wpis z alfa < 255). Sam test
// IsAlphaPixelFormat takiego pliku nie widzial - przezroczystosc GIF ginela
// przy otwarciu (audyt metadanych 2026-12-08).
function PaletteHasAlpha(GPBmp: TGPBitmap): Boolean;
var
  Sz, K: Integer;
  Pal: PColorPalette;
  E: PCardinal;
begin
  Result := False;
  if not IsIndexedPixelFormat(GPBmp.GetPixelFormat) then Exit;
  Sz := GPBmp.GetPaletteSize;
  if Sz < SizeOf(TColorPalette) then Exit;
  GetMem(Pal, Sz);
  try
    if GPBmp.GetPalette(Pal, Sz) <> Ok then Exit;
    if SizeOf(Cardinal) * Int64(Pal.Count) + 2 * SizeOf(UINT) > Sz then Exit;
    E := PCardinal(@Pal.Entries[0]);
    for K := 0 to Integer(Pal.Count) - 1 do
    begin
      if (E^ shr 24) < 255 then
        Exit(True);
      Inc(E);
    end;
  finally
    FreeMem(Pal);
  end;
end;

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

  if AWantAlpha and (IsAlphaPixelFormat(GPBmp.GetPixelFormat) or
     PaletteHasAlpha(GPBmp)) then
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

function ReadSourceProfile(const APath: string): TBytes; forward;
function PngIsDisplayP3(const APath: string): Boolean; forward;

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

// Przezroczystosc AVIF/HEIC dla drogi WIC (2026-12-08). Kodek Windows
// (Microsoft HEIF Decoder) oddaje obraz glowny bez alfy (Bgr32), a alfa lezy
// w kontenerze jako osobny obraz w szarosciach: odwolanie 'auxl' do obrazu
// glownego i wlasnosc auxC z typem alfy (AVIF: urn:mpeg:mpegB:cicp:systems:
// auxiliary:alpha, HEIC: urn:mpeg:hevc:2015:auxid:1; iPhone ma w auxl tez
// mapy glebi i HDR - te pomijane). Kopia pliku w pamieci z obrazem alfy
// wpisanym w pitm (obraz glowny) - ten sam kodek oddaje wtedy maske Gray8
// (sprawdzone na AVIF z Pillow: lewa trzecia 0, reszta 255).
// nil = brak alfy, maska innego rozmiaru albo plik nieczytelny - obraz
// zostaje jak dotad, bez przezroczystosci.
function ReadHeifAlphaMask(const APath: string; AW, AH: Integer): TBitmap;
const
  BoxMeta = $6D657461;  // 'meta'
  BoxPitm = $7069746D;  // 'pitm'
  BoxIref = $69726566;  // 'iref'
  BoxIprp = $69707270;  // 'iprp'
  BoxIpco = $6970636F;  // 'ipco'
  BoxIpma = $69706D61;  // 'ipma'
  BoxAuxl = $6175786C;  // 'auxl'
  BoxAuxC = $61757843;  // 'auxC'
  AlphaAvif: AnsiString = 'urn:mpeg:mpegB:cicp:systems:auxiliary:alpha';
  AlphaHevc: AnsiString = 'urn:mpeg:hevc:2015:auxid:1';
var
  Data: TMemoryStream;
  P: PByte;
  Len: Int64;
  AlphaProps: TArray<Cardinal>;  // numery (od 1) wlasnosci auxC typu alfa
  IpmaBody: Int64;

  // odczyt big-endian; poza plikiem = uszkodzony kontener (EAbort, bez okna)
  function U8(AOff: Int64): Cardinal;
  begin
    if (AOff < 0) or (AOff >= Len) then
      Abort;
    Result := P[NativeInt(AOff)];
  end;

  function U16(AOff: Int64): Cardinal;
  begin
    Result := (U8(AOff) shl 8) or U8(AOff + 1);
  end;

  function U32(AOff: Int64): Cardinal;
  begin
    Result := (U16(AOff) shl 16) or U16(AOff + 2);
  end;

  // pudelko od AOff: typ, poczatek tresci, poczatek nastepnego pudelka
  procedure BoxAt(AOff, AStop: Int64; out AType: Cardinal;
    out ABody, ANext: Int64);
  var
    Size: Int64;
  begin
    Size := U32(AOff);
    AType := U32(AOff + 4);
    ABody := AOff + 8;
    if Size = 1 then
    begin
      Size := (Int64(U32(AOff + 8)) shl 32) or U32(AOff + 12);
      ABody := AOff + 16;
    end
    else if Size = 0 then
      Size := AStop - AOff;
    ANext := AOff + Size;
    if (ANext < ABody) or (ANext > AStop) then
      Abort;
  end;

  // pierwsze pudelko typu AType w [AStart, AStop)
  function FindBox(AStart, AStop: Int64; AType: Cardinal;
    out ABody, AEnd: Int64): Boolean;
  var
    Off, Body, Next: Int64;
    Typ: Cardinal;
  begin
    Off := AStart;
    while Off + 8 <= AStop do
    begin
      BoxAt(Off, AStop, Typ, Body, Next);
      if Typ = AType then
      begin
        ABody := Body;
        AEnd := Next;
        Exit(True);
      end;
      Off := Next;
    end;
    Result := False;
  end;

  function IsAlphaProp(AIndex: Cardinal): Boolean;
  var
    I: Integer;
  begin
    for I := 0 to High(AlphaProps) do
      if AlphaProps[I] = AIndex then
        Exit(True);
    Result := False;
  end;

  // ipma: czy element AItem ma ktoras z wlasnosci auxC typu alfa
  function ItemIsAlpha(AItem: Cardinal): Boolean;
  var
    V, Flags, Count, Item, Assoc, Idx, I, J: Cardinal;
    B: Int64;
  begin
    Result := False;
    V := U8(IpmaBody);
    Flags := U32(IpmaBody) and $FFFFFF;
    Count := U32(IpmaBody + 4);
    B := IpmaBody + 8;
    for I := 1 to Count do
    begin
      if V < 1 then
      begin
        Item := U16(B);
        Inc(B, 2);
      end
      else
      begin
        Item := U32(B);
        Inc(B, 4);
      end;
      Assoc := U8(B);
      Inc(B);
      for J := 1 to Assoc do
      begin
        if Flags and 1 <> 0 then
        begin
          Idx := U16(B) and $7FFF;
          Inc(B, 2);
        end
        else
        begin
          Idx := U8(B) and $7F;
          Inc(B);
        end;
        if (Item = AItem) and IsAlphaProp(Idx) then
          Exit(True);
      end;
    end;
  end;

var
  MetaBody, MetaEnd, PitmBody, PitmEnd, IrefBody, IrefEnd, IprpBody, IprpEnd,
  IpcoBody, IpcoEnd, IpmaEnd, Off, Body, Next, S: Int64;
  Typ, PitmV, IrefV, Primary, Alpha, From, Count, ToItem, PropNo, I: Cardinal;
  Urn: AnsiString;
  Factory: IWICImagingFactory;
  Decoder: IWICBitmapDecoder;
  Frame: IWICBitmapFrameDecode;
  Src: IWICBitmapSource;
  W, H: UINT;
  R: WICRect;
  Mask: TBitmap;
  Y, X: Integer;
  Row: PByte;
  HasAlpha: Boolean;
begin
  Result := nil;
  Data := TMemoryStream.Create;
  try
    try
      Data.LoadFromFile(APath);
      P := Data.Memory;
      Len := Data.Size;
      if not FindBox(0, Len, BoxMeta, MetaBody, MetaEnd) then Exit;
      Inc(MetaBody, 4);  // meta to FullBox: wersja i flagi
      if not FindBox(MetaBody, MetaEnd, BoxPitm, PitmBody, PitmEnd) then Exit;
      if not FindBox(MetaBody, MetaEnd, BoxIref, IrefBody, IrefEnd) then Exit;
      if not FindBox(MetaBody, MetaEnd, BoxIprp, IprpBody, IprpEnd) then Exit;
      if not FindBox(IprpBody, IprpEnd, BoxIpco, IpcoBody, IpcoEnd) then Exit;
      if not FindBox(IprpBody, IprpEnd, BoxIpma, IpmaBody, IpmaEnd) then Exit;

      // wlasnosci auxC z typem alfy (numeracja w ipco od 1)
      PropNo := 0;
      Off := IpcoBody;
      while Off + 8 <= IpcoEnd do
      begin
        BoxAt(Off, IpcoEnd, Typ, Body, Next);
        Inc(PropNo);
        if Typ = BoxAuxC then
        begin
          Urn := '';
          S := Body + 4;  // FullBox
          while (S < Next) and (U8(S) <> 0) do
          begin
            Urn := Urn + AnsiChar(U8(S));
            Inc(S);
          end;
          if (Urn = AlphaAvif) or (Urn = AlphaHevc) then
            AlphaProps := AlphaProps + [PropNo];
        end;
        Off := Next;
      end;
      if Length(AlphaProps) = 0 then Exit;

      PitmV := U8(PitmBody);
      if PitmV = 0 then
        Primary := U16(PitmBody + 4)
      else
        Primary := U32(PitmBody + 4);

      // iref: auxl z elementu alfy do obrazu glownego
      Alpha := 0;
      IrefV := U8(IrefBody);
      Off := IrefBody + 4;
      while (Alpha = 0) and (Off + 8 <= IrefEnd) do
      begin
        BoxAt(Off, IrefEnd, Typ, Body, Next);
        if Typ = BoxAuxl then
        begin
          if IrefV = 0 then
          begin
            From := U16(Body);
            S := Body + 2;
          end
          else
          begin
            From := U32(Body);
            S := Body + 4;
          end;
          Count := U16(S);
          Inc(S, 2);
          for I := 1 to Count do
          begin
            if IrefV = 0 then
            begin
              ToItem := U16(S);
              Inc(S, 2);
            end
            else
            begin
              ToItem := U32(S);
              Inc(S, 4);
            end;
            if (ToItem = Primary) and ItemIsAlpha(From) then
            begin
              Alpha := From;
              Break;
            end;
          end;
        end;
        Off := Next;
      end;
      if Alpha = 0 then Exit;

      // obraz alfy jako glowny - w kopii w pamieci
      if PitmV = 0 then
      begin
        if Alpha > $FFFF then Exit;
        P[NativeInt(PitmBody + 4)] := Byte(Alpha shr 8);
        P[NativeInt(PitmBody + 5)] := Byte(Alpha);
      end
      else
      begin
        P[NativeInt(PitmBody + 4)] := Byte(Alpha shr 24);
        P[NativeInt(PitmBody + 5)] := Byte(Alpha shr 16);
        P[NativeInt(PitmBody + 6)] := Byte(Alpha shr 8);
        P[NativeInt(PitmBody + 7)] := Byte(Alpha);
      end;

      Data.Position := 0;
      if Failed(CoCreateInstance(CLSID_WICImagingFactory, nil,
        CLSCTX_INPROC_SERVER, IID_IWICImagingFactory, Factory)) then Exit;
      if Failed(Factory.CreateDecoderFromStream(
        TStreamAdapter.Create(Data, soReference), GUID_NULL,
        WICDecodeMetadataCacheOnDemand, Decoder)) then Exit;
      if Failed(Decoder.GetFrame(0, Frame)) then Exit;
      if Failed(WICConvertBitmapSource(GUID_WICPixelFormat8bppGray, Frame, Src)) then Exit;
      W := 0;
      H := 0;
      if Failed(Src.GetSize(W, H)) or (Integer(W) <> AW) or (Integer(H) <> AH) then
        Exit;

      Mask := TBitmap.Create;
      try
        Mask.PixelFormat := pf8bit;
        Mask.SetSize(AW, AH);
        HasAlpha := False;
        R.X := 0;
        R.Width := AW;
        R.Height := 1;
        for Y := 0 to AH - 1 do
        begin
          R.Y := Y;
          Row := Mask.ScanLine[Y];
          if Failed(Src.CopyPixels(@R, W, W, Row)) then Exit;
          if not HasAlpha then
            for X := 0 to AW - 1 do
              if Row[X] < 255 then
              begin
                HasAlpha := True;
                Break;
              end;
        end;
        // maska tylko, gdy choc jeden piksel niekryjacy (jak w TryDecodeWIC)
        if HasAlpha then
        begin
          Result := Mask;
          Mask := nil;
        end;
      finally
        Mask.Free;
      end;
    except
      // kontener nieczytelny - obraz bez przezroczystosci, jak dotad
      FreeAndNil(Result);
    end;
  finally
    // strumien wypozyczony (soReference): interfejsy WIC zwolnic przed nim
    Src := nil;
    Frame := nil;
    Decoder := nil;
    Data.Free;
  end;
end;

// --- Kodeki ze Sklepu Microsoft -----------------------------------------------
const
  // wincodec.h GUID_ContainerFormatHeif i GUID_ContainerFormatRaw
  // (brak w Winapi.Wincodec)
  cContainerFormatHeif: TGUID = '{E1E62521-6787-405B-A339-500715B5763F}';
  cContainerFormatRaw: TGUID = '{FE99CE60-F19C-433C-A3AE-00ACEFA9CA21}';
  // JPEG XL - z zainstalowanego kodeka (2026-12-24)
  cContainerFormatJxl: TGUID = '{FEC14E3F-427A-4736-AAE6-27ED84F69322}';

function WicDecoderInstalled(const AFormat: TGUID): Boolean;

  function Check: Boolean;
  var
    Factory: IWICImagingFactory;
    Decoder: IWICBitmapDecoder;
  begin
    Result := Succeeded(CoCreateInstance(CLSID_WICImagingFactory, nil,
      CLSCTX_INPROC_SERVER, IID_IWICImagingFactory, Factory)) and
      Succeeded(Factory.CreateDecoder(AFormat, GUID_NULL, Decoder));
  end;

var
  Hr: HRESULT;
begin
  // COM jak w TryDecodeWIC; interfejsy WIC zwalniane w Check
  Hr := CoInitializeEx(nil, COINIT_APARTMENTTHREADED);
  try
    Result := Check;
  finally
    if Succeeded(Hr) then
      CoUninitialize;
  end;
end;

// Wyjatek dla pliku, ktorego kodek Windows nie odczytal. Brak kodeka - ENoCodec
// z nazwa i numerem w Sklepie (sprawdzone 2026-12-23, wszystkie wydaje
// Microsoft); kodek jest - plik jest przez niego nieobslugiwany (Sony A7 V).
// HEIC wymaga dwoch kodekow: HEIF i HEVC, AVIF: HEIF i AV1. Gdy brakuje obu,
// przycisk prowadzi do pierwszego, a przy nastepnej probie do drugiego.
function CodecError(const APath: string): Exception;
var
  Names, Id, E: string;

  procedure Missing(const AName, AStoreId: string);
  begin
    if Names = '' then
    begin
      Names := AName;
      Id := AStoreId;
    end
    else
      Names := Names + ', ' + AName;
  end;

begin
  if not FileExists(APath) then
    Exit(Exception.CreateFmt(T('Cannot load: %s'), [APath]));
  E := ContentExt(APath);
  // te rozszerzenia sa tylko w Sklepie Windows 10 i nowszych
  if not (IsRawFile(APath) or (E = '.heic') or (E = '.heif') or (E = '.avif') or
     (E = '.jxl')) or not TOSVersion.Check(10) then
    Exit(Exception.Create(T('No codec to read the file.')));
  // Sklep nie zainstaluje kodeka JPEG XL w starszym systemie - bez przycisku
  if (E = '.jxl') and (TOSVersion.Build < 26100) and
     not WicDecoderInstalled(cContainerFormatJxl) then
    Exit(Exception.Create(T('JPEG XL files need Windows 11 24H2 or later.')));

  Names := '';
  Id := '';
  if IsRawFile(APath) then
  begin
    if not WicDecoderInstalled(cContainerFormatRaw) then
      Missing('RAW', '9NCTDW2W1BH8');
  end
  else if E = '.jxl' then
  begin
    if not WicDecoderInstalled(cContainerFormatJxl) then
      Missing('JPEG XL', '9MZPRTH5C0TB');
  end
  else
  begin
    if not WicDecoderInstalled(cContainerFormatHeif) then
      Missing('HEIF', '9PMMSR1CGPWG');
    if E = '.avif' then
    begin
      if not VideoDecoderInstalled(MFVideoFormat_AV1) then
        Missing('AV1', '9MVZQVXJBQ9V');
    end
    else if not VideoDecoderInstalled(MFVideoFormat_HEVC) then
      Missing('HEVC', '9NMZLZ57R3T7');
  end;

  if Names = '' then
    Exit(Exception.Create(T('The installed codec does not support this file.')));
  Result := ENoCodec.CreateFmt(
    T('A codec from Microsoft Store is needed to open this file: %s.'), [Names]);
  ENoCodec(Result).StoreId := Id;
end;

// --- JPEG XL ------------------------------------------------------------------
// Kodek ze Sklepu Microsoft (sprawdzony 2026-12-24, wersja 1.2.73, pliki
// w tools\tmp\jxl). Obraca obraz sam i czyta EXIF oraz XMP, takze spakowane.
// Zwykla droga przez klatke zawodzi przy plikach powyzej 8 bitow na kanal:
// szare wychodza za jasne, a profil inny niz sRGB ginie. Dlatego piksele
// 8-bitowe i profil bierzemy z IWICBitmapSourceTransform2 (Windows 11 24H2,
// ten sam system, ktorego wymaga kodek).
type
  // wincodec.h; brak w Winapi.Wincodec
  IWICBitmapSourceTransform2 = interface(IWICBitmapSourceTransform)
    ['{C3373FDF-6D39-4E5F-8E79-BF40C0B7ED77}']
    function GetColorContextsForPixelFormat(var pPixelFormat: WICPixelFormatGUID;
      cCount: UINT; ppIColorContexts: PIWICColorContext;
      var pcActualCount: UINT): HRESULT; stdcall;
  end;

function IsJxlFile(const APath: string): Boolean;
begin
  Result := ContentExt(APath) = '.jxl';
end;

// Format 8-bitowy, w ktorym kodek odda te klatke. False - inny kodek albo
// nieznany format; wtedy zwykla droga przez klatke.
function JxlFormat(const AFrame: IWICBitmapFrameDecode;
  out ATransform: IWICBitmapSourceTransform2; out AFormat: TGUID): Boolean;
begin
  Result := False;
  AFormat := GUID_WICPixelFormat32bppBGRA;
  if not Supports(AFrame, IWICBitmapSourceTransform2, ATransform) then Exit;
  if Failed(ATransform.GetClosestPixelFormat(AFormat)) then Exit;
  if IsEqualGUID(AFormat, GUID_WICPixelFormat16bppGrayHalf) then
  begin
    AFormat := GUID_WICPixelFormat8bppGray;
    if Failed(ATransform.GetClosestPixelFormat(AFormat)) then Exit;
  end;
  Result := IsEqualGUID(AFormat, GUID_WICPixelFormat8bppGray) or
    IsEqualGUID(AFormat, GUID_WICPixelFormat24bppRGB) or
    IsEqualGUID(AFormat, GUID_WICPixelFormat32bppBGR) or
    IsEqualGUID(AFormat, GUID_WICPixelFormat32bppRGBA) or
    IsEqualGUID(AFormat, GUID_WICPixelFormat32bppPBGRA);
end;

// Profil ICC pikseli z JxlSource; nil - brak.
function JxlProfile(const AFactory: IWICImagingFactory;
  const AFrame: IWICBitmapFrameDecode): TBytes;
var
  Transform: IWICBitmapSourceTransform2;
  Fmt: TGUID;
  Ctx: IWICColorContext;
  Count, Size: UINT;
begin
  Result := nil;
  if not JxlFormat(AFrame, Transform, Fmt) then Exit;
  if Failed(AFactory.CreateColorContext(Ctx)) then Exit;
  Count := 0;
  if Failed(Transform.GetColorContextsForPixelFormat(Fmt, 1, @Ctx, Count)) or
     (Count = 0) then Exit;
  Size := 0;
  if Failed(Ctx.GetProfileBytes(0, nil, Size)) or (Size = 0) then Exit;
  SetLength(Result, Size);
  if Failed(Ctx.GetProfileBytes(Size, @Result[0], Size)) then
    Result := nil;
end;

// Cala klatka w 8 bitach na kanal; nil - nie udalo sie.
// Powyzej 8 bitow z przezroczystoscia kodek oglasza piksele jako przemnozone
// przez alfe (PBGRA), choc takie nie sa, i obraz ciemnieje. Kolor idzie wiec
// z odczytu bez alfy (32bppBGR), a z PBGRA tylko sam kanal alfa.
function JxlSource(const AFactory: IWICImagingFactory;
  const AFrame: IWICBitmapFrameDecode; AWantAlpha: Boolean): IWICBitmapSource;
var
  Transform: IWICBitmapSourceTransform2;
  Fmt, BmpFmt, ColorFmt: TGUID;
  Bmp: IWICBitmap;
  Lock: IWICBitmapLock;
  W, H, Stride, Size: UINT;
  R: WICRect;
  Data: WICInProcPointer;
  Alpha: TBytes;
  Split: Boolean;
  P: PByte;
  X, Y: Integer;
begin
  Result := nil;
  if not JxlFormat(AFrame, Transform, Fmt) then Exit;
  W := 0;
  H := 0;
  if Failed(AFrame.GetSize(W, H)) or (W = 0) or (H = 0) then Exit;
  Split := IsEqualGUID(Fmt, GUID_WICPixelFormat32bppPBGRA);
  BmpFmt := Fmt;
  ColorFmt := Fmt;
  if Split then
  begin
    BmpFmt := GUID_WICPixelFormat32bppBGRA;
    ColorFmt := GUID_WICPixelFormat32bppBGR;
  end;
  if Failed(AFactory.CreateBitmap(W, H, @BmpFmt, WICBitmapCacheOnLoad, Bmp)) then Exit;
  R.X := 0;
  R.Y := 0;
  R.Width := Integer(W);
  R.Height := Integer(H);
  if Failed(Bmp.Lock(R, WICBitmapLockWrite, Lock)) then Exit;
  Stride := 0;
  Size := 0;
  Data := nil;
  if Failed(Lock.GetStride(Stride)) or Failed(Lock.GetDataPointer(Size, Data)) then Exit;
  if Failed(Transform.CopyPixels(R, W, H, ColorFmt, WICBitmapTransformRotate0,
    Stride, Size, PByte(Data))) then Exit;
  if Split and AWantAlpha then
  begin
    SetLength(Alpha, Size);
    if Failed(Transform.CopyPixels(R, W, H, Fmt, WICBitmapTransformRotate0,
      Stride, Size, @Alpha[0])) then Exit;
    for Y := 0 to Integer(H) - 1 do
    begin
      P := PByte(Data) + NativeInt(Y) * NativeInt(Stride) + 3;
      for X := 0 to Integer(W) - 1 do
      begin
        P^ := Alpha[NativeInt(Y) * NativeInt(Stride) + X * 4 + 3];
        Inc(P, 4);
      end;
    end;
  end;
  Lock := nil;   // koniec zapisu, dopiero teraz bitmape wolno czytac
  Result := Bmp;
end;

// EXIF albo XMP z JPEG XL w formie malego JPEG w pamieci: blok przepisuje sam
// Windows, wiec dalej idzie ta sama droga co przy innych formatach. nil - brak.
function JxlMetaJpeg(const APath: string; AXmp: Boolean): TMemoryStream;

  function Build(AStream: TStream): Boolean;
  var
    Factory: IWICImagingFactory;
    Decoder: IWICBitmapDecoder;
    Frame: IWICBitmapFrameDecode;
    Reader: IWICMetadataQueryReader;
    Enc: IWICBitmapEncoder;
    FrameEnc: IWICBitmapFrameEncode;
    Bag: IPropertyBag2;
    Writer: IWICMetadataQueryWriter;
    V: TPropVariant;
    Fmt: WICPixelFormatGUID;
    Src, Dst: string;
    Pix: array[0..191] of Byte;   // 8x8, 24 bity
  begin
    Result := False;
    if AXmp then
    begin
      Src := '/xmp';
      Dst := '/xmp';
    end
    else
    begin
      Src := '/ifd';
      Dst := '/app1/ifd';
    end;
    if Failed(CoCreateInstance(CLSID_WICImagingFactory, nil,
      CLSCTX_INPROC_SERVER, IID_IWICImagingFactory, Factory)) then Exit;
    if Failed(Factory.CreateDecoderFromFilename(PWideChar(APath), GUID_NULL,
      GENERIC_READ, WICDecodeMetadataCacheOnDemand, Decoder)) then Exit;
    if Failed(Decoder.GetFrame(0, Frame)) then Exit;
    if Failed(Frame.GetMetadataQueryReader(Reader)) then Exit;
    FillChar(V, SizeOf(V), 0);
    if Failed(Reader.GetMetadataByName(PWideChar(Src), V)) then Exit;
    try
      if Failed(Factory.CreateEncoder(GUID_ContainerFormatJpeg, GUID_NULL, Enc)) then Exit;
      if Failed(Enc.Initialize(TStreamAdapter.Create(AStream, soReference),
        WICBitmapEncoderNoCache)) then Exit;
      Bag := nil;
      if Failed(Enc.CreateNewFrame(FrameEnc, Bag)) then Exit;
      if Failed(FrameEnc.Initialize(Bag)) then Exit;
      if Failed(FrameEnc.SetSize(8, 8)) then Exit;
      Fmt := GUID_WICPixelFormat24bppBGR;
      if Failed(FrameEnc.SetPixelFormat(Fmt)) then Exit;
      if Failed(FrameEnc.GetMetadataQueryWriter(Writer)) then Exit;
      if Failed(Writer.SetMetadataByName(PWideChar(Dst), V)) then Exit;
      // puste miejsce dodane przez Windows; w oknie wlasciwosci bylby to
      // nieznany znacznik. Brak = nic do usuniecia.
      if not AXmp then
        Writer.RemoveMetadataByName('/app1/ifd/PaddingSchema:Padding');
      FillChar(Pix, SizeOf(Pix), 0);
      if Failed(FrameEnc.WritePixels(8, 24, SizeOf(Pix), @Pix[0])) then Exit;
      Result := Succeeded(FrameEnc.Commit) and Succeeded(Enc.Commit);
    finally
      PropVariantClear(V);
    end;
  end;

var
  Hr: HRESULT;
  Ok: Boolean;
begin
  Result := TMemoryStream.Create;
  // COM jak w TryDecodeWIC; interfejsy WIC zwalniane w Build
  Hr := CoInitializeEx(nil, COINIT_APARTMENTTHREADED);
  try
    try
      Ok := Build(Result) and (Result.Size > 0);
    except
      // metadane nieczytelne - obraz otwiera sie bez nich
      Ok := False;
    end;
  finally
    if Succeeded(Hr) then
      CoUninitialize;
  end;
  if Ok then
    Result.Position := 0
  else
    FreeAndNil(Result);
end;

// Obraz szary (R = G = B) z profilem GRAY do sRGB.
function ApplyICCToBitmapGray(ABmp: TBitmap; const AProfile: TBytes): Boolean;
var
  Conv: TICMConverter;
  Gray: TBytes;
  Src: PByte;
  X, Y: Integer;
begin
  Result := False;
  Conv := TICMConverter.CreateFor(AProfile, iskGray, Prefs.ICCIntent, Prefs.ICCBPC);
  if Conv = nil then Exit;
  try
    SetLength(Gray, ABmp.Width);
    for Y := 0 to ABmp.Height - 1 do
    begin
      Src := ABmp.ScanLine[Y];
      for X := 0 to ABmp.Width - 1 do
      begin
        Gray[X] := Src^;
        Inc(Src, 3);
      end;
      if not Conv.ConvertRow(@Gray[0], ABmp.ScanLine[Y], ABmp.Width) then Exit;
    end;
    Result := True;
  finally
    Conv.Free;
  end;
end;

// --- Kolory AVIF (2026-12-24) -------------------------------------------------
// Kodek Windows przelicza kazdy AVIF na RGB macierza BT.709, takze pliki
// oznaczone jako BT.601 (tak zapisuje wiekszosc programow): (239,12,152)
// wychodzilo jako (255,42,155). Macierz z pliku jest w pudelku colr/nclx.
// True = plik AVIF oznaczony BT.601 (5 albo 6) i zadne pudelko nie mowi inaczej.
// Bez profilu ICC blad kodeka dotyczy tylko barw 1 (sRGB) i 2 (nieokreslone);
// przy pozostalych, np. 12 (Display P3), macierz jest dobra, a kodek sam
// przelicza na sRGB. Krzywe 16 (PQ) i 18 (HLG) tez bez poprawki. Z profilem ICC
// kodek pomija oznaczenie barw i zawsze liczy BT.709 (zmierzone 2026-12-25).
function AvifIs601(const APath: string): Boolean;
const
  BoxMeta = $6D657461;  // 'meta'
  BoxIprp = $69707270;  // 'iprp'
  BoxIpco = $6970636F;  // 'ipco'
  BoxColr = $636F6C72;  // 'colr'
  TypNclx = $6E636C78;  // 'nclx'
  TypProf = $70726F66;  // 'prof'
  TypRIcc = $72494343;  // 'rICC'
var
  FS: TFileStream;
  Found, Other, HasIcc, CodecGood: Boolean;
  Prim, Curve, Matrix: Integer;
  Kind: Cardinal;

  function ReadBE(ACount: Integer): Int64;
  var
    I: Integer;
    B: Byte;
  begin
    Result := 0;
    for I := 1 to ACount do
    begin
      FS.ReadBuffer(B, 1);
      Result := (Result shl 8) or B;
    end;
  end;

  procedure Walk(AStart, AStop: Int64; ADepth: Integer);
  var
    Off, Size, Body: Int64;
    Typ: Cardinal;
  begin
    if ADepth > 4 then Exit;   // uszkodzony plik: pudelka w pudelkach
    Off := AStart;
    while Off + 8 <= AStop do
    begin
      FS.Position := Off;
      Size := ReadBE(4);
      Typ := Cardinal(ReadBE(4));
      Body := Off + 8;
      if Size = 1 then
      begin
        Size := ReadBE(8);
        Body := Off + 16;
      end
      else if Size = 0 then
        Size := AStop - Off;
      if (Size < Body - Off) or (Size > AStop - Off) then Exit;
      if Typ = BoxMeta then
        Walk(Body + 4, Off + Size, ADepth + 1)   // meta to FullBox: wersja i flagi
      else if (Typ = BoxIprp) or (Typ = BoxIpco) then
        Walk(Body, Off + Size, ADepth + 1)
      else if (Typ = BoxColr) and (Off + Size - Body >= 10) then
      begin
        FS.Position := Body;
        Kind := Cardinal(ReadBE(4));
        if (Kind = TypProf) or (Kind = TypRIcc) then
          HasIcc := True
        else if Kind = TypNclx then
        begin
          Prim := Integer(ReadBE(2));     // barwy, krzywa, macierz
          Curve := Integer(ReadBE(2));
          Matrix := Integer(ReadBE(2));
          if (Matrix = 5) or (Matrix = 6) then
            Found := True
          else
            Other := True;
          if ((Prim <> 1) and (Prim <> 2)) or (Curve = 16) or (Curve = 18) then
            CodecGood := True;
        end;
      end;
      Off := Off + Size;
    end;
  end;

begin
  Found := False;
  Other := False;
  HasIcc := False;
  CodecGood := False;
  try
    FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
    try
      Walk(0, FS.Size, 0);
    finally
      FS.Free;
    end;
  except
    Exit(False);   // nieczytelny kontener - kolory jak oddal kodek
  end;
  Result := Found and not Other and (HasIcc or not CodecGood);
end;

var
  gAvifCodec: Integer = 0;   // 0 = niesprawdzony, 1 = liczy BT.709, 2 = dobrze

// Sprawdzian na malym pliku 16 x 16 w kolorze (200, 60, 40), BT.601: kodek
// z bledem oddaje (215, 72, 35). Gdy Microsoft poprawi kodek, przeliczanie
// samo sie wylaczy.
function AvifCodecUses709(const AFactory: IWICImagingFactory): Boolean;
const
  cProbe: array[0..323] of Byte = (
    $00, $00, $00, $20, $66, $74, $79, $70, $61, $76, $69, $66,
    $00, $00, $00, $00, $61, $76, $69, $66, $6D, $69, $66, $31,
    $6D, $69, $61, $66, $4D, $41, $31, $42, $00, $00, $00, $EB,
    $6D, $65, $74, $61, $00, $00, $00, $00, $00, $00, $00, $21,
    $68, $64, $6C, $72, $00, $00, $00, $00, $00, $00, $00, $00,
    $70, $69, $63, $74, $00, $00, $00, $00, $00, $00, $00, $00,
    $00, $00, $00, $00, $00, $00, $00, $00, $0E, $70, $69, $74,
    $6D, $00, $00, $00, $00, $00, $01, $00, $00, $00, $1E, $69,
    $6C, $6F, $63, $00, $00, $00, $00, $44, $00, $00, $01, $00,
    $01, $00, $00, $00, $01, $00, $00, $01, $13, $00, $00, $00,
    $31, $00, $00, $00, $28, $69, $69, $6E, $66, $00, $00, $00,
    $00, $00, $01, $00, $00, $00, $1A, $69, $6E, $66, $65, $02,
    $00, $00, $00, $00, $01, $00, $00, $61, $76, $30, $31, $43,
    $6F, $6C, $6F, $72, $00, $00, $00, $00, $6A, $69, $70, $72,
    $70, $00, $00, $00, $4B, $69, $70, $63, $6F, $00, $00, $00,
    $14, $69, $73, $70, $65, $00, $00, $00, $00, $00, $00, $00,
    $10, $00, $00, $00, $10, $00, $00, $00, $10, $70, $69, $78,
    $69, $00, $00, $00, $00, $03, $08, $08, $08, $00, $00, $00,
    $0C, $61, $76, $31, $43, $81, $00, $0C, $00, $00, $00, $00,
    $13, $63, $6F, $6C, $72, $6E, $63, $6C, $78, $00, $01, $00,
    $0D, $00, $06, $80, $00, $00, $00, $17, $69, $70, $6D, $61,
    $00, $00, $00, $00, $00, $00, $00, $01, $00, $01, $04, $01,
    $02, $83, $04, $00, $00, $00, $39, $6D, $64, $61, $74, $12,
    $00, $0A, $09, $18, $0C, $FF, $DA, $20, $21, $A0, $D0, $80,
    $32, $22, $11, $01, $AA, $40, $00, $79, $00, $00, $D0, $C5,
    $0C, $BC, $18, $D8, $9B, $F5, $FD, $4F, $56, $D9, $28, $71,
    $28, $46, $D8, $CF, $D2, $52, $5A, $3B, $42, $C6, $E3, $E8
  );

  procedure Check;
  var
    Data: TMemoryStream;
    Stm: IStream;
    Decoder: IWICBitmapDecoder;
    Frame: IWICBitmapFrameDecode;
    Src: IWICBitmapSource;
    R: WICRect;
    Px: array[0..3] of Byte;
  begin
    Data := TMemoryStream.Create;
    Data.WriteBuffer(cProbe, SizeOf(cProbe));
    Data.Position := 0;
    Stm := TStreamAdapter.Create(Data, soOwned);   // zwalnia go strumien COM
    if Failed(AFactory.CreateDecoderFromStream(Stm, GUID_NULL,
      WICDecodeMetadataCacheOnDemand, Decoder)) then Exit;
    if Failed(Decoder.GetFrame(0, Frame)) then Exit;
    if Failed(WICConvertBitmapSource(GUID_WICPixelFormat32bppBGRA, Frame, Src)) then Exit;
    R.X := 8;
    R.Y := 8;
    R.Width := 1;
    R.Height := 1;
    if Failed(Src.CopyPixels(@R, 4, 4, @Px[0])) then Exit;
    if (Px[2] >= 208) and (Px[1] >= 66) then
      gAvifCodec := 1;
  end;

begin
  if gAvifCodec = 0 then
  begin
    gAvifCodec := 2;
    Check;
  end;
  Result := gAvifCodec = 1;
end;

// Cofa BT.709 i liczy BT.601 jednym mnozeniem (x 65536); wiersze sumuja sie do
// 65536, wiec szarosci zostaja. Kolory przyciete juz przez kodek do 0 albo 255
// wracaja tylko czesciowo.
procedure AvifTo601(ABmp: TBitmap);
var
  X, Y, R, G, B: Integer;
  P: PByte;

  function Fix(AValue: Integer): Byte;
  begin
    if AValue <= 0 then
      Result := 0
    else
      Result := Byte(Min(255, (AValue + 32768) shr 16));
  end;

begin
  for Y := 0 to ABmp.Height - 1 do
  begin
    P := ABmp.ScanLine[Y];
    for X := 0 to ABmp.Width - 1 do
    begin
      B := P[0];
      G := P[1];
      R := P[2];
      P[2] := Fix(R * 59874 + G * 5143 + B * 519);
      P[1] := Fix(R * (-6884) + G * 76819 + B * (-4399));
      P[0] := Fix(R * 628 + G * 2112 + B * 62796);
      Inc(P, 3);
    end;
  end;
end;

function TryDecodeWIC(const APath: string; AUseICM, AWantAlpha: Boolean;
  out AProfileSpace: TICCProfileSpace; out AICMApplied: Boolean;
  out AAlpha: TBitmap): TBitmap;

  function Decode: TBitmap;
  var
    Factory: IWICImagingFactory;
    Decoder: IWICBitmapDecoder;
    Frame: IWICBitmapFrameDecode;
    Base, Src: IWICBitmapSource;
    W, H, CtxCount: UINT;
    R: WICRect;
    Row: TBytes;
    Mask: TBitmap;
    Y, X: Integer;
    SrcRow, DstRow, MaskRow: PByte;
    HasAlpha: Boolean;
    Png: TMemoryStream;
    Space: TICCProfileSpace;
    Profile: TBytes;
    ConvBmp: TBitmap;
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
    Base := nil;
    if IsJxlFile(APath) then
    begin
      Base := JxlSource(Factory, Frame, AWantAlpha);
      if (Base <> nil) and (Length(ReadSourceProfile(APath)) > 0) then
      begin
        CtxCount := 1;
        AProfileSpace := ipsOther;
      end;
    end;
    if Base = nil then
      Base := Frame;
    if Failed(WICConvertBitmapSource(GUID_WICPixelFormat32bppBGRA, Base, Src)) then Exit;
    Base := nil;
    W := 0;
    H := 0;
    if Failed(Src.GetSize(W, H)) or (W = 0) or (H = 0) then Exit;

    // BR-15: dekod surowy (bez ICM). Gdy ICM wlaczone i jest profil RGB,
    // przeliczamy wlasnym konwerterem (intent/BPC) - dokladnie jedna konwersja.
    // Fallback: stara sciezka PNG+iCCP -> GDI+ ICM.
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
          raise CodecError(APath);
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

    // przed profilem ICC: macierz nalezy do kodowania pikseli, nie do barw
    if (ContentExt(APath) = '.avif') and AvifIs601(APath) and
       AvifCodecUses709(Factory) then
      AvifTo601(Result);

    if AUseICM and (CtxCount > 0) then
    begin
      // 1) Wlasna konwersja RGB (intent/BPC) - bez podwojnej konwersji.
      Profile := ReadSourceProfile(APath);
      if ProfileHasSpace(Profile, 'RGB ') and ApplyICCToBitmapRGB(Result, Profile) then
      begin
        AProfileSpace := ipsRGB;
        AICMApplied := True;
        Exit;
      end;
      // szary JPEG XL: ipsRGB, bo piksele sa juz w sRGB (stan "przeliczony")
      if IsJxlFile(APath) and ProfileHasSpace(Profile, 'GRAY') and
         ApplyICCToBitmapGray(Result, Profile) then
      begin
        AProfileSpace := ipsRGB;
        AICMApplied := True;
        Exit;
      end;
      // 2) Fallback: stara sciezka GDI+ ICM przez PNG z iCCP.
      Png := TMemoryStream.Create;
      try
        if WicToPngWithProfile(Factory, Frame, Src, W, H, Png) then
        begin
          FreeAndNil(AAlpha); // stara maska z dekodu surowego; fallback utworzy nowa
          ConvBmp := DecodeSkiaStream(Png, True, Space, AWantAlpha, AAlpha);
          if ConvBmp <> nil then
          begin
            FreeAndNil(Result);
            Result := ConvBmp;
            AProfileSpace := Space;
            AICMApplied := (Space = ipsRGB);
            Exit;
          end;
        end;
      finally
        Png.Free;
      end;
      // fallback nieudany - zostaje surowy wynik (profil niezastosowany)
      AProfileSpace := ipsOther;
      AICMApplied := False;
    end;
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
    // kodek Windows nie oddaje alfy AVIF/HEIC - maska z obrazu pomocniczego
    if (Result <> nil) and AWantAlpha and (AAlpha = nil) and not IsJxlFile(APath) then
      AAlpha := ReadHeifAlphaMask(APath, Result.Width, Result.Height);
  finally
    if Succeeded(Hr) then
      CoUninitialize;
  end;
end;

// Skia nie ma wlasnego ICM: obraz idzie do PNG (Skia zapisuje w nim osadzony
// profil jako iCCP - probe5/probe6), a konwersje robi GDI+ na strumieniu.
// BR-15: dla RGB probujemy dekod surowy (bez ICM dekodera) + wlasna konwersja
// przez mscms z wybranym intentem/BPC; to unika podwojnej konwersji i daje
// spojny intent. Zapas: stara sciezka GDI+ ICM, potem bez ICM.
function TryDecodeSkia(const APath: string; AUseICM: Boolean;
  out AProfileSpace: TICCProfileSpace; out AICMApplied: Boolean;
  AWantAlpha: Boolean; out AAlpha: TBitmap): TBitmap;
var
  Img: ISkImage;
  Bytes: TBytes;
  Stream: TMemoryStream;
  Profile: TBytes;
  RawSpace: TICCProfileSpace;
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
      raise CodecError(APath);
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
      // 1) Raw decode (bez ICM dekodera) + jedna wlasna konwersja ICC.
      // Unikamy podwojnej konwersji: dekoder GDI+ dostaje AUseICM=False.
      Result := DecodeSkiaStream(Stream, False, RawSpace, AWantAlpha, AAlpha);
      if Result <> nil then
      begin
        if RawSpace = ipsRGB then
        begin
          Profile := ReadSourceProfile(APath);
          if ProfileHasSpace(Profile, 'RGB ') and ApplyICCToBitmapRGB(Result, Profile) then
          begin
            AProfileSpace := RawSpace;
            AICMApplied := True;
            Exit;
          end;
          // konwersja nieudana - fallback do starej sciezki
          FreeAndNil(Result);
          FreeAndNil(AAlpha);
        end
        else if RawSpace = ipsNone then
        begin
          // brak profilu - nie ma czego konwertowac
          AProfileSpace := RawSpace;
          AICMApplied := False;
          Exit;
        end
        else
        begin
          // inna przestrzen (nie RGB) - zostawiamy fallback
          FreeAndNil(Result);
          FreeAndNil(AAlpha);
        end;
      end;
      // 2) Fallback: stara sciezka GDI+ ICM.
      Result := DecodeSkiaStream(Stream, True, AProfileSpace, AWantAlpha, AAlpha);
      AICMApplied := (Result <> nil) and (AProfileSpace = ipsRGB);
    end;
    if Result = nil then
      Result := DecodeSkiaStream(Stream, False, AProfileSpace, AWantAlpha, AAlpha);
  finally
    Stream.Free;
  end;
end;

var
  // Ostatni wybor z okna SVG: ponowne wczytanie tego samego pliku bez okna
  // (Przywroc oryginal) bierze rozmiar, tlo i linie z poprzedniego otwarcia.
  gSvgLastPath: string;
  gSvgLastW, gSvgLastH: Integer;
  gSvgLastOpts: TSvgOptions;

// SVG (Skia): rozmiar, tlo i linie z okna (tylko przy otwieraniu pliku - uSVG.
// SvgPromptEnabled), inaczej rozmiar z pliku; render do PNG w pamieci i ta sama
// droga co WebP/AVIF. Anuluj w oknie - EAbort (obecny obraz zostaje).
function LoadSvgImage(const APath: string; AWantAlpha: Boolean;
  out AAlpha: TBitmap): TBitmap;
var
  NatW, NatH, W, H: Integer;
  Opts: TSvgOptions;
  Bytes: TBytes;
  Stream: TBytesStream;
  Space: TICCProfileSpace;
  OldCursor: TCursor;
begin
  AAlpha := nil;
  if not ReadSvgSize(APath, NatW, NatH) then
    raise Exception.CreateFmt(T('Cannot load: %s'), [APath]);
  W := NatW;
  H := NatH;
  DefaultSvgSize(W, H);   // domyslnie dluzszy bok >= 1024 px, nie rozmiar ikony
  Opts := DefaultSvgOptions;
  Opts.Transparent := AWantAlpha;
  Opts.Gap := SuggestSvgGap(APath, W, H);
  if SameText(APath, gSvgLastPath) then
  begin
    W := gSvgLastW;
    H := gSvgLastH;
    Opts := gSvgLastOpts;
  end;
  if SvgPromptEnabled and Assigned(SvgPrompt) then
  begin
    if not SameText(APath, gSvgLastPath) then
      Opts.Transparent := False;
    if not SvgPrompt(APath, NatW, NatH, W, H, Opts) then
      Abort;
    gSvgLastPath := APath;
    gSvgLastW := W;
    gSvgLastH := H;
    gSvgLastOpts := Opts;
  end;
  // przezroczystosc tylko tam, gdzie wolajacy odbiera maske alfa
  Opts.Transparent := Opts.Transparent and AWantAlpha;
  // duze pliki (kilka MB ze sladem wektoryzacji zdjecia) czytaja sie dlugo
  OldCursor := Screen.Cursor;
  Screen.Cursor := crHourGlass;
  try
    Bytes := RenderSvgPng(APath, W, H, Opts);
  finally
    Screen.Cursor := OldCursor;
  end;
  if Length(Bytes) = 0 then
    raise Exception.CreateFmt(T('Cannot load: %s'), [APath]);
  Stream := TBytesStream.Create(Bytes);
  try
    Result := DecodeSkiaStream(Stream, False, Space, AWantAlpha, AAlpha);
  finally
    Stream.Free;
  end;
  if Result = nil then
    raise Exception.CreateFmt(T('Cannot load: %s'), [APath]);
end;

function LoadSvgThumbnail(const APath: string; AMaxSide: Integer): TBitmap;
var
  W, H: Integer;
  K: Double;
  Bytes: TBytes;
  Stream: TBytesStream;
  Space: TICCProfileSpace;
  Alpha: TBitmap;
begin
  Result := nil;
  if (AMaxSide < 1) or not ReadSvgSize(APath, W, H) then Exit;
  K := AMaxSide / Max(W, H);
  W := Max(1, Round(W * K));
  H := Max(1, Round(H * K));
  Bytes := RenderSvgPng(APath, W, H, DefaultSvgOptions);
  if Length(Bytes) = 0 then Exit;
  Stream := TBytesStream.Create(Bytes);
  try
    Result := DecodeSkiaStream(Stream, False, Space, False, Alpha);
  finally
    Stream.Free;
  end;
end;

// Jedno podejscie: dekodowanie GDI+ z ICM albo bez. nil = nie udalo sie.
// AApplyDecoderICM: czy sam GDI+ ma zastosowac osadzony profil (useICM).
// Osobne od decyzji "czy obraz ma byc w sRGB" - pozwala dekodowac surowo
// i przeliczyc potem wlasnym konwerterem (BR-15, intent), bez podwojnej konwersji.
function TryDecodeGDI(const APath: string; AApplyDecoderICM: Boolean;
  out AProfileSpace: TICCProfileSpace; AWantAlpha: Boolean;
  out AAlpha: TBitmap): TBitmap;
var
  GPBmp: TGPBitmap;
begin
  Result := nil;
  AAlpha := nil;
  AProfileSpace := ipsNone;
  GPBmp := TGPBitmap.Create(WideString(APath), AApplyDecoderICM);
  try
    if GPBmp.GetWidth = 0 then Exit;
    Result := DecodeGPBitmap(GPBmp, AProfileSpace, AWantAlpha, AAlpha);
  finally
    GPBmp.Free;
  end;
end;

// GDI+ bez ICM + jedna konwersja ICC (BR-15, intent/BPC). Tylko dla RGB.
// Gdy profil nie jest RGB albo konwersja sie nie uda - nil (wolajacy robi fallback).
function TryDecodeGDIOwnICC(const APath: string; AWantAlpha: Boolean;
  out AAlpha: TBitmap): TBitmap;
var
  Space: TICCProfileSpace;
  Profile: TBytes;
begin
  Result := TryDecodeGDI(APath, False, Space, AWantAlpha, AAlpha);
  if Result = nil then Exit;
  // cICP w PNG: GDI+ go nie zna i zglasza brak profilu
  if (Space <> ipsRGB) and not PngIsDisplayP3(APath) then
  begin
    FreeAndNil(Result);
    FreeAndNil(AAlpha);
    Exit;
  end;
  Profile := ReadSourceProfile(APath);
  if not ProfileHasSpace(Profile, 'RGB ') or not ApplyICCToBitmapRGB(Result, Profile) then
  begin
    // Nieudane - wolajacy uzyje starej sciezki GDI+ ICM (fallback).
    FreeAndNil(Result);
    FreeAndNil(AAlpha);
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

// --- RAW z aparatu ------------------------------------------------------------
// Tylko odczyt, kodekiem Windows ("Rozszerzenie obrazow RAW" ze Sklepu); bez
// niego komunikat jak przy HEIC. Obraz wywoluje kodek - program dostaje gotowe
// zdjecie 8-bitowe. Sprawdzone 2026-12-23 na plikach DNG, CR2, CR3, NEF, ORF,
// RW2, RAF i PEF.
const
  cRawExts = '.dng.cr2.cr3.nef.arw.orf.rw2.raf.pef.';

function IsMacSidecar(const APath: string): Boolean;
begin
  Result := Copy(ExtractFileName(APath), 1, 2) = '._';
end;

function IsRawFile(const APath: string): Boolean;
var
  E: string;
begin
  E := LowerCase(ExtractFileExt(APath));
  Result := (Length(E) > 1) and (Pos(E + '.', cRawExts) > 0);
end;

// Kodek RAW wskazany wprost: CreateDecoderFromFilename otwiera DNG wbudowanym
// kodekiem Windows, ktory oddaje tylko miniature (iPhone XS: 852x640 zamiast
// 4032x3024).
function OpenRawDecoder(const AFactory: IWICImagingFactory; const APath: string;
  out ADecoder: IWICBitmapDecoder): Boolean;
var
  Stream: IWICStream;
begin
  Result := False;
  if Failed(AFactory.CreateDecoder(cContainerFormatRaw, GUID_NULL, ADecoder)) then Exit;
  if Failed(AFactory.CreateStream(Stream)) then Exit;
  if Failed(Stream.InitializeFromFilename(PWideChar(APath), GENERIC_READ)) then Exit;
  Result := Succeeded(ADecoder.Initialize(Stream, WICDecodeMetadataCacheOnDemand));
end;

// Obrot z EXIF; kodek RAW nie obraca obrazu sam (Canon EOS 350D, obrot 8).
function RawOrientation(const AFrame: IWICBitmapFrameDecode): Integer;
var
  Reader: IWICMetadataQueryReader;
  V: TPropVariant;
begin
  Result := 1;
  if Failed(AFrame.GetMetadataQueryReader(Reader)) then Exit;
  FillChar(V, SizeOf(V), 0);
  if Failed(Reader.GetMetadataByName('System.Photo.Orientation', V)) then Exit;
  if (V.vt = VT_UI2) and (V.uiVal >= 1) and (V.uiVal <= 8) then
    Result := V.uiVal;
  PropVariantClear(V);
end;

// Obraz z kodeka do pf24bit, pasami po 64 wiersze. nil - kodek nie dal rady.
function WicTo24bit(const ASource: IWICBitmapSource): TBitmap;
const
  cBand = 64;
var
  Src: IWICBitmapSource;
  W, H: UINT;
  R: WICRect;
  Buf: TBytes;
  Stride, Y, I: Integer;
begin
  Result := nil;
  if Failed(WICConvertBitmapSource(GUID_WICPixelFormat24bppBGR, ASource, Src)) then Exit;
  W := 0;
  H := 0;
  if Failed(Src.GetSize(W, H)) or (W = 0) or (H = 0) then Exit;
  Stride := ((Integer(W) * 3 + 3) div 4) * 4;
  SetLength(Buf, Stride * cBand);
  Result := TBitmap.Create;
  try
    Result.PixelFormat := pf24bit;
    Result.SetSize(Integer(W), Integer(H));
    R.X := 0;
    R.Width := Integer(W);
    Y := 0;
    while Y < Integer(H) do
    begin
      R.Y := Y;
      R.Height := Min(cBand, Integer(H) - Y);
      if Failed(Src.CopyPixels(@R, Stride, Stride * R.Height, @Buf[0])) then
      begin
        FreeAndNil(Result);
        Exit;
      end;
      for I := 0 to R.Height - 1 do
        Move(Buf[I * Stride], Result.ScanLine[Y + I]^, Integer(W) * 3);
      Inc(Y, cBand);
    end;
  except
    FreeAndNil(Result);
    raise;
  end;
end;

type
  TRawGrid = array[0..1023] of Double;   // jasnosc obrazu w siatce 32x32

function RawGridOf(ABmp: TBitmap): TRawGrid;
var
  W, H, X, Y, C: Integer;
  P: PByte;
  Cnt: array[0..1023] of Integer;
begin
  W := ABmp.Width;
  H := ABmp.Height;
  FillChar(Result, SizeOf(Result), 0);
  FillChar(Cnt, SizeOf(Cnt), 0);
  for Y := 0 to H - 1 do
  begin
    P := ABmp.ScanLine[Y];
    for X := 0 to W - 1 do
    begin
      C := Integer(Int64(Y) * 32 div H) * 32 + Integer(Int64(X) * 32 div W);
      Result[C] := Result[C] + P[0] * 0.114 + P[1] * 0.587 + P[2] * 0.299;
      Inc(Cnt[C]);
      Inc(P, 3);
    end;
  end;
  for C := 0 to 1023 do
    if Cnt[C] > 0 then
      Result[C] := Result[C] / Cnt[C];
end;

// Nowe, nieznane kodekowi odmiany zapisu wychodza czasem jako kolorowe pasy bez
// zadnego bledu (Nikon Z5 II). Taki obraz nie przypomina podgladu zapisanego
// w pliku przez aparat: zgodnosc jasnosci -0,42, przy dobrych zdjeciach od 0,88.
function RawMatchesPreview(ABmp, APreview: TBitmap): Boolean;
var
  A, B: TRawGrid;
  I: Integer;
  MA, MB, DA, DB, SAA, SBB, SAB: Double;
begin
  A := RawGridOf(ABmp);
  B := RawGridOf(APreview);
  MA := 0;
  MB := 0;
  for I := 0 to 1023 do
  begin
    MA := MA + A[I] / 1024;
    MB := MB + B[I] / 1024;
  end;
  SAA := 0;
  SBB := 0;
  SAB := 0;
  for I := 0 to 1023 do
  begin
    DA := A[I] - MA;
    DB := B[I] - MB;
    SAA := SAA + DA * DA;
    SBB := SBB + DB * DB;
    SAB := SAB + DA * DB;
  end;
  // podglad prawie jednolity (mgla, sciana): nie ma czego porownywac
  if SBB < 1024 * 64 then Exit(True);
  Result := (SAA > 0) and (SAB / Sqrt(SAA * SBB) >= 0.5);
end;

function LoadRawImage(const APath: string): TBitmap;

  function Decode: TBitmap;
  var
    Factory: IWICImagingFactory;
    Decoder: IWICBitmapDecoder;
    Frame: IWICBitmapFrameDecode;
    PreviewSrc: IWICBitmapSource;
    Preview, Turned: TBitmap;
    Orientation: Integer;
  begin
    Result := nil;
    if Failed(CoCreateInstance(CLSID_WICImagingFactory, nil,
      CLSCTX_INPROC_SERVER, IID_IWICImagingFactory, Factory)) then Exit;
    if not OpenRawDecoder(Factory, APath, Decoder) then Exit;
    if Failed(Decoder.GetFrame(0, Frame)) then Exit;
    Orientation := RawOrientation(Frame);
    Result := WicTo24bit(Frame);
    if Result = nil then Exit;
    Preview := nil;
    try
      if Succeeded(Decoder.GetPreview(PreviewSrc)) then
        Preview := WicTo24bit(PreviewSrc);
      if (Preview <> nil) and not RawMatchesPreview(Result, Preview) then
      begin
        // zdjecie zapisane w pliku przez aparat, jesli ma pelny rozmiar;
        // mniejszego nie podstawiac po cichu
        if Preview.Width < Result.Width * 0.9 then
          FreeAndNil(Result)
        else
        begin
          Result.Free;
          Result := Preview;
          Preview := nil;
        end;
      end;
      if (Result <> nil) and (Orientation > 1) then
      begin
        Turned := OrientBitmap(Result, Orientation);
        Result.Free;
        Result := Turned;
      end;
    except
      Preview.Free;
      Result.Free;
      raise;
    end;
    Preview.Free;
  end;

var
  Hr: HRESULT;
begin
  // COM jak w TryDecodeWIC; interfejsy WIC zwalniane w Decode
  Hr := CoInitializeEx(nil, COINIT_APARTMENTTHREADED);
  try
    Result := Decode;
  finally
    if Succeeded(Hr) then
      CoUninitialize;
  end;
  if Result <> nil then Exit;
  raise CodecError(APath);
end;

// Przelicza pf24bit BGR w miejscu profilem ICC -> sRGB (BR-15: intent/BPC z Prefs).
// Uzywane dla RGB po dekodowaniu surowym (bez ICM dekodera), zeby nie bylo
// podwojnej konwersji. False = brak profilu/konwertera/blad - wolajacy robi fallback.
// Konwersja do osobnego bufora: przy bledzie oryginal pozostaje nietkniety.
function ApplyICCToBitmapRGB(ABmp: TBitmap; const AProfile: TBytes): Boolean;
var
  Conv: TICMConverter;
  Y: Integer;
  SrcRow, DstRow: PByte;
  OutBmp: TBitmap;
begin
  Result := False;
  if (ABmp = nil) or (ABmp.Width = 0) or (ABmp.Height = 0) then Exit;
  if not ProfileHasSpace(AProfile, 'RGB ') then Exit;
  Conv := TICMConverter.CreateFor(AProfile, iskRGB, Prefs.ICCIntent, Prefs.ICCBPC);
  if Conv = nil then Exit;
  OutBmp := TBitmap.Create;
  try
    OutBmp.PixelFormat := pf24bit;
    OutBmp.SetSize(ABmp.Width, ABmp.Height);
    try
      for Y := 0 to ABmp.Height - 1 do
      begin
        SrcRow := ABmp.ScanLine[Y];
        DstRow := OutBmp.ScanLine[Y];
        if not Conv.ConvertRow(SrcRow, DstRow, ABmp.Width) then
          Exit;
      end;
      ABmp.Assign(OutBmp);
      Result := True;
    except
      // nie zostawiamy czesciowo przeliczonego obrazu
      Result := False;
    end;
  finally
    OutBmp.Free;
    Conv.Free;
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
    Conv := TICMConverter.CreateFor(Profile, Kind, Prefs.ICCIntent, Prefs.ICCBPC);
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

  Ext := ContentExt(APath);

  if (Ext = '.webp') or (Ext = '.heic') or (Ext = '.heif') or (Ext = '.avif') or
     (Ext = '.jxl') then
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

  if IsRawFile(APath) then
  begin
    AICCState := icsNoProfile;  // kodek oddaje obraz gotowy, bez profilu
    Result := LoadRawImage(APath);
    Exit;
  end;

  if (Ext = '.iff') or (Ext = '.ilbm') or (Ext = '.lbm') then
  begin
    AICCState := icsNoProfile;  // IFF/ILBM nie przenosi profilu ICC
    Result := LoadILBM(APath);
    Exit;
  end;

  if (Ext = '.scr') or (Ext = '.koa') or IsDegasExt(Ext) or (Ext = '.neo') or
     (Ext = '.pntg') then
  begin
    AICCState := icsNoProfile;  // formaty retro bez profilu ICC
    Result := LoadRetroImage(APath);
    Exit;
  end;

  if (Ext = '.pcd') or (Ext = '.pcx') or (Ext = '.pcc') then
  begin
    AICCState := icsNoProfile;  // Photo CD (YCC przelicza uPcdPcx) i PCX bez profilu ICC
    Result := LoadPcdPcx(APath);
    if Result = nil then
      raise Exception.CreateFmt(T('Cannot load: %s'), [APath]);
    Exit;
  end;

  if Ext = '.pict' then
  begin
    AICCState := icsNoProfile;  // PICT bez profilu ICC
    Result := LoadPict(APath);   // rysunek wektorowy: EPictUnsupported
    if Result = nil then
      raise Exception.CreateFmt(T('Cannot load: %s'), [APath]);
    Exit;
  end;

  if Ext = '.svg' then
  begin
    AICCState := icsNoProfile;  // grafika wektorowa bez profilu ICC
    Result := LoadSvgImage(APath, AWantAlpha, AAlpha);
    Exit;
  end;

  if Ext = '.tga' then
  begin
    AICCState := icsNoProfile;  // TGA nie przenosi profilu ICC
    Result := LoadTGAImage(APath, AWantAlpha, AAlpha);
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
    // RGB z profilem: dekoduj surowo i przelicz wlasnym ICM (BR-15, intent/BPC).
    // Bez podwojnej konwersji: GDI+ dostaje AApplyDecoderICM=False.
    Bmp := TryDecodeGDIOwnICC(APath, AWantAlpha, AAlpha);
    if Bmp <> nil then
    begin
      AICCState := icsConverted;
      Exit(Bmp);
    end;
    // Fallback: stara sciezka GDI+ ICM (gdy nie ma profilu RGB / konwersja zawiodla).
    Bmp := TryDecodeGDI(APath, True, Space, AWantAlpha, AAlpha);
    if Bmp <> nil then
    begin
      // 'icsConverted' tylko dla profilu RGB - CMYK i GRAY GDI+ ignoruje,
      // wiec piksele sa nieprzeliczone i komunikat musi to mowic.
      if PngIsDisplayP3(APath) then
        AICCState := icsNotApplied   // wlasna konwersja sie nie udala
      else if Space = ipsRGB then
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

  if (Space = ipsNone) and not PngIsDisplayP3(APath) then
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
// AXmp: zamiast 'Exif' element 'mime' z content_type 'application/rdf+xml'
// (XMP w HEIC/AVIF, ISO/IEC 23008-12), wynik to sam pakiet XMP.
function HeicItemData(const APath: string; AXmp: Boolean): TBytes;
const
  cMaxMeta = 16 * 1024 * 1024;
  cMaxExif = 1024 * 1024;
  cIinf = $69696E66;   // 'iinf'
  cInfe = $696E6665;   // 'infe'
  cIloc = $696C6F63;   // 'iloc'
  cIdat = $69646174;   // 'idat'
  cExif = $45786966;   // 'Exif'
  cMime = $6D696D65;   // 'mime'
var
  Meta: TBytes;

  // napis zakonczony zerem od P w granicy AEnd; P za zerem, brak zera - wyjatek
  function CStr(var P: Integer; AEnd: Integer): AnsiString;
  begin
    Result := '';
    while (P < AEnd) and (Meta[P] <> 0) do
    begin
      Result := Result + AnsiChar(Meta[P]);
      Inc(P);
    end;
    if P >= AEnd then
      raise EHeicExif.Create('HEIC');
    Inc(P);
  end;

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
              if (not AXmp) and (U(Q, 4) = cExif) then
              begin
                ExifId := ItemId;
                HaveExif := True;
              end
              else if AXmp and (U(Q, 4) = cMime) then
              begin
                // item_name, potem content_type
                Inc(Q, 4);
                CStr(Q, E2);
                if SameText(string(CStr(Q, E2)), 'application/rdf+xml') then
                begin
                  ExifId := ItemId;
                  HaveExif := True;
                end;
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

      if AXmp then
        Exit(Data);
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

function HeicExifTiff(const APath: string): TBytes;
begin
  Result := HeicItemData(APath, False);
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

// Chunk 'eXIf' z PNG (specyfikacja PNG 3rd ed.): dlugosc BE32, typ, dane, CRC.
// Dane to blok TIFF bez prefiksu 'Exif'#0#0; wariant z prefiksem (niektore
// programy) tez przyjmowany. Blad struktury = pusty wynik.
function PngExifTiff(const APath: string): TBytes;
const
  cMaxExif = 1024 * 1024;
  cSig: array[0..7] of Byte = ($89, $50, $4E, $47, $0D, $0A, $1A, $0A);
var
  FS: TFileStream;
  Head: array[0..7] of Byte;
  Sig: array[0..7] of Byte;
  FilePos, FileLen, L: Int64;
  Data: TBytes;
  S: Integer;
begin
  Result := nil;
  try
    FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyWrite);
    try
      FileLen := FS.Size;
      if FileLen < 8 + 12 then Exit;
      FS.ReadBuffer(Sig, 8);
      if not CompareMem(@Sig, @cSig, 8) then Exit;
      FilePos := 8;
      while FilePos + 12 <= FileLen do
      begin
        FS.Position := FilePos;
        FS.ReadBuffer(Head, 8);
        L := (Int64(Head[0]) shl 24) or (Int64(Head[1]) shl 16) or
          (Int64(Head[2]) shl 8) or Int64(Head[3]);
        if (L < 0) or (FilePos + 12 + L > FileLen) then Exit;
        if (Head[4] = Ord('e')) and (Head[5] = Ord('X')) and
           (Head[6] = Ord('I')) and (Head[7] = Ord('f')) then
        begin
          if (L < 8) or (L > cMaxExif) then Exit;
          SetLength(Data, Integer(L));
          FS.ReadBuffer(Data[0], Integer(L));
          S := 0;
          if (L >= 14) and (Data[0] = Ord('E')) and (Data[1] = Ord('x')) and
             (Data[2] = Ord('i')) and (Data[3] = Ord('f')) and (Data[4] = 0) and
             (Data[5] = 0) then
            S := 6;
          if IsTiffHeader(Data, S) then
            Result := Copy(Data, S, Length(Data) - S);
          Exit;
        end;
        FilePos := FilePos + 12 + L;
      end;
    finally
      FS.Free;
    end;
  except
    // plik nieczytelny: bez EXIF
    Result := nil;
  end;
end;

// TIFF: GDI+ czyta z pliku TIFF tylko katalog glowny (IFD0), bez podkatalogow
// EXIF (0x8769) i GPS (0x8825) - audyt metadanych 2026-12-08: data zdjecia
// i GPS ginely przy kazdym zapisie z TIFF-a. Tu powstaje maly blok TIFF jak
// w APP1 JPEG: IFD0 bez danych obrazu i duzych blokow (ICC, XMP, IPTC),
// IFD EXIF i IFD GPS, wartosci za katalogami. Znaczniki EXIF lezace plasko
// w IFD0 (tak zapisuje GDI+) trafiaja do IFD EXIF, gdy go tam brak. Kolejnosc
// bajtow jak w pliku (II albo MM). Blad struktury = pusty wynik.
function TiffExifTiff(const APath: string): TBytes;
const
  cTypeSize: array[1..12] of Integer = (1, 1, 2, 4, 8, 1, 1, 2, 4, 8, 4, 8);
  cMaxValue = 4096;     // wieksze wartosci (MakerNote, profile) pomijane
type
  TEnt = record
    Tag, Typ: Word;
    Cnt: Cardinal;
    Val: TBytes;        // bajty wartosci w kolejnosci z pliku
  end;
  TEnts = array of TEnt;
var
  FS: TFileStream;
  FileLen: Int64;
  Base: Int64;          // poczatek bloku TIFF w pliku (CR3: bloki CMT)
  BE: Boolean;

  // czytane sa tylko katalogi i wartosci, nie caly plik: duzy TIFF nie miescil
  // sie w pamieci wersji 32-bitowej i EXIF ginal po cichu (2026-12-12).
  // Zakres sprawdzany wczesniej wobec FileLen.
  function ReadAt(AOff: Int64; ALen: Integer): TBytes;
  begin
    SetLength(Result, ALen);
    FS.Position := Base + AOff;
    FS.ReadBuffer(Result[0], ALen);
  end;

  // CR3 (Canon): EXIF w osobnych blokach TIFF: CMT1 (aparat), CMT2 (EXIF),
  // CMT4 (GPS), wszystkie w naglowku pliku. AStart - poczatek bloku.
  function FindCmt(const AHeader: TBytes; ADigit: Char; out AStart: Int64): Boolean;
  var
    K: Integer;
  begin
    Result := False;
    for K := 4 to Length(AHeader) - 12 do
      if (AHeader[K] = Ord('C')) and (AHeader[K + 1] = Ord('M')) and
         (AHeader[K + 2] = Ord('T')) and (AHeader[K + 3] = Ord(ADigit)) and
         IsTiffHeader(AHeader, K + 4) then
      begin
        AStart := K + 4;
        Exit(True);
      end;
  end;

  // Olympus i Panasonic maja w naglowku TIFF wlasny znak zamiast 42
  procedure FixRawHeader(var H: TBytes);
  begin
    if (H[0] = $49) and (H[1] = $49) and (((H[2] = $52) and
       ((H[3] = $4F) or (H[3] = $53))) or ((H[2] = $55) and (H[3] = 0))) then
    begin
      H[2] := $2A;
      H[3] := 0;
    end
    else if (H[0] = $4D) and (H[1] = $4D) and (H[2] = $4F) and (H[3] = $52) then
    begin
      H[2] := 0;
      H[3] := $2A;
    end;
  end;

  function RD16(const D: TBytes; P: Integer): Word;
  begin
    if BE then
      Result := (D[P] shl 8) or D[P + 1]
    else
      Result := D[P] or (D[P + 1] shl 8);
  end;

  function RD32(const D: TBytes; P: Integer): Cardinal;
  begin
    if BE then
      Result := (Cardinal(D[P]) shl 24) or (Cardinal(D[P + 1]) shl 16) or
        (Cardinal(D[P + 2]) shl 8) or D[P + 3]
    else
      Result := D[P] or (Cardinal(D[P + 1]) shl 8) or
        (Cardinal(D[P + 2]) shl 16) or (Cardinal(D[P + 3]) shl 24);
  end;

  procedure PT16(var D: TBytes; P: Integer; V: Word);
  begin
    if BE then
    begin
      D[P] := Byte(V shr 8);
      D[P + 1] := Byte(V);
    end
    else
    begin
      D[P] := Byte(V);
      D[P + 1] := Byte(V shr 8);
    end;
  end;

  procedure PT32(var D: TBytes; P: Integer; V: Cardinal);
  var
    K: Integer;
  begin
    for K := 0 to 3 do
      if BE then
        D[P + K] := Byte(V shr (8 * (3 - K)))
      else
        D[P + K] := Byte(V shr (8 * K));
  end;

  function Has(const A: TEnts; ATag: Word): Boolean;
  var
    K: Integer;
  begin
    Result := False;
    for K := 0 to High(A) do
      if A[K].Tag = ATag then
        Exit(True);
  end;

  // wpisy katalogu; AExOff/AGpsOff - przesuniecia podkatalogow (0 - brak)
  function ReadIfd(AOff: Int64; out A: TEnts; out AExOff, AGpsOff: Cardinal): Boolean;
  var
    N, K, E: Integer;
    En: TEnt;
    Sz, VOff: Int64;
    Dir: TBytes;
  begin
    Result := False;
    A := nil;
    AExOff := 0;
    AGpsOff := 0;
    if (AOff < 8) or (AOff + 2 > FileLen) then Exit;
    N := RD16(ReadAt(AOff, 2), 0);
    if AOff + 2 + 12 * Int64(N) + 4 > FileLen then Exit;
    Dir := ReadAt(AOff, 2 + 12 * N + 4);
    for K := 0 to N - 1 do
    begin
      E := 2 + 12 * K;
      En.Tag := RD16(Dir, E);
      En.Typ := RD16(Dir, E + 2);
      En.Cnt := RD32(Dir, E + 4);
      if En.Tag = $8769 then
      begin
        AExOff := RD32(Dir, E + 8);
        Continue;
      end;
      if En.Tag = $8825 then
      begin
        AGpsOff := RD32(Dir, E + 8);
        Continue;
      end;
      if (En.Typ < 1) or (En.Typ > 12) then Continue;
      Sz := Int64(En.Cnt) * cTypeSize[En.Typ];
      if (Sz = 0) or (Sz > cMaxValue) then Continue;
      if Sz <= 4 then
        En.Val := Copy(Dir, E + 8, Integer(Sz))
      else
      begin
        VOff := RD32(Dir, E + 8);
        if (VOff < 8) or (VOff + Sz > FileLen) then Continue;
        En.Val := ReadAt(VOff, Integer(Sz));
      end;
      A := A + [En];
    end;
    Result := True;
  end;

  procedure SortEnts(var A: TEnts);
  var
    K, M: Integer;
    T: TEnt;
  begin
    for K := 1 to High(A) do
    begin
      T := A[K];
      M := K - 1;
      while (M >= 0) and (A[M].Tag > T.Tag) do
      begin
        A[M + 1] := A[M];
        Dec(M);
      end;
      A[M + 1] := T;
    end;
  end;

  function IfdSize(const A: TEnts): Integer;
  begin
    if Length(A) = 0 then
      Result := 0
    else
      Result := 2 + 12 * Length(A) + 4;
  end;

  // katalog pod AAt; wartosci dluzsze niz 4 bajty do AVals (od AValBase)
  procedure PutIfd(var D: TBytes; AAt: Integer; var A: TEnts;
    AVals: TMemoryStream; AValBase: Integer);
  var
    K, E: Integer;
    Z: Byte;
  begin
    SortEnts(A);
    PT16(D, AAt, Length(A));
    for K := 0 to High(A) do
    begin
      E := AAt + 2 + 12 * K;
      PT16(D, E, A[K].Tag);
      PT16(D, E + 2, A[K].Typ);
      PT32(D, E + 4, A[K].Cnt);
      if Length(A[K].Val) <= 4 then
        Move(A[K].Val[0], D[E + 8], Length(A[K].Val))
      else
      begin
        if Odd(AVals.Size) then
        begin
          Z := 0;
          AVals.WriteBuffer(Z, 1);
        end;
        PT32(D, E + 8, Cardinal(AValBase + AVals.Size));
        AVals.WriteBuffer(A[K].Val[0], Length(A[K].Val));
      end;
    end;
    PT32(D, AAt + 2 + 12 * Length(A), 0);
  end;

  function Pointer32(ATag: Word; AValue: Cardinal): TEnt;
  begin
    Result.Tag := ATag;
    Result.Typ := 4;
    Result.Cnt := 1;
    SetLength(Result.Val, 4);
    PT32(Result.Val, 0, AValue);
  end;

var
  Head, Cr3: TBytes;
  Raw: Boolean;
  Main0, Main, Ex, Gps: TEnts;
  ExOff, GpsOff, Dummy1, Dummy2: Cardinal;
  K, MainAt, ExAt, GpsAt, ValBase: Integer;
  Vals: TMemoryStream;
begin
  Result := nil;
  Raw := IsRawFile(APath);
  try
    FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyWrite);
    try
      FileLen := FS.Size;
      if FileLen < 16 then Exit;
      Base := 0;
      Cr3 := nil;
      if SameText(ExtractFileExt(APath), '.cr3') then
      begin
        Cr3 := ReadAt(0, Integer(Min(Int64(262144), FileLen)));
        if not FindCmt(Cr3, '1', Base) then Exit;
      end;
      Head := ReadAt(0, 8);
      if Raw then
        FixRawHeader(Head);
      if not IsTiffHeader(Head, 0) then Exit;
      BE := Head[0] = $4D;
      if not ReadIfd(RD32(Head, 4), Main0, ExOff, GpsOff) then Exit;
      Ex := nil;
      Gps := nil;
      if ExOff <> 0 then
        ReadIfd(ExOff, Ex, Dummy1, Dummy2);
      if GpsOff <> 0 then
        ReadIfd(GpsOff, Gps, Dummy1, Dummy2);
      if Cr3 <> nil then
      begin
        if FindCmt(Cr3, '2', Base) then
          ReadIfd(RD32(ReadAt(4, 4), 0), Ex, Dummy1, Dummy2);
        if FindCmt(Cr3, '4', Base) then
          ReadIfd(RD32(ReadAt(4, 4), 0), Gps, Dummy1, Dummy2);
      end;
    finally
      FS.Free;
    end;

    // IFD0 bez danych obrazu i duzych blokow; znaczniki EXIF do IFD EXIF
    Main := nil;
    for K := 0 to High(Main0) do
    begin
      // RAW: katalog glowny opisuje miniature i dane wywolania - z niego tylko
      // aparat, opis, data, obrot i rozdzielczosc
      if Raw then
        case Main0[K].Tag of
          $010E, $010F, $0110, $0112, $011A, $011B, $0128, $0131, $0132,
          $013B, $8298, $829A, $829D, $8822..$8830, $9000..$A4FF:
            ;
        else
          Continue;
        end;
      case Main0[K].Tag of
        $0111, $0117, $0144, $0145, $014A,   // paski, kafelki, podkatalogi
        $02BC, $83BB, $8649, $8773:          // XMP, IPTC, Photoshop, ICC
          ;
        $829A, $829D, $8822..$8830, $9000..$A4FF:
          if not Has(Ex, Main0[K].Tag) then
            Ex := Ex + [Main0[K]];
      else
        Main := Main + [Main0[K]];
      end;
    end;
    // MakerNote (wewnetrzne przesuniecia) i wskaznik Interoperability - bez nich
    for K := High(Ex) downto 0 do
      if (Ex[K].Tag = $927C) or (Ex[K].Tag = $A005) then
        Delete(Ex, K, 1);
    if (Length(Ex) = 0) and (Length(Gps) = 0) and (Length(Main) = 0) then Exit;

    // wskazniki podkatalogow: przesuniecia znane z rozmiarow katalogow
    if Length(Ex) > 0 then
      Main := Main + [Pointer32($8769, 0)];
    if Length(Gps) > 0 then
      Main := Main + [Pointer32($8825, 0)];
    MainAt := 8;
    ExAt := MainAt + IfdSize(Main);
    GpsAt := ExAt + IfdSize(Ex);
    ValBase := GpsAt + IfdSize(Gps);
    for K := 0 to High(Main) do
      if Main[K].Tag = $8769 then
        Main[K] := Pointer32($8769, ExAt)
      else if Main[K].Tag = $8825 then
        Main[K] := Pointer32($8825, GpsAt);

    SetLength(Result, ValBase);
    FillChar(Result[0], ValBase, 0);
    Move(Head[0], Result[0], 4);         // 'II*'#0 albo 'MM'#0'*'
    PT32(Result, 4, MainAt);
    Vals := TMemoryStream.Create;
    try
      PutIfd(Result, MainAt, Main, Vals, ValBase);
      if Length(Ex) > 0 then
        PutIfd(Result, ExAt, Ex, Vals, ValBase);
      if Length(Gps) > 0 then
        PutIfd(Result, GpsAt, Gps, Vals, ValBase);
      if Vals.Size > 0 then
      begin
        SetLength(Result, ValBase + Vals.Size);
        Vals.Position := 0;
        Vals.ReadBuffer(Result[ValBase], Vals.Size);
      end;
    finally
      Vals.Free;
    end;
  except
    // plik nieczytelny: bez EXIF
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

// RAF (Fujifilm): naglowek wskazuje zdjecie JPEG zapisane przez aparat, z pelnym
// EXIF (polozenie i dlugosc od bajtu 84, big-endian). nil - brak.
function RafJpegStream(const APath: string): TMemoryStream;
var
  FS: TFileStream;
  H: array[0..7] of Byte;
  Off, Len: Int64;
begin
  Result := nil;
  try
    FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyWrite);
    try
      if FS.Size < 92 then Exit;
      FS.Position := 84;
      FS.ReadBuffer(H, SizeOf(H));
      Off := (Int64(H[0]) shl 24) or (Int64(H[1]) shl 16) or (Int64(H[2]) shl 8) or H[3];
      Len := (Int64(H[4]) shl 24) or (Int64(H[5]) shl 16) or (Int64(H[6]) shl 8) or H[7];
      if (Off < 92) or (Len < 4) or (Off + Len > FS.Size) then Exit;
      Result := TMemoryStream.Create;
      FS.Position := Off;
      Result.CopyFrom(FS, Len);
      Result.Position := 0;
    finally
      FS.Free;
    end;
  except
    FreeAndNil(Result);
  end;
end;

// EXIF WebP/HEIC/AVIF/JPEG XL/PNG w formie malego JPEG z APP1 - do odczytu wlasciwosci
// przez GDI+ (okno informacji). nil, gdy plik nie ma EXIF.
function ReadExifTiffStream(const APath: string): TMemoryStream;
var
  Ext: string;
begin
  Result := nil;
  Ext := ContentExt(APath);
  if Ext = '.webp' then
    Result := JpegWithExifTiff(WebPExifTiff(APath))
  else if Ext = '.png' then
    Result := JpegWithExifTiff(PngExifTiff(APath))
  else if (Ext = '.tif') or (Ext = '.tiff') then
    Result := JpegWithExifTiff(TiffExifTiff(APath))
  else if (Ext = '.heic') or (Ext = '.heif') or (Ext = '.avif') then
    Result := JpegWithExifTiff(HeicExifTiff(APath))
  else if Ext = '.jxl' then
    Result := JxlMetaJpeg(APath, False)
  else if Ext = '.raf' then
    Result := RafJpegStream(APath)
  else if IsRawFile(APath) then
    Result := JpegWithExifTiff(TiffExifTiff(APath));
end;

// Okno informacji pokazuje wymiary pliku, nie bitmapy w programie (ta bywa
// zmniejszona przez limit rozdzielczości albo zmieniona edycją).
function ReadImageSize(const APath: string; out AW, AH: Integer): Boolean;

  function Get: Boolean;
  var
    Factory: IWICImagingFactory;
    Decoder: IWICBitmapDecoder;
    Frame: IWICBitmapFrameDecode;
    W, H: UINT;
  begin
    Result := False;
    if Failed(CoCreateInstance(CLSID_WICImagingFactory, nil,
      CLSCTX_INPROC_SERVER, IID_IWICImagingFactory, Factory)) then Exit;
    if IsRawFile(APath) then
    begin
      if not OpenRawDecoder(Factory, APath, Decoder) then Exit;
    end
    else if Failed(Factory.CreateDecoderFromFilename(PWideChar(APath), GUID_NULL,
      GENERIC_READ, WICDecodeMetadataCacheOnDemand, Decoder)) then Exit;
    if Failed(Decoder.GetFrame(0, Frame)) then Exit;
    W := 0;
    H := 0;
    if Failed(Frame.GetSize(W, H)) or (W = 0) or (H = 0) then Exit;
    AW := Integer(W);
    AH := Integer(H);
    // zdjecie pionowe: program obraca RAW przy odczycie
    if IsRawFile(APath) and (RawOrientation(Frame) >= 5) then
    begin
      AW := Integer(H);
      AH := Integer(W);
    end;
    Result := True;
  end;

var
  Hr: HRESULT;
begin
  AW := 0;
  AH := 0;
  // COM jak w TryDecodeCMYKGray; interfejsy WIC zwalniane w Get
  Hr := CoInitializeEx(nil, COINIT_APARTMENTTHREADED);
  try
    try
      Result := Get;
    except
      Result := False;
    end;
  finally
    if Succeeded(Hr) then
      CoUninitialize;
  end;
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
// zostaje zablokowany. JPEG czyta GDI+; HEIC/HEIF - blok EXIF z kontenera
// (HeicExifTiff), WebP - chunk EXIF (WebPExifTiff), PNG - chunk eXIf
// (PngExifTiff), TIFF - IFD0 z podkatalogami (TiffExifTiff); wszystkie przez
// maly JPEG w pamieci.
function ReadExifForCopy(const ASrc: string; AStripGPS: Boolean): TArray<Pointer>;
var
  Ext: string;
  GPBmp: TGPBitmap;
  MS: TMemoryStream;
begin
  Result := nil;
  if (ASrc = '') or not FileExists(ASrc) then Exit;
  Ext := ContentExt(ASrc);
  // AVIF: ten sam kontener co HEIC (2026-12-08; wczesniej AVIF bez EXIF);
  // PNG ma ten sam blok TIFF w chunku eXIf (2026-12-08); TIFF - GDI+ nie
  // widzi w nim podkatalogow EXIF i GPS (2026-12-08, TiffExifTiff)
  if (Ext = '.heic') or (Ext = '.heif') or (Ext = '.avif') or
     (Ext = '.webp') or (Ext = '.png') or (Ext = '.tif') or (Ext = '.tiff') or
     (Ext = '.jxl') or IsRawFile(ASrc) then
  begin
    if IsRawFile(ASrc) or (Ext = '.jxl') then
      MS := ReadExifTiffStream(ASrc)
    else if Ext = '.webp' then
      MS := JpegWithExifTiff(WebPExifTiff(ASrc))
    else if Ext = '.png' then
      MS := JpegWithExifTiff(PngExifTiff(ASrc))
    else if (Ext = '.tif') or (Ext = '.tiff') then
      MS := JpegWithExifTiff(TiffExifTiff(ASrc))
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
  if not ((Ext = '.jpg') or (Ext = '.jpeg')) then
    Exit;
  GPBmp := TGPBitmap.Create(WideString(ASrc));
  try
    Result := CollectExifItems(GPBmp, AStripGPS);
  finally
    GPBmp.Free;
  end;
end;

// --- Gestosc (DPI) zapisywanego pliku ----------------------------------------
// 2026-12-08: zapis gubil DPI pliku zrodlowego (skan 300 dpi wychodzil jako 96
// albo bez jednostki, w Wordzie kilka razy za duzy). Teraz zapis bierze DPI
// z pliku zrodlowego (ten sam co dla EXIF), niezaleznie od opcji metadanych -
// to nie dane osobiste. Bez zrodla albo bez DPI w pliku: 96, jak przyjmuje
// Windows (GDI+ podaje 96 dla JPEG z JFIF bez jednostki i PNG bez 'pHYs').
// GIF nie ma DPI; IFF - tylko proporcje piksela.
const
  cDefaultDpi = 96;

// Rozdzielczosc ze znacznikow EXIF 0x011A/0x0128 (w calach); 0 - brak.
function ExifResolution(GPBmp: TGPBitmap): Single;
var
  Sz: UINT;
  P: PPropertyItem;
  Num, Den: Cardinal;
  U: Word;
begin
  Result := 0;
  Sz := GPBmp.GetPropertyItemSize($011A);
  if Sz = 0 then Exit;
  GetMem(P, Sz);
  try
    if (GPBmp.GetPropertyItem($011A, Sz, P) <> Ok) or
       (P.type_ <> PropertyTagTypeRational) or (P.length < 8) then
      Exit;
    Num := PCardinal(P.value)^;
    Den := PCardinal(PByte(P.value) + 4)^;
    if Den = 0 then Exit;
    Result := Num / Den;
  finally
    FreeMem(P);
  end;
  U := 2;   // domyslnie cale
  Sz := GPBmp.GetPropertyItemSize($0128);
  if Sz > 0 then
  begin
    GetMem(P, Sz);
    try
      if (GPBmp.GetPropertyItem($0128, Sz, P) = Ok) and
         (P.type_ = PropertyTagTypeShort) and (P.length >= 2) then
        U := PWord(P.value)^;
    finally
      FreeMem(P);
    end;
  end;
  if U = 3 then
    Result := Result * 2.54   // centymetry
  else if U <> 2 then
    Result := 0;              // 1 = bez jednostki
end;

// DPI pliku zrodlowego; cDefaultDpi, gdy nieznane. Czytane PRZED zapisem
// (zrodlo moze byc tym samym plikiem).
function ReadSourceDpi(const ASrc: string): Integer;
var
  Ext: string;
  GPBmp: TGPBitmap;
  MS: TMemoryStream;
  R: Single;
begin
  Result := cDefaultDpi;
  if (ASrc = '') or not FileExists(ASrc) then Exit;
  Ext := ContentExt(ASrc);
  R := 0;
  try
    if (Ext = '.heic') or (Ext = '.heif') or (Ext = '.avif') or (Ext = '.webp') or
      (Ext = '.jxl') or IsRawFile(ASrc) then
    begin
      // tylko EXIF - maly JPEG z blokiem ma wlasny naglowek JFIF bez jednostki;
      // AVIF ma ten sam kontener co HEIC (HeicExifTiff)
      if IsRawFile(ASrc) or (Ext = '.jxl') then
        MS := ReadExifTiffStream(ASrc)
      else if Ext = '.webp' then
        MS := JpegWithExifTiff(WebPExifTiff(ASrc))
      else
        MS := JpegWithExifTiff(HeicExifTiff(ASrc));
      if MS = nil then Exit;
      try
        GPBmp := TGPBitmap.Create(TStreamAdapter.Create(MS, soReference));
        try
          R := ExifResolution(GPBmp);
        finally
          GPBmp.Free;   // bitmapa przed strumieniem (soReference)
        end;
      finally
        MS.Free;
      end;
    end
    else if (Ext = '.jpg') or (Ext = '.jpeg') or (Ext = '.png') or
      (Ext = '.bmp') or (Ext = '.tif') or (Ext = '.tiff') then
    begin
      GPBmp := TGPBitmap.Create(WideString(ASrc));
      try
        if GPBmp.GetLastStatus = Ok then
          R := GPBmp.GetHorizontalResolution;
      finally
        GPBmp.Free;
      end;
    end;
    if (R >= 1) and (R <= 10000) then
      Result := Round(R);
  except
    Result := cDefaultDpi;
  end;
end;

// Znaczniki rozdzielczosci jako wlasciwosci GDI+ (WebP: DPI tylko w EXIF).
// Kazdy element to jeden blok pamieci - zwalnia FreeExifCopy.
function DpiExifItems(ADpi: Integer): TArray<Pointer>;
var
  Items: TArray<Pointer>;

  procedure AddItem(AId: PROPID; AType: Integer; const AVal; ALen: Integer);
  var
    P: PPropertyItem;
  begin
    GetMem(P, SizeOf(TPropertyItem) + ALen);
    P.id := AId;
    P.length := ALen;
    P.type_ := AType;
    P.value := PByte(P) + SizeOf(TPropertyItem);
    Move(AVal, P.value^, ALen);
    Items := Items + [Pointer(P)];
  end;

var
  Rat: array[0..1] of Cardinal;
  U: Word;
begin
  Items := nil;
  Rat[0] := Cardinal(ADpi);
  Rat[1] := 1;
  U := 2;   // cale
  AddItem($011A, PropertyTagTypeRational, Rat, SizeOf(Rat));
  AddItem($011B, PropertyTagTypeRational, Rat, SizeOf(Rat));
  AddItem($0128, PropertyTagTypeShort, U, SizeOf(U));
  Result := Items;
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

// Data modyfikacji (0x0132) na czas zapisu: po edycji plik nie twierdzi, ze
// powstalo w dniu zdjecia. DateTimeOriginal (0x9003) zostaje bez zmian.
// OffsetTime (0x9010) dotyczy 0x0132, wiec dostaje biezace przesuniecie.
// Znaczniki spoza bialej listy nie sa dokladane.
procedure SetExifDateTimeNow(var AItems: TArray<Pointer>);
var
  Ofs: TTimeSpan;
  Mins: Int64;
  Sign: string;
  OffStr: string;
  FS: TFormatSettings;

  procedure SetAscii(AId: PROPID; const AValue: AnsiString);
  var
    I, K: Integer;
    P: PPropertyItem;
  begin
    I := -1;
    for K := 0 to Length(AItems) - 1 do
      if PPropertyItem(AItems[K]).id = AId then
      begin
        I := K;
        Break;
      end;
    if I < 0 then Exit;
    P := PPropertyItem(AItems[I]);
    if P.length = Cardinal(Length(AValue)) then
    begin
      Move(AValue[1], P.value^, Length(AValue));
      Exit;
    end;
    // inna dlugosc: nowy blok w miejscu starego
    FreeMem(AItems[I]);
    GetMem(P, SizeOf(TPropertyItem) + Length(AValue));
    P.id := AId;
    P.length := Length(AValue);
    P.type_ := PropertyTagTypeASCII;
    P.value := PByte(P) + SizeOf(TPropertyItem);
    Move(AValue[1], P.value^, Length(AValue));
    AItems[I] := Pointer(P);
  end;

begin
  // dwukropki w formacie EXIF stałe: FormatDateTime zamienia ':' na separator
  // czasu z ustawień regionalnych, który nie wszędzie jest dwukropkiem
  FS := TFormatSettings.Create;
  FS.TimeSeparator := ':';
  SetAscii($0132, AnsiString(FormatDateTime('yyyy:mm:dd hh:nn:ss', Now, FS)) + #0);
  // ułamki sekundy (0x9290) należą do 0x0132 - stare nie pasują do nowej daty
  SetAscii($9290, '00'#0);
  Ofs := TTimeZone.Local.GetUtcOffset(Now);
  if Ofs.TotalMinutes < 0 then
  begin
    Sign := '-';
    Mins := Round(-Ofs.TotalMinutes);
  end
  else
  begin
    Sign := '+';
    Mins := Round(Ofs.TotalMinutes);
  end;
  OffStr := Format('%s%.2d:%.2d', [Sign, Mins div 60, Mins mod 60]);
  SetAscii($9010, AnsiString(OffStr) + #0);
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

// Plik tymczasowy w folderze APath: '~', 6 cyfr z numeru procesu i AExt, razem
// do 12 znakow. Windows zostawia w kazdym folderze miejsce na nazwe 8.3, wiec
// zapis udaje sie takze przy sciezce bliskiej limitu 259 znakow (dawniej
// koncowki dopisywane do nazwy zdjecia przekraczaly go od 247 znakow).
function TempBeside(const APath, AExt: string): string;
begin
  Result := ExtractFilePath(APath) +
    Format('~%.6x', [GetCurrentProcessId and $FFFFFF]) + AExt;
end;

// Otwarcie pliku zapisanego przed chwila; antywirus i OneDrive potrafia go
// zablokowac na moment, stad ponowienia (jak w MoveOver).
function OpenSaved(const APath: string; AMode: Word): TFileStream;
var
  I: Integer;
begin
  Result := nil;
  for I := 1 to 10 do
  begin
    try
      Result := TFileStream.Create(APath, AMode);
      Break;
    except
      on EFOpenError do
        if (I = 10) or not FileExists(APath) then raise;
    end;
    Sleep(100);
  end;
end;

// Podmiana pliku gotowym plikiem tymczasowym z tego samego folderu. Dane na
// dysk przed podmiana; antywirus i OneDrive potrafia chwile trzymac swiezy
// plik, stad ponowienia. Niepowodzenie = wyjatek, ADst bez zmian.
procedure MoveOver(const ASrc, ADst: string);
var
  I: Integer;
  H: THandle;
  Err: DWORD;
begin
  H := CreateFile(PChar(ASrc), GENERIC_WRITE, FILE_SHARE_READ, nil,
    OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  if H <> INVALID_HANDLE_VALUE then
  begin
    FlushFileBuffers(H);
    CloseHandle(H);
  end;
  for I := 1 to 10 do
  begin
    // ReplaceFile zachowuje date utworzenia i uprawnienia starego pliku
    if FileExists(ADst) and Winapi.Windows.ReplaceFile(PChar(ADst), PChar(ASrc),
       nil, REPLACEFILE_IGNORE_MERGE_ERRORS, nil, nil) then
      Exit;
    if MoveFileEx(PChar(ASrc), PChar(ADst),
       MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
      Exit;
    Err := GetLastError;
    Sleep(100);
  end;
  RaiseLastOSError(Integer(Err));
end;

// Blok EXIF dopisany do pliku WebP zapisanego przez Skia (Skia nie zapisuje
// metadanych). Kontener RIFF wg specyfikacji Google: VP8X z flaga EXIF ($08),
// chunk 'EXIF' za danymi obrazu, bajt dopelnienia przy nieparzystej dlugosci,
// rozmiar RIFF = plik - 8. Prosty WebP (sam VP8 albo VP8L) dostaje VP8X
// z wymiarami z naglowka strumienia; flaga alfa ($10) z bitu alpha_is_used
// VP8L. Nietypowy plik albo blad zapisu - plik bez zmian (obraz zostaje,
// tylko bez EXIF). Zapis przez plik tymczasowy i podmiane.
// AFourCC/AFlag: 'EXIF'/$08 albo 'XMP '/$04 (XMP za EXIF, jak w specyfikacji).
procedure AddTrailingWebPChunk(const APath, AFourCC: string; AFlag: Byte;
  const ATiff: TBytes);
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
  TmpPath := TempBeside(APath, '.tmp');
  try
    FS := OpenSaved(APath, fmOpenRead or fmShareDenyWrite);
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
      if SameFourCC(B, Integer(P), AFourCC) then Exit;
      V := ReadLE32(B, Integer(P) + 4);
      P := P + 8 + V + (V and 1);
    end;
    if P <> Length(B) then Exit;

    W := 0;
    H := 0;
    Flags := AFlag;
    Simple := True;
    if SameFourCC(B, 12, 'VP8X') then
    begin
      if ReadLE32(B, 16) <> 10 then Exit;
      Simple := False;
      B[20] := B[20] or AFlag;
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
      WriteFourCC(Res, AFourCC);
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
    MoveOver(TmpPath, APath);
  except
    if FileExists(TmpPath) then
      System.SysUtils.DeleteFile(TmpPath);
    raise;   // SaveImageFile zostawi stary plik
  end;
end;

procedure AddExifToWebP(const APath: string; const ATiff: TBytes);
begin
  AddTrailingWebPChunk(APath, 'EXIF', $08, ATiff);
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

  function HasTag(const A: TIfdEntries; ATag: Word): Boolean;
  var
    K: Integer;
  begin
    Result := False;
    for K := 0 to High(A) do
      if EntryTag(A[K]) = ATag then
        Exit(True);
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
  TmpPath := TempBeside(APath, '.tmp');
  try
    FS := OpenSaved(APath, fmOpenRead or fmShareDenyWrite);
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
        if (Item.type_ < 1) or (Item.type_ > 10) or
           (cTypeSize[Item.type_] = 0) or (Item.length = 0) or
           (Item.length mod Cardinal(cTypeSize[Item.type_]) <> 0) then
          Continue;
        Tag := Item.id;
        // Plik bez znacznikow od GDI+ (eksport CMYK przez WIC, 2026-12-15):
        // znaczniki EXIF i opisowe IFD0 wprost z AItems, gdy ich w pliku nie ma
        if Tag <= $1F then
        else if ((Tag = $829A) or (Tag = $829D) or ((Tag >= $8822) and (Tag <= $8830)) or
           ((Tag >= $9000) and (Tag <= $A4FF))) and not HasTag(Ex, Tag) then
        else if ((Tag = $010E) or (Tag = $010F) or (Tag = $0110) or (Tag = $0131) or
           (Tag = $0132) or (Tag = $013B) or (Tag = $8298)) and not HasTag(Main, Tag) then
        else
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
        if Tag <= $1F then
          Gps := Gps + [E]
        else if (Tag >= $8000) and (Tag <> $8298) then
          Ex := Ex + [E]
        else
          Main := Main + [E];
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
    MoveOver(TmpPath, APath);
  except
    if FileExists(TmpPath) then
      System.SysUtils.DeleteFile(TmpPath);
    raise;   // SaveImageFile zostawi stary plik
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
  FS := OpenSaved(APath, fmOpenRead or fmShareDenyWrite);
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
  TmpPath := TempBeside(APath, '.tmp');
  try
    ARes.SaveToFile(TmpPath);
    MoveOver(TmpPath, APath);
  except
    if FileExists(TmpPath) then
      System.SysUtils.DeleteFile(TmpPath);
    raise;   // SaveImageFile zostawi stary plik
  end;
end;

// JPEG: gestosc w naglowku JFIF (APP0 zaraz za SOI) - jednostka cale, X i Y
// = ADpi. Brak JFIF - wstawiany za SOI. Blad - plik bez zmian.
procedure SetJpegDpi(const APath: string; ADpi: Integer);
const
  cJfif: array[0..17] of Byte = ($FF, $E0, $00, $10, $4A, $46, $49, $46, $00,
    $01, $01, $01, $00, $00, $00, $00, $00, $00);
var
  B: TBytes;
  H: array[0..17] of Byte;
  Res: TMemoryStream;
begin
  if (ADpi < 1) or (ADpi > $FFFF) then Exit;
  try
    B := ReadWholeFile(APath, 4);
    if (Length(B) = 0) or (B[0] <> $FF) or (B[1] <> $D8) then Exit;
    Res := TMemoryStream.Create;
    try
      if (Length(B) >= 20) and (B[2] = $FF) and (B[3] = $E0) and
         (((B[4] shl 8) or B[5]) >= 16) and (B[6] = Ord('J')) and
         (B[7] = Ord('F')) and (B[8] = Ord('I')) and (B[9] = Ord('F')) and
         (B[10] = 0) then
      begin
        B[13] := 1;
        B[14] := Byte(ADpi shr 8);
        B[15] := Byte(ADpi);
        B[16] := Byte(ADpi shr 8);
        B[17] := Byte(ADpi);
        Res.WriteBuffer(B[0], Length(B));
      end
      else
      begin
        Move(cJfif, H, SizeOf(H));
        H[12] := Byte(ADpi shr 8);
        H[13] := Byte(ADpi);
        H[14] := Byte(ADpi shr 8);
        H[15] := Byte(ADpi);
        Res.WriteBuffer(B[0], 2);
        Res.WriteBuffer(H, SizeOf(H));
        Res.WriteBuffer(B[2], Length(B) - 2);
      end;
      ReplaceFileWith(Res, APath);
    finally
      Res.Free;
    end;
  except
    raise;   // SaveImageFile zostawi stary plik
  end;
end;

// PNG: chunk 'pHYs' (piksele na metr, jednostka 1 = metr). Istniejacy pHYs
// nadpisywany, brak - wstawiany zaraz za IHDR (przed IDAT, jak wymaga PNG).
procedure SetPngDpi(const APath: string; ADpi: Integer);
const
  cPngSig: array[0..7] of Byte = ($89, $50, $4E, $47, $0D, $0A, $1A, $0A);
var
  B: TBytes;
  P, L: Int64;
  Q, PhysAt: Integer;
  C: array[0..20] of Byte;
  Ppm: Cardinal;
  Crc: UInt32;
  Res: TMemoryStream;
begin
  if (ADpi < 1) or (ADpi > 10000) then Exit;
  try
    B := ReadWholeFile(APath, 33 + 12);
    if Length(B) = 0 then Exit;
    if not CompareMem(@B[0], @cPngSig, 8) then Exit;
    if not SameFourCC(B, 12, 'IHDR') or (B[8] or B[9] or B[10] <> 0) or (B[11] <> 13) then
      Exit;
    // chunki: spojna struktura; pHYs do nadpisania
    PhysAt := -1;
    P := 8;
    while True do
    begin
      if P + 12 > Length(B) then Exit;
      Q := Integer(P);
      L := (Int64(B[Q]) shl 24) or (B[Q + 1] shl 16) or (B[Q + 2] shl 8) or B[Q + 3];
      if SameFourCC(B, Q + 4, 'pHYs') and (L = 9) and (P + 21 <= Length(B)) then
        PhysAt := Q;
      if SameFourCC(B, Q + 4, 'IEND') then Break;
      P := P + 12 + L;
    end;

    Ppm := Round(ADpi / 0.0254);
    C[0] := 0; C[1] := 0; C[2] := 0; C[3] := 9;
    C[4] := Ord('p'); C[5] := Ord('H'); C[6] := Ord('Y'); C[7] := Ord('s');
    C[8] := Byte(Ppm shr 24); C[9] := Byte(Ppm shr 16);
    C[10] := Byte(Ppm shr 8); C[11] := Byte(Ppm);
    C[12] := C[8]; C[13] := C[9]; C[14] := C[10]; C[15] := C[11];
    C[16] := 1;
    Crc := System.ZLib.crc32(0, @C[4], 13);
    C[17] := Byte(Crc shr 24);
    C[18] := Byte(Crc shr 16);
    C[19] := Byte(Crc shr 8);
    C[20] := Byte(Crc);
    Res := TMemoryStream.Create;
    try
      if PhysAt >= 0 then
      begin
        Move(C, B[PhysAt], SizeOf(C));
        Res.WriteBuffer(B[0], Length(B));
      end
      else
      begin
        Res.WriteBuffer(B[0], 33);
        Res.WriteBuffer(C, SizeOf(C));
        Res.WriteBuffer(B[33], Length(B) - 33);
      end;
      ReplaceFileWith(Res, APath);
    finally
      Res.Free;
    end;
  except
    raise;   // SaveImageFile zostawi stary plik
  end;
end;

// PNG: chunk 'eXIf' z blokiem TIFF (ten sam co WebP). Istniejacy eXIf
// usuwany, nowy wstawiany przed pierwszym IDAT, zeby dekoder znal metadane
// przed pikselami; CRC liczony z typu i danych. Blad - plik bez zmian.
procedure AddExifToPNG(const APath: string; const ATiff: TBytes);
const
  cSig: array[0..7] of Byte = ($89, $50, $4E, $47, $0D, $0A, $1A, $0A);
var
  B: TBytes;
  P, L: Int64;
  Q: Integer;
  Crc: UInt32;
  Hdr: array[0..7] of Byte;
  Res: TMemoryStream;
  Inserted: Boolean;
begin
  if (Length(ATiff) = 0) or (Length(ATiff) > 16 * 1024 * 1024) then Exit;
  try
    B := ReadWholeFile(APath, 8 + 12 + 13 + 12);
    if Length(B) = 0 then Exit;
    if not CompareMem(@B[0], @cSig, 8) then Exit;
    if not SameFourCC(B, 12, 'IHDR') then Exit;
    Res := TMemoryStream.Create;
    try
      Res.WriteBuffer(B[0], 8);
      P := 8;
      Inserted := False;
      while P + 12 <= Length(B) do
      begin
        Q := Integer(P);
        L := (Int64(B[Q]) shl 24) or (Int64(B[Q + 1]) shl 16) or
          (Int64(B[Q + 2]) shl 8) or Int64(B[Q + 3]);
        if (L < 0) or (P + 12 + L > Length(B)) then Exit;
        if SameFourCC(B, Q + 4, 'eXIf') then
        begin
          // stary chunk pomijany - zostaje jeden, aktualny
        end
        else
        begin
          if (not Inserted) and SameFourCC(B, Q + 4, 'IDAT') then
          begin
            Hdr[0] := Byte(Cardinal(Length(ATiff)) shr 24);
            Hdr[1] := Byte(Cardinal(Length(ATiff)) shr 16);
            Hdr[2] := Byte(Cardinal(Length(ATiff)) shr 8);
            Hdr[3] := Byte(Cardinal(Length(ATiff)));
            Hdr[4] := Ord('e');
            Hdr[5] := Ord('X');
            Hdr[6] := Ord('I');
            Hdr[7] := Ord('f');
            Crc := System.ZLib.crc32(0, @Hdr[4], 4);
            Crc := System.ZLib.crc32(Crc, @ATiff[0], Length(ATiff));
            Res.WriteBuffer(Hdr, 8);
            Res.WriteBuffer(ATiff[0], Length(ATiff));
            Hdr[0] := Byte(Crc shr 24);
            Hdr[1] := Byte(Crc shr 16);
            Hdr[2] := Byte(Crc shr 8);
            Hdr[3] := Byte(Crc);
            Res.WriteBuffer(Hdr, 4);
            Inserted := True;
          end;
          Res.WriteBuffer(B[Q], Integer(12 + L));
        end;
        P := P + 12 + L;
        if SameFourCC(B, Q + 4, 'IEND') then Break;
      end;
      if not Inserted then Exit;
      ReplaceFileWith(Res, APath);
    finally
      Res.Free;
    end;
  except
    raise;   // SaveImageFile zostawi stary plik
  end;
end;

// BMP: piksele na metr w BITMAPINFOHEADER (bajty 38-45), w miejscu.
procedure SetBmpDpi(const APath: string; ADpi: Integer);
var
  FS: TFileStream;
  H: array[0..45] of Byte;
  Ppm: Cardinal;
  V: array[0..7] of Byte;
begin
  if (ADpi < 1) or (ADpi > 10000) then Exit;
  try
    FS := OpenSaved(APath, fmOpenReadWrite or fmShareDenyWrite);
    try
      if FS.Size < SizeOf(H) then Exit;
      FS.ReadBuffer(H, SizeOf(H));
      if (H[0] <> Ord('B')) or (H[1] <> Ord('M')) then Exit;
      if (Cardinal(H[14]) or (Cardinal(H[15]) shl 8) or (Cardinal(H[16]) shl 16) or
          (Cardinal(H[17]) shl 24)) < 40 then
        Exit;   // stary naglowek OS/2 bez pol rozdzielczosci
      Ppm := Round(ADpi / 0.0254);
      V[0] := Byte(Ppm); V[1] := Byte(Ppm shr 8);
      V[2] := Byte(Ppm shr 16); V[3] := Byte(Ppm shr 24);
      Move(V[0], V[4], 4);
      FS.Position := 38;
      FS.WriteBuffer(V, SizeOf(V));
    finally
      FS.Free;
    end;
  except
    raise;   // SaveImageFile zostawi stary plik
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
    raise;   // SaveImageFile zostawi stary plik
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
    raise;   // SaveImageFile zostawi stary plik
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
    raise;   // SaveImageFile zostawi stary plik
  end;
end;

// WebP: chunk 'ICCP' zaraz za VP8X, flaga ICC ($20) w VP8X. Prosty WebP (sam
// VP8 albo VP8L) dostaje VP8X z wymiarami, jak w AddExifToWebP.
// AReplace: wlasny profil zrodla zastepuje ICCP, ktory wpisal koder (Skia daje
// kazdemu WebP profil sRGB); inaczej plik z ICCP zostaje bez zmian.
procedure AddICCToWebP(const APath: string; const AProfile: TBytes;
  AReplace: Boolean);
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
    // chunki: spojna struktura; wlasny ICCP kodera do zastapienia albo koniec
    P := 12;
    while P < Length(B) do
    begin
      if P + 8 > Length(B) then Exit;
      V := ReadLE32(B, Integer(P) + 4);
      if SameFourCC(B, Integer(P), 'ICCP') then
      begin
        if not AReplace or (P + 8 + V + (V and 1) > Length(B)) then Exit;
        Delete(B, Integer(P), 8 + Integer(V + (V and 1)));
        Continue;
      end;
      P := P + 8 + V + (V and 1);
    end;
    if P <> Length(B) then Exit;
    if Length(B) < 30 then Exit;   // po usunieciu ICCP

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
    raise;   // SaveImageFile zostawi stary plik
  end;
end;

// PNG oznaczony jako Display P3 (SDR) czterema bajtami cICP: barwy 12, krzywa
// 13 (sRGB), macierz 0, pelny zakres. cICP ma pierwszenstwo przed iCCP. PQ
// i HLG (HDR) nie sa przeliczane - sam profil barw by nie wystarczyl.
function PngIsDisplayP3(const APath: string): Boolean;
const
  cSig: array[0..7] of Byte = ($89, $50, $4E, $47, $0D, $0A, $1A, $0A);
var
  FS: TFileStream;
  H: array[0..7] of Byte;
  D: array[0..3] of Byte;
  Size: Int64;

  function IsChunk(const AName: AnsiString): Boolean;
  begin
    Result := CompareMem(@H[4], @AName[1], 4);
  end;

begin
  Result := False;
  try
    FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
    try
      if (FS.Read(H, 8) <> 8) or not CompareMem(@H[0], @cSig[0], 8) then Exit;
      while FS.Read(H, 8) = 8 do
      begin
        if IsChunk('IDAT') or IsChunk('IEND') then Exit;
        Size := (Int64(H[0]) shl 24) or (Int64(H[1]) shl 16) or
          (Int64(H[2]) shl 8) or H[3];
        if IsChunk('cICP') then
        begin
          if (Size = 4) and (FS.Read(D, 4) = 4) then
            Result := (D[0] = 12) and (D[1] = 13) and (D[2] = 0) and (D[3] = 1);
          Exit;
        end;
        FS.Seek(Size + 4, soCurrent);   // tresc i suma kontrolna
      end;
    finally
      FS.Free;
    end;
  except
    Result := False;   // nieczytelny plik - bez przeliczania
  end;
end;

// Profil ICC osadzony w pliku (WIC); nil = brak albo nieczytelny.
// PNG z cICP Display P3: profil zbudowany w kodzie.
function ReadSourceProfile(const APath: string): TBytes;

  function Read: TBytes;
  var
    Factory: IWICImagingFactory;
    Decoder: IWICBitmapDecoder;
    Frame: IWICBitmapFrameDecode;
    Ctx: IWICColorContext;
    CtxType: WICColorContextType;
    Count, Size: UINT;
  begin
    Result := nil;
    // RAW: kodek oddaje obraz gotowy; profil miniatury z DNG go nie dotyczy
    if IsRawFile(APath) then Exit;
    if Failed(CoCreateInstance(CLSID_WICImagingFactory, nil,
      CLSCTX_INPROC_SERVER, IID_IWICImagingFactory, Factory)) then Exit;
    if Failed(Factory.CreateDecoderFromFilename(PWideChar(APath), GUID_NULL,
      GENERIC_READ, WICDecodeMetadataCacheOnDemand, Decoder)) then Exit;
    if Failed(Decoder.GetFrame(0, Frame)) then Exit;
    if IsJxlFile(APath) then
    begin
      Result := JxlProfile(Factory, Frame);
      if Result <> nil then Exit;
    end;
    if Failed(Factory.CreateColorContext(Ctx)) then Exit;
    Count := 0;
    if Failed(Frame.GetColorContexts(1, @Ctx, Count)) or (Count = 0) then Exit;
    if Failed(Ctx.GetType(CtxType)) or (CtxType <> WICColorContextProfile) then Exit;
    Size := 0;
    if Failed(Ctx.GetProfileBytes(0, nil, Size)) or (Size = 0) then Exit;
    SetLength(Result, Size);
    if Failed(Ctx.GetProfileBytes(Size, @Result[0], Size)) then
      Result := nil;
  end;

begin
  Result := nil;
  if (APath <> '') and FileExists(APath) then
  begin
    if PngIsDisplayP3(APath) then
      Result := BuildRGBSpaceProfile(rsDisplayP3);
    if Length(Result) = 0 then
      Result := Read;
  end;
end;

// Nazwa profilu ICC z tagu 'desc': v2 - textDescriptionType (ASCII), v4 -
// multiLocalizedUnicodeType (pierwszy wpis, UTF-16BE). '' - brak/nieczytelny.
function ProfileDescription(const P: TBytes): string;
var
  N, I, Off, Sz, L, K: Integer;

  function U32(AOfs: Integer): Integer;
  begin
    Result := Integer((Cardinal(P[AOfs]) shl 24) or (Cardinal(P[AOfs + 1]) shl 16) or
      (Cardinal(P[AOfs + 2]) shl 8) or P[AOfs + 3]);
  end;

  function Sig(AOfs: Integer; const S: AnsiString): Boolean;
  begin
    Result := (P[AOfs] = Ord(S[1])) and (P[AOfs + 1] = Ord(S[2])) and
      (P[AOfs + 2] = Ord(S[3])) and (P[AOfs + 3] = Ord(S[4]));
  end;

begin
  Result := '';
  if Length(P) < 132 then Exit;
  N := U32(128);
  if (N <= 0) or (N > 1000) or (132 + N * 12 > Length(P)) then Exit;
  for I := 0 to N - 1 do
  begin
    if not Sig(132 + I * 12, 'desc') then Continue;
    Off := U32(132 + I * 12 + 4);
    Sz := U32(132 + I * 12 + 8);
    if (Off < 0) or (Sz < 12) or (Off + Sz > Length(P)) then Exit;
    if Sig(Off, 'desc') then
    begin
      L := U32(Off + 8);
      if (L <= 0) or (L > Sz - 12) then Exit;
      for K := 0 to L - 1 do
      begin
        if P[Off + 12 + K] = 0 then Break;
        Result := Result + Char(P[Off + 12 + K]);
      end;
    end
    else if Sig(Off, 'mluc') and (Sz >= 28) and (U32(Off + 8) > 0) then
    begin
      L := U32(Off + 20);
      K := U32(Off + 24);
      if (L <= 0) or (K < 0) or (K + L > Sz) then Exit;
      K := Off + K;
      while L >= 2 do
      begin
        Result := Result + Char((P[K] shl 8) or P[K + 1]);
        Inc(K, 2);
        Dec(L, 2);
      end;
    end;
    Result := Trim(Result);
    Exit;
  end;
end;

// Kompresja z naglowka pliku (pierwsze 64 KB; TIFF - katalog glowny).
procedure ReadCompression(const APath, AFormat: string; var AInfo: TFileImageInfo);
var
  FS: TFileStream;
  B: TBytes;
  N, P, L, Cnt, I, Tag, V: Integer;
  LE: Boolean;

  function W16(AOfs: Integer): Integer;
  begin
    if LE then Result := B[AOfs] or (B[AOfs + 1] shl 8)
    else Result := (B[AOfs] shl 8) or B[AOfs + 1];
  end;

  function W32(AOfs: Integer): Integer;
  begin
    if LE then
      Result := Integer(Cardinal(B[AOfs]) or (Cardinal(B[AOfs + 1]) shl 8) or
        (Cardinal(B[AOfs + 2]) shl 16) or (Cardinal(B[AOfs + 3]) shl 24))
    else
      Result := Integer((Cardinal(B[AOfs]) shl 24) or (Cardinal(B[AOfs + 1]) shl 16) or
        (Cardinal(B[AOfs + 2]) shl 8) or B[AOfs + 3]);
  end;

  procedure SetComp(const AName: string; ALossy: Boolean);
  begin
    AInfo.CompName := AName;
    AInfo.CompLossy := ALossy;
  end;

begin
  if AFormat = 'PNG' then SetComp('Deflate', False)
  else if AFormat = 'GIF' then SetComp('LZW', False)
  else if AFormat = 'HEIC' then SetComp('HEVC', True)
  else if AFormat = 'AVIF' then SetComp('AV1', True);
  if AInfo.CompName <> '' then Exit;
  N := 0;
  try
    FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
    try
      SetLength(B, Integer(Min(Int64(65536), FS.Size)));
      if Length(B) > 0 then
        N := FS.Read(B[0], Length(B));
    finally
      FS.Free;
    end;
  except
    Exit;
  end;
  LE := True;
  if (AFormat = 'JPEG') and (N > 4) then
  begin
    // znacznik SOF: C0/C1 - podstawowy, C2 - progresywny, C3 - bezstratny
    P := 2;
    while P + 4 <= N do
    begin
      if B[P] <> $FF then Exit;
      V := B[P + 1];
      if V in [$C0, $C1, $C2, $C3] then
      begin
        SetComp('JPEG', V <> $C3);
        AInfo.CompProgressive := V = $C2;
        Exit;
      end;
      if (V = $D9) or (V = $DA) then Exit;
      LE := False;
      L := W16(P + 2);
      Inc(P, 2 + L);
    end;
  end
  else if (AFormat = 'TIFF') and (N >= 8) then
  begin
    LE := B[0] = Ord('I');
    P := W32(4);
    if (P < 8) or (P + 2 > N) then Exit;
    Cnt := W16(P);
    for I := 0 to Cnt - 1 do
    begin
      if P + 2 + I * 12 + 12 > N then Exit;
      Tag := W16(P + 2 + I * 12);
      if Tag <> 259 then Continue;
      V := W16(P + 2 + I * 12 + 8);
      case V of
        1: SetComp('none', False);
        2: SetComp('CCITT RLE', False);
        3: SetComp('CCITT G3', False);
        4: SetComp('CCITT G4', False);
        5: SetComp('LZW', False);
        6, 7: SetComp('JPEG', True);
        8, 32946: SetComp('ZIP', False);
        32773: SetComp('PackBits', False);
      end;
      Exit;
    end;
    SetComp('none', False);   // brak znacznika = bez kompresji (TIFF 6.0)
  end
  else if (AFormat = 'BMP') and (N >= 34) then
  begin
    case W32(30) of
      0, 3, 6: SetComp('none', False);
      1: SetComp('RLE8', False);
      2: SetComp('RLE4', False);
      4: SetComp('JPEG', True);
      5: SetComp('PNG', False);
    end;
  end
  else if (AFormat = 'WEBP') and (N >= 16) then
  begin
    // pierwszy chunk obrazu: 'VP8 ' stratny, 'VP8L' bezstratny (VP8X - dalej)
    P := 12;
    while P + 8 <= N do
    begin
      if (B[P] = Ord('V')) and (B[P + 1] = Ord('P')) and (B[P + 2] = Ord('8')) then
      begin
        if B[P + 3] = Ord('L') then SetComp('VP8L', False)
        else if B[P + 3] = Ord(' ') then SetComp('VP8', True)
        else
        begin
          Inc(P, 8 + W32(P + 4) + (W32(P + 4) and 1));
          Continue;
        end;
        Exit;
      end;
      L := W32(P + 4);
      if L < 0 then Exit;
      Inc(P, 8 + L + (L and 1));
    end;
  end;
end;

function ReadFileImageInfo(const APath: string; out AInfo: TFileImageInfo): Boolean;
var
  Factory: IWICImagingFactory;
  Decoder: IWICBitmapDecoder;
  Frame: IWICBitmapFrameDecode;
  CompInfo: IWICComponentInfo;
  PixInfo: IWICPixelFormatInfo;
  PixInfo2: IWICPixelFormatInfo2;
  Pal: IWICPalette;
  Container: TGUID;
  Fmt: WICPixelFormatGUID;
  Bpp, Ch, PalCount: UINT;
  Alpha: BOOL;
  Ext: string;
  Prof: TBytes;
  PcHdr: TPcdPcxHeader;
  PictHdr: TPictHeader;
  OwnHdr: TFormatDetails;
  LExt: string;
begin
  Result := False;
  AInfo := Default(TFileImageInfo);
  Ext := UpperCase(Copy(ContentExt(APath), 2, MaxInt));
  if Ext = 'JPG' then Ext := 'JPEG'
  else if Ext = 'TIF' then Ext := 'TIFF'
  else if Ext = 'HEIF' then Ext := 'HEIC'
  else if Ext = 'JXL' then Ext := 'JPEG XL';
  AInfo.FormatName := Ext;
  if (APath = '') or not FileExists(APath) then Exit;
  // RAW: sama nazwa; WIC opisalby obraz wywolany, a DNG jako miniature
  if IsRawFile(APath) then
  begin
    AInfo.FormatName := 'RAW (' + Ext + ')';
    Exit;
  end;
  // PCX i Photo CD: WIC ich nie zna - z naglowka (uPcdPcx), bez profilu ICC
  if ReadPcdPcxHeader(APath, PcHdr) then
  begin
    AInfo.BitDepth := PcHdr.BitDepth;
    if PcHdr.IsPcd then
    begin
      AInfo.FormatName := 'Kodak Photo CD';
      AInfo.Mode := fcmPhotoYCC;
      // 768x512 bez kompresji; wieksze obrazy: roznice w kodzie Huffmana,
      // zaokraglane przez koder, wiec stratnie
      if PcHdr.Huffman then
      begin
        AInfo.CompName := 'Huffman';
        AInfo.CompLossy := True;
      end
      else
        AInfo.CompName := 'none';
    end
    else
    begin
      AInfo.FormatName := 'PCX';
      if PcHdr.Gray then
        AInfo.Mode := fcmGray
      else if PcHdr.Colors > 0 then
      begin
        AInfo.Mode := fcmPalette;
        AInfo.PaletteColors := PcHdr.Colors;
      end
      else
        AInfo.Mode := fcmRGB;
      if PcHdr.RLE then
        AInfo.CompName := 'RLE'
      else
        AInfo.CompName := 'none';
      AInfo.Dpi := PcHdr.Dpi;
    end;
    Exit;
  end;
  LExt := ContentExt(APath);
  // PICT z Macintosha (uPict)
  if LExt = '.pict' then
  begin
    AInfo.FormatName := 'PICT';
    if ReadPictHeader(APath, PictHdr) then
    begin
      AInfo.BitDepth := PictHdr.BitDepth;
      if PictHdr.Gray then
        AInfo.Mode := fcmGray
      else if PictHdr.Colors > 0 then
      begin
        AInfo.Mode := fcmPalette;
        AInfo.PaletteColors := PictHdr.Colors;
      end
      else
        AInfo.Mode := fcmRGB;
      if PictHdr.Jpeg then
      begin
        AInfo.CompName := 'JPEG';
        AInfo.CompLossy := True;
      end
      else if PictHdr.PackBits then
        AInfo.CompName := 'PackBits'
      else
        AInfo.CompName := 'none';
      AInfo.Dpi := PictHdr.Dpi;
    end;
    Exit;
  end;
  // TGA, IFF ILBM i retro: WIC ich nie zna - tryb kolorow, glebia i kompresja
  // z naglowka (uFormatDetails)
  if (LExt = '.tga') or (LExt = '.iff') or (LExt = '.ilbm') or (LExt = '.lbm') or
     (LExt = '.scr') or (LExt = '.koa') or IsDegasExt(LExt) or (LExt = '.neo') or
     (LExt = '.pntg') then
  begin
    OwnHdr := ReadFormatDetails(APath);
    if OwnHdr.Container = 'IFF' then
      AInfo.FormatName := 'IFF ILBM'
    else if LExt = '.pntg' then
      AInfo.FormatName := 'MacPaint';
    case OwnHdr.HdrMode of
      fdmRGB: AInfo.Mode := fcmRGB;
      fdmRGBA: AInfo.Mode := fcmRGBA;
      fdmGray: AInfo.Mode := fcmGray;
      fdmPalette:
        begin
          AInfo.Mode := fcmPalette;
          AInfo.PaletteColors := OwnHdr.HdrColors;
        end;
    end;
    AInfo.BitDepth := OwnHdr.HdrBitDepth;
    AInfo.CompName := OwnHdr.HdrComp;
    Exit;
  end;
  if Succeeded(CoCreateInstance(CLSID_WICImagingFactory, nil,
       CLSCTX_INPROC_SERVER, IID_IWICImagingFactory, Factory)) and
     Succeeded(Factory.CreateDecoderFromFilename(PWideChar(APath), GUID_NULL,
       GENERIC_READ, WICDecodeMetadataCacheOnDemand, Decoder)) and
     Succeeded(Decoder.GetFrame(0, Frame)) then
  begin
    Result := True;
    if Succeeded(Decoder.GetContainerFormat(Container)) then
    begin
      if IsEqualGUID(Container, GUID_ContainerFormatJpeg) then AInfo.FormatName := 'JPEG'
      else if IsEqualGUID(Container, GUID_ContainerFormatPng) then AInfo.FormatName := 'PNG'
      else if IsEqualGUID(Container, GUID_ContainerFormatBmp) then AInfo.FormatName := 'BMP'
      else if IsEqualGUID(Container, GUID_ContainerFormatGif) then AInfo.FormatName := 'GIF'
      else if IsEqualGUID(Container, GUID_ContainerFormatTiff) then AInfo.FormatName := 'TIFF';
    end;
    if Succeeded(Frame.GetPixelFormat(Fmt)) and
       Succeeded(Factory.CreateComponentInfo(Fmt, CompInfo)) and
       Supports(CompInfo, IWICPixelFormatInfo, PixInfo) then
    begin
      Bpp := 0;
      Ch := 0;
      PixInfo.GetBitsPerPixel(Bpp);
      PixInfo.GetChannelCount(Ch);
      Alpha := False;
      if Supports(CompInfo, IWICPixelFormatInfo2, PixInfo2) then
        PixInfo2.SupportsTransparency(Alpha);
      AInfo.BitDepth := Integer(Bpp);
      if IsEqualGUID(Fmt, GUID_WICPixelFormat1bppIndexed) or
         IsEqualGUID(Fmt, GUID_WICPixelFormat2bppIndexed) or
         IsEqualGUID(Fmt, GUID_WICPixelFormat4bppIndexed) or
         IsEqualGUID(Fmt, GUID_WICPixelFormat8bppIndexed) then
      begin
        AInfo.Mode := fcmPalette;
        AInfo.PaletteColors := 1 shl Bpp;
        PalCount := 0;
        if Succeeded(Factory.CreatePalette(Pal)) and
           Succeeded(Frame.CopyPalette(Pal)) and
           Succeeded(Pal.GetColorCount(PalCount)) and (PalCount > 0) then
          AInfo.PaletteColors := Integer(PalCount);
      end
      else if IsEqualGUID(Fmt, GUID_WICPixelFormat32bppCMYK) or
         IsEqualGUID(Fmt, GUID_WICPixelFormat64bppCMYK) or
         IsEqualGUID(Fmt, GUID_WICPixelFormat40bppCMYKAlpha) or
         IsEqualGUID(Fmt, GUID_WICPixelFormat80bppCMYKAlpha) then
        AInfo.Mode := fcmCMYK
      else if Ch = 1 then
        AInfo.Mode := fcmGray
      else if Alpha and (Ch >= 4) then
        AInfo.Mode := fcmRGBA
      else if Ch >= 3 then
      begin
        AInfo.Mode := fcmRGB;
        // 32bppBGR (np. kodek HEIF): czwarty bajt to wypelnienie
        if (Bpp = 32) and (Ch = 3) then
          AInfo.BitDepth := 24
        // to samo w JPEG XL powyzej 8 bitow na kanal (64bppRGBHalf)
        else if (Bpp = 64) and (Ch = 3) then
          AInfo.BitDepth := 48;
      end;
    end;
  end;
  Prof := ReadSourceProfile(APath);
  if Length(Prof) >= 20 then
  begin
    AInfo.ProfileName := ProfileDescription(Prof);
    AInfo.ProfileSpace := Trim(string(AnsiChar(Prof[16]) + AnsiChar(Prof[17]) +
      AnsiChar(Prof[18]) + AnsiChar(Prof[19])));
    if AInfo.ProfileName = '' then
      AInfo.ProfileName := AInfo.ProfileSpace;
  end;
  ReadCompression(APath, AInfo.FormatName, AInfo);
end;

// PNG: chunk 'iCCP' (nazwa, kompresja zlib) zaraz za IHDR.
procedure AddICCToPNG(const APath: string; const AProfile: TBytes);
const
  cPngSig: array[0..7] of Byte = ($89, $50, $4E, $47, $0D, $0A, $1A, $0A);
  cHead: array[0..8] of Byte = (Ord('i'), Ord('C'), Ord('C'), Ord('P'),
    Ord('I'), Ord('C'), Ord('C'), 0, 0);   // typ, nazwa "ICC", metoda 0
var
  B, Chunk: TBytes;
  L, Crc: UInt32;
  Len: array[0..3] of Byte;
  Data, Res: TMemoryStream;
  Z: TZCompressionStream;
begin
  if Length(AProfile) = 0 then Exit;
  B := ReadWholeFile(APath, 33 + 12);
  if Length(B) = 0 then Exit;
  if not CompareMem(@B[0], @cPngSig, 8) or not SameFourCC(B, 12, 'IHDR') then Exit;
  Data := TMemoryStream.Create;
  try
    Data.WriteBuffer(cHead, SizeOf(cHead));
    Z := TZCompressionStream.Create(Data, zcDefault, 15);
    try
      Z.WriteBuffer(AProfile[0], Length(AProfile));
    finally
      Z.Free;
    end;
    SetLength(Chunk, Data.Size);
    Move(Data.Memory^, Chunk[0], Data.Size);
  finally
    Data.Free;
  end;
  Res := TMemoryStream.Create;
  try
    Res.WriteBuffer(B[0], 33);
    L := Length(Chunk) - 4;   // bez typu chunku
    Len[0] := Byte(L shr 24); Len[1] := Byte(L shr 16);
    Len[2] := Byte(L shr 8); Len[3] := Byte(L);
    Res.WriteBuffer(Len, 4);
    Res.WriteBuffer(Chunk[0], Length(Chunk));
    Crc := System.ZLib.crc32(0, @Chunk[0], Length(Chunk));
    Len[0] := Byte(Crc shr 24); Len[1] := Byte(Crc shr 16);
    Len[2] := Byte(Crc shr 8); Len[3] := Byte(Crc);
    Res.WriteBuffer(Len, 4);
    Res.WriteBuffer(B[33], Length(B) - 33);
    ReplaceFileWith(Res, APath);
  finally
    Res.Free;
  end;
end;

// --- XMP i IPTC przy zapisie (BR-17) -----------------------------------------
// Bloki przenoszone z pliku zrodlowego bez zmian tresci: XMP (pakiet RDF/XML)
// do JPEG, PNG, TIFF i WebP, IPTC-IIM do JPEG i TIFF (PNG i WebP nie maja na
// IPTC przyjetego miejsca). Zrodlo: JPEG (APP1, APP13), PNG (iTXt), TIFF
// (znaczniki 700, 33723, 34377), WebP ('XMP '), HEIC/AVIF (element 'mime').
// Blad odczytu bloku ze zrodla = brak bloku, obraz zapisuje sie dalej. Blad
// dopisywania do gotowego pliku = wyjatek: komunikat, a stary plik zostaje.

const
  cMaxXmpIptc = 4 * 1024 * 1024;
  cXmpSig: AnsiString = 'http://ns.adobe.com/xap/1.0/'#0;
  cPsSig: AnsiString = 'Photoshop 3.0'#0;
  cXmpKey: AnsiString = 'XML:com.adobe.xmp'#0;

function AnsiBytes(const S: AnsiString): TBytes;
begin
  SetLength(Result, Length(S));
  if Length(S) > 0 then
    Move(S[1], Result[0], Length(S));
end;

// Zasob 8BIM 0x0404 (IPTC-NAA) z bloku zasobow Photoshopa (APP13 JPEG albo
// znacznik TIFF 34377): '8BIM', numer BE16, nazwa Pascal dopelniona do
// parzystej dlugosci, rozmiar BE32, dane dopelnione do parzystej.
function PsIptcResource(const B: TBytes; AFrom, ATo: Integer): TBytes;
var
  P: Integer;
  Id: Word;
  Sz: Cardinal;
begin
  Result := nil;
  P := AFrom;
  while P + 12 <= ATo do
  begin
    if not SameFourCC(B, P, '8BIM') then Exit;
    Id := (B[P + 4] shl 8) or B[P + 5];
    P := P + 6 + ((B[P + 6] + 2) and not 1);
    if P + 4 > ATo then Exit;
    Sz := (Cardinal(B[P]) shl 24) or (Cardinal(B[P + 1]) shl 16) or
      (Cardinal(B[P + 2]) shl 8) or Cardinal(B[P + 3]);
    Inc(P, 4);
    if Int64(P) + Sz > ATo then Exit;
    if (Id = $0404) and (Sz > 0) then
      Exit(Copy(B, P, Integer(Sz)));
    P := P + Integer(Sz) + Integer(Sz and 1);
  end;
end;

// XMP i IPTC z pliku zrodlowego (rozpoznanie po sygnaturze, nie po
// rozszerzeniu). Brak bloku albo blad - nil.
procedure ReadXmpIptc(const ASrc: string; out AXmp, AIptc: TBytes);
var
  FS: TStream;
  Len: Int64;
  H: array[0..15] of Byte;
  IsHeif: Boolean;

  function ReadAt(APos, ALen: Int64): TBytes;
  begin
    if (APos < 0) or (ALen < 0) or (ALen > cMaxXmpIptc) or (APos + ALen > Len) then
      Abort;
    SetLength(Result, ALen);
    if ALen > 0 then
    begin
      FS.Position := APos;
      FS.ReadBuffer(Result[0], ALen);
    end;
  end;

  function Inflate(const D: TBytes): TBytes;
  var
    Src, Dst: TBytesStream;
    Z: TZDecompressionStream;
    Buf: array[0..16383] of Byte;
    N: Integer;
  begin
    Src := TBytesStream.Create(D);
    Dst := TBytesStream.Create;
    try
      Z := TZDecompressionStream.Create(Src);
      try
        repeat
          N := Z.Read(Buf, SizeOf(Buf));
          if N > 0 then
            Dst.WriteBuffer(Buf, N);
          if Dst.Size > cMaxXmpIptc then
            Abort;
        until N <= 0;
      finally
        Z.Free;
      end;
      Result := Copy(Dst.Bytes, 0, Dst.Size);
    finally
      Dst.Free;
      Src.Free;
    end;
  end;

  // segmenty do SOS: APP1 z XMP, APP13 z zasobami Photoshopa
  procedure FromJpeg;
  var
    P: Int64;
    M: Byte;
    L: Integer;
    S: TBytes;
  begin
    P := 2;
    while P + 4 <= Len do
    begin
      S := ReadAt(P, 4);
      if S[0] <> $FF then Exit;
      M := S[1];
      if M = $FF then
      begin
        Inc(P);   // bajt wypelnienia
        Continue;
      end;
      if (M = $DA) or (M = $D9) then Exit;
      if (M = $01) or ((M >= $D0) and (M <= $D7)) then
      begin
        Inc(P, 2);
        Continue;
      end;
      L := (S[2] shl 8) or S[3];
      if L < 2 then Exit;
      if (M = $E1) and (AXmp = nil) and (L > 2 + Length(cXmpSig)) then
      begin
        S := ReadAt(P + 4, L - 2);
        if CompareMem(@S[0], PAnsiChar(cXmpSig), Length(cXmpSig)) then
          AXmp := Copy(S, Length(cXmpSig), Length(S) - Length(cXmpSig));
      end
      else if (M = $ED) and (AIptc = nil) and (L > 2 + Length(cPsSig)) then
      begin
        S := ReadAt(P + 4, L - 2);
        if CompareMem(@S[0], PAnsiChar(cPsSig), Length(cPsSig)) then
          AIptc := PsIptcResource(S, Length(cPsSig), Length(S));
      end;
      P := P + 2 + L;
    end;
  end;

  // chunk iTXt 'XML:com.adobe.xmp': slowo kluczowe, flaga kompresji, metoda,
  // jezyk i przetlumaczone slowo kluczowe (zakonczone zerem), tekst
  procedure FromPng;
  var
    P, L: Int64;
    S, D: TBytes;
    Q, K: Integer;
    Comp: Byte;
  begin
    P := 8;
    while P + 12 <= Len do
    begin
      S := ReadAt(P, 8);
      L := (Int64(S[0]) shl 24) or (Int64(S[1]) shl 16) or (Int64(S[2]) shl 8) or S[3];
      if P + 12 + L > Len then Exit;
      if SameFourCC(S, 4, 'IEND') then Exit;
      if SameFourCC(S, 4, 'iTXt') and (L > Length(cXmpKey) + 4) and (L <= cMaxXmpIptc) then
      begin
        D := ReadAt(P + 8, L);
        if CompareMem(@D[0], PAnsiChar(cXmpKey), Length(cXmpKey)) then
        begin
          Q := Length(cXmpKey);
          Comp := D[Q];
          Inc(Q, 2);
          for K := 1 to 2 do
          begin
            while (Q < Length(D)) and (D[Q] <> 0) do
              Inc(Q);
            Inc(Q);
          end;
          if Q > Length(D) then Exit;
          D := Copy(D, Q, Length(D) - Q);
          if Comp <> 0 then
            D := Inflate(D);
          AXmp := D;
          Exit;
        end;
      end;
      P := P + 12 + L;
    end;
  end;

  // IFD0: 700 (XMP), 33723 (IPTC), 34377 (zasoby Photoshopa - IPTC zapasowo)
  procedure FromTiff;
  var
    S, D, Ps: TBytes;
    LE: Boolean;
    N, I, Q: Integer;
    Tag, Typ: Cardinal;
    Cnt: Cardinal;
    Sz: Int64;

    function W16(P: Integer): Cardinal;
    begin
      if LE then
        Result := S[P] or (Cardinal(S[P + 1]) shl 8)
      else
        Result := (Cardinal(S[P]) shl 8) or S[P + 1];
    end;

    function W32(P: Integer): Cardinal;
    begin
      if LE then
        Result := W16(P) or (W16(P + 2) shl 16)
      else
        Result := (W16(P) shl 16) or W16(P + 2);
    end;

  begin
    Ps := nil;
    S := ReadAt(0, 8);
    LE := S[0] = $49;
    Q := Integer(W32(4));
    S := ReadAt(Q, 2);
    N := W16(0);
    S := ReadAt(Q + 2, 12 * N);
    for I := 0 to N - 1 do
    begin
      Tag := W16(12 * I);
      if (Tag <> 700) and (Tag <> 33723) and (Tag <> 34377) then Continue;
      Typ := W16(12 * I + 2);
      Cnt := W32(12 * I + 4);
      case Typ of
        1, 2, 6, 7: Sz := Cnt;
        3, 8: Sz := 2 * Int64(Cnt);
        4, 9, 13: Sz := 4 * Int64(Cnt);
      else
        Continue;
      end;
      if Sz <= 4 then
        D := Copy(S, 12 * I + 8, Integer(Sz))
      else
      begin
        // uszkodzony wpis (np. XMP) nie zabiera pozostalych (np. IPTC)
        try
          D := ReadAt(W32(12 * I + 8), Sz);
        except
          Continue;
        end;
      end;
      case Tag of
        700: AXmp := D;
        33723: AIptc := D;
      else
        Ps := D;
      end;
    end;
    if (AIptc = nil) and (Ps <> nil) then
      AIptc := PsIptcResource(Ps, 0, Length(Ps));
  end;

  // chunk 'XMP ' w kontenerze RIFF
  procedure FromWebP;
  var
    P: Int64;
    S: TBytes;
    Sz: Cardinal;
  begin
    P := 12;
    while P + 8 <= Len do
    begin
      S := ReadAt(P, 8);
      Sz := ReadLE32(S, 4);
      if SameFourCC(S, 0, 'XMP ') then
      begin
        AXmp := ReadAt(P + 8, Sz);
        Exit;
      end;
      P := P + 8 + Sz + (Sz and 1);
    end;
  end;

begin
  AXmp := nil;
  AIptc := nil;
  if (ASrc = '') or not FileExists(ASrc) then Exit;
  IsHeif := False;
  try
    // JPEG XL: XMP przepisany do malego JPEG w pamieci, dalej jak JPEG
    if IsJxlFile(ASrc) then
      FS := JxlMetaJpeg(ASrc, True)
    else
      FS := TFileStream.Create(ASrc, fmOpenRead or fmShareDenyWrite);
    if FS = nil then Exit;
    try
      Len := FS.Size;
      if Len < 16 then Exit;
      FS.ReadBuffer(H, 16);
      if (H[0] = $FF) and (H[1] = $D8) then
        FromJpeg
      else if (H[0] = $89) and (H[1] = $50) and (H[2] = $4E) and (H[3] = $47) then
        FromPng
      else if ((H[0] = $49) and (H[1] = $49) and (H[2] = $2A) and (H[3] = 0)) or
              ((H[0] = $4D) and (H[1] = $4D) and (H[2] = 0) and (H[3] = $2A)) then
        FromTiff
      else if (H[0] = Ord('R')) and (H[1] = Ord('I')) and (H[2] = Ord('F')) and
              (H[3] = Ord('F')) and (H[8] = Ord('W')) and (H[9] = Ord('E')) and
              (H[10] = Ord('B')) and (H[11] = Ord('P')) then
        FromWebP
      else if (H[4] = Ord('f')) and (H[5] = Ord('t')) and (H[6] = Ord('y')) and
              (H[7] = Ord('p')) then
        IsHeif := True;
    finally
      FS.Free;
    end;
    if IsHeif then
      AXmp := HeicItemData(ASrc, True);
  except
    // nieczytelny blok - zostaje to, co odczytano wczesniej
  end;
end;

// Z XMP usuwane: tiff:Orientation (piksele sa juz obrocone - przegladarka
// obrocilaby drugi raz), wymiary obrazu (zmieniaja sie przy edycji), a przy
// opcji bez GPS - wlasciwosci o nazwie od GPS w kazdej przestrzeni nazw
// (exif:GPSLatitude, drone-dji:GpsLatitude). Zawsze usuwany opis zalacznikow
// (mapa HDR, mapa glebi, film, spis Container:Directory): zapis ich nie przenosi,
// a plik nie moze o nich mowic. Zawsze usuwana miniatura (xmp:Thumbnails,
// dawniej xap:Thumbnails): pokazuje obraz sprzed edycji, takze zamalowane
// miejsca. Atrybuty i elementy. Praca na
// bajtach, reszta tresci bez zmian, wiec blednie zakodowany znak w opisie nie
// przeszkadza. XMP w UTF-16 (rzadkie) albo o zepsutej budowie: przy opcji bez
// GPS pomijany w calosci (lokalizacja nie moze zostac), inaczej bez zmian.
function CleanXmp(const AXmp: TBytes; AStripGPS: Boolean): TBytes;
var
  N, CopyFrom, DstLen: Integer;
  Dst: TBytes;
  GonePrefixes, CameraPrefixes, XmpPrefixes: AnsiString;   // '|a|b|'

  function NameByte(P: Integer): Boolean;
  begin
    Result := (P < N) and (AXmp[P] > 32) and
      not (AXmp[P] in [Ord('/'), Ord('<'), Ord('>'), Ord('='), Ord('"'), Ord('''')]);
  end;

  function IsAt(P: Integer; const AText: AnsiString): Boolean;
  var
    K: Integer;
  begin
    Result := P + Length(AText) <= N;
    if not Result then Exit;
    for K := 1 to Length(AText) do
      if AXmp[P + K - 1] <> Ord(AText[K]) then
        Exit(False);
  end;

  // pozycja za AText szukanym od P; -1 = brak
  function After(P: Integer; const AText: AnsiString): Integer;
  begin
    while P < N do
    begin
      if IsAt(P, AText) then
        Exit(P + Length(AText));
      Inc(P);
    end;
    Result := -1;
  end;

  procedure SkipSpace(var P: Integer);
  begin
    while (P < N) and (AXmp[P] <= 32) do
      Inc(P);
  end;

  function NameAt(A, B: Integer): AnsiString;
  begin
    SetLength(Result, B - A);
    if B > A then
      Move(AXmp[A], Result[1], B - A);
  end;

  // Skroty przestrzeni nazw zalacznikow - po adresie, bo skrot moze byc dowolny
  procedure ReadPrefixes;
  var
    P, Q: Integer;
    Prefix: AnsiString;

    function IsUri(const AUri: AnsiString): Boolean;
    begin
      Result := IsAt(P, AUri + '"') or IsAt(P, AUri + '''');
    end;

  begin
    GonePrefixes := '|';
    CameraPrefixes := '|';
    XmpPrefixes := '|';
    P := After(0, 'xmlns:');
    while P >= 0 do
    begin
      Q := P;
      while NameByte(Q) do
        Inc(Q);
      Prefix := NameAt(P, Q);
      P := Q;
      SkipSpace(P);
      if IsAt(P, '=') then
      begin
        Inc(P);
        SkipSpace(P);
        Inc(P);   // cudzyslow
        if IsUri('http://ns.adobe.com/hdr-gain-map/1.0/') or
           IsUri('http://ns.apple.com/HDRGainMap/1.0/') or
           IsUri('http://ns.google.com/photos/1.0/container/') or
           IsUri('http://ns.google.com/photos/1.0/depthmap/') or
           IsUri('http://ns.google.com/photos/1.0/image/') or
           IsUri('http://ns.adobe.com/xap/1.0/g/img/') then
          GonePrefixes := GonePrefixes + Prefix + '|'
        else if IsUri('http://ns.google.com/photos/1.0/camera/') then
          CameraPrefixes := CameraPrefixes + Prefix + '|'
        else if IsUri('http://ns.adobe.com/xap/1.0/') then
          XmpPrefixes := XmpPrefixes + Prefix + '|';
      end;
      P := After(P, 'xmlns:');
    end;
  end;

  function IsDropped(const AName: AnsiString): Boolean;
  var
    K: Integer;
    Prefix: AnsiString;
  begin
    Result := (AName = 'tiff:Orientation') or (AName = 'tiff:ImageWidth') or
      (AName = 'tiff:ImageLength') or (AName = 'exif:PixelXDimension') or
      (AName = 'exif:PixelYDimension');
    if Result then Exit;
    K := Pos(AnsiString(':'), AName);
    if K > 1 then
    begin
      Prefix := '|' + Copy(AName, 1, K - 1) + '|';
      Result := (Pos(Prefix, GonePrefixes) > 0) or
        ((Pos(Prefix, CameraPrefixes) > 0) and
         ((Copy(AName, K + 1, 11) = 'MotionPhoto') or
          (Copy(AName, K + 1, 10) = 'MicroVideo'))) or
        ((Pos(Prefix, XmpPrefixes) > 0) and
         (Copy(AName, K + 1, MaxInt) = 'Thumbnails'));
    end;
    if Result or not AStripGPS then Exit;
    // xmlns:gps... to deklaracja przestrzeni nazw, nie dane
    Result := (K > 0) and (Copy(AName, 1, K) <> 'xmlns:') and
      SameText(string(Copy(AName, K + 1, 3)), 'gps');
  end;

  // wycina AXmp[A..B-1]
  procedure Cut(A, B: Integer);
  begin
    if A > CopyFrom then
    begin
      Move(AXmp[CopyFrom], Dst[DstLen], A - CopyFrom);
      Inc(DstLen, A - CopyFrom);
    end;
    CopyFrom := B;
  end;

  // False = budowa inna niz XML
  function Scan: Boolean;
  var
    P, Q, Start, Gap, A, NameEnd: Integer;
    Tag: AnsiString;
    Quote: Byte;
    Drop, Closed: Boolean;
  begin
    Result := False;
    P := 0;
    while P < N do
    begin
      if AXmp[P] <> Ord('<') then
      begin
        Inc(P);
        Continue;
      end;
      if IsAt(P, '<!--') or IsAt(P, '<![CDATA[') or IsAt(P, '<?') then
      begin
        if IsAt(P, '<!--') then
          P := After(P + 4, '-->')
        else if IsAt(P, '<?') then
          P := After(P + 2, '?>')
        else
          P := After(P + 9, ']]>');
        if P < 0 then Exit;
        Continue;
      end;
      if IsAt(P, '</') or IsAt(P, '<!') then
      begin
        Inc(P, 2);
        Continue;
      end;
      // znacznik otwierajacy: nazwa, atrybuty, '>' albo '/>'
      Start := P;
      Q := P + 1;
      while NameByte(Q) do
        Inc(Q);
      if Q = P + 1 then Exit;
      Tag := NameAt(P + 1, Q);
      Drop := IsDropped(Tag);
      repeat
        Gap := Q;
        SkipSpace(Q);
        Closed := IsAt(Q, '/>');
        if Closed then
        begin
          Inc(Q, 2);
          Break;
        end;
        if IsAt(Q, '>') then
        begin
          Inc(Q);
          Break;
        end;
        A := Q;
        while NameByte(Q) do
          Inc(Q);
        if Q = A then Exit;
        NameEnd := Q;
        SkipSpace(Q);
        if not IsAt(Q, '=') then Exit;
        Inc(Q);
        SkipSpace(Q);
        if Q >= N then Exit;
        Quote := AXmp[Q];
        if (Quote <> Ord('"')) and (Quote <> Ord('''')) then Exit;
        Inc(Q);
        while (Q < N) and (AXmp[Q] <> Quote) do
          Inc(Q);
        if Q >= N then Exit;
        Inc(Q);
        if not Drop and IsDropped(NameAt(A, NameEnd)) then
          Cut(Gap, Q);
      until False;
      if Drop then
      begin
        if not Closed then
        begin
          // znacznik zamykajacy o tej samej nazwie (nie np. ...LatitudeRef)
          repeat
            Q := After(Q, '</' + Tag);
            if Q < 0 then Exit;
          until not NameByte(Q);
          Q := After(Q, '>');
          if Q < 0 then Exit;
        end;
        Cut(Start, Q);
      end;
      P := Q;
    end;
    Result := True;
  end;

begin
  Result := AXmp;
  N := Length(AXmp);
  if N < 2 then Exit;
  CopyFrom := 0;
  DstLen := 0;
  SetLength(Dst, N);
  ReadPrefixes;
  if ((AXmp[0] = $FE) and (AXmp[1] = $FF)) or ((AXmp[0] = $FF) and (AXmp[1] = $FE)) or
     (AXmp[0] = 0) or (AXmp[1] = 0) or not Scan then
  begin
    if AStripGPS then
      Result := nil;
    Exit;
  end;
  if CopyFrom = 0 then Exit;   // nic do usuniecia
  Cut(N, N);
  SetLength(Dst, DstLen);
  Result := Dst;
end;

// --- Opis zdjecia z XMP i IPTC (okno informacji) ------------------------------

// Encje XML: &amp; &lt; &gt; &quot; &apos; &#NN; &#xHH;
function XmlUnescape(const S: string): string;
var
  I, J, Code: Integer;
  E: string;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    J := 0;
    if S[I] = '&' then
      J := Pos(';', S, I);
    if (J > I) and (J - I <= 10) then
    begin
      E := Copy(S, I + 1, J - I - 1);
      Code := -1;
      if E = 'amp' then Code := Ord('&')
      else if E = 'lt' then Code := Ord('<')
      else if E = 'gt' then Code := Ord('>')
      else if E = 'quot' then Code := Ord('"')
      else if E = 'apos' then Code := Ord('''')
      else if (Length(E) > 2) and (E[1] = '#') and ((E[2] = 'x') or (E[2] = 'X')) then
        Code := StrToIntDef('$' + Copy(E, 3, MaxInt), -1)
      else if (Length(E) > 1) and (E[1] = '#') then
        Code := StrToIntDef(Copy(E, 2, MaxInt), -1);
      if (Code > 0) and (Code <= $10FFFF) then
      begin
        if Code <= $FFFF then
          Result := Result + Char(Code)
        else
          Result := Result + Char($D800 + ((Code - $10000) shr 10)) +
            Char($DC00 + ((Code - $10000) and $3FF));
        I := J + 1;
        Continue;
      end;
    end;
    Result := Result + S[I];
    Inc(I);
  end;
end;

// Wartosc wlasciwosci XMP (np. 'dc:title'): atrybut albo element; w elemencie
// z rdf:li - lista (Bag, Seq) laczona przecinkami, z Alt pierwszy wpis.
function XmpProp(const X, AName: string): string;
var
  M: TMatch;
  Li: TMatchCollection;
  K: Integer;
  V: string;
begin
  Result := '';
  M := TRegEx.Match(X, '\s' + AName + '\s*=\s*(?:"([^"]*)"|''([^'']*)'')');
  if M.Success then
    Exit(Trim(XmlUnescape(M.Groups[1].Value + M.Groups[2].Value)));
  M := TRegEx.Match(X, '<' + AName + '\b[^>]*?(?<!/)>(.*?)</' + AName + '\s*>',
    [roSingleLine]);
  if not M.Success then Exit;
  V := M.Groups[1].Value;
  Li := TRegEx.Matches(V, '<rdf:li\b[^>]*?(?<!/)>(.*?)</rdf:li\s*>', [roSingleLine]);
  if Li.Count = 0 then
    Exit(Trim(XmlUnescape(V)));
  if Pos('<rdf:Alt', V) > 0 then
    Exit(Trim(XmlUnescape(Li[0].Groups[1].Value)));
  for K := 0 to Li.Count - 1 do
  begin
    V := Trim(XmlUnescape(Li[K].Groups[1].Value));
    if V = '' then Continue;
    if Result <> '' then
      Result := Result + ', ';
    Result := Result + V;
  end;
end;

// Poprawny UTF-8 (IPTC bez znacznika zestawu znakow bywa w ANSI)
function IsUtf8(const B: TBytes): Boolean;
var
  I, N, K: Integer;
begin
  Result := False;
  I := 0;
  while I < Length(B) do
  begin
    if B[I] < $80 then N := 0
    else if (B[I] and $E0) = $C0 then N := 1
    else if (B[I] and $F0) = $E0 then N := 2
    else if (B[I] and $F8) = $F0 then N := 3
    else Exit;
    if I + N >= Length(B) then Exit;
    for K := 1 to N do
      if (B[I + K] and $C0) <> $80 then Exit;
    Inc(I, N + 1);
  end;
  Result := True;
end;

// Dolacza AValue do listy AList (przecinki), pomijajac powtorzenia
procedure AddUnique(var AList: string; const AValue: string);
var
  P: string;
begin
  if Trim(AValue) = '' then Exit;
  for P in AList.Split([',']) do
    if SameText(Trim(P), Trim(AValue)) then Exit;
  if AList <> '' then
    AList := AList + ', ';
  AList := AList + Trim(AValue);
end;

function ReadPhotoDescription(const APath: string): TPhotoDescription;
var
  XmpB, Iptc, V: TBytes;
  X, S: string;
  P, L, K: Integer;
  Rec, DS: Byte;
  ITitle, IDesc, IAuthor, ICopy, IKeys, ILoc: string;
  ISub, ICity, IState, ICountry: string;
  FS: TFormatSettings;
begin
  Result := Default(TPhotoDescription);
  if APath = '' then Exit;
  ReadXmpIptc(APath, XmpB, Iptc);

  // IPTC-IIM: 0x1C, rekord, zbior, dlugosc BE16 (bit 15 = dlugosc rozszerzona)
  ITitle := ''; IDesc := ''; IAuthor := ''; ICopy := ''; IKeys := '';
  ISub := ''; ICity := ''; IState := ''; ICountry := '';
  P := 0;
  while P + 5 <= Length(Iptc) do
  begin
    if Iptc[P] <> $1C then Break;
    Rec := Iptc[P + 1];
    DS := Iptc[P + 2];
    L := (Iptc[P + 3] shl 8) or Iptc[P + 4];
    Inc(P, 5);
    if (L and $8000) <> 0 then
    begin
      K := L and $7FFF;
      if (K > 4) or (P + K > Length(Iptc)) then Break;
      L := 0;
      while K > 0 do
      begin
        L := (L shl 8) or Iptc[P];
        Inc(P);
        Dec(K);
      end;
    end;
    if (L < 0) or (P + L > Length(Iptc)) then Break;
    V := Copy(Iptc, P, L);
    Inc(P, L);
    if Rec <> 2 then Continue;
    if IsUtf8(V) then
      S := Trim(TEncoding.UTF8.GetString(V))
    else
      S := Trim(TEncoding.ANSI.GetString(V));
    case DS of
      5: ITitle := S;
      25: AddUnique(IKeys, S);
      80: if IAuthor = '' then IAuthor := S;
      90: ICity := S;
      92: ISub := S;
      95: IState := S;
      101: ICountry := S;
      116: ICopy := S;
      120: IDesc := S;
    end;
  end;
  ILoc := '';
  for S in TArray<string>.Create(ISub, ICity, IState, ICountry) do
    if S <> '' then
      if ILoc = '' then ILoc := S else ILoc := ILoc + ', ' + S;

  X := '';
  if Length(XmpB) > 0 then
    // blednie zakodowany znak: UTF8.GetString zglasza wyjatek
    if IsUtf8(XmpB) then
      X := TEncoding.UTF8.GetString(XmpB)
    else
      X := TEncoding.ANSI.GetString(XmpB);
  if X <> '' then
  begin
    Result.Title := XmpProp(X, 'dc:title');
    Result.Description := XmpProp(X, 'dc:description');
    Result.Keywords := '';
    for S in XmpProp(X, 'dc:subject').Split([',']) do
      AddUnique(Result.Keywords, S);
    Result.Author := XmpProp(X, 'dc:creator');
    Result.Copyright := XmpProp(X, 'dc:rights');
    for S in TArray<string>.Create(XmpProp(X, 'Iptc4xmpCore:Location'),
        XmpProp(X, 'photoshop:City'), XmpProp(X, 'photoshop:State'),
        XmpProp(X, 'photoshop:Country')) do
      if S <> '' then
        if Result.Location = '' then
          Result.Location := S
        else
          Result.Location := Result.Location + ', ' + S;
    FS := TFormatSettings.Invariant;
    Result.Rating := Round(StrToFloatDef(XmpProp(X, 'xmp:Rating'), 0, FS));
    if (Result.Rating < 0) or (Result.Rating > 5) then
      Result.Rating := 0;
    Result.FromXmp := (Result.Title <> '') or (Result.Description <> '') or
      (Result.Keywords <> '') or (Result.Author <> '') or
      (Result.Copyright <> '') or (Result.Location <> '') or (Result.Rating > 0);
  end;
  Result.FromIptc := (ITitle <> '') or (IDesc <> '') or (IAuthor <> '') or
    (ICopy <> '') or (IKeys <> '') or (ILoc <> '');
  if Result.Title = '' then Result.Title := ITitle;
  if Result.Description = '' then Result.Description := IDesc;
  if Result.Author = '' then Result.Author := IAuthor;
  if Result.Copyright = '' then Result.Copyright := ICopy;
  if Result.Location = '' then Result.Location := ILoc;
  for S in IKeys.Split([',']) do
    AddUnique(Result.Keywords, S);
end;

// Segment JPEG: znacznik, dlugosc BE16 (z soba), dane; za dlugi - nil.
function JpegSegment(AMarker: Byte; const AData: TBytes): TBytes;
var
  L: Integer;
begin
  L := 2 + Length(AData);
  if L > $FFFF then
    Exit(nil);
  Result := TBytes.Create($FF, AMarker, Byte(L shr 8), Byte(L)) + AData;
end;

// JPEG: XMP w APP1 ('http://ns.adobe.com/xap/1.0/'#0), IPTC w APP13
// ('Photoshop 3.0'#0, zasob 8BIM 0x0404), za ciagiem APP0/APP1 - przed
// profilem, ktory AddICCToJPEG wstawia za ostatnim APP1. Blok ponad 64 KB
// nie miesci sie w segmencie - pomijany (bez rozszerzonego XMP).
procedure AddXmpIptcToJPEG(const APath: string; const AXmp, AIptc: TBytes);
var
  B, SegX, SegI, R: TBytes;
  P, Ins, SegLen: Integer;
  M: Byte;
  Res: TMemoryStream;
begin
  SegX := nil;
  if Length(AXmp) > 0 then
    SegX := JpegSegment($E1, AnsiBytes(cXmpSig) + AXmp);
  SegI := nil;
  if Length(AIptc) > 0 then
  begin
    R := AnsiBytes(cPsSig) + AnsiBytes('8BIM') + TBytes.Create($04, $04, 0, 0,
      Byte(Cardinal(Length(AIptc)) shr 24), Byte(Cardinal(Length(AIptc)) shr 16),
      Byte(Cardinal(Length(AIptc)) shr 8), Byte(Length(AIptc))) + AIptc;
    if Odd(Length(AIptc)) then
      R := R + TBytes.Create(0);
    SegI := JpegSegment($ED, R);
  end;
  if (SegX = nil) and (SegI = nil) then Exit;
  B := ReadWholeFile(APath, 4);
  if (Length(B) = 0) or (B[0] <> $FF) or (B[1] <> $D8) then Exit;
  // segmenty do SOS: spojna struktura; wlasne XMP / APP13 - bez dublowania
  P := 2;
  Ins := 2;
  while True do
  begin
    if (P + 4 > Length(B)) or (B[P] <> $FF) then Exit;
    M := B[P + 1];
    if (M = $DA) or (M = $D9) then Break;
    SegLen := (B[P + 2] shl 8) or B[P + 3];
    if (SegLen < 2) or (P + 2 + SegLen > Length(B)) then Exit;
    if (M = $E1) and (SegLen > 2 + Length(cXmpSig)) and
       CompareMem(@B[P + 4], PAnsiChar(cXmpSig), Length(cXmpSig)) then
      SegX := nil;
    if M = $ED then
      SegI := nil;
    if ((M = $E0) or (M = $E1)) and (Ins = P) then
      Ins := P + 2 + SegLen;
    Inc(P, 2 + SegLen);
  end;
  if (SegX = nil) and (SegI = nil) then Exit;
  Res := TMemoryStream.Create;
  try
    Res.WriteBuffer(B[0], Ins);
    if SegX <> nil then
      Res.WriteBuffer(SegX[0], Length(SegX));
    if SegI <> nil then
      Res.WriteBuffer(SegI[0], Length(SegI));
    Res.WriteBuffer(B[Ins], Length(B) - Ins);
    ReplaceFileWith(Res, APath);
  finally
    Res.Free;
  end;
end;

// PNG: chunk iTXt 'XML:com.adobe.xmp' bez kompresji (jak Adobe i exiftool),
// przed pierwszym IDAT. Plik z wlasnym XMP - bez zmian.
procedure AddXmpToPNG(const APath: string; const AXmp: TBytes);
const
  cSig: array[0..7] of Byte = ($89, $50, $4E, $47, $0D, $0A, $1A, $0A);
var
  B, C: TBytes;
  P, L: Int64;
  Q: Integer;
  Crc: UInt32;
  Hdr: array[0..3] of Byte;
  Res: TMemoryStream;
begin
  if (Length(AXmp) = 0) or (Length(AXmp) > cMaxXmpIptc) then Exit;
  B := ReadWholeFile(APath, 8 + 12 + 13 + 12);
  if Length(B) = 0 then Exit;
  if not CompareMem(@B[0], @cSig, 8) or not SameFourCC(B, 12, 'IHDR') then Exit;
  // typ, slowo kluczowe, flaga i metoda kompresji, pusty jezyk i tlumaczenie
  C := AnsiBytes('iTXt') + AnsiBytes(cXmpKey) + TBytes.Create(0, 0, 0, 0) + AXmp;
  Res := TMemoryStream.Create;
  try
    Res.WriteBuffer(B[0], 8);
    P := 8;
    while True do
    begin
      if P + 12 > Length(B) then Exit;
      Q := Integer(P);
      L := (Int64(B[Q]) shl 24) or (Int64(B[Q + 1]) shl 16) or
        (Int64(B[Q + 2]) shl 8) or Int64(B[Q + 3]);
      if P + 12 + L > Length(B) then Exit;
      if SameFourCC(B, Q + 4, 'iTXt') and (L > Length(cXmpKey)) and
         CompareMem(@B[Q + 8], PAnsiChar(cXmpKey), Length(cXmpKey)) then
        Exit;
      if (C <> nil) and SameFourCC(B, Q + 4, 'IDAT') then
      begin
        Crc := Cardinal(Length(C) - 4);   // dlugosc bez typu chunku
        Hdr[0] := Byte(Crc shr 24);
        Hdr[1] := Byte(Crc shr 16);
        Hdr[2] := Byte(Crc shr 8);
        Hdr[3] := Byte(Crc);
        Res.WriteBuffer(Hdr, 4);
        Res.WriteBuffer(C[0], Length(C));
        Crc := System.ZLib.crc32(0, @C[0], Length(C));
        Hdr[0] := Byte(Crc shr 24);
        Hdr[1] := Byte(Crc shr 16);
        Hdr[2] := Byte(Crc shr 8);
        Hdr[3] := Byte(Crc);
        Res.WriteBuffer(Hdr, 4);
        C := nil;
      end;
      Res.WriteBuffer(B[Q], Integer(12 + L));
      if SameFourCC(B, Q + 4, 'IEND') then Break;
      P := P + 12 + L;
    end;
    if C <> nil then Exit;
    ReplaceFileWith(Res, APath);
  finally
    Res.Free;
  end;
end;

// TIFF: znaczniki 700 (XMP, BYTE) i 33723 (IPTC, LONG) w IFD0; dane na
// koncu pliku, nowy IFD0 = stary + wpisy rosnaco wg numeru, naglowek wskazuje
// nowy (jak AddICCToTIFF). Tylko TIFF 'II' z jednym obrazem; znacznik, ktory
// plik juz ma, zostaje bez zmian.
procedure AddXmpIptcToTIFF(const APath: string; const AXmp, AIptc: TBytes);
var
  B, D: TBytes;
  O, N, I, J, K: Integer;
  E: TIfdEntry;
  A: TIfdEntries;
  Off: Cardinal;
  Cnt, Tag: Word;
  Z: Byte;
  Res: TMemoryStream;
  Added: Boolean;

  function HasTag(ATag: Word): Boolean;
  var
    T: Integer;
  begin
    Result := False;
    for T := 0 to N - 1 do
      if (B[O + 2 + 12 * T] or (B[O + 3 + 12 * T] shl 8)) = ATag then
        Exit(True);
  end;

begin
  if (Length(AXmp) = 0) and (Length(AIptc) = 0) then Exit;
  B := ReadWholeFile(APath, 16);
  if Length(B) = 0 then Exit;
  if (B[0] <> $49) or (B[1] <> $49) or (B[2] <> $2A) or (B[3] <> 0) then Exit;
  O := Integer(ReadLE32(B, 4));
  if (O < 8) or (O > Length(B) - 2) then Exit;
  N := B[O] or (B[O + 1] shl 8);
  if O + 2 + 12 * N + 4 > Length(B) then Exit;
  if ReadLE32(B, O + 2 + 12 * N) <> 0 then Exit;   // wiecej stron - bez zmian

  Z := 0;
  Added := False;
  A := nil;
  for I := 0 to N - 1 do
  begin
    SetLength(A, Length(A) + 1);
    Move(B[O + 2 + 12 * I], A[High(A)], SizeOf(TIfdEntry));
  end;
  Res := TMemoryStream.Create;
  try
    Res.WriteBuffer(B[0], Length(B));
    for J := 0 to 1 do
    begin
      if J = 0 then
      begin
        D := AXmp;
        Tag := 700;
      end
      else
      begin
        // IPTC jako LONG (jak Photoshop i exiftool): dopelnienie zerami do 4
        D := Copy(AIptc);
        if Length(D) mod 4 <> 0 then
          SetLength(D, Length(D) + 4 - Length(D) mod 4);
        Tag := 33723;
      end;
      if (Length(D) = 0) or HasTag(Tag) then Continue;
      FillChar(E, SizeOf(E), 0);
      E[0] := Byte(Tag);
      E[1] := Byte(Tag shr 8);
      if J = 0 then
      begin
        E[2] := 1;   // BYTE, licznik w bajtach
        Off := Cardinal(Length(D));
      end
      else
      begin
        E[2] := 4;   // LONG, licznik w slowach
        Off := Cardinal(Length(D)) div 4;
      end;
      for K := 0 to 3 do
        E[4 + K] := Byte(Off shr (8 * K));
      if Length(D) <= 4 then
        Move(D[0], E[8], Length(D))
      else
      begin
        if Odd(Res.Size) then Res.WriteBuffer(Z, 1);
        Off := Cardinal(Res.Size);
        Res.WriteBuffer(D[0], Length(D));
        for K := 0 to 3 do
          E[8 + K] := Byte(Off shr (8 * K));
      end;
      // wstawienie rosnaco wg numeru znacznika
      SetLength(A, Length(A) + 1);
      K := High(A);
      while (K > 0) and ((A[K - 1][0] or (A[K - 1][1] shl 8)) > Tag) do
      begin
        A[K] := A[K - 1];
        Dec(K);
      end;
      A[K] := E;
      Added := True;
    end;
    if not Added then Exit;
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
end;

// Wlasciwy zapis do APath (dla SaveImageFile: plik tymczasowy).
procedure WriteImageFile(ABitmap: TBitmap; const APath: string;
  const AExifSource: string; AICCState: TICCState; ADpi: Integer);
var
  Ext: string;
  Profile: TBytes;
  OwnProfile: Boolean;
  Exif: TArray<Pointer>;
  Xmp, Iptc: TBytes;
  JPEGImg: TJPEGImage;
  GPBmp: TGPBitmap;
  EncoderClsid: TGUID;
  MemStream: TMemoryStream;
  P: Pointer;
  Params: PEncoderParameters;
  P2: PEncoderParameter;
  CompVal: Cardinal;
  QualityVal: Cardinal;
  Pix: TBytes;
  Dpi: Integer;
begin
  Ext := ImageExt(APath);
  Exif := nil;
  Xmp := nil;
  Iptc := nil;
  // Piksele nieprzeliczone do sRGB (opcja wylaczona, konwersja nieudana):
  // zostaje profil RGB zrodla - etykieta sRGB przeklamalaby kolory. Profil
  // CMYK / szarosci do pikseli RGB nie pasuje (sRGB jak dotad); nieczytelny -
  // bez profilu.
  Profile := nil;
  OwnProfile := False;
  if AICCState = icsNotApplied then
  begin
    Profile := ReadSourceProfile(AExifSource);
    OwnProfile := ProfileHasSpace(Profile, 'RGB ');
    if (Length(Profile) > 0) and not OwnProfile then
      Profile := SRGBProfileBytes;
  end
  else
    Profile := SRGBProfileBytes;
  // metadane i DPI czytane przed zapisem - zrodlo moze byc tym samym plikiem
  if Prefs.KeepMetadata and ((Ext = '.jpg') or (Ext = '.jpeg') or
     (Ext = '.tif') or (Ext = '.tiff') or (Ext = '.webp') or
     (Ext = '.png')) then
  begin
    Exif := ReadExifForCopy(AExifSource, Prefs.StripGPS);
    // 0x0132 = czas zapisu; 0x9003 (data zdjecia) zostaje z pliku
    SetExifDateTimeNow(Exif);
    ReadXmpIptc(AExifSource, Xmp, Iptc);
    Xmp := CleanXmp(Xmp, Prefs.StripGPS);
  end;
  if ADpi > 0 then
    Dpi := ADpi
  else
    Dpi := ReadSourceDpi(AExifSource);
  // WebP: DPI tylko w bloku EXIF, takze bez opcji metadanych. JPEG: znaczniki
  // DPI w EXIF tylko, gdy blok EXIF i tak jest (inaczej kazdy JPEG szedlby
  // przez koder GDI+ zamiast TJPEGImage); gestosc JFIF - zawsze (SetJpegDpi).
  // TIFF bez znacznikow - IFD0 dostaje rozdzielczosc z SetResolution.
  if (Ext = '.webp') or ((Length(Exif) > 0) and ((Ext = '.jpg') or (Ext = '.jpeg'))) then
    Exif := Exif + DpiExifItems(Dpi);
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
        SaveGraphicChecked(JPEGImg, APath);
      finally
        JPEGImg.Free;
      end;
    end;
    SetJpegDpi(APath, Dpi);
    AddXmpIptcToJPEG(APath, Xmp, Iptc);
  end
  else if Ext = '.png' then
  begin
    SaveBitmapAsPNG(ABitmap, APath);
    SetPngDpi(APath, Dpi);
    // PNG: EXIF w chunku eXIf (pHYs zostaje dla gestosci)
    if Length(Exif) > 0 then
      AddExifToPNG(APath, BuildExifTiff(Exif));
    AddXmpToPNG(APath, Xmp);
  end
  else if Ext = '.gif' then
    SaveBitmapAsGIF(ABitmap, APath)
  else if Ext = '.bmp' then
  begin
    ABitmap.SaveToFile(APath);
    SetBmpDpi(APath, Dpi);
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
          // GDI+ zapisuje XResolution/YResolution z rozdzielczosci bitmapy
          GPBmp.SetResolution(Dpi, Dpi);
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
      AddXmpIptcToTIFF(APath, Xmp, Iptc);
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
  else if Ext = '.svg' then
  begin
    // SVG tylko z obrazu czarno-bialego (uLinocut): zwykle zdjecia nie
    // sa wektoryzowane (decyzja 2026-12-15)
    // (sprawdzenie obrazu i komunikat - w SaveBlackWhiteSVG)
    SaveBlackWhiteSVG(ABitmap, APath, Dpi);
  end
  else
    raise Exception.CreateFmt(T('Unsupported save format: %s'), [Ext]);

  // profil w gotowym pliku (BMP i GIF bez zmian)
  if (Ext = '.jpg') or (Ext = '.jpeg') then
    AddICCToJPEG(APath, Profile)
  else if Ext = '.png' then
  begin
    if OwnProfile then
      AddICCToPNG(APath, Profile)
    else if Length(Profile) > 0 then
      AddSRGBToPNG(APath);
  end
  else if (Ext = '.tif') or (Ext = '.tiff') then
    AddICCToTIFF(APath, Profile)
  else if Ext = '.webp' then
  begin
    AddICCToWebP(APath, Profile, OwnProfile);
    // XMP za EXIF, jako ostatni chunk (kolejnosc ze specyfikacji WebP)
    AddTrailingWebPChunk(APath, 'XMP ', $04, Xmp);
  end;

  finally
    FreeExifCopy(Exif);
  end;
end;

// JPEG: blok EXIF (APP1) za SOI i ewentualnym APP0. Za duzy - plik bez zmian.
procedure AddExifToJPEG(const APath: string; const ATiff: TBytes);
const
  cSig: array[0..5] of Byte = ($45, $78, $69, $66, 0, 0);  // 'Exif'#0#0
var
  B: TBytes;
  Ins, L: Integer;
  H: array[0..3] of Byte;
  Res: TMemoryStream;
begin
  L := 2 + SizeOf(cSig) + Length(ATiff);
  if (Length(ATiff) = 0) or (L > $FFFF) then Exit;
  B := ReadWholeFile(APath, 4);
  if (Length(B) = 0) or (B[0] <> $FF) or (B[1] <> $D8) then Exit;
  Ins := 2;
  if (Length(B) > 6) and (B[2] = $FF) and (B[3] = $E0) then
    Ins := 4 + ((B[4] shl 8) or B[5]);
  if Ins > Length(B) then Exit;
  H[0] := $FF;
  H[1] := $E1;
  H[2] := Byte(L shr 8);
  H[3] := Byte(L);
  Res := TMemoryStream.Create;
  try
    Res.WriteBuffer(B[0], Ins);
    Res.WriteBuffer(H, SizeOf(H));
    Res.WriteBuffer(cSig, SizeOf(cSig));
    Res.WriteBuffer(ATiff[0], Length(ATiff));
    Res.WriteBuffer(B[Ins], Length(B) - Ins);
    ReplaceFileWith(Res, APath);
  finally
    Res.Free;
  end;
end;

// Eksport CMYK do druku (BR-20, 2026-12-15): TIFF albo JPEG w 32bppCMYK przez
// koder Windows (WIC) - GDI+ CMYK nie zapisuje. Piksele przelicza
// TICMSeparator; profil druku osadza koder (SetColorContexts) - profile
// drukarskie maja setki KB, a AddICCToJPEG miesci tylko jeden segment.
// Metadane jak przy zwyklym zapisie (opcja w Preferencjach), DPI zawsze.
// JPEG bez naglowka JFIF (JFIF nie przewiduje CMYK) - DPI w EXIF.
procedure WriteCMYKFile(ABitmap: TBitmap; const APath, AProfilePath,
  AExifSource: string; ADpi: Integer; AIntent: Integer; ABPC: Boolean);
var
  Ext: string;
  IsJpeg: Boolean;
  Sep: TICMSeparator;
  Src: TBitmap;
  Exif: TArray<Pointer>;
  Xmp, Iptc: TBytes;
  Dpi: Integer;

  procedure Encode;
  var
    Factory: IWICImagingFactory;
    Enc: IWICBitmapEncoder;
    FrameEnc: IWICBitmapFrameEncode;
    Bag: IPropertyBag2;
    Ctx: IWICColorContext;
    Opt: TPropBag2;
    V: Variant;
    Fmt: WICPixelFormatGUID;
    FS: TFileStream;
    Row: TBytes;
    Y: Integer;
    Prof: TBytes;

    procedure Check(AHr: HRESULT);
    begin
      if Failed(AHr) then
        raise Exception.CreateFmt('CMYK: WIC %.8x', [Cardinal(AHr)]);
    end;

  begin
    Check(CoCreateInstance(CLSID_WICImagingFactory, nil,
      CLSCTX_INPROC_SERVER, IID_IWICImagingFactory, Factory));
    if IsJpeg then
      Check(Factory.CreateEncoder(GUID_ContainerFormatJpeg, GUID_NULL, Enc))
    else
      Check(Factory.CreateEncoder(GUID_ContainerFormatTiff, GUID_NULL, Enc));
    FS := TFileStream.Create(APath, fmCreate);
    try
      Check(Enc.Initialize(TStreamAdapter.Create(FS, soReference),
        WICBitmapEncoderNoCache));
      Bag := nil;
      Check(Enc.CreateNewFrame(FrameEnc, Bag));
      // jakosc JPEG z Preferencji; TIFF - kompresja LZW (bezstratna)
      FillChar(Opt, SizeOf(Opt), 0);
      if IsJpeg then
      begin
        Opt.pstrName := 'ImageQuality';
        V := Single(EnsureRange(Prefs.JPGQuality, 1, 100) / 100);
      end
      else
      begin
        Opt.pstrName := 'TiffCompressionMethod';
        V := Byte(WICTiffCompressionLZW);
      end;
      if Bag <> nil then
        Bag.Write(1, @Opt, @V);
      Check(FrameEnc.Initialize(Bag));
      Check(FrameEnc.SetSize(Src.Width, Src.Height));
      Check(FrameEnc.SetResolution(Dpi, Dpi));
      Fmt := GUID_WICPixelFormat32bppCMYK;
      Check(FrameEnc.SetPixelFormat(Fmt));
      if not IsEqualGUID(Fmt, GUID_WICPixelFormat32bppCMYK) then
        raise Exception.Create('CMYK: WIC 32bppCMYK');
      Prof := Sep.ProfileBytes;
      Check(Factory.CreateColorContext(Ctx));
      Check(Ctx.InitializeFromMemory(@Prof[0], Length(Prof)));
      Check(FrameEnc.SetColorContexts(1, @Ctx));
      SetLength(Row, Src.Width * 4);
      for Y := 0 to Src.Height - 1 do
      begin
        if not Sep.SeparateRow(Src.ScanLine[Y], @Row[0], Src.Width) then
          raise Exception.Create('CMYK: ICM');
        Check(FrameEnc.WritePixels(1, Src.Width * 4, Src.Width * 4, @Row[0]));
      end;
      Check(FrameEnc.Commit);
      Check(Enc.Commit);
    finally
      FS.Free;
    end;
  end;

var
  Hr: HRESULT;
begin
  Ext := ImageExt(APath);
  IsJpeg := (Ext = '.jpg') or (Ext = '.jpeg');
  if not IsJpeg and (Ext <> '.tif') and (Ext <> '.tiff') then
    raise Exception.CreateFmt(T('Unsupported save format: %s'), [Ext]);
  Sep := TICMSeparator.CreateFor(AProfilePath, AIntent, ABPC);
  if Sep = nil then
  begin
    if not ColorEngineAvailable then
      raise Exception.Create(T('The lcms2.dll file is missing from the program folder.'));
    raise Exception.CreateFmt(T('Cannot load: %s'), [AProfilePath]);
  end;
  Src := nil;
  Exif := nil;
  Xmp := nil;
  Iptc := nil;
  try
    // wiersze B,G,R - inny format (np. pf32bit z alfa) splaszczany do 24 bitow
    if ABitmap.PixelFormat <> pf24bit then
    begin
      Src := TBitmap.Create;
      Src.Assign(ABitmap);
      Src.PixelFormat := pf24bit;
    end
    else
      Src := ABitmap;
    if Prefs.KeepMetadata then
    begin
      Exif := ReadExifForCopy(AExifSource, Prefs.StripGPS);
      SetExifDateTimeNow(Exif);
      ReadXmpIptc(AExifSource, Xmp, Iptc);
      Xmp := CleanXmp(Xmp, Prefs.StripGPS);
    end;
    if ADpi > 0 then
      Dpi := ADpi
    else
      Dpi := ReadSourceDpi(AExifSource);
    if IsJpeg then
      Exif := Exif + DpiExifItems(Dpi);
    // COM jak w TryDecodeCMYKGray; interfejsy WIC zwalniane w Encode
    Hr := CoInitializeEx(nil, COINIT_APARTMENTTHREADED);
    try
      Encode;
    finally
      if Succeeded(Hr) then
        CoUninitialize;
    end;
    if IsJpeg then
    begin
      if Length(Exif) > 0 then
        AddExifToJPEG(APath, BuildExifTiff(Exif));
      AddXmpIptcToJPEG(APath, Xmp, Iptc);
    end
    else
    begin
      if Length(Exif) > 0 then
        AddTiffExifIfds(APath, Exif);
      AddXmpIptcToTIFF(APath, Xmp, Iptc);
    end;
  finally
    FreeExifCopy(Exif);
    if Src <> ABitmap then
      Src.Free;
    Sep.Free;
  end;
end;

procedure ExportCMYKFile(ABitmap: TBitmap; const APath, AProfilePath: string;
  const AExifSource: string; ADpi: Integer; AIntent: Integer; ABPC: Boolean);
var
  TmpPath: string;
begin
  // jak SaveImageFile: plik tymczasowy obok, potem podmiana
  TmpPath := TempBeside(APath, ExtractFileExt(APath));
  try
    try
      WriteCMYKFile(ABitmap, TmpPath, AProfilePath, AExifSource, ADpi, AIntent, ABPC);
      MoveOver(TmpPath, APath);
    except
      on E: Exception do
      begin
        if not FileExists(APath) then raise;
        raise Exception.Create(
          T('The file could not be saved. The previous version has not been changed.') +
          sLineBreak + E.Message);
      end;
    end;
  finally
    if FileExists(TmpPath) then
      System.SysUtils.DeleteFile(TmpPath);
  end;
end;

// Zapis idzie do pliku tymczasowego obok i dopiero caly gotowy (z metadanymi)
// zastepuje APath: brak miejsca, blad kodera albo blokada nie niszcza starego.
procedure SaveImageFile(ABitmap: TBitmap; const APath: string;
  const AExifSource: string; AICCState: TICCState; ADpi: Integer);
var
  TmpPath: string;
begin
  // to samo rozszerzenie - po nim WriteImageFile wybiera format
  TmpPath := TempBeside(APath, ExtractFileExt(APath));
  try
    try
      WriteImageFile(ABitmap, TmpPath, AExifSource, AICCState, ADpi);
      MoveOver(TmpPath, APath);
    except
      on E: Exception do
      begin
        if not FileExists(APath) then raise;
        raise Exception.Create(
          T('The file could not be saved. The previous version has not been changed.') +
          sLineBreak + E.Message);
      end;
    end;
  finally
    if FileExists(TmpPath) then
      System.SysUtils.DeleteFile(TmpPath);
  end;
end;

function SaveFormatKeepsAlpha(const APath: string): Boolean;
var
  Ext: string;
begin
  Ext := LowerCase(ExtractFileExt(APath));
  Result := (Ext = '.png') or (Ext = '.webp') or (Ext = '.gif') or
    (((Ext = '.tif') or (Ext = '.tiff')) and (Prefs.TIFFCompression <> 2));
end;

// 2026-12-08: audyt metadanych bez recznego zapisywania plikow - skrypt
// uruchamia program dla kazdej pary wejscie/wyjscie i czyta wynik z bajtow.
// Droga jak w przebiegu wsadowym (fMain, TfrmMain.mnuBatchClick): odczyt
// z profilem wg Preferencji i maska przezroczystosci, zapis przez
// SaveImageFile ze zrodlem EXIF. Maska jak w BuildMaskedSaveBitmap (fMain):
// formaty z alfa dostaja pf32bit, reszta wymazane miejsca na bialym tle.
// Bez limitu rozdzielczosci z Preferencji - test ma widziec plik w calosci.
function CmdLineSave(const ASrc, ADst: string; const AProfile: string): Integer;
var
  Bmp, Alpha, Masked: TBitmap;
  ICC: TICCState;
  X, Y, A: Integer;
  Src, M, Dst: PByte;
  Keep, Erased: Boolean;

  procedure LogError(const AMsg: string);
  var
    L: TStringList;
  begin
    try
      L := TStringList.Create;
      try
        L.Text := AMsg;
        L.SaveToFile(ADst + '.blad.txt', TEncoding.UTF8);
      finally
        L.Free;
      end;
    except
      // brak zapisu komunikatu - zostaje kod wyjscia
    end;
  end;

begin
  Bmp := nil;
  Alpha := nil;
  Masked := nil;
  try
    try
      Bmp := LoadImageFile(ASrc, Prefs.LoadICCProfile, ICC, Alpha);
    except
      on E: Exception do
      begin
        LogError(E.Message);
        Exit(1);
      end;
    end;
    try
      Erased := False;
      if (Alpha <> nil) and (Alpha.Width = Bmp.Width) and (Alpha.Height = Bmp.Height) then
        for Y := 0 to Alpha.Height - 1 do
        begin
          M := Alpha.ScanLine[Y];
          for X := 0 to Alpha.Width - 1 do
            if M[X] < 255 then
            begin
              Erased := True;
              Break;
            end;
          if Erased then Break;
        end;
      if Erased then
      begin
        // CMYK bez kanalu alfa - wymazane miejsca biale
        Keep := SaveFormatKeepsAlpha(ADst) and (AProfile = '');
        Masked := TBitmap.Create;
        if Keep then
          Masked.PixelFormat := pf32bit
        else
          Masked.PixelFormat := pf24bit;
        Masked.SetSize(Bmp.Width, Bmp.Height);
        for Y := 0 to Bmp.Height - 1 do
        begin
          Src := Bmp.ScanLine[Y];
          M := Alpha.ScanLine[Y];
          Dst := Masked.ScanLine[Y];
          for X := 0 to Bmp.Width - 1 do
          begin
            A := M[X];
            if Keep then
            begin
              Dst[0] := Src[0];
              Dst[1] := Src[1];
              Dst[2] := Src[2];
              Dst[3] := A;
              Inc(Dst, 4);
            end
            else
            begin
              Dst[0] := (Src[0] * A + 255 * (255 - A)) div 255;
              Dst[1] := (Src[1] * A + 255 * (255 - A)) div 255;
              Dst[2] := (Src[2] * A + 255 * (255 - A)) div 255;
              Inc(Dst, 3);
            end;
            Inc(Src, 3);
          end;
        end;
        Bmp.Free;
        Bmp := Masked;
        Masked := nil;
      end;
      if AProfile <> '' then
        ExportCMYKFile(Bmp, ADst, AProfile, ASrc, 0, Prefs.ICCIntent, Prefs.ICCBPC)
      else
        SaveImageFile(Bmp, ADst, ASrc, ICC);
      Result := 0;
    except
      on E: Exception do
      begin
        LogError(E.Message);
        Result := 2;
      end;
    end;
  finally
    Masked.Free;
    Alpha.Free;
    Bmp.Free;
  end;
end;

function GetImageFilter: string;
const
  // te same rozszerzenia co cRawExts
  cRawMask = '*.dng;*.cr2;*.cr3;*.nef;*.arw;*.orf;*.rw2;*.raf;*.pef';
begin
  Result :=
    // grupy (2026-12-19, autor): zdjecia; TIFF/TGA/GIF - stare, ale w uzyciu;
    // BMP/PCX/PICT - stare, nieuzywane; Photo CD osobno; retro na koncu
    T('All supported') + '|*.bmp;*.jpg;*.jpeg;*.jpe;*.jfif;*.png;*.gif;*.tif;*.tiff;' +
    '*.webp;*.heic;*.heif;*.avif;*.jxl;' + cRawMask + ';*.svg;*.tga;*.pcd;*.pcx;*.pcc;*.pct;*.pict;*.pic;*.dib;' +
    '*.iff;*.ilbm;*.lbm;*.scr;*.koa;*.pi1;*.pi2;*.pi3;*.pc1;*.pc2;*.pc3;*.neo;*.mac;*.pntg;*.pnt|' +
    'JPEG, PNG, WebP|*.jpg;*.jpeg;*.jpe;*.jfif;*.png;*.webp|' +
    'HEIC, HEIF, AVIF, JPEG XL ' + T('(codec from Microsoft Store)') +
    '|*.heic;*.heif;*.avif;*.jxl|' +
    'RAW ' + T('(codec from Microsoft Store)') + '|' + cRawMask + '|' +
    'Kodak Photo CD|*.pcd|' +
    'TIFF, TGA, GIF|*.tif;*.tiff;*.tga;*.gif|' +
    'BMP, PCX, PICT|*.bmp;*.dib;*.pcx;*.pcc;*.pct;*.pict;*.pic|' +
    'SVG|*.svg|' +
    'Retro (IFF, ILBM, LBM, SCR, KOA, PI1–PI3, PC1–PC3, NEO, MAC, PNTG, PNT)|' +
    '*.iff;*.ilbm;*.lbm;*.scr;*.koa;*.pi1;*.pi2;*.pi3;*.pc1;*.pc2;*.pc3;*.neo;*.mac;*.pntg;*.pnt';
end;

function GetSaveImageFilter: string;
begin
  Result :=
    'PNG|*.png|' +
    'JPEG|*.jpg;*.jpeg|' +
    'BMP|*.bmp|' +
    'GIF|*.gif|' +
    'TIFF|*.tif;*.tiff|' +
    'WebP|*.webp|' +
    T('SVG (black and white)') + '|*.svg';
end;

initialization

finalization

end.
