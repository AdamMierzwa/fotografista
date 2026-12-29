unit uScreenSetup;

// Kat sita, sito w lpi i kartka (2026-12-28) - wspolne listy okien Sitodruk,
// Sitodruk wielobarwny i Tworzenie nadruku oraz zapis w krokach makr.
// Obliczenia: uPixelEngine (TScreenSetup). Ustawienia domyslne (45 st.,
// automatyczne) daja wynik dokladnie jak przed 2.1.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, Vcl.Graphics, Vcl.Controls,
  Vcl.StdCtrls, uTitleBar, uPixelEngine;

type
  TScreenSetupBox = class(TComponent)
  private
    FDlg: TFotoForm;
    FSrc: TBitmap;       // zdjecie, nie na wlasnosc
    FWork: TBitmap;      // pomniejszona kopia do podgladu calosci
    FActive: Boolean;
    FOnChange: TNotifyEvent;
    function NewLabel(AParent: TWinControl; const ACaption: string): TLabel;
    function NewCombo(AParent: TWinControl): TComboBox;
    procedure FitCombo(C: TComboBox);
    procedure ComboChange(Sender: TObject);
    procedure UpdateState;
    function WarnHeight(W: Integer): Integer;
  public
    LblAngle, LblLpi, LblPaper: TLabel;
    LblWarn: TLabel;     // za malo pikseli na wybrane sito; pusta = w porzadku
    CbAngle, CbLpi, CbPaper: TComboBox;
    // Tworzyc po utworzeniu okna (napisy juz przez T).
    constructor Create(ADlg: TFotoForm; AParent: TWinControl; ASrc: TBitmap;
      AOnChange: TNotifyEvent); reintroduce;
    destructor Destroy; override;
    function Setup: TScreenSetup;
    // Wylaczone, gdy okno nie drukuje rastra.
    procedure SetActive(A: Boolean);
    // Wymiary list i ostrzezenia z czcionki; WarnW = szerokosc ostrzezenia.
    procedure Fit(WarnW: Integer);
    // Listy obok siebie od (X, Y), przy braku miejsca nastepna nizej, pod nimi
    // ostrzezenie na szerokosc MaxW. Zwraca Y pod caloscia.
    function PlaceRow(X, Y, MaxW: Integer): Integer;
    // Podglad calosci. Sito automatyczne: Proc na miniaturze Orig, jak dotad.
    // Sito w lpi: Proc na wiekszej kopii zdjecia, pomniejszonej potem do Dst -
    // na miniaturze kropka mialaby mniej niz piksel.
    procedure RunPreview(Dst, Orig: TBitmap; const Proc: TProc<TBitmap>);
  end;

// Zapis na koncu kroku makra: '' = 45 st. i sito automatyczne, inaczej '|kat x 10|lpi|kartka'.
function ScreenSetupToStr(const S: TScreenSetup): string;
// Odczyt od P[Idx]; brak albo bledna wartosc = 45 st., sito automatyczne.
function ScreenSetupFromParams(const P: TArray<string>; Idx: Integer): TScreenSetup;
function ScreenAngleText(Angle10: Integer): string;
function ScreenPaperText(Paper: Integer): string;

implementation

uses
  System.Types, System.Math, uI18n, uPreviewFit;

const
  cWorkSide = 1200;   // dluzszy bok kopii do podgladu calosci
  // Kat, z ktorym otwiera sie okno (2026-12-28, romby na gladkim tle slabsze
  // niz przy 45). Makro bez zapisanego kata dalej liczy 45 (cScreenSetupAuto).
  cWindowAngle10 = 225;

function ScreenAngleText(Angle10: Integer): string;
begin
  Result := FormatFloat('0.#', Angle10 / 10) + '°';
end;

function ScreenPaperText(Paper: Integer): string;
begin
  Result := 'A' + IntToStr(4 - Paper);
end;

function ScreenSetupToStr(const S: TScreenSetup): string;
begin
  if (S.Lpi = 0) and (S.Angle10 = cScreenSetupAuto.Angle10) then Exit('');
  Result := '|' + IntToStr(S.Angle10) + '|' + IntToStr(S.Lpi) + '|' + IntToStr(S.Paper);
end;

function ScreenSetupFromParams(const P: TArray<string>; Idx: Integer): TScreenSetup;
begin
  Result := cScreenSetupAuto;
  if High(P) >= Idx then
    Result.Angle10 := EnsureRange(StrToIntDef(P[Idx], Result.Angle10), 0, 900);
  if High(P) >= Idx + 1 then
    Result.Lpi := EnsureRange(StrToIntDef(P[Idx + 1], 0), 0, 100);
  if High(P) >= Idx + 2 then
    Result.Paper := EnsureRange(StrToIntDef(P[Idx + 2], 0), 0, High(cScreenPaperMm));
end;

{ TScreenSetupBox }

constructor TScreenSetupBox.Create(ADlg: TFotoForm; AParent: TWinControl;
  ASrc: TBitmap; AOnChange: TNotifyEvent);
var
  I, N: Integer;
begin
  inherited Create(ADlg);
  FDlg := ADlg;
  FSrc := ASrc;
  FActive := True;
  LblAngle := NewLabel(AParent, T('Screen angle:'));
  LblLpi := NewLabel(AParent, T('Screen ruling:'));
  LblPaper := NewLabel(AParent, T('Paper size:'));
  LblWarn := NewLabel(AParent, '');
  LblWarn.AutoSize := False;
  LblWarn.WordWrap := True;

  CbAngle := NewCombo(AParent);
  for I := 0 to High(cScreenAngles) do
  begin
    CbAngle.Items.Add(ScreenAngleText(cScreenAngles[I]));
    if cScreenAngles[I] = cWindowAngle10 then
      CbAngle.ItemIndex := I;
  end;
  CbLpi := NewCombo(AParent);
  CbLpi.Items.Add(T('Automatic (fits the photo)'));
  for I := 1 to High(cScreenLpis) do
    CbLpi.Items.Add(IntToStr(cScreenLpis[I]) + ' LPI');
  CbLpi.ItemIndex := 0;
  CbPaper := NewCombo(AParent);
  for I := 0 to High(cScreenPaperMm) do
    CbPaper.Items.Add(ScreenPaperText(I));
  CbPaper.ItemIndex := 0;

  CbLpi.Hint := T('Rows of dots per inch of the print. Automatic chooses the dot size from the photo.');
  CbLpi.ShowHint := True;
  CbPaper.Hint := T('The photo fills the whole sheet, upright or sideways.');
  CbPaper.ShowHint := True;

  // klawisz Tab: listy przed para OK/Anuluj
  if (ADlg.FindComponent('btnOK') is TButton) and
     (TButton(ADlg.FindComponent('btnOK')).Parent = AParent) then
  begin
    N := TButton(ADlg.FindComponent('btnOK')).TabOrder;
    CbAngle.TabOrder := N;
    CbLpi.TabOrder := N + 1;
    CbPaper.TabOrder := N + 2;
  end;
  UpdateState;
  FOnChange := AOnChange;
end;

destructor TScreenSetupBox.Destroy;
begin
  FWork.Free;
  inherited;
end;

// Kontrolki naleza do okna: zwalnia je okno, nie TScreenSetupBox.
function TScreenSetupBox.NewLabel(AParent: TWinControl; const ACaption: string): TLabel;
begin
  Result := TLabel.Create(FDlg);
  Result.Parent := AParent;
  Result.StyleElements := [seClient, seBorder];
  Result.Caption := ACaption;
end;

function TScreenSetupBox.NewCombo(AParent: TWinControl): TComboBox;
begin
  Result := TComboBox.Create(FDlg);
  Result.Parent := AParent;
  Result.Style := csDropDownList;
  Result.OnChange := ComboChange;
end;

function TScreenSetupBox.Setup: TScreenSetup;
begin
  Result.Angle10 := cScreenAngles[Max(0, CbAngle.ItemIndex)];
  Result.Lpi := cScreenLpis[Max(0, CbLpi.ItemIndex)];
  Result.Paper := 0;
  if Result.Lpi > 0 then
    Result.Paper := Max(0, CbPaper.ItemIndex);
end;

procedure TScreenSetupBox.UpdateState;
var
  S: TScreenSetup;
  Finest: Integer;
begin
  S := Setup;
  CbAngle.Enabled := FActive;
  CbLpi.Enabled := FActive;
  CbPaper.Enabled := FActive and (S.Lpi > 0);
  LblAngle.Enabled := CbAngle.Enabled;
  LblLpi.Enabled := CbLpi.Enabled;
  LblPaper.Enabled := CbPaper.Enabled;
  if (not FActive) or (S.Lpi = 0) or
     (ScreenLpiPeriod(FSrc.Width, FSrc.Height, S) >= cScreenMinPeriod) then
    LblWarn.Caption := ''
  else
  begin
    Finest := ScreenFinestLpi(FSrc.Width, FSrc.Height, S.Paper);
    if Finest > 0 then
      LblWarn.Caption := Format(T('The photo has too few pixels for this screen. The finest that suits it: %d LPI.'), [Finest])
    else
      LblWarn.Caption := T('The photo has too few pixels for this paper size.');
  end;
end;

procedure TScreenSetupBox.ComboChange(Sender: TObject);
begin
  UpdateState;
  if Assigned(FOnChange) then FOnChange(Sender);
end;

procedure TScreenSetupBox.SetActive(A: Boolean);
begin
  FActive := A;
  UpdateState;
end;

procedure TScreenSetupBox.FitCombo(C: TComboBox);
var
  I, W: Integer;
begin
  FDlg.Canvas.Font.Assign(C.Font);
  W := 0;
  for I := 0 to C.Items.Count - 1 do
    W := Max(W, FDlg.Canvas.TextWidth(C.Items[I]));
  C.Width := W + GetSystemMetrics(SM_CXVSCROLL) + FDlg.CtrlGap * 3;
  FDlg.Canvas.Font.Assign(FDlg.Font);
end;

// Miejsce na dluzszy z obu napisow - okno nie zmienia ukladu, gdy ostrzezenie
// sie pojawia.
function TScreenSetupBox.WarnHeight(W: Integer): Integer;

  function TextH(const S: string): Integer;
  var
    R: TRect;
  begin
    R := Rect(0, 0, W, 0);
    DrawText(FDlg.Canvas.Handle, PChar(S), Length(S), R,
      DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
    Result := R.Bottom - R.Top;
  end;

begin
  FDlg.Canvas.Font.Assign(LblWarn.Font);
  Result := Max(
    TextH(Format(T('The photo has too few pixels for this screen. The finest that suits it: %d LPI.'), [55])),
    TextH(T('The photo has too few pixels for this paper size.'))) + 2;
  FDlg.Canvas.Font.Assign(FDlg.Font);
end;

procedure TScreenSetupBox.Fit(WarnW: Integer);
begin
  FitCombo(CbAngle);
  FitCombo(CbLpi);
  FitCombo(CbPaper);
  LblWarn.Width := WarnW;
  LblWarn.Height := WarnHeight(WarnW);
end;

function TScreenSetupBox.PlaceRow(X, Y, MaxW: Integer): Integer;
var
  CX, RowH: Integer;

  procedure Cell(L: TLabel; C: TComboBox);
  var
    W: Integer;
  begin
    W := L.Width + FDlg.CtrlGap + C.Width;
    if (CX > X) and (CX + W > X + MaxW) then
    begin
      CX := X;
      Y := Y + RowH + FDlg.RowGap;
    end;
    L.Left := CX;
    L.Top := Y + (RowH - L.Height) div 2;
    C.Left := CX + L.Width + FDlg.CtrlGap;
    C.Top := Y + (RowH - C.Height) div 2;
    CX := CX + W + FDlg.CtrlGap * 3;
  end;

begin
  Fit(MaxW);
  RowH := Max(LblAngle.Height, CbAngle.Height);
  CX := X;
  Cell(LblAngle, CbAngle);
  Cell(LblLpi, CbLpi);
  Cell(LblPaper, CbPaper);
  Y := Y + RowH + FDlg.RowGap;
  LblWarn.SetBounds(X, Y, MaxW, LblWarn.Height);
  Result := Y + LblWarn.Height;
end;

procedure TScreenSetupBox.RunPreview(Dst, Orig: TBitmap; const Proc: TProc<TBitmap>);
var
  F: Double;
  B: TBitmap;
begin
  if Setup.Lpi = 0 then
  begin
    Dst.Assign(Orig);
    Proc(Dst);
    Exit;
  end;
  if FWork = nil then
  begin
    F := Min(1.0, cWorkSide / Max(1, Max(FSrc.Width, FSrc.Height)));
    B := TBitmap.Create;
    try
      B.PixelFormat := pf24bit;
      B.SetSize(Max(1, Round(FSrc.Width * F)), Max(1, Round(FSrc.Height * F)));
      ShrinkToPreview(FSrc, B);
    except
      B.Free;
      raise;
    end;
    FWork := B;
  end;
  B := TBitmap.Create;
  try
    B.Assign(FWork);
    Proc(B);
    ShrinkToPreview(B, Dst);
  finally
    B.Free;
  end;
end;

end.
