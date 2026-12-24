unit uLayoutCheck;

// Kontrola ukladu okien - tylko build Debug (2026-10-21). Wolana z
// TfrmMain.FormActiveChanged po TranslateForm i RefitButtons: sprawdza
// liczbowo widoczne kontrolki aktywnego okna i dopisuje wynik do pliku
// kontrola_ukladu.txt obok EXE. Kazde okno sprawdzane raz na kombinacje
// klasa + tytul + jezyk + czcionka + rozmiar (ponowna aktywacja tego samego
// okna nie dubluje wpisow). Okno glowne pomijane.
//
// Reguly:
//   POZA      - kontrolka (Align = alNone) wychodzi poza obszar rodzica
//   TEKST-W   - napis szerszy niz kontrolka (przycisk, pole wyboru,
//               przelacznik, tytul ramki, etykieta bez AutoSize)
//   TEKST-H   - tekst wyzszy niz kontrolka (w tym etykieta zawijana)
//   NACHODZI  - dwie sasiednie kontrolki (ten sam rodzic, Align = alNone)
//               maja wspolny obszar
//   PRZYCISK-H - przycisk o wysokosci innej niz domyslna (25 px przy 96 DPI)
//   EKRAN     - okno wieksze niz obszar roboczy monitora
//   CZCIONKA  - czcionka okna (nazwa lub rozmiar) inna niz czcionka programu
//               (Application.DefaultFont) - np. forma bez .dfm bez Font.Assign
// Progi marginesow (cBtnPad, cBoxGap, cGroupPad) sa przyblizone - wpis to
// sygnal do obejrzenia okna, nie wyrok.
// INFO (nie liczone jako problem): TEKST-H odczytu wartosci - etykieta bez
// AutoSize o wysokosci 18 px przy 96 DPI (regula AGENTS.md dla odczytow przy
// suwakach; przycinanie przy 11-12 pt swiadomie zaakceptowane).
//
// Kolory w biezacym motywie (CheckFormColors, 2026-12-22) - wolane z przejscia
// po oknach dla kilku motywow, gdy okno jest juz narysowane. Obraz okna
// z PrintWindow, wiec inne okno na wierzchu nie przeszkadza:
//   TLO       - brzeg podgladu albo tlo napisu w kolorze systemu Windows lub
//               innego motywu zamiast w kolorze okna
//   NAPIS     - kontrast liter z tlem ponizej cMinContrast (wylaczone kontrolki
//               pomijane - sa blade celowo)

interface

uses
  Vcl.Forms;

// AState: stan okna o zmiennej zawartosci (panele Retusz i Zaznaczenie:
// wybrane narzedzie albo ksztalt) - kazdy stan sprawdzany osobno.
procedure CheckFormLayout(AForm: TCustomForm; const AState: string = '');

// Kolory narysowanego okna w biezacym motywie; dopisuje jeden wpis do logu.
procedure CheckFormColors(AForm: TCustomForm);

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Types, System.Math,
  System.TypInfo, System.Generics.Collections, Winapi.DwmApi, Vcl.Controls,
  Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons, Vcl.Graphics, Vcl.Themes, uI18n,
  uTitleBar;

const
  cLogName = 'kontrola_ukladu.txt';
  cBtnPad = 8;       // lacznie po obu stronach napisu w przycisku
  cBoxGap = 4;       // odstep kwadracika pola wyboru od napisu
  cGroupPad = 16;    // tytul ramki: wciecie z lewej + zapas z prawej
  cButtonH96 = 25;   // domyslna wysokosc TButton przy 96 DPI
  cReadoutH96 = 18;  // wysokosc odczytu wartosci przy suwaku (AGENTS.md)
  cMinContrast = 3.0; // najmniejszy kontrast liter z tlem (skala WCAG 1-21)
  cColorTol = 12;    // roznica skladowej, od ktorej kolory uznajemy za rozne

type
  TControlAccess = class(TControl);

var
  gChecked: TStringList = nil;   // klucze juz sprawdzonych okien
  gMeasure: TBitmap = nil;       // plotno do pomiaru tekstu
  gFaces: TList<TColor> = nil;   // kolory okna motywow widzianych w tej sesji

function PrintWindow(AWnd: HWND; ADC: HDC; AFlags: UINT): BOOL; stdcall;
  external user32 name 'PrintWindow';

function StripAmp(const S: string): string;
var
  I: Integer;
begin
  // '&x' -> 'x', '&&' -> '&' (jak wyswietla VCL przy ShowAccelChar)
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if (S[I] = '&') and (I < Length(S)) then
      Inc(I);
    Result := Result + S[I];
    Inc(I);
  end;
end;

function CtlName(C: TControl): string;
var
  Cap: string;
begin
  if C.Name <> '' then
    Result := C.Name + ': ' + C.ClassName
  else
    Result := C.ClassName;
  Cap := StripAmp(TControlAccess(C).Caption);
  if Cap <> '' then
  begin
    if Length(Cap) > 40 then
      Cap := Copy(Cap, 1, 40) + '...';
    Result := Result + ' ''' + Cap + '''';
  end;
end;

procedure UseFont(C: TControl);
begin
  gMeasure.Canvas.Font.Assign(TControlAccess(C).Font);
end;

function TW(const S: string): Integer;
begin
  Result := gMeasure.Canvas.TextWidth(S);
end;

function TH: Integer;
begin
  Result := gMeasure.Canvas.TextHeight('Wg');
end;

// wysokosc tekstu zawijanego w podanej szerokosci
function WrapHeight(const S: string; AWidth: Integer): Integer;
var
  R: TRect;
begin
  R := Rect(0, 0, AWidth, 0);
  DrawText(gMeasure.Canvas.Handle, PChar(S), Length(S), R,
    DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
  Result := R.Bottom;
end;

procedure CheckText(C: TControl; Issues, Infos: TStrings);
var
  Cap: string;
  Need: Integer;
begin
  Cap := StripAmp(TControlAccess(C).Caption);
  UseFont(C);

  if (C is TButton) or (C is TSpeedButton) then
  begin
    if (Cap <> '') and not ((C is TButton) and TButton(C).WordWrap) then
    begin
      Need := TW(Cap) + cBtnPad;
      if Need > C.Width then
        Issues.Add(Format('TEKST-W  %s: napis %d px + margines %d > szerokosc %d',
          [CtlName(C), TW(Cap), cBtnPad, C.Width]));
    end;
    if TH > C.Height then
      Issues.Add(Format('TEKST-H  %s: tekst %d px > wysokosc %d', [CtlName(C), TH, C.Height]));
  end
  else if (C is TCheckBox) or (C is TRadioButton) then
  begin
    if (Cap <> '') and not (((C is TCheckBox) and TCheckBox(C).WordWrap)
      or ((C is TRadioButton) and TRadioButton(C).WordWrap)) then
    begin
      Need := GetSystemMetrics(SM_CXMENUCHECK) + cBoxGap + TW(Cap);
      if Need > C.Width then
        Issues.Add(Format('TEKST-W  %s: kwadracik + napis %d px > szerokosc %d',
          [CtlName(C), Need, C.Width]));
    end;
    if TH > C.Height then
      Issues.Add(Format('TEKST-H  %s: tekst %d px > wysokosc %d', [CtlName(C), TH, C.Height]));
  end
  else if C is TCustomGroupBox then
  begin
    if Cap <> '' then
    begin
      Need := TW(Cap) + cGroupPad;
      if Need > C.Width then
        Issues.Add(Format('TEKST-W  %s: tytul %d px + margines %d > szerokosc %d',
          [CtlName(C), TW(Cap), cGroupPad, C.Width]));
    end;
  end
  else if C is TLabel then
  begin
    if Cap = '' then Exit;
    if TLabel(C).WordWrap then
    begin
      Need := WrapHeight(Cap, C.Width);
      if Need > C.Height then
        Issues.Add(Format('TEKST-H  %s: zawiniety tekst %d px > wysokosc %d',
          [CtlName(C), Need, C.Height]));
    end
    else
    begin
      if (not TLabel(C).AutoSize) and (TW(Cap) > C.Width) then
        Issues.Add(Format('TEKST-W  %s: napis %d px > szerokosc %d',
          [CtlName(C), TW(Cap), C.Width]));
      if TH > C.Height then
      begin
        if (not TLabel(C).AutoSize)
          and (C.Height = MulDiv(cReadoutH96, C.CurrentPPI, 96)) then
          Infos.Add(Format('INFO     TEKST-H odczytu %s: tekst %d px > wysokosc %d',
            [CtlName(C), TH, C.Height]))
        else
          Issues.Add(Format('TEKST-H  %s: tekst %d px > wysokosc %d', [CtlName(C), TH, C.Height]));
      end;
    end;
  end;
end;

function IsBackground(C: TControl): Boolean;
begin
  // ksztalty tla nie sa kolizja, gdy cos na nich lezy
  Result := (C is TBevel) or (C is TShape);
end;

procedure CheckChildren(W: TWinControl; AForm: TCustomForm; Issues, Infos: TStrings);
var
  I, J, ButtonH: Integer;
  C, D: TControl;
  R: TRect;
begin
  ButtonH := MulDiv(cButtonH96, AForm.CurrentPPI, 96);
  for I := 0 to W.ControlCount - 1 do
  begin
    C := W.Controls[I];
    if not C.Visible then Continue;
    // wnetrze kontrolki zlozonej (np. strzalki TSpinEdit - TTimerSpeedButton,
    // wlasciciel TSpinButton) nie jest ukladem okna: pomijane z poddrzewem.
    // Wyjatek: przelaczniki TRadioGroup (TGroupButton = TRadioButton,
    // wlasciciel = ramka, Vcl.ExtCtrls.pas:6258, 6272-6281) - ich napisy to
    // tresc okna i maja byc sprawdzane
    if (C.Owner is TControl) and (C.Owner <> AForm)
      and not (C.Owner is TCustomRadioGroup) then Continue;

    // zawartosc przewijana (TScrollBox) moze lezec poza widocznym obszarem;
    // forma tez jest TScrollingWinControl, ale jej nie przewijamy
    if (C.Align = alNone)
      and ((W is TCustomForm) or not (W is TScrollingWinControl))
      and ((C.Left < 0) or (C.Top < 0)
        or (C.Left + C.Width > W.ClientWidth) or (C.Top + C.Height > W.ClientHeight)) then
      Issues.Add(Format('POZA     %s: [%d,%d %dx%d] poza rodzicem %s (%dx%d)',
          [CtlName(C), C.Left, C.Top, C.Width, C.Height, CtlName(W), W.ClientWidth, W.ClientHeight]));

    CheckText(C, Issues, Infos);

    // btnFullHD (Kafelkowanie, Dopasuj do rozmiaru z przycieciem) celowo na
    // wysokosc dwoch pol - decyzja wlasciciela 2026-11-08
    if (C is TButton) and (C.Height <> ButtonH) and not SameText(C.Name, 'btnFullHD') then
      Issues.Add(Format('PRZYCISK-H %s: wysokosc %d, domyslna %d', [CtlName(C), C.Height, ButtonH]));

    if (C.Align = alNone) and not IsBackground(C) then
      for J := I + 1 to W.ControlCount - 1 do
      begin
        D := W.Controls[J];
        if (not D.Visible) or (D.Align <> alNone) or IsBackground(D) then Continue;
        if IntersectRect(R, C.BoundsRect, D.BoundsRect) and (R.Width > 0) and (R.Height > 0) then
          Issues.Add(Format('NACHODZI %s i %s: wspolne %dx%d px',
            [CtlName(C), CtlName(D), R.Width, R.Height]));
      end;

    if C is TWinControl then
      CheckChildren(TWinControl(C), AForm, Issues, Infos);
  end;
end;

procedure WriteLog(const Lines: TStrings);
var
  Path: string;
  Log: TStringList;
begin
  Path := ExtractFilePath(Application.ExeName) + cLogName;
  Log := TStringList.Create;
  try
    if FileExists(Path) then
      Log.LoadFromFile(Path, TEncoding.UTF8);
    Log.AddStrings(Lines);
    Log.SaveToFile(Path, TEncoding.UTF8);
  finally
    Log.Free;
  end;
end;

procedure CheckFormLayout(AForm: TCustomForm; const AState: string = '');
var
  Key, Lang, Title: string;
  Issues, Infos, Lines: TStringList;
  WA: TRect;
  I: Integer;
begin
  if (AForm = nil) or (AForm = Application.MainForm) or not AForm.Visible then Exit;

  Lang := GetEnumName(TypeInfo(TLanguage), Ord(CurrentLanguage));
  Title := AForm.Caption;
  if AState <> '' then
    Title := Title + ' / ' + AState;
  Key := Format('%s|%s|%s|%d|%dx%d', [AForm.ClassName, Title, Lang,
    AForm.Font.Size, AForm.ClientWidth, AForm.ClientHeight]);
  if gChecked = nil then
  begin
    gChecked := TStringList.Create;
    gChecked.Sorted := True;
  end;
  if gChecked.IndexOf(Key) >= 0 then Exit;
  gChecked.Add(Key);

  if gMeasure = nil then
    gMeasure := TBitmap.Create;

  Issues := TStringList.Create;
  Infos := TStringList.Create;
  Lines := TStringList.Create;
  try
    CheckChildren(AForm, AForm, Issues, Infos);
    WA := AForm.Monitor.WorkareaRect;
    if (AForm.Width > WA.Width) or (AForm.Height > WA.Height) then
      Issues.Add(Format('EKRAN    okno %dx%d > obszar roboczy %dx%d',
        [AForm.Width, AForm.Height, WA.Width, WA.Height]));
    if not SameText(AForm.Font.Name, Application.DefaultFont.Name)
      or (AForm.Font.Size <> Application.DefaultFont.Size) then
      Issues.Add(Format('CZCIONKA okno %s %d pt, program %s %d pt',
        [AForm.Font.Name, AForm.Font.Size,
         Application.DefaultFont.Name, Application.DefaultFont.Size]));

    if Issues.Count = 0 then
      Lines.Add(Format('[OK] %s ''%s'' | %s | %d pt | %dx%d | %s',
        [AForm.ClassName, Title, Lang, AForm.Font.Size,
         AForm.ClientWidth, AForm.ClientHeight, FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)]))
    else
    begin
      Lines.Add(Format('[%d] %s ''%s'' | %s | %d pt | %dx%d | %s',
        [Issues.Count, AForm.ClassName, Title, Lang, AForm.Font.Size,
         AForm.ClientWidth, AForm.ClientHeight, FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)]));
      for I := 0 to Issues.Count - 1 do
        Lines.Add('    ' + Issues[I]);
    end;
    for I := 0 to Infos.Count - 1 do
      Lines.Add('    ' + Infos[I]);
    WriteLog(Lines);
  finally
    Lines.Free;
    Infos.Free;
    Issues.Free;
  end;
end;

{ ----------------------------- kolory w motywie ---------------------------- }

function SameColour(A, B: TColor; ATol: Integer): Boolean;
begin
  Result := (Abs(GetRValue(A) - GetRValue(B)) <= ATol)
    and (Abs(GetGValue(A) - GetGValue(B)) <= ATol)
    and (Abs(GetBValue(A) - GetBValue(B)) <= ATol);
end;

function ColourName(C: TColor): string;
begin
  Result := Format('%d,%d,%d', [GetRValue(C), GetGValue(C), GetBValue(C)]);
end;

// kolor okna z systemu Windows albo z innego motywu, a nie z biezacego
function IsForeignFace(C: TColor): Boolean;
var
  F: TColor;
begin
  Result := False;
  if SameColour(C, ColorToRGB(ThemeFace), cColorTol) then Exit;
  if C = ColorToRGB(clBtnFace) then Exit(True);
  for F in gFaces do
    if C = F then Exit(True);
end;

function Luminance(C: TColor): Double;

  function Lin(V: Byte): Double;
  begin
    Result := V / 255;
    if Result <= 0.03928 then
      Result := Result / 12.92
    else
      Result := Power((Result + 0.055) / 1.055, 2.4);
  end;

begin
  Result := 0.2126 * Lin(GetRValue(C)) + 0.7152 * Lin(GetGValue(C))
    + 0.0722 * Lin(GetBValue(C));
end;

function Contrast(A, B: TColor): Double;
var
  LA, LB: Double;
begin
  LA := Luminance(A);
  LB := Luminance(B);
  Result := (Max(LA, LB) + 0.05) / (Min(LA, LB) + 0.05);
end;

// obraz calego okna (z ramka); Origin = lewy gorny rog okna na ekranie
function GrabForm(AForm: TCustomForm; Shot: TBitmap; out Origin: TPoint): Boolean;
const
  cRenderFullContent = 2;   // PW_RENDERFULLCONTENT, od Windows 8.1
var
  R: TRect;
begin
  Result := False;
  AForm.Update;
  DwmFlush;
  if not GetWindowRect(AForm.Handle, R) or R.IsEmpty then Exit;
  Origin := R.TopLeft;
  Shot.PixelFormat := pf32bit;
  Shot.SetSize(R.Width, R.Height);
  // Lock: po kazdym komunikacie okna VCL zwalnia DC bitmap bez blokady
  // (FreeMemoryContexts w TWinControl.MainWndProc), a PrintWindow wysyla
  // komunikaty do tego okna - bez blokady konczylo sie bledem w kazdym oknie
  Shot.Canvas.Lock;
  try
    Result := PrintWindow(AForm.Handle, Shot.Canvas.Handle, cRenderFullContent);
    GdiFlush;
  finally
    Shot.Canvas.Unlock;
  end;
end;

function PixelAt(Shot: TBitmap; X, Y: Integer): TColor;
var
  Q: PRGBQuad;
begin
  Q := Shot.ScanLine[Y];
  Inc(Q, X);
  Result := TColor(RGB(Q.rgbRed, Q.rgbGreen, Q.rgbBlue));
end;

// czy pas (szerokosc albo wysokosc 1) ma jeden kolor
function UniformStrip(Shot: TBitmap; const R: TRect; out C: TColor): Boolean;
var
  X, Y: Integer;
begin
  C := PixelAt(Shot, R.Left, R.Top);
  for Y := R.Top to R.Bottom - 1 do
    for X := R.Left to R.Right - 1 do
      if PixelAt(Shot, X, Y) <> C then Exit(False);
  Result := True;
end;

procedure CheckPreviewEdge(C: TControl; Shot: TBitmap; const R: TRect; Issues: TStrings);
var
  Col: TColor;
  Bad: Boolean;
begin
  if (R.Width < 8) or (R.Height < 8) then Exit;
  Bad := UniformStrip(Shot, Rect(R.Left, R.Top, R.Left + 1, R.Bottom), Col) and IsForeignFace(Col);
  if not Bad then
    Bad := UniformStrip(Shot, Rect(R.Right - 1, R.Top, R.Right, R.Bottom), Col) and IsForeignFace(Col);
  if not Bad then
    Bad := UniformStrip(Shot, Rect(R.Left, R.Top, R.Right, R.Top + 1), Col) and IsForeignFace(Col);
  if not Bad then
    Bad := UniformStrip(Shot, Rect(R.Left, R.Bottom - 1, R.Right, R.Bottom), Col) and IsForeignFace(Col);
  if Bad then
    Issues.Add(Format('TLO      %s: brzeg %s, okno %s',
      [CtlName(C), ColourName(Col), ColourName(ColorToRGB(ThemeFace))]));
end;

// Tlo napisu inne niz tuz obok niego: porownanie w rogach etykiety, tylko tam,
// gdzie obok nie lezy inna kontrolka.
procedure CheckLabelBack(L: TLabel; Shot: TBitmap; const R: TRect; Issues: TStrings);
const
  cGap = 2;
var
  K, J, Used, Diff, DX, DY: Integer;
  PIn, POut, Q: TPoint;
  Clear: Boolean;
  CIn, COut: TColor;
begin
  Used := 0;
  Diff := 0;
  CIn := 0;
  COut := 0;
  for K := 0 to 3 do
  begin
    if Odd(K) then DX := L.Width - 1 else DX := 0;
    if K >= 2 then DY := L.Height - 1 else DY := 0;
    PIn := Point(DX, DY);
    POut := PIn;
    if Odd(K) then Inc(POut.X, cGap) else Dec(POut.X, cGap);
    if K >= 2 then Inc(POut.Y, cGap) else Dec(POut.Y, cGap);
    Q := Point(L.Left + POut.X, L.Top + POut.Y);   // we wspolrzednych rodzica
    Clear := L.Parent.ClientRect.Contains(Q);
    for J := 0 to L.Parent.ControlCount - 1 do
      if Clear and (L.Parent.Controls[J] <> L) and L.Parent.Controls[J].Visible
        and L.Parent.Controls[J].BoundsRect.Contains(Q) then
        Clear := False;
    PIn.Offset(R.TopLeft);
    POut.Offset(R.TopLeft);
    if not Clear or not Rect(0, 0, Shot.Width, Shot.Height).Contains(POut) then Continue;
    Inc(Used);
    if not SameColour(PixelAt(Shot, PIn.X, PIn.Y), PixelAt(Shot, POut.X, POut.Y), cColorTol) then
    begin
      Inc(Diff);
      CIn := PixelAt(Shot, PIn.X, PIn.Y);
      COut := PixelAt(Shot, POut.X, POut.Y);
    end;
  end;
  if (Used >= 2) and (Diff = Used) then
    Issues.Add(Format('TLO      %s: tlo napisu %s, obok %s',
      [CtlName(L), ColourName(CIn), ColourName(COut)]));
end;

// kontrast: najczestszy kolor pola (tlo) z kolorem najbardziej od niego roznym
procedure CheckContrast(C: TControl; Shot: TBitmap; const R: TRect; Issues: TStrings);
var
  Hist: TDictionary<TColor, Integer>;
  P: TPair<TColor, Integer>;
  X, Y, N, Best: Integer;
  Back, Fore, Col: TColor;
  V, Top: Double;
begin
  if (R.Width < 2) or (R.Height < 2) then Exit;
  Hist := TDictionary<TColor, Integer>.Create;
  try
    for Y := R.Top to R.Bottom - 1 do
      for X := R.Left to R.Right - 1 do
      begin
        Col := PixelAt(Shot, X, Y);
        if not Hist.TryGetValue(Col, N) then
          N := 0;
        Hist.AddOrSetValue(Col, N + 1);
      end;
    Best := 0;
    Back := 0;
    for P in Hist do
      if P.Value > Best then
      begin
        Best := P.Value;
        Back := P.Key;
      end;
    Top := 1;
    Fore := Back;
    for P in Hist do
    begin
      V := Contrast(P.Key, Back);
      if V > Top then
      begin
        Top := V;
        Fore := P.Key;
      end;
    end;
  finally
    Hist.Free;
  end;
  if Top < cMinContrast then
    Issues.Add(Format('NAPIS    %s: kontrast %.1f (litery %s, tlo %s)',
      [CtlName(C), Top, ColourName(Fore), ColourName(Back)]));
end;

// czesc kontrolki, w ktorej stoi napis; False - kontrolka bez napisu
function TextArea(C: TControl; out R: TRect): Boolean;
var
  Cap: string;
begin
  R := Rect(0, 0, C.Width, C.Height);
  Cap := Trim(StripAmp(TControlAccess(C).Caption));
  Result := Cap <> '';
  if not Result then Exit;
  if C is TLabel then Exit;
  if (C is TCheckBox) or (C is TRadioButton) then
    R.Left := GetSystemMetrics(SM_CXMENUCHECK) + cBoxGap
  else if (C is TButton) or (C is TSpeedButton) then
    R.Inflate(-5, -4)
  else if C is TCustomGroupBox then
  begin
    UseFont(C);
    R := Rect(8, 0, Min(C.Width, 8 + TW(Cap)), Min(C.Height, TH));
  end
  else if (C is TCustomEdit) or (C is TCustomComboBox) then
  begin
    R.Inflate(-4, -4);
    Dec(R.Right, GetSystemMetrics(SM_CXVSCROLL));   // strzalki
  end
  else
    Result := False;
end;

procedure CheckColours(W: TWinControl; AForm: TCustomForm; Shot: TBitmap;
  const Origin: TPoint; Issues: TStrings);
var
  I: Integer;
  C: TControl;
  P: TPoint;
  R, T: TRect;
begin
  for I := 0 to W.ControlCount - 1 do
  begin
    C := W.Controls[I];
    if not C.Visible then Continue;
    // wnetrze kontrolki zlozonej - jak w CheckChildren
    if (C.Owner is TControl) and (C.Owner <> AForm)
      and not (C.Owner is TCustomRadioGroup) then Continue;
    if C is TWinControl then
      CheckColours(TWinControl(C), AForm, Shot, Origin, Issues);
    // przewinieta albo obcieta kontrolka nie jest widoczna w calosci
    if not W.ClientRect.Contains(C.BoundsRect) then Continue;
    P := C.ClientToScreen(Point(0, 0)) - Origin;
    R := Rect(P.X, P.Y, P.X + C.Width, P.Y + C.Height);
    if not Rect(0, 0, Shot.Width, Shot.Height).Contains(R) then Continue;

    if C is TPaintBox then
      CheckPreviewEdge(C, Shot, R, Issues)
    else if TextArea(C, T) then
    begin
      if C is TLabel then
        CheckLabelBack(TLabel(C), Shot, R, Issues);
      if C.Enabled and W.Enabled then
      begin
        T.Offset(R.TopLeft);
        CheckContrast(C, Shot, T, Issues);
      end;
    end;
  end;
end;

// Etykiety niewidoczne w tej chwili (np. podpowiedz innego narzedzia w Retuszu)
// - tylko zapamietany kolor tla.
procedure CheckHiddenLabels(AForm: TCustomForm; Issues: TStrings);
var
  I: Integer;
  L: TLabel;
begin
  for I := 0 to AForm.ComponentCount - 1 do
    if AForm.Components[I] is TLabel then
    begin
      L := TLabel(AForm.Components[I]);
      if (not L.Visible) and (not L.Transparent)
        and IsForeignFace(ColorToRGB(L.Color)) then
        Issues.Add(Format('TLO      %s (ukryta): tlo napisu %s, okno %s',
          [CtlName(L), ColourName(ColorToRGB(L.Color)), ColourName(ColorToRGB(ThemeFace))]));
    end;
end;

procedure CheckFormColors(AForm: TCustomForm);
var
  Shot: TBitmap;
  Origin: TPoint;
  Issues: TStringList;
  Face: TColor;
  Mark: string;
begin
  if (AForm = nil) or (AForm = Application.MainForm) or not AForm.Visible then Exit;
  if gMeasure = nil then
    gMeasure := TBitmap.Create;
  if gFaces = nil then
    gFaces := TList<TColor>.Create;
  Face := ColorToRGB(ThemeFace);
  if gFaces.IndexOf(Face) < 0 then
    gFaces.Add(Face);

  Issues := TStringList.Create;
  Shot := TBitmap.Create;
  try
    if GrabForm(AForm, Shot, Origin) then
      CheckColours(AForm, AForm, Shot, Origin, Issues)
    else
      Issues.Add('KOLORY   nie udalo sie pobrac obrazu okna');
    CheckHiddenLabels(AForm, Issues);
    if Issues.Count = 0 then
      Mark := 'OK'
    else
      Mark := IntToStr(Issues.Count);
    for var I := 0 to Issues.Count - 1 do
      Issues[I] := '    ' + Issues[I];
    Issues.Insert(0, Format('[%s] KOLORY %s ''%s'' | motyw %s | %s',
      [Mark, AForm.ClassName, AForm.Caption, TStyleManager.ActiveStyle.Name,
       FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)]));
    WriteLog(Issues);
  finally
    Shot.Free;
    Issues.Free;
  end;
end;

initialization

finalization
  gFaces.Free;
  gChecked.Free;
  gMeasure.Free;

end.
