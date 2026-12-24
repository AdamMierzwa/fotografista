unit frmToolsDlg;

interface

uses
  System.SysUtils, System.Classes, System.Math,
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls,
  uTitleBar;

type
  // Panel Retusz: selektor rodziny narzędzia (combo) + para radio zależna od
  // rodziny (gumka: Erase/Restore, jasność: Dodge/Burn, ostrość: Sharpen/Blur)
  // + wspólne suwaki (rozmiar, siła) oraz tolerancja dla wiaderka i różdżki.
  // Stan narzędzi mieszka w frmMain - dialog czyta go przy każdym FormShow i
  // zapisuje przez publiczne akcesory.
  // Kolejnosc = kolejnosc na liscie (FillTools), taka sama jak w menu Retusz.
  // rfEraser musi byc ostatni: gumka nie jest na liscie, ma tylko wlasne okno
  // (Retusz > Gumka i po usunieciu tla).
  TRetouchFamily = (rfHeal, rfObjectRemove, rfClone, rfPaint, rfBright,
    rfFocus, rfSaturation, rfColorReplace, rfBucket, rfProtect, rfEraser);

  TToolsDlg = class(TFotoForm)
    cmbTool: TComboBox;
    rbErase: TRadioButton;
    rbRestore: TRadioButton;
    lblBrushSize: TLabel;
    tbrBrush: TTrackBar;
    lblBrushVal: TLabel;
    lblStrength: TLabel;
    tbrStrength: TTrackBar;
    lblStrengthVal: TLabel;
    lblSoftness: TLabel;
    tbrSoftness: TTrackBar;
    lblSoftnessVal: TLabel;
    lblHint: TLabel;
    lblTolerance: TLabel;
    tbrTolerance: TTrackBar;
    lblToleranceVal: TLabel;
    lblColor: TLabel;
    pboxColor: TShape;
    btnColorChoose: TButton;
    lblColor2: TLabel;
    pboxColor2: TShape;
    btnColorChoose2: TButton;
    chkRetainShading: TCheckBox;
    btnClearProt: TButton;
    chkShowProt: TCheckBox;
    btnObjRemove: TButton;
    btnObjClear: TButton;
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    procedure FormShow(Sender: TObject);
    procedure cmbToolChange(Sender: TObject);
    procedure rbModeClick(Sender: TObject);
    procedure tbrBrushChange(Sender: TObject);
    procedure tbrStrengthChange(Sender: TObject);
    procedure tbrSoftnessChange(Sender: TObject);
    procedure tbrToleranceChange(Sender: TObject);
    procedure btnColorChooseClick(Sender: TObject);
    procedure btnColorChoose2Click(Sender: TObject);
    procedure chkRetainShadingClick(Sender: TObject);
    procedure btnClearProtClick(Sender: TObject);
    procedure chkShowProtClick(Sender: TObject);
    procedure btnObjRemoveClick(Sender: TObject);
    procedure btnObjClearClick(Sender: TObject);
  protected
    // panel aktywny = narzedzie wybrane w Retuszu (para z TSelDlg.Activate)
    procedure Activate; override;
  public
    procedure RefitButtons; override;
  private
    FUpdating: Boolean;
    FSingleTool: Boolean;
    FActiveFam: TRetouchFamily;
    // Zapamiętana siła (suwak) dla każdej rodziny narzędzia - przełączanie
    // combo przywraca wartość tej rodziny zamiast wspólnego globala. Pędzel
    // jasności (dodge/burn) startuje domyślnie z 10 (przy 100 jeden stempel
    // bieli przeciągnięcie), pozostałe rodziny z 100.
    FStrengthInited: Boolean;
    FStrengthByFam: array[TRetouchFamily] of Integer;
    procedure FillTools;
    procedure SyncFamily;
    procedure SyncSwatch;
    procedure LayoutDialog;
    procedure ApplyFamily;
    function FamilyFromState: TRetouchFamily;
    procedure SelectFamilyItem;
    function FamilyName: string;
  public
    // True = okno jednej funkcji (menu Retusz): nazwa w tytule, bez listy;
    // False = panel z lista (Pomoc > Retusz, klawisz R). Ustawiac przed
    // Show albo SelectFromState.
    property SingleTool: Boolean read FSingleTool write FSingleTool;
    // Otwarte okno przechodzi na narzedzie ustawione w frmMain (menu Retusz).
    procedure SelectFromState;
    procedure RefreshForeColor;
    procedure RefreshToleranceVisibility;
    // Gdy pasek opcji różdżki (fMain) zmienia tolerancję, dialog Retusz
    // otwarty na wiaderku musi odzwierciedlić tę samą wartość.
    procedure SyncToleranceSlider(AValue: Integer);
    // Pokaz / Wyczysc maske ochronna: wyszarzone bez maski, pole Pokaz zgodne
    // z podgladem (jak w TSelDlg) - wolane przy kazdym odrysowaniu obrazu
    // (frmMain.PaintBoxPaint)
    procedure UpdateProtControls;
    // Zakres suwaka pedzla wg obrazu (frmMain.RetouchBrushMax); wolane przy
    // otwarciu i przy kazdym odrysowaniu obrazu - zmienia cos tylko, gdy
    // zmienila sie granica.
    procedure SyncBrushRange;
  end;

implementation

uses
  fMain, uSelection, uI18n, Vcl.Dialogs, Vcl.Graphics, uColorPicker
  {$IFDEF DEBUG}, uLayoutCheck{$ENDIF};

{$R *.dfm}

const
  // Para opcji kazdego narzedzia (klucze EN, przez T); '' = narzedzie bez pary.
  // Jedno zrodlo dla napisow (SyncFamily) i dla szerokosci panelu
  // (LayoutDialog) - nowa para wlicza sie do szerokosci sama.
  cModePairs: array[TRetouchFamily, 0..1] of string = (
    ('Spots and blemishes', 'Scratches and cracks'),   // rfHeal
    ('', ''),                                          // rfObjectRemove
    ('', ''),                                          // rfClone
    ('', ''),                                          // rfPaint
    ('Dodge', 'Burn'),                                 // rfBright
    ('Sharpen', 'Blur'),                               // rfFocus
    ('Saturate', 'Desaturate'),                        // rfSaturation
    ('', ''),                                          // rfColorReplace
    ('', ''),                                          // rfBucket
    ('Cover', 'Uncover'),                              // rfProtect
    ('Erase', 'Restore'));                             // rfEraser

function TToolsDlg.FamilyFromState: TRetouchFamily;
begin
  case frmMain.GetActiveToolKind of
    tkEraser:
      // panel z lista nie ma gumki - otwarte okno gumki przechodzi na skazy
      if FSingleTool then
        Result := rfEraser
      else
        Result := rfHeal;
    tkBucket:     Result := rfBucket;
    tkProtect:    Result := rfProtect;
    tkObjectRemove: Result := rfObjectRemove;
    tkBrush:
      case frmMain.GetRetouchBrushMode of
        bmPaint: Result := rfPaint;
        bmClone: Result := rfClone;
        bmHeal:  Result := rfHeal;
        bmDodge, bmBurn:   Result := rfBright;
        bmSharpen, bmBlur: Result := rfFocus;
        bmSaturate, bmDesaturate: Result := rfSaturation;
        bmColorReplace:    Result := rfColorReplace;
      else
        Result := rfPaint;
      end;
  else
    Result := rfHeal;
  end;
end;

procedure TToolsDlg.SelectFamilyItem;
begin
  if FActiveFam = rfEraser then
    cmbTool.ItemIndex := -1
  else
    cmbTool.ItemIndex := Ord(FActiveFam);
end;

function TToolsDlg.FamilyName: string;
begin
  if FActiveFam = rfEraser then
    Result := T('Eraser')
  else
    Result := cmbTool.Text;
end;

procedure TToolsDlg.FillTools;
begin
  // Kolejność Items pokrywa się z porządkiem TRetouchFamily - indeks combo =
  // rodzina; bez ostatniej (gumka ma własne okno).
  cmbTool.Items.Clear;
  cmbTool.Items.Add(T('Blemish removal'));
  cmbTool.Items.Add(T('Object removal'));
  cmbTool.Items.Add(T('Clone brush'));
  cmbTool.Items.Add(T('Paint brush'));
  cmbTool.Items.Add(T('Brightness brush'));
  cmbTool.Items.Add(T('Focus brush'));
  cmbTool.Items.Add(T('Saturation brush'));
  cmbTool.Items.Add(T('Colour replacement brush'));
  cmbTool.Items.Add(T('Bucket'));
  cmbTool.Items.Add(T('Protection mask'));
  cmbTool.DropDownCount := cmbTool.Items.Count;   // cala lista bez przewijania
  FActiveFam := FamilyFromState;
  SelectFamilyItem;
end;

procedure TToolsDlg.SelectFromState;
begin
  if frmMain = nil then Exit;
  FActiveFam := FamilyFromState;
  SelectFamilyItem;
  ApplyFamily;
end;

procedure TToolsDlg.SyncFamily;
var
  Mode: TBrushMode;
begin
  if frmMain = nil then Exit;
  Mode := frmMain.GetRetouchBrushMode;
  cmbTool.Visible := not FSingleTool;
  if FSingleTool then
    Self.Caption := FamilyName
  else
    Self.Caption := T('Retouch');
  // napis w katalogach ma dwukropek, pozostale etykiety nad suwakami nie
  lblBrushSize.Caption := StripLabelColon(T('Brush size:'));
  rbErase.Visible := cModePairs[FActiveFam, 0] <> '';
  rbRestore.Visible := rbErase.Visible;
  if rbErase.Visible then
  begin
    rbErase.Caption := T(cModePairs[FActiveFam, 0]);
    rbRestore.Caption := T(cModePairs[FActiveFam, 1]);
  end;
  case FActiveFam of
    rfHeal:
    begin
      rbErase.Checked := frmMain.HealSpotMode;
      rbRestore.Checked := not frmMain.HealSpotMode;
    end;
    rfEraser:
    begin
      rbErase.Checked := frmMain.GetRetouchEraseMode;
      rbRestore.Checked := not frmMain.GetRetouchEraseMode;
    end;
    rfBright:
    begin
      rbErase.Checked := Mode = bmDodge;
      rbRestore.Checked := Mode = bmBurn;
    end;
    rfFocus:
    begin
      rbErase.Checked := Mode = bmSharpen;
      rbRestore.Checked := Mode = bmBlur;
    end;
    rfSaturation:
    begin
      rbErase.Checked := Mode = bmSaturate;
      rbRestore.Checked := Mode = bmDesaturate;
    end;
    rfProtect:
    begin
      rbErase.Checked := frmMain.GetRetouchProtectMode;
      rbRestore.Checked := not frmMain.GetRetouchProtectMode;
    end;
  end;
  // Rozmiar: wszystkie pędzle + gumka (nie wiaderko).
  lblBrushSize.Visible := FActiveFam in [rfHeal, rfEraser, rfPaint, rfClone, rfBright,
    rfFocus, rfSaturation, rfColorReplace, rfProtect, rfObjectRemove];
  tbrBrush.Visible := lblBrushSize.Visible;
  lblBrushVal.Visible := lblBrushSize.Visible;
  // Siła: krycie / intensywność dla wszystkich pędzli (nie gumka).
  lblStrength.Visible := FActiveFam in [rfHeal, rfPaint, rfClone, rfBright, rfFocus,
    rfSaturation, rfColorReplace];
  tbrStrength.Visible := lblStrength.Visible;
  lblStrengthVal.Visible := lblStrength.Visible;
  // Miekkosc krawedzi: wspolna dla szesciu pedzli (Usuwanie skaz samo
  // lagodzi brzeg)
  lblSoftness.Visible := FActiveFam in [rfPaint, rfClone, rfBright, rfFocus,
    rfSaturation, rfColorReplace];
  tbrSoftness.Visible := lblSoftness.Visible;
  lblSoftnessVal.Visible := lblSoftness.Visible;
  // Podpowiedz: klonowanie bez zrodla (Alt) nic nie zmienia, a usuwanie skaz
  // wymaga objecia calej skazy (takze zaczerwienienia wokol).
  // Kolor ze zdjecia prawym przyciskiem (fMain.PaintBoxMouseDown).
  lblHint.Visible := FActiveFam in [rfHeal, rfClone, rfObjectRemove, rfPaint,
    rfBucket, rfColorReplace];
  if FActiveFam = rfHeal then
    lblHint.Caption := T('Click or paint over the whole blemish')
  else if FActiveFam = rfClone then
    lblHint.Caption := T('Alt+click picks the source, dragging clones')
  else if FActiveFam = rfObjectRemove then
    lblHint.Caption := T('Left button paints, right erases, Enter removes')
  else if FActiveFam = rfColorReplace then
    lblHint.Caption := T('Right button picks a colour from the photo')
  else if FActiveFam in [rfPaint, rfBucket] then
    lblHint.Caption := T('Right button picks a colour from the photo, "Choose" opens the palette');
  // Tolerancja: wiaderko i pędzel zamiany koloru (zakres dopasowania koloru
  // pierwotnego). Różdżka ma własny pasek opcji w fMain.
  lblTolerance.Visible := (FActiveFam in [rfBucket, rfColorReplace]);
  tbrTolerance.Visible := lblTolerance.Visible;
  lblToleranceVal.Visible := lblTolerance.Visible;
  // Kolor do zamiany: tam, gdzie kolor ma znaczenie (malowanie, wiaderko,
  // zamiana koloru). Gumka/klon/jasność/ostrość malują
  // bezbarwnie. Przycisk "Wybierz..." tylko tam, gdzie kolor wybieramy z
  // palety - dla zamiany koloru pierwotny pochodzi WYŁĄCZNIE z obrazu
  // (zakraplacz), więc pierwszy wiersz jest tylko podglądem.
  lblColor.Visible := FActiveFam in [rfPaint, rfBucket, rfColorReplace];
  pboxColor.Visible := lblColor.Visible;
  btnColorChoose.Visible := lblColor.Visible and (FActiveFam <> rfColorReplace);
  // Kolor nowy: wyłącznie dla zamiany koloru (drugi wiersz - czym zastąpić).
  lblColor2.Visible := (FActiveFam = rfColorReplace);
  pboxColor2.Visible := lblColor2.Visible;
  btnColorChoose2.Visible := lblColor2.Visible;
  // Caption wiersza koloru zależny od rodziny: dla zamiany koloru pierwszy
  // wiersz pokazuje kolor pierwotny (do podmiany), w pozostałych "Fill color".
  if FActiveFam = rfColorReplace then
    lblColor.Caption := T('Colour to replace')
  else
    lblColor.Caption := T('Fill colour');
  lblColor2.Caption := T('Replacement colour');
  // Zachowanie modelunku cieni: tylko zamiana koloru. Odznaczone = pełna
  // podmiana na płaski kolor nowy, zaznaczone = ta sama barwa przeskalowana
  // luminancją oryginału (cienie/światła zostają w nowej barwie).
  // Wyczysc maske ochronna: pedzel maski ma usuwanie w tym samym panelu,
  // nie tylko w panelu Zaznaczenie
  btnClearProt.Visible := (FActiveFam = rfProtect);
  chkShowProt.Visible := btnClearProt.Visible;
  if btnClearProt.Visible then
  begin
    btnClearProt.Caption := T('Clear protection mask');
    chkShowProt.Caption := T('Show protection mask');
    UpdateProtControls;
  end;
  btnObjRemove.Visible := (FActiveFam = rfObjectRemove);
  btnObjClear.Visible := btnObjRemove.Visible;
  if btnObjRemove.Visible then
  begin
    btnObjRemove.Caption := T('Remove');
    btnObjClear.Caption := T('Clear');
    UpdateProtControls;
  end;
  chkRetainShading.Visible := (FActiveFam = rfColorReplace);
  if chkRetainShading.Visible then
  begin
    chkRetainShading.Caption := T('Retain shading');
    chkRetainShading.Checked := frmMain.GetReplaceRetainShading;
  end;
end;

procedure TToolsDlg.RefreshForeColor;
begin
  SyncSwatch;
end;

procedure TToolsDlg.SyncToleranceSlider(AValue: Integer);
begin
  // Sync z paska opcji różdżki; guard FUpdating zapobiega pętli
  // (OnChange suwaka -> SetRetouchTolerance -> ponowny wpis tutaj).
  if FUpdating then Exit;
  FUpdating := True;
  try
    tbrTolerance.Position := AValue;
    lblToleranceVal.Caption := IntToStr(AValue);
  finally
    FUpdating := False;
  end;
end;

procedure TToolsDlg.RefreshToleranceVisibility;
begin
  // Przebudowa widoczności suwaka tolerancji bez zmiany rodziny - wołane
  // z frmMain.SetSelectionShape, gdy kształtem zaznaczenia staje się różdżka.
  SyncFamily;
  LayoutDialog;
end;

procedure TToolsDlg.SyncSwatch;
begin
  if frmMain = nil then Exit;
  pboxColor.Brush.Color := frmMain.GetForeColor;
  pboxColor.Invalidate;
  pboxColor2.Brush.Color := frmMain.GetReplaceColor;
  pboxColor2.Invalidate;
end;

procedure TToolsDlg.LayoutDialog;
// Układ liczony z zawartości (wzorzec frmStereogramDlg.LayoutDialog): margines
// i odstępy z helperów fontowych (CtrlGap/RowGap/SectionGap), szerokości radio
// z pomiaru przetłumaczonego captionu. Zero sztywnych pikseli - okno rośnie
// z fontem 8-12pt i długimi tłumaczeniami. Kolejność wierszy zależy od tego,
// która rodzina jest aktywna (radio / suwaki pędzla / tolerancja). Szerokość
// kolumny ColW jest wspólna dla wszystkich rodzin: najdłuższy napis całego
// panelu (WidestCaption), więc panel nie skacze przy zmianie narzędzia.
var
  ColLeft, ColW, RowTop, WVal, I: Integer;
  Fam: TRetouchFamily;
begin
  ColLeft := CtrlGap * 3;
  RowTop := ColLeft;

  // Szerokość kolumny: wszystkie kontrolki, opcje wszystkich narzędzi
  // i wiersz koloru (próbka obok przycisku).
  ColW := WidestCaption([]);
  Self.Canvas.Font.Assign(rbErase.Font);
  for Fam := Low(TRetouchFamily) to High(TRetouchFamily) do
    for I := 0 to 1 do
      if cModePairs[Fam, I] <> '' then
        ColW := Max(ColW, Self.Canvas.TextWidth(T(cModePairs[Fam, I])) + 30);
  Self.Canvas.Font.Assign(lblColor.Font);
  ColW := Max(ColW, Max(Self.Canvas.TextWidth(T('Colour to replace')),
    Self.Canvas.TextWidth(T('Fill colour'))));
  Self.Canvas.Font.Assign(btnColorChoose.Font);
  FitButton(btnColorChoose);
  FitButton(btnColorChoose2);
  FitButton(btnClearProt);
  FitButton(btnObjRemove);
  FitButton(btnObjClear);
  ColW := Max(ColW, btnObjRemove.Width + CtrlGap + btnObjClear.Width);
  ColW := Max(ColW, pboxColor.Height + CtrlGap * 2 +
    Max(btnColorChoose.Width, btnColorChoose2.Width));

  // Wiersz 1: combo selektora rodziny.
  Self.Canvas.Font.Assign(cmbTool.Font);
  cmbTool.Left := ColLeft;
  cmbTool.Top := RowTop;
  cmbTool.Width := ColW;
  if cmbTool.Visible then
    RowTop := StackBelow(cmbTool, SectionGap);

  // Para opcji zależna od rodziny, jedna pod drugą: obok siebie długie
  // tłumaczenia rozpychały panel przy każdej zmianie narzędzia.
  if rbErase.Visible then
  begin
    Self.Canvas.Font.Assign(rbErase.Font);
    rbErase.Left := ColLeft;
    rbErase.Top := RowTop;
    rbErase.Width := ColW;
    rbRestore.Left := ColLeft;
    rbRestore.Width := ColW;
    // wysokosc z czcionki jak w Timelapse / Wydajnosci (TH + 4) - 17 px z .dfm
    // obcinalo przy 12 pt dol liter (g, y)
    rbErase.Height := Self.Canvas.TextHeight('Wg') + 4;
    rbRestore.Height := rbErase.Height;
    rbRestore.Top := StackBelow(rbErase, RowGap);
    RowTop := StackBelow(rbRestore, SectionGap);
  end;

  Self.Canvas.Font.Assign(lblBrushVal.Font);
  WVal := Self.Canvas.TextWidth('0000');   // pędzel do 1/10 boku zdjęcia

  // Podpowiedz pod wyborem narzedzia (i trybu), nad suwakami: rozwinieta lista
  // ja zakrywa, na dole panelu wygladala jak dalszy ciag listy. Lamana
  // w szerokosci kolumny; AutoSize dobiera wysokosc (szerokosc trzeba
  // ustawic, zanim wlaczy sie AutoSize).
  if lblHint.Visible then
  begin
    lblHint.AutoSize := False;
    lblHint.Left := ColLeft;
    lblHint.Top := RowTop;
    lblHint.Width := ColW;
    lblHint.AutoSize := True;
    RowTop := StackBelow(lblHint, SectionGap);
  end;

  // Rozmiar pędzla + siła: opis w osobnym wierszu, wartość OBOK suwaka.
  if lblBrushSize.Visible then
  begin
    lblBrushSize.Left := ColLeft;
    lblBrushSize.Top := RowTop;
    tbrBrush.Top := StackBelow(lblBrushSize, RowGap);
    tbrBrush.Left := ColLeft;
    tbrBrush.Width := ColW - CtrlGap - WVal;
    lblBrushVal.Top := tbrBrush.Top + (tbrBrush.Height - lblBrushVal.Height) div 2;
    lblBrushVal.Left := tbrBrush.Left + tbrBrush.Width + CtrlGap;

    lblStrength.Left := ColLeft;
    lblStrength.Top := StackBelow(tbrBrush, SectionGap);
    tbrStrength.Top := StackBelow(lblStrength, RowGap);
    tbrStrength.Left := ColLeft;
    tbrStrength.Width := ColW - CtrlGap - WVal;
    lblStrengthVal.Top := tbrStrength.Top + (tbrStrength.Height - lblStrengthVal.Height) div 2;
    lblStrengthVal.Left := tbrStrength.Left + tbrStrength.Width + CtrlGap;
    if lblSoftness.Visible then
    begin
      lblSoftness.Left := ColLeft;
      lblSoftness.Top := StackBelow(tbrStrength, SectionGap);
      tbrSoftness.Top := StackBelow(lblSoftness, RowGap);
      tbrSoftness.Left := ColLeft;
      tbrSoftness.Width := ColW - CtrlGap - WVal;
      lblSoftnessVal.Top := tbrSoftness.Top + (tbrSoftness.Height - lblSoftnessVal.Height) div 2;
      lblSoftnessVal.Left := tbrSoftness.Left + tbrSoftness.Width + CtrlGap;
      RowTop := StackBelow(tbrSoftness, SectionGap);
    end
    else
      RowTop := StackBelow(tbrStrength, SectionGap);
  end;

  // Pokaz i Wyczysc maske ochronna (pedzel maski): pod suwakiem rozmiaru -
  // siła jest wtedy ukryta, wiec nie pod jej (niewidocznym) miejscem.
  // Szerokosc pola z pomiaru napisu, jak chkRetainShading nizej.
  if btnClearProt.Visible then
  begin
    Self.Canvas.Font.Assign(chkShowProt.Font);
    chkShowProt.Width := SectionGap * 2 +
      Self.Canvas.TextWidth(chkShowProt.Caption) + CtrlGap;
    chkShowProt.Height := Self.Canvas.TextHeight(chkShowProt.Caption) + RowGap;
    chkShowProt.Left := ColLeft;
    chkShowProt.Top := StackBelow(tbrBrush, SectionGap);
    btnClearProt.Left := ColLeft;
    btnClearProt.Top := StackBelow(chkShowProt, RowGap);
  end;

  // Usuń i Wyczyść (usuwanie obiektów): obok siebie pod suwakiem rozmiaru
  if btnObjRemove.Visible then
  begin
    btnObjRemove.Left := ColLeft;
    btnObjRemove.Top := StackBelow(tbrBrush, SectionGap);
    btnObjClear.Left := btnObjRemove.Left + btnObjRemove.Width + CtrlGap;
    btnObjClear.Top := btnObjRemove.Top;
  end;

  // Suwak tolerancji (wiaderko / różdżka): opis i wartość analogicznie do strength.
  if lblTolerance.Visible then
  begin
    lblTolerance.Left := ColLeft;
    lblTolerance.Top := RowTop;
    tbrTolerance.Top := StackBelow(lblTolerance, RowGap);
    tbrTolerance.Left := ColLeft;
    tbrTolerance.Width := ColW - CtrlGap - WVal;
    lblToleranceVal.Top := tbrTolerance.Top + (tbrTolerance.Height - lblToleranceVal.Height) div 2;
    lblToleranceVal.Left := tbrTolerance.Left + tbrTolerance.Width + CtrlGap;
    RowTop := StackBelow(tbrTolerance, SectionGap);
  end;

  // Kolor rysowania: wiersz zawsze na końcu, pod ostatnim aktywnym blokiem.
  lblColor.Left := ColLeft;
  lblColor.Top := RowTop;
  pboxColor.Left := ColLeft;
  pboxColor.Top := StackBelow(lblColor, RowGap);
  pboxColor.Width := pboxColor.Height;
  btnColorChoose.Left := pboxColor.Left + pboxColor.Width + CtrlGap * 2;
  btnColorChoose.Top := pboxColor.Top + (pboxColor.Height - btnColorChoose.Height) div 2;

  // Kolor nowy (zamiana koloru): drugi wiersz pod pierwszym, widoczny tylko
  // dla rodziny rfColorReplace. Bazujemy na pboxColor (nie na btnColorChoose,
  // który przy rfColorReplace jest ukryty - kolor pierwotny tylko z zakraplacza).
  if lblColor2.Visible then
  begin
    lblColor2.Left := ColLeft;
    lblColor2.Top := StackBelow(pboxColor, SectionGap);
    pboxColor2.Left := ColLeft;
    pboxColor2.Top := StackBelow(lblColor2, RowGap);
    pboxColor2.Width := pboxColor2.Height;
    btnColorChoose2.Left := pboxColor2.Left + pboxColor2.Width + CtrlGap * 2;
    btnColorChoose2.Top := pboxColor2.Top + (pboxColor2.Height - btnColorChoose2.Height) div 2;
  end;

  // Checkbox zachowania cieni (tylko zamiana koloru). Szerokość z pomiaru
  // przetłumaczonego captionu + zapas na kółko, żeby długie tłumaczenia
  // (np. "Schattierungen beibehalten") nie były ucinane.
  if chkRetainShading.Visible then
  begin
    Self.Canvas.Font.Assign(chkRetainShading.Font);
    // VCL rysuje napis TCheckBox za kolumną z kółkiem (~2 wiersze tekstu) -
    // bez jej doliczenia koniec napisu wychodzi poza kontrolkę.
    chkRetainShading.Width := SectionGap * 2 +
      Self.Canvas.TextWidth(chkRetainShading.Caption) + CtrlGap;
    chkRetainShading.Height := Self.Canvas.TextHeight(chkRetainShading.Caption) + RowGap;
    chkRetainShading.Left := ColLeft;
    chkRetainShading.Top := StackBelow(pboxColor2, SectionGap);
  end;

  FitToContent(CtrlGap * 3, CtrlGap * 3);
  {$IFDEF DEBUG}
  CheckFormLayout(Self, FamilyName);
  {$ENDIF}
end;

procedure TToolsDlg.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  Action := caHide;
  frmMain.ActivateTool(tkSelection);
end;

procedure TToolsDlg.Activate;
begin
  inherited;
  if (frmMain <> nil) and not FUpdating then
    ApplyFamily;
end;

procedure TToolsDlg.FormShow(Sender: TObject);
var
  Fam: TRetouchFamily;
begin
  if frmMain = nil then Exit;
  if not FStrengthInited then
  begin
    for Fam := Low(TRetouchFamily) to High(TRetouchFamily) do
      FStrengthByFam[Fam] := 100;
    FStrengthByFam[rfBright] := 10;
    FStrengthByFam[rfSaturation] := 25;   // +25% nasycenia na pociagniecie
    FStrengthInited := True;
  end;
  FUpdating := True;
  try
    FillTools;
    tbrBrush.Max := frmMain.RetouchBrushMax;
    tbrBrush.Position := frmMain.GetRetouchBrushSize;
    lblBrushVal.Caption := IntToStr(tbrBrush.Position);
    tbrStrength.Position := FStrengthByFam[FActiveFam];
    lblStrengthVal.Caption := IntToStr(tbrStrength.Position);
    tbrSoftness.Position := frmMain.GetRetouchSoftness;
    lblSoftnessVal.Caption := IntToStr(tbrSoftness.Position);
    tbrTolerance.Position := frmMain.GetRetouchTolerance;
    lblToleranceVal.Caption := IntToStr(tbrTolerance.Position);
    SyncSwatch;
  finally
    FUpdating := False;
  end;
  ApplyFamily;
end;

procedure TToolsDlg.cmbToolChange(Sender: TObject);
begin
  if FUpdating then Exit;
  if cmbTool.ItemIndex < 0 then Exit;
  FActiveFam := TRetouchFamily(cmbTool.ItemIndex);
  ApplyFamily;
end;

procedure TToolsDlg.ApplyFamily;
begin
  case FActiveFam of
    rfEraser: frmMain.ActivateTool(tkEraser);
    rfBucket: frmMain.ActivateTool(tkBucket);
    rfProtect: frmMain.ActivateTool(tkProtect);
    rfObjectRemove: frmMain.ActivateTool(tkObjectRemove);
  else
    // rfPaint, rfClone, rfBright, rfFocus, rfColorReplace -> pędzel; tryb
    // ustawiany jawnie.
    frmMain.ActivateTool(tkBrush);
    case FActiveFam of
      rfPaint: frmMain.SetRetouchBrushMode(bmPaint);
      rfClone: frmMain.SetRetouchBrushMode(bmClone);
      rfHeal: frmMain.SetRetouchBrushMode(bmHeal);
      rfBright:
        if not (frmMain.GetRetouchBrushMode in [bmDodge, bmBurn]) then
          frmMain.SetRetouchBrushMode(bmDodge);
      rfFocus:
        if not (frmMain.GetRetouchBrushMode in [bmSharpen, bmBlur]) then
          frmMain.SetRetouchBrushMode(bmSharpen);
      rfSaturation:
        if not (frmMain.GetRetouchBrushMode in [bmSaturate, bmDesaturate]) then
          frmMain.SetRetouchBrushMode(bmSaturate);
      rfColorReplace:
        frmMain.SetRetouchBrushMode(bmColorReplace);
    end;
  end;
  // Przełączenie rodziny przywraca jej zapamiętaną siłę (jasność startuje
  // z domyślnych 10, reszta z 100) i synchronizuje global frmMain.
  tbrStrength.Position := FStrengthByFam[FActiveFam];
  frmMain.SetRetouchStrength(FStrengthByFam[FActiveFam]);
  SyncFamily;
  LayoutDialog;
end;

procedure TToolsDlg.rbModeClick(Sender: TObject);
begin
  if FUpdating then Exit;
  case FActiveFam of
    rfEraser:
      frmMain.SetRetouchEraseMode(rbErase.Checked);
    rfHeal:
      frmMain.HealSpotMode := rbErase.Checked;
    rfBright:
      if rbErase.Checked then
        frmMain.SetRetouchBrushMode(bmDodge)
      else
        frmMain.SetRetouchBrushMode(bmBurn);
    rfFocus:
      if rbErase.Checked then
        frmMain.SetRetouchBrushMode(bmSharpen)
      else
        frmMain.SetRetouchBrushMode(bmBlur);
    rfSaturation:
      if rbErase.Checked then
        frmMain.SetRetouchBrushMode(bmSaturate)
      else
        frmMain.SetRetouchBrushMode(bmDesaturate);
    rfProtect:
      frmMain.SetRetouchProtectMode(rbErase.Checked);
  end;
end;

procedure TToolsDlg.SyncBrushRange;
var
  M: Integer;
  OldUpdating: Boolean;
begin
  if frmMain = nil then Exit;
  M := frmMain.RetouchBrushMax;
  if tbrBrush.Max = M then Exit;
  // mniejszy obraz: pedzel nie wiekszy niz nowa granica
  frmMain.SetRetouchBrushSize(frmMain.GetRetouchBrushSize);
  OldUpdating := FUpdating;
  FUpdating := True;
  try
    tbrBrush.Max := M;
    tbrBrush.Position := frmMain.GetRetouchBrushSize;
    lblBrushVal.Caption := IntToStr(tbrBrush.Position);
  finally
    FUpdating := OldUpdating;
  end;
end;

procedure TToolsDlg.tbrBrushChange(Sender: TObject);
begin
  if FUpdating then Exit;
  lblBrushVal.Caption := IntToStr(tbrBrush.Position);
  frmMain.SetRetouchBrushSize(tbrBrush.Position);
end;

procedure TToolsDlg.tbrStrengthChange(Sender: TObject);
begin
  if FUpdating then Exit;
  lblStrengthVal.Caption := IntToStr(tbrStrength.Position);
  FStrengthByFam[FActiveFam] := tbrStrength.Position;
  frmMain.SetRetouchStrength(tbrStrength.Position);
end;

procedure TToolsDlg.tbrSoftnessChange(Sender: TObject);
begin
  if FUpdating then Exit;
  lblSoftnessVal.Caption := IntToStr(tbrSoftness.Position);
  frmMain.SetRetouchSoftness(tbrSoftness.Position);
end;

procedure TToolsDlg.tbrToleranceChange(Sender: TObject);
begin
  if FUpdating then Exit;
  lblToleranceVal.Caption := IntToStr(tbrTolerance.Position);
  frmMain.SetRetouchTolerance(tbrTolerance.Position);
end;

procedure TToolsDlg.btnColorChooseClick(Sender: TObject);
var
  Col: TColor;
begin
  if frmMain = nil then Exit;
  Col := frmMain.GetForeColor;
  if PickColor(Col) then
  begin
    frmMain.SetForeColor(Col);
    SyncSwatch;
  end;
end;

procedure TToolsDlg.btnColorChoose2Click(Sender: TObject);
var
  Col: TColor;
begin
  if frmMain = nil then Exit;
  Col := frmMain.GetReplaceColor;
  if PickColor(Col) then
  begin
    frmMain.SetReplaceColor(Col);
    SyncSwatch;
  end;
end;

procedure TToolsDlg.chkRetainShadingClick(Sender: TObject);
begin
  if frmMain = nil then Exit;
  if FUpdating then Exit;
  frmMain.SetReplaceRetainShading(chkRetainShading.Checked);
end;

procedure TToolsDlg.btnClearProtClick(Sender: TObject);
begin
  if frmMain = nil then Exit;
  if FUpdating then Exit;
  frmMain.mnuProtClearClick(Self);   // to samo co w panelu Zaznaczenie
  UpdateProtControls;
end;

procedure TToolsDlg.chkShowProtClick(Sender: TObject);
begin
  if frmMain = nil then Exit;
  if FUpdating then Exit;
  // to samo pole co w panelu Zaznaczenie; kolejne pociagniecie pedzla maski
  // wlacza podglad z powrotem (TProtectTool.CommitStroke)
  if chkShowProt.Checked <> frmMain.ProtMaskShown then
    frmMain.mnuProtShowClick(Self);
end;

procedure TToolsDlg.btnObjRemoveClick(Sender: TObject);
begin
  if frmMain <> nil then frmMain.RunObjectRemoval;
end;

procedure TToolsDlg.btnObjClearClick(Sender: TObject);
begin
  if frmMain <> nil then frmMain.ClearObjMask;
end;

procedure TToolsDlg.UpdateProtControls;
var
  OldUpdating: Boolean;
begin
  if frmMain = nil then Exit;
  if btnObjRemove.Visible then
  begin
    btnObjRemove.Enabled := frmMain.ObjMaskPainted;
    btnObjClear.Enabled := btnObjRemove.Enabled;
  end;
  if not btnClearProt.Visible then Exit;
  OldUpdating := FUpdating;
  FUpdating := True;   // Checked bez wolania chkShowProtClick
  try
    btnClearProt.Enabled := frmMain.ProtMaskCovered;
    chkShowProt.Enabled := frmMain.ProtMaskCovered;
    chkShowProt.Checked := frmMain.ProtMaskShown;
  finally
    FUpdating := OldUpdating;
  end;
end;

procedure TToolsDlg.RefitButtons;
begin
  inherited;
  FitButton(btnColorChoose);
  FitButton(btnColorChoose2);
  FitButton(btnClearProt);
  FitButton(btnObjRemove);
  FitButton(btnObjClear);
end;

end.