unit uSVG;

// Wektorowe pliki SVG przez Skia (TSkSVGDOM): rozmiar naturalny i render do PNG
// w pamieci. Tylko odczyt. Rozmiar docelowy, tlo i wycinanie linii konturowych
// wybiera uzytkownik (frmSvgSizeDlg); dalej PNG idzie ta sama droga co
// WebP/AVIF (uImageIO).
//
// Wycinanie linii: przed parsowaniem obrysy (stroke) zamieniane sa w tekscie
// SVG na "none" (opcjonalnie takze ciemne wypelnienia), render idzie na
// przezroczystym tle, a szczeliny po liniach wypelnia kolor sasiednich plam.

interface

uses
  System.SysUtils, System.Classes;

const
  cSvgMaxSide = 16384;
  cSvgMaxPixels = 100000000;
  cSvgDefaultSide = 1024;
  cSvgMinMaxGap = 20;     // najmniejsza gorna granica promienia R (bok 1024 px)
  cSvgMinGraphic = 100;   // min. wielkosc plamy-grafiki w R*R pikseli

type
  TSvgOptions = record
    Transparent: Boolean;   // tlo przezroczyste (inaczej biale)
    RemoveLines: Boolean;   // wytnij linie konturowe (obrysy)
    RemoveDark: Boolean;    // takze ciemne wypelnienia (tylko z RemoveLines)
    Gap: Integer;           // promien wypelnienia szczelin, px
  end;

  // Okno rozmiaru, tla i linii. AFileName - pelna sciezka pliku (podglad na
  // zywo rysuje go od nowa); ANaturalW/H - rozmiar z pliku; AW/AH oraz
  // AOpts - wybor (na wejsciu domyslny). False = Anuluj.
  TSvgPromptFunc = function(const AFileName: string; ANaturalW, ANaturalH: Integer;
    var AW, AH: Integer; var AOpts: TSvgOptions): Boolean;

var
  // Okno pyta tylko przy otwieraniu pliku z menu/okna Otworz (fMain.LoadImage
  // wlacza SvgPromptEnabled na czas wczytania); wsad, Timelapse i porownania
  // biora rozmiar z pliku.
  SvgPrompt: TSvgPromptFunc = nil;
  SvgPromptEnabled: Boolean = False;

function DefaultSvgOptions: TSvgOptions;

// Rozmiar naturalny w pikselach (width/height albo viewBox, 96 DPI).
// False - plik nie jest poprawnym SVG.
function ReadSvgSize(const APath: string; out W, H: Integer): Boolean;

// Rozmiar domyslny do renderu: dluzszy bok co najmniej cSvgDefaultSide
// (ikona 24 px tez daje ilustracje do dalszej obrobki); wiekszy rozmiar
// naturalny zostaje bez zmian. Proporcje zachowane.
procedure DefaultSvgSize(var W, H: Integer);

// Ogranicza rozmiar do cSvgMaxSide i cSvgMaxPixels, z zachowaniem proporcji.
procedure ClampSvgSize(var W, H: Integer);

// Promien R wycinania linii (px) dla renderu W x H: wycinane sa linie cienkie,
// do ok. 2R px grubosci (granice miedzy kolorami); grubsze ciemne plamy zostaja
// jako grafika. Ten sam R to zasieg wypelnienia kolorem sasiednich plam.
function SuggestSvgGap(const APath: string; W, H: Integer): Integer;

// Najwiekszy promien R dla renderu W x H: 2% dluzszego boku, co najmniej
// cSvgMinMaxGap. Kontur ilustracji rosnie z rozmiarem renderu, wiec granica
// tez - przy stalej (20 px) linie w duzym rozmiarze zostawaly (2026-12-13).
function SvgMaxGap(W, H: Integer): Integer;

// SVG -> PNG W x H. nil - blad.
function RenderSvgPng(const APath: string; W, H: Integer;
  const AOpts: TSvgOptions): TBytes;

implementation

uses
  System.Types, System.Math, System.UITypes, System.IOUtils,
  System.Generics.Collections, System.StrUtils, System.Math.Vectors,
  System.RegularExpressions, System.Skia;

function DefaultSvgOptions: TSvgOptions;
begin
  Result.Transparent := False;
  Result.RemoveLines := False;
  Result.RemoveDark := False;
  Result.Gap := 2;
end;

// ---------------------------------------------------------------------------
// Tekst SVG
// ---------------------------------------------------------------------------

// Koniec dokumentu: pozycja za ostatnim '>' zamykajacym </svg (bez rozrozniania
// wielkosci liter); -1 gdy w pliku nie ma zamkniecia.
function SvgDocumentEnd(const ABytes: TBytes): Integer;
var
  I, J: Integer;
begin
  Result := -1;
  for I := Length(ABytes) - 5 downto 0 do
    if (ABytes[I] = Ord('<')) and (ABytes[I + 1] = Ord('/')) and
       ((ABytes[I + 2] or $20) = Ord('s')) and
       ((ABytes[I + 3] or $20) = Ord('v')) and
       ((ABytes[I + 4] or $20) = Ord('g')) then
    begin
      J := I + 5;
      while (J < Length(ABytes)) and (ABytes[J] <> Ord('>')) do
        Inc(J);
      if J < Length(ABytes) then
        Result := J + 1
      else
        Result := Length(ABytes);
      Exit;
    end;
end;

// Plik bez BOM, bez odstepu przed deklaracja <?xml i bez tekstu po zamknieciu
// glownego </svg> - na takich smieciach parser XML Skii odmawia pracy
// (jak p_SvgFixDimensions w wersji Hollywood).
function ReadSvgBytes(const APath: string): TBytes;
var
  Bytes: TBytes;
  First, Last: Integer;
begin
  Bytes := TFile.ReadAllBytes(APath);
  First := 0;
  if (Length(Bytes) >= 3) and (Bytes[0] = $EF) and (Bytes[1] = $BB) and
     (Bytes[2] = $BF) then
    First := 3;
  while (First < Length(Bytes)) and (Bytes[First] in [9, 10, 13, 32]) do
    Inc(First);
  Last := SvgDocumentEnd(Bytes);
  if Last < First then
    Last := Length(Bytes);
  Result := Copy(Bytes, First, Last - First);
end;

// Czy kolor z zapisu SVG (#rgb, #rrggbb, rgb(...), black) jest prawie czarny:
// zaden kanal nie przekracza 55. Granatowe (8,32,63) czy ciemnozielone tla sa
// jeszcze kolorem ilustracji, nie linia - zostaja. Inne zapisy (nazwy,
// url(...), currentColor) nie sa uznawane za ciemne.
function IsDarkColour(const AValue: string): Boolean;
var
  S: string;
  R, G, B: Integer;
  Parts: TArray<string>;
  I: Integer;
  F: Double;

  function Chan(const T: string): Integer;
  var
    V: string;
  begin
    V := Trim(T);
    if (V <> '') and (V[Length(V)] = '%') then
    begin
      if TryStrToFloat(Copy(V, 1, Length(V) - 1), F, TFormatSettings.Invariant) then
        Result := Round(F * 2.55)
      else
        Result := 255;
    end
    else if TryStrToFloat(V, F, TFormatSettings.Invariant) then
      Result := Round(F)
    else
      Result := 255;
  end;

begin
  Result := False;
  S := LowerCase(Trim(AValue));
  I := Pos('!important', S);
  if I > 0 then
    S := Trim(Copy(S, 1, I - 1));
  if S = 'black' then Exit(True);
  if (Length(S) >= 4) and (S[1] = '#') then
  begin
    if Length(S) < 7 then
    begin
      R := StrToIntDef('$' + S[2] + S[2], 255);
      G := StrToIntDef('$' + S[3] + S[3], 255);
      B := StrToIntDef('$' + S[4] + S[4], 255);
    end
    else
    begin
      R := StrToIntDef('$' + Copy(S, 2, 2), 255);
      G := StrToIntDef('$' + Copy(S, 4, 2), 255);
      B := StrToIntDef('$' + Copy(S, 6, 2), 255);
    end;
  end
  else if Copy(S, 1, 4) = 'rgb(' then
  begin
    S := Copy(S, 5, Length(S) - 5);
    Parts := S.Split([',']);
    if Length(Parts) < 3 then Exit;
    R := Chan(Parts[0]);
    G := Chan(Parts[1]);
    B := Chan(Parts[2]);
  end
  else
    Exit;
  Result := Max(R, Max(G, B)) < 56;
end;

type
  TSvgReplaceFunc = reference to function(const M: TMatch): string;

// Podmiana trafien wyrazenia przez funkcje (TRegEx.Replace z funkcja przyjmuje
// tylko metody obiektow, nie funkcje anonimowe).
function ReplaceMatches(const AText, APattern: string;
  const AFunc: TSvgReplaceFunc): string;
var
  SB: TStringBuilder;
  M: TMatch;
  Start: Integer;
begin
  SB := TStringBuilder.Create;
  try
    Start := 1;
    M := TRegEx.Match(AText, APattern);
    while M.Success do
    begin
      SB.Append(Copy(AText, Start, M.Index - Start));
      SB.Append(AFunc(M));
      Start := M.Index + M.Length;
      M := M.NextMatch;
    end;
    SB.Append(Copy(AText, Start, MaxInt));
    Result := SB.ToString;
  finally
    SB.Free;
  end;
end;

// AStrokes: czarne obrysy -> none (atrybut, style="", blok <style>); obrysy
// w kolorze (np. pomaranczowe narozniki ikony) i url(...) bez zmian.
// AFills: ciemne wypelnienia -> none, a gdy korzen nie ma fill - fill="none"
// na korzeniu (elementy bez fill sa domyslnie czarne).
function StripSvgLines(const AText: string; AStrokes, AFills: Boolean): string;
var
  Tag: TMatch;
begin
  Result := AText;
  if AStrokes then
  begin
    Result := ReplaceMatches(Result,
      '(?<![\w:-])stroke\s*=\s*(["''])(.*?)\1',
      function(const M: TMatch): string
      begin
        if IsDarkColour(M.Groups[2].Value) then
          Result := 'stroke="none"'
        else
          Result := M.Value;
      end);
    Result := ReplaceMatches(Result,
      '(?<![\w-])stroke\s*:\s*([^;}"''\r\n]+)',
      function(const M: TMatch): string
      begin
        if IsDarkColour(M.Groups[1].Value) then
          Result := 'stroke:none'
        else
          Result := M.Value;
      end);
  end;
  if not AFills then Exit;
  Result := ReplaceMatches(Result,
    '(?<![\w:-])fill\s*=\s*(["''])(.*?)\1',
    function(const M: TMatch): string
    begin
      if IsDarkColour(M.Groups[2].Value) then
        Result := 'fill="none"'
      else
        Result := M.Value;
    end);
  Result := ReplaceMatches(Result,
    '(?<![\w-])fill\s*:\s*([^;}"''\r\n]+)',
    function(const M: TMatch): string
    begin
      if IsDarkColour(M.Groups[1].Value) then
        Result := 'fill:none'
      else
        Result := M.Value;
    end);
  Tag := TRegEx.Match(Result, '<svg\b[^>]*>', [roIgnoreCase]);
  if Tag.Success and not TRegEx.IsMatch(Tag.Value, '(?<![\w-])fill\s*=') then
    Result := Copy(Result, 1, Tag.Index + 3) + ' fill="none"' +
      Copy(Result, Tag.Index + 4, MaxInt);
end;

// Skia nie stosuje arkuszy CSS z bloku <style> (klasy .st0 { ... } z Illustratora):
// elementy dostaja wtedy domyslna czern i caly obraz wychodzi czarny. Reguly
// z selektorem klasy (.nazwa, takze po przecinku) sa wiec wpisywane do atrybutu
// style elementow z class="..."; wlasny style elementu zostaje silniejszy.
function InlineSvgCss(const AText: string): string;
var
  Rules: TDictionary<string, string>;
  Blocks, RuleM: TMatch;
  Css, Sel, Body, Name, NoComments: string;
begin
  Result := AText;
  if Pos('<style', LowerCase(AText)) = 0 then Exit;
  // komentarze moga zawierac napis <style> - reguly tylko z prawdziwych blokow
  NoComments := TRegEx.Replace(AText, '<!--.*?-->', '', [roSingleLine]);
  Rules := TDictionary<string, string>.Create;
  try
    Blocks := TRegEx.Match(NoComments, '<style[^>]*>(.*?)</style>',
      [roIgnoreCase, roSingleLine]);
    while Blocks.Success do
    begin
      Css := TRegEx.Replace(Blocks.Groups[1].Value, '/\*.*?\*/', '', [roSingleLine]);
      Css := StringReplace(Css, '<![CDATA[', '', [rfReplaceAll]);
      Css := StringReplace(Css, ']]>', '', [rfReplaceAll]);
      RuleM := TRegEx.Match(Css, '([^{}]+)\{([^{}]*)\}');
      while RuleM.Success do
      begin
        Body := Trim(RuleM.Groups[2].Value);
        if (Body <> '') and (Body[Length(Body)] <> ';') then
          Body := Body + ';';
        Body := StringReplace(Body, '"', '''', [rfReplaceAll]);
        for Sel in RuleM.Groups[1].Value.Split([',']) do
        begin
          Name := Trim(Sel);
          if (Length(Name) > 1) and TRegEx.IsMatch(Name, '^\.[\w-]+$') then
          begin
            Name := Copy(Name, 2, MaxInt);
            if Rules.ContainsKey(Name) then
              Rules[Name] := Rules[Name] + Body
            else
              Rules.Add(Name, Body);
          end;
        end;
        RuleM := RuleM.NextMatch;
      end;
      Blocks := Blocks.NextMatch;
    end;
    if Rules.Count = 0 then Exit;
    Result := ReplaceMatches(AText,
      '<[A-Za-z][^<>]*?\sclass\s*=\s*"([^"]*)"[^<>]*>',
      function(const M: TMatch): string
      var
        Tag, Extra, Cls, Val: string;
        P: Integer;
      begin
        Tag := M.Value;
        Extra := '';
        for Cls in M.Groups[1].Value.Split([' ', #9, #10, #13]) do
          if (Cls <> '') and Rules.TryGetValue(Cls, Val) then
            Extra := Extra + Val;
        if Extra = '' then Exit(Tag);
        P := Pos(' style="', Tag);
        if P > 0 then
          Exit(Copy(Tag, 1, P + 7) + Extra + Copy(Tag, P + 8, MaxInt));
        P := 2;
        while (P <= Length(Tag)) and not CharInSet(Tag[P], [' ', #9, #10, #13, '>', '/']) do
          Inc(P);
        Result := Copy(Tag, 1, P - 1) + ' style="' + Extra + '"' + Copy(Tag, P, MaxInt);
      end);
  finally
    Rules.Free;
  end;
end;

// Tekst SVG z bajtow bez utraty znakow: Latin-1 odwzorowuje bajty 1:1. Klasy CSS
// wpisywane sa w elementy zawsze (Skia ich nie stosuje); wycinanie linii tylko
// na zadanie.
function TransformSvgText(const ABytes: TBytes; AStrokes, AFills: Boolean): string;
var
  Enc: TEncoding;
begin
  Enc := TEncoding.GetEncoding(28591);
  try
    Result := InlineSvgCss(Enc.GetString(ABytes));
    if AStrokes or AFills then
      Result := StripSvgLines(Result, AStrokes, AFills);
  finally
    Enc.Free;
  end;
end;

function DomFromText(const AText: string): ISkSVGDOM;
var
  Enc: TEncoding;
  Stream: TBytesStream;
begin
  Result := nil;
  try
    Enc := TEncoding.GetEncoding(28591);
    try
      Stream := TBytesStream.Create(Enc.GetBytes(AText));
    finally
      Enc.Free;
    end;
    try
      Result := TSkSVGDOM.MakeFromStream(Stream);
    finally
      Stream.Free;
    end;
  except
    Result := nil;
  end;
end;

// ---------------------------------------------------------------------------
// Rozmiar
// ---------------------------------------------------------------------------

// Rozmiar naturalny jako liczby zmiennoprzecinkowe. Wartosci w procentach
// daja przy oknie 0x0 rozmiar 0 - wtedy z viewBox; gdy i jego brak, 512.
function NaturalSize(const ASvg: ISkSVGDOM): TSizeF;
var
  VB: TRectF;
begin
  Result := ASvg.Root.GetIntrinsicSize(TSizeF.Create(0, 0), 96);
  if (Result.Width <= 0) or (Result.Height <= 0) then
  begin
    if ASvg.Root.TryGetViewBox(VB) and (VB.Width > 0) and (VB.Height > 0) then
    begin
      if (Result.Width <= 0) and (Result.Height <= 0) then
        Result := TSizeF.Create(VB.Width, VB.Height)
      else if Result.Width <= 0 then
        Result.Width := Result.Height * VB.Width / VB.Height
      else
        Result.Height := Result.Width * VB.Height / VB.Width;
    end
    else
    begin
      if Result.Width <= 0 then Result.Width := 512;
      if Result.Height <= 0 then Result.Height := 512;
    end;
  end;
end;

// ---------------------------------------------------------------------------
// Sceny: drzewa Skii + wlasny odczyt bardzo dlugich sciezek
// ---------------------------------------------------------------------------
// Parser danych sciezki w Skii (atrybut d) pracuje w czasie kwadratowym wzgledem
// dlugosci jednej sciezki: plik z wektoryzowanego zdjecia (kilka MB, sciezki po
// ~1,7 MB) czyta sie pol minuty. Takie sciezki (>= cSvgBigPath znakow) czyta
// wiec ten modul sam (liniowo), a rysuje przez Skie. Dokument jest ciety na
// odcinki miedzy dlugimi sciezkami: kazdy odcinek to zwykle drzewo Skii (z tymi
// samymi otwartymi grupami), a sciezki rysowane sa miedzy nimi w tej samej
// kolejnosci. Gdy plik ma cos, czego nie umiem odtworzyc (gradienty, maski,
// obrysy dlugich sciezek, przezroczystosc grup...), uzywane jest zwykle drzewo.

const
  cSvgBigPath = 100000;

type
  TAff = record
    A, B, C, D, E, F: Double;
  end;

  TSvgBigPath = record
    Path: ISkPath;
    Color: TAlphaColor;
    Matrix: TAff;
  end;

  ISvgScene = interface
    function Natural: TSizeF;
    procedure Draw(const ACanvas: ISkCanvas; const ASize: TSizeF);
  end;

  TSvgScene = class(TInterfacedObject, ISvgScene)
  private
    FDoms: TArray<ISkSVGDOM>;
    FBigs: TArray<TSvgBigPath>;
  public
    constructor Create(const ADoms: TArray<ISkSVGDOM>; const ABigs: TArray<TSvgBigPath>);
    function Natural: TSizeF;
    procedure Draw(const ACanvas: ISkCanvas; const ASize: TSizeF);
  end;

  TTagRec = record
    Name, Text: string;
  end;

constructor TSvgScene.Create(const ADoms: TArray<ISkSVGDOM>;
  const ABigs: TArray<TSvgBigPath>);
begin
  inherited Create;
  FDoms := ADoms;
  FBigs := ABigs;
end;

function TSvgScene.Natural: TSizeF;
begin
  Result := NaturalSize(FDoms[0]);
end;

procedure TSvgScene.Draw(const ACanvas: ISkCanvas; const ASize: TSizeF);
var
  I: Integer;
  Paint: ISkPaint;
  M: TMatrix;
  S96, S90: TSizeF;
begin
  for I := 0 to High(FDoms) do
  begin
    if FDoms[I] <> nil then
    begin
      FDoms[I].SetContainerSize(ASize);
      // Skia rysuje width/height w mm, cm, in, pt przy 90 dpi, a rozmiar
      // naturalny (NaturalSize) liczony jest przy 96 dpi - plik w mm wychodzil
      // o 6% za maly z bialym marginesem (2026-12-15, zapis SVG w mm). Dla px
      // i procentow oba rozmiary rowne - skala 1.
      S96 := FDoms[I].Root.GetIntrinsicSize(ASize, 96);
      S90 := FDoms[I].Root.GetIntrinsicSize(ASize, 90);
      ACanvas.Save;
      try
        if (S90.Width > 0) and (S90.Height > 0) and (S96.Width > 0) and (S96.Height > 0) then
          ACanvas.Scale(S96.Width / S90.Width, S96.Height / S90.Height);
        FDoms[I].Render(ACanvas);
      finally
        ACanvas.Restore;
      end;
    end;
    if (I <= High(FBigs)) and (FBigs[I].Path <> nil) then
    begin
      Paint := TSkPaint.Create;
      Paint.AntiAlias := True;
      Paint.Color := FBigs[I].Color;
      M := TMatrix.Identity;
      M.m11 := FBigs[I].Matrix.A;
      M.m12 := FBigs[I].Matrix.B;
      M.m21 := FBigs[I].Matrix.C;
      M.m22 := FBigs[I].Matrix.D;
      M.m31 := FBigs[I].Matrix.E;
      M.m32 := FBigs[I].Matrix.F;
      ACanvas.Save;
      try
        ACanvas.Concat(M);
        ACanvas.DrawPath(FBigs[I].Path, Paint);
      finally
        ACanvas.Restore;
      end;
    end;
  end;
end;

function AffIdentity: TAff;
begin
  Result.A := 1;
  Result.B := 0;
  Result.C := 0;
  Result.D := 1;
  Result.E := 0;
  Result.F := 0;
end;

// P . C: najpierw C, potem P (zapis macierzowy SVG)
function AffMul(const P, C: TAff): TAff;
begin
  Result.A := P.A * C.A + P.C * C.B;
  Result.B := P.B * C.A + P.D * C.B;
  Result.C := P.A * C.C + P.C * C.D;
  Result.D := P.B * C.C + P.D * C.D;
  Result.E := P.A * C.E + P.C * C.F + P.E;
  Result.F := P.B * C.E + P.D * C.F + P.F;
end;

// Wartosc wlasciwosci z style="" albo z atrybutu znacznika.
function TagProp(const ATag, AName: string; out AValue: string): Boolean;
var
  M, St: TMatch;
begin
  Result := False;
  AValue := '';
  St := TRegEx.Match(ATag, '(?<![\w:-])style\s*=\s*"([^"]*)"', [roIgnoreCase]);
  if St.Success then
  begin
    M := TRegEx.Match(St.Groups[1].Value,
      '(?:^|;)\s*' + AName + '\s*:\s*([^;]*)', [roIgnoreCase]);
    if M.Success then
    begin
      AValue := Trim(M.Groups[1].Value);
      Exit(True);
    end;
  end;
  M := TRegEx.Match(ATag, '(?<![\w:-])' + AName + '\s*=\s*"([^"]*)"', [roIgnoreCase]);
  if M.Success then
  begin
    AValue := Trim(M.Groups[1].Value);
    Result := True;
  end;
end;

function ParseSvgNumbers(const AText: string; out AValues: TArray<Double>): Boolean;
var
  Parts: TArray<string>;
  I, N: Integer;
  V: Double;
begin
  Result := False;
  Parts := TRegEx.Split(Trim(AText), '[\s,]+');
  SetLength(AValues, Length(Parts));
  N := 0;
  for I := 0 to High(Parts) do
  begin
    if Parts[I] = '' then Continue;
    if not TryStrToFloat(Parts[I], V, TFormatSettings.Invariant) then Exit;
    AValues[N] := V;
    Inc(N);
  end;
  SetLength(AValues, N);
  Result := True;
end;

// Atrybut transform (matrix, translate, scale, rotate, skewX, skewY); brak
// atrybutu = tozsamosc; False - zapis nieznany.
function ParseSvgTransform(const ATag: string; out AAff: TAff): Boolean;
var
  Value, Fn: string;
  M: TMatch;
  V: TArray<Double>;
  T: TAff;
  R: Double;
begin
  AAff := AffIdentity;
  Result := True;
  if not TagProp(ATag, 'transform', Value) then Exit;
  Result := False;
  M := TRegEx.Match(Value, '([A-Za-z]+)\s*\(([^)]*)\)');
  while M.Success do
  begin
    Fn := LowerCase(M.Groups[1].Value);
    if not ParseSvgNumbers(M.Groups[2].Value, V) then Exit;
    T := AffIdentity;
    if (Fn = 'matrix') and (Length(V) = 6) then
    begin
      T.A := V[0];
      T.B := V[1];
      T.C := V[2];
      T.D := V[3];
      T.E := V[4];
      T.F := V[5];
    end
    else if (Fn = 'translate') and (Length(V) in [1, 2]) then
    begin
      T.E := V[0];
      if Length(V) = 2 then T.F := V[1];
    end
    else if (Fn = 'scale') and (Length(V) in [1, 2]) then
    begin
      T.A := V[0];
      if Length(V) = 2 then T.D := V[1] else T.D := V[0];
    end
    else if (Fn = 'rotate') and (Length(V) in [1, 3]) then
    begin
      R := V[0] * Pi / 180;
      T.A := Cos(R);
      T.B := Sin(R);
      T.C := -Sin(R);
      T.D := Cos(R);
      if Length(V) = 3 then
      begin
        T.E := V[1] - T.A * V[1] - T.C * V[2];
        T.F := V[2] - T.B * V[1] - T.D * V[2];
      end;
    end
    else if (Fn = 'skewx') and (Length(V) = 1) then
      T.C := Tan(V[0] * Pi / 180)
    else if (Fn = 'skewy') and (Length(V) = 1) then
      T.B := Tan(V[0] * Pi / 180)
    else
      Exit;
    AAff := AffMul(AAff, T);
    M := M.NextMatch;
  end;
  Result := True;
end;

// Kolor SVG -> RGB; False dla zapisow, ktorych nie rozumiem (url(...), nazwy).
function ParseSvgRgb(const AValue: string; out R, G, B: Integer): Boolean;
var
  S: string;
  Parts: TArray<string>;

  function Chan(const T: string): Integer;
  var
    V: Double;
    X: string;
  begin
    X := Trim(T);
    if (X <> '') and (X[Length(X)] = '%') then
    begin
      if not TryStrToFloat(Copy(X, 1, Length(X) - 1), V, TFormatSettings.Invariant) then
        V := 0;
      Result := EnsureRange(Round(V * 2.55), 0, 255);
    end
    else
    begin
      if not TryStrToFloat(X, V, TFormatSettings.Invariant) then
        V := 0;
      Result := EnsureRange(Round(V), 0, 255);
    end;
  end;

begin
  Result := False;
  R := 0;
  G := 0;
  B := 0;
  S := LowerCase(Trim(AValue));
  if S = 'black' then
    Exit(True);
  if S = 'white' then
  begin
    R := 255;
    G := 255;
    B := 255;
    Exit(True);
  end;
  if (Length(S) = 4) and (S[1] = '#') then
  begin
    R := StrToIntDef('$' + S[2] + S[2], -1);
    G := StrToIntDef('$' + S[3] + S[3], -1);
    B := StrToIntDef('$' + S[4] + S[4], -1);
    Result := (R >= 0) and (G >= 0) and (B >= 0);
  end
  else if (Length(S) = 7) and (S[1] = '#') then
  begin
    R := StrToIntDef('$' + Copy(S, 2, 2), -1);
    G := StrToIntDef('$' + Copy(S, 4, 2), -1);
    B := StrToIntDef('$' + Copy(S, 6, 2), -1);
    Result := (R >= 0) and (G >= 0) and (B >= 0);
  end
  else if Copy(S, 1, 4) = 'rgb(' then
  begin
    Parts := Copy(S, 5, Length(S) - 5).Split([',']);
    if Length(Parts) <> 3 then Exit;
    R := Chan(Parts[0]);
    G := Chan(Parts[1]);
    B := Chan(Parts[2]);
    Result := True;
  end;
end;

// Liczba z danych sciezki; opuszcza separatory przed nia.
function PathNumber(const S: string; var I: Integer; out V: Double): Boolean;
var
  N, Start, Scale, Ex, Digits: Integer;
  Neg, ExNeg: Boolean;
  M: Double;
begin
  Result := False;
  V := 0;
  N := Length(S);
  while (I <= N) and CharInSet(S[I], [' ', ',', #9, #10, #13]) do
    Inc(I);
  if I > N then Exit;
  Neg := False;
  if S[I] = '-' then
  begin
    Neg := True;
    Inc(I);
  end
  else if S[I] = '+' then
    Inc(I);
  M := 0;
  Digits := 0;
  Scale := 0;
  while (I <= N) and (S[I] >= '0') and (S[I] <= '9') do
  begin
    M := M * 10 + (Ord(S[I]) - 48);
    Inc(Digits);
    Inc(I);
  end;
  if (I <= N) and (S[I] = '.') then
  begin
    Inc(I);
    while (I <= N) and (S[I] >= '0') and (S[I] <= '9') do
    begin
      M := M * 10 + (Ord(S[I]) - 48);
      Dec(Scale);
      Inc(Digits);
      Inc(I);
    end;
  end;
  if Digits = 0 then Exit;
  if (I <= N) and CharInSet(S[I], ['e', 'E']) then
  begin
    Start := I;
    Inc(I);
    ExNeg := False;
    if (I <= N) and (S[I] = '-') then
    begin
      ExNeg := True;
      Inc(I);
    end
    else if (I <= N) and (S[I] = '+') then
      Inc(I);
    if (I <= N) and (S[I] >= '0') and (S[I] <= '9') then
    begin
      Ex := 0;
      while (I <= N) and (S[I] >= '0') and (S[I] <= '9') do
      begin
        if Ex < 10000 then Ex := Ex * 10 + (Ord(S[I]) - 48);
        Inc(I);
      end;
      if ExNeg then Ex := -Ex;
      Inc(Scale, Ex);
    end
    else
      I := Start;
  end;
  if Scale <> 0 then
    M := M * IntPower(10, Scale);
  if Neg then M := -M;
  V := M;
  Result := True;
end;

function PathFlag(const S: string; var I: Integer; out V: Boolean): Boolean;
begin
  Result := False;
  V := False;
  while (I <= Length(S)) and CharInSet(S[I], [' ', ',', #9, #10, #13]) do
    Inc(I);
  if (I > Length(S)) or not CharInSet(S[I], ['0', '1']) then Exit;
  V := S[I] = '1';
  Inc(I);
  Result := True;
end;

// Dane sciezki SVG -> sciezka Skii (w czasie liniowym). False - zapis nieznany.
function BuildSvgPath(const D: string; AEvenOdd: Boolean; out APath: ISkPath): Boolean;
var
  B: ISkPathBuilder;
  I, N, K, Cnt: Integer;
  Cmd, Up, PrevUp: Char;
  Rel, LargeArc, Sweep: Boolean;
  V: array[0..6] of Double;
  Cx, Cy, Sx, Sy, Lx, Ly, X1, Y1: Double;
begin
  Result := False;
  APath := nil;
  N := Length(D);
  I := 1;
  if AEvenOdd then
    B := TSkPathBuilder.Create(TSkPathFillType.EvenOdd)
  else
    B := TSkPathBuilder.Create(TSkPathFillType.Winding);
  Cmd := #0;
  PrevUp := #0;
  LargeArc := False;
  Sweep := False;
  Cx := 0;
  Cy := 0;
  Sx := 0;
  Sy := 0;
  Lx := 0;
  Ly := 0;
  while True do
  begin
    while (I <= N) and CharInSet(D[I], [' ', ',', #9, #10, #13]) do
      Inc(I);
    if I > N then Break;
    if CharInSet(D[I], ['A'..'Z', 'a'..'z']) then
    begin
      Cmd := D[I];
      Inc(I);
    end
    else if Cmd = #0 then
      Exit;
    Up := UpCase(Cmd);
    Rel := Cmd <> Up;
    case Up of
      'Z':
        begin
          B.Close;
          Cx := Sx;
          Cy := Sy;
          PrevUp := 'Z';
          Cmd := #0;
          Continue;
        end;
      'M', 'L', 'T': Cnt := 2;
      'H', 'V': Cnt := 1;
      'C': Cnt := 6;
      'S', 'Q': Cnt := 4;
      'A': Cnt := 7;
    else
      Exit;
    end;
    for K := 0 to Cnt - 1 do
    begin
      if (Up = 'A') and (K = 3) then
      begin
        if not PathFlag(D, I, LargeArc) then Exit;
        V[K] := 0;
      end
      else if (Up = 'A') and (K = 4) then
      begin
        if not PathFlag(D, I, Sweep) then Exit;
        V[K] := 0;
      end
      else if not PathNumber(D, I, V[K]) then
        Exit;
    end;
    case Up of
      'M':
        begin
          if Rel then begin V[0] := V[0] + Cx; V[1] := V[1] + Cy; end;
          B.MoveTo(Single(V[0]), Single(V[1]));
          Cx := V[0];
          Cy := V[1];
          Sx := Cx;
          Sy := Cy;
          if Rel then Cmd := 'l' else Cmd := 'L';
        end;
      'L':
        begin
          if Rel then begin V[0] := V[0] + Cx; V[1] := V[1] + Cy; end;
          B.LineTo(Single(V[0]), Single(V[1]));
          Cx := V[0];
          Cy := V[1];
        end;
      'H':
        begin
          if Rel then V[0] := V[0] + Cx;
          B.LineTo(Single(V[0]), Single(Cy));
          Cx := V[0];
        end;
      'V':
        begin
          if Rel then V[0] := V[0] + Cy;
          B.LineTo(Single(Cx), Single(V[0]));
          Cy := V[0];
        end;
      'C':
        begin
          if Rel then
            for K := 0 to 2 do
            begin
              V[K * 2] := V[K * 2] + Cx;
              V[K * 2 + 1] := V[K * 2 + 1] + Cy;
            end;
          B.CubicTo(Single(V[0]), Single(V[1]), Single(V[2]), Single(V[3]),
            Single(V[4]), Single(V[5]));
          Lx := V[2];
          Ly := V[3];
          Cx := V[4];
          Cy := V[5];
        end;
      'S':
        begin
          if Rel then
            for K := 0 to 1 do
            begin
              V[K * 2] := V[K * 2] + Cx;
              V[K * 2 + 1] := V[K * 2 + 1] + Cy;
            end;
          if (PrevUp = 'C') or (PrevUp = 'S') then
          begin
            X1 := 2 * Cx - Lx;
            Y1 := 2 * Cy - Ly;
          end
          else
          begin
            X1 := Cx;
            Y1 := Cy;
          end;
          B.CubicTo(Single(X1), Single(Y1), Single(V[0]), Single(V[1]),
            Single(V[2]), Single(V[3]));
          Lx := V[0];
          Ly := V[1];
          Cx := V[2];
          Cy := V[3];
        end;
      'Q':
        begin
          if Rel then
            for K := 0 to 1 do
            begin
              V[K * 2] := V[K * 2] + Cx;
              V[K * 2 + 1] := V[K * 2 + 1] + Cy;
            end;
          B.QuadTo(Single(V[0]), Single(V[1]), Single(V[2]), Single(V[3]));
          Lx := V[0];
          Ly := V[1];
          Cx := V[2];
          Cy := V[3];
        end;
      'T':
        begin
          if Rel then begin V[0] := V[0] + Cx; V[1] := V[1] + Cy; end;
          if (PrevUp = 'Q') or (PrevUp = 'T') then
          begin
            X1 := 2 * Cx - Lx;
            Y1 := 2 * Cy - Ly;
          end
          else
          begin
            X1 := Cx;
            Y1 := Cy;
          end;
          B.QuadTo(Single(X1), Single(Y1), Single(V[0]), Single(V[1]));
          Lx := X1;
          Ly := Y1;
          Cx := V[0];
          Cy := V[1];
        end;
      'A':
        begin
          if Rel then begin V[5] := V[5] + Cx; V[6] := V[6] + Cy; end;
          if (V[0] = 0) or (V[1] = 0) then
            B.LineTo(Single(V[5]), Single(V[6]))
          else
            B.ArcTo(TPointF.Create(Single(Abs(V[0])), Single(Abs(V[1]))), Single(V[2]),
              TSkPathArcSize(Ord(LargeArc)), TSkPathDirection(1 - Ord(Sweep)),
              TPointF.Create(Single(V[5]), Single(V[6])));
          Cx := V[5];
          Cy := V[6];
        end;
    end;
    PrevUp := Up;
  end;
  APath := B.Snapshot;
  Result := True;
end;

// Ciecie dokumentu na odcinki wokol dlugich sciezek (patrz opis sekcji).
// nil - dokument bez dlugich sciezek albo z czyms, czego nie odtworze.
function BuildBigScene(const AText: string): ISvgScene;
const
  Forbidden: array[0..11] of string = ('url(', '<use', '<clippath', '<mask',
    '<filter', '<style', '<lineargradient', '<radialgradient', '<pattern',
    '<symbol', '<image', '<switch');
var
  BS, BE, DS, DE: TArray<Integer>;
  NB, P, E, TS, TE, K, I, J, SegFrom, SegTo: Integer;
  Stack: TList<TTagRec>;
  Anc: TArray<TArray<TTagRec>>;
  Segs: TArray<string>;
  Body, Prefix, Suffix, LowS, Own, Dstr, Value, Nm: string;
  Tag: TMatch;
  Rec: TTagRec;
  Doms: TArray<ISkSVGDOM>;
  Bigs: TArray<TSvgBigPath>;
  Size: TSizeF;
  Tags: TArray<string>;
  Nums: TArray<Double>;
  Aff, Part: TAff;
  Sc, Op, FillOp: Double;
  R, G, B, Alpha: Integer;
  Hidden, EvenOdd, Found: Boolean;
  Path: ISkPath;
begin
  Result := nil;
  NB := 0;
  P := 1;
  while True do
  begin
    P := PosEx('d="', AText, P);
    if P = 0 then Break;
    E := PosEx('"', AText, P + 3);
    if E = 0 then Break;
    if (E - P > cSvgBigPath) and (P > 1) and
       CharInSet(AText[P - 1], [' ', #9, #10, #13]) then
    begin
      TS := P;
      while (TS > 0) and (AText[TS] <> '<') do
        Dec(TS);
      TE := PosEx('>', AText, E);
      if (TS < 1) or (TE = 0) or (Copy(AText, TS, 5) <> '<path') or
         (AText[TE - 1] <> '/') then
        Exit;
      SetLength(BS, NB + 1);
      SetLength(BE, NB + 1);
      SetLength(DS, NB + 1);
      SetLength(DE, NB + 1);
      BS[NB] := TS;
      BE[NB] := TE;
      DS[NB] := P;
      DE[NB] := E;
      Inc(NB);
      P := TE;
    end
    else
      P := E + 1;
  end;
  if NB = 0 then Exit;

  Stack := TList<TTagRec>.Create;
  try
    SetLength(Segs, NB + 1);
    SetLength(Anc, NB);
    SegFrom := 1;
    for K := 0 to NB do
    begin
      if K < NB then SegTo := BS[K] - 1 else SegTo := Length(AText);
      Body := Copy(AText, SegFrom, SegTo - SegFrom + 1);
      LowS := LowerCase(Body);
      for I := Low(Forbidden) to High(Forbidden) do
        if Pos(Forbidden[I], LowS) > 0 then Exit;
      Prefix := '';
      for I := 0 to Stack.Count - 1 do
        Prefix := Prefix + Stack[I].Text;
      Tag := TRegEx.Match(Body, '<(/?)([A-Za-z_][^\s/>]*)([^>]*)>');
      while Tag.Success do
      begin
        Value := Tag.Groups[3].Value;
        if Tag.Groups[1].Value = '/' then
        begin
          Nm := Tag.Groups[2].Value;
          J := Stack.Count - 1;
          while (J >= 0) and (Stack[J].Name <> Nm) do
            Dec(J);
          if J >= 0 then
            Stack.DeleteRange(J, Stack.Count - J);
        end
        else if (Value <> '') and (Value[Length(Value)] = '/') then
          // znacznik pusty - bez wplywu na stos
        else
        begin
          Rec.Name := Tag.Groups[2].Value;
          Rec.Text := Tag.Value;
          Stack.Add(Rec);
        end;
        Tag := Tag.NextMatch;
      end;
      Suffix := '';
      if K < NB then
        for I := Stack.Count - 1 downto 0 do
          Suffix := Suffix + '</' + Stack[I].Name + '>';
      if (K > 0) and (Trim(Body) = '') then
        Segs[K] := ''
      else
        Segs[K] := Prefix + Body + Suffix;
      if K < NB then
      begin
        SetLength(Anc[K], Stack.Count);
        for I := 0 to Stack.Count - 1 do
          Anc[K][I] := Stack[I];
        SegFrom := BE[K] + 1;
      end;
    end;
  finally
    Stack.Free;
  end;

  SetLength(Doms, NB + 1);
  for K := 0 to NB do
    if Segs[K] <> '' then
    begin
      Doms[K] := DomFromText(Segs[K]);
      if Doms[K] = nil then Exit;
    end;
  if Doms[0] = nil then Exit;
  Size := NaturalSize(Doms[0]);

  SetLength(Bigs, NB);
  for K := 0 to NB - 1 do
  begin
    if Length(Anc[K]) = 0 then Exit;
    Nm := LowerCase(Anc[K][0].Name);
    if (Nm <> 'svg') and not Nm.EndsWith(':svg') then Exit;
    for I := 1 to High(Anc[K]) do
      if LowerCase(Anc[K][I].Name) <> 'g' then Exit;
    Own := Copy(AText, BS[K], DS[K] - BS[K]) + Copy(AText, DE[K] + 1, BE[K] - DE[K]);
    // znaczniki od najblizszego: wlasny, potem grupy, na koncu <svg>
    SetLength(Tags, Length(Anc[K]) + 1);
    Tags[0] := Own;
    for I := 1 to Length(Anc[K]) do
      Tags[I] := Anc[K][Length(Anc[K]) - I].Text;
    for I := 0 to High(Tags) do
    begin
      LowS := LowerCase(Tags[I]);
      if (Pos('clip-path', LowS) > 0) or (Pos('mask', LowS) > 0) or
         (Pos('filter', LowS) > 0) or (Pos('url(', LowS) > 0) then
        Exit;
    end;

    // obrys dlugiej sciezki nie jest obslugiwany
    for I := 0 to High(Tags) do
      if TagProp(Tags[I], 'stroke', Value) then
      begin
        if (Value <> '') and (LowerCase(Value) <> 'none') then Exit;
        Break;
      end;
    // krycie grup (opacity) zmienia wynik inaczej niz mnozenie - nie odtwarzam
    for I := 1 to High(Tags) do
      if TagProp(Tags[I], 'opacity', Value) and (Value <> '1') then Exit;
    Hidden := False;
    for I := 0 to High(Tags) do
      if TagProp(Tags[I], 'display', Value) and (LowerCase(Value) = 'none') then
        Hidden := True;
    Op := 1;
    if TagProp(Own, 'opacity', Value) and
       not TryStrToFloat(Value, Op, TFormatSettings.Invariant) then Exit;
    FillOp := 1;
    for I := 0 to High(Tags) do
      if TagProp(Tags[I], 'fill-opacity', Value) then
      begin
        if not TryStrToFloat(Value, FillOp, TFormatSettings.Invariant) then Exit;
        Break;
      end;
    EvenOdd := False;
    for I := 0 to High(Tags) do
      if TagProp(Tags[I], 'fill-rule', Value) then
      begin
        EvenOdd := LowerCase(Value) = 'evenodd';
        Break;
      end;
    Found := False;
    for I := 0 to High(Tags) do
      if TagProp(Tags[I], 'fill', Value) then
      begin
        Found := True;
        Break;
      end;
    if not Found then Value := '#000000';

    Bigs[K].Path := nil;
    if Hidden or (LowerCase(Value) = 'none') then Continue;
    if not ParseSvgRgb(Value, R, G, B) then Exit;
    Alpha := EnsureRange(Round(255 * Op * FillOp), 0, 255);
    Bigs[K].Color := TAlphaColor((Cardinal(Alpha) shl 24) or (Cardinal(R) shl 16) or
      (Cardinal(G) shl 8) or Cardinal(B));

    // macierz: odwzorowanie viewBox -> rozmiar, grupy od zewnetrznej, wlasna
    Aff := AffIdentity;
    if TagProp(Anc[K][0].Text, 'preserveAspectRatio', Value) and
       (LowerCase(Value) <> 'xmidymid') and (LowerCase(Value) <> 'xmidymid meet') then
      Exit;
    if TagProp(Anc[K][0].Text, 'viewBox', Value) and ParseSvgNumbers(Value, Nums) and
       (Length(Nums) = 4) and (Nums[2] > 0) and (Nums[3] > 0) then
    begin
      Sc := Min(Size.Width / Nums[2], Size.Height / Nums[3]);
      Aff.A := Sc;
      Aff.D := Sc;
      Aff.E := (Size.Width - Nums[2] * Sc) / 2 - Nums[0] * Sc;
      Aff.F := (Size.Height - Nums[3] * Sc) / 2 - Nums[1] * Sc;
    end;
    for I := 1 to High(Anc[K]) do
    begin
      if not ParseSvgTransform(Anc[K][I].Text, Part) then Exit;
      Aff := AffMul(Aff, Part);
    end;
    if not ParseSvgTransform(Own, Part) then Exit;
    Aff := AffMul(Aff, Part);
    Bigs[K].Matrix := Aff;

    Dstr := Copy(AText, DS[K] + 3, DE[K] - DS[K] - 3);
    if not BuildSvgPath(Dstr, EvenOdd, Path) then Exit;
    Bigs[K].Path := Path;
  end;
  Result := TSvgScene.Create(Doms, Bigs);
end;

function LoadSvgSceneUncached(const APath: string; AStrokes, AFills: Boolean): ISvgScene;
var
  Text: string;
  Dom: ISkSVGDOM;
  Doms: TArray<ISkSVGDOM>;
begin
  Result := nil;
  try
    Text := TransformSvgText(ReadSvgBytes(APath), AStrokes, AFills);
    Result := BuildBigScene(Text);
    if Result <> nil then Exit;
    Dom := DomFromText(Text);
    if Dom = nil then Exit;
    SetLength(Doms, 1);
    Doms[0] := Dom;
    Result := TSvgScene.Create(Doms, nil);
  except
    Result := nil;
  end;
end;

type
  TSvgSceneCacheEntry = record
    Path: string;
    Stamp: TDateTime;
    Strokes, Fills: Boolean;
    Scene: ISvgScene;
  end;

var
  gSvgSceneCache: array[0..2] of TSvgSceneCacheEntry;
  gSvgSceneNext: Integer;

// Wczytanie i parsowanie duzego SVG (kilka MB) trwa dlugo, a jeden plik jest
// potrzebny kilka razy (informacje, miniatura, rozmiar, render, render z
// liniami i bez), wiec ostatnie trzy sceny sa pamietane. Klucz: plik, data
// zapisu i to, co wycina tekst (obrysy, ciemne wypelnienia).
function LoadSvgScene(const APath: string; AStrokes, AFills: Boolean): ISvgScene;
var
  I: Integer;
  KStamp: TDateTime;
begin
  if not FileAge(APath, KStamp) then
    KStamp := 0;
  for I := Low(gSvgSceneCache) to High(gSvgSceneCache) do
    with gSvgSceneCache[I] do
      if (Scene <> nil) and SameText(Path, APath) and (Stamp = KStamp) and
         (Strokes = AStrokes) and (Fills = AFills) then
        Exit(Scene);
  Result := LoadSvgSceneUncached(APath, AStrokes, AFills);
  if Result = nil then Exit;
  with gSvgSceneCache[gSvgSceneNext] do
  begin
    Path := APath;
    Stamp := KStamp;
    Strokes := AStrokes;
    Fills := AFills;
    Scene := Result;
  end;
  gSvgSceneNext := (gSvgSceneNext + 1) mod Length(gSvgSceneCache);
end;

procedure ClampSvgSize(var W, H: Integer);
var
  K: Double;
begin
  if W < 1 then W := 1;
  if H < 1 then H := 1;
  if (W > cSvgMaxSide) or (H > cSvgMaxSide) then
  begin
    K := cSvgMaxSide / Max(W, H);
    W := Max(1, Round(W * K));
    H := Max(1, Round(H * K));
  end;
  if Int64(W) * H > cSvgMaxPixels then
  begin
    K := Sqrt(cSvgMaxPixels / (Int64(W) * H));
    W := Max(1, Trunc(W * K));
    H := Max(1, Trunc(H * K));
  end;
end;

procedure DefaultSvgSize(var W, H: Integer);
var
  K: Double;
begin
  if (W < 1) or (H < 1) or (Max(W, H) >= cSvgDefaultSide) then Exit;
  K := cSvgDefaultSide / Max(W, H);
  W := Max(1, Round(W * K));
  H := Max(1, Round(H * K));
  ClampSvgSize(W, H);
end;

// Dlugosc z atrybutu width/height w pikselach (96 dpi); False dla procentow,
// em/ex i niepoprawnych zapisow.
function ParseSvgLength(const AText: string; out AValue: Double): Boolean;
var
  S, U: string;
  I: Integer;
begin
  Result := False;
  S := Trim(AText);
  I := 1;
  while (I <= Length(S)) and (CharInSet(S[I], ['0'..'9', '+', '-', '.']) or
    (CharInSet(S[I], ['e', 'E']) and (I < Length(S)) and
     CharInSet(S[I + 1], ['0'..'9', '+', '-']))) do
    Inc(I);
  if not TryStrToFloat(Copy(S, 1, I - 1), AValue, TFormatSettings.Invariant) then
    Exit;
  U := LowerCase(Trim(Copy(S, I, MaxInt)));
  if (U = '') or (U = 'px') then
  else if U = 'in' then AValue := AValue * 96
  else if U = 'cm' then AValue := AValue * 96 / 2.54
  else if U = 'mm' then AValue := AValue * 96 / 25.4
  else if U = 'pt' then AValue := AValue * 4 / 3
  else if U = 'pc' then AValue := AValue * 16
  else Exit;
  Result := AValue > 0;
end;

// Rozmiar naturalny z samego znacznika <svg ...> (pierwsze 64 KB pliku), bez
// parsowania calego dokumentu - przy kilkumegabajtowym pliku to sekundy.
// False - nalezy uzyc drzewa Skii.
function TryReadSvgHeaderSize(const APath: string; out AW, AH: Double): Boolean;
var
  FS: TFileStream;
  Buf: TBytes;
  N, I: Integer;
  Text, Tag: string;
  M: TMatch;
  VW, VH: Double;
  HasVB, HasW, HasH: Boolean;
  Parts: TArray<string>;

  function Attr(const AName: string): string;
  var
    A: TMatch;
  begin
    A := TRegEx.Match(Tag, '(?<![\w:-])' + AName + '\s*=\s*["'']([^"'']*)["'']',
      [roIgnoreCase]);
    if A.Success then Result := A.Groups[1].Value else Result := '';
  end;

begin
  Result := False;
  AW := 0;
  AH := 0;
  try
    FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
    try
      SetLength(Buf, Min(FS.Size, 65536));
      if Length(Buf) = 0 then Exit;
      N := FS.Read(Buf[0], Length(Buf));
    finally
      FS.Free;
    end;
    SetLength(Text, N);
    for I := 0 to N - 1 do
      Text[I + 1] := Char(Buf[I]);
    M := TRegEx.Match(Text, '<svg\b[^>]*>', [roIgnoreCase]);
    if not M.Success then Exit;
    Tag := M.Value;
    HasVB := False;
    VW := 0;
    VH := 0;
    Parts := TRegEx.Split(Trim(Attr('viewBox')), '[\s,]+');
    if (Length(Parts) = 4) and
       TryStrToFloat(Parts[2], VW, TFormatSettings.Invariant) and
       TryStrToFloat(Parts[3], VH, TFormatSettings.Invariant) and
       (VW > 0) and (VH > 0) then
      HasVB := True;
    HasW := ParseSvgLength(Attr('width'), AW);
    HasH := ParseSvgLength(Attr('height'), AH);
    if HasW and HasH then
      Result := True
    else if HasVB then
    begin
      if HasW then
        AH := AW * VH / VW
      else if HasH then
        AW := AH * VW / VH
      else
      begin
        AW := VW;
        AH := VH;
      end;
      Result := True;
    end;
  except
    Result := False;
  end;
end;

function ReadSvgSize(const APath: string; out W, H: Integer): Boolean;
var
  Scene: ISvgScene;
  Size: TSizeF;
  HW, HH: Double;
begin
  W := 0;
  H := 0;
  if TryReadSvgHeaderSize(APath, HW, HH) then
  begin
    W := Max(1, Round(HW));
    H := Max(1, Round(HH));
    ClampSvgSize(W, H);
    Exit(True);
  end;
  Scene := LoadSvgScene(APath, False, False);
  Result := Scene <> nil;
  if not Result then Exit;
  Size := Scene.Natural;
  W := Max(1, Round(Size.Width));
  H := Max(1, Round(Size.Height));
  ClampSvgSize(W, H);
end;

// Render do tablicy pikseli BGRA (alfa premultiplikowana) na przezroczystym
// tle; rysunek w rozmiarze ASize skalowany do W x H. nil - blad.
function RenderSvgPixels(const ASvg: ISvgScene; const ASize: TSizeF;
  W, H: Integer): TArray<Cardinal>;
var
  Surface: ISkSurface;
  Info: TSkImageInfo;
begin
  Result := nil;
  Surface := TSkSurface.MakeRaster(W, H);
  if Surface = nil then Exit;
  Surface.Canvas.Clear(TAlphaColors.Null);
  Surface.Canvas.Scale(W / ASize.Width, H / ASize.Height);
  ASvg.Draw(Surface.Canvas, ASize);
  Surface.Flush;
  Info := TSkImageInfo.Create(W, H, TSkColorType.BGRA8888, TSkAlphaType.Premul);
  SetLength(Result, W * H);
  if not Surface.MakeImageSnapshot.ReadPixels(Info, @Result[0], W * 4) then
    Result := nil;
end;

// Domyslna grubosc linii do wyciecia (jako promien R = polowa grubosci, px):
// ok. 0,8% dluzszego boku, czyli kontur ilustracji grubosci ~1,6% boku jest
// jeszcze granica miedzy kolorami, a grubsze ciemne plamy (dach, szyby, cienie)
// zostaja jako grafika.
function SuggestSvgGap(const APath: string; W, H: Integer): Integer;
begin
  Result := EnsureRange(Round(Max(W, H) * 0.008), 2, SvgMaxGap(W, H));
end;

function SvgMaxGap(W, H: Integer): Integer;
begin
  Result := Max(cSvgMinMaxGap, Round(Max(W, H) * 0.02));
end;

// ---------------------------------------------------------------------------
// Miejsca po usunietych liniach
// ---------------------------------------------------------------------------

// Rozszerzenie (AErode = False) albo erozja maski 0/1 oknem (2R+1) x (2R+1),
// w czasie niezaleznym od R (sumy prefiksowe). Przy erozji obszar poza
// obrazem nie obniza wyniku, wiec ksztalty przy krawedzi sie nie zjadaja.
procedure BoxFilter(var AMask: TBytes; W, H, R: Integer; AErode: Boolean);
var
  Tmp: TBytes;
  Pre: TArray<Integer>;
  X, Y, A, B, S: Integer;
begin
  if R < 1 then Exit;
  SetLength(Tmp, Length(AMask));
  SetLength(Pre, Max(W, H) + 1);
  for Y := 0 to H - 1 do
  begin
    Pre[0] := 0;
    for X := 0 to W - 1 do
      Pre[X + 1] := Pre[X] + AMask[Y * W + X];
    for X := 0 to W - 1 do
    begin
      A := Max(0, X - R);
      B := Min(W - 1, X + R);
      S := Pre[B + 1] - Pre[A];
      if AErode then
        Tmp[Y * W + X] := Byte(Ord(S = B - A + 1))
      else
        Tmp[Y * W + X] := Byte(Ord(S > 0));
    end;
  end;
  for X := 0 to W - 1 do
  begin
    Pre[0] := 0;
    for Y := 0 to H - 1 do
      Pre[Y + 1] := Pre[Y] + Tmp[Y * W + X];
    for Y := 0 to H - 1 do
    begin
      A := Max(0, Y - R);
      B := Min(H - 1, Y + R);
      S := Pre[B + 1] - Pre[A];
      if AErode then
        AMask[Y * W + X] := Byte(Ord(S = B - A + 1))
      else
        AMask[Y * W + X] := Byte(Ord(S > 0));
    end;
  end;
end;

procedure PushIndex(var AList: TArray<Integer>; var ACount: Integer; AValue: Integer);
begin
  if ACount = Length(AList) then
    SetLength(AList, Max(1024, Length(AList) * 2));
  AList[ACount] := AValue;
  Inc(ACount);
end;

// APxB: render bez linii, APxA: render z liniami (BGRA, alfa premultiplikowana).
// Maska M = piksele, w ktorych usuniete elementy zmieniaja obraz (kolor albo
// krycie A wyraznie rozni sie od B). Z M wycinane sa tylko linie CIENKIE:
// 1. otwarcie maski o R (erozja + rozszerzenie) zostawia miejsca, w ktorych
//    miesci sie kwadrat (2R+1) - grube plamy (dach, szyby, cienie);
// 2. z nich odpadaja male spojne skupiska (skrzyzowania linii, gesta kratka) -
//    wielkosc ponizej cSvgMinGraphic * R * R pikseli, o ile nie jest wyraznie
//    gruba (miesci sie w niej kwadrat o 1/3 wiekszy od okna);
// 3. reszta (grube plamy) jest brana z oryginalu A jako grafika.
// Cienkie linie (do ok. 2R px) zostaja takie, jak w B (kolor pod linia); tam,
// gdzie pod nia nic nie ma, dostaja kolor najblizszej plamy - rozchodzenie
// warstwami o 1 px, R warstw (kolejka, czas liniowy). Krycie takiego piksela
// zostaje z A, wiec zewnetrzny kontur jest wygladzony, a tlo poza rysunkiem
// sie nie rozlewa. Nie dosiegniete miejsca zostaja takie jak w B.
// ARestore: skad wracaja grube plamy (zwykle A; przy "usun tez ciemne
// wypelnienia" - render bez ciemnych wypelnien, ale z obrysami).
// ARemoveDark: gruba plama, w ktorej ARestore nie rozni sie od B (usuniete
// ciemne wypelnienie, nie gruby obrys), staje sie papierem (przezroczysta,
// na bialym tle biala). Wczesniej brala to, co lezy pod nia w rysunku - np.
// ciemny dach dostawal kolor nieba z tla (2026-12-13).
procedure FillSvgGaps(var APxB: TArray<Cardinal>; const APxA, ARestore: TArray<Cardinal>;
  W, H, R: Integer; ARemoveDark: Boolean);
var
  N, I, J, K, X, Y, Q, Layer, MinArea: Integer;
  State, Mask, Thick, Core, Visited: TBytes;
  Comp, Cur, Nxt: TArray<Integer>;
  CompN, Head, CurN, NxtN: Integer;
  Sure: Boolean;
  AlphaA, AlphaB, P, PA, PB, Bl, Gr, Rd: Cardinal;
  D: Integer;

  // sasiad (4-spojnosc) o numerze 0..3 piksela J; -1 gdy poza obrazem
  function Neighbour(AIndex, AX, AY, ADir: Integer): Integer;
  begin
    Result := -1;
    case ADir of
      0: if AX > 0 then Result := AIndex - 1;
      1: if AX < W - 1 then Result := AIndex + 1;
      2: if AY > 0 then Result := AIndex - W;
      3: if AY < H - 1 then Result := AIndex + W;
    end;
  end;

begin
  N := W * H;
  if (R < 1) or (N < 1) or (Length(APxB) <> N) or (Length(APxA) <> N) or
     (Length(ARestore) <> N) then Exit;

  // maska z roznicy KOLORU, nie samego krycia: pod czarnym konturem sa zwykle
  // warstwy z kolorem (tlo, sciany), wiec po jego usunieciu krycie sie nie
  // zmienia, a kolor tak
  SetLength(Mask, N);
  for I := 0 to N - 1 do
  begin
    PA := APxA[I];
    PB := APxB[I];
    D := Abs(Integer(PA shr 24) - Integer(PB shr 24)) +
      Abs(Integer((PA shr 16) and $FF) - Integer((PB shr 16) and $FF)) +
      Abs(Integer((PA shr 8) and $FF) - Integer((PB shr 8) and $FF)) +
      Abs(Integer(PA and $FF) - Integer(PB and $FF));
    if D > 60 then
      Mask[I] := 1;
  end;

  // grube plamy: otwarcie, potem odrzucenie malych skupisk
  Thick := Copy(Mask);
  BoxFilter(Thick, W, H, R, True);
  BoxFilter(Thick, W, H, R, False);
  MinArea := Min(High(Integer) div 2, cSvgMinGraphic * R * R);
  // plamy wyraznie grubsze od progu (okno o 1/3 wieksze) to grafika bez wzgledu
  // na pole: np. maly, ale gruby luk czy szyba
  Core := Copy(Mask);
  BoxFilter(Core, W, H, R + Max(1, R div 3), True);
  SetLength(Visited, N);
  SetLength(Comp, 1024);
  for I := 0 to N - 1 do
    if (Thick[I] = 1) and (Visited[I] = 0) then
    begin
      CompN := 0;
      Head := 0;
      Sure := False;
      Visited[I] := 1;
      PushIndex(Comp, CompN, I);
      while Head < CompN do
      begin
        J := Comp[Head];
        Inc(Head);
        if Core[J] = 1 then Sure := True;
        X := J mod W;
        Y := J div W;
        for K := 0 to 3 do
        begin
          Q := Neighbour(J, X, Y, K);
          if (Q >= 0) and (Thick[Q] = 1) and (Visited[Q] = 0) then
          begin
            Visited[Q] := 1;
            PushIndex(Comp, CompN, Q);
          end;
        end;
      end;
      if (CompN < MinArea) and not Sure then
        for Head := 0 to CompN - 1 do
          Thick[Comp[Head]] := 0;
    end;
  Visited := nil;
  Comp := nil;

  // 0 - do wypelnienia (cienka linia bez koloru pod spodem), 1 - kolor znany,
  // 3 - pomijany. Pod cienka linia zwykle lezy kolor ilustracji (wypelnienia
  // sa rysowane pod konturem), wiec cienkie miejsca z kryjacym kolorem w B
  // zostaja takie, jak w B: drzwi pod czarna belka zostaja drzwiami, a nie
  // dostaja koloru sasiedniej szyby. Z sasiadow wypelniane sa tylko miejsca,
  // gdzie pod linia nie ma nic (B przezroczyste albo wygladzone).
  SetLength(State, N);
  for I := 0 to N - 1 do
  begin
    AlphaB := APxB[I] shr 24;
    if (Mask[I] = 1) and (Thick[I] = 0) and (AlphaB < 255) then
      State[I] := 0
    else if (AlphaB = 255) and ((Mask[I] = 0) or (Thick[I] = 0)) then
      State[I] := 1
    else
      State[I] := 3;
  end;

  // kolejka: zrodla to znane piksele przylegajace do pikseli do wypelnienia
  CurN := 0;
  for I := 0 to N - 1 do
    if State[I] = 1 then
    begin
      X := I mod W;
      Y := I div W;
      for K := 0 to 3 do
      begin
        Q := Neighbour(I, X, Y, K);
        if (Q >= 0) and (State[Q] = 0) then
        begin
          PushIndex(Cur, CurN, I);
          Break;
        end;
      end;
    end;
  for Layer := 1 to R do
  begin
    if CurN = 0 then Break;
    NxtN := 0;
    for K := 0 to CurN - 1 do
    begin
      J := Cur[K];
      X := J mod W;
      Y := J div W;
      for D := 0 to 3 do
      begin
        Q := Neighbour(J, X, Y, D);
        if (Q >= 0) and (State[Q] = 0) then
        begin
          APxB[Q] := APxB[J];
          State[Q] := 1;
          PushIndex(Nxt, NxtN, Q);
        end;
      end;
    end;
    Comp := Cur;
    Cur := Nxt;
    Nxt := Comp;
    CurN := NxtN;
  end;

  for I := 0 to N - 1 do
    if Mask[I] = 1 then
    begin
      if Thick[I] = 1 then
      begin
        // gruba plama: grafika; przy ARemoveDark bez grubego obrysu - papier
        PA := ARestore[I];
        PB := APxB[I];
        D := Abs(Integer(PA shr 24) - Integer(PB shr 24)) +
          Abs(Integer((PA shr 16) and $FF) - Integer((PB shr 16) and $FF)) +
          Abs(Integer((PA shr 8) and $FF) - Integer((PB shr 8) and $FF)) +
          Abs(Integer(PA and $FF) - Integer(PB and $FF));
        if ARemoveDark and (D <= 60) then
          APxB[I] := 0
        else
          APxB[I] := PA;
      end
      else if State[I] = 1 then
      begin
        // kolor z sasiada, krycie z oryginalu
        AlphaA := APxA[I] shr 24;
        P := APxB[I];
        Bl := ((P and $FF) * AlphaA + 127) div 255;
        Gr := (((P shr 8) and $FF) * AlphaA + 127) div 255;
        Rd := (((P shr 16) and $FF) * AlphaA + 127) div 255;
        APxB[I] := (AlphaA shl 24) or (Rd shl 16) or (Gr shl 8) or Bl;
      end;
    end;
end;

// Obraz z alfa na bialym tle (premultiplikowane: kanal + (255 - alfa)).
procedure FlattenOnWhite(var APx: TArray<Cardinal>);
var
  I: Integer;
  P, A, Bl, Gr, Rd: Cardinal;
begin
  for I := 0 to High(APx) do
  begin
    P := APx[I];
    A := P shr 24;
    if A = 255 then Continue;
    Bl := Min(255, (P and $FF) + (255 - A));
    Gr := Min(255, ((P shr 8) and $FF) + (255 - A));
    Rd := Min(255, ((P shr 16) and $FF) + (255 - A));
    APx[I] := $FF000000 or (Rd shl 16) or (Gr shl 8) or Bl;
  end;
end;

// ---------------------------------------------------------------------------
// Render
// ---------------------------------------------------------------------------

function RenderSvgPng(const APath: string; W, H: Integer;
  const AOpts: TSvgOptions): TBytes;
var
  Svg, SvgA, SvgC: ISvgScene;
  Surface: ISkSurface;
  Img: ISkImage;
  Size: TSizeF;
  Info: TSkImageInfo;
  PxA, PxB, PxC: TArray<Cardinal>;
begin
  Result := nil;
  ClampSvgSize(W, H);
  if AOpts.RemoveLines then
  begin
    // rendery na przezroczystym tle: B - bez linii (obrysy i ciemne
    // wypelnienia usuniete), A - oryginal; opcjonalnie C - tylko bez ciemnych
    // wypelnien (obrysy zostaja). Cienkie linie (obrysy i wypelnienia) wycina
    // sie z B, grube ciemne plamy wracaja z A (z C, gdy wybrano usuniecie
    // tez ciemnych wypelnien - wtedy zostaja tylko grube obrysy). Miejsca po
    // liniach bez koloru pod spodem wypelnia kolor sasiednich plam; tlo na koncu
    Svg := LoadSvgScene(APath, True, True);
    SvgA := LoadSvgScene(APath, False, False);
    if (Svg = nil) or (SvgA = nil) then Exit;
    Size := SvgA.Natural;
    PxB := RenderSvgPixels(Svg, Size, W, H);
    PxA := RenderSvgPixels(SvgA, Size, W, H);
    if (PxB = nil) or (PxA = nil) then Exit;
    if AOpts.RemoveDark then
    begin
      SvgC := LoadSvgScene(APath, False, True);
      if SvgC = nil then Exit;
      PxC := RenderSvgPixels(SvgC, Size, W, H);
      if PxC = nil then Exit;
    end
    else
      PxC := PxA;
    FillSvgGaps(PxB, PxA, PxC, W, H, EnsureRange(AOpts.Gap, 1, SvgMaxGap(W, H)),
      AOpts.RemoveDark);
    PxA := nil;
    PxC := nil;
    if not AOpts.Transparent then
      FlattenOnWhite(PxB);
    Info := TSkImageInfo.Create(W, H, TSkColorType.BGRA8888, TSkAlphaType.Premul);
    Img := TSkImage.MakeRasterCopy(Info, @PxB[0], W * 4);
  end
  else
  begin
    Svg := LoadSvgScene(APath, False, False);
    if Svg = nil then Exit;
    Size := Svg.Natural;
    Surface := TSkSurface.MakeRaster(W, H);
    if Surface = nil then Exit;
    if AOpts.Transparent then
      Surface.Canvas.Clear(TAlphaColors.Null)
    else
      Surface.Canvas.Clear(TAlphaColors.White);
    // rysunek w rozmiarze naturalnym, skalowany do W x H (osobno w poziomie
    // i w pionie - okno trzyma proporcje, gdy uzytkownik tego chce)
    Surface.Canvas.Scale(W / Size.Width, H / Size.Height);
    Svg.Draw(Surface.Canvas, Size);
    Surface.Flush;
    Img := Surface.MakeImageSnapshot;
  end;
  Result := Img.Encode(TSkEncodedImageFormat.Png, 100);
end;

end.
