unit frmRecoverDlg;

// Odzyskiwanie z uszkodzonych plikow (2026-12-26): co da sie uratowac z pliku,
// ktory jest uszkodzony albo sie nie otwiera. Okno mowi zwyklym zdaniem, co
// znalazlo, i pokazuje to na obrazku; zapis to oryginalne bajty z pliku.
// Folder: zapisuje sie tylko obraz tego samego zdjecia, i tylko z plikow
// uszkodzonych albo nie do otwarcia; na liscie sa wszystkie znalezione obrazy.
// Okladek plyt i obrazow niepewnych program
// sam nie zapisuje - sa na liscie, mozna je obejrzec i zapisac recznie. RAW,
// ktorego Windows nie umie otworzyc (nieznany aparat, brak rozszerzenia),
// a wyglada na caly: zapis po jednym pytaniu dla calego folderu.
// Szukanie: uPreviewRecovery. Okno tworzone w kodzie (wzorzec frmPhotoPrintDlg).

interface

uses
  Winapi.Windows, System.SysUtils, System.Types, System.Classes, System.Math,
  System.UITypes, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Dialogs, Vcl.FileCtrl, Vcl.Imaging.jpeg,
  uI18n, uTitleBar, uImageIO, uPreviewRecovery;

type
  // stan pliku: caly, uszkodzone zdjecie JPEG, nie do otwarcia, brak kodeka,
  // RAW z aparatu, ktorego kodek Windows nie zna (nie wiadomo, czy caly)
  TFileHealth = (fhWhole, fhDamagedPhoto, fhUnreadable, fhNoCodec, fhNotSupported);

  // wiersz listy w trybie folderu: plik i numer obrazu znalezionego w nim;
  // Path pusty - naglowek grupy
  TRecoverRow = record
    Path: string;
    Item: Integer;
  end;

  TRecoverForm = class(TFotoForm)
    btnFile: TButton;
    btnFolder: TButton;
    lblMsg: TLabel;
    lblFound: TLabel;
    lstFound: TListBox;
    pboxPreview: TPaintBox;
    btnSave: TButton;
    btnOpen: TButton;
    btnFill: TButton;
    btnClose: TButton;
  private
    FItems: TRecoveredPreviews;  // znalezione w FPath
    FCurrent: Integer;           // wybrany w FItems, -1 - zaden
    FPath: string;
    FFillPath: string;           // plik, dla ktorego policzono FCanFill
    FCanFill: Boolean;           // brakujaca czesc zdjecia da sie uzupelnic
    FRows: TArray<TRecoverRow>;  // tryb folderu: wiersze listy
    FFolderMode: Boolean;
    FView: TBitmap;              // wybrany obraz, dopasowany do podgladu
    FRunning, FAbort: Boolean;
    procedure FileClick(Sender: TObject);
    procedure FolderClick(Sender: TObject);
    procedure ListClick(Sender: TObject);
    procedure SaveClick(Sender: TObject);
    procedure OpenClick(Sender: TObject);
    procedure FillClick(Sender: TObject);
    procedure CheckFill;
    procedure CloseClick(Sender: TObject);
    procedure FormCloseQueryHandler(Sender: TObject; var CanClose: Boolean);
    procedure PreviewPaint(Sender: TObject);
    procedure ShowMsg(const AText: string);
    procedure ShowSaved(const APath: string);
    procedure AddRow(const AText: string; AIndex: Integer = -1);
    procedure SelectItem(AIndex: Integer);
    procedure ExamineFile(const APath: string);
    procedure RunFolder(const ASrcDir, ADstDir: string);
  public
    constructor Create(AOwner: TComponent); reintroduce;
    destructor Destroy; override;
    procedure AfterConstruction; override;
    procedure RefitButtons; override;
  end;

// True: "Otworz w programie", obraz w AItem, albo "Uzupelnij brakujaca czesc":
// AFillPath to uszkodzony plik (inaczej pusty). APath: plik sprawdzany od razu.
function ShowRecoverDlg(out AItem: TRecoveredPreview; out AFillPath: string;
  const APath: string = ''): Boolean;
// Komunikat przy zwyklym otwieraniu pliku. AOpened: czy plik sie otworzyl
// (uszkodzony JPEG tez sie otwiera, z szarym dolem). AText pusty: nie ma o czym
// mowic. True: w pliku jest obraz do odzyskania. ASureDamaged: uszkodzenie juz
// stwierdzone po pikselach (FillDamagedPhoto), choc plik ma znacznik konca.
function RecoveryNotice(const APath: string; AOpened: Boolean;
  out AText: string; ASureDamaged: Boolean = False): Boolean;
// Uszkodzone zdjecie JPEG z brakujaca czescia uzupelniona obrazem z wnetrza pliku
// (uPreviewFill). AFilled: caly obraz, jak po zwyklym otwarciu; AMask: pf8bit,
// 255 w uzupelnionej czesci. False: nie da sie, oba nil. AGrayCorner: zdjecie ma
// szary rog, wiec moze byc uszkodzone w srodku, choc plik ma znacznik konca.
function FillDamagedPhoto(const APath: string; AUseICM, AGrayCorner: Boolean;
  out AFilled, AMask: TBitmap): Boolean;
// Tryb wiersza polecen do prob: 0 - uzupelnione, 1 - nie da sie, 2 - blad.
function CmdLineFill(const ASrc, ADst: string): Integer;
// Obraz pf24bit z AItem, juz obrocony. AMaxSide > 0: wystarczy mniejszy, byle
// dluzszy bok mial co najmniej tyle.
function RecoveredToBitmap(const AItem: TRecoveredPreview;
  AMaxSide: Integer = 0): TBitmap;

implementation

uses
  uPreviewFill,
  fMain;   // FotoMessageDlg

const
  cPreviewW = 400;
  cPreviewH = 400;
  // zdjecia; formaty retro, Photo CD i SVG nie maja w srodku podgladow JPEG
  cPhotoExts = '.jpg.jpeg.jpe.jfif.tif.tiff.png.webp.heic.heif.avif.jxl.bmp.gif.';

function ItemSize(const AItem: TRecoveredPreview): string;
begin
  if AItem.ExifOrientation >= 5 then
    Result := Format('%d × %d', [AItem.Height, AItem.Width])
  else
    Result := Format('%d × %d', [AItem.Width, AItem.Height]);
end;

function IsThumbnail(const AItem: TRecoveredPreview): Boolean;
begin
  Result := Max(AItem.Width, AItem.Height) <= cThumbSide;
end;

function ItemName(const AItem: TRecoveredPreview): string;
begin
  case AItem.Origin of
    poCover: Result := T('Album cover');
    poUnsure: Result := T('Other image');
  else
    if AItem.Partial then
      Result := T('Incomplete thumbnail')
    else if IsThumbnail(AItem) then
      Result := T('Thumbnail')
    else
      Result := T('Smaller photo');
  end;
end;

function ItemSentence(const AItem: TRecoveredPreview): string;
begin
  case AItem.Origin of
    poCover:
      Result := T('No photo found. There is only an album cover from an MP3 file: %s.');
    poUnsure:
      Result := T('An image that may not belong to this photo was found: %s.');
  else
    if AItem.Partial then
      Result := T('Part of the thumbnail of the photo was found: %s.')
    else if IsThumbnail(AItem) then
      Result := T('A complete thumbnail of the photo was found: %s.')
    else
      Result := T('The complete photo was found in a smaller size: %s.');
  end;
  Result := Format(Result, [ItemSize(AItem)]);
end;

function IsPhotoFile(const APath: string): Boolean;
var
  E: string;
begin
  E := LowerCase(ExtractFileExt(APath));
  Result := IsRawFile(APath) or
    ((Length(E) > 1) and (Pos(E + '.', cPhotoExts) > 0));
end;

// JPEG: wedlug budowy pliku, bo GDI+ otwiera uszkodzone bez bledu. Inne formaty:
// proba otwarcia. AReason: komunikat o braku kodeka albo o nieobslugiwanym pliku.
// Uszkodzony RAW ze znanego aparatu: kodek podaje rozmiar zdjecia, a zawodzi na
// danych. RAW z nieznanego aparatu: zawodzi od razu, choc plik wyglada na caly.
function CheckFile(const APath: string; out AReason: string): TFileHealth;

  function LooksWhole: Boolean;
  var
    Info: TPreviewScanInfo;
  begin
    RecoverPreviews(APath, Info, False);
    Result := Info.RawHeader and not Info.CutOff and not Info.PartialRead;
  end;

var
  W, H: Integer;
begin
  AReason := '';
  case CheckJpegFile(APath) of
    jstWhole: Exit(fhWhole);
    jstTruncated, jstForeign: Exit(fhDamagedPhoto);
  end;
  try
    LoadImageFile(APath, False).Free;
    Result := fhWhole;
  except
    on E: Exception do
    begin
      Result := fhUnreadable;
      if IsRawFile(APath) and not LooksWhole then Exit;
      if E is ENoCodec then
        Result := fhNoCodec
      else if IsRawFile(APath) and not ReadImageSize(APath, W, H) then
        Result := fhNotSupported
      else
        Exit;
      AReason := E.Message;
    end;
  end;
end;

// Wolna nazwa w folderze ADir: <plik>_odzyskane.jpg, potem _2, _3...
function FreeName(const ADir, ASource: string): string;
var
  Base: string;
  N: Integer;
begin
  Base := IncludeTrailingPathDelimiter(ADir) +
    ChangeFileExt(ExtractFileName(ASource), '') + '_' + T('recovered');
  Result := Base + '.jpg';
  N := 2;
  while FileExists(Result) do
  begin
    Result := Base + '_' + IntToStr(N) + '.jpg';
    Inc(N);
  end;
end;

procedure SaveRaw(const AItem: TRecoveredPreview; const APath: string);
var
  FS: TFileStream;
begin
  FS := TFileStream.Create(APath, fmCreate);
  try
    FS.WriteBuffer(AItem.RawBytes[0], Length(AItem.RawBytes));
  finally
    FS.Free;
  end;
end;

function RecoveredToBitmap(const AItem: TRecoveredPreview; AMaxSide: Integer): TBitmap;
var
  Mem: TBytesStream;
  Jpg: TJPEGImage;
  Turned: TBitmap;
  Side: Integer;
begin
  Result := nil;
  Mem := nil;
  Jpg := nil;
  try
    try
      Mem := TBytesStream.Create(AItem.RawBytes);
      Jpg := TJPEGImage.Create;
      Jpg.LoadFromStream(Mem);
      Jpg.Performance := jpBestQuality;
      Side := Max(AItem.Width, AItem.Height);
      if AMaxSide > 0 then
      begin
        if Side div 8 >= AMaxSide then
          Jpg.Scale := jsEighth
        else if Side div 4 >= AMaxSide then
          Jpg.Scale := jsQuarter
        else if Side div 2 >= AMaxSide then
          Jpg.Scale := jsHalf;
      end;
      Jpg.DIBNeeded;
      Result := TBitmap.Create;
      Result.PixelFormat := pf24bit;
      Result.SetSize(Jpg.Width, Jpg.Height);
      Result.Canvas.Draw(0, 0, Jpg);
      if AItem.ExifOrientation in [2..8] then
      begin
        Turned := OrientBitmap(Result, AItem.ExifOrientation);
        Result.Free;
        Result := Turned;
      end;
    except
      FreeAndNil(Result);
      raise;
    end;
  finally
    Jpg.Free;
    Mem.Free;
  end;
end;

function NewLabel(AOwner: TWinControl; const ACaption: string): TLabel;
begin
  Result := TLabel.Create(AOwner);
  Result.Parent := AOwner;
  Result.StyleElements := [seClient, seBorder];
  Result.Caption := ACaption;
end;

function NewButton(AOwner: TWinControl; const ACaption: string;
  AEvent: TNotifyEvent): TButton;
begin
  Result := TButton.Create(AOwner);
  Result.Parent := AOwner;
  Result.Caption := ACaption;
  Result.OnClick := AEvent;
end;

{ TRecoverForm }

constructor TRecoverForm.Create(AOwner: TComponent);
begin
  inherited CreateNew(AOwner);
  Caption := T('Recovery from damaged files');
  DoubleBuffered := True;
  BorderStyle := bsDialog;
  BorderIcons := [biSystemMenu];
  Position := poScreenCenter;
  OnCloseQuery := FormCloseQueryHandler;
  FCurrent := -1;
  FView := TBitmap.Create;

  btnFile := NewButton(Self, T('Choose file...'), FileClick);
  btnFolder := NewButton(Self, T('Choose folder...'), FolderClick);
  lblMsg := NewLabel(Self, T('Finds what is left of a photo in a damaged file') + '.');
  lblMsg.ShowAccelChar := False;
  lblFound := NewLabel(Self, T('Found:'));
  lstFound := TListBox.Create(Self);
  lstFound.Parent := Self;
  lstFound.OnClick := ListClick;
  lblFound.FocusControl := lstFound;
  pboxPreview := TPaintBox.Create(Self);
  pboxPreview.Parent := Self;
  pboxPreview.OnPaint := PreviewPaint;
  btnSave := NewButton(Self, T('Save...'), SaveClick);
  btnSave.Enabled := False;
  btnOpen := NewButton(Self, T('Open in the program'), OpenClick);
  btnOpen.Enabled := False;
  btnFill := NewButton(Self, T('Fill in missing part'), FillClick);
  btnFill.Enabled := False;
  btnClose := NewButton(Self, T('Close'), CloseClick);
  btnClose.Cancel := True;
end;

destructor TRecoverForm.Destroy;
begin
  FView.Free;
  inherited;
end;

procedure TRecoverForm.AfterConstruction;
begin
  inherited;
  RefitButtons;
end;

procedure TRecoverForm.ShowMsg(const AText: string);
begin
  lblMsg.Caption := AText;
  lblMsg.Update;
end;

// Sciezka w osobnym wierszu, skrocona w srodku, gdy sie nie miesci
procedure TRecoverForm.ShowSaved(const APath: string);
begin
  Canvas.Font.Assign(Font);
  ShowMsg(T('Saved:') + sLineBreak + MinimizeName(APath, Canvas, lblMsg.Width));
end;

// Wiersz listy; dluzszy niz lista mozna przewinac w bok.
// AIndex: miejsce na liscie, -1 - na koncu.
procedure TRecoverForm.AddRow(const AText: string; AIndex: Integer);
begin
  Canvas.Font.Assign(Font);
  if AIndex < 0 then
    AIndex := lstFound.Items.Count;
  lstFound.Items.Insert(AIndex, AText);
  lstFound.ScrollWidth := Max(lstFound.ScrollWidth,
    Canvas.TextWidth(AText) + CtrlGap * 2);
end;

procedure TRecoverForm.SelectItem(AIndex: Integer);
var
  Bmp: TBitmap;
  Scale: Double;
begin
  FCurrent := -1;
  FView.SetSize(0, 0);
  if (AIndex >= 0) and (AIndex <= High(FItems)) then
  try
    Bmp := RecoveredToBitmap(FItems[AIndex], Max(pboxPreview.Width, pboxPreview.Height));
    try
      // miniatura w swoim rozmiarze, bez powiekszania
      Scale := Min(1.0, Min(pboxPreview.Width / Bmp.Width,
        pboxPreview.Height / Bmp.Height));
      FView.PixelFormat := pf24bit;
      FView.SetSize(Max(1, Round(Bmp.Width * Scale)), Max(1, Round(Bmp.Height * Scale)));
      SetStretchBltMode(FView.Canvas.Handle, HALFTONE);
      SetBrushOrgEx(FView.Canvas.Handle, 0, 0, nil);
      FView.Canvas.StretchDraw(Rect(0, 0, FView.Width, FView.Height), Bmp);
    finally
      Bmp.Free;
    end;
    FCurrent := AIndex;
  except
    on E: Exception do
    begin
      FView.SetSize(0, 0);
      ShowMsg(E.Message);
    end;
  end;
  btnSave.Enabled := FCurrent >= 0;
  btnOpen.Enabled := FCurrent >= 0;
  btnFill.Enabled := FCanFill and (FCurrent >= 0);
  pboxPreview.Invalidate;
end;

// Czy zdjecie z FPath da sie uzupelnic; raz dla pliku, bo wymaga jego otwarcia
procedure TRecoverForm.CheckFill;
var
  Filled, Mask: TBitmap;
begin
  if FFillPath = FPath then Exit;
  FFillPath := FPath;
  FCanFill := (Length(FItems) > 0) and
    FillDamagedPhoto(FPath, False, True, Filled, Mask);
  if FCanFill then
  begin
    Filled.Free;
    Mask.Free;
  end;
end;

procedure TRecoverForm.PreviewPaint(Sender: TObject);
var
  C: TCanvas;
  X, Y: Integer;
begin
  C := pboxPreview.Canvas;
  X := (pboxPreview.Width - FView.Width) div 2;
  Y := (pboxPreview.Height - FView.Height) div 2;
  if FView.Width > 0 then
  begin
    C.Draw(X, Y, FView);
    ExcludeClipRect(C.Handle, X, Y, X + FView.Width, Y + FView.Height);
  end;
  C.Brush.Color := ThemeFace;
  C.FillRect(pboxPreview.ClientRect);
end;

procedure TRecoverForm.FileClick(Sender: TObject);
var
  Dlg: TOpenDialog;
begin
  Dlg := TOpenDialog.Create(Self);
  try
    // uszkodzony albo odzyskany plik miewa obce rozszerzenie lub zadnego
    Dlg.Filter := T('All files') + ' (*.*)|*.*|' + GetImageFilter;
    Dlg.Options := [ofFileMustExist, ofHideReadOnly, ofEnableSizing];
    if Dlg.Execute then
      ExamineFile(Dlg.FileName);
  finally
    Dlg.Free;
  end;
end;

procedure TRecoverForm.ExamineFile(const APath: string);
var
  Info: TPreviewScanInfo;
  Health: TFileHealth;
  Reason, Msg: string;
  I: Integer;
begin
  Screen.Cursor := crHourGlass;
  try
    FFolderMode := False;
    FRows := nil;
    FPath := APath;
    lstFound.Items.Clear;
    lstFound.ScrollWidth := 0;
    FFillPath := '';
    FCanFill := False;
    FItems := RecoverPreviews(APath, Info);
    if Info.ErrorText <> '' then
    begin
      SelectItem(-1);
      ShowMsg(Info.ErrorText);
      Exit;
    end;
    Health := CheckFile(APath, Reason);
    CheckFill;
    // zepsute w srodku, z calym koncem pliku
    if FCanFill and (Health = fhWhole) then
      Health := fhDamagedPhoto;

    case Health of
      fhWhole: Msg := T('This file is not damaged.');
      fhDamagedPhoto: Msg := T('The photo is damaged, only part of it has survived.');
      fhNoCodec, fhNotSupported: Msg := Reason;
    else
      Msg := T('This file cannot be opened.');
    end;
    if Info.PartialRead then
      Msg := T('Only part of the file could be read. The disk or memory card may be failing.');
    if Length(FItems) > 0 then
    begin
      if Health <> fhWhole then
        Msg := Msg + ' ' + ItemSentence(FItems[0]);
      if FCanFill then
        Msg := Msg + ' ' + T('The missing part can be filled in, but it will be blurry.');
    end
    else if Health = fhDamagedPhoto then
      Msg := Msg + ' ' + T('There is no other image in the file.')
    else if Health <> fhWhole then
      Msg := Msg + ' ' + T('There is nothing to recover in this file.');
    ShowMsg(Msg);

    for I := 0 to High(FItems) do
      AddRow(ItemName(FItems[I]) + ', ' + ItemSize(FItems[I]));
    if Length(FItems) > 0 then
      lstFound.ItemIndex := 0;
    SelectItem(0);
  finally
    Screen.Cursor := crDefault;
  end;
end;

procedure TRecoverForm.ListClick(Sender: TObject);
var
  Info: TPreviewScanInfo;
begin
  if FRunning or (lstFound.ItemIndex < 0) then Exit;
  if not FFolderMode then
  begin
    SelectItem(lstFound.ItemIndex);
    Exit;
  end;
  if lstFound.ItemIndex > High(FRows) then Exit;
  if FRows[lstFound.ItemIndex].Path = '' then
  begin
    FItems := nil;
    SelectItem(-1);
    Exit;
  end;
  Screen.Cursor := crHourGlass;
  try
    FPath := FRows[lstFound.ItemIndex].Path;
    FItems := RecoverPreviews(FPath, Info);
    CheckFill;
    SelectItem(FRows[lstFound.ItemIndex].Item);
  finally
    Screen.Cursor := crDefault;
  end;
end;

procedure TRecoverForm.FolderClick(Sender: TObject);
var
  Src, Dst: string;
begin
  Src := '';
  if not SelectDirectory(T('Select source folder'), '', Src, [sdNewUI]) then Exit;
  Dst := Src;
  if not SelectDirectory(T('Select output folder'), '', Dst, [sdNewUI]) then Exit;
  RunFolder(Src, Dst);
end;

procedure TRecoverForm.RunFolder(const ASrcDir, ADstDir: string);
var
  Files, Pending: TArray<string>;
  Name, Path, Row, Reason, Msg: string;
  Info: TPreviewScanInfo;
  I, K, Checked, Bad, Saved, Unsaved, NoCodec, Unknown, RowPos: Integer;
  Health: TFileHealth;
  SR: TSearchRec;

  procedure ShowProgress(AIndex, ACount: Integer);
  begin
    ShowMsg(T('Processing...') + Format(' %d/%d', [AIndex + 1, ACount]) +
      sLineBreak + Name);
    Application.ProcessMessages;
  end;

  // Zapis najlepszego obrazu z pliku Name; Row: opis albo powod bledu
  // (pelny dysk, folder tylko do odczytu)
  function SaveFirst: Boolean;
  begin
    Result := False;
    try
      SaveRaw(FItems[0], FreeName(ADstDir, Name));
      Row := ItemName(FItems[0]) + ', ' + ItemSize(FItems[0]);
      Result := True;
    except
      on E: Exception do
        Row := E.Message;
    end;
  end;

  procedure InsertRow(AItem: Integer);
  var
    R: TRecoverRow;
  begin
    R.Path := Path;
    R.Item := AItem;
    FRows := Copy(FRows, 0, RowPos) + [R] + Copy(FRows, RowPos, MaxInt);
    AddRow('    ' + Name + LabelColon + Row, RowPos);
  end;

  // Naglowek grupy nad wierszem AIndex, gdy grupa nie jest pusta
  procedure InsertHeader(AIndex, ACount: Integer; const AText: string);
  begin
    if ACount = 0 then Exit;
    FRows := Copy(FRows, 0, AIndex) + [Default(TRecoverRow)] +
      Copy(FRows, AIndex, MaxInt);
    AddRow(#$2014' ' + Format(AText, [ACount]) + ' '#$2014, AIndex);
  end;

  // RAW, ktorych Windows nie umie otworzyc, a wygladaja na cale: moga byc zdrowe,
  // dlatego zapis dopiero po pytaniu, raz dla calego folderu
  procedure SavePending;
  var
    N, Old: Integer;
  begin
    if FotoMessageDlg(Format(T('RAW files that could not be checked: %d. Save the images found in them as well?'),
      [Length(Pending)]), mtConfirmation, [mbYes, mbNo], mbYes) <> mrYes then Exit;
    for N := 0 to High(Pending) do
    begin
      Path := Pending[N];
      Name := ExtractFileName(Path);
      ShowProgress(N, Length(Pending));
      if FAbort then Break;
      FItems := RecoverPreviews(Path, Info);
      if Length(FItems) = 0 then Continue;
      Old := Saved;
      while (Old < Length(FRows)) and
        ((FRows[Old].Path <> Path) or (FRows[Old].Item <> 0)) do
        Inc(Old);
      if Old = Length(FRows) then Continue;
      FRows := Copy(FRows, 0, Old) + Copy(FRows, Old + 1, MaxInt);
      lstFound.Items.Delete(Old);
      if SaveFirst then
      begin
        RowPos := Saved;
        Inc(Saved);
        Dec(Unsaved);
      end
      else
        RowPos := Old;
      InsertRow(0);
    end;
  end;

begin
  FFolderMode := True;
  FRows := nil;
  FItems := nil;
  FFillPath := '';
  FCanFill := False;
  lstFound.Items.Clear;
  lstFound.ScrollWidth := 0;
  SelectItem(-1);

  Files := nil;
  if FindFirst(IncludeTrailingPathDelimiter(ASrcDir) + '*.*', faAnyFile, SR) = 0 then
  try
    repeat
      if ((SR.Attr and faDirectory) = 0) and IsPhotoFile(SR.Name) and
         not IsMacSidecar(SR.Name) then
        Files := Files + [SR.Name];
    until FindNext(SR) <> 0;
  finally
    System.SysUtils.FindClose(SR);
  end;
  if Length(Files) = 0 then
  begin
    ShowMsg(T('No images found in source folder.'));
    Exit;
  end;

  Checked := 0;
  Bad := 0;
  Saved := 0;
  Unsaved := 0;
  NoCodec := 0;
  Unknown := 0;
  Pending := nil;
  FRunning := True;
  FAbort := False;
  btnFile.Enabled := False;
  btnFolder.Enabled := False;
  btnClose.Caption := T('Cancel');
  try
    for I := 0 to High(Files) do
    begin
      Name := Files[I];
      ShowProgress(I, Length(Files));
      if FAbort then Break;
      Path := IncludeTrailingPathDelimiter(ASrcDir) + Name;
      Inc(Checked);
      Health := CheckFile(Path, Reason);
      case Health of
        fhWhole: Continue;
        fhNoCodec:
          begin
            Inc(NoCodec);
            // HEIC, AVIF i podobne: tylko policzone
            if not IsRawFile(Path) then Continue;
          end;
        fhNotSupported: Inc(Unknown);
      else
        Inc(Bad);
      end;
      FItems := RecoverPreviews(Path, Info);
      // na liscie: odzyskane, potem niezapisane, na koncu pliki bez obrazu
      RowPos := Length(FRows);
      if Length(FItems) = 0 then
        Row := T('nothing found')
      else if (Health in [fhNoCodec, fhNotSupported]) or
        (FItems[0].Origin <> poPhoto) then
      begin
        if FItems[0].Origin = poPhoto then
          Pending := Pending + [Path];
        RowPos := Saved + Unsaved;
        Inc(Unsaved);
        Row := ItemName(FItems[0]) + ', ' + ItemSize(FItems[0]) + ', ' + T('not saved');
      end
      else if SaveFirst then
      begin
        RowPos := Saved;
        Inc(Saved);
      end
      else
      begin
        RowPos := Saved + Unsaved;
        Inc(Unsaved);
      end;
      InsertRow(0);
      // pozostale obrazy z tego pliku: tylko na liscie
      for K := 1 to High(FItems) do
      begin
        RowPos := Saved + Unsaved;
        Inc(Unsaved);
        Row := ItemName(FItems[K]) + ', ' + ItemSize(FItems[K]) + ', ' + T('not saved');
        InsertRow(K);
      end;
    end;
    if (Length(Pending) > 0) and not FAbort then
      SavePending;
  finally
    FRunning := False;
    FItems := nil;
    btnFile.Enabled := True;
    btnFolder.Enabled := True;
    btnClose.Caption := T('Close');
  end;

  // od dolu, zeby wstawienie nie przesuwalo nastepnych miejsc
  InsertHeader(Saved + Unsaved, Length(FRows) - Saved - Unsaved, T('Nothing found: %d'));
  InsertHeader(Saved, Unsaved, T('Other images, not saved: %d'));
  InsertHeader(0, Saved, T('Recovered and saved: %d'));

  Msg := Format(T('Files checked: %d. Damaged: %d. Images recovered: %d.'),
    [Checked, Bad, Saved]);
  if NoCodec > 0 then
    Msg := Msg + ' ' + Format(T('Not checked, no codec: %d.'), [NoCodec]);
  if Unknown > 0 then
    Msg := Msg + ' ' + Format(T('Not checked, camera not supported: %d.'), [Unknown]);
  if FAbort then
    Msg := T('Cancelled') + '. ' + Msg;
  ShowMsg(Msg);
end;

procedure TRecoverForm.SaveClick(Sender: TObject);
var
  Dlg: TSaveDialog;
  Path: string;
begin
  if FCurrent < 0 then Exit;
  Dlg := TSaveDialog.Create(Self);
  try
    Dlg.Filter := 'JPEG|*.jpg';
    Dlg.DefaultExt := 'jpg';
    Dlg.Options := [ofOverwritePrompt, ofHideReadOnly, ofPathMustExist, ofEnableSizing];
    Dlg.InitialDir := ExtractFilePath(FPath);
    Dlg.FileName := ExtractFileName(FreeName(ExtractFilePath(FPath), FPath));
    if not Dlg.Execute then Exit;
    Path := Dlg.FileName;
  finally
    Dlg.Free;
  end;
  // uszkodzony plik zostaje: moze jeszcze posluzyc do innej proby ratunku
  if SameText(ExpandFileName(Path), ExpandFileName(FPath)) then
    Path := FreeName(ExtractFilePath(FPath), FPath);
  try
    SaveRaw(FItems[FCurrent], Path);
    ShowSaved(Path);
  except
    on E: Exception do
      MessageDlg(E.Message, mtError, [mbOK], 0);
  end;
end;

procedure TRecoverForm.OpenClick(Sender: TObject);
begin
  if FCurrent >= 0 then
    ModalResult := mrOk;
end;

procedure TRecoverForm.FillClick(Sender: TObject);
begin
  if FCanFill then
    ModalResult := mrYes;
end;

procedure TRecoverForm.CloseClick(Sender: TObject);
begin
  if FRunning then
    FAbort := True
  else
    ModalResult := mrCancel;
end;

procedure TRecoverForm.FormCloseQueryHandler(Sender: TObject; var CanClose: Boolean);
begin
  CanClose := not FRunning;
  if FRunning then
    FAbort := True;
end;

// Lewa kolumna: przyciski wyboru, komunikat (miejsce na piec wierszy), lista
// i dwa dzialania; z prawej podglad. Zamknij osobno, na dole z prawej.
procedure TRecoverForm.RefitButtons;
var
  M, TH, ColW, Bottom: Integer;
begin
  inherited;
  if btnClose = nil then Exit;
  M := CtrlGap * 3;
  Canvas.Font.Assign(Font);
  TH := Canvas.TextHeight('Wg');
  FitButtonGroup([btnFile, btnFolder]);
  FitButton(btnSave);
  FitButton(btnOpen);
  FitButton(btnFill);
  // Zamknij w trakcie folderu zmienia sie w Anuluj
  FitButton(btnClose, Max(85, Canvas.TextWidth(T('Cancel')) + ButtonPad));
  ColW := Max(Canvas.TextWidth('0') * 48,
    Max(btnFill.Width,
    Max(btnFile.Width + btnFolder.Width, btnSave.Width + btnOpen.Width) + CtrlGap * 2));

  btnFile.Top := M;
  btnFolder.Top := M;
  ButtonsToLeft([btnFile, btnFolder], M);

  lblMsg.AutoSize := False;
  lblMsg.WordWrap := True;
  lblMsg.SetBounds(M, StackBelow(btnFile, SectionGap), ColW, TH * 5);
  lblFound.SetBounds(M, StackBelow(lblMsg, RowGap), Canvas.TextWidth(lblFound.Caption), TH);

  pboxPreview.SetBounds(M + ColW + M * 2, M, cPreviewW, cPreviewH);
  Bottom := M + cPreviewH;
  btnSave.Top := Max(Bottom - btnSave.Height - CtrlGap - btnFill.Height,
    StackBelow(lblFound, CtrlGap) + TH * 5 + CtrlGap);
  btnOpen.Top := btnSave.Top;
  btnFill.Top := StackBelow(btnSave, CtrlGap);
  btnFill.Left := M;
  ButtonsToLeft([btnSave, btnOpen], M);
  lstFound.SetBounds(M, StackBelow(lblFound, CtrlGap), ColW,
    btnSave.Top - RowGap - StackBelow(lblFound, CtrlGap));

  btnClose.Top := Max(Bottom, btnFill.Top + btnFill.Height) + SectionGap;
  btnClose.Left := M;
  FitToContent(SectionGap, M);
  AlignButtonsRight([btnClose], M);
end;

function RecoveryNotice(const APath: string; AOpened: Boolean;
  out AText: string; ASureDamaged: Boolean): Boolean;
var
  Items: TRecoveredPreviews;
  Info: TPreviewScanInfo;
begin
  Result := False;
  AText := '';
  if AOpened then
  begin
    if not ASureDamaged and
       not (CheckJpegFile(APath) in [jstTruncated, jstForeign]) then Exit;
    AText := T('The photo is damaged, only part of it has survived.');
  end
  else if not IsPhotoFile(APath) then
    Exit;
  Items := RecoverPreviews(APath, Info, False);
  if Length(Items) = 0 then Exit;
  // czesc zdjecia juz widac: okladka plyty ani obcy obraz nic nie wnosza
  if AOpened and (Items[0].Origin <> poPhoto) then Exit;
  if not AOpened then
    AText := T('This file cannot be opened.');
  AText := AText + ' ' + ItemSentence(Items[0]);
  Result := True;
end;

// Maska uzupelnionej czesci jako obraz pf24bit: obraca i skaluje sie jak zdjecie
function PartToBitmap(const APart: TFilledPart; AW, AH: Integer): TBitmap;
begin
  Result := TBitmap.Create;
  Result.PixelFormat := pf24bit;
  Result.SetSize(AW, AH);
  Result.Canvas.Brush.Color := clBlack;
  Result.Canvas.FillRect(Rect(0, 0, AW, AH));
  Result.Canvas.Brush.Color := clWhite;
  Result.Canvas.FillRect(Rect(APart.X, APart.Top, AW, APart.Top + APart.StepH));
  Result.Canvas.FillRect(Rect(0, APart.Top + APart.StepH, AW, AH));
end;

function MaskTo8bit(ASrc: TBitmap): TBitmap;
var
  X, Y: Integer;
  S, D: PByte;
begin
  Result := TBitmap.Create;
  Result.PixelFormat := pf8bit;
  Result.SetSize(ASrc.Width, ASrc.Height);
  for Y := 0 to ASrc.Height - 1 do
  begin
    S := ASrc.ScanLine[Y];
    D := Result.ScanLine[Y];
    for X := 0 to ASrc.Width - 1 do
    begin
      if S^ > 127 then
        D^ := 255
      else
        D^ := 0;
      Inc(S, 3);
      Inc(D);
    end;
  end;
end;

procedure TurnBitmap(var ABmp: TBitmap; AOrientation: Integer);
var
  Turned: TBitmap;
begin
  if not (AOrientation in [2..8]) then Exit;
  Turned := OrientBitmap(ABmp, AOrientation);
  ABmp.Free;
  ABmp := Turned;
end;

function FillDamagedPhoto(const APath: string; AUseICM, AGrayCorner: Boolean;
  out AFilled, AMask: TBitmap): Boolean;
const
  // obrot odwrotny: 6 i 8 zamieniaja sie miejscami
  cBack: array[1..8] of Integer = (1, 2, 3, 4, 5, 8, 7, 6);
var
  Items: TRecoveredPreviews;
  Item: TRecoveredPreview;
  Info: TPreviewScanInfo;
  Part: TFilledPart;
  Bmp, Small, Mask: TBitmap;
  W, H, BlockW, BlockH, Turn: Integer;
  State: TJpegState;
begin
  Result := False;
  AFilled := nil;
  AMask := nil;
  State := CheckJpegFile(APath);
  if not (State in [jstTruncated, jstForeign]) and
     not (AGrayCorner and (State = jstWhole)) then Exit;
  Items := RecoverPreviews(APath, Info, False);
  if (Length(Items) = 0) or (Items[0].Origin <> poPhoto) or Items[0].Partial then Exit;
  if not JpegGeometry(APath, W, H, BlockW, BlockH, Turn) then Exit;
  Bmp := nil;
  Small := nil;
  Mask := nil;
  try
    try
      Bmp := LoadImageFile(APath, AUseICM);
      Bmp.PixelFormat := pf24bit;
      if (State = jstWhole) and not HasGrayCorner(Bmp) then Exit;
      TurnBitmap(Bmp, cBack[Turn]);
      if (Bmp.Width <> W) or (Bmp.Height <> H) then Exit;
      // miniatura lezy w pliku tak jak zdjecie, przed obrotem
      Item := Items[0];
      Item.ExifOrientation := 1;
      Small := RecoveredToBitmap(Item);
      if not FillMissingPart(Bmp, Small, BlockW, BlockH, Part) then Exit;
      Mask := PartToBitmap(Part, W, H);
      TurnBitmap(Bmp, Turn);
      TurnBitmap(Mask, Turn);
      ApplyMaxResolution(Bmp);
      ApplyMaxResolution(Mask);
      AMask := MaskTo8bit(Mask);
      AFilled := Bmp;
      Bmp := nil;
      Result := True;
    except
      // zdjecie jest juz otwarte; bez uzupelnienia zostaje samo odzyskiwanie
      on Exception do
        FreeAndNil(AMask);
    end;
  finally
    Bmp.Free;
    Small.Free;
    Mask.Free;
  end;
end;

function CmdLineFill(const ASrc, ADst: string): Integer;
var
  Filled, Mask: TBitmap;
  Gray: Boolean;
begin
  Result := 1;
  try
    Filled := LoadImageFile(ASrc, True);
    try
      Gray := HasGrayCorner(Filled);
    finally
      Filled.Free;
    end;
    if not FillDamagedPhoto(ASrc, True, Gray, Filled, Mask) then Exit;
    try
      SaveImageFile(Filled, ADst);
      Mask.PixelFormat := pf24bit;
      SaveImageFile(Mask, ChangeFileExt(ADst, '') + '_maska.png');
      Result := 0;
    finally
      Filled.Free;
      Mask.Free;
    end;
  except
    on Exception do
      Result := 2;
  end;
end;

function ShowRecoverDlg(out AItem: TRecoveredPreview; out AFillPath: string;
  const APath: string): Boolean;
var
  F: TRecoverForm;
begin
  AItem := Default(TRecoveredPreview);
  AFillPath := '';
  F := TRecoverForm.Create(nil);
  try
    if APath <> '' then
      F.ExamineFile(APath);
    case F.ShowModal of
      mrOk:
        begin
          Result := F.FCurrent >= 0;
          if Result then
            AItem := F.FItems[F.FCurrent];
        end;
      mrYes:
        begin
          AFillPath := F.FPath;
          Result := True;
        end;
    else
      Result := False;
    end;
  finally
    F.Free;
  end;
end;

end.
