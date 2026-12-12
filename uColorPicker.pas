unit uColorPicker;

// Wlasne okno wyboru koloru zamiast systemowego TColorDialog (2026-12-07).
// Systemowe okno ma mala czcionke Windows i sztywny uklad - nie reaguje na
// 12 pt ani na motyw programu. Wzor: okno wyboru koloru z PhotoImpact, w
// wersji zwartej: kwadrat nasycenie/jasnosc + pasek odcienia, siatka kolorow,
// podglad Nowy | Poprzedni, pola R/G/B i odcien/saturacja/jasnosc (strzalki i
// kolko myszy), HEX, probnik ze zdjecia i pasek ostatnio uzytych kolorow,
// wspolny dla wszystkich okien (Prefs.RecentColors). Kolory niestandardowe
// (Prefs.CustomColors) - wiersz pod siatka, dodawane przyciskiem "Dodaj do
// kolorow niestandardowych", jak w systemowym oknie koloru.

interface

uses
  Vcl.Graphics;

// True = OK; AColor wchodzi jako kolor poczatkowy ("Poprzedni"), wychodzi
// jako wybrany. Zamiennik wzorca TColorDialog.Create / Color / Execute.
function PickColor(var AColor: TColor): Boolean;

implementation

uses
  Winapi.Windows, Winapi.DwmApi, System.SysUtils, System.Classes, System.Math, System.Types,
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Samples.Spin, Vcl.Themes,
  uTitleBar, uI18n, uPrefs;

const
  cGridCols = 12;
  cGridRows = 4;
  cRecentMax = 12;

type
  // dostep do chronionego OnMouseWheel (TControl) - TSpinEdit go nie publikuje
  TSpinAccess = class(TSpinEdit);

  // kolory niestandardowe: stale pola, clNone = puste
  TCustomSlots = array[0..cRecentMax - 1] of TColor;

  // Probnik: zrzut calego pulpitu (wszystkie monitory) pokazany na pelnym
  // ekranie; klikniecie bierze kolor piksela ze zrzutu, Esc / prawy przycisk
  // anuluje. Zrzut zamiast przezroczystego okna: klik nie trafia w wylaczone
  // okna programu (brak dzwieku Windows), a kolor jest dokladnie ten z ekranu.
  TPickOverlay = class(TForm)
  private
    FShot: Vcl.Graphics.TBitmap;
    FPos: TPoint;
    FHasPos: Boolean;
    FHint: string;
    function SwatchRect(const P: TPoint): TRect;
    function HintRect: TRect;
    procedure OverlayPaint(Sender: TObject);
    procedure OverlayMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure OverlayMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure OverlayKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  public
    Picked: TColor;
    constructor CreateOverlay(AShot: Vcl.Graphics.TBitmap; const VR: TRect);
  end;

  TColorPickerForm = class(TFotoForm)
  private
    pbSV, pbHue, pbNewOld, pbGrid, pbRecent, pbCustom: TPaintBox;
    lblNew, lblOld, lblRecent, lblHex, lblCustom: TLabel;
    lblR, lblG, lblB, lblH, lblS, lblV: TLabel;
    spR, spG, spB, spH, spS, spV: TSpinEdit;
    edHex: TEdit;
    btnPick, btnAddCustom: TButton;
    FSVBmp, FHueBmp: Vcl.Graphics.TBitmap;
    FSVHue: Double;            // odcien, dla ktorego zbudowano FSVBmp (-1 = brak)
    FH, FS, FV: Double;        // H 0..360, S i V 0..1
    FCur, FOld: TColor;
    FUpdating: Boolean;
    FGrid: array[0..cGridCols * cGridRows - 1] of TColor;
    FRecent: TArray<TColor>;
    FCustom: TCustomSlots;
    FCustomSel: Integer;      // pole, do ktorego Dodaj zapisze kolor
    FCell: Integer;
    function NewLabel(const ACaption: string): TLabel;
    function NewSpin(AMax: Integer): TSpinEdit;
    function NewBox: TPaintBox;
    procedure BuildGrid;
    procedure SetFromColor(C: TColor; Source: TObject);
    procedure SetFromHSV(Source: TObject);
    procedure SyncControls(Source: TObject);
    procedure SVPaint(Sender: TObject);
    procedure SVMouse(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure SVMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure HuePaint(Sender: TObject);
    procedure HueMouse(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure HueMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure NewOldPaint(Sender: TObject);
    procedure NewOldMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure PaintCells(Box: TPaintBox; const Colors: array of TColor;
      Count, Cols: Integer);
    procedure GridPaint(Sender: TObject);
    procedure GridMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure RecentPaint(Sender: TObject);
    procedure RecentMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure SpinChange(Sender: TObject);
    procedure SpinWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer;
      MousePos: TPoint; var Handled: Boolean);
    procedure HexChange(Sender: TObject);
    procedure HexExit(Sender: TObject);
    procedure PickClick(Sender: TObject);
    procedure CustomPaint(Sender: TObject);
    procedure CustomMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure AddCustomClick(Sender: TObject);
  public
    btnOK, btnCancel: TButton;
    constructor CreatePicker(AColor: TColor);
    destructor Destroy; override;
    procedure AfterConstruction; override;
    procedure RefitButtons; override;
    property Current: TColor read FCur;
  end;

{ Kolory }

procedure HSVToRGB(H, S, V: Double; out R, G, B: Integer);
var
  C, X, M, Hp, R1, G1, B1: Double;
begin
  C := V * S;
  Hp := H / 60;
  Hp := Hp - 6 * Floor(Hp / 6);
  X := C * (1 - Abs(Hp - 2 * Floor(Hp / 2) - 1));
  case Trunc(Hp) of
    0: begin R1 := C; G1 := X; B1 := 0; end;
    1: begin R1 := X; G1 := C; B1 := 0; end;
    2: begin R1 := 0; G1 := C; B1 := X; end;
    3: begin R1 := 0; G1 := X; B1 := C; end;
    4: begin R1 := X; G1 := 0; B1 := C; end;
  else
    begin R1 := C; G1 := 0; B1 := X; end;
  end;
  M := V - C;
  R := EnsureRange(Round((R1 + M) * 255), 0, 255);
  G := EnsureRange(Round((G1 + M) * 255), 0, 255);
  B := EnsureRange(Round((B1 + M) * 255), 0, 255);
end;

function HSVToColor(H, S, V: Double): TColor;
var
  R, G, B: Integer;
begin
  HSVToRGB(H, S, V, R, G, B);
  Result := RGB(R, G, B);
end;

// H zostaje bez zmian dla szarosci (S = 0) i S dla czerni - inaczej przesuniecie
// suwaka jasnosci do zera gubiloby wybrany odcien
procedure ColorToHSV(C: TColor; var H, S, V: Double);
var
  R, G, B, Mx, Mn, D: Double;
begin
  C := ColorToRGB(C);
  R := GetRValue(C) / 255;
  G := GetGValue(C) / 255;
  B := GetBValue(C) / 255;
  Mx := Max(R, Max(G, B));
  Mn := Min(R, Min(G, B));
  D := Mx - Mn;
  V := Mx;
  if Mx <= 0 then Exit;
  S := D / Mx;
  if D <= 0 then Exit;
  if Mx = R then
    H := 60 * ((G - B) / D)
  else if Mx = G then
    H := 60 * ((B - R) / D + 2)
  else
    H := 60 * ((R - G) / D + 4);
  if H < 0 then H := H + 360;
  if H >= 360 then H := H - 360;
end;

function ColorToHex(C: TColor): string;
begin
  C := ColorToRGB(C);
  Result := Format('#%.2X%.2X%.2X', [GetRValue(C), GetGValue(C), GetBValue(C)]);
end;

// '#RRGGBB' albo 'RRGGBB'; -1 = niepoprawny zapis
function HexToColor(const S: string): Integer;
var
  Hex: string;
  N: Integer;
begin
  Result := -1;
  Hex := Trim(S);
  if Hex.StartsWith('#') then Delete(Hex, 1, 1);
  if Length(Hex) <> 6 then Exit;
  N := StrToIntDef('$' + Hex, -1);
  if N < 0 then Exit;
  Result := RGB((N shr 16) and $FF, (N shr 8) and $FF, N and $FF);
end;

{ Ostatnio uzyte - Prefs.RecentColors: 'RRGGBB,RRGGBB,...', najnowszy pierwszy }

function ParseColorList(const S: string): TArray<TColor>;
var
  Parts: TArray<string>;
  I, C: Integer;
begin
  Result := nil;
  Parts := S.Split([',']);
  for I := 0 to High(Parts) do
  begin
    C := HexToColor(Parts[I]);
    if (C >= 0) and (Length(Result) < cRecentMax) then
      Result := Result + [TColor(C)];
  end;
end;

function LoadRecent: TArray<TColor>;
begin
  Result := ParseColorList(Prefs.RecentColors);
end;

procedure SaveRecent(C: TColor);
var
  L: TArray<TColor>;
  X: TColor;
  S: string;
  I: Integer;
begin
  L := [ColorToRGB(C)];
  for X in LoadRecent do
    if (X <> L[0]) and (Length(L) < cRecentMax) then
      L := L + [X];
  S := '';
  for I := 0 to High(L) do
  begin
    if I > 0 then S := S + ',';
    S := S + Copy(ColorToHex(L[I]), 2, 6);
  end;
  Prefs.RecentColors := S;
  SavePrefs;
end;

{ Kolory niestandardowe - Prefs.CustomColors: 12 stalych pol, zapis jak RecentColors }

// Pola po kolei; puste pole zapisane jako pusty element ('RRGGBB,,RRGGBB').
procedure LoadCustom(out Slots: TCustomSlots);
var
  Parts: TArray<string>;
  I, C: Integer;
begin
  Parts := Prefs.CustomColors.Split([',']);
  for I := 0 to High(Slots) do
  begin
    C := -1;
    if I <= High(Parts) then
      C := HexToColor(Parts[I]);
    if C >= 0 then
      Slots[I] := TColor(C)
    else
      Slots[I] := clNone;
  end;
end;

procedure SaveCustom(const Slots: TCustomSlots);
var
  S: string;
  I: Integer;
begin
  S := '';
  for I := 0 to High(Slots) do
  begin
    if I > 0 then S := S + ',';
    if Slots[I] <> clNone then
      S := S + Copy(ColorToHex(Slots[I]), 2, 6);
  end;
  Prefs.CustomColors := S;
  SavePrefs;
end;

// Ramka wybranego pola: czarna i biala, widoczna na kazdym kolorze
procedure FrameCell(Cv: TCanvas; R: TRect);
begin
  Cv.Brush.Style := bsClear;
  Cv.Pen.Width := 1;
  Cv.Pen.Color := clBlack;
  Cv.Rectangle(R);
  InflateRect(R, -1, -1);
  Cv.Pen.Color := clWhite;
  Cv.Rectangle(R);
  InflateRect(R, -1, -1);
  Cv.Pen.Color := clBlack;
  Cv.Rectangle(R);
  Cv.Brush.Style := bsSolid;
end;

{ TPickOverlay }

constructor TPickOverlay.CreateOverlay(AShot: Vcl.Graphics.TBitmap; const VR: TRect);
begin
  inherited CreateNew(nil);
  Scaled := False;
  Font.Assign(Application.DefaultFont);
  FShot := AShot;
  BorderStyle := bsNone;
  FormStyle := fsStayOnTop;
  Position := poDesigned;
  DoubleBuffered := True;
  Cursor := crCross;
  SetBounds(VR.Left, VR.Top, VR.Width, VR.Height);
  FHint := T('Click anywhere to pick a colour. Esc — cancel.');
  OnPaint := OverlayPaint;
  OnMouseMove := OverlayMouseMove;
  OnMouseDown := OverlayMouseDown;
  OnKeyDown := OverlayKeyDown;
end;

function TPickOverlay.SwatchRect(const P: TPoint): TRect;
var
  S: Integer;
begin
  S := Canvas.TextHeight('Wg') * 3;
  Result := Rect(P.X + 16, P.Y + 16, P.X + 16 + S, P.Y + 16 + S);
  // przy prawej / dolnej krawedzi probka po drugiej stronie kursora
  if Result.Right > ClientWidth then OffsetRect(Result, -(S + 32), 0);
  if Result.Bottom > ClientHeight then OffsetRect(Result, 0, -(S + 32));
end;

// Podpowiedz u gory monitora, na ktorym jest program
function TPickOverlay.HintRect: TRect;
var
  W, H, CX: Integer;
  M: TRect;
begin
  Canvas.Font.Assign(Font);
  W := Canvas.TextWidth(FHint) + Canvas.TextHeight('Wg') * 2;
  H := Canvas.TextHeight('Wg') * 2;
  M := Screen.MonitorFromWindow(Application.MainForm.Handle).BoundsRect;
  OffsetRect(M, -Left, -Top);
  CX := (M.Left + M.Right) div 2;
  Result := Rect(CX - W div 2, M.Top + H, CX + W div 2, M.Top + H * 2);
end;

procedure TPickOverlay.OverlayPaint(Sender: TObject);
var
  R: TRect;
begin
  Canvas.Draw(0, 0, FShot);
  R := HintRect;
  Canvas.Brush.Color := clInfoBk;
  Canvas.Pen.Color := clBlack;
  Canvas.Pen.Width := 1;
  Canvas.Rectangle(R);
  Canvas.Font.Color := clInfoText;
  Canvas.Brush.Style := bsClear;
  DrawText(Canvas.Handle, PChar(FHint), -1, R,
    DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX);
  Canvas.Brush.Style := bsSolid;
  if FHasPos then
  begin
    R := SwatchRect(FPos);
    Canvas.Brush.Color := FShot.Canvas.Pixels[FPos.X, FPos.Y];
    Canvas.Pen.Color := clBlack;
    Canvas.Rectangle(R);
    InflateRect(R, -1, -1);
    Canvas.Brush.Style := bsClear;
    Canvas.Pen.Color := clWhite;
    Canvas.Rectangle(R);
    Canvas.Brush.Style := bsSolid;
  end;
end;

procedure TPickOverlay.OverlayMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
var
  R: TRect;
begin
  if FHasPos then
  begin
    R := SwatchRect(FPos);
    InvalidateRect(Handle, @R, False);
  end;
  FPos := Point(X, Y);
  FHasPos := True;
  R := SwatchRect(FPos);
  InvalidateRect(Handle, @R, False);
end;

procedure TPickOverlay.OverlayMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if Button = mbLeft then
  begin
    Picked := FShot.Canvas.Pixels[X, Y];
    ModalResult := mrOk;
  end
  else
    ModalResult := mrCancel;
end;

procedure TPickOverlay.OverlayKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if Key = VK_ESCAPE then ModalResult := mrCancel;
end;

{ TColorPickerForm }

function TColorPickerForm.NewLabel(const ACaption: string): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent := Self;
  Result.Caption := ACaption;
  Result.StyleElements := [seClient, seBorder];
end;

function TColorPickerForm.NewSpin(AMax: Integer): TSpinEdit;
begin
  Result := TSpinEdit.Create(Self);
  Result.Parent := Self;
  Result.MinValue := 0;
  Result.MaxValue := AMax;
  Result.OnChange := SpinChange;
  TSpinAccess(Result).OnMouseWheel := SpinWheel;
end;

function TColorPickerForm.NewBox: TPaintBox;
begin
  Result := TPaintBox.Create(Self);
  Result.Parent := Self;
end;

// Siatka: odcienie co 30 st. pelne, ciemne i jasne + 12 stopni szarosci
procedure TColorPickerForm.BuildGrid;
var
  I, G: Integer;
begin
  for I := 0 to cGridCols - 1 do
  begin
    FGrid[I] := HSVToColor(I * 30, 1, 1);
    FGrid[cGridCols + I] := HSVToColor(I * 30, 1, 0.55);
    FGrid[cGridCols * 2 + I] := HSVToColor(I * 30, 0.4, 1);
    G := Round(255 * (cGridCols - 1 - I) / (cGridCols - 1));
    FGrid[cGridCols * 3 + I] := RGB(G, G, G);
  end;
end;

constructor TColorPickerForm.CreatePicker(AColor: TColor);
var
  I: Integer;
begin
  inherited CreateNew(nil);
  Font.Assign(Application.DefaultFont);
  ParentFont := True;
  Caption := T('Select color');
  BorderStyle := bsDialog;
  BorderIcons := [biSystemMenu];
  Position := poMainFormCenter;
  FSVHue := -1;
  FOld := ColorToRGB(AColor);
  BuildGrid;
  FRecent := LoadRecent;
  LoadCustom(FCustom);
  // ramka na pierwszym pustym polu, gdy wszystkie zajete - na pierwszym
  FCustomSel := 0;
  for I := High(FCustom) downto 0 do
    if FCustom[I] = clNone then FCustomSel := I;

  pbSV := NewBox;
  pbSV.OnPaint := SVPaint;
  pbSV.OnMouseDown := SVMouseDown;
  pbSV.OnMouseMove := SVMouse;
  pbSV.Cursor := crCross;
  pbHue := NewBox;
  pbHue.OnPaint := HuePaint;
  pbHue.OnMouseDown := HueMouseDown;
  pbHue.OnMouseMove := HueMouse;
  pbGrid := NewBox;
  pbGrid.OnPaint := GridPaint;
  pbGrid.OnMouseDown := GridMouseDown;
  lblCustom := NewLabel(T('Custom colours:'));
  pbCustom := NewBox;
  pbCustom.OnPaint := CustomPaint;
  pbCustom.OnMouseDown := CustomMouseDown;

  lblNew := NewLabel(T('New'));
  lblOld := NewLabel(T('Previous'));
  pbNewOld := NewBox;
  pbNewOld.OnPaint := NewOldPaint;
  pbNewOld.OnMouseDown := NewOldMouseDown;

  lblR := NewLabel(T('Red'));
  lblG := NewLabel(T('Green'));
  lblB := NewLabel(T('Blue'));
  lblH := NewLabel(T('Hue'));
  lblS := NewLabel(T('Saturation'));
  lblV := NewLabel(T('Brightness'));
  spR := NewSpin(255);
  spG := NewSpin(255);
  spB := NewSpin(255);
  spH := NewSpin(359);
  spS := NewSpin(100);
  spV := NewSpin(100);

  lblHex := NewLabel('HEX');
  edHex := TEdit.Create(Self);
  edHex.Parent := Self;
  edHex.MaxLength := 7;
  edHex.OnChange := HexChange;
  edHex.OnExit := HexExit;
  btnPick := TButton.Create(Self);
  btnPick.Parent := Self;
  btnPick.Caption := T('Eyedropper');
  btnPick.OnClick := PickClick;
  btnAddCustom := TButton.Create(Self);
  btnAddCustom.Parent := Self;
  btnAddCustom.Caption := T('Add to custom colours');
  btnAddCustom.OnClick := AddCustomClick;

  lblRecent := NewLabel(T('Recent:'));
  pbRecent := NewBox;
  pbRecent.OnPaint := RecentPaint;
  pbRecent.OnMouseDown := RecentMouseDown;

  btnOK := TButton.Create(Self);
  btnOK.Name := 'btnOK';
  btnOK.Parent := Self;
  btnOK.Caption := T('OK');
  btnOK.ModalResult := mrOk;
  btnOK.Default := True;
  btnCancel := TButton.Create(Self);
  btnCancel.Name := 'btnCancel';
  btnCancel.Parent := Self;
  btnCancel.Caption := T('Cancel');
  btnCancel.ModalResult := mrCancel;
  btnCancel.Cancel := True;

  FH := 0;
  FS := 0;
  FV := 0;
  SetFromColor(FOld, nil);
end;

destructor TColorPickerForm.Destroy;
begin
  FSVBmp.Free;
  FHueBmp.Free;
  inherited;
end;

// Uklad od razu po konstrukcji (czcionke programu forma ma juz z
// TFotoForm.AfterConstruction) - jak TBmReportForm: inaczej okno wychodzi
// wysrodkowane w rozmiarze sprzed ulozenia
procedure TColorPickerForm.AfterConstruction;
begin
  inherited;
  RefitButtons;
end;

// Zwarty uklad: z lewej kwadrat + pasek odcienia, pod nimi siatka i Ostatnio
// uzyte; z prawej podglad Nowy | Poprzedni, dwie kolumny pol (R/G/B obok
// H/S/V), HEX i Probnik, pod nimi kolory niestandardowe (napis, wiersz pol,
// pod nim przycisk Dodaj); OK/Anuluj w osobnym wierszu, nic obok nich
// (wytyczne Windows). Wymiary z czcionki.
procedure TColorPickerForm.RefitButtons;
var
  TH, G, M, Side, HueW, LeftW, X2, YA, RowH, SpinW, LA, LB, XB, ColEnd,
  HalfW, W2, I, YBtn, BotL, BotR, HexW, PickX: Integer;
  RowLblL, RowLblR: array[0..2] of TLabel;
  RowSpL, RowSpR: array[0..2] of TSpinEdit;
begin
  inherited;
  if spR = nil then Exit;  // wywolanie z TFotoForm przed utworzeniem kontrolek
  Canvas.Font.Assign(Font);
  TH := Canvas.TextHeight('Wg');
  G := CtrlGap;
  M := G * 3;

  // lewa kolumna
  FCell := TH + G;
  Side := FCell * 10;
  HueW := FCell;
  pbSV.SetBounds(M, M, Side, Side);
  pbHue.SetBounds(M + Side + G * 2, M, HueW, Side);
  LeftW := Side + G * 2 + HueW;
  FCell := LeftW div cGridCols;
  pbGrid.SetBounds(M, M + Side + G * 3, FCell * cGridCols, FCell * cGridRows);
  // ostatnio uzyte: napis nad wierszem pol pod siatka
  lblRecent.Left := M;
  lblRecent.Top := pbGrid.Top + pbGrid.Height + G * 3;
  pbRecent.SetBounds(M, lblRecent.Top + lblRecent.Height + G, FCell * cRecentMax, FCell);
  BotL := pbRecent.Top + pbRecent.Height;

  // prawa kolumna
  X2 := M + LeftW + M * 2;
  RowH := TH + G * 2;
  SpinW := Canvas.TextWidth('000') + GetSystemMetrics(SM_CXVSCROLL) + G * 4;
  RowLblL[0] := lblR; RowLblL[1] := lblG; RowLblL[2] := lblB;
  RowLblR[0] := lblH; RowLblR[1] := lblS; RowLblR[2] := lblV;
  RowSpL[0] := spR; RowSpL[1] := spG; RowSpL[2] := spB;
  RowSpR[0] := spH; RowSpR[1] := spS; RowSpR[2] := spV;
  LA := 0;
  LB := 0;
  for I := 0 to 2 do
  begin
    LA := Max(LA, Canvas.TextWidth(RowLblL[I].Caption));
    LB := Max(LB, Canvas.TextWidth(RowLblR[I].Caption));
  end;
  LA := Max(LA, Canvas.TextWidth(lblHex.Caption));
  XB := X2 + LA + G * 2 + SpinW + G * 6;
  ColEnd := XB + LB + G * 2 + SpinW;
  FitButton(btnPick);

  HalfW := Max(Canvas.TextWidth(lblNew.Caption), Canvas.TextWidth(lblOld.Caption)) + G * 2;
  W2 := Max(ColEnd - X2, HalfW * 2);
  // pole HEX na szesc cyfr (nie 'W' - za szerokie), Probnik za nim, nie na nim
  HexW := Canvas.TextWidth('#DDDDDD') + G * 4;
  PickX := Max(XB, X2 + LA + G * 2 + HexW + G * 4);
  W2 := Max(W2, PickX - X2 + btnPick.Width);

  lblNew.SetBounds(X2, M, lblNew.Width, lblNew.Height);
  lblOld.SetBounds(X2 + W2 div 2, M, lblOld.Width, lblOld.Height);
  pbNewOld.SetBounds(X2, M + TH + G, W2, TH * 3);

  YA := pbNewOld.Top + pbNewOld.Height + G * 3;
  for I := 0 to 2 do
  begin
    RowSpL[I].SetBounds(X2 + LA + G * 2, YA, SpinW, RowH);
    RowSpR[I].SetBounds(XB + LB + G * 2, YA, SpinW, RowH);
    RowLblL[I].Left := X2;
    RowLblL[I].Top := YA + (RowSpL[I].Height - RowLblL[I].Height) div 2;
    RowLblR[I].Left := XB;
    RowLblR[I].Top := YA + (RowSpR[I].Height - RowLblR[I].Height) div 2;
    YA := YA + RowSpL[I].Height + G;
  end;
  YA := YA + G;
  edHex.SetBounds(X2 + LA + G * 2, YA, HexW, RowH);
  lblHex.Left := X2;
  lblHex.Top := YA + (edHex.Height - lblHex.Height) div 2;
  btnPick.Left := PickX;
  btnPick.Top := YA + (edHex.Height - btnPick.Height) div 2;
  BotR := Max(edHex.Top + edHex.Height, btnPick.Top + btnPick.Height);
  // kolory niestandardowe: napis, wiersz pol, pod nim przycisk Dodaj
  lblCustom.Left := X2;
  lblCustom.Top := BotR + G * 3;
  pbCustom.SetBounds(X2, lblCustom.Top + lblCustom.Height + G,
    FCell * cRecentMax, FCell);
  FitButton(btnAddCustom);
  btnAddCustom.Left := X2;
  btnAddCustom.Top := pbCustom.Top + pbCustom.Height + G * 2;
  BotR := btnAddCustom.Top + btnAddCustom.Height;

  // OK / Anuluj w osobnym wierszu pod obiema kolumnami, do prawej
  FitButtonGroup([btnOK, btnCancel]);
  YBtn := Max(BotL, BotR) + M;
  btnOK.Top := YBtn;
  btnCancel.Top := YBtn;

  ButtonsToLeft([btnOK, btnCancel], M);
  FitToContent(M, M);
  AlignButtonsRight([btnOK, btnCancel], M);
end;

procedure TColorPickerForm.SetFromColor(C: TColor; Source: TObject);
begin
  FCur := ColorToRGB(C);
  ColorToHSV(FCur, FH, FS, FV);
  SyncControls(Source);
end;

procedure TColorPickerForm.SetFromHSV(Source: TObject);
begin
  FCur := HSVToColor(FH, FS, FV);
  SyncControls(Source);
end;

// Pola liczbowe i HEX za kolorem; pole, z ktorego przyszla zmiana, zostaje
// nietkniete (kursor tekstowy nie skacze w trakcie pisania)
procedure TColorPickerForm.SyncControls(Source: TObject);

  procedure SetSpin(S: TSpinEdit; V: Integer);
  begin
    if (S <> Source) and (S.Value <> V) then S.Value := V;
  end;

begin
  FUpdating := True;
  try
    SetSpin(spR, GetRValue(FCur));
    SetSpin(spG, GetGValue(FCur));
    SetSpin(spB, GetBValue(FCur));
    SetSpin(spH, Min(359, Round(FH)));
    SetSpin(spS, Round(FS * 100));
    SetSpin(spV, Round(FV * 100));
    if (edHex <> Source) and (edHex.Text <> ColorToHex(FCur)) then
      edHex.Text := ColorToHex(FCur);
  finally
    FUpdating := False;
  end;
  pbSV.Invalidate;
  pbHue.Invalidate;
  pbNewOld.Invalidate;
  pbGrid.Invalidate;
  pbRecent.Invalidate;
  pbCustom.Invalidate;
end;

procedure TColorPickerForm.SVPaint(Sender: TObject);
var
  W, H, X, Y, R, G, B: Integer;
  Row: PByteArray;
  Cv: TCanvas;
  P: TPoint;
begin
  W := pbSV.Width;
  H := pbSV.Height;
  if (W < 2) or (H < 2) then Exit;
  if (FSVBmp = nil) or (FSVBmp.Width <> W) or (FSVBmp.Height <> H) or (FSVHue <> FH) then
  begin
    if FSVBmp = nil then FSVBmp := Vcl.Graphics.TBitmap.Create;
    FSVBmp.PixelFormat := pf24bit;
    FSVBmp.SetSize(W, H);
    for Y := 0 to H - 1 do
    begin
      Row := FSVBmp.ScanLine[Y];
      for X := 0 to W - 1 do
      begin
        HSVToRGB(FH, X / (W - 1), 1 - Y / (H - 1), R, G, B);
        Row[X * 3] := B;
        Row[X * 3 + 1] := G;
        Row[X * 3 + 2] := R;
      end;
    end;
    FSVHue := FH;
  end;
  Cv := pbSV.Canvas;
  Cv.Draw(0, 0, FSVBmp);
  P := Point(Round(FS * (W - 1)), Round((1 - FV) * (H - 1)));
  Cv.Brush.Style := bsClear;
  Cv.Pen.Width := 3;
  Cv.Pen.Color := clBlack;
  Cv.Ellipse(P.X - 6, P.Y - 6, P.X + 7, P.Y + 7);
  Cv.Pen.Width := 1;
  Cv.Pen.Color := clWhite;
  Cv.Ellipse(P.X - 6, P.Y - 6, P.X + 7, P.Y + 7);
  Cv.Brush.Style := bsSolid;
end;

procedure TColorPickerForm.SVMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if Button = mbLeft then SVMouse(Sender, [ssLeft], X, Y);
end;

procedure TColorPickerForm.SVMouse(Sender: TObject; Shift: TShiftState; X, Y: Integer);
begin
  if not (ssLeft in Shift) then Exit;
  FS := EnsureRange(X / Max(1, pbSV.Width - 1), 0.0, 1.0);
  FV := EnsureRange(1 - Y / Max(1, pbSV.Height - 1), 0.0, 1.0);
  SetFromHSV(pbSV);
end;

procedure TColorPickerForm.HuePaint(Sender: TObject);
var
  W, H, X, Y, R, G, B: Integer;
  Row: PByteArray;
  Cv: TCanvas;
begin
  W := pbHue.Width;
  H := pbHue.Height;
  if (W < 1) or (H < 2) then Exit;
  if (FHueBmp = nil) or (FHueBmp.Width <> W) or (FHueBmp.Height <> H) then
  begin
    if FHueBmp = nil then FHueBmp := Vcl.Graphics.TBitmap.Create;
    FHueBmp.PixelFormat := pf24bit;
    FHueBmp.SetSize(W, H);
    for Y := 0 to H - 1 do
    begin
      HSVToRGB(Y / (H - 1) * 360, 1, 1, R, G, B);
      Row := FHueBmp.ScanLine[Y];
      for X := 0 to W - 1 do
      begin
        Row[X * 3] := B;
        Row[X * 3 + 1] := G;
        Row[X * 3 + 2] := R;
      end;
    end;
  end;
  Cv := pbHue.Canvas;
  Cv.Draw(0, 0, FHueBmp);
  Y := Round(FH / 360 * (H - 1));
  FrameCell(Cv, Rect(0, Y - 3, W, Y + 4));
end;

procedure TColorPickerForm.HueMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if Button = mbLeft then HueMouse(Sender, [ssLeft], X, Y);
end;

procedure TColorPickerForm.HueMouse(Sender: TObject; Shift: TShiftState; X, Y: Integer);
begin
  if not (ssLeft in Shift) then Exit;
  FH := EnsureRange(Y / Max(1, pbHue.Height - 1) * 360, 0.0, 359.0);
  SetFromHSV(pbHue);
end;

procedure TColorPickerForm.NewOldPaint(Sender: TObject);
var
  Cv: TCanvas;
  W, H: Integer;
begin
  Cv := pbNewOld.Canvas;
  W := pbNewOld.Width;
  H := pbNewOld.Height;
  Cv.Pen.Color := clBlack;
  Cv.Pen.Width := 1;
  Cv.Brush.Color := FCur;
  Cv.Rectangle(0, 0, W div 2 + 1, H);
  Cv.Brush.Color := FOld;
  Cv.Rectangle(W div 2, 0, W, H);
end;

// klik w "Poprzedni" = powrot do koloru sprzed otwarcia okna
procedure TColorPickerForm.NewOldMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if (Button = mbLeft) and (X >= pbNewOld.Width div 2) then
    SetFromColor(FOld, nil);
end;

procedure TColorPickerForm.PaintCells(Box: TPaintBox; const Colors: array of TColor;
  Count, Cols: Integer);
var
  Cv: TCanvas;
  I: Integer;
  R: TRect;
  Sel: Integer;
begin
  Cv := Box.Canvas;
  // tlo z motywu - samo Color daje jasny clBtnFace systemu w ciemnym motywie
  Cv.Brush.Color := StyleServices.GetSystemColor(clBtnFace);
  Cv.FillRect(Box.ClientRect);
  Cv.Pen.Width := 1;
  Sel := -1;
  for I := 0 to Cols * Max(1, (Box.Height div Max(1, FCell))) - 1 do
  begin
    R := Rect((I mod Cols) * FCell, (I div Cols) * FCell,
      (I mod Cols) * FCell + FCell - 1, (I div Cols) * FCell + FCell - 1);
    if I < Count then
    begin
      Cv.Pen.Color := clGray;
      Cv.Brush.Color := Colors[I];
      Cv.Rectangle(R);
      if (Sel < 0) and (ColorToRGB(Colors[I]) = FCur) then Sel := I;
    end
    else
    begin
      // puste miejsce na ostatnio uzyty kolor - sam obrys
      Cv.Pen.Color := clGray;
      Cv.Brush.Style := bsClear;
      Cv.Rectangle(R);
      Cv.Brush.Style := bsSolid;
    end;
  end;
  if Sel >= 0 then
    FrameCell(Cv, Rect((Sel mod Cols) * FCell, (Sel div Cols) * FCell,
      (Sel mod Cols) * FCell + FCell - 1, (Sel div Cols) * FCell + FCell - 1));
end;

procedure TColorPickerForm.GridPaint(Sender: TObject);
begin
  PaintCells(pbGrid, FGrid, Length(FGrid), cGridCols);
end;

procedure TColorPickerForm.GridMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  I: Integer;
begin
  if (Button <> mbLeft) or (FCell <= 0) then Exit;
  I := (Y div FCell) * cGridCols + X div FCell;
  if (X div FCell < cGridCols) and (I >= 0) and (I <= High(FGrid)) then
    SetFromColor(FGrid[I], nil);
end;

procedure TColorPickerForm.RecentPaint(Sender: TObject);
begin
  PaintCells(pbRecent, FRecent, Length(FRecent), cRecentMax);
end;

procedure TColorPickerForm.RecentMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  I: Integer;
begin
  if (Button <> mbLeft) or (FCell <= 0) then Exit;
  I := X div FCell;
  if (I >= 0) and (I < Length(FRecent)) then
    SetFromColor(FRecent[I], nil);
end;

procedure TColorPickerForm.SpinChange(Sender: TObject);

  function V(S: TSpinEdit): Integer;
  begin
    Result := EnsureRange(StrToIntDef(Trim(S.Text), 0), S.MinValue, S.MaxValue);
  end;

begin
  if FUpdating then Exit;
  if (Sender = spR) or (Sender = spG) or (Sender = spB) then
  begin
    FCur := RGB(V(spR), V(spG), V(spB));
    ColorToHSV(FCur, FH, FS, FV);
    SyncControls(Sender);
  end
  else
  begin
    FH := V(spH);
    FS := V(spS) / 100;
    FV := V(spV) / 100;
    SetFromHSV(Sender);
  end;
end;

procedure TColorPickerForm.SpinWheel(Sender: TObject; Shift: TShiftState;
  WheelDelta: Integer; MousePos: TPoint; var Handled: Boolean);
var
  S: TSpinEdit;
begin
  S := TSpinEdit(Sender);
  S.Value := EnsureRange(S.Value + Sign(WheelDelta), S.MinValue, S.MaxValue);
  Handled := True;
end;

// Kolor z HEX od razu po wpisaniu szesciu cyfr; niepelny zapis czeka
procedure TColorPickerForm.HexChange(Sender: TObject);
var
  C: Integer;
begin
  if FUpdating then Exit;
  C := HexToColor(edHex.Text);
  if C >= 0 then SetFromColor(TColor(C), edHex);
end;

// po wyjsciu z pola niepelny zapis wraca do biezacego koloru
procedure TColorPickerForm.HexExit(Sender: TObject);
begin
  FUpdating := True;
  try
    edHex.Text := ColorToHex(FCur);
  finally
    FUpdating := False;
  end;
end;

// Probnik: okno koloru znika (przezroczystosc 0, okno modalne zostaje), zrzut
// pulpitu, pelnoekranowa nakladka; po wyborze okno wraca z pobranym kolorem.
// DwmFlush czeka, az kompozytor zdejmie okno z ekranu - inaczej trafiloby do
// zrzutu.
procedure TColorPickerForm.PickClick(Sender: TObject);
var
  VR: TRect;
  Shot: Vcl.Graphics.TBitmap;
  DC: HDC;
  Ov: TPickOverlay;
begin
  VR.Left := GetSystemMetrics(SM_XVIRTUALSCREEN);
  VR.Top := GetSystemMetrics(SM_YVIRTUALSCREEN);
  VR.Right := VR.Left + GetSystemMetrics(SM_CXVIRTUALSCREEN);
  VR.Bottom := VR.Top + GetSystemMetrics(SM_CYVIRTUALSCREEN);
  AlphaBlendValue := 0;
  AlphaBlend := True;
  try
    Application.ProcessMessages;
    DwmFlush;
    DwmFlush;
    Shot := Vcl.Graphics.TBitmap.Create;
    try
      Shot.PixelFormat := pf24bit;
      Shot.SetSize(VR.Width, VR.Height);
      DC := GetDC(0);
      try
        BitBlt(Shot.Canvas.Handle, 0, 0, VR.Width, VR.Height, DC, VR.Left, VR.Top, SRCCOPY);
      finally
        ReleaseDC(0, DC);
      end;
      Ov := TPickOverlay.CreateOverlay(Shot, VR);
      try
        if Ov.ShowModal = mrOk then
          SetFromColor(Ov.Picked, nil);
      finally
        Ov.Free;
      end;
    finally
      Shot.Free;
    end;
  finally
    AlphaBlendValue := 255;
    AlphaBlend := False;
  end;
end;

// Wiersz kolorow niestandardowych: ramka na polu, do ktorego trafi nastepny
// kolor (nie na biezacym kolorze jak w siatce), puste pola - sam obrys.
procedure TColorPickerForm.CustomPaint(Sender: TObject);
var
  Cv: TCanvas;
  I: Integer;
  R: TRect;
begin
  Cv := pbCustom.Canvas;
  Cv.Brush.Color := StyleServices.GetSystemColor(clBtnFace);
  Cv.FillRect(pbCustom.ClientRect);
  Cv.Pen.Width := 1;
  Cv.Pen.Color := clGray;
  for I := 0 to High(FCustom) do
  begin
    R := Rect(I * FCell, 0, I * FCell + FCell - 1, FCell - 1);
    if FCustom[I] <> clNone then
    begin
      Cv.Brush.Color := FCustom[I];
      Cv.Rectangle(R);
    end
    else
    begin
      Cv.Brush.Style := bsClear;
      Cv.Rectangle(R);
      Cv.Brush.Style := bsSolid;
    end;
  end;
  I := FCustomSel;
  FrameCell(Cv, Rect(I * FCell, 0, I * FCell + FCell - 1, FCell - 1));
end;

// Klik wskazuje pole; pole z kolorem ustawia go jako biezacy (do poprawki
// i ponownego zapisu w tym samym polu).
procedure TColorPickerForm.CustomMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  I: Integer;
begin
  if (Button <> mbLeft) or (FCell <= 0) then Exit;
  I := X div FCell;
  if (I < 0) or (I > High(FCustom)) then Exit;
  FCustomSel := I;
  pbCustom.Invalidate;
  if FCustom[I] <> clNone then
    SetFromColor(FCustom[I], nil);
end;

// Biezacy kolor do wskazanego pola (zastepuje stary), ramka na nastepne pole,
// po ostatnim na pierwsze - jak w systemowym oknie koloru Windows.
procedure TColorPickerForm.AddCustomClick(Sender: TObject);
begin
  FCustom[FCustomSel] := FCur;
  SaveCustom(FCustom);
  FCustomSel := (FCustomSel + 1) mod Length(FCustom);
  pbCustom.Invalidate;
end;

function PickColor(var AColor: TColor): Boolean;
var
  F: TColorPickerForm;
begin
  F := TColorPickerForm.CreatePicker(AColor);
  try
    Result := F.ShowModal = mrOk;
    if Result then
    begin
      AColor := F.Current;
      SaveRecent(AColor);
    end;
  finally
    F.Free;
  end;
end;

end.
