unit frmShortcutsDlg;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.Math,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, uI18n, uTitleBar;

type
  TShortcutItem = record
    Key: string;
    Cmd: string;
  end;

  TShortcutSection = record
    Title: string;
    Items: array of TShortcutItem;
  end;

  TfrmShortcutsDlg = class(TFotoForm)
    btnOK: TButton;
    procedure FormCreate(Sender: TObject);
    procedure btnOKClick(Sender: TObject);
  private
    FSections: array of TShortcutSection;
    procedure LoadData;
    procedure BuildLayout;
  public
  end;

implementation

{$R *.dfm}

// '##Xxx' = nowa sekcja (wytluszczony naglowek wpiety w krawedz ramki),
// kolejne pary = skrot, polecenie. Skroty zgodne z realnym MainMenu
// (w tym porcie Dopasuj do okna to Ctrl+0, nie Ctrl+O).
// Dane w bazie EN (klucze i18n); T() w LoadData podmienia na aktywny jezyk.
const
  DATA: array[0..58] of string = (
    '##File',
    'Ctrl+O', 'Open...',
    'PgDn', 'Next photo',
    'PgUp', 'Previous photo',
    'Ctrl+S', 'Save as...',
    'Ctrl+W', 'Close',
    'Ctrl+Q', 'Quit',
    '##View',
    'Ctrl+P', 'Zoom in',
    'Ctrl+M', 'Zoom out',
    'Ctrl+0', 'Fit to window',
    'Ctrl+1', '100%',
    'Space + LMB', 'Move image',
    'or MMB', '',
    '##Edit',
    'Ctrl+Z', 'Undo',
    'Ctrl+Y', 'Redo',
    'Ctrl+F', 'Repeat',
    'Ctrl+C', 'Copy',
    'Ctrl+V', 'Paste',
    '##Image',
    'Ctrl+Shift+R', 'Selection size...',
    'C', 'Crop to selection',
    'Del', 'Erase selection',
    'Ctrl+Shift+I', 'Invert selection',
    '##Tools',
    'W', 'Launcher',
    'R', 'Retouch',
    'Shift + mouse wheel', 'Brush size:',
    'Z', 'Selection',
    'I', 'Colour under the cursor (hold)',
    'P', 'Previous state (hold)');

procedure TfrmShortcutsDlg.LoadData;
var
  I: Integer;
begin
  SetLength(FSections, 0);
  I := 0;
  while I <= High(DATA) do
  begin
    if Copy(DATA[I], 1, 2) = '##' then
    begin
      SetLength(FSections, Length(FSections) + 1);
      FSections[High(FSections)].Title := T(Copy(DATA[I], 3, MaxInt));
    end
    else
    begin
      with FSections[High(FSections)] do
      begin
        SetLength(Items, Length(Items) + 1);
        Items[High(Items)].Key := T(DATA[I]);
        Items[High(Items)].Cmd := StripLabelColon(T(DATA[I + 1]));
      end;
      Inc(I);
    end;
    Inc(I);
  end;
end;

// Okno jest budowane dynamicznie i dopasowane do tresci - niczego nie
// trzeba przewijac, nic nie mozna zaznaczyc (same TLabel). Kazda sekcja
// to TGroupBox: ramka z wytluszczona nazwa wpieta w gorna krawedz,
// jak w Hollywood. Odstepy z czcionki (CtrlGap/RowGap/SectionGap), rozmiar
// okna z FitToContent, przycisk z AlignButtonsRight - nic na sztywno
// (sekcja layoutu w AGENTS.md).
procedure TfrmShortcutsDlg.BuildLayout;
var
  Bmp: TBitmap;
  MaxKeyW, MaxCmdW, MaxTitleW, GrpW, GrpH: Integer;
  SecTop, RowH, HeadH, I, J, Y: Integer;
  Margin, Gap, PadX, ColGap, PadBottom: Integer;
  Heights: array of Integer;
  Total, Sum, Best, Split, Bottom, ColLeft: Integer;
  Grp: TGroupBox;
  Lbl: TLabel;
begin
  Margin := CtrlGap * 3;          // od krawedzi okna do grup
  Gap := SectionGap div 2;        // odstep pionowy miedzy grupami
  PadX := CtrlGap * 3;            // wewnetrzny margines poziomy grup
  ColGap := SectionGap;           // odstep miedzy kolumna skrotu a poleceniem
  PadBottom := RowGap * 2;        // od ostatniego wiersza do dolu ramki
  Bmp := TBitmap.Create;
  try
    Bmp.Canvas.Font := Self.Font;
    RowH := Bmp.Canvas.TextHeight('Wg') + RowGap;
    // tytul grupy (pogrubiony) wpiety w gorna krawedz ramki; pierwszy
    // wiersz pod nim z odstepem
    Bmp.Canvas.Font.Style := [fsBold];
    HeadH := Bmp.Canvas.TextHeight('Wg') + RowGap;
    Bmp.Canvas.Font.Style := [];
    MaxKeyW := 0; MaxCmdW := 0; MaxTitleW := 0;
    for I := 0 to High(FSections) do
    begin
      Bmp.Canvas.Font.Style := [fsBold];
      MaxTitleW := Max(MaxTitleW, Bmp.Canvas.TextWidth(FSections[I].Title));
      Bmp.Canvas.Font.Style := [];
      for J := 0 to High(FSections[I].Items) do
      begin
        MaxKeyW := Max(MaxKeyW, Bmp.Canvas.TextWidth(FSections[I].Items[J].Key));
        MaxCmdW := Max(MaxCmdW, Bmp.Canvas.TextWidth(FSections[I].Items[J].Cmd));
      end;
    end;
    GrpW := Max(2 * PadX + MaxKeyW + ColGap + MaxCmdW,
      2 * PadX + MaxTitleW);

    // Dwie kolumny (2026-12-06, jedna byla za wysoka): sekcje w kolejnosci,
    // podzial w miejscu, ktore daje najmniejsza roznice wysokosci kolumn.
    SetLength(Heights, Length(FSections));
    Total := 0;
    for I := 0 to High(FSections) do
    begin
      Heights[I] := HeadH + Length(FSections[I].Items) * RowH + PadBottom;
      Inc(Total, Heights[I] + Gap);
    end;
    Split := Length(FSections);
    Best := MaxInt;
    Sum := 0;
    for I := 0 to High(FSections) - 1 do
    begin
      Inc(Sum, Heights[I] + Gap);
      if Max(Sum, Total - Sum) < Best then
      begin
        Best := Max(Sum, Total - Sum);
        Split := I + 1;
      end;
    end;

    SecTop := Margin;
    Bottom := Margin;
    ColLeft := Margin;
    for I := 0 to High(FSections) do
    begin
      if I = Split then
      begin
        SecTop := Margin;
        ColLeft := Margin + GrpW + SectionGap;
      end;
      GrpH := Heights[I];
      Grp := TGroupBox.Create(Self);
      Grp.Parent := Self;
      Grp.Left := ColLeft;
      Grp.Top := SecTop;
      Grp.Width := GrpW;
      Grp.Height := GrpH;
      Grp.Caption := FSections[I].Title;
      Grp.Font.Style := [fsBold];       // wytluszczona nazwa sekcji
      Y := HeadH;
      for J := 0 to High(FSections[I].Items) do
      begin
        Lbl := TLabel.Create(Grp);
        Lbl.Parent := Grp;
        Lbl.Font.Style := [];
        Lbl.Left := PadX;
        Lbl.Top := Y;
        Lbl.Caption := FSections[I].Items[J].Key;
        Lbl.AutoSize := True;
        Lbl := TLabel.Create(Grp);
        Lbl.Parent := Grp;
        Lbl.Font.Style := [];
        Lbl.Left := PadX + MaxKeyW + ColGap;
        Lbl.Top := Y;
        Lbl.Caption := FSections[I].Items[J].Cmd;
        Lbl.AutoSize := True;
        Inc(Y, RowH);
      end;
      SecTop := SecTop + GrpH + Gap;
      Bottom := Max(Bottom, SecTop - Gap);
    end;
  finally
    Bmp.Free;
  end;

  FitButton(btnOK);   // po TranslateForm dopasuje go jeszcze FitSingleButton
  btnOK.Left := Margin;
  btnOK.Top := Bottom + SectionGap;
  FitToContent(Margin, Margin);
  AlignButtonsRight([btnOK], Margin);
end;

procedure TfrmShortcutsDlg.FormCreate(Sender: TObject);
begin
  LoadData;
  BuildLayout;
end;

procedure TfrmShortcutsDlg.btnOKClick(Sender: TObject);
begin
  Close;
end;

end.
