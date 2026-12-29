unit uOpenImageDlg;

// Okno Plik > Otworz na wzor Photo Impact: pod lista plikow ramka
// "Informacje o pliku" (glebia kolorow, wymiary i rozmiar pliku, format,
// rozdzielczosc, data) z miniatura oraz pole "Ladowanie czesciowe".
// Wzorzec VCL: TOpenPictureDialog / TOpenTextFileDialog (Vcl.ExtDlgs.pas) -
// szablon okna z zasobu (openimage.rc) i panel VCL wstawiany w DoShow.
// Szablon wymusza stare okno plikow przy kazdym motywie (decyzja 2026-12-06).

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.Types,
  Vcl.Controls, Vcl.Graphics, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Dialogs;

type
  TOpenImageDialog = class(TOpenDialog)
  private
    FPanel: TPanel;
    FGroup: TGroupBox;
    FInfo: array[0..4] of TLabel;
    FThumbBox: TPaintBox;
    FThumb: TBitmap;
    FChkPartial: TCheckBox;
    FPartialLoad: Boolean;
    FShownFile: string;
    FReserveH: Integer;
    procedure ThumbPaint(Sender: TObject);
    procedure LayoutPanel;
    procedure PlacePanel;
    procedure FitToDialog;
    procedure ClearInfo;
    procedure ShowInfo(const AFile: string);
    function DlgItemRect(AItem: Integer): TRect;
  protected
    procedure WndProc(var Message: TMessage); override;
    procedure DoShow; override;
    function DoCanClose: Boolean; override;
    procedure DoSelectionChange; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function Execute(ParentWnd: HWND): Boolean; override;
    // stan pola "Ladowanie czesciowe" po zamknieciu okna
    property PartialLoad: Boolean read FPartialLoad write FPartialLoad;
  end;

implementation

{$R openimage.res}

uses
  Winapi.CommCtrl, System.Math, Winapi.ActiveX, Winapi.ShlObj, Winapi.Wincodec, Winapi.Dlgs,
  Vcl.Forms, Vcl.Themes, uI18n, uRetro, uTGA, uSVG, uImageIO, uPcdPcx, uPict, uILBM;

const
  cInfoLines = 5;

{ Odczyt informacji z naglowka pliku }

// Format z rodzaju kontenera WIC; nieznany (WebP, HEIC, AVIF z kodekow
// Windows) - z rozszerzenia pliku.
function ContainerName(const AGuid: TGUID; const APath: string): string;
begin
  if IsEqualGUID(AGuid, GUID_ContainerFormatJpeg) then Result := 'JPEG'
  else if IsEqualGUID(AGuid, GUID_ContainerFormatPng) then Result := 'PNG'
  else if IsEqualGUID(AGuid, GUID_ContainerFormatBmp) then Result := 'BMP'
  else if IsEqualGUID(AGuid, GUID_ContainerFormatGif) then Result := 'GIF'
  else if IsEqualGUID(AGuid, GUID_ContainerFormatTiff) then Result := 'TIFF'
  else if (ContentExt(APath) = '.jxl') then Result := 'JPEG XL'
  else
    Result := UpperCase(Copy(ContentExt(APath), 2, MaxInt));
end;

function IsGrayFormat(const F: TGUID): Boolean;
begin
  Result := IsEqualGUID(F, GUID_WICPixelFormatBlackWhite) or
    IsEqualGUID(F, GUID_WICPixelFormat2bppGray) or
    IsEqualGUID(F, GUID_WICPixelFormat4bppGray) or
    IsEqualGUID(F, GUID_WICPixelFormat8bppGray) or
    IsEqualGUID(F, GUID_WICPixelFormat16bppGray);
end;

function IsIndexedFormat(const F: TGUID): Boolean;
begin
  Result := IsEqualGUID(F, GUID_WICPixelFormat1bppIndexed) or
    IsEqualGUID(F, GUID_WICPixelFormat2bppIndexed) or
    IsEqualGUID(F, GUID_WICPixelFormat4bppIndexed) or
    IsEqualGUID(F, GUID_WICPixelFormat8bppIndexed);
end;

function IsCMYKFormat(const F: TGUID): Boolean;
begin
  Result := IsEqualGUID(F, GUID_WICPixelFormat32bppCMYK) or
    IsEqualGUID(F, GUID_WICPixelFormat64bppCMYK) or
    IsEqualGUID(F, GUID_WICPixelFormat40bppCMYKAlpha) or
    IsEqualGUID(F, GUID_WICPixelFormat80bppCMYKAlpha);
end;

function SizeText(W, H: Integer; ABytes: Int64): string;
begin
  Result := Format(T('%d × %d pixels, %s KB'),
    [W, H, FormatFloat('#,##0', Round(ABytes / 1024))]);
end;

// Naglowek przez WIC (te same kodeki co przy wczytywaniu: JPEG, PNG, BMP,
// GIF, TIFF, HEIC/HEIF/AVIF/WebP z rozszerzen Windows). Bez dekodowania
// pikseli. False - WIC nie zna pliku.
function ReadWICInfo(const APath: string; AFileSize: Int64;
  out ALines: TArray<string>): Boolean;
var
  Factory: IWICImagingFactory;
  Decoder: IWICBitmapDecoder;
  Frame: IWICBitmapFrameDecode;
  CompInfo: IWICComponentInfo;
  PixInfo: IWICPixelFormatInfo;
  Container: TGUID;
  Fmt: WICPixelFormatGUID;
  W, H, Bpp: UINT;
  DpiX, DpiY: Double;
  FileInfo: TFileImageInfo;
begin
  Result := False;
  SetLength(ALines, cInfoLines);
  if Failed(CoCreateInstance(CLSID_WICImagingFactory, nil,
    CLSCTX_INPROC_SERVER, IID_IWICImagingFactory, Factory)) then Exit;
  if Failed(Factory.CreateDecoderFromFilename(PWideChar(APath), GUID_NULL,
    GENERIC_READ, WICDecodeMetadataCacheOnDemand, Decoder)) then Exit;
  if Failed(Decoder.GetFrame(0, Frame)) then Exit;
  W := 0;
  H := 0;
  if Failed(Frame.GetSize(W, H)) then Exit;

  Bpp := 0;
  if Succeeded(Frame.GetPixelFormat(Fmt)) then
  begin
    if Succeeded(Factory.CreateComponentInfo(Fmt, CompInfo)) and
       Supports(CompInfo, IWICPixelFormatInfo, PixInfo) then
      PixInfo.GetBitsPerPixel(Bpp);
    if IsCMYKFormat(Fmt) then
    begin
      // CMYK nie jest "kolorem 32-bitowym" RGB (2026-12-15): nazwa trybu
      // i profilu druku z pliku, jak w oknie informacji o obrazie
      ALines[0] := 'CMYK';
      if ReadFileImageInfo(APath, FileInfo) and (FileInfo.ProfileName <> '') then
        ALines[0] := 'CMYK, ' + FileInfo.ProfileName;
    end
    else if IsGrayFormat(Fmt) then
      ALines[0] := T('Greyscale')
    else if IsIndexedFormat(Fmt) and (Bpp > 0) then
      ALines[0] := Format(T('Palette (%d colours)'), [1 shl Bpp])
    else if Bpp > 0 then
      ALines[0] := Format(T('%d-bit colour'), [Bpp]);
  end;

  ALines[1] := SizeText(W, H, AFileSize);
  if Succeeded(Decoder.GetContainerFormat(Container)) then
    ALines[2] := ContainerName(Container, APath)
  else
    ALines[2] := ContainerName(GUID_NULL, APath);
  DpiX := 0;
  DpiY := 0;
  if Succeeded(Frame.GetResolution(DpiX, DpiY)) and (DpiX > 0) and (DpiY > 0) then
    ALines[3] := Format(T('%d × %d DPI'), [Round(DpiX), Round(DpiY)]);
  Result := True;
end;

function BE16(const B: TBytes; Ofs: Integer): Integer;
begin
  Result := (B[Ofs] shl 8) or B[Ofs + 1];
end;

function BE32(const B: TBytes; Ofs: Integer): Cardinal;
begin
  Result := (Cardinal(B[Ofs]) shl 24) or (Cardinal(B[Ofs + 1]) shl 16) or
    (Cardinal(B[Ofs + 2]) shl 8) or B[Ofs + 3];
end;

// IFF ILBM/PBM (Amiga) - Windows go nie zna; wymiary i liczba bitplanow
// z chunka BMHD, tryb HAM z CAMG (bit $800).
function ReadILBMInfo(const APath: string; AFileSize: Int64;
  out ALines: TArray<string>): Boolean;
var
  FS: TFileStream;
  B: TBytes;
  N, Ofs, W, H, Planes: Integer;
  ChunkLen, Camg: Cardinal;
  Id: AnsiString;
  HasBMHD: Boolean;
begin
  Result := False;
  SetLength(ALines, cInfoLines);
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
  if (N < 12) or (B[0] <> Ord('F')) or (B[1] <> Ord('O')) or
     (B[2] <> Ord('R')) or (B[3] <> Ord('M')) then Exit;
  SetString(Id, PAnsiChar(@B[8]), 4);
  if (Id <> 'ILBM') and (Id <> 'PBM ') then Exit;

  HasBMHD := False;
  W := 0;
  H := 0;
  Planes := 0;
  Camg := 0;
  Ofs := 12;
  while Ofs + 8 <= N do
  begin
    ChunkLen := BE32(B, Ofs + 4);
    if (B[Ofs] = Ord('B')) and (B[Ofs + 1] = Ord('M')) and
       (B[Ofs + 2] = Ord('H')) and (B[Ofs + 3] = Ord('D')) and (Ofs + 17 <= N) then
    begin
      W := BE16(B, Ofs + 8);
      H := BE16(B, Ofs + 10);
      Planes := B[Ofs + 16];
      HasBMHD := True;
    end
    else if (B[Ofs] = Ord('C')) and (B[Ofs + 1] = Ord('A')) and
       (B[Ofs + 2] = Ord('M')) and (B[Ofs + 3] = Ord('G')) and (Ofs + 12 <= N) then
      Camg := BE32(B, Ofs + 8)
    else if (B[Ofs] = Ord('B')) and (B[Ofs + 1] = Ord('O')) and
       (B[Ofs + 2] = Ord('D')) and (B[Ofs + 3] = Ord('Y')) then
      Break;
    Inc(Ofs, 8 + Integer(ChunkLen) + Integer(ChunkLen and 1));
  end;
  if not HasBMHD then Exit;

  if (Camg and $800) <> 0 then
    ALines[0] := 'HAM' + IntToStr(Planes)
  else if (Planes >= 1) and (Planes <= 8) then
    ALines[0] := Format(T('Palette (%d colours)'), [1 shl Planes])
  else if Planes > 0 then
    ALines[0] := Format(T('%d-bit colour'), [Planes]);
  ALines[1] := SizeText(W, H, AFileSize);
  ALines[2] := 'IFF ' + Trim(string(Id));
  Result := True;
end;

// TGA (Targa) - Windows go nie zna; wymiary i glebia z 18-bajtowego
// naglowka, bez dekodowania obrazu.
function ReadTGAInfo(const APath: string; AFileSize: Int64;
  out ALines: TArray<string>): Boolean;
var
  FS: TFileStream;
  H: array[0..17] of Byte;
  N, W, Ht, Bpp, Kind, CmCount: Integer;
begin
  Result := False;
  SetLength(ALines, cInfoLines);
  try
    FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
    try
      N := FS.Read(H, SizeOf(H));
    finally
      FS.Free;
    end;
  except
    Exit;
  end;
  if N < SizeOf(H) then Exit;
  Kind := H[2];
  if (Kind <> 1) and (Kind <> 2) and (Kind <> 3) and
     (Kind <> 9) and (Kind <> 10) and (Kind <> 11) then Exit;
  W := H[12] or (H[13] shl 8);
  Ht := H[14] or (H[15] shl 8);
  if (W = 0) or (Ht = 0) then Exit;
  Bpp := H[16];
  if (Kind = 1) or (Kind = 9) then
  begin
    CmCount := H[5] or (H[6] shl 8);
    if CmCount > 0 then
      ALines[0] := Format(T('Palette (%d colours)'), [CmCount]);
  end
  else if (Kind = 3) or (Kind = 11) then
    ALines[0] := T('Greyscale')
  else if Bpp > 0 then
    ALines[0] := Format(T('%d-bit colour'), [Bpp]);
  ALines[1] := SizeText(W, Ht, AFileSize);
  ALines[2] := 'TGA';
  Result := True;
end;

// SVG: rozmiar naturalny z pliku (width/height albo viewBox).
function ReadSvgInfo(const APath: string; AFileSize: Int64;
  out ALines: TArray<string>): Boolean;
var
  W, H: Integer;
begin
  Result := ReadSvgSize(APath, W, H);
  if not Result then Exit;
  SetLength(ALines, cInfoLines);
  ALines[1] := SizeText(W, H, AFileSize);
  ALines[2] := 'SVG';
end;

// PCX i Kodak Photo CD - Windows ich nie zna; wymiary i glebia z naglowka
// (PCX: 128 bajtow; PCD: najwieksza rozdzielczosc w pliku, z uPcdPcx).
// Przed ReadTGAInfo: bajt 2 PCX (kompresja = 1) wyglada jak typ TGA.
function ReadPcdPcxInfo(const APath: string; AFileSize: Int64;
  out ALines: TArray<string>): Boolean;
var
  Ext: string;
  FS: TFileStream;
  H: array[0..127] of Byte;
  PcHdr: TPcdPcxHeader;
  N, W, Ht, Bpp, Planes: Integer;
begin
  Result := False;
  SetLength(ALines, cInfoLines);
  Ext := LowerCase(ExtractFileExt(APath));
  if (Ext <> '.pcd') and (Ext <> '.pcx') and (Ext <> '.pcc') then Exit;
  try
    FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
    try
      N := FS.Read(H, SizeOf(H));
    finally
      FS.Free;
    end;
  except
    Exit;
  end;
  if Ext = '.pcd' then
  begin
    if not ReadPcdPcxHeader(APath, PcHdr) then Exit;
    ALines[1] := SizeText(PcHdr.Width, PcHdr.Height, AFileSize);
    ALines[0] := Format(T('%d-bit colour'), [24]);
    ALines[2] := 'Kodak Photo CD';
  end
  else
  begin
    if (N < 128) or (H[0] <> $0A) then Exit;
    W := (H[8] or (H[9] shl 8)) - (H[4] or (H[5] shl 8)) + 1;
    Ht := (H[10] or (H[11] shl 8)) - (H[6] or (H[7] shl 8)) + 1;
    if (W <= 0) or (Ht <= 0) then Exit;
    Bpp := H[3];
    Planes := H[65];
    if (Bpp = 8) and (Planes >= 3) then
      ALines[0] := Format(T('%d-bit colour'), [24])
    else if (Bpp * Planes >= 1) and (Bpp * Planes <= 8) then
      ALines[0] := Format(T('Palette (%d colours)'), [1 shl (Bpp * Planes)]);
    ALines[1] := SizeText(W, Ht, AFileSize);
    ALines[2] := 'PCX';
  end;
  Result := True;
end;

// PICT z Macintosha, takze bez rozszerzenia. Rysunek wektorowy (nie do otwarcia)
// ma sama nazwe formatu, bez wymiarow.
function ReadPictInfo(const APath: string; AFileSize: Int64;
  out ALines: TArray<string>): Boolean;
var
  Hdr: TPictHeader;
begin
  Result := ContentExt(APath) = '.pict';
  if not Result then Exit;
  SetLength(ALines, cInfoLines);
  ALines[2] := 'PICT';
  if ReadPictHeader(APath, Hdr) then
  begin
    ALines[1] := SizeText(Hdr.Width, Hdr.Height, AFileSize);
    if Hdr.Gray then
      ALines[0] := T('Greyscale')
    else if Hdr.Colors > 0 then
      ALines[0] := Format(T('Palette (%d colours)'), [Hdr.Colors])
    else
      ALines[0] := Format(T('%d-bit colour'), [Hdr.BitDepth]);
  end
  else
    ALines[1] := FormatFloat('#,##0', Round(AFileSize / 1024)) + ' KB';
end;

// MacPaint z Macintosha, takze bez rozszerzenia; wymiary i kolory zawsze te same.
function ReadMacPaintInfo(const APath: string; AFileSize: Int64;
  out ALines: TArray<string>): Boolean;
begin
  Result := ContentExt(APath) = '.pntg';
  if not Result then Exit;
  SetLength(ALines, cInfoLines);
  ALines[0] := Format(T('Palette (%d colours)'), [2]);
  ALines[1] := SizeText(576, 720, AFileSize);
  ALines[2] := 'MacPaint';
end;

// Formaty retro (ZX, Koala, Degas, NEOchrome, MacPaint), TGA, SVG, PCX, Photo CD, PICT i IFF
// ILBM nie maja miniatury powloki Windows - dekodujemy je tym samym czytnikiem
// co przy otwieraniu.
function DecodedThumbnail(const APath: string; ASize: Integer): TBitmap;
var
  Ext: string;
  Dummy: TBitmap;
begin
  Result := nil;
  Ext := ContentExt(APath);
  if (Ext <> '.pict') and (Ext <> '.pntg') then
    Ext := LowerCase(ExtractFileExt(APath));
  if (Ext <> '.scr') and (Ext <> '.koa') and not IsDegasExt(Ext) and
     (Ext <> '.neo') and (Ext <> '.tga') and (Ext <> '.svg') and
     (Ext <> '.pcd') and (Ext <> '.pcx') and (Ext <> '.pcc') and
     (Ext <> '.iff') and (Ext <> '.ilbm') and (Ext <> '.lbm') and
     (Ext <> '.pict') and (Ext <> '.pntg') then Exit;
  try
    if Ext = '.svg' then
      Result := LoadSvgThumbnail(APath, ASize)
    else if (Ext = '.iff') or (Ext = '.ilbm') or (Ext = '.lbm') then
      Result := LoadILBM(APath)
    else if (Ext = '.pcd') or (Ext = '.pcx') or (Ext = '.pcc') then
      Result := LoadPcdPcx(APath, True)
    else if Ext = '.pict' then
      Result := LoadPict(APath)
    else if Ext = '.tga' then
      Result := LoadTGAImage(APath, False, Dummy)
    else
      Result := LoadRetroImage(APath);
  except
    FreeAndNil(Result);
  end;
end;

// Miniatura z powloki Windows (ta sama co w Eksploratorze, z jego pamieci
// podrecznej). nil - brak miniatury (np. IFF bez rozszerzenia powloki).
function ShellThumbnail(const APath: string; ASize: Integer): TBitmap;
var
  Factory: IShellItemImageFactory;
  HBmp: HBITMAP;
  Sz: TSize;
  Y, X: Integer;
  P: PByte;
  AnyAlpha, AnyTransp: Boolean;
begin
  Result := nil;
  if ASize < 8 then Exit;
  if Failed(SHCreateItemFromParsingName(PChar(APath), nil,
    IID_IShellItemImageFactory, Factory)) then Exit;
  Sz.cx := ASize;
  Sz.cy := ASize;
  HBmp := 0;
  if Failed(Factory.GetImage(Sz, SIIGBF_RESIZETOFIT or SIIGBF_THUMBNAILONLY, HBmp)) or
     (HBmp = 0) then Exit;
  Result := TBitmap.Create;
  try
    Result.Handle := HBmp;
    // 32 bity: kanal alfa bywa caly zerowy (zdjecia bez przezroczystosci) -
    // wtedy rysowanie z alfa daloby pusty prostokat; przezroczystosc tylko,
    // gdy alfa jest i nie wszedzie 255 (PNG z przezroczystoscia).
    if Result.PixelFormat = pf32bit then
    begin
      AnyAlpha := False;
      AnyTransp := False;
      for Y := 0 to Result.Height - 1 do
      begin
        P := Result.ScanLine[Y];
        for X := 0 to Result.Width - 1 do
        begin
          if P[3] <> 0 then AnyAlpha := True;
          if P[3] <> 255 then AnyTransp := True;
          Inc(P, 4);
        end;
      end;
      if AnyAlpha and AnyTransp then
        Result.AlphaFormat := afPremultiplied
      else
        Result.AlphaFormat := afIgnored;
    end;
  except
    FreeAndNil(Result);
  end;
end;

{ TOpenImageDialog }

constructor TOpenImageDialog.Create(AOwner: TComponent);
var
  I: Integer;
begin
  inherited Create(AOwner);
  FPanel := TPanel.Create(Self);
  FPanel.Name := 'OpenImagePanel';
  FPanel.Caption := '';
  FPanel.BevelOuter := bvNone;
  FPanel.BorderWidth := 0;

  FGroup := TGroupBox.Create(Self);
  FGroup.Parent := FPanel;

  for I := 0 to cInfoLines - 1 do
  begin
    FInfo[I] := TLabel.Create(Self);
    FInfo[I].Parent := FGroup;
    FInfo[I].AutoSize := False;
    FInfo[I].EllipsisPosition := epEndEllipsis;
    FInfo[I].StyleElements := [seClient, seBorder];
    FInfo[I].Caption := '';
  end;

  FThumbBox := TPaintBox.Create(Self);
  FThumbBox.Parent := FGroup;
  FThumbBox.OnPaint := ThumbPaint;

  FChkPartial := TCheckBox.Create(Self);
  FChkPartial.Parent := FPanel;
end;

destructor TOpenImageDialog.Destroy;
begin
  FThumb.Free;
  inherited;
end;

function TOpenImageDialog.Execute(ParentWnd: HWND): Boolean;
begin
  Template := 'OPENIMAGEDLG';
  Result := inherited Execute(ParentWnd);
end;

// Polozenie kontrolki okna plikow we wspolrzednych naszego okna-dziecka
// (jak TOpenTextFileDialog.GetDlgItemRect, Vcl.ExtDlgs.pas).
function TOpenImageDialog.DlgItemRect(AItem: Integer): TRect;
var
  Wnd: HWND;
begin
  Result := Rect(0, 0, 0, 0);
  Wnd := GetDlgItem(GetParent(Handle), AItem);
  if Wnd = 0 then Exit;
  GetWindowRect(Wnd, Result);
  MapWindowPoints(0, Handle, Result, 2);
end;

// Uklad z czcionki programu: linia tekstu TH, odstep Gap (jak CtrlGap
// w TFotoForm). Miniatura po prawej w ramce, na wysokosc wierszy informacji.
procedure TOpenImageDialog.LayoutPanel;
var
  Bmp: TBitmap;
  TH, Gap, TextLeft, ThumbH, ThumbW, LineW, I, ChkW: Integer;
begin
  Bmp := TBitmap.Create;
  try
    Bmp.Canvas.Font.Assign(FPanel.Font);
    TH := Bmp.Canvas.TextHeight('Wg');
    ChkW := Bmp.Canvas.TextWidth(FChkPartial.Caption);
  finally
    Bmp.Free;
  end;
  Gap := 4;

  FGroup.SetBounds(0, 0, FPanel.ClientWidth, TH + Gap + cInfoLines * TH + Gap * 3);
  ThumbH := cInfoLines * TH;
  ThumbW := ThumbH * 16 div 9;
  FThumbBox.SetBounds(FGroup.ClientWidth - Gap * 3 - ThumbW, TH + Gap, ThumbW, ThumbH);
  TextLeft := Gap * 3;
  LineW := Max(TH, FThumbBox.Left - Gap * 3 - TextLeft);
  for I := 0 to cInfoLines - 1 do
    FInfo[I].SetBounds(TextLeft, TH + Gap + I * TH, LineW, TH);

  FChkPartial.SetBounds(0, FGroup.Top + FGroup.Height + Gap,
    ChkW + GetSystemMetrics(SM_CXMENUCHECK) + Gap * 3, TH + Gap);
end;

// Panel od lewej jak etykieta "Nazwa pliku", do prawej krawedzi przycisku
// Otworz. Wolane w DoShow i przy kazdej zmianie rozmiaru okna (WM_SIZE):
// w DoShow Windows nie ulozyl jeszcze przyciskow, a okno pamieta rozmiar
// i daje sie rozciagac - ramka zostawala waska (2026-12-15).
// Gora liczona od dolu okna (FReserveH): stc32 z szablonu nie przesuwa sie
// przy zmianie rozmiaru i ramka nachodzila na pola okna (2026-12-27).
procedure TOpenImageDialog.PlacePanel;
var
  R, LabelRect, OKRect: TRect;
begin
  GetClientRect(Handle, R);
  LabelRect := DlgItemRect(stc3);
  OKRect := DlgItemRect(IDOK);
  if LabelRect.Right > LabelRect.Left then R.Left := LabelRect.Left;
  if OKRect.Right > OKRect.Left then R.Right := OKRect.Right;
  R.Top := R.Bottom - FReserveH + 4;
  Dec(R.Bottom, 4);
  if (R.Right <= R.Left) or (R.Bottom <= R.Top) then Exit;
  FPanel.BoundsRect := R;
  LayoutPanel;
end;

// Windows przy zmianie rozmiaru okna plikow przesuwa swoje kontrolki, ale
// naszego okna-dziecka nie powieksza i nie wysyla mu WM_SIZE (sprawdzone
// 2026-12-27) - rozmiar dopasowywany tutaj, a ramke uklada potem WM_SIZE
// dziecka (WndProc).
procedure TOpenImageDialog.FitToDialog;
var
  R: TRect;
begin
  if Handle = 0 then Exit;
  GetClientRect(GetParent(Handle), R);
  if (R.Right <= 0) or (R.Bottom <= 0) then Exit;
  SetWindowPos(Handle, 0, 0, 0, R.Right, R.Bottom,
    SWP_NOMOVE or SWP_NOZORDER or SWP_NOACTIVATE);
end;

// Podpiete pod okno plikow w DoShow; najpierw uklada Windows, potem my.
function OpenDlgSubclassProc(Wnd: HWND; Msg: UINT; WP: WPARAM; LP: LPARAM;
  uIdSubclass: UINT_PTR; dwRefData: DWORD_PTR): LRESULT; stdcall;
begin
  Result := DefSubclassProc(Wnd, Msg, WP, LP);
  case Msg of
    WM_SIZE:
      if WP <> SIZE_MINIMIZED then
        TOpenImageDialog(dwRefData).FitToDialog;
    WM_NCDESTROY:
      RemoveWindowSubclass(Wnd, @OpenDlgSubclassProc, uIdSubclass);
  end;
end;

procedure TOpenImageDialog.WndProc(var Message: TMessage);
begin
  inherited WndProc(Message);
  if (Message.Msg = WM_SIZE) and (FPanel <> nil) and (FPanel.ParentWindow <> 0) then
  begin
    PlacePanel;
    FPanel.Invalidate;
  end;
end;

procedure TOpenImageDialog.DoShow;
var
  I: Integer;
  R: TRect;
begin
  // miejsce pod standardowymi kontrolkami, stale przy kazdym rozmiarze okna
  GetClientRect(Handle, R);
  FReserveH := R.Bottom - GetStaticRect.Bottom;
  FPanel.Font.Assign(Application.DefaultFont);
  FGroup.Caption := T('File information');
  FChkPartial.Caption := T('Partial load');
  FChkPartial.Checked := FPartialLoad;
  // okno-dziecko z szablonu nie ma WS_CLIPCHILDREN: przy kazdej zmianie rozmiaru
  // zamalowywalo tlem panel, zanim ten sie odrysowal (migotanie, 2026-12-27)
  SetWindowLong(Handle, GWL_STYLE,
    GetWindowLong(Handle, GWL_STYLE) or Integer(WS_CLIPCHILDREN));
  FPanel.ParentWindow := Handle;
  if TStyleManager.IsCustomStyleActive and (shDialogs in TStyleManager.SystemHooks) then
    FPanel.Color := StyleServices.GetStyleColor(scWindow)
  else
    FPanel.Color := clBtnFace;
  // Bez migotania: przy motywie ramke buforuje sam motyw, przy stylu Windows
  // wlaczamy bufor tutaj. FPanel NIE moze miec DoubleBuffered: ramka i pole
  // biora od niego tlo i wychodzily biale (2026-12-27).
  FGroup.ParentBackground := TStyleManager.IsCustomStyleActive;
  FGroup.DoubleBuffered := not TStyleManager.IsCustomStyleActive;
  // etykiety bez seFont rysuja kolorem z Font.Color (czarny clWindowText);
  // okna programu dostaja kolor z motywu w ApplyThemeLabelColors (fMain.pas),
  // ten panel nie jest formularzem, wiec kolor nadawany tutaj
  if StyleServices.Enabled then
    for I := 0 to cInfoLines - 1 do
      FInfo[I].Font.Color := StyleServices.GetStyleFontColor(sfTextLabelNormal);
  PlacePanel;
  SetWindowSubclass(GetParent(Handle), @OpenDlgSubclassProc, 1, DWORD_PTR(Self));
  FShownFile := '';
  ClearInfo;
  inherited DoShow;
end;

// Stan pola z okna (BM_GETCHECK), w chwili Otworz (CDN_FILEOK): przy motywie
// VCL okno plikow stylizuje mechanizm okien systemowych (shDialogs) i klikniecie
// zaznacza pole na ekranie, ale nie dociera do FChkPartial.Checked - przy
// stylu "Windows" dzialalo, przy motywach okno wyboru obszaru sie nie otwieralo.
function TOpenImageDialog.DoCanClose: Boolean;
begin
  if FChkPartial.HandleAllocated then
    FPartialLoad := SendMessage(FChkPartial.Handle, BM_GETCHECK, 0, 0) = BST_CHECKED
  else
    FPartialLoad := FChkPartial.Checked;
  Result := inherited DoCanClose;
end;

procedure TOpenImageDialog.ClearInfo;
var
  I: Integer;
begin
  for I := 0 to cInfoLines - 1 do
    FInfo[I].Caption := '';
  FreeAndNil(FThumb);
  FThumbBox.Invalidate;
end;

procedure TOpenImageDialog.ShowInfo(const AFile: string);
var
  Lines: TArray<string>;
  Data: TWin32FileAttributeData;
  Size: Int64;
  Age: TDateTime;
  I: Integer;
begin
  ClearInfo;
  if not GetFileAttributesEx(PChar(AFile), GetFileExInfoStandard, @Data) then Exit;
  Size := Int64(Data.nFileSizeHigh) shl 32 or Data.nFileSizeLow;

  if not ReadWICInfo(AFile, Size, Lines) then
    if not ReadILBMInfo(AFile, Size, Lines) then
      if not ReadPcdPcxInfo(AFile, Size, Lines) then
        if not ReadPictInfo(AFile, Size, Lines) then
          if not ReadMacPaintInfo(AFile, Size, Lines) then
            if not ReadTGAInfo(AFile, Size, Lines) then
              if not ReadSvgInfo(AFile, Size, Lines) then
              begin
                SetLength(Lines, cInfoLines);
                Lines[1] := FormatFloat('#,##0', Round(Size / 1024)) + ' KB';
              end;
  if FileAge(AFile, Age) then
    Lines[4] := FormatDateTime('ddddd hh:nn:ss', Age);
  for I := 0 to cInfoLines - 1 do
    FInfo[I].Caption := Lines[I];

  FThumb := DecodedThumbnail(AFile, Max(FThumbBox.Width, FThumbBox.Height));
  if FThumb = nil then
    FThumb := ShellThumbnail(AFile, Max(FThumbBox.Width, FThumbBox.Height));
  FThumbBox.Invalidate;
end;

procedure TOpenImageDialog.DoSelectionChange;
var
  F: string;
begin
  F := FileName;
  if F <> FShownFile then
  begin
    FShownFile := F;
    if (F <> '') and FileExists(F) then
      ShowInfo(F)
    else
      ClearInfo;
  end;
  inherited DoSelectionChange;
end;

// Miniatura wpisana w pole z zachowaniem proporcji, wysrodkowana.
procedure TOpenImageDialog.ThumbPaint(Sender: TObject);
var
  C: TCanvas;
  BoxW, BoxH, W, H: Integer;
  Scale: Double;
  Dst: TRect;
begin
  C := FThumbBox.Canvas;
  BoxW := FThumbBox.Width;
  BoxH := FThumbBox.Height;
  C.Brush.Color := FPanel.Color;
  C.FillRect(Rect(0, 0, BoxW, BoxH));
  if (FThumb = nil) or (FThumb.Width = 0) or (FThumb.Height = 0) then Exit;
  Scale := Min(1.0, Min(BoxW / FThumb.Width, BoxH / FThumb.Height));
  W := Max(1, Round(FThumb.Width * Scale));
  H := Max(1, Round(FThumb.Height * Scale));
  Dst := Bounds((BoxW - W) div 2, (BoxH - H) div 2, W, H);
  if (W = FThumb.Width) and (H = FThumb.Height) then
    C.Draw(Dst.Left, Dst.Top, FThumb)
  else
  begin
    SetStretchBltMode(C.Handle, HALFTONE);
    C.StretchDraw(Dst, FThumb);
  end;
end;

end.
