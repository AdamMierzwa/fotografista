unit uUndo;

interface

uses
  Winapi.Windows, Vcl.Graphics;   // Windows przed Graphics: TBitmap = Vcl.Graphics.TBitmap

procedure UndoInit;
// Limit krokow Cofnij z ustawien (Ustawienia > Wydajnosc, Prefs.UndoLimit):
// 0 = bez limitu. Zmniejszenie od razu usuwa najstarsze kroki ponad limit.
procedure UndoSetLimit(ALimit: Integer);
// AName = '' : stan WSTEPNY (efekt z oknem) - zostaje na stosie dopiero po
// UndoCommit (FinishEffect); niezatwierdzony (Anuluj) znika przy nastepnym
// zapisie, Cofnij lub Ponow. AName <> '' : stan od razu zatwierdzony.
procedure UndoPush(ABmp: TBitmap; const AName: string = '');
procedure UndoPushMasked(ABmp, AMask: TBitmap; AProt: TBitmap = nil;
  const AName: string = '');
procedure UndoCommit(const AName: string);
// AMask/AProt var: maska z historii wraca takze, gdy obecnie jej nie ma (nil -
// maski tworzone przy pierwszym uzyciu). Krok bez maski (nil) = maska bez zmian.
// ADpi: DPI obrazu (Korektor > Zmien DPI) - wraca razem z pikselami.
function Undo(ABmp: TBitmap; var AMask: TBitmap; var AProt: TBitmap;
  var ADpi: Integer): Boolean;
function Redo(ABmp: TBitmap; var AMask: TBitmap; var AProt: TBitmap;
  var ADpi: Integer): Boolean;
function UndoRestoreOriginal(ABmp: TBitmap; var ADpi: Integer): Boolean;
// DPI biezacego obrazu, zapisywane z kazdym krokiem (UndoPush*); fMain
// ustawia je przy kazdej zmianie FImageDpi.
procedure UndoSetCurrentDpi(ADpi: Integer);
// Stan profilu ICC obrazu (Ord(TICCState) z uImageIO), zapisywany z kazdym
// krokiem jak DPI (BR-16: po Przypisz profil kolorow Cofnij przywraca tez
// stan sprzed przeliczenia). fMain ustawia go przy kazdej zmianie
// FLoadedICCState, po Undo/Redo/UndoRestoreOriginal czyta UndoCurrentICCState.
procedure UndoSetCurrentICCState(AState: Integer);
function UndoCurrentICCState: Integer;
function UndoCanUndo: Boolean;
// liczba zatwierdzonych krokow Cofnij (bez kroku wstepnego otwartego okna efektu)
function UndoDepth: Integer;
// Numer biezacego kroku liczony od otwarcia programu: jak UndoDepth, ale z krokami
// usunietymi z poczatku historii (limit, brak pamieci, Wyczysc historie) - do
// porownan "przed / po kroku", ktorych usuwanie krokow nie moze przestawic.
function UndoPos: Integer;
function UndoCanRedo: Boolean;
// Obraz sprzed ostatniego zatwierdzonego kroku, tylko do odczytu (nil gdy
// brak); dla podgladu poprzedniego stanu (klawisz P w fMain), bez zmiany stosu.
function UndoPeekTop: TBitmap;
// Ile ostatnich zatwierdzonych krokow z rzedu ma nazwe AName. ABefore: obraz
// sprzed pierwszego z nich, tylko do odczytu (nil, gdy takich krokow nie ma).
function UndoTopRun(const AName: string; out ABefore: TBitmap): Integer;
// Nazwa operacji, ktora cofnie Cofnij / przywroci Ponow ('' gdy brak).
function UndoTopName: string;
function RedoTopName: string;
// Nazwy do okna Historia: kroki Cofnij od najstarszego, kroki Ponow od tego,
// ktory wroci pierwszy.
function UndoStepNames: TArray<string>;
function RedoStepNames: TArray<string>;
// True, gdy najstarszy zachowany stan nie jest obrazem poczatkowym (limit, brak
// pamieci, Wyczysc historie).
function UndoHistoryCut: Boolean;
// AKeepImage = True: Wyczysc historie, obraz zostaje; False: nowy obraz.
procedure UndoClear(AKeepImage: Boolean = False);
// Limit krokow z ustawien (0 = bez limitu) - do wyswietlenia n/limit.
function UndoGetLimit: Integer;
// Bezpiecznik pamieci (2026-11-28): ile pamieci program moze jeszcze dostac -
// mniejsza z wolnej przestrzeni adresowej procesu (Win32: 2/4 GB) i wolnej
// pamieci zatwierdzalnej (RAM + plik wymiany).
function UndoFreeMemory: Int64;
// Ile najstarszych krokow Cofnij usunal ostatni zapis z braku pamieci (0 = zaden).
function UndoDroppedForMemory: Integer;

implementation

var
  // 20 do chwili UndoSetLimit z ustawien (fMain po wczytaniu preferencji)
  UndoLimit: Integer = 20;
  UndoStack: array of TBitmap;
  RedoStack: array of TBitmap;
  UndoMaskStack: array of TBitmap;
  RedoMaskStack: array of TBitmap;
  UndoProtStack: array of TBitmap;
  RedoProtStack: array of TBitmap;
  // Nazwy operacji rownolegle do stosow (jak g_undo_names / g_redo_names
  // w Hollywood, image_undo.hws).
  UndoNames: TArray<string>;
  RedoNames: TArray<string>;
  // DPI obrazu rownolegle do stosow (jak nazwy)
  UndoDpis: TArray<Integer>;
  RedoDpis: TArray<Integer>;
  CurrentDpi: Integer = 96;
  // stan profilu ICC rownolegle do stosow (jak DPI; 0 = icsNoProfile)
  UndoIccs: TArray<Integer>;
  RedoIccs: TArray<Integer>;
  CurrentIcc: Integer = 0;
  // Wierzch UndoStack to stan wstepny (UndoPush bez nazwy, przed oknem
  // efektu), jeszcze nie zatwierdzony przez UndoCommit.
  UndoPending: Boolean;
  // kroki usuniete przez bezpiecznik przy ostatnim zapisie (UndoDroppedForMemory)
  LastDropped: Integer;
  // wszystkie kroki usuniete z poczatku historii (UndoPos)
  DroppedTotal: Integer;
  // poczatek historii biezacego obrazu usuniety (UndoHistoryCut)
  HistoryCut: Boolean;

procedure UndoClearRedo; forward;

function UndoGetLimit: Integer;
begin
  Result := UndoLimit;
end;

function UndoDroppedForMemory: Integer;
begin
  Result := LastDropped;
end;

function UndoFreeMemory: Int64;
var
  MS: TMemoryStatusEx;
begin
  FillChar(MS, SizeOf(MS), 0);
  MS.dwLength := SizeOf(MS);
  if not GlobalMemoryStatusEx(MS) then
    Exit(High(Int64));
  if MS.ullAvailVirtual < MS.ullAvailPageFile then
    Result := Int64(MS.ullAvailVirtual)
  else
    Result := Int64(MS.ullAvailPageFile);
end;

// rozmiar pikseli bitmapy w bajtach (wiersze wyrownane do 4 bajtow)
function BmpBytes(B: TBitmap): Int64;
var
  Bpp: Integer;
begin
  if (B = nil) or (B.Width = 0) or (B.Height = 0) then Exit(0);
  case B.PixelFormat of
    pf8bit: Bpp := 1;
    pf24bit: Bpp := 3;
  else
    Bpp := 4;
  end;
  Result := Int64((B.Width * Bpp + 3) and not 3) * B.Height;
end;

// Przed zapisem kroku: gdy po nim zostaloby za malo pamieci na efekt (zapas
// = 5 x krok + 128 MB), najpierw zwalnia Ponow (i tak znika po zatwierdzeniu),
// potem usuwa najstarsze kroki Cofnij. Liczbe usunietych pokazuje pasek stanu.
procedure UndoEnsureMemory(Need: Int64);
var
  Reserve: Int64;
begin
  LastDropped := 0;
  Reserve := Need * 5 + Int64(128) * 1024 * 1024;
  if UndoFreeMemory >= Reserve then Exit;
  UndoClearRedo;
  while (Length(UndoStack) > 0) and (UndoFreeMemory < Reserve) do
  begin
    UndoStack[0].Free;
    UndoMaskStack[0].Free;
    UndoProtStack[0].Free;
    Delete(UndoStack, 0, 1);
    Delete(UndoMaskStack, 0, 1);
    Delete(UndoProtStack, 0, 1);
    Delete(UndoNames, 0, 1);
    Delete(UndoDpis, 0, 1);
    Delete(UndoIccs, 0, 1);
    Inc(LastDropped);
    Inc(DroppedTotal);
    HistoryCut := True;
  end;
end;

procedure UndoInit;
begin
  UndoClear;
end;

// Usuwa niezatwierdzony stan wstepny (okno efektu anulowane).
procedure UndoDiscardPending;
begin
  if not UndoPending then Exit;
  UndoPending := False;
  if Length(UndoStack) = 0 then Exit;
  UndoStack[High(UndoStack)].Free;
  UndoMaskStack[High(UndoMaskStack)].Free;
  UndoProtStack[High(UndoProtStack)].Free;
  SetLength(UndoStack, Length(UndoStack) - 1);
  SetLength(UndoMaskStack, Length(UndoMaskStack) - 1);
  SetLength(UndoProtStack, Length(UndoProtStack) - 1);
  SetLength(UndoNames, Length(UndoNames) - 1);
  SetLength(UndoDpis, Length(UndoDpis) - 1);
  SetLength(UndoIccs, Length(UndoIccs) - 1);
end;

// Limit (UndoLimit, 0 = bez limitu) pilnowany przy zatwierdzeniu - anulowany
// stan wstepny nie wypycha najstarszego.
procedure UndoTrim;
begin
  if UndoLimit <= 0 then Exit;
  while Length(UndoStack) > UndoLimit do
  begin
    UndoStack[0].Free;
    UndoMaskStack[0].Free;
    UndoProtStack[0].Free;
    Delete(UndoStack, 0, 1);
    Delete(UndoMaskStack, 0, 1);
    Delete(UndoProtStack, 0, 1);
    Delete(UndoNames, 0, 1);
    Delete(UndoDpis, 0, 1);
    Delete(UndoIccs, 0, 1);
    Inc(DroppedTotal);
    HistoryCut := True;
  end;
end;

procedure UndoSetLimit(ALimit: Integer);
begin
  if ALimit < 0 then ALimit := 0;
  UndoLimit := ALimit;
  UndoTrim;
end;

procedure UndoCommit(const AName: string);
begin
  if not UndoPending then Exit;
  UndoPending := False;
  UndoNames[High(UndoNames)] := AName;
  // Clear redo on new action
  UndoClearRedo;
  UndoTrim;
end;

procedure UndoSetCurrentDpi(ADpi: Integer);
begin
  CurrentDpi := ADpi;
end;

procedure UndoSetCurrentICCState(AState: Integer);
begin
  CurrentIcc := AState;
end;

function UndoCurrentICCState: Integer;
begin
  Result := CurrentIcc;
end;

procedure UndoPushFinish(const AName: string);
begin
  SetLength(UndoNames, Length(UndoNames) + 1);
  UndoNames[High(UndoNames)] := '';
  SetLength(UndoDpis, Length(UndoDpis) + 1);
  UndoDpis[High(UndoDpis)] := CurrentDpi;
  SetLength(UndoIccs, Length(UndoIccs) + 1);
  UndoIccs[High(UndoIccs)] := CurrentIcc;
  UndoPending := True;
  if AName <> '' then
    UndoCommit(AName);
end;

procedure UndoPush(ABmp: TBitmap; const AName: string);
var
  Bmp: TBitmap;
begin
  UndoDiscardPending;
  UndoEnsureMemory(BmpBytes(ABmp));
  Bmp := TBitmap.Create;
  Bmp.Assign(ABmp);
  SetLength(UndoStack, Length(UndoStack) + 1);
  UndoStack[High(UndoStack)] := Bmp;
  SetLength(UndoMaskStack, Length(UndoMaskStack) + 1);
  UndoMaskStack[High(UndoMaskStack)] := nil;
  SetLength(UndoProtStack, Length(UndoProtStack) + 1);
  UndoProtStack[High(UndoProtStack)] := nil;
  UndoPushFinish(AName);
end;

procedure UndoPushMasked(ABmp, AMask: TBitmap; AProt: TBitmap;
  const AName: string);
var
  Bmp, Msk, Prot: TBitmap;
begin
  UndoDiscardPending;
  UndoEnsureMemory(BmpBytes(ABmp) + BmpBytes(AMask) + BmpBytes(AProt));
  Bmp := TBitmap.Create;
  Bmp.Assign(ABmp);
  Msk := nil;
  if AMask <> nil then
  begin
    Msk := TBitmap.Create;
    Msk.PixelFormat := pf8bit;
    Msk.Assign(AMask);
  end;
  Prot := nil;
  if AProt <> nil then
  begin
    Prot := TBitmap.Create;
    Prot.PixelFormat := pf8bit;
    Prot.Assign(AProt);
  end;
  SetLength(UndoStack, Length(UndoStack) + 1);
  UndoStack[High(UndoStack)] := Bmp;
  SetLength(UndoMaskStack, Length(UndoMaskStack) + 1);
  UndoMaskStack[High(UndoMaskStack)] := Msk;
  SetLength(UndoProtStack, Length(UndoProtStack) + 1);
  UndoProtStack[High(UndoProtStack)] := Prot;
  UndoPushFinish(AName);
end;

// Kopie stanu biezacego dla drugiego stosu, robione PRZED zmiana stosow:
// przy bledzie (brak pamieci) nic nie jest zwalniane ani przestawiane, wyjatek
// idzie dalej, a stosy zostaja spojne (uwaga Neona, 2026-12-13).
procedure CopyCurrentState(ABmp, AMask, AProt: TBitmap;
  out ANewBmp, ANewMsk, ANewProt: TBitmap);
begin
  ANewBmp := nil;
  ANewMsk := nil;
  ANewProt := nil;
  try
    ANewBmp := TBitmap.Create;
    ANewBmp.Assign(ABmp);
    if AMask <> nil then
    begin
      ANewMsk := TBitmap.Create;
      ANewMsk.Assign(AMask);
    end;
    if AProt <> nil then
    begin
      ANewProt := TBitmap.Create;
      ANewProt.Assign(AProt);
    end;
  except
    ANewBmp.Free;   // bez FreeAndNil: modul nie uzywa System.SysUtils
    ANewMsk.Free;
    ANewProt.Free;
    ANewBmp := nil;
    ANewMsk := nil;
    ANewProt := nil;
    raise;
  end;
end;

function Undo(ABmp: TBitmap; var AMask: TBitmap; var AProt: TBitmap;
  var ADpi: Integer): Boolean;
var
  Bmp, Msk, Prot, NewBmp, NewMsk, NewProt: TBitmap;
begin
  UndoDiscardPending;
  if Length(UndoStack) = 0 then Exit(False);
  CopyCurrentState(ABmp, AMask, AProt, NewBmp, NewMsk, NewProt);
  Bmp := UndoStack[High(UndoStack)];
  Msk := UndoMaskStack[High(UndoMaskStack)];
  Prot := UndoProtStack[High(UndoProtStack)];
  SetLength(UndoStack, Length(UndoStack) - 1);
  SetLength(UndoMaskStack, Length(UndoMaskStack) - 1);
  SetLength(UndoProtStack, Length(UndoProtStack) - 1);
  // Nazwa cofnietej operacji przechodzi na stos Ponow
  SetLength(RedoNames, Length(RedoNames) + 1);
  RedoNames[High(RedoNames)] := UndoNames[High(UndoNames)];
  SetLength(UndoNames, Length(UndoNames) - 1);
  // DPI: biezace na Ponow, z Cofnij do obrazu
  SetLength(RedoDpis, Length(RedoDpis) + 1);
  RedoDpis[High(RedoDpis)] := ADpi;
  ADpi := UndoDpis[High(UndoDpis)];
  SetLength(UndoDpis, Length(UndoDpis) - 1);
  CurrentDpi := ADpi;
  // stan ICC tak samo
  SetLength(RedoIccs, Length(RedoIccs) + 1);
  RedoIccs[High(RedoIccs)] := CurrentIcc;
  CurrentIcc := UndoIccs[High(UndoIccs)];
  SetLength(UndoIccs, Length(UndoIccs) - 1);
  // Push current to redo
  SetLength(RedoStack, Length(RedoStack) + 1);
  RedoStack[High(RedoStack)] := NewBmp;
  SetLength(RedoMaskStack, Length(RedoMaskStack) + 1);
  RedoMaskStack[High(RedoMaskStack)] := NewMsk;
  SetLength(RedoProtStack, Length(RedoProtStack) + 1);
  RedoProtStack[High(RedoProtStack)] := NewProt;
  // Restore
  ABmp.Assign(Bmp);
  Bmp.Free;
  if Msk <> nil then
  begin
    if AMask = nil then
      AMask := TBitmap.Create;
    AMask.Assign(Msk);
    Msk.Free;
  end;
  if Prot <> nil then
  begin
    if AProt = nil then
      AProt := TBitmap.Create;
    AProt.Assign(Prot);
    Prot.Free;
  end;
  Result := True;
end;

function Redo(ABmp: TBitmap; var AMask: TBitmap; var AProt: TBitmap;
  var ADpi: Integer): Boolean;
var
  Bmp, Msk, Prot, NewBmp, NewMsk, NewProt: TBitmap;
begin
  UndoDiscardPending;
  if Length(RedoStack) = 0 then Exit(False);
  CopyCurrentState(ABmp, AMask, AProt, NewBmp, NewMsk, NewProt);
  Bmp := RedoStack[High(RedoStack)];
  Msk := RedoMaskStack[High(RedoMaskStack)];
  Prot := RedoProtStack[High(RedoProtStack)];
  SetLength(RedoStack, Length(RedoStack) - 1);
  SetLength(RedoMaskStack, Length(RedoMaskStack) - 1);
  SetLength(RedoProtStack, Length(RedoProtStack) - 1);
  // Nazwa ponowionej operacji wraca na stos Cofnij
  SetLength(UndoNames, Length(UndoNames) + 1);
  UndoNames[High(UndoNames)] := RedoNames[High(RedoNames)];
  SetLength(RedoNames, Length(RedoNames) - 1);
  // DPI: biezace na Cofnij, z Ponow do obrazu
  SetLength(UndoDpis, Length(UndoDpis) + 1);
  UndoDpis[High(UndoDpis)] := ADpi;
  ADpi := RedoDpis[High(RedoDpis)];
  SetLength(RedoDpis, Length(RedoDpis) - 1);
  CurrentDpi := ADpi;
  // stan ICC tak samo
  SetLength(UndoIccs, Length(UndoIccs) + 1);
  UndoIccs[High(UndoIccs)] := CurrentIcc;
  CurrentIcc := RedoIccs[High(RedoIccs)];
  SetLength(RedoIccs, Length(RedoIccs) - 1);
  // Push current to undo
  SetLength(UndoStack, Length(UndoStack) + 1);
  UndoStack[High(UndoStack)] := NewBmp;
  SetLength(UndoMaskStack, Length(UndoMaskStack) + 1);
  UndoMaskStack[High(UndoMaskStack)] := NewMsk;
  SetLength(UndoProtStack, Length(UndoProtStack) + 1);
  UndoProtStack[High(UndoProtStack)] := NewProt;
  // Restore
  ABmp.Assign(Bmp);
  Bmp.Free;
  if Msk <> nil then
  begin
    if AMask = nil then
      AMask := TBitmap.Create;
    AMask.Assign(Msk);
    Msk.Free;
  end;
  if Prot <> nil then
  begin
    if AProt = nil then
      AProt := TBitmap.Create;
    AProt.Assign(Prot);
    Prot.Free;
  end;
  Result := True;
end;

function UndoRestoreOriginal(ABmp: TBitmap; var ADpi: Integer): Boolean;
var
  OrigBmp: TBitmap;
  I: Integer;
  Names: TArray<string>;
  Dpis, Iccs: TArray<Integer>;
begin
  UndoDiscardPending;
  if Length(UndoStack) = 0 then Exit(False);

  // Nazwy na stos Ponow: stan biezacy powstal z UndoNames[High], stan
  // UndoStack[I] z UndoNames[I - 1] (kolejnosc jak RedoStack nizej).
  Names := [UndoNames[High(UndoNames)]];
  for I := High(UndoStack) downto 1 do
    Names := Names + [UndoNames[I - 1]];
  // DPI w kolejnosci RedoStack: biezace, potem UndoStack[High..1];
  // oryginal (UndoStack[0]) wraca ze swoim DPI
  Dpis := [ADpi];
  for I := High(UndoStack) downto 1 do
    Dpis := Dpis + [UndoDpis[I]];
  Iccs := [CurrentIcc];
  for I := High(UndoStack) downto 1 do
    Iccs := Iccs + [UndoIccs[I]];

  // Maski alfa i protekcja sa pomijane przez "wroc do oryginalu" - zwalniane.
  for I := 0 to High(UndoMaskStack) do
    UndoMaskStack[I].Free;
  SetLength(UndoMaskStack, 0);
  for I := 0 to High(UndoProtStack) do
    UndoProtStack[I].Free;
  SetLength(UndoProtStack, 0);

  // Wyczyść dotychczasowy stos Redo
  UndoClearRedo;

  // Przenieś obecny obraz na stos Redo jako pierwszy krok powrotny
  SetLength(RedoStack, Length(RedoStack) + 1);
  RedoStack[High(RedoStack)] := TBitmap.Create;
  RedoStack[High(RedoStack)].Assign(ABmp);

  // Przenieś pozostałe stany z Undo do Redo (od najnowszego do drugiego najstarszego),
  // aby użytkownik mógł ewentualnie przechodzić przez nie po przywróceniu
  for I := High(UndoStack) downto 1 do
  begin
    SetLength(RedoStack, Length(RedoStack) + 1);
    RedoStack[High(RedoStack)] := UndoStack[I];
  end;

  // Najstarsza bitmapa (oryginał) to pierwszy element w UndoStack
  OrigBmp := UndoStack[0];
  ABmp.Assign(OrigBmp);
  OrigBmp.Free;

  // Wyczyszczenie stosu Undo (zostaje pusty, bo wróciliśmy do stanu 0)
  SetLength(UndoStack, 0);
  // Maski alfa i protekcja: w RedoStack trzymane jako nil - wyrównanie długości stosów.
  for I := 0 to High(RedoMaskStack) do
    RedoMaskStack[I].Free;
  SetLength(RedoMaskStack, Length(RedoStack));
  for I := 0 to High(RedoMaskStack) do
    RedoMaskStack[I] := nil;
  SetLength(UndoMaskStack, 0);
  for I := 0 to High(RedoProtStack) do
    RedoProtStack[I].Free;
  SetLength(RedoProtStack, Length(RedoStack));
  for I := 0 to High(RedoProtStack) do
    RedoProtStack[I] := nil;
  SetLength(UndoProtStack, 0);
  RedoNames := Names;
  SetLength(UndoNames, 0);
  ADpi := UndoDpis[0];
  CurrentDpi := ADpi;
  RedoDpis := Dpis;
  SetLength(UndoDpis, 0);
  CurrentIcc := UndoIccs[0];
  RedoIccs := Iccs;
  SetLength(UndoIccs, 0);

  Result := True;
end;

procedure UndoClearRedo;
var
  I: Integer;
begin
  for I := 0 to High(RedoStack) do
    RedoStack[I].Free;
  SetLength(RedoStack, 0);
  for I := 0 to High(RedoMaskStack) do
    RedoMaskStack[I].Free;
  SetLength(RedoMaskStack, 0);
  for I := 0 to High(RedoProtStack) do
    RedoProtStack[I].Free;
  SetLength(RedoProtStack, 0);
  SetLength(RedoNames, 0);
  SetLength(RedoDpis, 0);
  SetLength(RedoIccs, 0);
end;

function UndoCanUndo: Boolean;
begin
  Result := Length(UndoStack) - Ord(UndoPending) > 0;
end;

function UndoDepth: Integer;
begin
  Result := Length(UndoStack) - Ord(UndoPending);
end;

function UndoPos: Integer;
begin
  Result := DroppedTotal + UndoDepth;
end;

function UndoPeekTop: TBitmap;
var
  Idx: Integer;
begin
  Result := nil;
  Idx := High(UndoStack) - Ord(UndoPending);
  if Idx >= 0 then
    Result := UndoStack[Idx];
end;

function UndoTopRun(const AName: string; out ABefore: TBitmap): Integer;
var
  I: Integer;
begin
  Result := 0;
  ABefore := nil;
  for I := UndoDepth - 1 downto 0 do
  begin
    if UndoNames[I] <> AName then Exit;
    Inc(Result);
    ABefore := UndoStack[I];
  end;
end;

function UndoCanRedo: Boolean;
begin
  Result := Length(RedoStack) > 0;
end;

function UndoTopName: string;
var
  I: Integer;
begin
  I := High(UndoNames) - Ord(UndoPending);
  if I >= 0 then Result := UndoNames[I] else Result := '';
end;

function RedoTopName: string;
begin
  if Length(RedoNames) > 0 then
    Result := RedoNames[High(RedoNames)]
  else
    Result := '';
end;

function UndoStepNames: TArray<string>;
begin
  Result := Copy(UndoNames, 0, UndoDepth);
end;

function RedoStepNames: TArray<string>;
var
  I: Integer;
begin
  SetLength(Result, Length(RedoNames));
  for I := 0 to High(RedoNames) do
    Result[I] := RedoNames[High(RedoNames) - I];
end;

function UndoHistoryCut: Boolean;
begin
  Result := HistoryCut;
end;

procedure UndoClear(AKeepImage: Boolean);
var
  I: Integer;
begin
  HistoryCut := AKeepImage and (HistoryCut or (UndoDepth > 0));
  LastDropped := 0;
  Inc(DroppedTotal, UndoDepth);
  for I := 0 to High(UndoStack) do
    UndoStack[I].Free;
  SetLength(UndoStack, 0);
  for I := 0 to High(UndoMaskStack) do
    UndoMaskStack[I].Free;
  SetLength(UndoMaskStack, 0);
  for I := 0 to High(UndoProtStack) do
    UndoProtStack[I].Free;
  SetLength(UndoProtStack, 0);
  SetLength(UndoNames, 0);
  SetLength(UndoDpis, 0);
  SetLength(UndoIccs, 0);
  UndoPending := False;
  UndoClearRedo;
end;

end.
