unit uPrefs;

interface

uses
  System.SysUtils, System.Types, System.Classes, System.Math,
  Vcl.Graphics, Vcl.Menus, Vcl.Forms,
  Winapi.Windows, System.IniFiles, uI18n;

const
  MAX_RECENT = 20;
  cThemeAuto = '*auto*';   // motyw zgodny z trybem jasnym/ciemnym Windows

type
  TDuotonePreset = record
    Name: string;
    Colors: array[0..3] of TColor;
  end;

  TPrefs = record
    { Interface }
    CanvasBG: TColor;
    RememberWin: Boolean;
    UIFontSize: Integer;
    RecentFilesCount: Integer;
    ThemeName: string;
    Language: Integer; // -1 = auto (DetectLanguage), 0..8 = TLanguage
    BrushCursorMode: Integer; // 0 = ring (default), 1 = crosshair
    BrushCrosshairCenter: Boolean; // False = ring center empty (default)
    RecentFiles: array[0..MAX_RECENT - 1] of string;
    { Window position }
    WinLeft: Integer;
    WinTop: Integer;
    WinWidth: Integer;
    WinHeight: Integer;
    WinMaximized: Boolean;
    WinFullScreen: Boolean;  // Widok -> Pelny ekran przy wyjsciu
    { Quality }
    JPGQuality: Integer;
    WebPQuality: Integer;
    TIFFCompression: Integer; // 0=LZW, 1=bez kompresji, 2=JPEG
    TIFFJPEGQuality: Integer;
    GIFDither: Boolean;       // GIF: roztrzasanie Floyda-Steinberga (domyslnie), wylaczone - najblizszy kolor palety
    KeepMetadata: Boolean;    // EXIF z otwartego pliku przy zapisie JPEG/TIFF/WebP
    StripGPS: Boolean;        // przy tym bez lokalizacji GPS
    { Performance }
    MaxResolution: string;
    SmoothPreview: Boolean;
    MacroBuiltins: Boolean; // Zarzadzanie makrami i wsad: tez makra z programu, domyslnie wlaczone
    LutBuiltins: Boolean;   // okno LUT: na liscie tez wyglady z programu, domyslnie wlaczone
    PixelGrid: Boolean;     // Widok - Siatka pikseli (od 800%), domyslnie wylaczona
    UseGPU: Boolean;        // karta graficzna tam, gdzie funkcja ja obsluguje (dzis: koder wideo Timelapse)
    UndoLimit: Integer;   // kroki Cofnij: 0 = bez limitu, 20 / 50 / 100
    { Colour }
    AskFixExt: Boolean;     // pytanie o zmiane blednego rozszerzenia po otwarciu pliku
    SingleWindow: Boolean;  // jedno okno programu (uSingleInstance), domyslnie wylaczone
    LoadICCProfile: Boolean;  // profil ICC przy otwieraniu pliku (domyslnie wlaczone)
    ICCIntent: Integer;       // metoda przeliczania ICC (0..3), domyslnie 1 = wzgledna kolorymetryczna
    ICCBPC: Boolean;          // kompensacja czerni (BPC); domyslnie wlaczona (wzgledna kolorymetryczna + BPC)
    ProofProfile: string;     // Podglad wydruku: pelna sciezka profilu druku; '' = domyslny
    ProofGamut: Boolean;      // Podglad wydruku: zaznaczanie kolorow poza gama
    ShowClipping: Boolean;    // podglad korekt tonalnych: czysta biel na czerwono, czern na niebiesko
    ShowWBNeutral: Boolean;   // Balans bieli: obszary neutralne na zielono, przepalone na fioletowo
    RecentColors: string;     // okno wyboru koloru (uColorPicker): 'RRGGBB,...', najnowszy pierwszy, do 12
    CustomColors: string;     // okno wyboru koloru: kolory niestandardowe, jak RecentColors, dodawane przyciskiem
    { Tools }
    WatermarkParams: string;  // ostatnie ustawienia Znaku wodnego (uWatermark.WatermarkParamsToStr); '' = domyslne
    { Effects }
    DuplicatorParams: string; // ostatnie ustawienia Duplikatora (uDuplicator.DupSettingsToStr); '' = domyslne
    DuotonePresets: array of TDuotonePreset;
  end;

var
  Prefs: TPrefs;

function GetPrefsPath: string;
procedure LoadPrefs;
procedure SavePrefs;
procedure SaveWindowPos(AForm: TObject);
procedure RestoreWindowPos(AForm: TObject);
procedure AddRecentFile(const APath: string);
procedure RebuildRecentMenu(AFileMenu: TMenuItem;
  AInsertBefore: TMenuItem; AClickEvent: TNotifyEvent);
function ResolveThemeName(const AName: string): string;

implementation

uses
  System.Win.Registry, System.NetEncoding;

const
  // Domyslny limit krokow Cofnij: Win64 bez limitu (jak w wersji Hollywood);
  // Win32 - 2 GB przestrzeni adresowej procesu, domyslnie 20 jak dotad.
  {$IFDEF WIN64}
  cUndoLimitDefault = 0;
  {$ELSE}
  cUndoLimitDefault = 20;
  {$ENDIF}

function GetPrefsPath: string;
var
  AppData: string;
begin
  AppData := GetEnvironmentVariable('APPDATA');
  Result := IncludeTrailingPathDelimiter(AppData) + 'Fotografista';
  ForceDirectories(Result);
  Result := IncludeTrailingPathDelimiter(Result) + 'fotografista.ini';
end;

// TIniFile zapisuje ANSI: tekst z literami spoza strony kodowej systemu idzie
// jako Base64 z UTF-8 (nazwy plikow, wlasne nazwy); reszta czytelnie, jak dotad.
const
  cIniUtf8 = 'utf8:';

function ToIni(const S: string): string;
begin
  if string(AnsiString(S)) = S then
    Result := S
  else
    Result := cIniUtf8 + TNetEncoding.Base64String.Encode(S);
end;

function FromIni(const S: string): string;
begin
  Result := S;
  if Copy(S, 1, Length(cIniUtf8)) <> cIniUtf8 then Exit;
  try
    Result := TNetEncoding.Base64String.Decode(Copy(S, Length(cIniUtf8) + 1, MaxInt));
  except
    Result := '';
  end;
end;

procedure LoadPrefs;
var
  Ini: TIniFile;
  I: Integer;
begin
  Prefs.CanvasBG := RGB(80, 80, 80);
  Prefs.RememberWin := True;
  Prefs.UIFontSize := 0;
  Prefs.RecentFilesCount := 5;
  Prefs.WinLeft := -1;
  Prefs.WinTop := -1;
  Prefs.WinWidth := 900;
  Prefs.WinHeight := 600;
  Prefs.WinMaximized := True;
  Prefs.WinFullScreen := False;
  for I := 0 to MAX_RECENT - 1 do
    Prefs.RecentFiles[I] := '';
  Prefs.JPGQuality := 90;
  Prefs.WebPQuality := 90;
  Prefs.KeepMetadata := True;
  Prefs.StripGPS := False;
  Prefs.TIFFCompression := 0;
  Prefs.TIFFJPEGQuality := 85;
  Prefs.GIFDither := True;
  Prefs.MaxResolution := 'original';
  Prefs.SmoothPreview := True;
  Prefs.LutBuiltins := True;
  Prefs.AskFixExt := True;
  Prefs.SingleWindow := False;
  Prefs.MacroBuiltins := True;
  Prefs.PixelGrid := False;
  Prefs.UseGPU := True;
  Prefs.UndoLimit := cUndoLimitDefault;
  Prefs.LoadICCProfile := True;
  Prefs.ICCIntent := 1;      // wzgledna kolorymetryczna (jak dotad)
  Prefs.ICCBPC := True;      // domyslnie wlaczona (standard: wzgl. kolorymetryczna + BPC)
  Prefs.ProofProfile := '';
  Prefs.ProofGamut := False;
  Prefs.ShowClipping := False;
  Prefs.ShowWBNeutral := False;
  Prefs.ThemeName := 'Windows';
  Prefs.Language := -1;
  Prefs.BrushCursorMode := 0;
  Prefs.BrushCrosshairCenter := False;
  SetLength(Prefs.DuotonePresets, 0);
  Prefs.DuplicatorParams := '';

  if not FileExists(GetPrefsPath) then
    Exit;

  Ini := TIniFile.Create(GetPrefsPath);
  try
    Prefs.CanvasBG := Ini.ReadInteger('Interface', 'CanvasBG', Prefs.CanvasBG);
    Prefs.RememberWin := Ini.ReadBool('Interface', 'RememberWin', Prefs.RememberWin);
    Prefs.UIFontSize := Ini.ReadInteger('Interface', 'UIFontSize', Prefs.UIFontSize);
    if (Prefs.UIFontSize < -1) or (Prefs.UIFontSize > 3) then
      Prefs.UIFontSize := 0;
    Prefs.RecentFilesCount := Ini.ReadInteger('Interface', 'RecentFilesCount', Prefs.RecentFilesCount);
    Prefs.RecentFilesCount := EnsureRange(Prefs.RecentFilesCount, 0, MAX_RECENT);
    for I := 0 to MAX_RECENT - 1 do
      Prefs.RecentFiles[I] := FromIni(Ini.ReadString('Recent', IntToStr(I), ''));
    Prefs.JPGQuality := Ini.ReadInteger('Quality', 'JPGQuality', Prefs.JPGQuality);
    Prefs.WebPQuality := Ini.ReadInteger('Quality', 'WebPQuality', Prefs.WebPQuality);
    Prefs.KeepMetadata := Ini.ReadBool('Quality', 'KeepMetadata', Prefs.KeepMetadata);
    Prefs.StripGPS := Ini.ReadBool('Quality', 'StripGPS', Prefs.StripGPS);
    Prefs.TIFFCompression := Ini.ReadInteger('Quality', 'TIFFCompression', Prefs.TIFFCompression);
    Prefs.TIFFJPEGQuality := Ini.ReadInteger('Quality', 'TIFFJPEGQuality', Prefs.TIFFJPEGQuality);
    Prefs.GIFDither := Ini.ReadBool('Quality', 'GIFDither', Prefs.GIFDither);
    Prefs.MaxResolution := Ini.ReadString('Performance', 'MaxResolution', Prefs.MaxResolution);
    Prefs.SmoothPreview := Ini.ReadBool('Performance', 'SmoothPreview', Prefs.SmoothPreview);
    Prefs.LutBuiltins := Ini.ReadBool('Interface', 'LutBuiltins', Prefs.LutBuiltins);
    Prefs.AskFixExt := Ini.ReadBool('Interface', 'AskFixExt', Prefs.AskFixExt);
    Prefs.SingleWindow := Ini.ReadBool('Interface', 'SingleWindow', Prefs.SingleWindow);
    Prefs.MacroBuiltins := Ini.ReadBool('Interface', 'MacroBuiltins', Prefs.MacroBuiltins);
    Prefs.PixelGrid := Ini.ReadBool('Interface', 'PixelGrid', Prefs.PixelGrid);
    Prefs.UseGPU := Ini.ReadBool('Performance', 'UseGPU', Prefs.UseGPU);
    Prefs.UndoLimit := Ini.ReadInteger('Performance', 'UndoLimit', Prefs.UndoLimit);
    Prefs.LoadICCProfile := Ini.ReadBool('Colour', 'LoadICCProfile', Prefs.LoadICCProfile);
    Prefs.ICCIntent := Ini.ReadInteger('Colour', 'ICCIntent', Prefs.ICCIntent);
    if (Prefs.ICCIntent < 0) or (Prefs.ICCIntent > 3) then
      Prefs.ICCIntent := 1;
    Prefs.ICCBPC := Ini.ReadBool('Colour', 'ICCBPC', Prefs.ICCBPC);
    Prefs.ProofProfile := FromIni(Ini.ReadString('Colour', 'ProofProfile', Prefs.ProofProfile));
    Prefs.ProofGamut := Ini.ReadBool('Colour', 'ProofGamut', Prefs.ProofGamut);
    Prefs.ShowClipping := Ini.ReadBool('Colour', 'ShowClipping', Prefs.ShowClipping);
    Prefs.ShowWBNeutral := Ini.ReadBool('Colour', 'ShowWBNeutral', Prefs.ShowWBNeutral);
    Prefs.RecentColors := Ini.ReadString('Colour', 'RecentColors', '');
    Prefs.CustomColors := Ini.ReadString('Colour', 'CustomColors', '');
    // Base64 z UTF-8: TIniFile zapisuje ANSI, a tekst znaku moze miec dowolne litery
    try
      Prefs.WatermarkParams := TNetEncoding.Base64String.Decode(
        Ini.ReadString('Tools', 'Watermark', ''));
    except
      Prefs.WatermarkParams := '';
    end;
    // jw. - sciezki plikow oryginalow moga miec dowolne litery
    try
      Prefs.DuplicatorParams := TNetEncoding.Base64String.Decode(
        Ini.ReadString('Effects', 'Duplicator', ''));
    except
      Prefs.DuplicatorParams := '';
    end;
    if not (Prefs.UndoLimit in [0, 20, 50, 100]) then
      Prefs.UndoLimit := cUndoLimitDefault;
    Prefs.ThemeName := Ini.ReadString('Interface', 'ThemeName', Prefs.ThemeName);
    Prefs.Language := Ini.ReadInteger('Interface', 'Language', -1);
    if (Prefs.Language < -1) or (Prefs.Language > 8) then
      Prefs.Language := -1;
    Prefs.BrushCursorMode := Ini.ReadInteger('Interface', 'BrushCursorMode', Prefs.BrushCursorMode);
    if (Prefs.BrushCursorMode < 0) or (Prefs.BrushCursorMode > 1) then
      Prefs.BrushCursorMode := 0;
    Prefs.BrushCrosshairCenter := Ini.ReadBool('Interface', 'BrushCrosshairCenter', Prefs.BrushCrosshairCenter);
    Prefs.WinLeft := Ini.ReadInteger('Window', 'Left', Prefs.WinLeft);
    Prefs.WinTop := Ini.ReadInteger('Window', 'Top', Prefs.WinTop);
    Prefs.WinWidth := Ini.ReadInteger('Window', 'Width', Prefs.WinWidth);
    Prefs.WinHeight := Ini.ReadInteger('Window', 'Height', Prefs.WinHeight);
    Prefs.WinMaximized := Ini.ReadBool('Window', 'Maximized', Prefs.WinMaximized);
    Prefs.WinFullScreen := Ini.ReadBool('Window', 'FullScreen', Prefs.WinFullScreen);

    // zakres: uszkodzona liczba w pliku nie moze zablokowac startu programu
    SetLength(Prefs.DuotonePresets,
      EnsureRange(Ini.ReadInteger('DuotonePresets', 'Count', 0), 0, 1000));
    for I := 0 to Length(Prefs.DuotonePresets) - 1 do
    begin
      Prefs.DuotonePresets[I].Name := FromIni(Ini.ReadString('DuotonePresets', 'Name' + IntToStr(I), ''));
      Prefs.DuotonePresets[I].Colors[0] := Ini.ReadInteger('DuotonePresets', 'C0_' + IntToStr(I), 0);
      Prefs.DuotonePresets[I].Colors[1] := Ini.ReadInteger('DuotonePresets', 'C1_' + IntToStr(I), 0);
      Prefs.DuotonePresets[I].Colors[2] := Ini.ReadInteger('DuotonePresets', 'C2_' + IntToStr(I), 0);
      Prefs.DuotonePresets[I].Colors[3] := Ini.ReadInteger('DuotonePresets', 'C3_' + IntToStr(I), 0);
    end;
  finally
    Ini.Free;
  end;
end;
procedure SavePrefs;
var
  Ini: TIniFile;
  I: Integer;
begin
  try
  Ini := TIniFile.Create(GetPrefsPath);
  try
    Ini.WriteInteger('Interface', 'CanvasBG', Prefs.CanvasBG);
    Ini.WriteBool('Interface', 'RememberWin', Prefs.RememberWin);
    Ini.WriteInteger('Interface', 'UIFontSize', Prefs.UIFontSize);
    Ini.WriteInteger('Interface', 'RecentFilesCount', Prefs.RecentFilesCount);
    Ini.WriteString('Interface', 'ThemeName', Prefs.ThemeName);
    Ini.WriteInteger('Interface', 'Language', Prefs.Language);
    Ini.WriteInteger('Interface', 'BrushCursorMode', Prefs.BrushCursorMode);
    Ini.WriteBool('Interface', 'BrushCrosshairCenter', Prefs.BrushCrosshairCenter);
    for I := 0 to MAX_RECENT - 1 do
      Ini.WriteString('Recent', IntToStr(I), ToIni(Prefs.RecentFiles[I]));
    Ini.WriteInteger('Quality', 'JPGQuality', Prefs.JPGQuality);
    Ini.WriteInteger('Quality', 'WebPQuality', Prefs.WebPQuality);
    Ini.WriteBool('Quality', 'KeepMetadata', Prefs.KeepMetadata);
    Ini.WriteBool('Quality', 'StripGPS', Prefs.StripGPS);
    Ini.WriteInteger('Quality', 'TIFFCompression', Prefs.TIFFCompression);
    Ini.WriteInteger('Quality', 'TIFFJPEGQuality', Prefs.TIFFJPEGQuality);
    Ini.WriteBool('Quality', 'GIFDither', Prefs.GIFDither);
    Ini.WriteString('Performance', 'MaxResolution', Prefs.MaxResolution);
    Ini.WriteBool('Performance', 'SmoothPreview', Prefs.SmoothPreview);
    Ini.WriteBool('Interface', 'LutBuiltins', Prefs.LutBuiltins);
    Ini.WriteBool('Interface', 'AskFixExt', Prefs.AskFixExt);
    Ini.WriteBool('Interface', 'SingleWindow', Prefs.SingleWindow);
    Ini.WriteBool('Interface', 'MacroBuiltins', Prefs.MacroBuiltins);
    Ini.WriteBool('Interface', 'PixelGrid', Prefs.PixelGrid);
    Ini.WriteBool('Performance', 'UseGPU', Prefs.UseGPU);
    Ini.WriteInteger('Performance', 'UndoLimit', Prefs.UndoLimit);
    Ini.WriteBool('Colour', 'LoadICCProfile', Prefs.LoadICCProfile);
    Ini.WriteInteger('Colour', 'ICCIntent', Prefs.ICCIntent);
    Ini.WriteBool('Colour', 'ICCBPC', Prefs.ICCBPC);
    Ini.WriteString('Colour', 'ProofProfile', ToIni(Prefs.ProofProfile));
    Ini.WriteBool('Colour', 'ProofGamut', Prefs.ProofGamut);
    Ini.WriteBool('Colour', 'ShowClipping', Prefs.ShowClipping);
    Ini.WriteBool('Colour', 'ShowWBNeutral', Prefs.ShowWBNeutral);
    Ini.WriteString('Colour', 'RecentColors', Prefs.RecentColors);
    Ini.WriteString('Colour', 'CustomColors', Prefs.CustomColors);
    Ini.WriteString('Tools', 'Watermark',
      TNetEncoding.Base64String.Encode(Prefs.WatermarkParams));
    Ini.WriteString('Effects', 'Duplicator',
      TNetEncoding.Base64String.Encode(Prefs.DuplicatorParams));
    Ini.WriteInteger('Window', 'Left', Prefs.WinLeft);
    Ini.WriteInteger('Window', 'Top', Prefs.WinTop);
    Ini.WriteInteger('Window', 'Width', Prefs.WinWidth);
    Ini.WriteInteger('Window', 'Height', Prefs.WinHeight);
    Ini.WriteBool('Window', 'Maximized', Prefs.WinMaximized);
    Ini.WriteBool('Window', 'FullScreen', Prefs.WinFullScreen);

    Ini.WriteInteger('DuotonePresets', 'Count', Length(Prefs.DuotonePresets));
    for I := 0 to Length(Prefs.DuotonePresets) - 1 do
    begin
      Ini.WriteString('DuotonePresets', 'Name' + IntToStr(I), ToIni(Prefs.DuotonePresets[I].Name));
      Ini.WriteInteger('DuotonePresets', 'C0_' + IntToStr(I), Prefs.DuotonePresets[I].Colors[0]);
      Ini.WriteInteger('DuotonePresets', 'C1_' + IntToStr(I), Prefs.DuotonePresets[I].Colors[1]);
      Ini.WriteInteger('DuotonePresets', 'C2_' + IntToStr(I), Prefs.DuotonePresets[I].Colors[2]);
      Ini.WriteInteger('DuotonePresets', 'C3_' + IntToStr(I), Prefs.DuotonePresets[I].Colors[3]);
    end;
  finally
    Ini.Free;
  end;
  except
    // pelny dysk, plik zablokowany albo tylko do odczytu: ustawienia zostaja
    // w pamieci do konca pracy. Wyjatek z FormClose nie pozwalal zamknac
    // programu, a przy otwieraniu zdjecia udawal blad wczytania (2026-12-23)
    on EIniFileException do ;
  end;
end;

procedure SaveWindowPos(AForm: TObject);
var
  F: TForm;
begin
  F := TForm(AForm);
  Prefs.WinMaximized := (F.WindowState = wsMaximized);
  if F.WindowState = wsMaximized then
  begin
    Prefs.WinLeft := F.Left;
    Prefs.WinTop := F.Top;
    Prefs.WinWidth := F.Width;
    Prefs.WinHeight := F.Height;
  end
  else
  begin
    Prefs.WinLeft := F.Left;
    Prefs.WinTop := F.Top;
    Prefs.WinWidth := F.Width;
    Prefs.WinHeight := F.Height;
  end;
  SavePrefs;
end;

// Okno zapamietane na monitorze, ktorego juz nie ma (odlaczony, inna
// rozdzielczosc), otwieralo sie poza ekranem. Pasek tytulu musi byc widoczny.
procedure KeepOnScreen(F: TForm);
var
  Cap: Integer;
  Bar, Work, Seen: TRect;
begin
  Cap := GetSystemMetrics(SM_CYCAPTION);
  Bar := Rect(F.Left, F.Top, F.Left + F.Width, F.Top + Cap);
  Work := Screen.MonitorFromRect(Bar, mdNearest).WorkareaRect;
  Seen := TRect.Intersect(Bar, Work);
  if (Seen.Width >= 100) and (Seen.Height * 2 >= Cap) then Exit;
  F.Width := Min(F.Width, Work.Width);
  F.Height := Min(F.Height, Work.Height);
  F.Left := Work.Left + (Work.Width - F.Width) div 2;
  F.Top := Work.Top + (Work.Height - F.Height) div 2;
end;

procedure RestoreWindowPos(AForm: TObject);
var
  F: TForm;
begin
  if not Prefs.RememberWin then
    Exit;
  F := TForm(AForm);
  if Prefs.WinLeft >= 0 then
  begin
    F.Left := Prefs.WinLeft;
    F.Top := Prefs.WinTop;
    F.Width := Prefs.WinWidth;
    F.Height := Prefs.WinHeight;
    KeepOnScreen(F);
  end;
  if Prefs.WinMaximized then
    F.WindowState := wsMaximized
  else
    F.WindowState := wsNormal;
end;

procedure AddRecentFile(const APath: string);
var
  I, J: Integer;
begin
  if Prefs.RecentFilesCount = 0 then
    Exit;

  for I := 0 to Prefs.RecentFilesCount - 1 do
    if SameText(Prefs.RecentFiles[I], APath) then
    begin
      for J := I to Prefs.RecentFilesCount - 2 do
        Prefs.RecentFiles[J] := Prefs.RecentFiles[J + 1];
      Prefs.RecentFiles[Prefs.RecentFilesCount - 1] := '';
      Break;
    end;

  for I := Prefs.RecentFilesCount - 1 downto 1 do
    Prefs.RecentFiles[I] := Prefs.RecentFiles[I - 1];
  Prefs.RecentFiles[0] := APath;

  SavePrefs;
end;

var
  RecentItems: array of TMenuItem;

procedure RebuildRecentMenu(AFileMenu: TMenuItem;
  AInsertBefore: TMenuItem; AClickEvent: TNotifyEvent);
var
  I, Idx: Integer;
  Item: TMenuItem;
begin
  for I := High(RecentItems) downto 0 do
  begin
    if Assigned(RecentItems[I]) then
    begin
      AFileMenu.Remove(RecentItems[I]);
      RecentItems[I].Free;
    end;
  end;
  SetLength(RecentItems, 0);

  if Prefs.RecentFilesCount = 0 then
    Exit;

  SetLength(RecentItems, Prefs.RecentFilesCount);
  Idx := AFileMenu.IndexOf(AInsertBefore);

  for I := 0 to Prefs.RecentFilesCount - 1 do
  begin
    Item := TMenuItem.Create(AFileMenu.Owner);
    if Prefs.RecentFiles[I] <> '' then
    begin
      Item.Caption := ExtractFileName(Prefs.RecentFiles[I]);
      Item.Hint := Prefs.RecentFiles[I];
      Item.Tag := I;
      Item.OnClick := AClickEvent;
    end
    else
    begin
      Item.Caption := T('(none)');   // klucz ID 17 (do 2026-10-23 bez T())
      Item.Enabled := False;
      Item.Tag := -1;
    end;
    RecentItems[I] := Item;
    AFileMenu.Insert(Idx + 1, Item);
    TranslateMenuItem(Item);
    Inc(Idx);
  end;
end;

function SystemUsesLightTheme: Boolean;
var
  Reg: TRegistry;
begin
  Result := True;
  Reg := TRegistry.Create(KEY_READ);
  try
    Reg.RootKey := HKEY_CURRENT_USER;
    if Reg.OpenKeyReadOnly('Software\Microsoft\Windows\CurrentVersion\Themes\Personalize') then
    begin
      if Reg.ValueExists('AppsUseLightTheme') then
        Result := Reg.ReadInteger('AppsUseLightTheme') <> 0;
      Reg.CloseKey;
    end;
  finally
    Reg.Free;
  end;
end;

function ResolveThemeName(const AName: string): string;
begin
  if AName = cThemeAuto then
  begin
    if SystemUsesLightTheme then
      Result := 'Windows11 Modern Light'
    else
      Result := 'Windows11 Modern Dark';
  end
  else
    Result := AName;
end;

end.
