unit AboutBoxUnit;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants, System.Classes, System.Math, System.UITypes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ExtCtrls,
  Winapi.ShellAPI, uI18n, uTitleBar;

type
  TfrmAbout = class(TFotoForm)
    procedure FormCreate(Sender: TObject);
  private
    imgPicture: TImage;
    imgDelphi: TImage;
    lblTitle: TLabel;
    lblVersion: TLabel;
    lblSubtitle: TLabel;
    lblTech1: TLabel;
    lblDesc: TLabel;
    lblSite: TLabel;
    lblSiteUrl: TLabel;
    Bevel1: TBevel;
    btnOK: TButton;
    lblCopyright: TLabel;
    procedure btnOKClick(Sender: TObject);
    procedure SiteUrlClick(Sender: TObject);
    procedure SiteUrlEnter(Sender: TObject);
    procedure SiteUrlLeave(Sender: TObject);
    procedure LayoutAbout;
  protected
    procedure DoShow; override;
  public
    procedure RefitButtons; override;
  end;

var
  frmAbout: TfrmAbout;

implementation

{$R *.dfm}
{$R about_logo.res}

const
  // Realna wersja aplikacji pokazywana w oknie About.
  // Podbijać TYLKO przy realnej, funkcjonalnej zmianie (nowa funkcja / poprawka).
  // Niezależna od numeru paczki MSIX (licznik Store) - ten podbija się przy każdej
  // submisji, nawet przy odbiciu, i nie ma wpływu na tę stałą.
  RealAppVersion = '2.1.1';

procedure TfrmAbout.FormCreate(Sender: TObject);
begin
  // Konfiguracja okna (rozmiar liczy LayoutAbout z zawartosci)
  Caption := T('About Fotografista');
  Position := poMainFormCenter;
  BorderIcons := [biSystemMenu];
  BorderStyle := bsSingle;  // było: bsDialog — TEST

  // Obraz po lewej: Vermeer w palecie MagicWB z programu (222 x 222). Zawsze
  // piksel w piksel - skalowanie psuje wzor roztrzasania.
  imgPicture := TImage.Create(Self);
  imgPicture.Parent := Self;
  imgPicture.AutoSize := True;
  imgPicture.Picture.Bitmap.LoadFromResourceName(HInstance, 'ABOUT_PICTURE');

  // Znaczek "Powered by Delphi" w stopce, na lewo od copyrightu
  imgDelphi := TImage.Create(Self);
  imgDelphi.Parent := Self;
  imgDelphi.AutoSize := True;
  imgDelphi.Picture.Bitmap.LoadFromResourceName(HInstance, 'ABOUT_LOGO');

  // Nagłówek programu
  lblTitle := TLabel.Create(Self);
  lblTitle.Parent := Self;
  lblTitle.Left := 180;
  lblTitle.Top := 12;
  lblTitle.Caption := 'Fotografista';
  lblTitle.AutoSize := True;
  lblTitle.Font.Size := 18;
  lblTitle.Font.Style := [fsBold];

  // Numer wersji – obok nazwy, bez wytłuszczenia
  lblVersion := TLabel.Create(Self);
  lblVersion.Parent := Self;
  lblVersion.Left := lblTitle.Left + lblTitle.Width + 6;
  lblVersion.Top := lblTitle.Top;
  lblVersion.Caption := RealAppVersion;
  lblVersion.AutoSize := True;
  lblVersion.Font.Size := 18;
  lblVersion.Font.Style := [];

  // Podtytuł – ustawiamy dynamicznie
  lblSubtitle := TLabel.Create(Self);
  lblSubtitle.Parent := Self;
  lblSubtitle.Left := 180;
  lblSubtitle.Top := lblTitle.Top + lblTitle.Height + 4;  // <<< klucz
  // uklad od 2.1 (2026-12-26, autor): podtytul i strona programu, trzy wiersze
  // o programie, biblioteki; wiersze nad linia bez kropek na koncu
  lblSubtitle.Caption := T('Raster graphics editor for Windows');
  lblSubtitle.Font.Color := clNavy;

  // Opis programu: trzy wiersze w jednej etykiecie, ze zwykla interlinia
  // (jak copyright pod linia), zamiast trzech etykiet z odstepami
  lblTech1 := TLabel.Create(Self);
  lblTech1.Parent := Self;
  lblTech1.Left := 180;
  lblTech1.Top := lblSubtitle.Top + lblSubtitle.Height + SectionGap;
  lblTech1.Caption := T('Written in Delphi (Object Pascal/VCL) as native code') + sLineBreak +
    T('Requires no .NET, Java or any additional installation') + sLineBreak +
    T('No layers — sliders and live preview of effects');

  lblDesc := TLabel.Create(Self);
  lblDesc.Parent := Self;
  lblDesc.Left := 180;
  lblDesc.Top := lblTech1.Top + lblTech1.Height + SectionGap;
  // biblioteki zewnetrzne: Skia (SVG) i LittleCMS (profile ICC, licencja MIT
  // wymaga wzmianki)
  lblDesc.Caption := T('SVG file support: Skia library') + sLineBreak +
    T('Colour management: LittleCMS library (MIT licence)');

  // Strona programu: etykieta i adres osobno - klikalny tylko adres. Wyglada
  // jak reszta tekstu (kolor z motywu), rączka i podkreslenie dopiero pod
  // kursorem; bez TLinkLabel (rozny wyglad na motywach VCL, obwodka fokusu).
  lblSite := TLabel.Create(Self);
  lblSite.Parent := Self;
  lblSite.Caption := T('Program website') + LabelColon;

  lblSiteUrl := TLabel.Create(Self);
  lblSiteUrl.Parent := Self;
  lblSiteUrl.Caption := 'fotografista.com.pl';
  lblSiteUrl.Cursor := crHandPoint;
  lblSiteUrl.OnClick := SiteUrlClick;
  lblSiteUrl.OnMouseEnter := SiteUrlEnter;
  lblSiteUrl.OnMouseLeave := SiteUrlLeave;

  // Pozioma linia oddzielająca
  Bevel1 := TBevel.Create(Self);
  Bevel1.Parent := Self;
  Bevel1.Left := 14;
  Bevel1.Top := lblDesc.Top + lblDesc.Height * 2 + SectionGap;
  Bevel1.Height := 2;

  // Przycisk OK
  btnOK := TButton.Create(Self);
  btnOK.Parent := Self;
  btnOK.Left := 423;
  btnOK.Top := Bevel1.Top + Bevel1.Height + RowGap;
  btnOK.Width := 85;
  btnOK.Height := 25;
  btnOK.Caption := T('OK');
  btnOK.OnClick := btnOKClick;
  btnOK.Default := True;
  btnOK.Cancel := True;

  // Dolny tekst informacyjny (zastąpienie Memo czystym Labelem bez pasków przewijania)
  lblCopyright := TLabel.Create(Self);
  lblCopyright.Parent := Self;
  lblCopyright.Left := 26;
  lblCopyright.Top := Bevel1.Top + Bevel1.Height + RowGap;
  lblCopyright.Width := 390;
  lblCopyright.WordWrap := True;
  lblCopyright.Caption :=
    'Copyright © 2026 Adam Bogumił Mierzwa. All rights reserved.' + sLineBreak +
    'Protected by ancient Object Pascal spells, VCL framework sorcery,' + sLineBreak +
    'and absolute contempt for resource-hungry web wrappers.';

  lblCopyright.AutoSize := True;
  lblCopyright.WordWrap := False;

  // Pozycje powyzej sa tylko startowe - uklad liczy LayoutAbout (takze po
  // zmianie czcionki, przez RefitButtons).
  LayoutAbout;
end;

// Uklad z zawartosci (2026-10-21; wczesniej kolumna tekstu na stalym Left = 180,
// linia 496 px, prawy margines stale 12 px - dlugi wiersz dotykal krawedzi,
// copyright na Left = 26). Jeden margines z czcionki z obu stron; kolumna
// tekstu zaraz za obrazem; linia od lewego marginesu na cala szerokosc tresci,
// pod nia znaczek Delphi i copyright; OK do prawej.
procedure TfrmAbout.LayoutAbout;
var
  Margin, X, Y, FooterTop, FooterHeight, MaxRight: Integer;

  procedure Row(L: TLabel; Gap: Integer);
  begin
    L.Left := X;
    L.Top := Y + Gap;
    Y := L.Top + L.Height;
    MaxRight := Max(MaxRight, L.Left + L.Width);
  end;

begin
  if (imgPicture = nil) or (btnOK = nil) then Exit;
  Margin := SectionGap;
  imgPicture.Left := Margin;

  X := imgPicture.Left + imgPicture.Width + SectionGap;
  MaxRight := 0;
  lblTitle.Left := X;
  lblTitle.Top := Margin;
  lblVersion.Left := lblTitle.Left + lblTitle.Width + CtrlGap * 2;
  lblVersion.Top := lblTitle.Top;
  MaxRight := Max(MaxRight, lblVersion.Left + lblVersion.Width);
  Y := lblTitle.Top + lblTitle.Height;
  Row(lblSubtitle, CtrlGap);
  // trzy grupy: tytul z podtytulem i strona, opis, biblioteki - ciasno
  // w grupie, SectionGap miedzy grupami
  Row(lblSite, 0);
  // adres w tym samym wierszu, zaraz za dwukropkiem (szerokosc z tekstu,
  // bo koncowa spacja dwukropka nie zawsze wchodzi do szerokosci etykiety)
  Canvas.Font.Assign(lblSite.Font);
  lblSiteUrl.Left := lblSite.Left + Canvas.TextWidth(lblSite.Caption);
  lblSiteUrl.Top := lblSite.Top;
  MaxRight := Max(MaxRight, lblSiteUrl.Left + lblSiteUrl.Width);
  Row(lblTech1, SectionGap);
  Row(lblDesc, SectionGap);
  // obraz wysrodkowany w pionie wzgledem bloku tekstu
  imgPicture.Top := Margin + Max(0, (Y - Margin - imgPicture.Height) div 2);
  Y := Max(Y, imgPicture.Top + imgPicture.Height);

  // stopka: znaczek i copyright wysrodkowane wzgledem siebie w pionie
  Bevel1.Left := Margin;
  Bevel1.Top := Y + SectionGap;
  FooterTop := Bevel1.Top + Bevel1.Height + SectionGap;
  FooterHeight := Max(imgDelphi.Height, lblCopyright.Height);
  imgDelphi.Left := Margin;
  imgDelphi.Top := FooterTop + (FooterHeight - imgDelphi.Height) div 2;
  lblCopyright.Left := imgDelphi.Left + imgDelphi.Width + SectionGap;
  lblCopyright.Top := FooterTop + (FooterHeight - lblCopyright.Height) div 2;
  MaxRight := Max(MaxRight, lblCopyright.Left + lblCopyright.Width);

  FitButton(btnOK);
  btnOK.Top := FooterTop + FooterHeight + SectionGap;
  ClientWidth := Max(MaxRight, Margin + btnOK.Width) + Margin;
  ClientHeight := btnOK.Top + btnOK.Height + Margin + TitleBarGap;
  Bevel1.Width := ClientWidth - Margin * 2;
  btnOK.Left := ClientWidth - Margin - btnOK.Width;
end;

procedure TfrmAbout.RefitButtons;
begin
  inherited;
  LayoutAbout;
end;

procedure TfrmAbout.btnOKClick(Sender: TObject);
begin
  Close;
end;

procedure TfrmAbout.SiteUrlClick(Sender: TObject);
begin
  ShellExecute(0, 'open', 'https://fotografista.com.pl', nil, nil, SW_SHOWNORMAL);
end;

procedure TfrmAbout.SiteUrlEnter(Sender: TObject);
begin
  lblSiteUrl.Font.Style := lblSiteUrl.Font.Style + [fsUnderline];
end;

procedure TfrmAbout.SiteUrlLeave(Sender: TObject);
begin
  lblSiteUrl.Font.Style := lblSiteUrl.Font.Style - [fsUnderline];
end;

procedure TfrmAbout.DoShow;
begin
  inherited;
end;

end.
