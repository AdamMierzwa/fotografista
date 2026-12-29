unit frmFileInfoDlg;

interface

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Generics.Collections, System.IOUtils, System.UITypes,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  Vcl.StdCtrls, Vcl.ExtCtrls,
  Winapi.ActiveX,
  Winapi.GDIPAPI, Winapi.GDIPOBJ,
  uI18n, uTitleBar, uImageIO, uRetro;

type
  TfrmFileInfo = class(TFotoForm)
    Memo: TMemo;
    pnlBottom: TPanel;
    btnCopy: TButton;
    btnMap: TButton;
    btnStreet: TButton;
    btnClose: TButton;
    procedure btnCopyClick(Sender: TObject);
    procedure btnMapClick(Sender: TObject);
    procedure btnStreetClick(Sender: TObject);
    procedure btnCloseClick(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  private
    // miejsce zdjecia z EXIF w stopniach (polnoc i wschod dodatnie);
    // przyciski mapy i ulicy czynne tylko wtedy, gdy plik je ma
    FLat, FLon: Double;
    FDir: Double;   // kierunek aparatu w stopniach; -1 = brak w pliku
    procedure OpenPage(const AUrl: string);
  public
    procedure RefitButtons; override;
    // AICCState: stan zapamietany przy otwarciu pliku (nie biezaca opcja)
    // AFragmentOf: plik, z ktorego wycieto fragment (AFilePath jest wtedy
    // pusta); obie puste = obraz wklejony ze schowka
    // ADpi: DPI obrazu w programie (Korektor > Zmien DPI); 0 = z pliku
    procedure ShowFileInfo(const AFilePath: string; const ABitmap: TBitmap;
      AICCState: TICCState; const AFragmentOf: string = ''; ADpi: Integer = 0);
  end;

implementation

{$R *.dfm}

uses
  Winapi.ShellAPI, Vcl.Clipbrd, uFormatDetails, uPhotoExtras;

type
  TExifRational = packed record Num, Den: Cardinal; end;
  PExifRational = ^TExifRational;
  TExifSRational = packed record Num, Den: Integer; end;
  PExifSRational = ^TExifSRational;
  TRGBTriple = packed record
    B: Byte;
    G: Byte;
    R: Byte;
  end;
  PRGBTriple = ^TRGBTriple;
  PRGBTripleArray = ^TRGBTripleArray;
  TRGBTripleArray = array[0..MaxInt div SizeOf(TRGBTriple) - 1] of TRGBTriple;

// Nazwy znaczników po angielsku (decyzja: EXIF to słownictwo specjalistów, bez
// tłumaczeń). Numery z Winapi.GDIPAPI (PropertyTag*) i specyfikacji EXIF 2.3.
// Nieznany znacznik - pusty tekst, wiersz pokazuje sam numer.
function TagName(ATag: PROPID): string;
begin
  case ATag of
    // GPS (GDI+ podaje je z własnego IFD, numery zaczynają się od 0)
    $0000: Result := 'GPS version';
    $0001: Result := 'GPS latitude ref';
    $0002: Result := 'GPS latitude';
    $0003: Result := 'GPS longitude ref';
    $0004: Result := 'GPS longitude';
    $0005: Result := 'GPS altitude ref';
    $0006: Result := 'GPS altitude';
    $0007: Result := 'GPS time (UTC)';
    $0008: Result := 'GPS satellites';
    $0009: Result := 'GPS status';
    $000A: Result := 'GPS measure mode';
    $000B: Result := 'GPS DOP';
    $000C: Result := 'GPS speed ref';
    $000D: Result := 'GPS speed';
    $000E: Result := 'GPS track ref';
    $000F: Result := 'GPS track';
    $0010: Result := 'GPS image direction ref';
    $0011: Result := 'GPS image direction';
    $0012: Result := 'GPS map datum';
    $0013: Result := 'GPS dest latitude ref';
    $0014: Result := 'GPS dest latitude';
    $0015: Result := 'GPS dest longitude ref';
    $0016: Result := 'GPS dest longitude';
    $0017: Result := 'GPS dest bearing ref';
    $0018: Result := 'GPS dest bearing';
    $0019: Result := 'GPS dest distance ref';
    $001A: Result := 'GPS dest distance';
    $001B: Result := 'GPS processing method';
    $001C: Result := 'GPS area information';
    $001D: Result := 'GPS date';
    $001E: Result := 'GPS differential';
    $001F: Result := 'GPS horizontal error';
    $00FE: Result := 'Subfile type';
    $00FF: Result := 'Old subfile type';
    $0100: Result := 'Image width';
    $0101: Result := 'Image height';
    $0102: Result := 'Bits per sample';
    $0103: Result := 'Compression';
    $0106: Result := 'Photometric interpretation';
    $0107: Result := 'Thresholding';
    $0108: Result := 'Cell width';
    $0109: Result := 'Cell height';
    $010A: Result := 'Fill order';
    $010D: Result := 'Document name';
    $010E: Result := 'Image description';
    $010F: Result := 'Camera make';
    $0110: Result := 'Camera model';
    $0111: Result := 'Strip offsets';
    $0112: Result := 'Orientation';
    $0115: Result := 'Samples per pixel';
    $0116: Result := 'Rows per strip';
    $0117: Result := 'Strip byte counts';
    $0118: Result := 'Min sample value';
    $0119: Result := 'Max sample value';
    $011A: Result := 'X resolution';
    $011B: Result := 'Y resolution';
    $011C: Result := 'Planar configuration';
    $0128: Result := 'Resolution unit';
    $012D: Result := 'Transfer function';
    $0131: Result := 'Software';
    $0132: Result := 'File date/time';
    $013B: Result := 'Artist';
    $013C: Result := 'Host computer';
    $013D: Result := 'Predictor';
    $013E: Result := 'White point';
    $013F: Result := 'Primary chromaticities';
    $0183: Result := 'Transfer range';
    $0190: Result := 'Copyright';
    $0200: Result := 'JPEG process';
    // 0x0201/0x0202 w EXIF wskazują miniaturę JPEG (położenie i długość)
    $0201: Result := 'Thumbnail offset';
    $0202: Result := 'Thumbnail length';
    $0203: Result := 'JPEG restart interval';
    $0205: Result := 'JPEG lossless predictors';
    $0211: Result := 'YCbCr coefficients';
    $0212: Result := 'YCbCr subsampling';
    $0213: Result := 'YCbCr positioning';
    $0214: Result := 'Reference black/white';
    $0301: Result := 'Gamma';
    $0302: Result := 'ICC profile descriptor';
    $0303: Result := 'sRGB rendering intent';
    $0320: Result := 'Image title';
    $828E: Result := 'CFA pattern';
    $8298: Result := 'Copyright holder';
    $829A: Result := 'Exposure time';
    $829D: Result := 'F-number';
    $83BB: Result := 'IPTC/NAA';
    $8769: Result := 'Exif IFD';
    $8773: Result := 'ICC profile';
    $8822: Result := 'Exposure program';
    $8824: Result := 'Spectral sensitivity';
    $8825: Result := 'GPS IFD';
    $8827: Result := 'ISO speed';
    $8828: Result := 'OECF';
    $8829: Result := 'Interlace';
    // 0x8830-0x8833 według EXIF 2.3 (dawne nazwy z TIFF/EP były błędne)
    $8830: Result := 'Sensitivity type';
    $8831: Result := 'Standard output sensitivity';
    $8832: Result := 'Recommended exposure index';
    $8833: Result := 'ISO speed (EXIF 2.3)';
    $9000: Result := 'Exif version';
    $9003: Result := 'Date/time original';
    $9004: Result := 'Date/time digitized';
    $9010: Result := 'Time zone offset';
    $9011: Result := 'Time zone offset original';
    $9012: Result := 'Time zone offset digitized';
    $9101: Result := 'Components configuration';
    $9102: Result := 'Compressed bits per pixel';
    $9201: Result := 'Shutter speed value';
    $9202: Result := 'Aperture value';
    $9203: Result := 'Brightness value';
    $9204: Result := 'Exposure bias';
    $9205: Result := 'Max aperture';
    $9206: Result := 'Subject distance';
    $9207: Result := 'Metering mode';
    $9208: Result := 'Light source';
    $9209: Result := 'Flash';
    $920A: Result := 'Focal length';
    $920B: Result := 'Flash energy';
    $920C: Result := 'Spatial frequency response';
    $920D: Result := 'Noise';
    $9211: Result := 'Image number';
    $9212: Result := 'Security classification';
    $9213: Result := 'Image history';
    $9214: Result := 'Subject area';
    $927C: Result := 'Maker note';
    $9286: Result := 'User comment';
    $9290: Result := 'Subsec time';
    $9291: Result := 'Subsec time original';
    $9292: Result := 'Subsec time digitized';
    $A000: Result := 'FlashPix version';
    $A001: Result := 'Color space';
    $A002: Result := 'Exif image width';
    $A003: Result := 'Exif image height';
    $A004: Result := 'Related sound file';
    $A005: Result := 'Exif interoperability IFD';
    $A20B: Result := 'Flash energy';
    $A20C: Result := 'Spatial frequency response';
    $A20E: Result := 'Focal plane X resolution';
    $A20F: Result := 'Focal plane Y resolution';
    $A210: Result := 'Focal plane resolution unit';
    $A214: Result := 'Subject location';
    $A215: Result := 'Exposure index';
    $A217: Result := 'Sensing method';
    $A300: Result := 'File source';
    $A301: Result := 'Scene type';
    $A302: Result := 'CFA pattern';
    $A401: Result := 'Custom rendered';
    $A402: Result := 'Exposure mode';
    $A403: Result := 'White balance';
    $A404: Result := 'Digital zoom ratio';
    $A405: Result := 'Focal length in 35mm';
    $A406: Result := 'Scene capture type';
    $A407: Result := 'Gain control';
    $A408: Result := 'Contrast';
    $A409: Result := 'Saturation';
    $A40A: Result := 'Sharpness';
    $A40B: Result := 'Device settings description';
    $A40C: Result := 'Subject distance range';
    $A420: Result := 'Image unique ID';
    $A430: Result := 'Camera owner name';
    $A431: Result := 'Body serial number';
    $A432: Result := 'Lens specification';
    $A433: Result := 'Lens make';
    $A434: Result := 'Lens model';
    $A435: Result := 'Lens serial number';
    $A500: Result := 'Gamma';
    // GDI+: miniatura zapisana w pliku i dane wewnętrzne kodeka
    $5001: Result := 'Resolution X unit';
    $5002: Result := 'Resolution Y unit';
    $5010: Result := 'JPEG quality';
    $5011: Result := 'Grid size';
    $5012: Result := 'Thumbnail format';
    $5013: Result := 'Thumbnail width';
    $5014: Result := 'Thumbnail height';
    $5015: Result := 'Thumbnail colour depth';
    $5016: Result := 'Thumbnail planes';
    $5017: Result := 'Thumbnail raw bytes';
    $5018: Result := 'Thumbnail size';
    $5019: Result := 'Thumbnail compressed size';
    $501A: Result := 'Colour transfer function';
    $501B: Result := 'Thumbnail data';
    $5020: Result := 'Thumbnail image width';
    $5021: Result := 'Thumbnail image height';
    $5022: Result := 'Thumbnail bits per sample';
    $5023: Result := 'Thumbnail compression';
    $5024: Result := 'Thumbnail photometric interpretation';
    $5025: Result := 'Thumbnail image description';
    $5026: Result := 'Thumbnail camera make';
    $5027: Result := 'Thumbnail camera model';
    $5028: Result := 'Thumbnail strip offsets';
    $5029: Result := 'Thumbnail orientation';
    $502A: Result := 'Thumbnail samples per pixel';
    $502B: Result := 'Thumbnail rows per strip';
    $502C: Result := 'Thumbnail strip byte counts';
    $502D: Result := 'Thumbnail X resolution';
    $502E: Result := 'Thumbnail Y resolution';
    $502F: Result := 'Thumbnail planar configuration';
    $5030: Result := 'Thumbnail resolution unit';
    $5031: Result := 'Thumbnail transfer function';
    $5032: Result := 'Thumbnail software';
    $5033: Result := 'Thumbnail date/time';
    $5034: Result := 'Thumbnail artist';
    $5035: Result := 'Thumbnail white point';
    $5036: Result := 'Thumbnail primary chromaticities';
    $5037: Result := 'Thumbnail YCbCr coefficients';
    $5038: Result := 'Thumbnail YCbCr subsampling';
    $5039: Result := 'Thumbnail YCbCr positioning';
    $503A: Result := 'Thumbnail reference black/white';
    $503B: Result := 'Thumbnail copyright';
    // GDI+ spłaszcza IFD interoperacyjności do tych dwóch numerów
    $5041: Result := 'Interoperability index';
    $5042: Result := 'Interoperability version';
    $5100: Result := 'Frame delay';
    $5101: Result := 'Loop count';
    $5110: Result := 'Pixel unit';
    $5111: Result := 'Pixels per unit X';
    $5112: Result := 'Pixels per unit Y';
    $5113: Result := 'Palette histogram';
    $C4A5: Result := 'Print image matching (PIM)';
    $EA1C: Result := 'Pixel format';
    $EA1D: Result := 'Transformation';
    $EA1E: Result := 'Uncompressed';
    $EA1F: Result := 'Image type';
  else
    Result := '';
  end;
end;

// Znacznik 0x9209 to pole bitowe (EXIF 2.3): bit 0 - błysk, bity 1-2 - odbicie
// światła, bity 3-4 - tryb, bit 5 - aparat bez lampy, bit 6 - redukcja
// czerwonych oczu. Dawna wersja znała tylko 4 kody i myliła bity 5 i 6.
function FormatFlash(Val: Cardinal): string;
begin
  if (Val shr 5) and 1 <> 0 then
    Exit('No flash function');
  if Val and 1 <> 0 then
    Result := 'Fired'
  else
    Result := 'Did not fire';
  case (Val shr 3) and 3 of
    1: Result := Result + ', compulsory mode';
    2: Result := Result + ', suppressed';
    3: Result := Result + ', auto mode';
  end;
  case (Val shr 1) and 3 of
    2: Result := Result + ', return not detected';
    3: Result := Result + ', return detected';
  end;
  if (Val shr 6) and 1 <> 0 then
    Result := Result + ', red-eye reduction';
end;

// Liczby w wartościach EXIF zawsze z kropką dziesiętną (jak nazwy - po angielsku)
function ExifNum(V: Double): string;
var
  FS: TFormatSettings;
begin
  FS := TFormatSettings.Create;
  FS.DecimalSeparator := '.';
  FS.ThousandSeparator := ',';
  Result := FormatFloat('0.####', V, FS);
end;

// Ułamek EXIF: całkowity jako liczba (4718592/65536 -> 72), 1/x zostaje
// ułamkiem (czas naświetlania), reszta dziesiętnie (12/5 -> 2.4)
function RatStr(Num, Den: Int64): string;
begin
  if Den = 0 then
    Result := Format('%d/0', [Num])
  else if Num mod Den = 0 then
    Result := IntToStr(Num div Den)
  else if Num = 1 then
    Result := Format('1/%d', [Den])
  else
    Result := ExifNum(Num / Den);
end;

// Wszystkie wartości, nie tylko pierwsza (GPS ma trzy: stopnie, minuty, sekundy)
function FormatRational(Buf: PPropertyItem; var S: string): Boolean;
var
  I: Integer;
  R: PExifRational;
begin
  Result := False;
  if Buf.length < SizeOf(TExifRational) then Exit;
  S := '';
  R := PExifRational(Buf.value);
  for I := 0 to Integer(Buf.length div SizeOf(TExifRational)) - 1 do
  begin
    if I > 0 then S := S + ' ';
    S := S + RatStr(R.Num, R.Den);
    Inc(R);
  end;
  Result := True;
end;

function FormatSRational(Buf: PPropertyItem; var S: string): Boolean;
var
  I: Integer;
  R: PExifSRational;
begin
  Result := False;
  if Buf.length < SizeOf(TExifSRational) then Exit;
  S := '';
  R := PExifSRational(Buf.value);
  for I := 0 to Integer(Buf.length div SizeOf(TExifSRational)) - 1 do
  begin
    if I > 0 then S := S + ' ';
    S := S + RatStr(R.Num, R.Den);
    Inc(R);
  end;
  Result := True;
end;

// Wartość ułamka nr AIdx jako liczba; False, gdy brak albo mianownik 0
function RationalAt(Buf: PPropertyItem; AIdx: Integer; out V: Double): Boolean;
var
  R: PExifRational;
begin
  Result := False;
  if (Buf.type_ <> PropertyTagTypeRational) or
     (Cardinal(AIdx + 1) * SizeOf(TExifRational) > Buf.length) then Exit;
  R := PExifRational(Buf.value);
  Inc(R, AIdx);
  if R.Den = 0 then Exit;
  V := R.Num / R.Den;
  Result := True;
end;

// Współrzędna GPS: trzy ułamki (stopnie, minuty, sekundy), pokazywana jako
// 51° 32' 56.57" (51.549047°) - kierunek N/S/E/W stoi w osobnym wierszu
function FormatGpsCoord(Buf: PPropertyItem): string;
var
  D, M, S, Total, Rest: Double;
  Deg, Mins: Integer;
begin
  Result := '';
  if not (RationalAt(Buf, 0, D) and RationalAt(Buf, 1, M) and RationalAt(Buf, 2, S)) then
    Exit;
  Total := D + M / 60 + S / 3600;
  Deg := Trunc(Total);
  Rest := (Total - Deg) * 60;
  Mins := Trunc(Rest);
  Result := Format('%d° %d'' %s" (%s°)',
    [Deg, Mins, ExifNum(Round((Rest - Mins) * 6000) / 100), ExifNum(Round(Total * 1e6) / 1e6)]);
end;

// Współrzędna GPS w stopniach ze znakiem (S i W ujemne). False: brak znacznika
// albo kierunku, wartość spoza zakresu AMax. Minuty i sekundy bywają puste
// (0/0), gdy aparat zapisał ułamek stopnia.
function ReadGpsDegrees(AImg: TGPImage; ARef, ACoord: PROPID; const ADirs: string;
  AMax: Double; out AValue: Double): Boolean;
var
  Sz: UINT;
  Buf: PPropertyItem;
  M, S: Double;
  Dir: Char;
begin
  Result := False;
  AValue := 0;
  Dir := #0;
  Sz := AImg.GetPropertyItemSize(ARef);
  if Sz = 0 then Exit;
  GetMem(Buf, Sz);
  try
    if (AImg.GetPropertyItem(ARef, Sz, Buf) = Ok) and
       (Buf.type_ = PropertyTagTypeASCII) and (Buf.length > 0) then
      Dir := UpCase(Char(PByte(Buf.value)^));
  finally
    FreeMem(Buf);
  end;
  if (Dir = #0) or (Pos(Dir, ADirs) = 0) then Exit;

  Sz := AImg.GetPropertyItemSize(ACoord);
  if Sz = 0 then Exit;
  GetMem(Buf, Sz);
  try
    if (AImg.GetPropertyItem(ACoord, Sz, Buf) <> Ok) or
       not RationalAt(Buf, 0, AValue) then Exit;
    if RationalAt(Buf, 1, M) then
      AValue := AValue + M / 60;
    if RationalAt(Buf, 2, S) then
      AValue := AValue + S / 3600;
  finally
    FreeMem(Buf);
  end;
  Result := AValue <= AMax;
  if Dir = ADirs[2] then
    AValue := -AValue;
end;

// Kierunek, w który patrzył aparat (0 to północ); -1, gdy plik go nie podaje
function ReadGpsDirection(AImg: TGPImage): Double;
var
  Sz: UINT;
  Buf: PPropertyItem;
  D: Double;
begin
  Result := -1;
  Sz := AImg.GetPropertyItemSize($0011);
  if Sz = 0 then Exit;
  GetMem(Buf, Sz);
  try
    if (AImg.GetPropertyItem($0011, Sz, Buf) = Ok) and
       RationalAt(Buf, 0, D) and (D <= 360) then
      Result := D;
  finally
    FreeMem(Buf);
  end;
end;

// Czas GPS: trzy ułamki (godzina, minuta, sekunda) -> 11:05:10
function FormatGpsTime(Buf: PPropertyItem): string;
var
  H, M, S: Double;
begin
  Result := '';
  if not (RationalAt(Buf, 0, H) and RationalAt(Buf, 1, M) and RationalAt(Buf, 2, S)) then
    Exit;
  Result := Format('%.2d:%.2d:%.2d', [Trunc(H), Trunc(M), Trunc(S)]);
end;

// Liczby-kody zamienione na opis (specyfikacja EXIF 2.3); nieznany kod -> ''
function EnumText(ATag: PROPID; V: Cardinal): string;
const
  cOrient: array[1..8] of string = ('Horizontal (normal)', 'Mirror horizontal',
    'Rotate 180', 'Mirror vertical', 'Mirror horizontal and rotate 270 CW',
    'Rotate 90 CW', 'Mirror horizontal and rotate 90 CW', 'Rotate 270 CW');
  cProgram: array[0..8] of string = ('Not defined', 'Manual', 'Program AE',
    'Aperture-priority AE', 'Shutter speed priority AE', 'Creative (slow speed)',
    'Action (high speed)', 'Portrait', 'Landscape');
  cMetering: array[0..6] of string = ('Unknown', 'Average', 'Center-weighted average',
    'Spot', 'Multi-spot', 'Multi-segment', 'Partial');
  cSensing: array[1..8] of string = ('Not defined', 'One-chip colour area',
    'Two-chip colour area', 'Three-chip colour area', 'Colour sequential area', '',
    'Trilinear', 'Colour sequential linear');
  cGain: array[0..4] of string = ('None', 'Low gain up', 'High gain up',
    'Low gain down', 'High gain down');
  cLowHigh: array[0..2] of string = ('Normal', 'Low', 'High');
  cSoftHard: array[0..2] of string = ('Normal', 'Soft', 'Hard');
  cScene: array[0..3] of string = ('Standard', 'Landscape', 'Portrait', 'Night');
  cDistance: array[0..3] of string = ('Unknown', 'Macro', 'Close', 'Distant');
  // 0x8830 (EXIF 2.3): co oznacza liczba w znaczniku ISO 0x8827
  cSensitivity: array[0..7] of string = ('Unknown', 'Standard output sensitivity',
    'Recommended exposure index', 'ISO speed',
    'Standard output sensitivity and recommended exposure index',
    'Standard output sensitivity and ISO speed',
    'Recommended exposure index and ISO speed',
    'Standard output sensitivity, recommended exposure index and ISO speed');
begin
  Result := '';
  case ATag of
    $0112, $5029:
      if (V >= 1) and (V <= 8) then Result := cOrient[V];
    $0128, $5030, $A210:
      case V of
        1: Result := 'None';
        2: Result := 'inches';
        3: Result := 'cm';
      end;
    $0103, $5023:
      case V of
        1: Result := 'Uncompressed';
        6: Result := 'JPEG';
      end;
    $0213, $5039:
      case V of
        1: Result := 'Centered';
        2: Result := 'Co-sited';
      end;
    $8822:
      if V <= 8 then Result := cProgram[V];
    $8830:
      if V <= 7 then Result := cSensitivity[V];
    $9207:
      if V <= 6 then Result := cMetering[V]
      else if V = 255 then Result := 'Other';
    $9208:
      case V of
        0: Result := 'Unknown';
        1: Result := 'Daylight';
        2: Result := 'Fluorescent';
        3: Result := 'Tungsten (incandescent)';
        4: Result := 'Flash';
        9: Result := 'Fine weather';
        10: Result := 'Cloudy';
        11: Result := 'Shade';
        17: Result := 'Standard light A';
        18: Result := 'Standard light B';
        19: Result := 'Standard light C';
        20: Result := 'D55';
        21: Result := 'D65';
        22: Result := 'D75';
        23: Result := 'D50';
        24: Result := 'ISO studio tungsten';
        255: Result := 'Other';
      end;
    $A001:
      case V of
        1: Result := 'sRGB';
        2: Result := 'Adobe RGB';
        $FFFF: Result := 'Uncalibrated';
      end;
    $A217:
      if (V >= 1) and (V <= 8) then Result := cSensing[V];
    $A300:
      case V of
        1: Result := 'Film scanner';
        2: Result := 'Reflection print scanner';
        3: Result := 'Digital still camera';
      end;
    $A301:
      if V = 1 then Result := 'Directly photographed';
    $A401:
      case V of
        0: Result := 'Normal';
        1: Result := 'Custom';
      end;
    $A402:
      case V of
        0: Result := 'Auto';
        1: Result := 'Manual';
        2: Result := 'Auto bracket';
      end;
    $A403:
      case V of
        0: Result := 'Auto';
        1: Result := 'Manual';
      end;
    $A406:
      if V <= 3 then Result := cScene[V];
    $A407:
      if V <= 4 then Result := cGain[V];
    $A408, $A409:
      if V <= 2 then Result := cLowHigh[V];
    $A40A:
      if V <= 2 then Result := cSoftHard[V];
    $A40C:
      if V <= 3 then Result := cDistance[V];
    $0005:
      case V of
        0: Result := 'Above sea level';
        1: Result := 'Below sea level';
      end;
  end;
end;

function FormatValue(Buf: PPropertyItem): string;
var
  I: Integer;
  W: PWord;
  L: PCardinal;
begin
  // wynik typu string nie startuje pusty: bez tego Short/Long doklejały
  // wartość do tekstu z poprzedniego wywołania („iPhone 51”)
  Result := '';
  if Buf.value = nil then
    Exit('(nil)');

  case Buf.type_ of
    1: // Byte
      begin
        Result := '';
        for I := 0 to Buf.length - 1 do
        begin
          if I > 0 then Result := Result + ' ';
          Result := Result + IntToStr(PByte(Buf.value)[I]);
        end;
        if Length(Result) > 120 then
          Result := Copy(Result, 1, 120) + '... (' + IntToStr(Buf.length) + ' bytes)';
      end;

    2: // ASCII
      Result := string(PAnsiChar(Buf.value));

    3: // Short (WORD)
      begin
        W := PWord(Buf.value);
        for I := 0 to (Buf.length div SizeOf(Word)) - 1 do
        begin
          if I > 0 then Result := Result + ' ';
          Result := Result + IntToStr(W^);
          Inc(W);
        end;
      end;

    4: // Long (Cardinal)
      begin
        L := PCardinal(Buf.value);
        for I := 0 to (Buf.length div SizeOf(Cardinal)) - 1 do
        begin
          if I > 0 then Result := Result + ' ';
          Result := Result + IntToStr(L^);
          Inc(L);
        end;
      end;

    5: // Rational
      if not FormatRational(Buf, Result) then
        Result := '(invalid rational)';

    7: // Undefined
      begin
        Result := '';
        for I := 0 to Buf.length - 1 do
        begin
          if I > 0 then Result := Result + ' ';
          Result := Result + IntToHex(PByte(Buf.value)[I], 2);
        end;
        if Length(Result) > 120 then
          Result := Copy(Result, 1, 120) + '...';
      end;

    9: // SLONG
      begin
        Result := IntToStr(PInteger(Buf.value)^);
      end;

    10: // SRational
      if not FormatSRational(Buf, Result) then
        Result := '(invalid SRational)';

  else
    Result := Format('(type %d, %d bytes)', [Buf.type_, Buf.length]);
  end;
end;

function ReadBE32(P: PByte; Ofs: Cardinal): Cardinal;
begin
  Result := (Cardinal(P[Ofs]) shl 24) or (Cardinal(P[Ofs + 1]) shl 16) or
    (Cardinal(P[Ofs + 2]) shl 8) or Cardinal(P[Ofs + 3]);
end;

// Profil ICC (tag 0x8773): nazwa z tagu 'desc' zamiast zrzutu surowych bajtow
// (profil CMYK to ~650 KB). Typ tagu: v2 'desc' (textDescriptionType, Latin-1)
// albo v4 'mluc' (UTF-16BE, pierwszy rekord). Kazdy offset sprawdzany wobec
// dlugosci - uszkodzony profil daje sam rozmiar, nigdy odczyt poza buforem.
function FormatICCProfile(Buf: PPropertyItem): string;
var
  P, Tg: PByte;
  Len, Count, E, TagOfs, TagSize, N, K, StrLen, StrOfs: Cardinal;
  I: Integer;
  Space, Name: string;
begin
  Result := Format('%d bytes', [Buf.length]);
  if (Buf.value = nil) or (Buf.length < 132) then Exit;
  P := PByte(Buf.value);
  Len := Buf.length;

  // przestrzen danych profilu: bajty 16-19 naglowka ('RGB ', 'CMYK', 'GRAY')
  Space := '';
  for K := 16 to 19 do
    if (P[K] >= 32) and (P[K] < 127) then
      Space := Space + Char(P[K]);
  Space := Trim(Space);

  Name := '';
  Count := ReadBE32(P, 128);
  if Count <= (Len - 132) div 12 then
    for I := 0 to Integer(Count) - 1 do
    begin
      E := 132 + Cardinal(I) * 12;
      if not ((P[E] = Ord('d')) and (P[E + 1] = Ord('e')) and
              (P[E + 2] = Ord('s')) and (P[E + 3] = Ord('c'))) then
        Continue;
      TagOfs := ReadBE32(P, E + 4);
      TagSize := ReadBE32(P, E + 8);
      if (TagOfs >= Len) or (TagSize > Len - TagOfs) or (TagSize < 12) then
        Break;
      Tg := P + TagOfs;
      if (Tg[0] = Ord('d')) and (Tg[1] = Ord('e')) and
         (Tg[2] = Ord('s')) and (Tg[3] = Ord('c')) then
      begin
        // v2: +8 dlugosc ASCII z NUL, +12 tekst
        N := ReadBE32(Tg, 8);
        if N > TagSize - 12 then N := TagSize - 12;
        K := 0;
        while (K < N) and (Tg[12 + K] <> 0) do
        begin
          Name := Name + Char(Tg[12 + K]);
          Inc(K);
        end;
      end
      else if (Tg[0] = Ord('m')) and (Tg[1] = Ord('l')) and
              (Tg[2] = Ord('u')) and (Tg[3] = Ord('c')) and (TagSize >= 28) and
              (ReadBE32(Tg, 8) > 0) then
      begin
        // v4: pierwszy rekord - +20 dlugosc w bajtach, +24 offset od poczatku tagu
        StrLen := ReadBE32(Tg, 20);
        StrOfs := ReadBE32(Tg, 24);
        if (StrOfs < TagSize) and (StrLen <= TagSize - StrOfs) then
        begin
          K := 0;
          while K + 1 < StrLen do
          begin
            if (Tg[StrOfs + K] = 0) and (Tg[StrOfs + K + 1] = 0) then Break;
            Name := Name + Char((Word(Tg[StrOfs + K]) shl 8) or Tg[StrOfs + K + 1]);
            Inc(K, 2);
          end;
        end;
      end;
      Break;
    end;

  Name := Trim(Name);
  if Name <> '' then
    Result := Format('%s (%s, %d bytes)', [Name, Space, Len])
  else
    Result := Format('%s, %d bytes', [Space, Len]);
end;

// Wymiary JPEG-a miniatury z nagłówka SOF (GDI+ nie podaje ich osobno)
function JpegDimensions(P: PByte; Len: Cardinal; out W, H: Word): Boolean;
var
  I: Cardinal;
  Marker: Byte;
  SegLen: Cardinal;
begin
  Result := False;
  W := 0;
  H := 0;
  if (P = nil) or (Len < 4) or (P[0] <> $FF) or (P[1] <> $D8) then Exit;
  I := 2;
  while I + 1 < Len do
  begin
    if P[I] <> $FF then
    begin
      Inc(I);
      Continue;
    end;
    while (I < Len) and (P[I] = $FF) do
      Inc(I);
    if I >= Len then Exit;
    Marker := P[I];
    Inc(I);
    if Marker = $D9 then Exit;
    if (Marker = $01) or ((Marker >= $D0) and (Marker <= $D7)) then
      Continue;
    if I + 1 >= Len then Exit;
    SegLen := (Cardinal(P[I]) shl 8) or P[I + 1];
    if SegLen < 2 then Exit;
    if ((Marker >= $C0) and (Marker <= $C3)) or
       ((Marker >= $C5) and (Marker <= $C7)) or
       ((Marker >= $C9) and (Marker <= $CB)) or
       ((Marker >= $CD) and (Marker <= $CF)) then
    begin
      if I + 6 >= Len then Exit;
      H := (Word(P[I + 3]) shl 8) or P[I + 4];
      W := (Word(P[I + 5]) shl 8) or P[I + 6];
      Result := (W > 0) and (H > 0);
      Exit;
    end;
    if Marker = $DA then Exit;
    Inc(I, SegLen);
  end;
end;

// Zakres obiektywu (0xA432): najkrótsza i najdłuższa ogniskowa, jasność przy
// każdej z nich; 0/0 - nieznana. 'mm' i 'f/' jak na obudowie: 24–70 mm f/2.8.
// Pusty tekst, gdy nie ma ogniskowej - wiersz jest wtedy pomijany.
function FormatLensSpec(Buf: PPropertyItem): string;

  function Range(AIdx: Integer): string;
  var
    A, B: Double;
    S1, S2: string;
  begin
    if not RationalAt(Buf, AIdx, A) then A := 0;
    if not RationalAt(Buf, AIdx + 1, B) then B := 0;
    if A <= 0 then A := B;
    if B <= 0 then B := A;
    if A <= 0 then Exit('');
    S1 := ExifNum(Round(A * 100) / 100);
    S2 := ExifNum(Round(B * 100) / 100);
    if S1 = S2 then
      Result := S1
    else
      Result := S1 + '–' + S2;
  end;

var
  F: string;
begin
  Result := Range(0);
  if Result = '' then Exit;
  Result := Result + ' mm';
  F := Range(2);
  if F <> '' then
    Result := Result + ' f/' + F;
end;

// Wartość znacznika do okna: przypadki szczególne, opisy kodów, jednostki;
// reszta przez FormatValue
function FormatTag(Buf: PPropertyItem): string;
var
  P: PByte;
  I: Integer;
  V: Cardinal;
  HasV: Boolean;
  Apex: Double;
  R: PExifRational;
  D: Int64;
  TW, TH: Word;
begin
  if (Buf.value = nil) or (Buf.length = 0) then
    Exit(FormatValue(Buf));
  P := PByte(Buf.value);

  if (Buf.id = $9209) and (Buf.type_ = 3) and (Buf.length >= 2) then
    Exit(FormatFlash(PWord(Buf.value)^));
  if Buf.id = $8773 then
    Exit(FormatICCProfile(Buf));
  if (Buf.id = $A432) and (Buf.type_ = 5) and (Buf.length >= 32) then
    Exit(FormatLensSpec(Buf));
  // wersja GPS: cztery bajty, zapisywane z kropkami (2.3.0.0)
  if (Buf.id = $0000) and (Buf.type_ = 1) and (Buf.length = 4) then
    Exit(Format('%d.%d.%d.%d', [P[0], P[1], P[2], P[3]]));

  // miniatura: same bajty obrazka nic nie mówią - rodzaj, wymiary i rozmiar
  if Buf.id = $501B then
  begin
    if (Buf.length >= 2) and (P[0] = $FF) and (P[1] = $D8) then
    begin
      if JpegDimensions(P, Buf.length, TW, TH) then
        Exit(Format('JPEG, %d×%d, %d bytes', [TW, TH, Buf.length]))
      else
        Exit(Format('JPEG, %d bytes', [Buf.length]));
    end
    else
      Exit(Format('%d bytes', [Buf.length]));
  end;

  // Maker note i PrintIM to zrzuty producenta - liczy się rozmiar, nie bajty
  if (Buf.id = $927C) or (Buf.id = $C4A5) then
    Exit(Format('%d bytes', [Buf.length]));

  case Buf.id of
    $0002, $0004, $0014, $0016: Result := FormatGpsCoord(Buf);
    $0007: Result := FormatGpsTime(Buf);
  else
    Result := '';
  end;
  if Result <> '' then Exit;

  // APEX (0x9201 czas, 0x9202/0x9205 przysłona): wartość logarytmiczna, obok
  // niej to, co zna fotograf - 9.5565 (1/753 s), 2.5261 (f/2.4)
  if (Buf.id = $9201) and (Buf.type_ = 10) and (Buf.length >= 8) and
     (PExifSRational(Buf.value).Den <> 0) then
  begin
    Apex := PExifSRational(Buf.value).Num / PExifSRational(Buf.value).Den;
    if Abs(Apex) < 30 then
    begin
      if Apex > 0 then
        Exit(Format('%s (1/%d s)', [ExifNum(Round(Apex * 1e4) / 1e4), Round(Exp(Apex * Ln(2)))]))
      else
        Exit(Format('%s (%s s)', [ExifNum(Round(Apex * 1e4) / 1e4),
          ExifNum(Round(Exp(-Apex * Ln(2)) * 10) / 10)]));
    end;
  end;
  if ((Buf.id = $9202) or (Buf.id = $9205)) and RationalAt(Buf, 0, Apex) and (Apex < 30) then
    Exit(Format('%s (f/%s)', [ExifNum(Round(Apex * 1e4) / 1e4),
      ExifNum(Round(Exp(Apex * Ln(2) / 2) * 10) / 10)]));

  // układ składowych 0x9101: kody 1-6 -> Y, Cb, Cr, R, G, B; 0 - brak
  if (Buf.id = $9101) and (Buf.type_ = 7) then
  begin
    for I := 0 to Integer(Buf.length) - 1 do
    begin
      if I > 0 then Result := Result + ', ';
      case P[I] of
        0: Result := Result + '-';
        1: Result := Result + 'Y';
        2: Result := Result + 'Cb';
        3: Result := Result + 'Cr';
        4: Result := Result + 'R';
        5: Result := Result + 'G';
        6: Result := Result + 'B';
      else
        Result := Result + IntToStr(P[I]);
      end;
    end;
    Exit;
  end;

  // czas naświetlania: ułamek właściwy zawsze jako 1/x (0.0005 s -> 1/2000 s)
  if (Buf.id = $829A) and (Buf.type_ = 5) and (Buf.length >= 8) then
  begin
    R := PExifRational(Buf.value);
    if (R.Den <> 0) and (R.Num > 0) and (R.Num < R.Den) then
    begin
      D := Round(R.Den / R.Num);
      if D > 0 then Exit(Format('1/%d s', [D]));
    end;
  end;

  // obszar obiektu (0x9214): 2, 3 albo 4 liczby - x, y, średnica / wymiary
  if (Buf.id = $9214) and (Buf.type_ = 3) then
  begin
    case Buf.length of
      4: Exit(Format('%d, %d px', [PWord(P)^, PWord(P + 2)^]));
      6: Exit(Format('%d, %d, %d px',
           [PWord(P)^, PWord(P + 2)^, PWord(P + 4)^]));
      8: Exit(Format('%d, %d, %d × %d px',
           [PWord(P)^, PWord(P + 2)^, PWord(P + 4)^, PWord(P + 6)^]));
    end;
  end;

  // 0xA300/0xA301: jednobajtowe kody EXIF (aparat cyfrowy, zdjęcie wykonane
  // bezpośrednio), a nie bajty do pokazywania szesnastkowo
  if ((Buf.id = $A300) or (Buf.id = $A301)) and (Buf.type_ = 7) and
     (Buf.length = 1) then
  begin
    Result := EnumText(Buf.id, P[0]);
    if Result <> '' then Exit;
  end;

  // wersja EXIF / FlashPix / interoperacyjności: cztery znaki ASCII („0220”),
  // nie bajty szesnastkowo
  if ((Buf.id = $9000) or (Buf.id = $A000) or (Buf.id = $5042)) and
     (Buf.type_ = 7) and (Buf.length = 4) then
  begin
    for I := 0 to 3 do
      if (P[I] < 32) or (P[I] > 126) then
        Break
      else
        Result := Result + Char(P[I]);
    if Length(Result) = 4 then Exit;
    Result := '';
  end;

  // pojedyncza liczba-kod -> opis (orientacja, tryb pomiaru, przestrzeń barw...)
  HasV := True;
  if (Buf.type_ = 3) and (Buf.length = 2) then
    V := PWord(Buf.value)^
  else if (Buf.type_ = 4) and (Buf.length = 4) then
    V := PCardinal(Buf.value)^
  else if (Buf.type_ = 1) and (Buf.length = 1) then
    V := P^
  else
  begin
    HasV := False;
    V := 0;
  end;
  if HasV then
  begin
    Result := EnumText(Buf.id, V);
    if Result <> '' then Exit;
  end;

  // tekst EXIF często ma dopchane spacje z prawej - bez nich w oknie
  Result := Trim(FormatValue(Buf));
  if (Result = '') or (Result[1] = '(') then Exit;
  case Buf.id of
    $829A: Result := Result + ' s';
    $9204: Result := Result + ' EV';
    $920A, $A405: Result := Result + ' mm';
    $0006: Result := Result + ' m';
    $000F, $0011, $0018: Result := Result + '°';
    $A002, $A003, $5020, $5021: Result := Result + ' px';
  end;
end;

function CountUniqueColors(const ABitmap: TBitmap): Int64;
var
  W, H, X, Y: Integer;
  Row: PRGBTripleArray;
  Key: Cardinal;
  Hist: TDictionary<Cardinal, Byte>;
begin
  Result := 0;
  if ABitmap = nil then Exit;
  W := ABitmap.Width;
  H := ABitmap.Height;
  if (W = 0) or (H = 0) then Exit;

  if ABitmap.PixelFormat <> pf24bit then
    ABitmap.PixelFormat := pf24bit;

  Hist := TDictionary<Cardinal, Byte>.Create;
  try
    for Y := 0 to H - 1 do
    begin
      Row := ABitmap.ScanLine[Y];
      for X := 0 to W - 1 do
      begin
        Key := (Cardinal(Row[X].R) shl 16) or (Cardinal(Row[X].G) shl 8) or Cardinal(Row[X].B);
        Hist.AddOrSetValue(Key, 1);
      end;
    end;
    Result := Hist.Count;
  finally
    Hist.Free;
  end;
end;

// Formaty wczytywane wlasnymi czytnikami (nie GDI+): bez EXIF, wiec okno nie
// ma czego odczytac z pliku i pokazuje same wymiary obrazu.
function IsOwnReaderFormat(const APath: string): Boolean;
var
  E: string;
begin
  E := ContentExt(APath);
  Result := (E = '.svg') or (E = '.tga') or (E = '.scr') or (E = '.koa') or
    IsDegasExt(E) or (E = '.neo') or (E = '.iff') or (E = '.ilbm') or
    (E = '.lbm') or (E = '.pcd') or (E = '.pcx') or (E = '.pcc') or
    (E = '.pict') or (E = '.pntg');
end;

// Caly tekst okna do schowka, bez zaznaczania - np. do wklejenia na forum.
// Sam fragment: zaznaczenie i Ctrl+C jak w kazdym polu tekstowym.
procedure TfrmFileInfo.btnCopyClick(Sender: TObject);
begin
  Clipboard.AsText := Memo.Text;
end;

var
  // uwaga o widoku z ulicy pokazana juz w tym uruchomieniu programu
  gStreetNoteShown: Boolean = False;

procedure TfrmFileInfo.OpenPage(const AUrl: string);
begin
  if ShellExecute(0, 'open', PChar(AUrl), nil, nil, SW_SHOWNORMAL) <= 32 then
    MessageDlg(T('Could not open the web browser.') + sLineBreak + AUrl,
      mtError, [mbOK], 0);
end;

// Widok z ulicy w miejscu zdjecia, zwrocony w strone aparatu. Zwykly odnosnik
// Google Maps (Maps URLs), bez klucza i biblioteki. Program nie wie, co
// pokazala przegladarka, wiec o braku widoku uprzedza przed otwarciem, raz na
// uruchomienie. Gdy Google zmieni adresy, poprawka jest tylko tutaj.
procedure TfrmFileInfo.btnStreetClick(Sender: TObject);
var
  Inv: TFormatSettings;
  Url, Note: string;
begin
  if not gStreetNoteShown then
  begin
    // \n w katalogu tlumaczen to dwa znaki, zamiana na nowy wiersz tutaj
    Note := T('Street view is not available everywhere.\nIf the screen is black, zoom out with the mouse wheel and choose the nearest street.');
    Note := StringReplace(Note, '\n', sLineBreak, [rfReplaceAll]);
    if MessageDlg(Note, mtInformation, [mbOK, mbCancel], 0) <> mrOk then Exit;
    gStreetNoteShown := True;
  end;
  Inv := TFormatSettings.Invariant;
  Url := 'https://www.google.com/maps/@?api=1&map_action=pano&viewpoint=' +
    FormatFloat('0.000000', FLat, Inv) + ',' + FormatFloat('0.000000', FLon, Inv);
  if FDir >= 0 then
    Url := Url + '&heading=' + IntToStr(Round(FDir) mod 360);
  OpenPage(Url);
end;

// Miejsce zdjecia na mapie w przegladarce. Wspolrzedne wychodza z komputera
// dopiero po kliknieciu; w adresie nie ma nic poza nimi.
procedure TfrmFileInfo.btnMapClick(Sender: TObject);
var
  Inv: TFormatSettings;
  Lat, Lon: string;
begin
  Inv := TFormatSettings.Invariant;   // kropka takze w polskim Windows
  Lat := FormatFloat('0.000000', FLat, Inv);
  Lon := FormatFloat('0.000000', FLon, Inv);
  OpenPage('https://www.openstreetmap.org/?mlat=' + Lat + '&mlon=' + Lon +
    '#map=16/' + Lat + '/' + Lon);
end;

// Przyciski stoja przy krawedziach panelu (Align), wiec wspolne dopasowanie
// w TFotoForm je pomija; szerokosc z napisu w biezacym jezyku i czcionce.
procedure TfrmFileInfo.RefitButtons;
begin
  inherited;
  FitButton(btnCopy);
  FitButton(btnMap);
  // odstep od Kopiuj tekst (oba przy lewej krawedzi, kolejnosc z Left)
  btnMap.AlignWithMargins := True;
  btnMap.Margins.SetBounds(CtrlGap * 2, 0, 0, 0);
  btnMap.Left := btnCopy.Left + btnCopy.Width + 1;
  FitButton(btnStreet);
  btnStreet.AlignWithMargins := True;
  btnStreet.Margins.SetBounds(CtrlGap * 2, 0, 0, 0);
  btnStreet.Left := btnMap.Left + btnMap.Width + 1;
  FitButton(btnClose);
  // margines w samym polu, nie spacje w tekscie: do schowka idzie bez niego
  if (Memo <> nil) and Memo.HandleAllocated then
    SendMessage(Memo.Handle, EM_SETMARGINS, EC_LEFTMARGIN or EC_RIGHTMARGIN,
      MakeLParam(SectionGap, SectionGap));
end;

procedure TfrmFileInfo.btnCloseClick(Sender: TObject);
begin
  Close;
end;

procedure TfrmFileInfo.FormKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
    Close;
end;

procedure TfrmFileInfo.ShowFileInfo(const AFilePath: string; const ABitmap: TBitmap;
  AICCState: TICCState; const AFragmentOf: string; ADpi: Integer);
var
  GPImg: TGPImage;
  Count: UINT;
  I: Integer;
  IdList: array of PROPID;
  Sz: UINT;
  Buf: PPropertyItem;
  Line: string;
  ThumbLines: TStringList;
  FileSizeMB: Double;
  Colors: Int64;
  FS: TFormatSettings;
  Shown: Integer;
  Ext: string;
  ExifViaJpeg, ImgOk: Boolean;
  MS: TMemoryStream;
  DpiX, DpiY: Double;
  FileW, FileH: Integer;
  Info: TFileImageInfo;
  MemoryBytes: Double;
  ExifCSUsed: Boolean;
  Src: string;
  IsFragment: Boolean;
  Desc: TPhotoDescription;
  Det: TFormatDetails;
  Extras: TPhotoExtras;

  // 0x5090/0x5091 to tabele kwantyzacji JPEG (luminancja, chrominancja), które GDI+
  // zwraca jako właściwości każdego JPEG-a - to nie są metadane EXIF
  function IsJpegTable(AId: PROPID): Boolean;
  begin
    Result := (AId = $5090) or (AId = $5091);
  end;

  // znaczniki miniatury (GDI+ 0x5014-0x503B) - osobna sekcja, nie lista EXIF
  function IsThumbnailTag(AId: PROPID): Boolean;
  begin
    Result := ((AId >= $5012) and (AId <= $5019)) or
      ((AId >= $501B) and (AId <= $503B));
  end;

  // GDI+ potrafi zgłosić pusty UserComment (0x9286) nawet bez bloku EXIF w pliku;
  // taki wiersz to śmieć, nie metadana
  function IsEmptyUserComment(AImg: TGPImage; AId: PROPID): Boolean;
  var
    Sz: UINT;
    B: PPropertyItem;
    I, Start: Integer;
    P: PByte;
  begin
    Result := False;
    if (AId <> $9286) or (AImg = nil) then Exit;
    Sz := AImg.GetPropertyItemSize(AId);
    if Sz = 0 then Exit(True);
    GetMem(B, Sz);
    try
      if AImg.GetPropertyItem(AId, Sz, B) <> Ok then Exit(True);
      if (B.value = nil) or (B.length = 0) then Exit(True);
      P := PByte(B.value);
      Start := 0;
      // prefiks kodowania EXIF UserComment ma 8 bajtów: "ASCII\0\0\0",
      // "UNICODE\0", "JIS\0\0\0\0\0" albo same zera; bez prefiksu Start = 0
      if B.length >= 8 then
        if ((P[0] = Ord('A')) and (P[1] = Ord('S')) and (P[2] = Ord('C')) and
            (P[3] = Ord('I')) and (P[4] = Ord('I'))) or
           ((P[0] = Ord('U')) and (P[1] = Ord('N')) and (P[2] = Ord('I')) and
            (P[3] = Ord('C')) and (P[4] = Ord('O')) and (P[5] = Ord('D')) and
            (P[6] = Ord('E'))) or
           ((P[0] = Ord('J')) and (P[1] = Ord('I')) and (P[2] = Ord('S'))) or
           ((P[0] = 0) and (P[1] = 0) and (P[2] = 0) and (P[3] = 0) and
            (P[4] = 0) and (P[5] = 0) and (P[6] = 0) and (P[7] = 0)) then
          Start := 8;
      Result := True;
      for I := Start to Integer(B.length) - 1 do
        if (P[I] <> 0) and (P[I] <> Ord(' ')) then
        begin
          Result := False;
          Exit;
        end;
    finally
      FreeMem(B);
    end;
  end;

  // pusta wartość (po przycięciu same spacje/zero) - wiersz nie wnosi nic
  function IsEmptyValue(AImg: TGPImage; AId: PROPID): Boolean;
  var
    Sz: UINT;
    B: PPropertyItem;
  begin
    Result := False;
    if AImg = nil then Exit;
    Sz := AImg.GetPropertyItemSize(AId);
    if Sz = 0 then Exit(True);
    GetMem(B, Sz);
    try
      if AImg.GetPropertyItem(AId, Sz, B) <> Ok then Exit(True);
      Result := Trim(FormatTag(B)) = '';
    finally
      FreeMem(B);
    end;
  end;

  // znaczniki pokazane juz wyzej (wymiary, rozdzielczosc, kompresja, tryb
  // kolorow, profil ICC, gestosc JFIF) - bez powtorzenia na liscie EXIF.
  // Wymiary EXIF (0xA002/0xA003) zostaja, gdy roznia sie od pliku.
  function IsShownAbove(AImg: TGPImage; AId: PROPID): Boolean;
  var
    Sz: UINT;
    B: PPropertyItem;
    V: Cardinal;
  begin
    // dane programow i skanerow pokazane w sekcji Szczegoly formatu albo
    // Opis zdjecia (PNG, GIF, TIFF) - bez powtorzenia w liscie EXIF
    case AId of
      $010D: if Det.DocumentName <> '' then Exit(True);
      $010E: if Det.Description <> '' then Exit(True);
      $011D: if Det.PageName <> '' then Exit(True);
      $0131: if Det.Software <> '' then Exit(True);
      $0132: if Det.DateSaved <> '' then Exit(True);
      $013B: if Det.Author <> '' then Exit(True);
      $013C: if Det.Computer <> '' then Exit(True);
      $0320: if Det.Title <> '' then Exit(True);
      $8298: if Det.Copyright <> '' then Exit(True);
      $5100: if Det.Frames > 1 then Exit(True);
      $5101: if Det.Frames > 1 then Exit(True);
    end;
    case AId of
      $0100, $0101, $0102, $0103, $0106, $0115, $011A, $011B, $0128,
      $8773, $5110, $5111, $5112:
        Exit(True);
      $A001:
        Exit(ExifCSUsed);
      $A002, $A003: ;
    else
      Exit(False);
    end;
    Result := False;
    Sz := AImg.GetPropertyItemSize(AId);
    if Sz = 0 then Exit;
    GetMem(B, Sz);
    try
      if AImg.GetPropertyItem(AId, Sz, B) <> Ok then Exit;
      if (B.type_ = 3) and (B.length >= 2) then V := PWord(B.value)^
      else if (B.type_ = 4) and (B.length >= 4) then V := PCardinal(B.value)^
      else Exit;
      if AId = $A002 then
        Result := Integer(V) = FileW
      else
        Result := Integer(V) = FileH;
    finally
      FreeMem(B);
    end;
  end;

  // wartosc znacznika liczbowego (SHORT/LONG) albo tekstu; False - brak
  function TagWord(AImg: TGPImage; AId: PROPID; out AValue: Cardinal): Boolean;
  var
    Sz: UINT;
    B: PPropertyItem;
  begin
    Result := False;
    AValue := 0;
    if AImg = nil then Exit;
    Sz := AImg.GetPropertyItemSize(AId);
    if Sz = 0 then Exit;
    GetMem(B, Sz);
    try
      if AImg.GetPropertyItem(AId, Sz, B) <> Ok then Exit;
      if (B.type_ = 3) and (B.length >= 2) then AValue := PWord(B.value)^
      else if (B.type_ = 4) and (B.length >= 4) then AValue := PCardinal(B.value)^
      else if (B.type_ = 2) and (B.length >= 3) then
        AValue := PByte(B.value)[0] or (PByte(B.value)[1] shl 8) or
          (PByte(B.value)[2] shl 16)
      else Exit;
      Result := True;
    finally
      FreeMem(B);
    end;
  end;

  // Przestrzen kolorow z EXIF (0xA001 ColorSpace; DCF: 0xFFFF i indeks
  // interoperacyjnosci 'R03' = Adobe RGB). '' - nie wynika z EXIF.
  function ExifColorSpaceName(AImg: TGPImage): string;
  var
    V, Idx: Cardinal;
  begin
    Result := '';
    if not TagWord(AImg, $A001, V) then Exit;
    if V = 1 then
      Result := 'sRGB IEC61966-2.1'
    else if (V = $FFFF) and TagWord(AImg, $5041, Idx) and
       (Idx = (Ord('R') or (Ord('0') shl 8) or (Ord('3') shl 16))) then
      Result := 'Adobe RGB (1998)';
  end;

  // rozmiar w KB do 1 MB, wyzej w MB (jak w Eksploratorze)
  function BytesText(ABytes: Double): string;
  begin
    if ABytes < 1024 * 1024 then
      Result := FormatFloat('#,##0', Round(ABytes / 1024), FS) + ' KB'
    else
      Result := FormatFloat('#,##0.0', ABytes / (1024 * 1024), FS) + ' MB';
  end;

  procedure AddLine(const S: string);
  begin
    Memo.Lines.Add(S);
  end;

  procedure AddVal(const ALabel: string; const AValue: string);
  begin
    AddLine('  ' + ALabel + LabelColon + AValue);
  end;

  // szczegoly formatu: dane programow i skanerow z naglowka pliku
  // najwazniejsze dane ujecia po ludzku, przed technicznymi (2026-12-23);
  // pelna lista zostaje w sekcji EXIF. Wiersze bez danych pomijane.
  procedure AddShotInfo;
  var
    Rows: TArray<string>;
    Make, Model, Brand, S: string;
    V: Double;
    W: Cardinal;
    K: Integer;

    procedure Row(const ALabel, AValue: string);
    begin
      if AValue <> '' then
        Rows := Rows + [ALabel + LabelColon + AValue];
    end;

    function AsciiTag(AId: PROPID): string;
    var
      Sz: UINT;
      B: PPropertyItem;
      N: Integer;
      Raw: TBytes;
    begin
      Result := '';
      Sz := GPImg.GetPropertyItemSize(AId);
      if Sz = 0 then Exit;
      GetMem(B, Sz);
      try
        if (GPImg.GetPropertyItem(AId, Sz, B) <> Ok) or (B.type_ <> 2) or
           (B.value = nil) then Exit;
        N := 0;
        while (N < Integer(B.length)) and (PByte(B.value)[N] <> 0) do
          Inc(N);
        if N = 0 then Exit;
        SetLength(Raw, N);
        Move(B.value^, Raw[0], N);
        Result := Trim(TEncoding.ANSI.GetString(Raw));
      finally
        FreeMem(B);
      end;
    end;

    function RatTag(AId: PROPID; out AValue: Double): Boolean;
    var
      Sz: UINT;
      B: PPropertyItem;
    begin
      Result := False;
      AValue := 0;
      Sz := GPImg.GetPropertyItemSize(AId);
      if Sz = 0 then Exit;
      GetMem(B, Sz);
      try
        Result := (GPImg.GetPropertyItem(AId, Sz, B) = Ok) and
          RationalAt(B, 0, AValue) and (AValue > 0);
      finally
        FreeMem(B);
      end;
    end;

    // strona swiata i stopnie
    function DirectionText: string;
    const
      cSides: array[0..7] of string = ('north', 'north-east', 'east',
        'south-east', 'south', 'south-west', 'west', 'north-west');
    begin
      Result := '';
      if FDir >= 0 then
        Result := T(cSides[Round(FDir / 45) mod 8]) +
          Format(' (%d°)', [Round(FDir) mod 360]);
    end;

  begin
    if not ImgOk then Exit;
    Rows := nil;

    // model zwykle zaczyna sie od marki (Canon EOS..., NIKON Z...)
    Make := AsciiTag($010F);
    Model := AsciiTag($0110);
    Brand := Make;
    if Pos(' ', Brand) > 0 then
      Brand := Copy(Brand, 1, Pos(' ', Brand) - 1);
    if (Model <> '') and (Brand <> '') and
       SameText(Copy(Model, 1, Length(Brand)), Brand) then
      Row(T('Camera'), Model)
    else
      Row(T('Camera'), Trim(Make + ' ' + Model));

    // bez nazwy obiektywu aparaty wpisuja same kreski
    S := AsciiTag($A434);
    if (S <> '') and (S[1] <> '-') then
      Row(T('Lens'), S);

    // 'RRRR:MM:DD GG:MM:SS' -> 'RRRR-MM-DD GG:MM:SS'
    S := AsciiTag($9003);
    if (Length(S) >= 10) and (S[5] = ':') and (S[8] = ':') and
       (Copy(S, 1, 4) <> '0000') then
    begin
      S[5] := '-';
      S[8] := '-';
      Row(T('Date taken'), S);
    end;

    if RatTag($829A, V) then
      if V < 0.25 then
        Row(T('Exposure time'), Format('1/%d s', [Round(1 / V)]))
      else
        Row(T('Exposure time'), FormatFloat('0.#', V, FS) + ' s');
    if RatTag($829D, V) then
      Row(T('Aperture'), 'f/' + FormatFloat('0.#', V, FS));

    // powyzej 65535 wartosc jest w osobnym znaczniku (EXIF 2.3)
    if TagWord(GPImg, $8827, W) and (W > 0) then
    begin
      if W = 65535 then
        for K := $8833 downto $8831 do
          if TagWord(GPImg, K, W) and (W > 0) then
            Break
          else
            W := 65535;
      Row(T('Sensitivity'), Format('ISO %u', [W]));
    end;

    if RatTag($920A, V) then
      if TagWord(GPImg, $A405, W) and (W > 0) and (Round(V) <> Integer(W)) then
        Row(T('Focal length'), Format(T('%s mm (%d mm full-frame equivalent)'),
          [FormatFloat('0.#', V, FS), Integer(W)]))
      else
        Row(T('Focal length'), FormatFloat('0.#', V, FS) + ' mm');

    // bit 5 - aparat bez lampy, bit 0 - lampa blysnela
    if TagWord(GPImg, $9209, W) and (W and $20 = 0) then
      if Odd(W) then
        Row(T('Flash'), T('Yes'))
      else
        Row(T('Flash'), T('No'));

    Row(T('Shooting direction'), DirectionText);

    if Length(Rows) = 0 then Exit;
    AddLine('');
    AddLine(T('Photo'));
    AddLine('');
    for K := 0 to High(Rows) do
      AddLine('  ' + Rows[K]);
  end;

  // Film, mapa HDR i pochodzenie. Zapis w programie nie przenosi filmu, mapy
  // ani C2PA; oznaczenie z samego XMP zostaje.
  procedure AddPhotoExtras;
  var
    S, Lost: string;
  begin
    Lost := T('lost on saving');
    if Extras.VideoSize > 0 then
      AddVal(T('Embedded video'), BytesText(Extras.VideoSize) + ' (' + Lost + ')');
    if Extras.HdrMap then
      AddVal(T('HDR gain map'), T('Yes') + ' (' + Lost + ')');
    if Extras.C2PA then
      S := 'C2PA, ' + T('not verified') + ', ' + Lost
    else
      S := 'XMP, ' + T('not verified');
    case Extras.Origin of
      poCamera: AddVal(T('Origin'), T('Camera') + ' (' + S + ')');
      poPartAI: AddVal(T('Origin'), T('partly AI-generated') + ' (' + S + ')');
      poAI: AddVal(T('Origin'), T('AI-generated') + ' (' + S + ')');
    else
      if Extras.C2PA then
        AddVal(T('Origin'), S);
    end;
  end;

  procedure AddFormatDetails;
  var
    K: Integer;
  begin
    if not HasFormatDetails(Det) and not HasPhotoExtras(Extras) then Exit;
    AddLine('');
    AddLine(T('Format details'));
    AddLine('');
    if Det.Version <> '' then AddVal(T('Version'), Det.Version);
    if Det.ScreenMode <> '' then AddVal(T('Screen mode'), Det.ScreenMode);
    if Det.Bitplanes > 0 then AddVal(T('Bitplanes'), IntToStr(Det.Bitplanes));
    if Det.Pages > 0 then AddVal(T('Pages'), IntToStr(Det.Pages));
    if Det.Frames > 1 then
    begin
      AddVal(T('Frames'), IntToStr(Det.Frames));
      if Det.Loops = 0 then
        AddVal(T('Loops'), T('Infinite'))
      else if Det.Loops > 0 then
        AddVal(T('Loops'), IntToStr(Det.Loops));
      if Det.DurationMs > 0 then
        AddVal(T('Duration'), FormatFloat('0.0', Det.DurationMs / 1000, FS) + ' s');
    end;
    if Det.Interlace = '*' then
      AddVal(T('Interlacing'), T('Yes'))
    else if Det.Interlace <> '' then
      AddVal(T('Interlacing'), Det.Interlace);
    // IFF: maska albo kolor przezroczysty (numer w palecie)
    if Det.MaskKind = 1 then
      AddVal(T('Transparency'), T('Mask'))
    else if Det.MaskKind = 2 then
      AddVal(T('Transparency'), T('Yes') + Format(' (#%d)', [Det.TransparentIndex]))
    else if Det.Transparency then
      AddVal(T('Transparency'), T('Yes'));
    if Det.PixelAspect <> '' then AddVal(T('Pixel aspect ratio'), Det.PixelAspect);
    if Det.ColourCycles > 0 then AddVal(T('Colour cycling'), IntToStr(Det.ColourCycles));
    if Det.ColourSpace = 'calibrated' then
      AddVal(T('Colour space'), T('Calibrated RGB'))
    else if Det.ColourSpace = 'linked' then
    begin
      if Det.LinkedProfile <> '' then
        AddVal(T('Colour space'), T('Linked profile') + ' (' + Det.LinkedProfile + ')')
      else
        AddVal(T('Colour space'), T('Linked profile'));
    end
    else if Det.ColourSpace <> '' then
      AddVal(T('Colour space'), Det.ColourSpace);
    if Det.SizeInFile <> '' then AddVal(T('Size in file'), Det.SizeInFile);
    if Det.ImageId <> '' then AddVal(T('Image ID'), Det.ImageId);
    if Det.DocumentName <> '' then AddVal(T('Document name'), Det.DocumentName);
    if Det.PageName <> '' then AddVal(T('Page name'), Det.PageName);
    if Det.Software <> '' then AddVal(T('Software'), Det.Software);
    if Det.Computer <> '' then AddVal(T('Computer'), Det.Computer);
    if Det.Job <> '' then AddVal(T('Job'), Det.Job);
    if Det.Source <> '' then AddVal(T('Source'), Det.Source);
    if Det.DateCreated <> '' then AddVal(T('Date created'), Det.DateCreated);
    if Det.DateSaved <> '' then AddVal(T('Date saved'), Det.DateSaved);
    if Det.Comment <> '' then AddVal(T('Comment'), Det.Comment);
    // pozostale teksty PNG - nazwa taka, jak w pliku
    for K := 0 to High(Det.Others) do
      AddVal(Det.Others[K].Key, Det.Others[K].Value);
    AddPhotoExtras;
  end;

  // opis zdjecia z XMP i IPTC (BR-17), uzupelniony tekstami z naglowka
  // pliku (PNG, TIFF, TGA, IFF, SVG) - tylko wiersze, ktore plik ma
  procedure AddPhotoDescription;
  var
    DescSrc: string;
    DescFromFile: Boolean;
  begin
    if Src = '' then Exit;
    Desc := ReadPhotoDescription(Src);
    DescFromFile := False;
    if (Desc.Title = '') and (Det.Title <> '') then
    begin
      Desc.Title := Det.Title;
      DescFromFile := True;
    end;
    if (Desc.Description = '') and (Det.Description <> '') then
    begin
      Desc.Description := Det.Description;
      DescFromFile := True;
    end;
    if (Desc.Author = '') and (Det.Author <> '') then
    begin
      Desc.Author := Det.Author;
      DescFromFile := True;
    end;
    if (Desc.Copyright = '') and (Det.Copyright <> '') then
    begin
      Desc.Copyright := Det.Copyright;
      DescFromFile := True;
    end;
    if (Desc.Title = '') and (Desc.Description = '') and (Desc.Keywords = '') and
       (Desc.Author = '') and (Desc.Copyright = '') and (Desc.Rating = 0) and
       (Desc.Location = '') then
      Exit;
    AddLine('');
    // źródło w nagłówku: nazwy standardów, w każdym języku bez tłumaczenia
    DescSrc := '';
    if Desc.FromXmp then
      DescSrc := 'XMP';
    if Desc.FromIptc then
      if DescSrc = '' then DescSrc := 'IPTC' else DescSrc := DescSrc + ', IPTC';
    if DescFromFile and (Det.Container <> '') then
      if DescSrc = '' then DescSrc := Det.Container
      else DescSrc := DescSrc + ', ' + Det.Container;
    if DescSrc <> '' then
      AddLine(T('Photo description') + ' (' + DescSrc + ')')
    else
      AddLine(T('Photo description'));
    AddLine('');
    if Desc.Title <> '' then AddVal(T('Title'), Desc.Title);
    if Desc.Description <> '' then AddVal(T('Description'), Desc.Description);
    if Desc.Keywords <> '' then AddVal(T('Keywords'), Desc.Keywords);
    if Desc.Author <> '' then AddVal(T('Author'), Desc.Author);
    if Desc.Copyright <> '' then AddVal(T('Copyright'), Desc.Copyright);
    // Consolas nie ma gwiazdek (U+2605/2606) - ocena liczbą
    if Desc.Rating > 0 then AddVal(T('Rating'), Format('%d/5', [Desc.Rating]));
    if Desc.Location <> '' then AddVal(T('Location'), Desc.Location);
  end;

begin
  // plik, z ktorego czytamy nazwe, rozmiar i metadane: fragment - oryginal
  // (wymiary w oknie to wymiary fragmentu); schowek - brak pliku
  Src := AFilePath;
  IsFragment := (Src = '') and (AFragmentOf <> '');
  if IsFragment then
    Src := AFragmentOf;
  if Src <> '' then
    Caption := T('Image info') + ' - ' + ExtractFileName(Src)
  else
    Caption := T('Image info');
  Memo.Clear;

  // separator dziesietny z ustawien Windows; wartosci EXIF osobno (ExifNum)
  FS := FormatSettings;
  FS.ThousandSeparator := ' ';

  // obraz w programie: 24 bity na piksel
  MemoryBytes := Double(ABitmap.Width) * ABitmap.Height * 3;
  ExifCSUsed := False;
  FileW := ABitmap.Width;
  FileH := ABitmap.Height;
  FileSizeMB := 0;
  if Src <> '' then
  try
    FileSizeMB := TFile.GetSize(Src) / (1024 * 1024);
  except
    FileSizeMB := 0;
  end;

  AddLine('========================================');
  AddLine('  ' + T('Image info'));
  AddLine('========================================');
  AddLine('');
  AddLine(T('File'));
  AddLine('');
  if Src <> '' then
    AddVal(T('Name'), ExtractFileName(Src));
  // pelna sciezka z nazwa pliku - do skopiowania i otwarcia pliku w innym
  // programie, gdy otwarto go z listy ostatnich (2026-12-08); fragment:
  // sciezka oryginalu
  if AFilePath <> '' then
    AddVal(T('Path'), AFilePath)
  else if AFragmentOf <> '' then
    AddVal(T('Path'), AFragmentOf + ' ' + T('(fragment)'))
  else
    AddVal(T('Path'), T('Clipboard'));
  // format, kompresja, tryb kolorow i profil - z pliku, nie z obrazu programu
  // (2026-12-15, wzor: okno informacji Corel PHOTO-PAINT)
  if Src <> '' then
  begin
    ReadFileImageInfo(Src, Info);
    AddVal(T('Format'), Info.FormatName);
    if Info.CompName = 'none' then
      AddVal(T('Compression'), T('None'))
    else if Info.CompName <> '' then
    begin
      Line := Info.CompName;
      if Info.CompProgressive then
        Line := Line + ', ' + T('progressive');
      if Info.CompLossy then
        AddVal(T('Compression'), T('lossy') + ' (' + Line + ')')
      else
        AddVal(T('Compression'), T('lossless') + ' (' + Line + ')');
    end;
    AddVal(T('Size on disk'), BytesText(FileSizeMB * 1024 * 1024));
  end
  else
    Info := Default(TFileImageInfo);

  Ext := ContentExt(Src);
  // dane programow i skanerow z naglowka pliku (PNG, GIF, TIFF)
  // RAW: jego "strony" to miniatury, a program i data sa na liscie EXIF
  Extras := Default(TPhotoExtras);
  if IsRawFile(Src) then
    Det := Default(TFormatDetails)
  else
  begin
    Det := ReadFormatDetails(Src);
    Extras := ReadPhotoExtras(Src);
  end;
  // PNG: GDI+ czyta pHYs, ale nie chunk eXIf
  ExifViaJpeg := (Ext = '.webp') or (Ext = '.heic') or (Ext = '.heif') or
    (Ext = '.avif') or (Ext = '.jxl') or (Ext = '.png') or IsRawFile(Src);
  MS := nil;
  // PNG bez eXIf idzie zwykłą drogą GDI+ - inaczej okno gubiłoby profil ICC
  // i pozostałe właściwości PNG, które GDI+ czyta (gamma, intencja sRGB).
  // TIFF tak samo: z pliku GDI+ widzi tylko katalog główny, bez EXIF i GPS.
  if (Ext = '.png') or (Ext = '.tif') or (Ext = '.tiff') then
  begin
    MS := ReadExifTiffStream(Src);
    ExifViaJpeg := MS <> nil;
  end;
  if ExifViaJpeg then
  begin
    // GDI+ nie otwiera WebP/HEIC/AVIF, a w PNG nie czyta eXIf - EXIF pakujemy
    // w maly JPEG (APP1)
    if MS = nil then
      MS := ReadExifTiffStream(Src);
    if MS <> nil then
      GPImg := TGPImage.Create(TStreamAdapter.Create(MS, soReference))
    else
      GPImg := nil;
  end
  else if Src <> '' then
    GPImg := TGPImage.Create(Src)
  else
    GPImg := nil;  // obraz ze schowka - nie ma pliku z metadanymi
  // stan zapamietany od razu: pytanie o brakujacy znacznik (np. 0xA001) tez
  // ustawia blad w GetLastStatus i cala lista EXIF znikala (2026-12-23)
  ImgOk := (GPImg <> nil) and (GPImg.GetLastStatus = Ok);

  // 0, 0 wpisuja aparaty bez ustalonej pozycji (to srodek oceanu)
  btnMap.Hint := T('Opens the place in a browser (OpenStreetMap)');
  btnMap.Enabled := ImgOk and
    ReadGpsDegrees(GPImg, $0001, $0002, 'NS', 90, FLat) and
    ReadGpsDegrees(GPImg, $0003, $0004, 'EW', 180, FLon) and
    ((FLat <> 0) or (FLon <> 0));
  btnStreet.Hint := T('Opens the place at street level in a browser (Google Maps)');
  btnStreet.Enabled := btnMap.Enabled;
  FDir := -1;
  if ImgOk then
    FDir := ReadGpsDirection(GPImg);

  ThumbLines := TStringList.Create;
  try
    Colors := CountUniqueColors(ABitmap);
    if ExifViaJpeg or ImgOk then
    begin
      AddShotInfo;
      AddLine('');
      AddLine(T('Image'));
      AddLine('');
      if ExifViaJpeg then
      begin
        // wymiary z pliku przez kodek Windows (bitmapa w programie bywa
        // zmniejszona limitem rozdzielczości lub zmieniona edycją); gdy kodek
        // nie zna formatu - z bitmapy. Gęstość z EXIF pliku.
        if IsFragment or not ReadImageSize(Src, FileW, FileH) then
        begin
          FileW := ABitmap.Width;
          FileH := ABitmap.Height;
        end;
        DpiX := ReadSourceDpi(Src);
        DpiY := DpiX;
      end
      else
      begin
        if IsFragment then
        begin
          FileW := ABitmap.Width;
          FileH := ABitmap.Height;
        end
        else
        begin
          FileW := GPImg.GetWidth;
          FileH := GPImg.GetHeight;
        end;
        DpiX := GPImg.GetHorizontalResolution;
        DpiY := GPImg.GetVerticalResolution;
      end;
      // DPI obrazu w programie (Zmien DPI) - widoczne od razu, przed zapisem;
      // wymiary w druku z bitmapy, bo z nich liczy sie zapis
      if ADpi > 0 then
      begin
        DpiX := ADpi;
        DpiY := ADpi;
      end;
      AddVal(T('Dimensions'), Format('%d × %d px', [FileW, FileH]));
      if Round(DpiX) = Round(DpiY) then
        AddVal(T('Resolution'), Format('%d DPI', [Round(DpiX)]))
      else
        AddVal(T('Resolution'), Format('%d × %d DPI', [Round(DpiX), Round(DpiY)]));
      if (DpiX > 0) and (DpiY > 0) then
        if ADpi > 0 then
          AddVal(T('Print size'), FormatFloat('0.0', ABitmap.Width * 25.4 / DpiX, FS) +
            ' × ' + FormatFloat('0.0', ABitmap.Height * 25.4 / DpiY, FS) + ' mm')
        else
          AddVal(T('Print size'), FormatFloat('0.0', FileW * 25.4 / DpiX, FS) +
            ' × ' + FormatFloat('0.0', FileH * 25.4 / DpiY, FS) + ' mm');
      AddVal(StripLabelColon(T('Number of colours:')),
        FormatFloat('#,##0', Colors, FS));
      AddVal(T('Size in memory'), BytesText(MemoryBytes));

      // kolor: tryb i glebia pliku, profil ICC (nazwa z profilu) i jego stan
      // z chwili otwarcia
      AddLine('');
      AddLine(T('Colour'));
      AddLine('');
      case Info.Mode of
        fcmRGB: AddVal(T('Colour mode'), 'RGB');
        fcmRGBA: AddVal(T('Colour mode'), 'RGBA');
        fcmCMYK: AddVal(T('Colour mode'), 'CMYK');
        fcmGray: AddVal(T('Colour mode'), T('Greyscale'));
        fcmPalette: AddVal(T('Colour mode'),
          Format(T('Palette (%d colours)'), [Info.PaletteColors]));
      end;
      if Info.BitDepth > 0 then
        AddVal(T('Bit depth'), IntToStr(Info.BitDepth));
      // plik bez osadzonego profilu: przestrzen ze znacznika EXIF 0xA001
      // (1 = sRGB; 0xFFFF z indeksem R03 = Adobe RGB) - jak Corel PHOTO-PAINT
      ExifCSUsed := False;
      if Info.ProfileName <> '' then
        AddVal(T('Colour profile (ICC)'), Info.ProfileName)
      else
      begin
        Line := ExifColorSpaceName(GPImg);
        ExifCSUsed := Line <> '';
        if ExifCSUsed then
          AddVal(T('Colour profile (ICC)'), Line + ' (EXIF)')
        else
          AddVal(T('Colour profile (ICC)'), T('None'));
      end;
      case AICCState of
        icsConverted: AddLine('  ' + T('Converted to sRGB'));
        icsNotApplied: AddLine('  ' + T('Embedded profile not applied'));
      end;

      AddFormatDetails;

      if ImgOk then
      begin
        Count := GPImg.GetPropertyCount;
        SetLength(IdList, Count);
        if Count > 0 then
          GPImg.GetPropertyIdList(Count, @IdList[0]);
      end
      else
      begin
        Count := 0;
        IdList := nil;
      end;
      // licznik obejmuje tylko EXIF: profil ICC (0x8773) leży w osobnym bloku
      // pliku (APP2), więc jest pokazywany, ale nie liczony
      Shown := 0;
      for I := 0 to Integer(Count) - 1 do
        if not IsJpegTable(IdList[I]) and (IdList[I] <> $8773) and
           (IdList[I] <> $0201) and (IdList[I] <> $0202) and
           not IsThumbnailTag(IdList[I]) and
           not IsShownAbove(GPImg, IdList[I]) and
           not IsEmptyUserComment(GPImg, IdList[I]) and
           not IsEmptyValue(GPImg, IdList[I]) then
          Inc(Shown);

      AddLine('');
      AddLine(Format(T('EXIF (%d properties)'), [Shown]));
      AddLine('');

      if Count > 0 then
      begin
        for I := 0 to Count - 1 do
        begin
          if IsJpegTable(IdList[I]) then Continue;
          // offset i długość miniatury dublują 0x501B - bez osobnych wierszy
          if (IdList[I] = $0201) or (IdList[I] = $0202) then Continue;
          if IsShownAbove(GPImg, IdList[I]) then Continue;
          if IsEmptyUserComment(GPImg, IdList[I]) then Continue;
          if IsEmptyValue(GPImg, IdList[I]) then Continue;
          Sz := GPImg.GetPropertyItemSize(IdList[I]);
          if Sz = 0 then Continue;

          GetMem(Buf, Sz);
          try
            if GPImg.GetPropertyItem(IdList[I], Sz, Buf) = Ok then
            begin
              // numer tylko przy znaczniku bez nazwy (2026-12-23)
              Line := TagName(Buf.id);
              if Line = '' then
                Line := Format('0x%.4x', [Buf.id]);
              Line := Line + ': ' + FormatTag(Buf);

              if IsThumbnailTag(Buf.id) then
                ThumbLines.Add('  ' + Line)
              else
                AddLine('  ' + Line);
            end;
          finally
            FreeMem(Buf);
          end;
        end;
      end;

      AddPhotoDescription;

      // miniatura: własna sekcja, bo jej znaczniki dotyczą obrazka w środku
      if ThumbLines.Count > 0 then
      begin
        AddLine('');
        AddLine(T('Thumbnail'));
        AddLine('');
        for I := 0 to ThumbLines.Count - 1 do
          AddLine(ThumbLines[I]);
      end;
    end
    else if (Src = '') or IsOwnReaderFormat(Src) then
    begin
      // obraz ze schowka albo plik wczytywany wlasnym czytnikiem (SVG, TGA,
      // retro, IFF - GDI+ ich nie otwiera i nie maja metadanych EXIF): tylko
      // wymiary, bez komunikatu o bledzie
      AddLine('');
      AddLine(T('Image'));
      AddLine('');
      AddVal(T('Dimensions'), Format('%d × %d px', [ABitmap.Width, ABitmap.Height]));
      // gestosc ustawiona w programie albo z naglowka pliku (PCX)
      if ADpi > 0 then
        DpiX := ADpi
      else
        DpiX := Info.Dpi;
      if DpiX > 0 then
      begin
        AddVal(T('Resolution'), Format('%d DPI', [Round(DpiX)]));
        AddVal(T('Print size'), FormatFloat('0.0', ABitmap.Width * 25.4 / DpiX, FS) +
          ' × ' + FormatFloat('0.0', ABitmap.Height * 25.4 / DpiX, FS) + ' mm');
      end;
      AddVal(StripLabelColon(T('Number of colours:')),
        FormatFloat('#,##0', Colors, FS));
      AddVal(T('Size in memory'), BytesText(MemoryBytes));

      // kolor z naglowka pliku (PCX, Photo CD, TGA, IFF, retro); SVG nie
      // ma trybu kolorow
      if Info.Mode <> fcmUnknown then
      begin
        AddLine('');
        AddLine(T('Colour'));
        AddLine('');
        case Info.Mode of
          fcmRGB: AddVal(T('Colour mode'), 'RGB');
          fcmRGBA: AddVal(T('Colour mode'), 'RGBA');
          fcmGray: AddVal(T('Colour mode'), T('Greyscale'));
          fcmPalette: AddVal(T('Colour mode'),
            Format(T('Palette (%d colours)'), [Info.PaletteColors]));
          fcmPhotoYCC: AddVal(T('Colour mode'), 'Photo YCC');
        end;
        if Info.BitDepth > 0 then
          AddVal(T('Bit depth'), IntToStr(Info.BitDepth));
        AddVal(T('Colour profile (ICC)'), T('None'));
        if Info.Mode = fcmPhotoYCC then
          AddLine('  ' + T('Converted to sRGB'));
      end;
      AddFormatDetails;
      AddPhotoDescription;
    end
    else
      AddLine(T('Could not open the file to read metadata.'));
  finally
    GPImg.Free;
    MS.Free;
    ThumbLines.Free;
  end;
end;

end.
