unit uSingleInstance;

// Jedno okno programu (Ustawienia - Interfejs, 2026-12-28). Drugie uruchomienie
// oddaje plik dzialajacemu oknu i konczy sie; dzialajace okno wychodzi na wierzch.
// Pole wylaczone = kazde uruchomienie ma wlasne okno, jak dawniej.

interface

uses
  Winapi.Windows, Winapi.Messages;

const
  cOpenFileMsg = $464F544F;   // COPYDATASTRUCT.dwData: sciezka pliku (UTF-16)

// Znak rozpoznawczy okna glownego. Klasa TfrmMain jest zbyt pospolita, a tytul
// zmienia sie z plikiem. Wolane przy kazdym utworzeniu i zniszczeniu uchwytu.
procedure MarkMainWindow(Wnd: HWND);
procedure UnmarkMainWindow(Wnd: HWND);

// True = plik oddany dzialajacemu oknu, ten program ma sie zakonczyc.
// False = nie ma innego okna albo nie odpowiada: zwykly start.
// Po False trzeba zawolac EndSingleStart, gdy okno glowne juz jest.
function HandOverToRunning: Boolean;
procedure EndSingleStart;

// Sciezka z WM_COPYDATA; False = komunikat nie od nas.
function ReadOpenFileMsg(const Msg: TWMCopyData; out APath: string): Boolean;

implementation

uses
  System.SysUtils;

const
  cMainProp = 'Fotografista.MainWindow';
  cStartMutex = 'Local\Fotografista.Start';
  cStartWaitMs = 10000;
  cAnswerMs = 15000;

var
  gStartMutex: THandle = 0;

procedure MarkMainWindow(Wnd: HWND);
begin
  SetProp(Wnd, cMainProp, 1);
end;

procedure UnmarkMainWindow(Wnd: HWND);
begin
  RemoveProp(Wnd, cMainProp);
end;

function FindMainProc(Wnd: HWND; Param: LPARAM): BOOL; stdcall;
type
  PHWND = ^HWND;
begin
  Result := True;
  if GetProp(Wnd, cMainProp) <> 0 then
  begin
    PHWND(Param)^ := Wnd;
    Result := False;   // okna ida od wierzchu: pierwsze = ostatnio uzywane
  end;
end;

procedure EndSingleStart;
begin
  if gStartMutex = 0 then Exit;
  ReleaseMutex(gStartMutex);
  CloseHandle(gStartMutex);
  gStartMutex := 0;
end;

function HandOverToRunning: Boolean;
var
  Wnd: HWND;
  Pid: DWORD;
  Path: string;
  Data: TCopyDataStruct;
  Answer: DWORD_PTR;
begin
  Result := False;
  // kilka zdjec otwartych naraz z Eksploratora to kilka uruchomien w tej samej
  // chwili: nastepne czekaja, az pierwsze utworzy okno glowne
  gStartMutex := CreateMutex(nil, False, cStartMutex);
  if gStartMutex <> 0 then
    WaitForSingleObject(gStartMutex, cStartWaitMs);

  Wnd := 0;
  EnumWindows(@FindMainProc, LPARAM(@Wnd));
  if Wnd = 0 then Exit;

  Path := '';
  if ParamCount >= 1 then
    Path := ExpandFileName(ParamStr(1));
  // prawo wyjscia na wierzch ma program uruchomiony przez uzytkownika, czyli ten
  Pid := 0;
  GetWindowThreadProcessId(Wnd, Pid);
  AllowSetForegroundWindow(Pid);
  Data.dwData := cOpenFileMsg;
  Data.cbData := Length(Path) * SizeOf(Char);
  Data.lpData := PChar(Path);
  Answer := 0;
  Result := (SendMessageTimeout(Wnd, WM_COPYDATA, 0, LPARAM(@Data), SMTO_NORMAL,
    cAnswerMs, @Answer) <> 0) and (Answer = 1);
  if Result then
    EndSingleStart;
end;

function ReadOpenFileMsg(const Msg: TWMCopyData; out APath: string): Boolean;
begin
  APath := '';
  Result := (Msg.CopyDataStruct <> nil) and
    (Msg.CopyDataStruct^.dwData = cOpenFileMsg);
  if Result and (Msg.CopyDataStruct^.cbData >= SizeOf(Char)) then
    SetString(APath, PChar(Msg.CopyDataStruct^.lpData),
      Msg.CopyDataStruct^.cbData div SizeOf(Char));
end;

end.
