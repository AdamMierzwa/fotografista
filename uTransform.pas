unit uTransform;

interface

uses
  Winapi.Windows, Winapi.GDIPAPI, Winapi.GDIPOBJ,
  System.SysUtils, System.Math, System.Types, Vcl.Graphics;

type
  TQuad = array[0..3] of TPointF;
  // Metoda probkowania w oknie Zmiana rozmiaru (tylko ImageResizeSampled)
  TResampleMethod = (rsmNearest, rsmBilinear, rsmBicubic, rsmLanczos);

procedure StraightenCropRect(W, H: Integer; AngleDeg: Double; out Crop: TRect);
procedure RotateAndCrop(Bmp: TBitmap; AngleDeg: Double);
// Obrot o dowolny kat (2026-12-20). Geometria: OW x OH = obraz obrocony
// w calosci; Crop = czesc do zostawienia (Expand: cale OW x OH, inaczej
// najwiekszy prostokat bez pustych rogow, wysrodkowany).
procedure RotateGeometry(W, H: Integer; AngleDeg: Double; Expand: Boolean;
  out OW, OH: Integer; out Crop: TRect);
// Bitmapa 24-bit obrocona wokol srodka, od razu przycieta do Crop; poza
// obrazem kolor Fill. Wrap = krawedzie obrazu probkowane z odbicia (bez
// ciemnej obwodki przy interpolacji).
function RotateRender(Src: TBitmap; AngleDeg: Double; OW, OH: Integer;
  const Crop: TRect; Fill: TColor; Wrap: Boolean): TBitmap;
// Maska 8-bit (nil = cala 255) obrocona jak RotateRender; poza obrazem 0.
// Hard = progowanie 0/255 (maska ochronna, dawna alfa).
function RotateMask8(Mask: TBitmap; W, H: Integer; AngleDeg: Double;
  OW, OH: Integer; const Crop: TRect; Hard, Wrap: Boolean): TBitmap;
procedure ImageResize(Bmp: TBitmap; NewW, NewH: Integer; Smooth: Boolean = False);
procedure ImageResizeSampled(Bmp: TBitmap; NewW, NewH: Integer;
  Method: TResampleMethod);
procedure ImageResizeCrop(Bmp: TBitmap; TargetW, TargetH, Corner: Integer);
procedure ImageTile(Bmp: TBitmap; TargetW, TargetH: Integer;
  TileW: Integer = 0; TileH: Integer = 0);
procedure PerspectiveOutputSize(const Quad: TQuad; out OutW, OutH: Integer);
function QuadIsConvex(const Q: TQuad): Boolean;
function PerspectiveWarp(Src: TBitmap; const Quad: TQuad; OutW, OutH: Integer): TBitmap;
// Wymazane piksele (Mask = 0) nie dalej niz Radius od widocznych dostaja kolor
// najblizszych widocznych; dalsze zostaja. Mask: pf8bit albo szara pf24bit.
// Bez tego interpolacja mieszala brzeg obiektu z kolorem ukrytym pod wymazaniem.
procedure FillErasedEdge(Bmp, Mask: TBitmap; Radius: Integer);
// Proc (geometria: rozmiar, obrot, perspektywa) na obrazie i jego masce
// przezroczystosci pf8bit; wynik = nowa maska (0..255, miekki brzeg). Radius =
// zasieg interpolacji w pikselach zrodla. Kolor ukryty pod wymazaniem zostaje
// (pedzel przywracania).
function TransformMasked(Bmp, Mask: TBitmap; Radius: Integer;
  const Proc: TProc<TBitmap>): TBitmap;
// Radius dla zmniejszenia SrcW x SrcH do NewW x NewH (Lanczos: 3 piksele wyniku)
function ResizeRadius(SrcW, SrcH, NewW, NewH: Integer): Integer;

implementation

uses
  GR32, GR32_Resamplers;

// Prostokat wycinany po obrocie o maly kat, we wspolrzednych obrazu W x H.
// Zwykle zdjecia: wzor jak zawsze (makra). Bardzo szerokie i bardzo wysokie
// obrazy (z boku zostalaby najwyzej polowa) dawniej nie byly przycinane
// i zostawaly czarne rogi - tam wzor z RotateGeometry (2026-12-27).
procedure StraightenCropRect(W, H: Integer; AngleDeg: Double; out Crop: TRect);
var
  Rad, AbsCos, AbsSin, Cos2, IW, IH: Double;
  X, Y, CW, CH, OW, OH: Integer;
begin
  Rad := AngleDeg * Pi / 180.0;
  AbsCos := Abs(Cos(Rad));
  AbsSin := Abs(Sin(Rad));
  Cos2 := Cos(2 * Rad);
  if Abs(Cos2) > 0.01 then
  begin
    IW := (W * AbsCos - H * AbsSin) / Cos2;
    IH := (H * AbsCos - W * AbsSin) / Cos2;
    if (IW > W * 0.5) and (IH > H * 0.5) then
    begin
      X := Integer(Trunc((W - IW) / 2));
      Y := Integer(Trunc((H - IH) / 2));
      CW := Max(1, Min(Integer(Trunc(IW)), W - X));
      CH := Max(1, Min(Integer(Trunc(IH)), H - Y));
      Crop := Rect(X, Y, X + CW, Y + CH);
      Exit;
    end;
  end;
  RotateGeometry(W, H, AngleDeg, False, OW, OH, Crop);
  CW := Min(Crop.Width, W);
  CH := Min(Crop.Height, H);
  X := (W - CW) div 2;
  Y := (H - CH) div 2;
  Crop := Rect(X, Y, X + CW, Y + CH);
end;

procedure RotateAndCrop(Bmp: TBitmap; AngleDeg: Double);
const
  // powielony brzeg wokol zdjecia: wycinany prostokat przez zaokraglenie
  // wystaje rogami o ulamek piksela za krawedz i lapal czarne tlo (2026-12-27)
  cEdge = 2.0;
var
  SrcGP: TGPBitmap;
  G: TGPGraphics;
  Attr: TGPImageAttributes;
  RotM: TGPMatrix;
  W, H: Integer;
  Crop: TRect;
  CW, CH, CropX, CropY: Integer;
  RotBmp: TBitmap;
  Y: Integer;
  SrcRow, DstRow: PByte;
begin
  if (Bmp = nil) or (Bmp.Width = 0) or (Bmp.Height = 0) or (AngleDeg = 0) then Exit;

  W := Bmp.Width;
  H := Bmp.Height;

  // 1. Zabezpieczamy format 24-bit
  Bmp.PixelFormat := pf24bit;

  // 2. Obrót GDI+ w czystym, pełnym wymiarze (maksymalna ostrość interpolacji)
  RotBmp := TBitmap.Create;
  try
    RotBmp.PixelFormat := pf24bit;
    RotBmp.SetSize(W, H);

    SrcGP := TGPBitmap.Create(Bmp.Handle, Bmp.Palette);
    try
      G := TGPGraphics.Create(RotBmp.Canvas.Handle);
      try
        // Interpolacja wysokiej jakości bez sztucznych przesunięć
        G.SetInterpolationMode(InterpolationModeHighQualityBilinear);
        G.Clear(MakeColor(255, 0, 0, 0));

        RotM := TGPMatrix.Create;
        try
          RotM.RotateAt(AngleDeg, MakePoint(W / 2.0, H / 2.0));
          G.SetTransform(RotM);
          Attr := TGPImageAttributes.Create;
          try
            Attr.SetWrapMode(WrapModeTileFlipXY);
            G.DrawImage(SrcGP,
              Winapi.GDIPAPI.MakeRect(-cEdge, -cEdge, W + 2 * cEdge, H + 2 * cEdge),
              -cEdge, -cEdge, W + 2 * cEdge, H + 2 * cEdge, UnitPixel, Attr);
          finally
            Attr.Free;
          end;
        finally
          RotM.Free;
        end;
      finally
        G.Free;
      end;
    finally
      SrcGP.Free;
    end;

    // 3. Wyliczenie czystego docięcia (Inscribed Rectangle)
    StraightenCropRect(W, H, AngleDeg, Crop);
    CropX := Crop.Left;
    CropY := Crop.Top;
    CW := Crop.Width;
    CH := Crop.Height;

    // 4. Jeśli trzeba przyciąć - po prostu przepisujemy szybkim Move (bez ponownej interpolacji!)
    if (CW < W) or (CH < H) then
    begin
      Bmp.SetSize(CW, CH);
      Bmp.PixelFormat := pf24bit;

      for Y := 0 to CH - 1 do
      begin
        SrcRow := RotBmp.ScanLine[Y + CropY];
        DstRow := Bmp.ScanLine[Y];
        Move(SrcRow[CropX * 3], DstRow^, CW * 3);
      end;
    end
    else
    begin
      // Jeśli obrót nie wymagał docięcia, po prostu podmieniamy obrazek
      Bmp.Assign(RotBmp);
    end;

  finally
    RotBmp.Free;
  end;
end;

procedure RotateGeometry(W, H: Integer; AngleDeg: Double; Expand: Boolean;
  out OW, OH: Integer; out Crop: TRect);
var
  Rad, S, C, SL, SS, X, WR, HR, Cos2: Double;
  Wide: Boolean;
  CW, CH: Integer;
begin
  Rad := DegToRad(AngleDeg);
  S := Abs(Sin(Rad));
  C := Abs(Cos(Rad));
  OW := Max(1, Ceil(W * C + H * S - 1e-6));
  OH := Max(1, Ceil(W * S + H * C - 1e-6));
  if Expand then
  begin
    Crop := Rect(0, 0, OW, OH);
    Exit;
  end;
  // najwiekszy prostokat (osie poziome) wpisany w obrocony obraz; dla 90 i 180
  // stopni caly obraz. Dla malych katow ten sam wzor co RotateAndCrop.
  Wide := W >= H;
  if Wide then begin SL := W; SS := H; end
  else begin SL := H; SS := W; end;
  if (SS <= 2 * S * C * SL) or (Abs(S - C) < 1e-10) then
  begin
    X := 0.5 * SS;
    if Wide then begin WR := X / S; HR := X / C; end
    else begin WR := X / C; HR := X / S; end;
  end
  else
  begin
    Cos2 := C * C - S * S;
    WR := (W * C - H * S) / Cos2;
    HR := (H * C - W * S) / Cos2;
  end;
  CW := EnsureRange(Floor(WR + 1e-6), 1, OW);
  CH := EnsureRange(Floor(HR + 1e-6), 1, OH);
  Crop := Rect((OW - CW) div 2, (OH - CH) div 2,
    (OW - CW) div 2 + CW, (OH - CH) div 2 + CH);
end;

function RotateRender(Src: TBitmap; AngleDeg: Double; OW, OH: Integer;
  const Crop: TRect; Fill: TColor; Wrap: Boolean): TBitmap;
var
  SrcGP: TGPBitmap;
  G: TGPGraphics;
  M: TGPMatrix;
  Attr: TGPImageAttributes;
  W, H: Integer;
  RGB: Cardinal;
begin
  W := Src.Width;
  H := Src.Height;
  Src.PixelFormat := pf24bit;
  Result := TBitmap.Create;
  try
    Result.PixelFormat := pf24bit;
    Result.SetSize(Crop.Width, Crop.Height);
    RGB := ColorToRGB(Fill);
    SrcGP := TGPBitmap.Create(Src.Handle, Src.Palette);
    try
      G := TGPGraphics.Create(Result.Canvas.Handle);
      try
        G.SetInterpolationMode(InterpolationModeHighQualityBilinear);
        G.SetPixelOffsetMode(PixelOffsetModeHalf);
        G.Clear(MakeColor(255, GetRValue(RGB), GetGValue(RGB), GetBValue(RGB)));
        // srodek obrazu na srodku OW x OH, przesuniety o naroznik Crop
        M := TGPMatrix.Create;
        try
          M.Translate(OW / 2.0 - Crop.Left, OH / 2.0 - Crop.Top);
          M.Rotate(AngleDeg);
          M.Translate(-W / 2.0, -H / 2.0);
          G.SetTransform(M);
        finally
          M.Free;
        end;
        Attr := nil;
        if Wrap then
        begin
          Attr := TGPImageAttributes.Create;
          Attr.SetWrapMode(WrapModeTileFlipXY);
        end;
        try
          // GR32 tez ma MakeRect - jawnie wersja GDI+
          G.DrawImage(SrcGP, Winapi.GDIPAPI.MakeRect(0.0, 0.0, W, H), 0, 0, W, H,
            UnitPixel, Attr);
        finally
          Attr.Free;
        end;
      finally
        G.Free;
      end;
    finally
      SrcGP.Free;
    end;
  except
    Result.Free;
    raise;
  end;
end;

function RotateMask8(Mask: TBitmap; W, H: Integer; AngleDeg: Double;
  OW, OH: Integer; const Crop: TRect; Hard, Wrap: Boolean): TBitmap;
var
  Gray, Rot: TBitmap;
  X, Y: Integer;
  SrcRow, DstRow: PByte;
  V: Byte;
begin
  Gray := TBitmap.Create;
  try
    Gray.PixelFormat := pf24bit;
    Gray.SetSize(W, H);
    for Y := 0 to H - 1 do
    begin
      DstRow := Gray.ScanLine[Y];
      if Mask = nil then
        FillChar(DstRow^, W * 3, 255)
      else
      begin
        SrcRow := Mask.ScanLine[Y];
        for X := 0 to W - 1 do
        begin
          V := SrcRow[X];
          DstRow[X * 3] := V;
          DstRow[X * 3 + 1] := V;
          DstRow[X * 3 + 2] := V;
        end;
      end;
    end;
    Rot := RotateRender(Gray, AngleDeg, OW, OH, Crop, clBlack, Wrap);
  finally
    Gray.Free;
  end;
  try
    Result := TBitmap.Create;
    try
      Result.PixelFormat := pf8bit;
      Result.SetSize(Rot.Width, Rot.Height);
      for Y := 0 to Rot.Height - 1 do
      begin
        SrcRow := Rot.ScanLine[Y];
        DstRow := Result.ScanLine[Y];
        for X := 0 to Rot.Width - 1 do
        begin
          V := SrcRow[X * 3];
          if Hard then
            if V > 127 then V := 255 else V := 0;
          DstRow[X] := V;
        end;
      end;
    except
      Result.Free;
      raise;
    end;
  finally
    Rot.Free;
  end;
end;

// Smooth = True: usrednianie pikseli (HALFTONE przez StretchBlt) - Zmiana
// rozmiaru, skalowanie wsadowe. Smooth = False (domyslnie): dotychczasowa
// sciezka StretchDraw, ktora VCL przestawia na STRETCH_DELETESCANS
// (Vcl.Graphics.pas:8459-8461) - zostaje dla stylow Komiksu, dopracowanych
// wizualnie na tym skalowaniu (decyzja wlasciciela 2026-10-24).
procedure ImageResize(Bmp: TBitmap; NewW, NewH: Integer; Smooth: Boolean = False);
var
  Tmp: TBitmap;
begin
  if (Bmp = nil) or (Bmp.Width = 0) or (Bmp.Height = 0) then Exit;
  if (NewW < 1) or (NewH < 1) then Exit;
  if (NewW = Bmp.Width) and (NewH = Bmp.Height) then Exit;

  Tmp := TBitmap.Create;
  try
    Tmp.PixelFormat := pf24bit;
    Tmp.SetSize(NewW, NewH);
    // Lock obu plocien (2026-10-23): ImageResize wola tez watek roboczy
    // Komiksu (TComicWorker). Bez blokady FreeMemoryContexts w watku glownym
    // (Vcl.Graphics.pas, pomija tylko plotna z TryLock = False) zwalnia DC
    // w trakcie rysowania - zawieszenie przy ruchu myszy. W watku glownym
    // blokada nic nie zmienia.
    Tmp.Canvas.Lock;
    Bmp.Canvas.Lock;
    try
      SetStretchBltMode(Tmp.Canvas.Handle, HALFTONE);
      if Smooth then
      begin
        SetBrushOrgEx(Tmp.Canvas.Handle, 0, 0, nil);
        StretchBlt(Tmp.Canvas.Handle, 0, 0, NewW, NewH,
          Bmp.Canvas.Handle, 0, 0, Bmp.Width, Bmp.Height, SRCCOPY);
      end
      else
        Tmp.Canvas.StretchDraw(Rect(0, 0, NewW, NewH), Bmp);
    finally
      Bmp.Canvas.Unlock;
      Tmp.Canvas.Unlock;
    end;
    Bmp.Assign(Tmp);
  finally
    Tmp.Free;
  end;
end;

// Zmiana rozmiaru z wybrana metoda probkowania (Graphics32). Uzywa jej tylko
// okno Zmiana rozmiaru; makra i wsad zostaja na ImageResize (wynik bez zmian).
// Konwersja TBitmap<->TBitmap32 jak w uConvolution.BoxBlur. Resampler nalezy
// do Src32 (TCustomResampler.Create(ABitmap)), kernel do resamplera - zwalnia
// je Src32.Free.
procedure ImageResizeSampled(Bmp: TBitmap; NewW, NewH: Integer;
  Method: TResampleMethod);
var
  Src32, Dst32: TBitmap32;
  Sampler: TCustomResampler;
begin
  if (Bmp = nil) or (Bmp.Width = 0) or (Bmp.Height = 0) then Exit;
  if (NewW < 1) or (NewH < 1) then Exit;
  if (NewW = Bmp.Width) and (NewH = Bmp.Height) then Exit;

  Src32 := TBitmap32.Create;
  try
    Dst32 := TBitmap32.Create;
    try
      Src32.Assign(Bmp);
      case Method of
        rsmNearest:  Sampler := TNearestResampler.Create(Src32);
        rsmBilinear: Sampler := TLinearResampler.Create(Src32);
        rsmLanczos:
          begin
            Sampler := TKernelResampler.Create(Src32);
            TKernelResampler(Sampler).Kernel := TLanczosKernel.Create;
          end;
      else
        begin
          Sampler := TKernelResampler.Create(Src32);
          TKernelResampler(Sampler).Kernel := TCubicKernel.Create;
        end;
      end;
      Dst32.SetSize(NewW, NewH);
      StretchTransfer(Dst32, Dst32.BoundsRect, Dst32.BoundsRect,
        Src32, Src32.BoundsRect, Sampler, dmOpaque);
      Bmp.Assign(Dst32);
      // Adapter stawia pf32bit; reszta programu czyta 3 bajty/piksel
      Bmp.PixelFormat := pf24bit;
    finally
      Dst32.Free;
    end;
  finally
    Src32.Free;
  end;
end;

procedure ImageResizeCrop(Bmp: TBitmap; TargetW, TargetH, Corner: Integer);
var
  Scale, SW, SH: Double;
  ScaledW, ScaledH, ExcessW, ExcessH, CropX, CropY: Integer;
  Scaled: TBitmap;
begin
  if (Bmp = nil) or (Bmp.Width = 0) or (Bmp.Height = 0) then Exit;
  if (TargetW < 1) or (TargetH < 1) then Exit;

  SW := TargetW / Bmp.Width;
  SH := TargetH / Bmp.Height;
  if SW > SH then Scale := SW else Scale := SH;

  ScaledW := Max(1, Round(Bmp.Width * Scale));
  ScaledH := Max(1, Round(Bmp.Height * Scale));
  ExcessW := ScaledW - TargetW;
  ExcessH := ScaledH - TargetH;

  case Corner of
    0: begin CropX := 0;           CropY := 0; end;
    1: begin CropX := ExcessW;     CropY := 0; end;
    2: begin CropX := 0;           CropY := ExcessH; end;
  else
    begin CropX := ExcessW;       CropY := ExcessH; end;
  end;

  if CropX < 0 then CropX := 0;
  if CropY < 0 then CropY := 0;

  Scaled := TBitmap.Create;
  try
    Scaled.PixelFormat := pf24bit;
    Scaled.SetSize(ScaledW, ScaledH);
    // StretchBlt, nie StretchDraw - patrz ImageResize (usrednianie pikseli)
    SetStretchBltMode(Scaled.Canvas.Handle, HALFTONE);
    SetBrushOrgEx(Scaled.Canvas.Handle, 0, 0, nil);
    StretchBlt(Scaled.Canvas.Handle, 0, 0, ScaledW, ScaledH,
      Bmp.Canvas.Handle, 0, 0, Bmp.Width, Bmp.Height, SRCCOPY);

    Bmp.SetSize(TargetW, TargetH);
    Bmp.PixelFormat := pf24bit;
    BitBlt(Bmp.Canvas.Handle, 0, 0, TargetW, TargetH,
      Scaled.Canvas.Handle, CropX, CropY, SRCCOPY);
  finally
    Scaled.Free;
  end;
end;

// TileW/TileH < 1 = kafelek w rozmiarze oryginalu; inaczej obraz najpierw
// skalowany do TileW x TileH z usrednianiem pikseli (HALFTONE przez
// StretchBlt - nie StretchDraw, ktory VCL przestawia na STRETCH_DELETESCANS,
// Vcl.Graphics.pas:8459-8461). Nadmiar na prawej i dolnej krawedzi obciety.
procedure ImageTile(Bmp: TBitmap; TargetW, TargetH: Integer;
  TileW: Integer = 0; TileH: Integer = 0);
var
  X, Y, SrcW, SrcH: Integer;
  Tmp, Tile: TBitmap;
  SrcDC: HDC;
begin
  if (Bmp = nil) or (Bmp.Width = 0) or (Bmp.Height = 0) then Exit;
  if (TargetW < 1) or (TargetH < 1) then Exit;

  Tile := nil;
  Tmp := TBitmap.Create;
  try
    if (TileW >= 1) and (TileH >= 1) and
       ((TileW <> Bmp.Width) or (TileH <> Bmp.Height)) then
    begin
      Tile := TBitmap.Create;
      Tile.PixelFormat := pf24bit;
      Tile.SetSize(TileW, TileH);
      SetStretchBltMode(Tile.Canvas.Handle, HALFTONE);
      SetBrushOrgEx(Tile.Canvas.Handle, 0, 0, nil);
      StretchBlt(Tile.Canvas.Handle, 0, 0, TileW, TileH,
        Bmp.Canvas.Handle, 0, 0, Bmp.Width, Bmp.Height, SRCCOPY);
      SrcW := TileW;
      SrcH := TileH;
      SrcDC := Tile.Canvas.Handle;
    end
    else
    begin
      SrcW := Bmp.Width;
      SrcH := Bmp.Height;
      SrcDC := Bmp.Canvas.Handle;
    end;

    Tmp.PixelFormat := pf24bit;
    Tmp.SetSize(TargetW, TargetH);

    Y := 0;
    while Y < TargetH do
    begin
      X := 0;
      while X < TargetW do
      begin
        BitBlt(Tmp.Canvas.Handle, X, Y, SrcW, SrcH, SrcDC, 0, 0, SRCCOPY);
        Inc(X, SrcW);
      end;
      Inc(Y, SrcH);
    end;

    Bmp.Assign(Tmp);
  finally
    Tile.Free;
    Tmp.Free;
  end;
end;

procedure PerspectiveOutputSize(const Quad: TQuad;
  out OutW, OutH: Integer);
var
  TopLen, BotLen, LeftLen, RightLen: Double;
begin
  TopLen := Sqrt(Sqr(Quad[1].X - Quad[0].X) + Sqr(Quad[1].Y - Quad[0].Y));
  BotLen := Sqrt(Sqr(Quad[2].X - Quad[3].X) + Sqr(Quad[2].Y - Quad[3].Y));
  LeftLen := Sqrt(Sqr(Quad[3].X - Quad[0].X) + Sqr(Quad[3].Y - Quad[0].Y));
  RightLen := Sqrt(Sqr(Quad[2].X - Quad[1].X) + Sqr(Quad[2].Y - Quad[1].Y));

  OutW := Max(1, Round(Max(TopLen, BotLen)));
  OutH := Max(1, Round(Max(LeftLen, RightLen)));
end;

function QuadIsConvex(const Q: TQuad): Boolean;
var
  I, J, K: Integer;
  Cr: Double;
  HasPos, HasNeg: Boolean;
begin
  HasPos := False;
  HasNeg := False;
  for I := 0 to 3 do
  begin
    J := (I + 1) mod 4;
    K := (I + 2) mod 4;
    Cr := (Q[J].X - Q[I].X) * (Q[K].Y - Q[J].Y)
        - (Q[J].Y - Q[I].Y) * (Q[K].X - Q[J].X);
    if Abs(Cr) < 1.0 then Exit(False);
    if Cr > 0 then HasPos := True else HasNeg := True;
  end;
  Result := not (HasPos and HasNeg);
end;

// Quad w kolejności: lewy górny, prawy górny, prawy dolny, lewy dolny,
// we współrzędnych krawędzi pikseli (0..W, 0..H), a nie w indeksach pikseli (0..W-1).
function PerspectiveWarp(Src: TBitmap; const Quad: TQuad;
  OutW, OutH: Integer): TBitmap;
var
  SrcW, SrcH, X, Y, K, V8, I: Integer;
  IX0, IY0, IX1, IY1: Integer;
  DX1, DX2, DX3, DY1, DY2, DY3, Den: Double;
  mA, mB, mC, mD, mE, mF, mG, mH: Double;
  U, V, Denom, SX, SY, FX, FY, TVal: Double;
  Row0, Row1, DstRow, P00, P10, P01, P11, DP: PByte;
  Rows: array of PByte;
  Dst: TBitmap;
begin
  Result := nil;
  if Src = nil then Exit;
  SrcW := Src.Width;
  SrcH := Src.Height;
  if (SrcW = 0) or (SrcH = 0) then Exit;
  if (OutW < 1) or (OutH < 1) then Exit;
  if Src.PixelFormat <> pf24bit then Exit;
  if not QuadIsConvex(Quad) then Exit;

  DX1 := Quad[1].X - Quad[2].X;
  DX2 := Quad[3].X - Quad[2].X;
  DX3 := Quad[0].X - Quad[1].X + Quad[2].X - Quad[3].X;
  DY1 := Quad[1].Y - Quad[2].Y;
  DY2 := Quad[3].Y - Quad[2].Y;
  DY3 := Quad[0].Y - Quad[1].Y + Quad[2].Y - Quad[3].Y;

  if (Abs(DX3) < 1E-12) and (Abs(DY3) < 1E-12) then
  begin
    mA := Quad[1].X - Quad[0].X;
    mB := Quad[3].X - Quad[0].X;
    mC := Quad[0].X;
    mD := Quad[1].Y - Quad[0].Y;
    mE := Quad[3].Y - Quad[0].Y;
    mF := Quad[0].Y;
    mG := 0;
    mH := 0;
  end
  else
  begin
    Den := DX1 * DY2 - DX2 * DY1;
    if Abs(Den) < 1E-12 then Exit;
    mG := (DX3 * DY2 - DX2 * DY3) / Den;
    mH := (DX1 * DY3 - DX3 * DY1) / Den;
    mA := Quad[1].X - Quad[0].X + mG * Quad[1].X;
    mB := Quad[3].X - Quad[0].X + mH * Quad[3].X;
    mC := Quad[0].X;
    mD := Quad[1].Y - Quad[0].Y + mG * Quad[1].Y;
    mE := Quad[3].Y - Quad[0].Y + mH * Quad[3].Y;
    mF := Quad[0].Y;
  end;

  SetLength(Rows, SrcH);
  for I := 0 to SrcH - 1 do
    Rows[I] := Src.ScanLine[I];

  Dst := TBitmap.Create;
  try
    Dst.PixelFormat := pf24bit;
    Dst.SetSize(OutW, OutH);
    for Y := 0 to OutH - 1 do
    begin
      V := Y / OutH;
      DstRow := Dst.ScanLine[Y];
      for X := 0 to OutW - 1 do
      begin
        U := X / OutW;
        Denom := mG * U + mH * V + 1;
        if Abs(Denom) < 1E-12 then Denom := 1E-12;
        SX := (mA * U + mB * V + mC) / Denom;
        SY := (mD * U + mE * V + mF) / Denom;

        if SX < 0 then SX := 0
        else if SX > SrcW - 1 then SX := SrcW - 1;
        if SY < 0 then SY := 0
        else if SY > SrcH - 1 then SY := SrcH - 1;

        IX0 := Trunc(SX);
        IY0 := Trunc(SY);
        if IX0 > SrcW - 2 then IX0 := SrcW - 2;
        if IY0 > SrcH - 2 then IY0 := SrcH - 2;
        if IX0 < 0 then IX0 := 0;
        if IY0 < 0 then IY0 := 0;
        IX1 := IX0 + 1;
        IY1 := IY0 + 1;
        if IX1 > SrcW - 1 then IX1 := SrcW - 1;
        if IY1 > SrcH - 1 then IY1 := SrcH - 1;

        FX := SX - IX0;
        FY := SY - IY0;

        Row0 := Rows[IY0];
        Row1 := Rows[IY1];
        P00 := Row0;
        Inc(P00, IX0 * 3);
        P10 := Row0;
        Inc(P10, IX1 * 3);
        P01 := Row1;
        Inc(P01, IX0 * 3);
        P11 := Row1;
        Inc(P11, IX1 * 3);

        DP := DstRow;
        Inc(DP, X * 3);
        for K := 0 to 2 do
        begin
          TVal := P00[K] * (1 - FX) * (1 - FY)
            + P10[K] * FX * (1 - FY)
            + P01[K] * (1 - FX) * FY
            + P11[K] * FX * FY;
          V8 := Round(TVal);
          if V8 < 0 then V8 := 0
          else if V8 > 255 then V8 := 255;
          DP[K] := Byte(V8);
        end;
      end;
    end;
    Result := Dst;
  except
    Dst.Free;
    raise;
  end;
end;

procedure FillErasedEdge(Bmp, Mask: TBitmap; Radius: Integer);
const
  cDX: array[0..7] of Integer = (-1, 0, 1, -1, 1, -1, 0, 1);
  cDY: array[0..7] of Integer = (-1, -1, -1, 0, 0, 1, 1, 1);
var
  W, H, X, Y, NX, NY, I, K, R, Step, Cnt, NextCnt, N, SB, SG, SR: Integer;
  Rows: array of PByte;
  State: TBytes;               // 0 = wymazany, 1 = ma kolor, 2 = w kolejce
  Cur, Next: TArray<Integer>;
  MP, P: PByte;

  procedure Add(Idx: Integer);
  begin
    if NextCnt = Length(Next) then
      SetLength(Next, Max(1024, NextCnt * 2));
    Next[NextCnt] := Idx;
    Inc(NextCnt);
    State[Idx] := 2;
  end;

begin
  if (Bmp = nil) or (Mask = nil) or (Radius < 1) then Exit;
  W := Bmp.Width;
  H := Bmp.Height;
  if (W = 0) or (H = 0) or (Mask.Width <> W) or (Mask.Height <> H) or
     (Bmp.PixelFormat <> pf24bit) then Exit;
  if Mask.PixelFormat = pf8bit then Step := 1
  else if Mask.PixelFormat = pf24bit then Step := 3
  else Exit;

  SetLength(State, NativeInt(W) * H);
  Cnt := 0;
  for Y := 0 to H - 1 do
  begin
    MP := Mask.ScanLine[Y];
    for X := 0 to W - 1 do
      if MP[X * Step] <> 0 then
        State[Y * W + X] := 1
      else
        Inc(Cnt);
  end;
  if (Cnt = 0) or (Cnt = W * H) then Exit;

  SetLength(Rows, H);
  for Y := 0 to H - 1 do
    Rows[Y] := Bmp.ScanLine[Y];

  // pierwszy pas: wymazane tuz przy widocznych
  NextCnt := 0;
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
      if State[Y * W + X] = 0 then
        for K := 0 to 7 do
        begin
          NX := X + cDX[K];
          NY := Y + cDY[K];
          if (NX >= 0) and (NY >= 0) and (NX < W) and (NY < H) and
             (State[NY * W + NX] = 1) then
          begin
            Add(Y * W + X);
            Break;
          end;
        end;

  for R := 1 to Radius do
  begin
    if NextCnt = 0 then Break;
    Cur := Next;
    Cnt := NextCnt;
    Next := nil;
    NextCnt := 0;
    // kolor = srednia sasiadow z poprzednich pasow
    for I := 0 to Cnt - 1 do
    begin
      X := Cur[I] mod W;
      Y := Cur[I] div W;
      N := 0; SB := 0; SG := 0; SR := 0;
      for K := 0 to 7 do
      begin
        NX := X + cDX[K];
        NY := Y + cDY[K];
        if (NX >= 0) and (NY >= 0) and (NX < W) and (NY < H) and
           (State[NY * W + NX] = 1) then
        begin
          P := Rows[NY];
          Inc(P, NX * 3);
          Inc(SB, P[0]); Inc(SG, P[1]); Inc(SR, P[2]);
          Inc(N);
        end;
      end;
      if N > 0 then
      begin
        P := Rows[Y];
        Inc(P, X * 3);
        P[0] := (SB + N div 2) div N;
        P[1] := (SG + N div 2) div N;
        P[2] := (SR + N div 2) div N;
      end;
    end;
    for I := 0 to Cnt - 1 do
      State[Cur[I]] := 1;
    if R = Radius then Break;
    for I := 0 to Cnt - 1 do
    begin
      X := Cur[I] mod W;
      Y := Cur[I] div W;
      for K := 0 to 7 do
      begin
        NX := X + cDX[K];
        NY := Y + cDY[K];
        if (NX >= 0) and (NY >= 0) and (NX < W) and (NY < H) and
           (State[NY * W + NX] = 0) then
          Add(NY * W + NX);
      end;
    end;
  end;
end;

function TransformMasked(Bmp, Mask: TBitmap; Radius: Integer;
  const Proc: TProc<TBitmap>): TBitmap;
var
  Gray, Filled: TBitmap;
  X, Y: Integer;
  S, D, F: PByte;
  Opaque: Boolean;
begin
  Gray := nil;
  Filled := nil;
  Result := TBitmap.Create;
  try
    try
      Result.PixelFormat := pf8bit;
      Gray := TBitmap.Create;
      Gray.PixelFormat := pf24bit;
      Gray.SetSize(Mask.Width, Mask.Height);
      Opaque := True;
      for Y := 0 to Mask.Height - 1 do
      begin
        S := Mask.ScanLine[Y];
        D := Gray.ScanLine[Y];
        for X := 0 to Mask.Width - 1 do
        begin
          D[X * 3] := S[X];
          D[X * 3 + 1] := S[X];
          D[X * 3 + 2] := S[X];
          if S[X] <> 255 then Opaque := False;
        end;
      end;
      if Opaque then
      begin
        // nic nie wymazane: obraz jak bez maski
        Proc(Bmp);
        Result.SetSize(Bmp.Width, Bmp.Height);
        for Y := 0 to Result.Height - 1 do
          FillChar(Result.ScanLine[Y]^, Result.Width, 255);
        Exit;
      end;
      Proc(Gray);
      Filled := TBitmap.Create;
      Filled.Assign(Bmp);
      FillErasedEdge(Filled, Mask, Radius);
      Proc(Filled);
      Result.SetSize(Gray.Width, Gray.Height);
      Proc(Bmp);
      if (Filled.Width <> Bmp.Width) or (Filled.Height <> Bmp.Height) or
         (Gray.Width <> Bmp.Width) or (Gray.Height <> Bmp.Height) then
        raise Exception.Create('TransformMasked');
      for Y := 0 to Result.Height - 1 do
      begin
        S := Gray.ScanLine[Y];
        D := Result.ScanLine[Y];
        for X := 0 to Result.Width - 1 do
          D[X] := S[X * 3 + 1];
        S := Filled.ScanLine[Y];
        F := Bmp.ScanLine[Y];
        for X := 0 to Result.Width - 1 do
          if D[X] <> 0 then
          begin
            F[X * 3] := S[X * 3];
            F[X * 3 + 1] := S[X * 3 + 1];
            F[X * 3 + 2] := S[X * 3 + 2];
          end;
      end;
    except
      Result.Free;
      raise;
    end;
  finally
    Filled.Free;
    Gray.Free;
  end;
end;

function ResizeRadius(SrcW, SrcH, NewW, NewH: Integer): Integer;
begin
  Result := Ceil(3 * Max(1.0, Max(SrcW / Max(1, NewW), SrcH / Max(1, NewH)))) + 1;
end;

end.
