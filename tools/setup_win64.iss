; ============================================================
;   Fotografista - instalator EXE (Inno Setup 6), wersja 64-bit
;   Zrodlo: Win64\Release (Fotografista.exe + sk4d.dll + lcms2.dll 64-bit)
;   Wynik:  dist\Fotografista_<VER>_Win64_Setup.exe
;   UWAGA: kompilowac TYLKO po przebudowie Release Win64 w IDE.
;   AppId inny niz w wersji 32-bit - obie instalacje sa niezalezne.
; ============================================================

#define AppName    "Fotografista"
#define AppVersion "2.1.1"
#define Root       AddBackslash(SourcePath) + ".."
#define ProgId     "Fotografista"
#define Release    Root + "\Win64\Release"

[Setup]
AppId={{3F1C2B7A-8D64-4E2F-9A51-7C0E6B9D4A21}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion} (64-bit)
AppPublisher=Adam Bogumił Mierzwa
VersionInfoVersion={#AppVersion}
DefaultDirName={autopf}\{#AppName}
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
PrivilegesRequiredOverridesAllowed=dialog
OutputDir={#Root}\dist
OutputBaseFilename={#AppName}_{#AppVersion}_Win64_Setup
SetupIconFile={#Root}\fotografista.ico
UninstallDisplayIcon={app}\Fotografista.exe
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
ChangesAssociations=yes

; Jezyki instalatora (decyzja autora 2026-12-05):
; - angielski PIERWSZY: gdy jezyka systemu nie ma na liscie, Inno wybiera
;   pierwszy wpis (pomoc Inno, [Languages]); kupujacy spoza Polski maja
;   dostac angielski, nie polskie okno wyboru jezyka.
; - bez afrikaans: Inno Setup 6 nie ma Afrikaans.isl, a wlasny plik
;   jezykowy trzeba by dopasowywac przy kazdej aktualizacji Inno.
;   Program ma afrikaans; instalator na takim systemie pokaze angielski.
[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "polish";  MessagesFile: "compiler:Languages\Polish.isl"
Name: "czech";   MessagesFile: "compiler:Languages\Czech.isl"
Name: "french";  MessagesFile: "compiler:Languages\French.isl"
Name: "german";  MessagesFile: "compiler:Languages\German.isl"
Name: "italian"; MessagesFile: "compiler:Languages\Italian.isl"
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"
Name: "portuguese"; MessagesFile: "compiler:Languages\Portuguese.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "{#Release}\Fotografista.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Release}\sk4d.dll";         DestDir: "{app}"; Flags: ignoreversion
Source: "{#Release}\lcms2.dll";        DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\Fotografista.exe"
Name: "{autodesktop}\{#AppName}";  Filename: "{app}\Fotografista.exe"; Tasks: desktopicon

; Typy plikow (2026-12-28): program pojawia sie w „Otworz za pomoca”, a domyslny
; program do zdjec wybiera uzytkownik w Windows. HKA = HKLM albo HKCU, zaleznie
; od wybranego sposobu instalacji. Bez RAW, HEIC, AVIF i JPEG XL (wymagaja kodeka
; ze Sklepu) i bez .scr (w Windows to wygaszacz ekranu, czyli program).
; Ta sama lista w packaging\x64\AppxManifest.xml; tam bez .pcd.
[Registry]
Root: HKA; Subkey: "Software\Classes\{#ProgId}.Image"; ValueType: string; ValueName: ""; ValueData: "Fotografista"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\{#ProgId}.Image\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\Fotografista.exe,0"
Root: HKA; Subkey: "Software\Classes\{#ProgId}.Image\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\Fotografista.exe"" ""%1"""
Root: HKA; Subkey: "Software\Classes\{#ProgId}.Macro"; ValueType: string; ValueName: ""; ValueData: "Fotografista (.fmacro)"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\{#ProgId}.Macro\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: "{app}\Fotografista.exe,0"
Root: HKA; Subkey: "Software\Classes\{#ProgId}.Macro\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\Fotografista.exe"" ""%1"""
Root: HKA; Subkey: "Software\Classes\.jpg\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.jpeg\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.jpe\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.jfif\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.png\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.webp\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.bmp\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.dib\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.gif\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.tif\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.tiff\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.tga\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.svg\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.pcx\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.pcc\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.pct\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.pict\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.pic\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.pcd\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.iff\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.ilbm\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.lbm\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.koa\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.pi1\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.pi2\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.pi3\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.pc1\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.pc2\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.pc3\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.neo\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.mac\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.pntg\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.pnt\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Image"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.fmacro\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}.Macro"; ValueData: ""; Flags: uninsdeletevalue

[Run]
Filename: "{app}\Fotografista.exe"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent
