unit uRetroScreen;

// Ekran komputera (2026-12-28): ZX Spectrum i C64 z prawdziwymi ograniczeniami
// ekranu, nie tylko z paleta. ZX: 256 x 192, w polu 8 x 8 dwa kolory o tej samej
// jaskrawosci. C64 (tryb wielobarwny): 160 x 200 szerokich pikseli, w polu 4 x 8
// trzy dowolne kolory i jeden wspolny dla calego ekranu.
// Wymiary obrazu bez zmian: rosna piksele. Zdjecie miesci sie w ekranie w
// calosci. Siatka od rogu calego zdjecia, takze w zaznaczeniu (uEffectScale).
// Proby doboru kolorow: tools/tmp/pomysly_2.1/zx_proby.py i c64_proby.py.

interface

uses
  // Windows przed Graphics: TBitmap = Vcl.Graphics.TBitmap
  Winapi.Windows, System.SysUtils, System.Math, Vcl.Graphics;

type
  TRetroSpec = record
    ScreenW, ScreenH: Integer;   // ekran w pikselach kwadratowych
    PixelW: Integer;             // szerokosc piksela: 1 albo 2 (C64)
    BlockW: Integer;             // pole koloru: BlockW x 8 pikseli
    Shared: Boolean;             // True = 3 kolory + wspolny (C64), False = para (ZX)
    ChromaW: Double;             // waga barwy wobec jasnosci przy doborze kolorow
    Grain: Double;               // kara za widoczne ziarno (odlegle kolory w parze)
    Sat, Contrast: Double;       // wzmocnienie przed doborem
  end;

// DitherMode jak w ApplyC64: 0 = Floyd-Steinberg, 1 = bez, 2 = wzor.
// Dst = Src (efekt) albo mniejsza bitmapa podgladu (piksele ekranu usredniane).
procedure ApplyRetroScreen(Src, Dst: TBitmap; const PalR, PalG, PalB: array of Byte;
  const Spec: TRetroSpec; DitherMode: Integer);

// Ekran Amigi (2026-12-28): 0 = bez (Proc wprost na Dst), 1 = 320 x 256 (PAL),
// 2 = 640 x 512 (Double PAL). Zdjecie zmniejszone do ekranu (srednia), Proc
// (paleta albo HAM) na pikselach ekranu, potem te piksele powiekszone do
// wymiarow Dst z ostrymi krawedziami. Dst = Src (efekt) albo mniejsza bitmapa
// podgladu (przy 0 ma juz zawierac obraz). Src to zawsze cale zdjecie: efekty
// amigowe nie dostaja wycinka zaznaczenia (fMain.RunAmigaEffect).
procedure ApplyAmigaScreen(Src, Dst: TBitmap; ScreenNo: Integer;
  const Proc: TProc<TBitmap>);

// Ekran Macintosha (2026-12-28), jak wyzej: 0 = bez, 1 = 512 x 342 (pierwsze
// Macintoshe, czarno-biale), 2 = 640 x 480 (Macintosh II). Src moze byc wycinkiem zaznaczenia:
// piksele ekranu od rogu calego zdjecia i tej samej wielkosci (uEffectScale).
procedure ApplyMacScreen(Src, Dst: TBitmap; ScreenNo: Integer;
  const Proc: TProc<TBitmap>);

// Jeden ekran o podanych wymiarach (Game Boy, NES), poza tym jak ApplyMacScreen;
// UseScreen = False: Proc wprost na Dst.
procedure ApplyFixedScreen(Src, Dst: TBitmap; ScreenW, ScreenH: Integer;
  UseScreen: Boolean; const Proc: TProc<TBitmap>);

implementation

uses
  uEffectScale;

type
  PRGBTripleArray = ^TRGBTripleArray;
  TRGBTripleArray = array[0..MaxInt div SizeOf(TRGBTriple) - 1] of TRGBTriple;

// Dobor kolorow. FR/FG/FB = obraz W x H pikseli ekranu (0..255, zmieniany),
// C0/R0 = kolumna i wiersz ekranu pierwszego piksela. Wynik: numery kolorow.
procedure PickScreenColors(var FR, FG, FB: TArray<Double>; W, H, C0, R0: Integer;
  const PalR, PalG, PalB: array of Byte; BlockW: Integer; Shared: Boolean;
  ChromaW, Grain, Sat, Contrast: Double; DitherMode: Integer;
  var Idx: TArray<Integer>);
var
  NCol, NPair, NSet, PerSet, PairsPerSet, MaxN, I, J, K, L, P, Q, N, S: Integer;
  X, Y, X0, X1, Y0, Y1, BX, BY, BX0, BY0, BCols, BRows, BestSet, BestPair: Integer;
  BackCol, Off, Cell: Integer;
  Lum, U, V, Dy, Du, Dv, NN, TT, C, Sum, Best, R, G, B: Double;
  PY, PU, PV, PixY, PixU, PixV, Cost, Mix: TArray<Double>;
  PairI, PairJ, PairNo, SetCol, SetPair, Count, BlockSet, PixPos, Bayer: TArray<Integer>;
begin
  NCol := Length(PalR);
  SetLength(PY, NCol);
  SetLength(PU, NCol);
  SetLength(PV, NCol);
  for I := 0 to NCol - 1 do
  begin
    PY[I] := 0.299 * PalR[I] + 0.587 * PalG[I] + 0.114 * PalB[I];
    PU[I] := (-0.169 * PalR[I] - 0.331 * PalG[I] + 0.5 * PalB[I]) * ChromaW;
    PV[I] := (0.5 * PalR[I] - 0.419 * PalG[I] - 0.081 * PalB[I]) * ChromaW;
  end;
  SetLength(Bayer, 16);
  Bayer[0] := 0;   Bayer[1] := 8;   Bayer[2] := 2;   Bayer[3] := 10;
  Bayer[4] := 12;  Bayer[5] := 4;   Bayer[6] := 14;  Bayer[7] := 6;
  Bayer[8] := 3;   Bayer[9] := 11;  Bayer[10] := 1;  Bayer[11] := 9;
  Bayer[12] := 15; Bayer[13] := 7;  Bayer[14] := 13; Bayer[15] := 5;

  // pary kolorow; ZX: tylko w obrebie jednej jaskrawosci (0..7 i 8..15)
  SetLength(PairI, NCol * NCol);
  SetLength(PairJ, NCol * NCol);
  SetLength(PairNo, NCol * NCol);
  NPair := 0;
  for I := 0 to NCol - 2 do
    for J := I + 1 to NCol - 1 do
      if Shared or (I div 8 = J div 8) then
      begin
        PairI[NPair] := I;
        PairJ[NPair] := J;
        PairNo[I * NCol + J] := NPair;
        Inc(NPair);
      end;

  // wzmocnienie nasycenia i kontrastu, przy okazji licznik kolorow (wspolny C64)
  SetLength(Count, NCol);
  for I := 0 to W * H - 1 do
  begin
    Lum := 0.299 * FR[I] + 0.587 * FG[I] + 0.114 * FB[I];
    FR[I] := Max(0.0, Min(255.0, 128.0 + Contrast * (Lum + Sat * (FR[I] - Lum) - 128.0)));
    FG[I] := Max(0.0, Min(255.0, 128.0 + Contrast * (Lum + Sat * (FG[I] - Lum) - 128.0)));
    FB[I] := Max(0.0, Min(255.0, 128.0 + Contrast * (Lum + Sat * (FB[I] - Lum) - 128.0)));
    if Shared then
    begin
      Lum := 0.299 * FR[I] + 0.587 * FG[I] + 0.114 * FB[I];
      U := (-0.169 * FR[I] - 0.331 * FG[I] + 0.5 * FB[I]) * ChromaW;
      V := (0.5 * FR[I] - 0.419 * FG[I] - 0.081 * FB[I]) * ChromaW;
      Best := 1.0E30;
      K := 0;
      for J := 0 to NCol - 1 do
      begin
        C := Sqr(Lum - PY[J]) + Sqr(U - PU[J]) + Sqr(V - PV[J]);
        if C < Best then
        begin
          Best := C;
          K := J;
        end;
      end;
      Inc(Count[K]);
    end;
  end;

  // dozwolone zestawy kolorow jednego pola
  if Shared then
  begin
    PerSet := 4;
    PairsPerSet := 6;
    BackCol := 0;
    for I := 1 to NCol - 1 do
      if Count[I] > Count[BackCol] then BackCol := I;
    SetLength(SetCol, NCol * NCol * NCol * 4);
    SetLength(SetPair, NCol * NCol * NCol * 6);
    NSet := 0;
    for I := 0 to NCol - 3 do
      for J := I + 1 to NCol - 2 do
        for K := J + 1 to NCol - 1 do
          if (I <> BackCol) and (J <> BackCol) and (K <> BackCol) then
          begin
            Off := NSet * 4;
            SetCol[Off] := BackCol;
            SetCol[Off + 1] := I;
            SetCol[Off + 2] := J;
            SetCol[Off + 3] := K;
            Q := NSet * 6;
            for P := 0 to 2 do
              for L := P + 1 to 3 do
              begin
                SetPair[Q] := PairNo[Min(SetCol[Off + P], SetCol[Off + L]) * NCol +
                  Max(SetCol[Off + P], SetCol[Off + L])];
                Inc(Q);
              end;
            Inc(NSet);
          end;
  end
  else
  begin
    PerSet := 2;
    PairsPerSet := 1;
    NSet := NPair;
    SetLength(SetCol, NSet * 2);
    SetLength(SetPair, NSet);
    for S := 0 to NSet - 1 do
    begin
      SetCol[S * 2] := PairI[S];
      SetCol[S * 2 + 1] := PairJ[S];
      SetPair[S] := S;
    end;
  end;

  MaxN := BlockW * 8;
  SetLength(PixY, MaxN);
  SetLength(PixU, MaxN);
  SetLength(PixV, MaxN);
  SetLength(PixPos, MaxN);
  SetLength(Cost, NPair * MaxN);
  SetLength(Mix, NPair * MaxN);
  BX0 := C0 div BlockW;
  BY0 := R0 div 8;
  BCols := (C0 + W - 1) div BlockW - BX0 + 1;
  BRows := (R0 + H - 1) div 8 - BY0 + 1;
  SetLength(BlockSet, BCols * BRows);
  SetLength(Idx, W * H);

  for BY := 0 to BRows - 1 do
    for BX := 0 to BCols - 1 do
    begin
      X0 := Max(0, (BX0 + BX) * BlockW - C0);
      X1 := Min(W - 1, (BX0 + BX + 1) * BlockW - 1 - C0);
      Y0 := Max(0, (BY0 + BY) * 8 - R0);
      Y1 := Min(H - 1, (BY0 + BY + 1) * 8 - 1 - R0);
      N := 0;
      for Y := Y0 to Y1 do
        for X := X0 to X1 do
        begin
          I := Y * W + X;
          PixPos[N] := I;
          PixY[N] := 0.299 * FR[I] + 0.587 * FG[I] + 0.114 * FB[I];
          PixU[N] := (-0.169 * FR[I] - 0.331 * FG[I] + 0.5 * FB[I]) * ChromaW;
          PixV[N] := (0.5 * FR[I] - 0.419 * FG[I] - 0.081 * FB[I]) * ChromaW;
          Inc(N);
        end;

      // koszt kazdej pary dla kazdego piksela: odleglosc od mieszanki obu
      // kolorow i kara za ziarno
      for P := 0 to NPair - 1 do
      begin
        I := PairI[P];
        J := PairJ[P];
        Dy := PY[J] - PY[I];
        Du := PU[J] - PU[I];
        Dv := PV[J] - PV[I];
        NN := Dy * Dy + Du * Du + Dv * Dv;
        Off := P * MaxN;
        for Q := 0 to N - 1 do
        begin
          TT := ((PixY[Q] - PY[I]) * Dy + (PixU[Q] - PU[I]) * Du +
            (PixV[Q] - PV[I]) * Dv) / NN;
          TT := Max(0.0, Min(1.0, TT));
          Mix[Off + Q] := TT;
          Cost[Off + Q] := Sqr(PY[I] + TT * Dy - PixY[Q]) +
            Sqr(PU[I] + TT * Du - PixU[Q]) + Sqr(PV[I] + TT * Dv - PixV[Q]) +
            Grain * NN * TT * (1.0 - TT);
        end;
      end;

      Best := 1.0E30;
      BestSet := 0;
      for S := 0 to NSet - 1 do
      begin
        Sum := 0;
        Off := S * PairsPerSet;
        Q := 0;
        while (Q < N) and (Sum < Best) do
        begin
          C := Cost[SetPair[Off] * MaxN + Q];
          for L := 1 to PairsPerSet - 1 do
            C := Min(C, Cost[SetPair[Off + L] * MaxN + Q]);
          Sum := Sum + C;
          Inc(Q);
        end;
        if Sum < Best then
        begin
          Best := Sum;
          BestSet := S;
        end;
      end;
      BlockSet[BY * BCols + BX] := BestSet;

      if DitherMode = 2 then
        for Q := 0 to N - 1 do
        begin
          Off := BestSet * PairsPerSet;
          BestPair := SetPair[Off];
          for L := 1 to PairsPerSet - 1 do
            if Cost[SetPair[Off + L] * MaxN + Q] < Cost[BestPair * MaxN + Q] then
              BestPair := SetPair[Off + L];
          I := PixPos[Q];
          Cell := Bayer[((I div W + R0) mod 4) * 4 + (I mod W + C0) mod 4];
          if Mix[BestPair * MaxN + Q] > (Cell + 0.5) / 16.0 then
            Idx[I] := PairJ[BestPair]
          else
            Idx[I] := PairI[BestPair];
        end;
    end;

  if DitherMode = 2 then Exit;
  // najblizszy kolor pola; przy Floydzie-Steinbergu z rozproszeniem bledu
  for Y := 0 to H - 1 do
    for X := 0 to W - 1 do
    begin
      I := Y * W + X;
      R := Max(0.0, Min(255.0, FR[I]));
      G := Max(0.0, Min(255.0, FG[I]));
      B := Max(0.0, Min(255.0, FB[I]));
      Lum := 0.299 * R + 0.587 * G + 0.114 * B;
      U := (-0.169 * R - 0.331 * G + 0.5 * B) * ChromaW;
      V := (0.5 * R - 0.419 * G - 0.081 * B) * ChromaW;
      S := BlockSet[((Y + R0) div 8 - BY0) * BCols + (X + C0) div BlockW - BX0];
      Best := 1.0E30;
      K := 0;
      for L := 0 to PerSet - 1 do
      begin
        J := SetCol[S * PerSet + L];
        C := Sqr(Lum - PY[J]) + Sqr(U - PU[J]) + Sqr(V - PV[J]);
        if C < Best then
        begin
          Best := C;
          K := J;
        end;
      end;
      Idx[I] := K;
      if DitherMode = 0 then
      begin
        R := (R - PalR[K]) / 16.0;
        G := (G - PalG[K]) / 16.0;
        B := (B - PalB[K]) / 16.0;
        if X < W - 1 then
        begin
          FR[I + 1] := FR[I + 1] + R * 7.0;
          FG[I + 1] := FG[I + 1] + G * 7.0;
          FB[I + 1] := FB[I + 1] + B * 7.0;
        end;
        if Y < H - 1 then
        begin
          J := I + W;
          if X > 0 then
          begin
            FR[J - 1] := FR[J - 1] + R * 3.0;
            FG[J - 1] := FG[J - 1] + G * 3.0;
            FB[J - 1] := FB[J - 1] + B * 3.0;
          end;
          FR[J] := FR[J] + R * 5.0;
          FG[J] := FG[J] + G * 5.0;
          FB[J] := FB[J] + B * 5.0;
          if X < W - 1 then
          begin
            FR[J + 1] := FR[J + 1] + R;
            FG[J + 1] := FG[J + 1] + G;
            FB[J + 1] := FB[J + 1] + B;
          end;
        end;
      end;
    end;
end;

procedure ApplyRetroScreen(Src, Dst: TBitmap; const PalR, PalG, PalB: array of Byte;
  const Spec: TRetroSpec; DitherMode: Integer);
var
  W, H, DW, DH, X, Y, C, R, C0, R0, SW, SH, I, OX, OY: Integer;
  K, KX, KY, GX0, GX1, GY0, GY1, WX, WY, SR, SG, SB, SumW: Double;
  ColOf, RowOf, SumR, SumG, SumB, Cnt, Idx: TArray<Integer>;
  FR, FG, FB: TArray<Double>;
  Row: PRGBTripleArray;
begin
  if (Src = nil) or (Dst = nil) then Exit;
  W := Src.Width;
  H := Src.Height;
  DW := Dst.Width;
  DH := Dst.Height;
  if (W = 0) or (H = 0) or (DW = 0) or (DH = 0) then Exit;
  if Src.PixelFormat <> pf24bit then Src.PixelFormat := pf24bit;
  if Dst.PixelFormat <> pf24bit then Dst.PixelFormat := pf24bit;

  // ile pikseli zdjecia na piksel ekranu - z calego zdjecia, nie z wycinka
  K := Max(1.0, Max(W * gEffectRefScale / Spec.ScreenW, H * gEffectRefScaleY / Spec.ScreenH));
  KX := K * Spec.PixelW;
  KY := K;
  OX := Max(0, EffectOrgX(W));
  OY := Max(0, EffectOrgY(H));
  C0 := Floor(OX / KX);
  R0 := Floor(OY / KY);
  SetLength(ColOf, W);
  SetLength(RowOf, H);
  for X := 0 to W - 1 do
    ColOf[X] := Floor((X + OX) / KX) - C0;
  for Y := 0 to H - 1 do
    RowOf[Y] := Floor((Y + OY) / KY) - R0;
  SW := ColOf[W - 1] + 1;
  SH := RowOf[H - 1] + 1;

  // srednia pikseli zdjecia w kazdym pikselu ekranu
  SetLength(SumR, SW * SH);
  SetLength(SumG, SW * SH);
  SetLength(SumB, SW * SH);
  SetLength(Cnt, SW * SH);
  for Y := 0 to H - 1 do
  begin
    Row := Src.ScanLine[Y];
    R := RowOf[Y] * SW;
    for X := 0 to W - 1 do
    begin
      I := R + ColOf[X];
      Inc(SumR[I], Row[X].rgbtRed);
      Inc(SumG[I], Row[X].rgbtGreen);
      Inc(SumB[I], Row[X].rgbtBlue);
      Inc(Cnt[I]);
    end;
  end;
  SetLength(FR, SW * SH);
  SetLength(FG, SW * SH);
  SetLength(FB, SW * SH);
  for I := 0 to SW * SH - 1 do
    if Cnt[I] > 0 then
    begin
      FR[I] := SumR[I] / Cnt[I];
      FG[I] := SumG[I] / Cnt[I];
      FB[I] := SumB[I] / Cnt[I];
    end;

  PickScreenColors(FR, FG, FB, SW, SH, C0, R0, PalR, PalG, PalB, Spec.BlockW,
    Spec.Shared, Spec.ChromaW, Spec.Grain, Spec.Sat, Spec.Contrast, DitherMode, Idx);

  if (DW = W) and (DH = H) then
  begin
    for Y := 0 to H - 1 do
    begin
      Row := Dst.ScanLine[Y];
      R := RowOf[Y] * SW;
      for X := 0 to W - 1 do
      begin
        I := Idx[R + ColOf[X]];
        Row[X].rgbtRed := PalR[I];
        Row[X].rgbtGreen := PalG[I];
        Row[X].rgbtBlue := PalB[I];
      end;
    end;
    Exit;
  end;

  // podglad: piksel podgladu nie trafia rowno w piksele ekranu - srednia z
  // przykrytych, inaczej wzor roztrzasania dawalby prazki
  for Y := 0 to DH - 1 do
  begin
    Row := Dst.ScanLine[Y];
    GY0 := (Y * H / DH + OY) / KY - R0;
    GY1 := ((Y + 1) * H / DH + OY) / KY - R0;
    for X := 0 to DW - 1 do
    begin
      GX0 := (X * W / DW + OX) / KX - C0;
      GX1 := ((X + 1) * W / DW + OX) / KX - C0;
      SR := 0;
      SG := 0;
      SB := 0;
      SumW := 0;
      for R := Max(0, Floor(GY0)) to Min(SH - 1, Floor(GY1)) do
      begin
        WY := Min(GY1, R + 1.0) - Max(GY0, R * 1.0);
        if WY > 0 then
          for C := Max(0, Floor(GX0)) to Min(SW - 1, Floor(GX1)) do
          begin
            WX := Min(GX1, C + 1.0) - Max(GX0, C * 1.0);
            if WX > 0 then
            begin
              I := Idx[R * SW + C];
              SR := SR + PalR[I] * WX * WY;
              SG := SG + PalG[I] * WX * WY;
              SB := SB + PalB[I] * WX * WY;
              SumW := SumW + WX * WY;
            end;
          end;
      end;
      if SumW > 0 then
      begin
        Row[X].rgbtRed := EnsureRange(Round(SR / SumW), 0, 255);
        Row[X].rgbtGreen := EnsureRange(Round(SG / SumW), 0, 255);
        Row[X].rgbtBlue := EnsureRange(Round(SB / SumW), 0, 255);
      end;
    end;
  end;
end;

// Zdjecie zmniejszone do ekranu ScreenW x ScreenH, Proc, piksele z powrotem do
// wymiarow Dst. FullW x FullH = cale zdjecie, OX/OY = rog Src w tym zdjeciu.
procedure ScreenRun(Src, Dst: TBitmap; ScreenW, ScreenH: Integer;
  FullW, FullH: Double; OX, OY: Integer; const Proc: TProc<TBitmap>);
var
  W, H, DW, DH, SW, SH, X, Y, C, R, I, C0, R0: Integer;
  K, GX0, GX1, GY0, GY1, WX, WY, SR, SG, SB, SumW: Double;
  ColOf, RowOf, SumR, SumG, SumB, Cnt: TArray<Integer>;
  SRows: TArray<PRGBTripleArray>;
  Row, SRow: PRGBTripleArray;
  Small: TBitmap;
begin
  if (Src = nil) or (Dst = nil) then Exit;
  W := Src.Width;
  H := Src.Height;
  DW := Dst.Width;
  DH := Dst.Height;
  if (W = 0) or (H = 0) or (DW = 0) or (DH = 0) then Exit;
  if Src.PixelFormat <> pf24bit then Src.PixelFormat := pf24bit;
  if Dst.PixelFormat <> pf24bit then Dst.PixelFormat := pf24bit;

  // ile pikseli zdjecia na piksel ekranu
  K := Max(1.0, Max(FullW / ScreenW, FullH / ScreenH));
  C0 := Floor(OX / K);
  R0 := Floor(OY / K);
  SetLength(ColOf, W);
  SetLength(RowOf, H);
  for X := 0 to W - 1 do
    ColOf[X] := Floor((X + OX) / K) - C0;
  for Y := 0 to H - 1 do
    RowOf[Y] := Floor((Y + OY) / K) - R0;
  SW := ColOf[W - 1] + 1;
  SH := RowOf[H - 1] + 1;

  // srednia pikseli zdjecia w kazdym pikselu ekranu
  SetLength(SumR, SW * SH);
  SetLength(SumG, SW * SH);
  SetLength(SumB, SW * SH);
  SetLength(Cnt, SW * SH);
  for Y := 0 to H - 1 do
  begin
    Row := Src.ScanLine[Y];
    R := RowOf[Y] * SW;
    for X := 0 to W - 1 do
    begin
      I := R + ColOf[X];
      Inc(SumR[I], Row[X].rgbtRed);
      Inc(SumG[I], Row[X].rgbtGreen);
      Inc(SumB[I], Row[X].rgbtBlue);
      Inc(Cnt[I]);
    end;
  end;

  Small := TBitmap.Create;
  try
    Small.PixelFormat := pf24bit;
    Small.SetSize(SW, SH);
    for Y := 0 to SH - 1 do
    begin
      SRow := Small.ScanLine[Y];
      for X := 0 to SW - 1 do
      begin
        I := Y * SW + X;
        SRow[X].rgbtRed := (SumR[I] + Cnt[I] div 2) div Cnt[I];
        SRow[X].rgbtGreen := (SumG[I] + Cnt[I] div 2) div Cnt[I];
        SRow[X].rgbtBlue := (SumB[I] + Cnt[I] div 2) div Cnt[I];
      end;
    end;
    Proc(Small);
    if Small.PixelFormat <> pf24bit then Small.PixelFormat := pf24bit;
    SetLength(SRows, SH);
    for Y := 0 to SH - 1 do
      SRows[Y] := Small.ScanLine[Y];

    if (DW = W) and (DH = H) then
    begin
      for Y := 0 to H - 1 do
      begin
        Row := Dst.ScanLine[Y];
        SRow := SRows[RowOf[Y]];
        for X := 0 to W - 1 do
          Row[X] := SRow[ColOf[X]];
      end;
      Exit;
    end;

    // podglad: srednia z przykrytych pikseli ekranu (jak ApplyRetroScreen)
    for Y := 0 to DH - 1 do
    begin
      Row := Dst.ScanLine[Y];
      GY0 := (Y * H / DH + OY) / K - R0;
      GY1 := ((Y + 1) * H / DH + OY) / K - R0;
      for X := 0 to DW - 1 do
      begin
        GX0 := (X * W / DW + OX) / K - C0;
        GX1 := ((X + 1) * W / DW + OX) / K - C0;
        SR := 0;
        SG := 0;
        SB := 0;
        SumW := 0;
        for R := Max(0, Floor(GY0)) to Min(SH - 1, Floor(GY1)) do
        begin
          WY := Min(GY1, R + 1.0) - Max(GY0, R * 1.0);
          if WY > 0 then
          begin
            SRow := SRows[R];
            for C := Max(0, Floor(GX0)) to Min(SW - 1, Floor(GX1)) do
            begin
              WX := Min(GX1, C + 1.0) - Max(GX0, C * 1.0);
              if WX > 0 then
              begin
                SR := SR + SRow[C].rgbtRed * WX * WY;
                SG := SG + SRow[C].rgbtGreen * WX * WY;
                SB := SB + SRow[C].rgbtBlue * WX * WY;
                SumW := SumW + WX * WY;
              end;
            end;
          end;
        end;
        if SumW > 0 then
        begin
          Row[X].rgbtRed := EnsureRange(Round(SR / SumW), 0, 255);
          Row[X].rgbtGreen := EnsureRange(Round(SG / SumW), 0, 255);
          Row[X].rgbtBlue := EnsureRange(Round(SB / SumW), 0, 255);
        end;
      end;
    end;
  finally
    Small.Free;
  end;
end;

procedure ApplyAmigaScreen(Src, Dst: TBitmap; ScreenNo: Integer;
  const Proc: TProc<TBitmap>);
begin
  if (Src = nil) or (Dst = nil) then Exit;
  if (ScreenNo < 1) or (ScreenNo > 2) then
    Proc(Dst)
  else
    ScreenRun(Src, Dst, 320 * ScreenNo, 256 * ScreenNo, Src.Width, Src.Height,
      0, 0, Proc);
end;

procedure ApplyFixedScreen(Src, Dst: TBitmap; ScreenW, ScreenH: Integer;
  UseScreen: Boolean; const Proc: TProc<TBitmap>);
begin
  if (Src = nil) or (Dst = nil) then Exit;
  if not UseScreen then
    Proc(Dst)
  else
    ScreenRun(Src, Dst, ScreenW, ScreenH,
      Src.Width * gEffectRefScale, Src.Height * gEffectRefScaleY,
      Max(0, EffectOrgX(Src.Width)), Max(0, EffectOrgY(Src.Height)), Proc);
end;

procedure ApplyMacScreen(Src, Dst: TBitmap; ScreenNo: Integer;
  const Proc: TProc<TBitmap>);
const
  cW: array[1..2] of Integer = (512, 640);
  cH: array[1..2] of Integer = (342, 480);
begin
  if (Src = nil) or (Dst = nil) then Exit;
  if (ScreenNo < 1) or (ScreenNo > 2) then
    Proc(Dst)
  else
    ApplyFixedScreen(Src, Dst, cW[ScreenNo], cH[ScreenNo], True, Proc);
end;

end.
