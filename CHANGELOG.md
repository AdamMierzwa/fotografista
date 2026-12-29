# Changelog — Fotografista (wersja Delphi)

## [29-12.2026] — wersja 2.1.1

### Added

**Sitodruk wielobarwny: dowolne dwie farby** (`uRiso.pas`, `frmRisoDlg`,
`fMain.pas`, `uMacros.pas`, `i18n/*.tsv`, `tools/i18n_common.ps1`) — wybór
„CMYK” albo „Dwie farby” zamiast jednej długiej listy.
- CMYK: dotychczasowe 11 zestawów.
- Dwie farby: listy „Pierwsza farba” i „Druga farba”, na każdej te same 18 farb
  od najciemniejszej do najjaśniejszej, z kwadracikiem koloru. Farba wybrana na
  jednej liście jest na drugiej wyszarzona.
- Żywsze odcienie: żółta (255, 220, 0), pomarańczowa (245, 125, 20)
  i zielona (0, 160, 75).
- Strzałki w górę i w dół zmieniają zestaw albo farbę, w lewo i w prawo
  przechodzą między CMYK, pierwszą i drugą farbą; podgląd 100%
  zostaje wtedy na tym samym fragmencie.
- Nowe farby: ciemnozielona, brązowa, gruszkowa, czerwona, oliwkowa i błękitna;
  czarną można łączyć z każdą farbą z listy.
- Dymek w menu i instrukcja w 9 językach opisują nowy wybór farb.
- Makra zapisują numery obu farb; dawne makra z parami farb działają jak
  dotąd.

**Płaskorzeźba: stare srebro, srebro i złoto** (`frmReliefDlg.pas`,
`i18n/*.tsv`, `tools/i18n_common.ps1`,
`instrukcja/skrocona-instrukcja.html`) — trzy nowe materiały na końcu listy:
bryła, błysk na krawędziach zwróconych do światła, ciemniejsze zagłębienia;
stare srebro ma ciemny nalot.

### Changed

**Płaskorzeźba: nowy „Brąz / medal”** (`frmReliefDlg.pas`) — ma połysk
i bryłę; dawny wyglądał jak kamień w kolorze brązu. Numer materiału bez zmian,
więc makra z brązem dają nowy wygląd.

**Polecenia, których nie można użyć, są wyszarzone** (`fMain.pas`,
`frmLauncherDlg.pas`):
- Wklej — gdy w schowku nie ma obrazu;
- Przycięcie do zaznaczenia — gdy nie ma zaznaczenia;
- Zaznaczenie i Retusz w menu Pomoc (także klawisze Z i R) — bez obrazu;
- Powiększ i Pomniejsz — gdy skala jest już największa albo najmniejsza;
- Eksport porównania — gdy nie ma oryginału do porównania;
- przyciski Wyrzutni — według tych samych warunków co menu.

**Błąd: czarna plama na oku bez czerwieni** (`uDistort.pas`) — po
zaznaczeniu zdrowego oka razem ze skórą program brał czasem skórę za bladą
źrenicę i zamalowywał środek; w 2.1 poprawione tylko częściowo. Teraz zdjęcie
zostaje bez zmian i jest komunikat. Zaczerwieniony kącik oka nie jest już brany
za czerwoną źrenicę (czarna plamka w kąciku).

**Prawdziwe farby CMYK w Sitodruku wielobarwnym** (`uRiso.pas`) — cyjan
(0, 158, 224), magenta (230, 0, 126) zamiast czerwonej i cytrynowa żółta
(255, 237, 0). W podziale według jasności czarna trafia w cienie, a nie
w najjaśniejsze miejsca. Dotyczy 11 zestawów CMYK, także w dawnych makrach.
Farby spoza CMYK mają własną, cieplejszą żółtą.

**Czytelniejsze nazwy zestawów w Sitodruku wielobarwnym** (`uRiso.pas`,
`i18n/*.tsv`) — nazwa podaje farby od cieni do świateł, więc czarna jest w niej
pierwsza („Czarny + Cyjan”).

**LPI i DPI dużymi literami** (`fMain.pas`, `frmDuplicatorDlg.pas`,
`frmFileInfoDlg.pas`, `uMacros.pas`, `uOpenImageDlg.pas`, `uScreenSetup.pas`,
`i18n/*.tsv`, instrukcja) — dawniej LPI i część DPI były małymi.

**Usuwanie czerwonych oczu bez zaznaczenia** (`fMain.pas`, `i18n/*.tsv`) —
komunikat mówi, że wystarczy zaznaczyć oko albo oboje oczu, a czerwone źrenice
program znajdzie sam; polecenie celowo nie jest wyszarzone.

**Błąd: po cofnięciu pierwszego Wklej nie dało się go ponowić** (`fMain.pas`)
— obraz wklejony do pustego okna znikał po Cofnij, a Ponów było wyszarzone.

**Błąd: po zamknięciu obrazu nie dało się zakończyć nagrywania makra**
(`fMain.pas`) — Zatrzymaj i zapisz oraz Anuluj nagrywanie były wyszarzone.

## [29-12.2026] — wersja 2.1

### Added

**Kąt sita, sito w lpi i kartka w sitodruku** (nowe `uScreenSetup.pas`;
`uPixelEngine.pas`, `uRiso.pas`, `uTshirt.pas`, `frmScreenPrintDlg.pas`,
`frmRisoDlg.pas`, `frmTshirtDlg.pas`, `uMacros.pas`, `uMacroExchange.pas`,
`fMain.pas`, `Fotografista.dpr`, `Fotografista.dproj`, `i18n/*.tsv`,
`tools/i18n_common.ps1`) — trzy listy w oknach Sitodruk, Sitodruk wielobarwny
i Tworzenie nadruku (etap 4).
- Kąt sita: 0°, 15°, 22,5° (domyślnie), 30°, 45° (dawny), 60°, 75°; wspólny
  dla wszystkich farb. Przy 22,5° powtarzające się romby na gładkim tle są
  słabsze niż przy 45°.
- Sito: automatyczne (domyślnie, kropka dobrana do zdjęcia) albo 15, 25, 35,
  45, 55, 65 lpi na kartce A4, A3 lub A2. Zdjęcie jest wpisane w całą kartkę,
  jego wymiary się nie zmieniają.
- Gdy zdjęcie ma za mało pikseli, okno podaje najdrobniejsze odpowiednie sito.
  OK działa mimo ostrzeżenia.
- Przy sicie w lpi farby Sitodruku wielobarwnego są spasowane, a pełna czerń
  drukuje się bez jasnych kropek. Przy automatycznym bez zmian.
- W makrach nowe wartości na końcu kroku, a dla nadruku nowy kod `TSHIRT2`.
  Starsze makra bez zapisanego kąta liczą jak dawniej, z kątem 45°.

**Ekran komputera w efektach amigowych** (`uRetroScreen.pas`,
`frmPaletteDlg`, `fMain.pas`, `fMain.dfm`, `uMacros.pas`, `i18n/*.tsv`,
`tools/i18n_common.ps1`) — lista w oknach palet Workbench, OCS, EHB, AGA,
MagicWB oraz HAM6 i HAM8: wyłączony, 320 × 256 (PAL) albo 640 × 512
(Double PAL).
- Zdjęcie zachowuje wymiary, rosną tylko piksele, z ostrymi krawędziami także
  w druku. Na dużym zdjęciu roztrząsanie nie zamienia się w drobny szum.
- Workbench 1.x i 2.x/3.x, HAM6 i HAM8 mają teraz okno z podglądem; dawniej
  działały od razu po wybraniu z menu.
- W makrach nowa wartość na końcu kroku; starsze makra i ustawienie
  „Wyłączony” dają wynik jak dawniej.

**Przetwarzanie wsadowe — dokończenie przerwanej serii i lista błędów**
(`fMain.pas`, `i18n/*.tsv`, `tools/i18n_common.ps1`)
- Gdy w folderze docelowym są już wyniki, jedno pytanie przed startem ma
  przyciski Nadpisz, Pomiń i Anuluj (dawniej tylko zgoda na nadpisanie).
  Pomiń przelicza same brakujące zdjęcia; podsumowanie podaje, ile pominięto.
- Podsumowanie z błędami ma przycisk „Zapisz listę...”: plik TXT (UTF-8 z BOM)
  ze wszystkimi nieudanymi zdjęciami, pełną ścieżką i powodem. W oknie nadal
  najwyżej 10.
- Samo kopiowanie idzie przez plik tymczasowy, jak zapis zdjęć, więc przerwana
  kopia nie zostaje pod właściwą nazwą.

**Shift + kółko myszy — wielkość pędzla** (`fMain.pas`, `frmToolsDlg.pas`,
`frmShortcutsDlg.pas`, `i18n/*.tsv`) — przy pędzlach, gumce, masce ochronnej,
usuwaniu obiektów i zamalowywaniu cienia.
- Krok ok. 1/10 bieżącej wielkości; okrąg pod kursorem i suwak w oknie Retusz
  zmieniają się od razu. W trakcie pociągnięcia bez zmian.
- Samo kółko powiększa jak dawniej, a przy narzędziach bez pędzla także
  z klawiszem Shift. Skrót jest w oknie Skróty klawiszowe.

**Tylko jedno okno programu** (nowe `uSingleInstance.pas`; `fMain.pas`,
`uPrefs.pas`, `frmInterfaceDlg`, `Fotografista.dpr`, `Fotografista.dproj`,
`i18n/*.tsv`, `tools/i18n_common.ps1`) — pole w Ustawienia → Interfejs,
domyślnie wyłączone.
- Zdjęcie albo makro podane przy uruchomieniu przejmuje okno, które już działa,
  i to ono wychodzi na wierzch. O niezapisane zmiany pyta tak samo jak Otwórz.
- Przy otwartym oknie efektu i w trakcie przetwarzania wsadowego program tylko
  wychodzi na wierzch, obraz zostaje.
- Pole wyłączone: każde uruchomienie ma własne okno, jak dawniej.
- W tym samym oknie „Kolor tła kanwy” stoi teraz pod wyborem motywu, bo działa
  tylko z motywem „Windows”.

**Fotografista w „Otwórz za pomocą”** (`tools/setup_win64.iss`,
`tools/setup_win32.iss`, `packaging/x64/AppxManifest.xml`) — instalator EXE
i paczka ze Sklepu zgłaszają systemowi obsługiwane typy plików.
- Zdjęcie da się otworzyć dwuklikiem, gdy użytkownik wybierze program jako
  domyślny; sam instalator niczego nie przestawia.
- Bez RAW, HEIC, AVIF i JPEG XL (wymagają kodeka ze Sklepu) i bez `.scr`
  (w Windows to wygaszacz ekranu). Photo CD tylko w instalatorze EXE.
- Także makra `.fmacro`.

**Ekran w Game Boy i NES** (`uRetroScreen.pas`, `uAmiga.pas`,
`frmGameBoyDlg`, `frmNESDlg`, `fMain.pas`, `uMacros.pas`) — lista „Ekran
komputera”: wyłączony albo 160 × 144 (Game Boy) i 256 × 240 (NES).
- Zdjęcie zachowuje wymiary, rosną piksele; w zaznaczeniu siatka jak na całym
  zdjęciu. Sama rozdzielczość, bez limitu kolorów w polu, który miał NES.
- W makrach nowa wartość na końcu kroków `GAMEBOY` i `NES`; starsze makra
  dają wynik jak dawniej.

**Ekran komputera w ZX Spectrum i C64** (nowe `uRetroScreen.pas`; `uAmiga.pas`,
`frmZXSpectrumDlg`, `frmC64Dlg`, `fMain.pas`, `uMacros.pas`,
`Fotografista.dpr`, `Fotografista.dproj`, `i18n/*.tsv`) — nowe pole w obu
oknach: zamiast samej palety prawdziwe ograniczenia ekranu.
- ZX Spectrum: 256 × 192 piksele i dwa kolory w polu 8 × 8. C64: 160 × 200
  szerokich pikseli i cztery kolory w polu 4 × 8, w tym jeden wspólny.
- Wymiary zdjęcia bez zmian, rosną tylko piksele. W zaznaczeniu siatka jak na
  całym zdjęciu.
- W makrach kolejna wartość na końcu kroków `ZXSPECTRUM` i `C64`; starsze makra
  i pole wyłączone dają wynik jak dawniej.

**Komiks — kropki** (nowe `uComicSiatka.pas`; `frmComicDlg.pas`,
`Fotografista.dpr`, `Fotografista.dproj`, `i18n/*.tsv`,
`tools/i18n_common.ps1`) — nowy styl w oknie Komiks: żywe kolory pocięte na
płaskie plamy, czarny kontur i skośny raster kropek, który przyciemnia kolor.
- Im ciemniejsze miejsce, tym większa kropka; czysta biel zostaje bez wzoru.
- Chmury i inne białe obiekty dostają własny kontur, drobna faktura (np. trawa)
  nie zamienia się w czarne plamki.
- Kolory, czułość krawędzi i grubość konturu jak w pozostałych stylach.
- Wielkość kropek zależy od rozmiaru zdjęcia, a wynik w zaznaczeniu jest taki
  sam jak w tym miejscu na całym zdjęciu.
- W makrach krok `COMIC`, jak pozostałe style.

**Macintosh** (`uAmiga.pas`, nowe `frmMacintoshDlg`; `fMain`, `uMacros.pas`,
`Fotografista.dpr`, `Fotografista.dproj`, `i18n/*.tsv`,
`tools/i18n_common.ps1`) — Efekty → Inne retrokomputery → Macintosh: zdjęcie
w palecie dawnego Macintosha.
- Paleta czarno-biała (pierwsze Macintoshe, MacPaint), 16 albo 256 kolorów;
  obie kolorowe to standardowe palety systemu Macintosha.
- Roztrząsanie włączone albo wyłączone. W czarno-białej metoda Atkinsona:
  czyste biele, głębokie czernie, mocny kontrast. W kolorowych takie jak
  w pozostałych efektach retro.
- Lista „Ekran komputera” (`uRetroScreen.pas`): wyłączony, 512 × 342
  (pierwsze Macintoshe, tylko przy palecie czarno-białej) albo 640 × 480
  (Macintosh II). Zdjęcie zachowuje wymiary,
  rosną piksele; w zaznaczeniu siatka jak na całym zdjęciu. W makrach trzecia
  wartość kroku, starsze makra dają wynik jak dawniej.
- W zaznaczeniu, z maską ochronną, w makrach (krok `MACINTOSH`)
  i przetwarzaniu wsadowym.

**Usuwanie cienia** (nowe `uShadowRemoval.pas`, `uShadowPaint.pas`; `fMain`,
`frmToolsDlg`, `Fotografista.dpr`, `Fotografista.dproj`, `i18n/*.tsv`,
`tools/i18n_common.ps1`) — Retusz → Usuwanie cienia i pozycja na liście panelu
Retusz: usuwa cień rzucony na ziemię, ścianę albo kartkę, np. cień fotografa.
- W menu i na liście panelu z dopiskiem „(eksperymentalne)”.
- Dwa sposoby do wyboru w panelu: Zamalowanie i Próbki.
- Zamalowanie: najlepiej na książkach i kartkach. Cień zamalowuje się
  z grubsza, a program odczytuje jego siłę z jasności papieru między literami,
  więc działa także na cienie miękkie i szerokie. Prawy przycisk ściera zamalowanie, także jasne prześwity w cieniu
  (między ręką a tułowiem).
- Próbki: klik w świetle i klik w cieniu na tym samym tle, program sam znajduje
  resztę cienia. Par może być kilka, np. osobno mur i bruk. Przeciągnięcie
  rysuje linię, której cień nie przekroczy (np. przy butach). Prawy przycisk
  kasuje parę albo linię, suwak Zasięg zwiększa lub zmniejsza cień.
- Malowanie i klikanie próbek niczego nie liczy. Pokaż efekt liczy na
  oryginale, a zamalowanie i próbki zostają, więc wynik można poprawiać od
  zdjęcia sprzed usunięcia.
- Suwaki działają na pomniejszonej kopii, bez liczenia całego zdjęcia.
- Zastosuj albo Enter zatwierdza (w razie potrzeby licząc na oryginale),
  Wyczyść albo Esc rezygnuje. Po Cofnij zamalowanie i próbki zostają.
- Barwa cienia mierzona osobno w R, G i B, bez założeń
  o świetle: cień od słońca bywa niebieski, od lampy brązowy.
- Suwak Siła 0–150: działa równomiernie w całym zakresie, 100 = tyle, ile
  wyszło z pomiaru, więcej = jaśniej.
- Próbki: ciemny krawężnik albo inny ciemny materiał nie jest
  brany za cień, a barwa i kontrast dopasowują się do podobnych miejsc
  w świetle. Piksele pochodzą tylko z samego cienia, nic nie jest kopiowane.
- Próbki: przy brzegu cienia poprawiane miejsce nie bywa jaśniejsze od jasnych
  miejsc w pobliżu.
- Próbki: ostry brzeg liczony w większym rozmiarze; barwna obwódka krawędzi (wada
  obiektywu, wyostrzanie aparatu) wyrównana osobno w każdym kolorze.
- Omija maskę ochronną i miejsca przezroczyste.

**Pędzel temperatury** (`fMain`, `frmToolsDlg`, `i18n/*.tsv`,
`tools/i18n_common.ps1`) — Retusz → Pędzel temperatury i pozycja na liście
panelu Retusz: ociepla albo ochładza kolory pod pędzlem.
- Przełącznik Ocieplanie / Ochładzanie; wielkość pędzla, siła i miękkość
  krawędzi jak w pozostałych pędzlach. Siła domyślnie 50.
- Te same obliczenia co suwak Temperatura w Balansie bieli; siła 100 = koniec
  tego suwaka. Szarości zachowują jasność.
- Jedno pociągnięcie nie sumuje się, mocniej działa następne.
- Prawy przycisk ściera malowanie: przybliża kolory do zdjęcia sprzed niego
  o tyle, ile ustawia siła (100 = od razu do końca). Działa do następnej
  poprawki innym narzędziem (`uUndo.pas`: `UndoTopRun`).
- Działa w zaznaczeniu, omija maskę ochronną.

**Kolorystyka ze zdjęcia** (nowe `uPhotoLook.pas`, `frmPhotoLookDlg`; `fMain`,
`uMacros.pas`, `uMacroExchange.pas`, `Fotografista.dpr`, `Fotografista.dproj`,
`i18n/*.tsv`, `tools/i18n_common.ps1`) — Fotografia → Kolorystyka ze zdjęcia:
jasność, nasycenie i barwa przejęte z innego, wczytanego zdjęcia.
- Miniatura zdjęcia wzorcowego i trzy suwaki 0–100: Jasność, Nasycenie, Barwa.
  0 = nic ze wzorca, 100 = wszystko.
- Barwa przejmowana osobno w cieniach, półtonach i światłach. Kolor, którego
  sRGB nie pokaże, traci nasycenie, a nie odcień.
- Wzorzec i suwaki pamiętane do zamknięcia programu.
- W zaznaczeniu, z maską ochronną, w makrach i przetwarzaniu wsadowym. Krok
  makra `PHOTOLOOK` zapisuje pomiar wzorca, więc działa bez pliku wzorcowego.

**Pędzel efektu** (`fMain`, `frmToolsDlg`, `i18n/*.tsv`,
`tools/i18n_common.ps1`) — Retusz → Pędzel efektu i pozycja na liście panelu
Retusz: ostatni efekt albo korektę można wmalować w wybrane miejsca zdjęcia
lub zetrzeć z fragmentu.
- „Wmaluj efekt” i „Zetrzyj efekt”; prawy przycisk maluje odwrotnie. Po
  cofnięciu efektu (Ctrl+Z) panel otwiera się na wmalowywaniu, przy efekcie
  na zdjęciu — na ścieraniu.
- „Cofnij efekt z całości” przywraca zdjęcie sprzed efektu jako zwykły krok
  historii i przechodzi na wmalowywanie.
- Wielkość pędzla, siła i miękkość krawędzi jak w pozostałych pędzlach; wynik
  widać w trakcie malowania. Działa w zaznaczeniu, omija maskę ochronną.
- Efekt jest pamiętany niezależnie od Cofnij i Ponów, do następnego efektu,
  zmiany wymiarów, obrotu, odbicia, przypisania profilu kolorów albo otwarcia
  innego zdjęcia.
- Bez makr i przetwarzania wsadowego, bo miejsca trzeba wskazać ręcznie.

**Palec na obiektywie** (nowe `uFingerFix.pas`, `frmFingerDlg`; `fMain`,
`Fotografista.dpr`, `Fotografista.dproj`, `i18n/*.tsv`, `tools/i18n_common.ps1`)
— Retusz → Palec na obiektywie: po kliknięciu w palec obraz spod jego
nieostrego brzegu jest odzyskiwany, a zasłonięta część wypełniana.
- W menu i w tytule okna z dopiskiem „(eksperymentalne)”.
- Suwaki „Odzyskiwanie brzegu” i „Przyciemnienie zasłoniętej części”.
- Zamiast kliknięcia w palec można wskazać jego brzeg linią z kilku kliknięć:
  linia sama wyznacza palec, wypełnienie za nią nie przechodzi, a poświata
  palca jest usuwana po obu stronach. Przepalona biel, która zaczyna się
  przed palcem, zostaje biała. Punkty można przeciągać, a prawym przyciskiem
  usuwać. Wynik widać po zjechaniu kursorem ze zdjęcia.
- Przycięcie zasłoniętej części jest osobnym krokiem historii: Cofnij wraca
  najpierw do całego zdjęcia bez palca.
- Zasłonięta część domyślnie jak za matową szybą: gładkie przejście barw
  otoczenia z ziarnem zdjęcia. Do włączenia: wypełnienie fakturą
  z jednolitego miejsca obok palca albo wskazanego kliknięciem.
- Pole „Przytnij zasłoniętą część” z przesuwaną linią cięcia.
- Bez makr i przetwarzania wsadowego, bo palec trzeba wskazać.

**Odzyskiwanie z uszkodzonych plików** (nowe `uPreviewRecovery.pas`,
`frmRecoverDlg.pas`; `fMain`, `uImageIO.pas`, `Fotografista.dpr`,
`Fotografista.dproj`, `i18n/*.tsv`, `tools/i18n_common.ps1`) — Narzędzia →
Odzyskiwanie z uszkodzonych plików: szuka w uszkodzonym pliku miniatury albo
mniejszej wersji zdjęcia i mówi, co znalazło.
- Zapis bez ponownej kompresji: oryginalne bajty z pliku.
- Miniatura ucięta razem z plikiem też jest odzyskiwana, jeśli została z niej
  co najmniej czwarta część; cały obraz ma zawsze pierwszeństwo.
- Cały folder: z każdego uszkodzonego pliku zapisywany jest jeden, najlepszy
  obraz. Pozostałe, a także okładki płyt z MP3 i obrazy niepewne, są na liście
  z dopiskiem „nie zapisano”; każdy można obejrzeć i zapisać. Lista ma trzy
  grupy z nagłówkami: zapisane, niezapisane i pliki bez żadnego obrazu.
- Uszkodzone pliki RAW: zapisywany jest największy JPEG z wnętrza pliku, także
  gdy zniszczony jest początek pliku. RAW, którego Windows nie umie otworzyć
  (nieznany aparat albo brak rozszerzenia), a który wygląda na cały, nie jest
  liczony jako uszkodzony. Jest na liście, a po przejrzeniu folderu program
  pyta raz, czy zapisać także obrazy z takich plików.
- „Otwórz w programie” otwiera znaleziony obraz jako nowy, bez ścieżki.
- Przy zwykłym otwieraniu uszkodzonego zdjęcia program mówi, że ocalała tylko
  część albo że pliku nie da się otworzyć, i proponuje odzyskanie znalezionego
  obrazu. Przeglądanie folderu nie pyta.
- „Uzupełnij brakującą część” (nowe `uPreviewFill.pas`): w miejsce szarego dołu
  uszkodzonego zdjęcia wchodzi powiększona miniatura z tego samego pliku,
  z kolorami dopasowanymi do ocalałej części. Miniatura, która do niej nie
  pasuje, jest odrzucana. Uzupełniona część zostaje zaznaczona, a Cofnij
  przywraca szarość. Działa przy zwykłym otwieraniu i w oknie odzyskiwania,
  także dla zdjęć zepsutych w środku pliku.
- Komunikat o uszkodzonym zdjęciu: „Zostaw bez zmian” zamiast „Anuluj”, bo
  zdjęcie jest już otwarte, i „Pokaż, co znaleziono…” zamiast „Odzyskaj…”;
  komunikat zapowiada obie możliwości.
- Tryb wiersza poleceń do prób: `/odzysk <plik> <folder>`,
  `/uzupelnij <plik> <wynik.png>`.

**Odbitka** (`uPhotoPrint.pas`, `frmPhotoPrintDlg.pas`, `fMain`, `uMacros.pas`,
`uMacroExchange.pas`, `Fotografista.dpr`, `Fotografista.dproj`, `i18n/*.tsv`) —
Narzędzia → Odbitka: zdjęcie na dawnym papierze fotograficznym.
- Format 4,5 × 6, 6 × 9 albo 9 × 14 cm; papier gładki półmatowy albo twardy
  z wytłoczoną fakturą; brzeg prosty albo ząbkowany.
- Ząbki i faktura mają stały rozmiar w milimetrach, niezależny od liczby
  pikseli zdjęcia. Ostrza gilotyn odtworzone z prawdziwych odbitek: osobne dla
  małych formatów i dla pocztówkowego.
- Lamówka nierówna i lekko krzywa, jak przy cięciu ręką; zdjęcie nie jest
  nadcinane. „Utnij jeszcze raz” daje inne cięcie.
- Linia cięcia lekko postrzępiona, jak we włóknistym papierze; granica zdjęcia
  z lamówką miękka na ok. 0,2 mm, jak pod powiększalnikiem.
- Zdjęcie nie jest skalowane, tylko kadrowane do proporcji formatu; poza
  ząbkami przezroczystość; DPI odpowiada rozmiarowi w centymetrach.
- W makrach i przetwarzaniu wsadowym (krok `PHOTOPRINT`); w serii każde zdjęcie
  jest ucięte inaczej.

**Pole „Tylko data” w Usuwaniu obiektów** (nowy `uDateMask.pas`; `fMain.pas`,
`frmToolsDlg`, `Fotografista.dpr`, `Fotografista.dproj`, `i18n/*.tsv`,
`tools/i18n_common.ps1`) — do daty wpisanej w zdjęcie przez aparat.
- Napis zamalowuje się z grubsza; program rozpoznaje w tym miejscu rząd cyfr
  i liter i usuwa tylko je, a tło między nimi zostaje ze zdjęcia.
- Znaki jasne na ciemnym i ciemne na jasnym, także pochyłe i pionowe; działa
  również na tablicy rejestracyjnej: znikają znaki, tablica zostaje.
- Gładkie tło (tablica, szyld) wypełniane kolorem tuż przy znaku, tło
  z fakturą wzorem z okolicy.
- Niczego nie szuka z dala od zamalowania; znak zamalowany w większej części
  znika cały.
- Gdy napisu nie znaleziono, jest komunikat, a zdjęcie i zamalowanie zostają.
- Domyślnie wyłączone; bez zaznaczenia Usuwanie obiektów działa jak dotąd.

**Pytanie o błędne rozszerzenie pliku** (`fMain.pas`, `uImageIO.pas`,
`uPrefs.pas`, `frmInterfaceDlg`, `i18n/*.tsv`) — po otwarciu pliku, którego
zawartość jest w innym formacie, niż mówi nazwa (np. WebP zapisany jako .jpg),
program proponuje zmianę rozszerzenia na dysku. Zdjęcie zostaje bez zmian,
istniejący plik nie jest nadpisywany. Pole „Nie pytaj więcej”; pytanie włącza
się z powrotem w Ustawienia → Interfejs. Przeglądanie folderu, wsad i makra nie
pytają.

**Film, mapa HDR i pochodzenie zdjęcia w Informacji o obrazie** (nowy
`uPhotoExtras.pas`; `frmFileInfoDlg.pas`, `Fotografista.dpr`,
`Fotografista.dproj`, `i18n/*.tsv`, `tools/i18n_common.ps1`) — w sekcji
Szczegóły formatu, tylko gdy plik je ma:
- film dołączony przez telefon, z rozmiarem, oraz mapa HDR, z uwagą, że zapis
  w programie ich nie zachowuje; decyduje zawartość pliku, nie sam opis w XMP;
- pochodzenie zapisane w pliku (C2PA albo XMP): aparat, wygenerowane przez AI,
  częściowo wygenerowane przez AI; podpis nie jest sprawdzany i okno to mówi.

**Pole „Chroń jasne niebo” w oknie Usuwanie mgły** (`frmUsunMgleDlg`,
`fMain.pas`, `uMacros.pas`, `uMacroExchange.pas`, `i18n/*.tsv`) — przy pełnej
sile jasne niebo potrafiło sczernieć (na 50 z 271 zdjęć próbnych); po
zaznaczeniu zostaje jasne. Domyślnie wyłączone, bo osłabia też usuwanie
jasnego odblasku; bez zaznaczenia wynik jak dotąd, także w starych makrach.

**Odczyt PICT z Macintosha** (nowy `uPict.pas`; `uImageIO.pas`,
`uOpenImageDlg.pas`, `frmFileInfoDlg.pas`, `fMain.pas`, `Fotografista.dpr`,
`Fotografista.dproj`, `i18n/*.tsv`, `tools/i18n_common.ps1`) — Plik → Otwórz
czyta `.pct`, `.pict` i `.pic`: od czarno-białych do 32 bitów, bez kompresji,
PackBits i JPEG zapisany przez QuickTime.
- Obraz pocięty na pasy jest składany w całość, w pikselach obrazu, także gdy
  ramka pliku jest podana w punktach.
- Plik bez rozszerzenia, jak na płytach z Macintosha, jest rozpoznawany po
  zawartości; program proponuje dopisanie `.pict`. W oknie Otwórz doszła
  pozycja „Wszystkie pliki”.
- Rysunek wektorowy nie jest odtwarzany: program podaje powód zamiast
  pokazać część obrazu.
- Podgląd i wymiary w oknie Otwórz, tryb kolorów, głębia, kompresja
  i rozdzielczość w Informacji o obrazie, przeglądanie folderu i wsad (we
  wsadzie tylko pliki z rozszerzeniem).
- Pliki o nazwie zaczynającej się od `._` (dodatkowe dane Macintosha, nie
  zdjęcia) są pomijane przy przeglądaniu folderu, we wsadzie, w Timelapse
  i w Odzyskiwaniu z uszkodzonych plików (`IsMacSidecar` w `uImageIO.pas`,
  `frmTimelapseDlg.pas`, `frmRecoverDlg.pas`).

**Odczyt MacPaint z Macintosha** (`uRetro.pas`, `uImageIO.pas`,
`uOpenImageDlg.pas`, `uFormatDetails.pas`, `frmFileInfoDlg.pas`,
`frmTimelapseDlg.pas`, `fMain.pas`) — Plik → Otwórz, grupa Retro, czyta
czarno-białe obrazy 576 × 720 z plików `.mac`, `.pntg` i `.pnt`.
- Plik bez rozszerzenia albo z rozszerzeniem `.pic` jest rozpoznawany po
  zawartości; program proponuje dopisanie `.pntg`.
- Czytane są też pliki z nagłówkiem MacBinary i urwane (brakujący dół
  zostaje biały).
- Podgląd w oknie Otwórz, Informacja o obrazie, przeglądanie folderu,
  Timelapse i wsad (wynik w PNG, tylko pliki z rozszerzeniem).

**DEGAS z Atari ST: wszystkie odmiany** (te same pliki co MacPaint) — oprócz
`.pi1` także `.pi2`, `.pi3` i skompresowane `.pc1`, `.pc2`, `.pc3`.
- Średnia rozdzielczość 640 × 200 (4 kolory) i wysoka 640 × 400 (czarno-biała),
  bez skalowania; Informacja o obrazie podaje proporcje piksela.
- Rozdzielczość i kompresję podaje sam plik, rozszerzenie może być inne.
- Skompresowany plik z ubytkiem w środku nie rozjeżdża się do końca obrazu:
  program odnajduje dalszy zdrowy ciąg, a brakujące wiersze powtarza z wiersza
  wyżej. Pomaga przy niewielkich ubytkach; utraconych sektorów dyskietki nie
  odtwarza. Sprawne pliki czytane są jak dotąd.
- Poprawione kolory obrazów z paletą Atari STe (4 bity na kanał): bity były
  czytane w złej kolejności, więc biel wychodziła żółtawa, a inne barwy za
  ciemne. Dotyczyło też `.pi1` od wersji 1.8.

### Changed

**Mieszanie efektów i Risografia przy nagrywaniu makra** (`fMain.pas`,
`i18n/*.tsv`, `tools/i18n_common.ps1`) — po OK komunikat, że funkcja nie jest
zapisywana w makrach, a nagrywanie nie zostało przerwane. Dawniej krok był pomijany bez informacji.

**Start programu z usuniętym motywem** (`fMain.pas`) — gdy motywu zapisanego
w ustawieniach nie ma już w programie (np. jednego z 20 usuniętych przed wersją
1.5.0), program uruchamia się z wyglądem Windows i go zapamiętuje. Dawniej przy
każdym starcie pokazywał komunikat o błędzie.

**Wiatr i Filtr gwiazdkowy: podgląd 100%** (`uPreviewFit.pas`,
`frmMotionBlurDlg`, `frmStarDlg`) — obok całego zdjęcia fragment w prawdziwej
wielkości, z polem 200%, jak w Sitodruku i Risografii. Na małym podglądzie
smugi wiatru wyglądały na mocniejsze niż na gotowym zdjęciu, a część gwiazdek
wypadała w innych miejscach.
- Fragment pochodzi z całego policzonego zdjęcia, więc jest taki jak po OK.
- Liczenie w tle, po zatrzymaniu suwaka: okno nie czeka, a zmiana ustawienia
  przerywa poprzednie. W Wietrze w tym czasie napis „Przetwarzanie…”.
- Wynik obu efektów bez zmian. Rozmycie ruchu (to samo okno co Wiatr) bez zmian.

**Mieszanie efektów: Macintosh i Autochrom** (`frmBlendDlg.pas`) — dwa nowe
efekty na listach A i B:
- Macintosh: czarno-biały, z roztrząsaniem Atkinsona;
- Autochrom: płyta dobrze zachowana, pozostałe ustawienia domyślne; wzór ziarna
  jest stały, więc nie zmienia się przy ruchu suwaka.

**Sitodruk wielobarwny: Odwrotna kolejność farb** (`uRiso.pas`,
`frmRisoDlg.pas`, `frmRisoDlg.dfm`, `fMain.pas`, `uMacros.pas`, `i18n/*.tsv`,
`tools/i18n_common.ps1`) — nowe pole pod podglądem zamienia farby zestawu
miejscami.
- Dwie farby zamieniają się ze sobą; przy trzech i czterech kolejność biegnie
  od końca.
- Działa przy wszystkich trzech podziałach na farby; podział, raster
  i przesunięcia warstw bez zmian.
- W makrach drugie ustawienie kroków `RISO1`, `RISO2` i `RISO4`; bez niego
  wynik jest taki jak dotąd.

**Kodak Photo CD do 3072 × 2048** (`uPcdPcx.pas`, `uImageIO.pas`,
`uOpenImageDlg.pas`):
- pliki `.pcd` otwierają się w rozdzielczości 3072 × 2048, a gdy plik jej nie
  ma, w 1536 × 1024; wcześniej zawsze 768 × 512. Z pliku uciętego czytana jest
  największa rozdzielczość, która ocalała w całości;
- najwyższa rozdzielczość Photo CD, 6144 × 4096 z płyt Pro Photo CD (Base 64,
  osobne pliki), nie jest obsługiwana;
- światła jaśniejsze niż biel, które Kodak zapisuje w pliku, zachowują
  szczegóły (chmury, jasny piasek, lampy); wcześniej były obcinane do bieli;
- jasność według krzywej Kodaka, odtworzonej z obrazów zapisanych w PaintShop
  Pro (biblioteka Kodaka): średnie i jasne tony są trochę ciemniejsze niż
  w 2.0, cienie prawie bez zmian;
- okno Otwórz i Informacja o obrazie podają wymiary największego obrazu,
  Informacja o obrazie także kompresję (stratna, Huffman).

**Okno O programie: nowy układ** (`AboutBoxUnit.pas`,
`about_logo.rc`, nowy `about_picture.bmp`, `i18n/*.tsv`) — adres
strony stoi pod nazwą i opisem programu, a biblioteki (Skia, LittleCMS) osobno;
wiersze nad linią bez kropek na końcu.
Po lewej „Dziewczyna z perłą” Vermeera w palecie MagicWB z programu, znaczek
„Powered by Delphi” w stopce obok copyrightu.

**Przejrzystość otwiera się z Siłą +40** (`frmClarityDlg.pas`) — przy zerze
samo OK nic nie zmieniało i wyglądało to na niedziałający efekt.

**Eksport PDF** (`fMain.pas`) — zdjęcie poziome trafia na stronę poziomą;
na pionowej zajmowało około połowy kartki.

**Przerywanie przetwarzania wsadowego i Timelapse** (`fMain.pas`,
`frmTimelapseDlg.pas`, `i18n/*.tsv`):
- krzyżyk w oknie postępu przetwarzania wsadowego przerywa serię, jak Anuluj;
  wcześniej chował okno, a seria szła do końca; Alt+F4 działa tak samo,
  także w Timelapse;
- drugiej serii nie da się włączyć w trakcie pierwszej;
- zamknięcie programu w trakcie serii wywołuje pytanie.

**Mozaika z fugą: liczba płytek w rzędzie** (`frmMosaicDlg.pas`,
`frmMosaicDlg.dfm`, `i18n/*.tsv`, `tools/i18n_common.ps1`) — pod suwakami
napis „Płytek w rzędzie: ok. …”, który zmienia się razem z suwakiem Wielkość
płytek. Liczba dotyczy szerokości całego zdjęcia, także przy zaznaczeniu.
Wynik efektu i makra bez zmian.

### Fixed

**Błąd: Eksport porównania otwierał się bez nazwy i w folderze używanym
ostatnio** (`fMain.pas`) — teraz w folderze zdjęcia, z nazwą zdjęcia i dopiskiem
„_porównanie”; dla obrazu ze schowka nazwa zostaje pusta, jak w Zapisz jako.

**Błąd: „[NAGRYWANIE]” w tytule okna po polsku we wszystkich językach**
(`fMain.pas`) — teraz „Nagrywanie makra” w języku programu.

**Błąd: po nagrywaniu makra z paska stanu znikała nazwa zdjęcia** (`fMain.pas`)
— wraca po zatrzymaniu i po anulowaniu, a napis „Nagrywanie makra…” zostaje
na pasku przez całe nagrywanie, także po obrocie i zmianie rozmiaru.

**Błąd: brak czasu na pasku stanu** (`fMain.pas`) po Lustrze, Obrocie 180°,
Zmianie rozmiaru, Dopasowaniu do rozmiaru z przycięciem, Kafelkowaniu
i przycięciu.

**Błąd: Ponów czynne w menu Edycja, gdy nie było czego ponawiać** (`fMain.pas`).

**Błąd: w oknie Stereogram wartość Głębi nachodziła na podpis**
(`frmStereogramDlg.pas`) — po hiszpańsku i portugalsku.

**Błąd: ucięte napisy w oknach Jakość zapisu i Porównanie dwóch obrazów**
(`frmQualityDlg.pas`, `frmCompareDlg.pas`) — w Jakości zapisu po angielsku,
niemiecku, czesku i afrykanersku brakowało końca listy formatów w ramce
z informacjami o zdjęciu; w Porównaniu dwóch obrazów po hiszpańsku, włosku
i portugalsku nie mieścił się napis pola o pierwotnych rozmiarach.

**Błąd: czarne rogi po obrocie bardzo szerokiej panoramy** (`uTransform.pas`,
`fMain.pas`) — „Przytnij do prostokąta” przy kącie do 10° nie przycinało
obrazu, gdy z wysokości albo szerokości zostałaby najwyżej połowa, choć podgląd
pokazywał przycięty. Dotyczy też maski ochronnej i makr; zwykłe zdjęcia bez
zmian.

**Błąd: czarne piksele w rogach po Obrocie o dowolny kąt** (`uTransform.pas`) —
przy „Przytnij do prostokąta” i kącie do 10° w rogach zostawały kreski z
czarnego tła, tym dłuższe, im mniejszy kąt. Teraz jest tam powielony brzeg
zdjęcia; rozmiar wyniku bez zmian, także w makrach.

**Błąd: ramka „Informacje o pliku” zasłaniała pola w oknie Otwórz**
(`uOpenImageDlg.pas`) — po powiększeniu okna ramka zostawała na dawnej
wysokości i nachodziła na „Nazwa pliku” i „Pliki typu”. Teraz przesuwa się
razem z oknem i dopasowuje szerokość, z mniejszym migotaniem.

**Błąd: po makrze i po Powtórz pasek stanu nie pokazywał czasu** (`fMain.pas`)
— po makrze jest teraz łączny czas kroków, po Edycja → Powtórz czas operacji.

**Komiks: podpisy Kolory i Grubość z dwukropkiem** (`frmComicDlg.pas`) — jak
Czułość krawędzi obok.

**Błąd: Eksport porównania odmawiał, gdy obraz był wklejony ze schowka**
(`fMain.pas`) — po lewej jest teraz obraz z chwili wklejenia, ten sam, który
przywraca Przywróć oryginał. Tak samo dla innych obrazów bez pliku (otwarty
fragment, odzyskany obraz).

**Błąd: w opisie XMP zostawała miniatura sprzed zmian** (`uImageIO.pas`) — przy
zapisie z zachowaniem informacji o zdjęciu przechodziła do nowego pliku stara
miniatura (`xmp:Thumbnails`), także z miejscami później zamalowanymi; teraz
jest usuwana, a reszta opisu zostaje.

**Błąd: maska ochronna zaczynała od „Odkryj”** (`fMain.pas`) — po uruchomieniu
programu pierwsze malowanie maski nic nie robiło; teraz na początku wybrane
jest „Zakryj”.

**Błąd: czarna plama po usuwaniu czerwonych oczu przy zbyt dużej ramce**
(`uDistort.pas`) — ramka na oboje oczu zostawiała czerwone źrenice i czarną
plamę między nimi, a na całym oku czerniało całe oko; teraz program sam
znajduje czerwone źrenice w ramce.

**Błąd: usuwanie czerwonych oczu zamalowywało tęczówkę** (`uDistort.pas`) —
czarny krążek był większy od źrenicy, miał ostry brzeg i zmniejszał biały
błysk; teraz program odejmuje samą czerwień, a tęczówka, miękki brzeg i błysk
zostają ze zdjęcia. Bardzo blade źrenice i oczy zwierząt po staremu.

**Błąd: czarna plama na oku bez czerwieni** (`uDistort.pas`, `fMain.pas`,
`i18n/*.tsv`) — gdy w zaznaczeniu nie było czerwonej źrenicy, polecenie
zamalowywało cały środek; teraz zdjęcie zostaje bez zmian i jest komunikat.
Żółta tęczówka i ruda sierść nie są już brane za czerwone źrenice (warunek
barwy w `FindRedPupils`); oczy kota działają przy zaznaczonej samej źrenicy.

**Błąd: Obrót o dowolny kąt ustawiony na 180° rozmywał zdjęcie** (`fMain.pas`)
— w wersji 64-bitowej ginęło ok. 17% drobnych szczegółów; teraz równe 90°
i 180° dają co do piksela to samo, co zwykłe obroty, w obu wersjach.

**Błąd: zapis JPEG, PNG i WebP na pełnym dysku niszczył poprzedni plik**
(`uImageIO.pas`) — pusty albo ucięty plik zastępował dobry, a program nie
zgłaszał błędu; teraz poprzedni plik zostaje i jest komunikat.

**Błąd: schodkowy i ciemny brzeg wyciętego obiektu po zmianie rozmiaru**
(`uTransform.pas`, `fMain.pas`) — przezroczystość nie była wygładzana,
a w brzeg wchodził kolor ukryty pod wymazanym tłem; dotyczyło też dopasowania
do rozmiaru z przycięciem, obrotu o dowolny kąt i perspektywy, a sam kolor
brzegu także przetwarzania wsadowego. Półprzezroczyste miejsca widać teraz
na ekranie na tle szachownicy; wcześniej wyglądały na nieprzezroczyste.

**Błąd: Automatyczna jasność robiła z czerni szarość z ziarnem**
(`uAutoCorrect.pas`, `frmAutoCorrectDlg.pas`, `fMain.pas`, `uMacros.pas`) —
rozjaśnianie obejmowało także czerń; teraz czerń zostaje czarna.

**Błąd: Automatyczna jasność ściemniała dobrze naświetlone jasne zdjęcia**
(te same pliki) — biała ściana i kartka szarzały, a twarz pod światło
ciemniała; teraz przyciemniane są tylko zdjęcia prześwietlone. Makra nagrane
wcześniej dają ten sam wynik co dotąd.

**Błąd: rozmazana plama po Usuwaniu obiektów** (`uObjectRemoval.pas`) — gdy
zaznaczenie dotykało czegoś dużo jaśniejszego albo ciemniejszego, kolor
rozlewał się na wypełnione miejsce; teraz granica zostaje ostra.

**Błąd: czerwone ziarno po Automatycznych tonach i kolorach** (te same pliki) —
na zdjęciu prawie bez czerwieni, np. z niebieskiego akwarium, czerwień była
wzmacniana nawet 18 razy; teraz najwyżej 3 razy mocniej niż pozostałe kolory.
Makra nagrane wcześniej dają ten sam wynik co dotąd.

**Błąd: Automatyczna korekta liczyła wymazane tło** (`uAutoCorrect.pas`,
`frmAutoCorrectDlg.pas`, `fMain.pas`) — czerń pod przezroczystością była brana
za cienie zdjęcia; tak samo w makrach i przetwarzaniu wsadowym.

**Błąd: angielski komunikat przy za dużym rozmiarze** (`frmResizeDlg.pas`,
`i18n/*.tsv`) — okno Zmiana rozmiaru podaje największy możliwy rozmiar
i zostaje otwarte.

**Błąd: angielskie tytuły okien komunikatów** (`fMain.pas`), np. „Information”
— teraz „Fotografista”.

**Błąd: bardzo wolne zniekształcenia** (`uDistort.pas`) — Dystorsja, Dystorsja
łukowa, Wir, Rybie oko, Fale wodne i Zniekształcenie biegunowe trwały na
zdjęciu 24 MP 15–21 sekund, bo lista wierszy zdjęcia była kopiowana przy każdym
pikselu; wynik bez zmian.

**Błąd: podgląd Posteryzacji pokazywał inne kolory niż wynik**
(`frmQuantizeDlg.pas`, `uQuantize.pas`) — przy kilku kolorach paleta liczona
z miniatury wypadała inaczej niż z całego zdjęcia; teraz podgląd i OK biorą tę
samą, liczoną raz przy otwarciu okna. Wynik bez zmian, a przy wielu kolorach
na dużym zdjęciu jest około dwa razy szybciej.

**Błąd: rozmycie zamykało program przy obrazie o boku 1 piksela**
(`uConvolution.pas`, `uMipMap.pas`) — także inne efekty z rozmyciem, np. Efekt
Ortona i Linoryt.

**Błąd: okno „Nie odpowiada” przy usuwaniu dużego obiektu** (`fMain.pas`) —
liczenie trwające ponad 5 sekund wyglądało na zawieszenie programu.

**Błąd: przesunięte kolory plików AVIF** (`uImageIO.pas`) — kodek Windows liczy
je zawsze macierzą BT.709, także gdy plik podaje BT.601; program przelicza je po
wczytaniu, o ile kodek nadal ma ten błąd.

**Błąd: wyblakłe kolory plików PNG oznaczonych jako Display P3** (`uImageIO.pas`)
— przestrzeń barw zapisana w bloku `cICP` była pomijana i zdjęcie szło jak
sRGB; teraz jest przeliczane jak przy profilu ICC. PNG z HDR (PQ, HLG) bez zmian.

**Błąd: zapisane zdjęcie z telefonu nadal mówiło o filmie i mapie HDR**
(`uImageIO.pas`) — zapis nie przenosi filmu (Motion Photo), mapy HDR (Ultra HDR)
ani mapy głębi, ale ich opis zostawał w XMP; teraz jest usuwany, reszta XMP
zostaje.

**Błąd: eksport PDF otwierał się bez nazwy pliku i w folderze używanym
ostatnio** (`fMain.pas`), a nie w folderze zdjęcia.

**Błąd: obraz WebP, AVIF, HEIC albo JPEG XL z końcówką innego formatu się nie
otwierał** (`uImageIO.pas`, `uOpenImageDlg.pas`, `frmFileInfoDlg.pas`,
`frmExifFrameDlg.pas`) — np. zdjęcie z internetu zapisane jako `.jpg`; format
jest rozpoznawany po zawartości pliku.

**Błąd: zdjęcie upuszczone na program przy otwartym oknie efektu podmieniało
obraz, na którym to okno pracuje** (`fMain.pas`) — teraz jest pomijane.

**Błąd: program otwierał się poza ekranem** (`uPrefs.pas`), gdy okno było na
monitorze, który potem odłączono.

**Błąd: „Zapisz jako” i eksport CMYK ucinały nazwę z kropkami** (`fMain.pas`) —
`Wakacje 12.05.2024.jpg` zapisywało się jako `Wakacje 12.05.png`.

**Błąd: „Zapisz jako” i eksport CMYK otwierały się w folderze używanym
ostatnio** (`fMain.pas`), a nie w folderze zdjęcia — np. po otwarciu zdjęcia
dwuklikiem albo z listy ostatnich plików.

**Okno zapisu pamięta folder dla serii zdjęć** (`fMain.pas`) — następne zdjęcie
z tego samego folderu zapisuje się tam, gdzie poprzednie; pierwsze i zdjęcie
z innego folderu otwiera okno w folderze zdjęcia. Osobno dla Zapisz jako,
eksportu CMYK i PDF, do zamknięcia programu.

**Błąd: Cofnij po Wklej i po Porównaj dwa obrazy** (`fMain.pas`) przywracało
obraz bez wymazań, bez maski ochronnej i bez nazwy pliku; wklejenie usuwa też
zaznaczenie poprzedniego obrazu.

**Błąd: nazwy z literami spoza języka systemu** (`uPrefs.pas`) psuły się na
liście ostatnich plików, w nazwach własnych ustawień Duotone i w ścieżce
profilu wydruku.

**Błąd: „Usuń lokalizację (GPS)” zostawiało współrzędne w XMP** (`uImageIO.pas`):
- usuwane są teraz wszystkie właściwości XMP o nazwie zaczynającej się od GPS,
  także zapisane przez drony DJI (`drone-dji:GpsLatitude`), nie tylko `exif:GPS…`;
- XMP w UTF-16 albo o uszkodzonej budowie jest przy tej opcji pomijany
  w całości; bez niej przechodzi bez zmian.

**Błąd: źle zakodowany znak w opisie XMP przerywał zapis zdjęcia**
(`uImageIO.pas`) — zapis się udaje, a opis zostaje; dotyczyło też okna
Informacje o obrazie.

**Błąd: uszkodzony XMP w pliku TIFF zabierał też IPTC** (`uImageIO.pas`).

**Błąd: bardzo długi zapis przy uszkodzonym XMP** (`uImageIO.pas`) — XMP jest
czytany jednym przejściem zamiast wyrażeniami regularnymi.

**Błąd: pasek o złej jasności przy krawędziach zdjęcia po Przejrzystości**
(`frmClarityDlg.pas`) — wyrównane wagi przy brzegach; środek zdjęcia bez zmian.

**Błąd: zapis nie udawał się, gdy inny program zajął plik na chwilę**
(`uImageIO.pas`) — antywirus albo OneDrive mógł zablokować świeżo zapisany
plik przed dopisaniem metadanych; próba jest teraz ponawiana przez ok. sekundę.

**Błąd: zapis nie udawał się przy ścieżce od 247 znaków** (`uImageIO.pas`,
`fMain.pas`, `frmTimelapseDlg.pas`) — pliki tymczasowe mają krótkie nazwy,
więc działa każda ścieżka do 259 znaków; także PDF, CMYK i Timelapse.

- Poprawka: komunikat po przerwaniu przetwarzania wsadowego i Timelapse
  zaczynał się od „Anuluj”, teraz od „Przerwano” (`fMain.pas`,
  `frmTimelapseDlg.pas`, `i18n/*.tsv`).

**Błąd: przetwarzanie wsadowe mogło nadpisać oryginały** (`frmBatchDlg.pas`) —
ten sam folder wskazany inną drogą (dysk sieciowy, SUBST, dowiązanie) jest
teraz rozpoznawany.

**Błąd: dwa uruchomione programy kasowały sobie makra** (`uMacros.pas`) — zapis
łączy zmiany z obu; makro zmienione w obu zostaje w dwóch wersjach.

**Błąd: uszkodzony `macros.json` zabierał makra bez ostrzeżenia** (`uMacros.pas`,
`fMain.pas`, `i18n/*.tsv`) — brakujące makra wracają z kopii `.bak`, a program
mówi o tym po starcie; uszkodzony plik zostaje jako `.bad` i nie zastępuje
dobrej kopii.

**Błąd: miękki brzeg zaznaczenia znikał w podglądzie efektów**
(`uEffectScale.pas`, `fMain.pas`) — przy wtapianiu krawędzi każde odmalowanie
okna mieszało brzeg od nowa; dotyczyło też podglądu 100%. Gotowe zdjęcie było
poprawne.

**Błąd: podgląd efektu nie pokazywał maski ochronnej bez zaznaczenia**
(`fMain.pas`, `frmOldPrintDlg.pas`) — chronione miejsca wyglądały na zmienione,
choć na gotowym zdjęciu zostawały bez zmian; Automatyczna korekta nie pokazywała
w podglądzie także zaznaczenia.

**Błąd: Odnawianie starej odbitki mierzyło kolory także obok zaznaczenia**
(`uPrintRestore.pas`, `frmOldPrintDlg.pas`) — biała ramka skanera tuż za
zaznaczeniem osłabiała wynik; bez zaznaczenia nic się nie zmienia.

**Błędy w Linii zagięcia** (`uPrintRestore.pas`):
- na odcinku stromszym niż 45° linia schodziła z zagięcia;
- za końcem krótkiej linii zostawał widoczny szew;
- dwa kliknięcia blisko siebie na końcu linii kierowały jej przedłużenie
  w poprzek zdjęcia.

**Miejsca o tym samym kolorze** (`uPrintRestore.pas`):
- wskazane miejsca dostają prawie cały wspólny kolor (wcześniej ok. 70%),
  więc te same kliknięcia dają mocniejsze wyrównanie niż w 2.0;
- trzy kanały liczą się równolegle.

- Poprawka: niedostępny folder w przetwarzaniu wsadowym daje jeden komunikat
  z powodem (`fMain.pas`).
- Poprawka: ostrzeżenie w przetwarzaniu wsadowym mówi wprost, że przy włączonym
  skalowaniu przycięcie z makra jest pomijane (`frmBatchDlg.pas`, `i18n/*.tsv`).
- Poprawka: przezroczystość po kroku „Obraz z kostek” w przetwarzaniu
  wsadowym (`fMain.pas`).
- Poprawka: lista w oknie makr zgadza się z makrami także po nieudanym zapisie
  (`fMain.pas`).
- Poprawka: eksport makra zapisuje samą nazwę pliku także przy ścieżce
  z ukośnikami `/`, a import odrzuca makro z tekstem w miejscu liczby
  (`uMacroExchange.pas`).

## [24-12.2026] — wersja 2.0

### Added

**Odnawianie starej odbitki** (`uPrintRestore.pas`, `frmOldPrintDlg.pas`,
`frmOldPrintDlg.dfm`, `fMain.pas`, `uMacros.pas`, `i18n/*.tsv`):
- nowe okno w menu Retusz: przywraca kolory i kontrast wyblakłej odbitki,
  każdy barwnik osobno; suwaki Odnowienie kolorów, Temperatura i Jasność;
- Linia zagięcia: kilka kliknięć wzdłuż załamania wyrównuje część odbitki,
  która ma inny kolor;
- Miejsca o tym samym kolorze: kliknięcia na całej odbitce (zalecane co
  najmniej 6) wyrównują przebarwienia różne w różnych miejscach;
- krok makra i przetwarzanie wsadowe z trzema suwakami, bez wskazanych
  punktów (należą do jednego zdjęcia).

**Odczyt zdjęć RAW z aparatów** (`uImageIO.pas`, `fMain.pas`,
`frmExifFrameDlg.pas`, `i18n/*.tsv`):
- DNG, CR2, CR3, NEF, ARW, ORF, RW2, RAF i PEF, tylko odczyt, przez kodek
  z Microsoft Store; program dostaje gotowe zdjęcie 8-bitowe, bez okna
  wywoływania;
- brak kodeka RAW, HEIC albo AVIF: komunikat z jego nazwą i przyciskiem
  „Otwórz Microsoft Store”; osobny komunikat, gdy kodek jest, ale nie zna
  odmiany pliku;
- obraz niezgodny z podglądem zapisanym przez aparat (kolorowe pasy przy
  nowych modelach) zastępuje zdjęcie z aparatu, jeśli ma pełny rozmiar;
  mniejszego program nie podstawia, plik się wtedy nie otwiera;
- dane EXIF z plików RAW w oknie informacji, w ramce z danymi EXIF i przy
  zapisie;
- przeglądanie katalogu: z pliku RAW przechodzi się tylko do innych RAW,
  z pozostałych zdjęć RAW są pomijane (aparat zapisuje RAW obok JPEG).

**Odczyt JPEG XL** (`uImageIO.pas`, `fMain.pas`, `uOpenImageDlg.pas`,
`frmExifFrameDlg.pas`, `frmFileInfoDlg.pas`, `frmTimelapseDlg.pas`,
`i18n/*.tsv`):
- pliki `.jxl`, tylko odczyt, przez kodek z Microsoft Store; wymaga
  Windows 11 24H2 lub nowszego, na starszym systemie osobny komunikat;
  brak kodeka: komunikat z przyciskiem „Otwórz Microsoft Store”;
- przezroczystość, obrót z EXIF, profil kolorów i odcienie szarości,
  także w plikach 10–16-bitowych (obraz w programie jest 8-bitowy);
- piksele plików ponad 8 bitów i profil są czytane przez
  `IWICBitmapSourceTransform2`: zwykłą drogą kodek oddaje zbyt jasne
  szarości i gubi profil inny niż sRGB;
- EXIF, XMP i DPI w oknie informacji i przy zapisie do innego formatu;
- także przetwarzanie wsadowe (przy „Jak w oryginale” zapis jako JPEG),
  przeglądanie folderu, ramka z danymi EXIF i Timelapse.

**Ustaw jako tapetę** (`fMain.pas`, `fMain.dfm`, `i18n/*.tsv`) — obraz
z programu na pulpit, z menu Plik, razem z niezapisanymi zmianami; pytanie
przed zmianą, kopia `Fotografista_wallpaper.png` (w Windows 7 `.bmp`)
w folderze Obrazy, bez EXIF. Ułożenie obrazu według ustawień Windows.

**Informacja o obrazie: miejsce i kierunek zdjęcia** (`frmFileInfoDlg.pas`,
`frmFileInfoDlg.dfm`, `i18n/*.tsv`):
- przycisk „Pokaż na mapie”: miejsce zdjęcia w przeglądarce, na mapie
  OpenStreetMap;
- przycisk „Widok z ulicy”: Google Maps w miejscu zdjęcia, w kierunku
  zapisanym przez aparat; raz na uruchomienie programu rada na wypadek
  czarnego ekranu;
- oba nieczynne, gdy zdjęcie nie ma lokalizacji; współrzędne wychodzą
  z komputera dopiero po kliknięciu;
- wiersz „Kierunek zdjęcia” w sekcji Zdjęcie: strona świata i stopnie.

**Przetwarzanie wsadowe: wybór formatu i pliki RAW** (`frmBatchDlg.pas`,
`frmBatchDlg.dfm`, `fMain.pas`, `i18n/*.tsv`):
- lista Format: „Jak w oryginale”, JPEG, PNG, TIFF albo WebP; po zmianie
  formatu plik zachowuje datę oryginału;
- zdjęcia RAW, domyślnie zapisywane jako JPEG; RAW leżący obok tego samego
  zdjęcia w innym formacie jest pomijany, a podsumowanie podaje liczbę;
- „Tylko kopiuj pod nową nazwą” nadal kopiuje pliki bez przeliczania, teraz
  także RAW;
- podsumowanie podaje nazwę każdego nieudanego pliku i powód (najwyżej 10),
  wcześniej tylko liczbę; przy braku kodeka propozycja otwarcia Microsoft
  Store.

**Wymiana makr: pliki .fmacro** (`uMacroExchange.pas`, `uMacros.pas`,
`fMain.pas`, `i18n/*.tsv`):
- import i eksport makr w oknie Zarządzanie makrami, z autorem i opisem;
  „Eksportuj wszystkie...”, import wielu plików naraz, także przez
  przeciągnięcie na okno programu;
- przy powtórzonych nazwach jedno pytanie: Nadpisz, Zachowaj oba albo Pomiń;
- obcy plik jest sprawdzany przed dodaniem; z logo i pliku LUT zapisuje się
  tylko nazwa, bez ścieżki z dysku autora, a brakujący plik program prosi
  wskazać;
- brak pliku z logo zatrzymuje makro i przetwarzanie wsadowe przed startem.

**Makra z programu** (`uMacros.pas`, `fMain.pas`, `frmBatchDlg.pas`,
`uPrefs.pas`, `i18n/*.tsv`):
- osiem gotowych makr: Podbicie starych zdjęć ze smartfona, Nadruk na
  koszulkę, Odświeżenie starej odbitki, Czarno-biała odbitka, Zdjęcie ze
  starego albumu, Krajobraz bez mgły, Slajd z wakacji i Zdjęcie do
  powieszenia; także w przetwarzaniu wsadowym;
- pole „Makra z programu” chowa je i pokazuje.

**Okno Historia** (`frmHistoryDlg.pas`, `frmHistoryDlg.dfm`, `fMain.pas`,
`uUndo.pas`, `i18n/*.tsv`):
- Edycja → Historia...: lista kroków, także cofniętych; OK albo dwuklik
  wraca do wybranego; pod listą liczba kroków i wolna pamięć;
- przy nagrywaniu makra pytanie, bo cofnięte kroki wypadają też z makra;
- menu Edycja podaje nazwę kroku przy Cofnij i Ponów.

**Usuwanie obiektów** (`uObjectRemoval.pas`, `fMain.pas`,
`frmToolsDlg.pas`, `frmToolsDlg.dfm`, `Fotografista.dpr`, `i18n/*.tsv`):
- nowe narzędzie w panelu Retusz: zamalowany obiekt znika, a jego miejsce
  wypełnia tło dobrane z okolicy, z kolorem dopasowanym do brzegów;
- lewy przycisk myszy maluje, prawy ściera zamalowanie; Enter albo Usuń
  wypełnia miejsce, Esc, Wyczyść albo Cofnij kasuje samo zamalowanie;
- Esc w trakcie liczenia przerywa je: zdjęcie i zamalowanie zostają,
  historia Cofnij bez zmian;
- miejsca pod maską ochronną i przezroczyste zostają nietknięte i nie są
  źródłem wypełnienia.

**Wygląd z pliku LUT (.cube)** (`uLut3D.pas`, `frmLutDlg.pas`,
`frmLutDlg.dfm`, `fMain.pas`, `fMain.dfm`, `uMacros.pas`, `i18n/*.tsv`):
- nowe okno w menu Fotografia: gotowy wygląd kolorów z pliku `.cube`
  i suwak siły 0–100;
- 10 wyglądów wbudowanych w program: Wyblakła odbitka, Stonowany film,
  Matowa czerń, Surowe srebro, Barwny slajd, Ciepły wieczór, Chłodny
  poranek, Turkus i pomarańcz, Złota jesień i Pastele; pole „Wyglądy
  z programu” chowa je i pokazuje (`wyglady.rc`, `uPrefs.pas`);
- lista pokazuje wszystkie pliki `.cube` z katalogu wybranego pliku,
  podgląd zmienia się przy przechodzeniu po liście strzałkami;
- tablice 3D do 65 × 65 × 65 i 1D, także pliki z DaVinci Resolve
  z zakresem wejściowym; plik z tablicą 1D i 3D naraz jest odrzucany;
- uwaga pod suwakiem, gdy tablica bardzo mocno zwiększa kontrast (zwykle
  przeznaczona do filmów w płaskim profilu Log);
- uszkodzony plik: powód pod suwakiem, zdjęcie bez zmian, OK nieaktywne;
- krok makra LUT3D (ścieżka i siła); brak pliku jest zgłaszany przed
  startem makra, przetwarzania wsadowego i polecenia Powtórz.

**Autochrom** (`uAutochrome.pas`, `frmAutochromeDlg.pas`,
`frmAutochromeDlg.dfm`, `fMain.pas`, `fMain.dfm`, `uMacros.pas`,
`uMacroExchange.pas`, `i18n/*.tsv`):
- nowe okno w menu Fotografia: barwne zdjęcie na szklanej płycie z początku
  XX wieku; kilka przygaszonych barw, miękki rysunek i barwne ziarno
  skrobi, najlepiej widoczne na jasnym, gładkim tle;
- lista Stan płyty: Dobrze zachowana, Zaróżowiona, Zazieleniona, Niebieskie
  cienie; suwaki Nasycenie (0–200), Wielkość ziarna (50–200%)
  i Ziarnistość (0–200);
- podgląd całego zdjęcia i fragmentu 100%, zgodnego z wynikiem; wielkość
  ziarna i rozmycie dopasowane do rozmiaru zdjęcia;
- krok makra AUTOCHROME (stan płyty|nasycenie|wielkość|ziarnistość), także
  w przetwarzaniu wsadowym.

**Balans bieli — Temperatura i Zabarwienie** (`frmWBDlg.pas`,
`frmWBDlg.dfm`, `fMain.pas`, `uMacros.pas`, `i18n/*.tsv`):
- dwa nowe suwaki od −100 do +100: Temperatura (zimniej — cieplej)
  i Zabarwienie (zieleń — magenta), nad suwakami czerwonym, zielonym
  i niebieskim;
- szarości w półtonach zachowują jasność, a jasne miejsca swoją barwę:
  ochłodzona biel jest niebieskawa, nie turkusowa;
- kliknięcie w podgląd i Automatycznie zerują oba nowe suwaki;
- przycisk Resetuj; razem z Automatycznie stoi nad suwakami, na dole okna
  zostają tylko OK i Anuluj;
- makra zapisują pięć liczb, starsze z trzema działają jak dotąd.

**Miękkość krawędzi pędzli** (`fMain.pas`, `frmToolsDlg.pas`,
`frmToolsDlg.dfm`, `uHealBrush.pas`, `i18n/*.tsv`):
- nowy suwak 0–100 w panelu Retusz, wspólny dla pędzli malowania,
  klonowania, jasności, ostrości, nasycenia i zamiany koloru; 0 — twarda
  krawędź i działanie jak dotąd (wartość początkowa);
- przy miękkości powyżej 0 brzeg nie zależy od szybkości ruchu myszy,
  a jedno pociągnięcie działa z ustawioną siłą i się nie sumuje;
  mocniejszy efekt daje następne pociągnięcie;
- drugi okrąg w kursorze pokazuje, dokąd pędzel działa z pełną siłą.

**Dodawanie i odejmowanie zaznaczeń** (`uSelection.pas`, `fMain.pas`,
`fMain.dfm`, `frmSelDlg.pas`, `frmSelDlg.dfm`, `i18n/*.tsv`):
- panel Zaznaczenie, przyciski Nowe, + (A) i − (S); przytrzymany
  klawisz A albo S działa tak samo bez otwierania panelu; zamknięcie panelu
  przywraca Nowe;
- działa z prostokątem, elipsą, lassem, lassem magnetycznym, różdżką
  i poleceniem Zaznacz kolor lub tony (tu decyduje włączony przycisk);
- kursor z dużym plusem albo minusem; znak zakazu, gdy nie ma od czego
  odejmować; Esc albo prawy przycisk przerywa rysowany kawałek;
- połączone zaznaczenie ma osiem uchwytów wspólnej ramki, bez węzłów;
  Cofnij usuwa je w całości;
- Usuń czerwone oczy: dwoje oczu zaznaczonych razem poprawia się naraz;
- Cofnij usuwa zaznaczenie także na zdjęciu bez wcześniejszych zmian;
  Ustaw wymiary zaznaczenia jest wyszarzone przy zaznaczeniu, które nie
  jest prostokątem ani elipsą.

**Usuwanie skaz** (`uHealBrush.pas`, `fMain.pas`, `fMain.dfm`,
`frmToolsDlg.pas`, `frmToolsDlg.dfm`, `Fotografista.dpr`, `i18n/*.tsv`):
- Retusz → Usuwanie skaz... albo pierwsza pozycja listy w panelu Retusz:
  pędzel, który sam znajduje skazę i ją usuwa, bez wskazywania źródła;
- Plamy i pryszcze: usuwa skazę i wygładza skórę w tym miejscu; małą
  plamkę wystarczy kliknąć, większą trzeba zamalować razem
  z zaczerwienieniem;
- Rysy i pęknięcia: do starych zdjęć, skanów i reprodukcji obrazów;
  zmienia tylko cienkie ciemne i jasne linie oraz kurz, reszta
  zamalowanego miejsca zostaje; w miejscu rysy zostaje faktura z okolicy
  (tapeta, tkanina, ziarno), nie rozmyta smuga;
- Siła: w Plamach i pryszczach krycie poprawki (przy małych
  wartościach skaza słabnie stopniowo, po kilku kliknięciach), w Rysach i pęknięciach czułość
  wykrywania; działa w zaznaczeniu i omija maskę ochronną.

**Zaznacz kolor lub tony** (`frmSelectColorRangeDlg.pas`,
`frmSelectColorRangeDlg.dfm`, `uSelection.pas`, `fMain.pas`, `fMain.dfm`,
`Fotografista.dpr`, `i18n/*.tsv`):
- Narzędzia → Zaznacz kolor lub tony...: zaznacza na całym zdjęciu kliknięty
  kolor (także w kilku osobnych miejscach) albo same światła, półtony lub
  cienie; odpowiednik Select by Color Range z PhotoImpacta;
- kliknięcie w podgląd wybiera kolor, z Shift dodaje kolejny, z Alt
  odejmuje; Tolerancja i Miękkość przejścia; podgląd jako maska albo
  przyciemnione zdjęcie;
- zaznaczenie może być miękkie (krycie 0–255): efekty, pędzle, gumka,
  wiaderko i Del działają słabiej tam, gdzie krycie jest mniejsze; obrys
  biegnie w połowie krycia, widok maski pokazuje rzeczywiste krycie;
  odwracanie, powiększanie, zmniejszanie, przesuwanie i skalowanie
  zachowują miękkość; maska ochronna pozostaje twarda.

**Automatyczna jasność** (`uAutoCorrect.pas`, `frmAutoCorrectDlg.pas`,
`frmAutoCorrectDlg.dfm`, `fMain.pas`, `fMain.dfm`, `uMacros.pas`,
`i18n/*.tsv`):
- Korektor → Automatyczna korekta...: czwarta opcja, Automatyczna jasność;
  rozjaśnia albo przyciemnia półtony zdjęcia, które ma pełny zakres, ale
  za ciemny środek (pochmurny dzień, jasne niebo), czyli tam, gdzie tony,
  kontrast i kolory nic nie zmieniają;
- miara z mediany jasności L* (Lab), więc jasne niebo jej nie zawyża;
  zmienia się samo L*, kolory prawie bez zmian (autobus nie robi się
  jaskrawy, kamień nie różowieje); czerń i biel na miejscu;
- zdjęcie poprawnie naświetlone zostaje bez zmian; siła ograniczona, żeby
  nie spłaszczać zdjęcia — bardzo ciemne rozjaśnia się dalej poleceniem
  Powtórz (Ctrl+F), aż dojdzie do celu, potem nic już nie zmienia;
- z Automatycznym kontrastem najlepiej najpierw jasność, potem kontrast;
- w makrach (AUTOBRIGHT), przetwarzaniu wsadowym i z poleceniem Powtórz;
  dymek pozycji menu wymienia teraz także jasność.

**Reflektor** (`frmSpotlightDlg.pas`, `fMain.pas`, `fMain.dfm`,
`uMacros.pas`, `uTitleBar.pas`, `Fotografista.dpr`, `i18n/*.tsv`):
- Efekty → Artystyczne → Reflektor... (pod Winietowaniem): snop światła
  z lampy, reszta zdjęcia ciemniejsza, jak Lights w PhotoImpakcie;
- lampa stoi nad punktem klikniętym w podglądzie; plama to przekrój
  stożka światła: lampa z góry daje koło, nachylona owal, leżąca na
  stole klin od lampy; światło słabnie z odległością od lampy;
- Naświetlenie 0–200%, Otoczenie 0–100% z kolorem, Światło 0–100%
  z kolorem (biały, żarówka, świeca, chłodny albo inny), Zasięg,
  Rozwarcie snopa 1–90°, Miękkość brzegu, Wysokość lampy 0–90°,
  Kierunek 0–359°; ustawienia neutralne nie zmieniają bieli;
- wykres lampy z boku: czerwony węzeł ustawia wysokość i zasięg,
  granatowe rozwarcie; na podglądzie zielony uchwyt kierunku; węzły
  i suwaki przesuwają się razem;
- działa z zaznaczeniem, w makrach i z poleceniem Powtórz.

**Obraz z liter** (`frmAsciiArtDlg.pas`, `fMain.pas`, `fMain.dfm`,
`uMacros.pas`, `Fotografista.dpr`, `i18n/*.tsv`):
- Efekty → Artystyczne → Obraz z liter...: zdjęcie przerysowane znakami
  czcionki Consolas; każda komórka dostaje znak o zaczernieniu zbliżonym
  do jej jasności, zaczernienie mierzone z rysunku samego znaku;
- znaki: symbole, litery i cyfry, bloki, znaki binarne (spacja, 1, 0 —
  pośrednie tony oddaje siła koloru znaku);
- kolory: czarne na białym, białe na czarnym, w kolorach zdjęcia na
  czarnym, w kolorach zdjęcia na białym (gęstość z najciemniejszego
  kanału, kolor znaku dobrany tak, żeby komórka z odległości miała kolor
  zdjęcia; za jasne barwy przyciemnione do czytelnych na bieli);
- wielkość znaku od 0,25 do 3% krótszego boku, suwak logarytmiczny
  (połowa suwaka na małe znaki), najmniej 6 px, odczyt w pikselach;
- podgląd całego zdjęcia albo, z polem „100%”, środka w prawdziwej
  wielkości; działa z zaznaczeniem, w makrach i z poleceniem Powtórz.

**Przejrzystość** (`frmClarityDlg.pas`, `frmClarityDlg.dfm`, `fMain.pas`,
`fMain.dfm`, `uMacros.pas`, `Fotografista.dpr`, `i18n/*.tsv`):
- Korektor → Przejrzystość... (pod Wyostrzeniem): lokalny kontrast
  wieloskalowy (szybki lokalny filtr Laplace'a, Aubry i in. 2014; kod
  według Neona) — wzmacnia fakturę i bryłę bardziej niż drobny szczegół,
  odwrotnie niż Wyostrzenie, a duże skoki jasności (budynek na tle nieba)
  zostawia bez obwódek; tylko w półtonach (czerń i biel zostają, odcień
  i nasycenie też: kanały mnożone przez ten sam współczynnik); średnia
  jasność zdjęcia prawie bez zmian; przy dodatniej sile ciemne miejsca
  przyciemniane słabiej (osłona cieni), więc ciemne cegły nie „brudnieją”;
- Siła od −100 do +100: dodatnia wydobywa fakturę i bryłę (cegły, chmury),
  ujemna wygładza fakturę, a kontury zostają; Promień 1–8% krótszego boku
  zdjęcia, więc podgląd, zaznaczenie i pełny obraz wyglądają tak samo;
  liczenie na kilku rdzeniach;
- podgląd na żywo; w zaznaczeniu, z maską ochronną, w makrach (CLARITY),
  przetwarzaniu wsadowym i z poleceniem Powtórz.
- Wyostrzenie (`frmSharpenDlg.pas`, `.dfm`): domyślny Promień 8 zamiast
  20, bliżej zwykłego wyostrzania szczegółu; szerszy kontrast robi teraz
  Przejrzystość. Zapisane makra zachowują swój promień.

**Pędzel nasycenia w panelu Retusz** (`fMain.pas`, `frmToolsDlg.pas`,
`i18n/*.tsv`):
- nowa pozycja „Pędzel nasycenia” na liście narzędzi, pod Pędzlem ostrości;
  przełącznik Nasycanie / Odbarwianie, suwaki Rozmiar i Siła;
- kolory oddalane od jasności piksela albo do niej przybliżane, jasność
  i odcień zostają; jedno pociągnięcie liczone od stanu sprzed niego
  (przejeżdżanie w tym samym ruchu nie dokłada), mocniej działa następne;
- Siła = zmiana w jednym pociągnięciu: nasycanie przy 100 podwaja
  nasycenie, odbarwianie przy 100 daje szarość; domyślnie 25; nasycanie
  zatrzymuje się, zanim któryś kanał dojdzie do czerni albo bieli;
- przy okazji: „Saturation” po polsku „Nasycenie” zamiast „Saturacja”
  (okno wyboru koloru).

**Ramka z danymi EXIF** (`frmExifFrameDlg.pas`, `fMain.pas`, `fMain.dfm`,
`Fotografista.dpr`, `uMacros.pas`, `i18n/*.tsv`):
- Narzędzia → Ramka z danymi EXIF... (pod Znakiem wodnym): pas wokół
  zdjęcia, u dołu dwa wiersze — aparat i obiektyw, a pod nimi ogniskowa,
  przysłona, czas naświetlania i ISO;
- dane z pliku jak w oknie informacji o obrazie (JPEG, TIFF, HEIC, AVIF,
  WebP, PNG); bez danych aparatu, przy fragmencie i obrazie ze schowka
  pozycja jest nieczynna;
- margines 0–10%, wielkość napisu 1–5% krótszego boku, ramka biała
  albo czarna; ustawienia pamiętane do zamknięcia programu;
- w makrach (EXIFFRAME), przetwarzaniu wsadowym i z poleceniem Powtórz:
  krok zapisuje sam wygląd ramki (margines, wielkość napisu, kolor), dane
  aparatu czyta osobno z każdego pliku; plik bez danych aparatu zostaje
  bez ramki; przezroczystość we wsadzie dostaje kryjące pasy ramki.

**Powtórz ostatni efekt** (`fMain.pas`, `fMain.dfm`,
`frmShortcutsDlg.pas`, `i18n/*.tsv`):
- Edycja → Powtórz: nazwa efektu, Ctrl+F: ostatni efekt jeszcze raz,
  bez okna, z tymi samymi ustawieniami; działa z zaznaczeniem i maską
  ochronną, da się cofnąć;
- efekt zapamiętany także po przejściu do innego zdjęcia (PageDown,
  Ctrl+F), do zamknięcia programu; nieczynne dla poleceń spoza makr;
- Pomoc → Skróty klawiszowe: „Ctrl+F — Powtórz”.

**Przyciemnienie poza kadrem** (`fMain.pas`):
- przy włączonej siatce kompozycyjnej (trójpodział, złoty podział,
  przekątne) to, co obetnie Przytnij do zaznaczenia, jest przyciemnione
  o połowę, jak osłona narzędzia kadrowania w PhotoImpakcie; sam widok.

**Ukrywanie wiadomości** (`uHiddenMessage.pas`, `frmHiddenMessageDlg.pas`,
`fMain.pas`, `fMain.dfm`, `Fotografista.dpr`, `i18n/*.tsv`):
- Narzędzia → Ukrywanie wiadomości...: tekst zapisany niewidocznie
  w obrazie, kolor piksela zmienia się najwyżej o 1 na 255; w zdjęciu
  12 Mpx mieści się ok. 4,5 mln znaków;
- jedno okno do zapisu i odczytu: po otwarciu samo pokazuje wiadomość
  bez hasła, „Odczytaj” (albo Enter w polu hasła) odczytuje wiadomość
  z hasłem, „Ukryj” zapisuje tekst z pola i zamyka okno;
- hasło nieobowiązkowe; z hasłem treść jest zaszyfrowana, a bity rozsiane
  po obrazie w kolejności zależnej od hasła; hasło nie jest nigdzie
  zapisywane;
- przy złym haśle albo zwykłym zdjęciu komunikat „Brak ukrytej
  wiadomości albo złe hasło” (suma kontrolna CRC32);
- wiadomość przetrwa tylko zapis bezstratny (PNG, BMP) — JPEG i zmiana
  rozmiaru ją niszczą, okno o tym przypomina;
- zawsze cały obraz, także przy zaznaczeniu; ukrycie da się cofnąć;
- „Wczytaj z pliku...” wstawia do pola czysty tekst UTF-8 (.txt, .md,
  .csv, .json); plik większy niż pojemność obrazu nie trafia do pola,
  a komunikat podaje rozmiar pliku i pojemność obrazu; „Zapisz do
  pliku...” zapisuje treść pola jako .txt w UTF-8; format wiadomości
  w obrazie bez zmian.

**Poprzedni stan pod klawiszem P** (`fMain.pas`, `uUndo.pas`,
`frmShortcutsDlg.pas`, `i18n/*.tsv`):
- przytrzymany klawisz P pokazuje zdjęcie sprzed ostatniej zmiany,
  puszczenie wraca do obecnego (jak klawisz I dla koloru pod kursorem);
- sam widok: historia Cofnij/Ponów, zaznaczenie i znacznik zmian bez
  zmian; obraz z historii odczytywany nową funkcją `UndoPeekTop`;
- w czasie podglądu mysz nad obrazem nieczynna, bez szachownicy
  przezroczystości i podglądu wydruku;
- nie działa, gdy poprzedni stan ma inny rozmiar (kadrowanie, obrót,
  zmiana rozmiaru);
- Pomoc → Skróty klawiszowe: „P — Poprzedni stan (przytrzymaj)”.

**Klawisz P w oknach korekcji i efektów** (`uTitleBar.pas`, 84 okna `frm*Dlg.pas`,
`i18n/*.tsv`):
- przytrzymany P pokazuje w podglądzie zdjęcie bez ustawianego efektu,
  z wcześniejszymi poprawkami; po puszczeniu wraca wynik, bez ponownego
  liczenia;
- działa w 84 oknach korekcji i efektów; w oknach z powiększonym fragmentem
  w obu podglądach; wyjątki to okna bez porównania „przed i po” w tym samym
  miejscu (np. rozmiar, prostowanie, perspektywa, ramki, Obraz z liter),
  dymek się w nich nie pojawia;
- oznaczenia czystej bieli i czerni dotyczą obrazu, który właśnie widać;
  znaczniki obszarów neutralnych w Balansie bieli znikają na ten czas;
- dymek na podglądzie: „Przytrzymany klawisz P pokazuje zdjęcie bez tego
  efektu”.

**Lasso z prostymi odcinkami, jak w PhotoImpakcie** (`fMain.pas`):
- przeciąganie rysuje odręcznie; po puszczeniu przycisku lasso zostaje
  otwarte, od ostatniego punktu do kursora biegnie linia, a kliknięcie
  dokłada prosty odcinek; odcinki odręczne i proste można przeplatać,
  same kliknięcia rysują wielokąt;
- zamknięcie: kliknięcie w punkt startowy (nad nim pojawia się większy
  prostokącik), dwuklik albo Enter; odręczna pętla puszczona przy punkcie
  startowym zamyka się sama;
- Backspace cofa ostatni odręczny kawałek, potem ostatni punkt; Esc albo
  prawy przycisk przerywa.

**Czworokąt z zaznaczenia prostokątnego** (`uSelection.pas`, `fMain.pas`):
- Ctrl + przeciągnięcie narożnego uchwytu przesuwa sam narożnik, np. do
  ramy obrazu na ścianie widzianego w perspektywie;
- od tej chwili zaznaczenie ma 4 węzły zamiast 8 uchwytów ramki; węzeł
  przeciąga się bez Ctrl (kursor łapki), wnętrze przesuwa całość;
- w trakcie przeciągania widać sam obrys, obszar przelicza się po
  puszczeniu przycisku; węzeł, po którego przeciągnięciu nic by nie
  zostało, wraca na miejsce;
- zwykłe uchwyty prostokąta, proporcje i siatka bez zmian.

**Czworokąt a Przytnij do zaznaczenia i Korekta perspektywy**
(`uSelection.pas`, `fMain.pas`, `frmPerspectiveDlg.pas`):
- Przytnij do zaznaczenia przy czworokącie wycina go i od razu prostuje
  do prostokąta (ta sama homografia co Korekta perspektywy), jednym
  krokiem Cofnij; prostokąt bez przesuniętych narożników kadruje jak
  dotąd;
- Korekta perspektywy przy czworokącie otwiera się z narożnikami na jego
  rogach zamiast w rogach obrazu, podgląd wyprostowany od razu;
- rogi ustalane z położenia (góra/dół, lewy/prawy), więc czworokąt z lassa
  narysowany w dowolnej kolejności nie obraca obrazu; węzły leżące na
  prostym boku (do 2 px) nie są liczone jako rogi;
- bez nowych poleceń w menu i nowych tekstów.

**Węzły lassa i lasso magnetyczne** (`uSelection.pas`, `fMain.pas`,
`frmSelDlg.pas`, `frmSelDlg.dfm`, `i18n/*.tsv`):
- zamknięte lasso ma węzły w punkcie startowym i w każdym klikniętym
  punkcie zamiast 8 uchwytów ramki; piksele zaznaczenia jak dotąd;
- przeciągnięcie węzła rozciąga sąsiednie odręczne fragmenty razem z nim,
  bez zmiany ich kształtu; przesunięcie całości zachowuje węzły;
- kliknięcie w prosty odcinek (lasso, czworokąt) dodaje w tym miejscu
  węzeł, który od razu można przeciągać (kursor krzyżyka nad krawędzią);
- kliknięcie w odręczny fragment zamienia go na szereg węzłów; obrys
  odchodzi od pierwotnego najwyżej o 1,5 piksela;
- nowy kształt na liście: Lasso magnetyczne; po kliknięciu punktu
  startowego linia od ostatniego punktu do kursora sama biegnie po
  krawędzi na zdjęciu (także na styku barw o podobnej jasności),
  kliknięcie stawia kolejny węzeł, Shift daje prosty odcinek; zamykanie,
  Backspace i Esc jak w zwykłym lassie, ostatni odcinek do startu też
  po krawędzi;
- przeciągnięty węzeł lassa magnetycznego po puszczeniu przycisku układa
  sąsiednie odcinki na nowo wzdłuż krawędzi;
- suwak Zasięg krawędzi (5–40 px, domyślnie 15) w panelu Zaznaczenie,
  widoczny tylko przy lassie magnetycznym; odcinek dłuższy niż 1200
  pikseli obrazu rysuje się prosto;
- Alt + kliknięcie w węzeł usuwa go, sąsiednie odcinki łączą się w jeden
  (dwa proste w prosty, przy lassie magnetycznym odcinek układa się na
  nowo po krawędzi); zostają co najmniej 3 węzły;
- obrys z węzłami biegnie po zewnętrznej krawędzi zaznaczenia, jak ramka
  prostokąta, więc po zamianie prostokąta w czworokąt prawa i dolna linia
  nie przeskakują o piksel; węzeł rusza dopiero po przesunięciu myszy
  o 4 punkty ekranu, więc samo kliknięcie (wstawienie węzła) nic nie
  przesuwa, a przeciągany węzeł nie skacze pod kursor.

**Obrót o dowolny kąt** (`frmStraightenDlg.pas`, `uTransform.pas`,
`fMain.pas`, `fMain.dfm`, `uMacros.pas`, `i18n/*.tsv`):
- okno „Prostuj skan…” (±10°) zastąpione oknem „Obrót o dowolny kąt…”
  w podmenu Obrót i lustro; kąt od −180° do +180° co 0,1° suwakiem albo
  wpisany w pole (przecinek albo kropka);
- prostowanie linią: przeciągnięcie po podglądzie wzdłuż horyzontu albo
  krawędzi ustawia kąt, który ją wyprostuje (do poziomu, a gdy bliżej jej
  do pionu, do pionu); podgląd pokazuje obraz po obrocie, więc linię można
  przeciągnąć ponownie (wzór: PhotoImpact 12, s. 149–150);
- rogi: „Przytnij do prostokąta” (największy prostokąt bez pustych rogów,
  przy 90° i 180° cały obraz) albo „Cały obraz (rogi przezroczyste)” —
  płótno rośnie, rogi przezroczyste z miękką krawędzią, na podglądzie
  szachownica; wybór pamiętany do zamknięcia programu;
- przycięcie przy kącie do ±10° liczone jak dawniej (`RotateAndCrop`),
  stare makra „Prostuj skan” odtwarzają się bez zmian; nowy krok makra
  „Obrót o dowolny kąt” (kąt i rogi), także w przetwarzaniu wsadowym;
- maska ochronna i przezroczystość obracają się razem z obrazem;
  krawędzie bez ciemnej obwódki (próbkowanie z odbicia).

**Jeden kolor** (`frmColorKeyDlg.pas`, `frmColorKeyDlg.dfm`,
`fMain.pas`, `fMain.dfm`, `uMacros.pas`, `i18n/*.tsv`):
- nowe okno „Jeden kolor…” w menu Fotografia, pod Szarością z filtrami: kliknięty w podglądzie kolor zostaje, reszta
  zdjęcia przechodzi w szarość albo sepię (color key, color splash), bez
  zaznaczania i malowania maski;
- kolor porównywany po odcieniu i nasyceniu: cień na kolorowym przedmiocie
  zostaje kolorowy, a skóra o czerwonawym odcieniu nie łapie się do
  czerwieni; szarości nie łapią się wcale;
- Tolerancja (1–100), Miękkość przejścia (0–100), „Tylko obszar połączony
  z klikniętym miejscem” (ten sam kolor w innym miejscu zdjęcia przechodzi
  w szarość), Reszta zdjęcia: szarość albo sepia, Nasycenie reszty
  (0 = pełna szarość, wyżej przygaszone kolory);
- do pierwszego kliknięcia podgląd w oryginalnych kolorach, przycisk OK
  wyszarzony; kolejne kliknięcie zmienia kolor; ustawienia suwaków
  pamiętane do zamknięcia programu;
- działa w zaznaczeniu i z maską ochronną; nowy krok makra „Zostaw jeden
  kolor”, także w przetwarzaniu wsadowym (punkt kliknięcia zapisany
  względem rozmiaru zdjęcia).

**Pięć efektów z PhotoImpacta: filtr gwiazdkowy, rozmycie promieniste,
rozmycie ruchu, wiatr, mozaika z fugą** (`frmStarDlg.pas`,
`frmRadialBlurDlg.pas`, `frmMotionBlurDlg.pas`, `frmMosaicDlg.pas` z
plikami `.dfm`, `uAffineBlur.pas`, `uPreviewFit.pas`, `fMain.pas`,
`fMain.dfm`, `uMacros.pas`, `Fotografista.dpr`, `Fotografista.dproj`,
`i18n/*.tsv`):
- Efekty → Artystyczne → Filtr gwiazdkowy… (pod Blaskiem): promienie od
  jasnych punktów, jak ze szkła gwiazdkowego na obiektywie; światłem jest
  spójna jasna plama, gwiazdka stoi w jej środku; duże jasne obszary
  (niebo, oświetlone wnętrze) i wydłużone (świetlówki) nie dostają
  gwiazdek; najwyżej 40 najsilniejszych świateł, w odstępie 4% krótszego
  boku; długość i jasność promieni rosną z siłą światła; Liczba ramion
  (4–16), Długość promieni, Próg jasności, Jasność promieni, Kąt obrotu
  gwiazdek (0–90°); promienie w kolorze światła, mieszanie „ekran”;
- Efekty → Artystyczne → Rozmycie promieniste… (pod Rozmyciem): Najazd
  (smugi od środka, jak przy zmianie ogniskowej w czasie naświetlania)
  albo Obrót wokół środka; środek ustawia kliknięcie albo przeciągnięcie
  w podglądzie (znacznik krzyżyka) albo suwaki Środek X i Y; Siła efektu;
- Efekty → Artystyczne → Rozmycie ruchu…: smugi w jednym kierunku, jak
  przy poruszeniu aparatu; Kąt (0–359°), Długość;
- Efekty → Artystyczne → Wiatr… (to samo okno co Rozmycie ruchu, z
  suwakiem Gęstość smug): smugi od przedmiotów w stronę, w którą wieje
  wiatr, tylko na tle; tło program rozpoznaje sam (tonacja przeważająca w
  okolicy, bez drobnych plamek), więc ciemna postać na jasnym niebie i
  jasna twarz na ciemnym tle zostają czyste, a smugi są za nimi; każda
  smuga ma losową długość (większość krótkich) i gaśnie do zera;
- Efekty → Artystyczne → Mozaika z fugą… (pod Pikselizacją): nieregularne
  płytki w uśrednionym kolorze, rozdzielone fugą; Wielkość płytek,
  Nieregularność (0 = równa siatka), Szerokość fugi, Jasność fugi;
- długości i wielkości liczone od krótszego boku zdjęcia: podgląd, pełny
  obraz i makro na zdjęciu innej wielkości wyglądają tak samo; losowość
  liczona od rogu zdjęcia, więc w zaznaczeniu jak na całym zdjęciu;
- wspólny mechanizm smug `uAffineBlur.PathBlur` (Rozmycie ruchu,
  Rozmycie promieniste); nowy układ okna `LayoutRowsPreviewRight`
  (etykieta obok suwaka albo listy, podgląd z prawej);
- działają w zaznaczeniu i z maską ochronną; pięć nowych kroków makra,
  także w przetwarzaniu wsadowym.

### Changed

**Informacja o obrazie — kopiowanie tekstu i czytelniejsze wiersze EXIF**
(`frmFileInfoDlg.pas`, `frmFileInfoDlg.dfm`, `i18n/*.tsv`):
- przycisk „Kopiuj tekst”: cały tekst okna do schowka, bez zaznaczania;
- same nazwy znaczników EXIF, bez numerów („Camera make: Canon”, dawniej
  „0x010F (Camera make): Canon”); numer tylko przy znaczniku bez nazwy;
- margines wokół tekstu, wiersze EXIF i miniatury wcięte jak w innych
  sekcjach;
- zakres obiektywu w postaci „24–70 mm f/2.8” (dawniej „24 70 2.8 2.8”,
  a przy nieznanej jasności „135 135 0/0 0/0”);
- rodzaj czułości opisany słowami zamiast cyfry;
- wersja GPS z kropkami: 2.3.0.0.

**Raster Poissona — nowe liczenie** (`uPoissonStipple.pas`,
`frmPoissonDlg.pas`, `frmPoissonDlg.dfm`, `uMacros.pas`,
`uMacroExchange.pas`, `fMain.pas`, `i18n/*.tsv`):
- odstęp kropek liczony z pokrycia papieru czernią, więc obraz ma tony
  zdjęcia; dawniej średnia szarość miała 6% czerni zamiast 50%, a czerń
  tylko 48%;
- w ciemnych miejscach kropki zachodzą na siebie, w czystej bieli ich nie ma;
- suwak Jasność (50–200, 100 = tony jak na zdjęciu) zamiast krzywej
  tonalnej; wielkość kropki 0,1–2,0% krótszego boku (dawniej do 10%), na
  początek 0,2%;
- nowy krok makra POISSON2; makra z krokiem POISSON liczą po staremu.

**Raster krzyżowy i Raster punktowy — nowe liczenie**
(`frmRasterKrzyzowyDlg.pas`, `frmRasterKrzyzowyDlg.dfm`,
`frmRasterPunktowyDlg.pas`, `frmRasterPunktowyDlg.dfm`, `uMacros.pas`,
`uMacroExchange.pas`, `fMain.pas`):
- grubość linii i wielkość punktu wynikają ze średniej jasności komórki,
  a cienie dochodzą do pełnej czerni; dawniej obraz był za blady;
- najjaśniejsze miejsca zostają czysto białe;
- Raster krzyżowy: maksymalna grubość linii na początek 8 (dawniej 4);
  po zmianie rozmiaru komórki grubość zmienia się razem z nim, więc obraz
  pozostaje tak samo ciemny;
- Raster punktowy: maksymalny rozmiar punktu na początek 100% (dawniej
  70%); poniżej 100% w cieniach zostają białe przerwy;
- nowe kroki makr RASTERKRZ2 i RASTERPUNKT2; makra z krokami RASTERKRZ
  i RASTERPUNKT liczą po staremu.

**Podglądy w oknach rastrów** (`uPreviewFit.pas`, `uRastrCMYK.pas`,
`frmHalftoneDlg.pas`, `frmStippleDlg.pas`, `frmCrosshatchDlg.pas`,
`frmDiceDlg.pas`, `frmEngravingDlg.pas`, `frmPixelateDlg.pas`,
`frmRasterKrzyzowyDlg.pas`, `frmRasterPunktowyDlg.pas`,
`frmLineRasterDlg.pas`, `frmRastrCmykDlg.pas`, `frmPoissonDlg.pas`):
- podgląd całego zdjęcia liczony na kopii do Full HD i pomniejszany, więc
  wzór jest dużo bliższy wynikowi; odświeża się po zatrzymaniu suwaka;
- Raster liniowy, Raster CMYK i Raster Poissona liczą go w tle
  (`TNavBackground`);
- podgląd 100% zgodny z wynikiem: siatka Rastra CMYK, kreski Rastra
  liniowego, Pikselizacja przy zaznaczeniu, Kropkowanie po zmianie
  wielkości kropki. Wyniki tych efektów bez zmian.

**Podpisy suwaków w sześciu oknach rastrów** (`*.dfm`, `uMacros.pas`,
`i18n/*.tsv`) — „(px)” zamiast zakresu, który przy dużych zdjęciach był
nieprawdziwy.

**Panele Zaznaczenie i Retusz — wąska kolumna** (`frmSelDlg.pas`,
`frmSelDlg.dfm`, `frmToolsDlg.pas`, `uTitleBar.pas`, `uSelection.pas`,
`fMain.pas`, `i18n/*.tsv`):
- oba panele w jednej kolumnie; szerokość z najdłuższego napisu całego
  panelu (`WidestCaption`), więc nie zmienia się przy zmianie narzędzia
  ani kształtu i sama dopasowuje się do języka i czcionki;
- Zaznaczenie: na górze zawsze kształt, przyciski Nowe / + / − zamiast
  listy Tryb i Miękkość krawędzi (dawniej Wtapianie krawędzi) z podglądem
  brzegu; niżej ustawienia zależne od kształtu, działania na zaznaczeniu
  i maska ochronna;
- strzałka przy polach Miękkość krawędzi i Piksele rozwija suwak do 100 px
  (małe wartości rozłożone szerzej); wpisać można do 2000 px. Zakres jest
  taki sam na każdym obrazie, wcześniej zależał od jego rozmiaru (1/10
  dłuższego boku, co najmniej 250 px);
- Retusz: opcje narzędzia jedna pod drugą;
- kontrola układu w wersji Debug (`uLayoutCheck.pas`) sprawdza oba panele
  osobno dla każdego narzędzia i kształtu.

**Błąd: blade napisy po zmianie motywu** (`fMain.pas`) — po przejściu
z ciemnego motywu na jasny napisy w otwartych i schowanych panelach
zostawały w kolorze poprzedniego motywu. Błąd był też w wersji 1.9.0.
Tak samo podpowiedź w Retuszu: miała tło poprzedniego motywu.

**Błąd: kolor znacznika w lupie Balansu bieli** (`frmWBDlg.pas`) — miejsca
przepalone były w podglądzie czerwone, a w lupie różowe. Teraz w obu są czerwone.

**Błąd: szare pasy wokół podglądu w kolorowych i ciemnych motywach**
(wszystkie okna z podglądem, `uTitleBar.pas`) — tło obok obrazu miało kolor
systemu Windows. Teraz bierze kolor okna z bieżącego motywu (wspólna funkcja
`ThemeFace`); tak samo tło odczytów przy suwakach i okna wyboru koloru.

**Błąd: pola liczbowe przyjmowały dowolnie dużą liczbę** (`frmSelDlg.pas`,
`frmInterfaceDlg.pas`) — granica działała dopiero po wyjściu z pola. Za
duża liczba w panelu Zaznaczenie zmienia się teraz od razu na największą
dozwoloną; w oknie Interfejs granic pilnuje podgląd i przycisk OK (także
po naciśnięciu Enter).

**Nowy układ menu** (`fMain.dfm`, `fMain.pas`, `frmToolsDlg.pas`,
`frmToolsDlg.dfm`, `i18n/*.tsv`):
- nowe menu główne Retusz (każde narzędzie jako osobne polecenie ze swoim
  oknem) i Fotografia (dawne Procesy fotograficzne, a także ziarno, winieta,
  rozmycia, filtr połówkowy i wyglądy LUT);
- Amiga i inne retrokomputery w menu Efekty; w Narzędziach Ramka
  i passe-partout (dawniej Rozmiar płótna) oraz Obraz z kostek do gry;
- panele Zaznaczenie i Retusz także w menu Pomoc;
- nazwy poleceń bezosobowe: „Usuwanie tła” zamiast „Usuń tło”, „Zmiana
  DPI” zamiast „Zmień DPI”; „Raster” to teraz „Rosnące kropki”;
- panel Retusz: lista rozwija się w całości i ma kolejność z menu; gumka ma
  własne okno i otwiera się sama po usunięciu tła; zamiast próbnika prawy
  przycisk pobiera kolor ze zdjęcia w Pędzlu malowania i Zalewaniu; przy
  pędzlu klonowania podpowiedź o wskazywaniu źródła klawiszem Alt.

**Ziarno filmowe — faktura odbitki** (`frmFilmGrainDlg.pas`,
`frmFilmGrainDlg.dfm`, `uMacros.pas`, `i18n/*.tsv`):
- zamiast szumu co piksel faktura wzięta ze skanu odbitki czarno-białej;
  jej wielkość zależy od rozmiaru zdjęcia, więc nie ginie w dużych plikach;
- nowy suwak Wielkość ziarna 50–200%; podgląd 100% pokazuje to samo ziarno
  co wynik;
- dawne makra z samą intensywnością liczą po staremu.

**Obraz z kostek do gry — wymiary w milimetrach** (`frmDiceImgDlg.pas`,
`frmDiceImgDlg.dfm`, `uMacros.pas`, `i18n/*.tsv`):
- wielkość kostki 8, 10, 12, 14 albo 16 mm i dłuższy bok obrazu 30–200 cm;
  program podaje liczbę kostek i uprzedza, gdy jest ich bardzo dużo albo
  za mało na szczegóły;
- pole „Zamalowane jedynki”: siódmy odcień, czerń w najciemniejszych
  miejscach;
- podgląd całego wyniku; obraz powstaje zawsze z całego zdjęcia; dawne makra
  działają po staremu.

**Histogram — nowe rysowanie** (`frmHistogramDlg.pas`,
`frmHistogramDlg.dfm`):
- półprzezroczyste kanały z obrysem, więc widać kształt każdego z nich;
- pojedynczy wysoki słupek nie spłaszcza reszty wykresu; liczony z pikseli
  zdjęcia, nie z miniatury.

**Informacja o obrazie — sekcja Zdjęcie** (`frmFileInfoDlg.pas`,
`i18n/*.tsv`): aparat, obiektyw, data wykonania, czas naświetlania,
przysłona, czułość, ogniskowa i lampa błyskowa na początku, przed listą EXIF.

**Pasek stanu ze stałymi polami** (`fMain.pas`): nazwa, wymiary, głębia,
powiększenie, ostatnia operacja z czasem i rozmiar zaznaczenia, także
w czasie rysowania; kroki Cofnij i pamięć są w oknie Historia.

**Cofnij przy nagrywaniu makra** (`fMain.pas`, `uMacros.pas`, `uUndo.pas`,
`i18n/*.tsv`): po potwierdzeniu usuwa krok także z makra, Ponów go przywraca.

**Zaznaczenie na granicach pikseli** (`uSelection.pas`): boki prostokąta
i elipsy trafiają od razu między piksele, więc ramka pokazuje dokładnie to,
co obejmie efekt.

**Przycisk 4K** (`frmResizeCropDlg.pas`, `frmTileDlg.pas` i ich `.dfm`):
w Dopasowaniu do rozmiaru z przycięciem i w Kafelkowaniu, obok Full HD.

**Ramka z danymi EXIF — komunikat** (`fMain.pas`, `i18n/*.tsv`): gdy zdjęcie
nie ma danych, program to mówi, a po przetwarzaniu wsadowym podaje zdjęcia
bez ramki.

**Risografia poza makrami** (`uMacros.pas`): jej przebiegi mogą korzystać
z oryginałów na dysku; Edycja → Powtórz działa jak dotąd.

**Dawne makra ze zniekształceniami** (`uDistortOld.pas`, `uMacros.pas`):
Dystorsja, Dystorsja łukowa, Wir, Zniekształcenie biegunowe i Fale wodne
zapisane dawnym sposobem dają ten sam obraz co w wersji 1.4.

**Pisownia i etykiety** (okna programu, `i18n/*.tsv`): brytyjska pisownia
w interfejsie angielskim, separator dziesiętny z ustawień Windows, poprawione
etykiety i literówki w tłumaczeniach.

**Napisy w menu i przy polach wyboru** (`fMain.pas`, `uWrappedCheck.pas`):
menu główne nie obcina dołu liter przy czcionce 12 pt; przy napisie w kilku
wierszach kwadracik stoi przy pierwszym.

**Test wydajności — wariant sitodruku** (`frmBenchmarkDlg.pas`): przy
Sitodruku wielobarwnym widać mierzony podział na farby.

**Błąd: film poklatkowy a istniejący plik** (`frmTimelapseDlg.pas`) — stary
plik jest zastępowany dopiero po udanym zapisie nowego.

**Błąd: Przywróć oryginał przy nieczytelnym pliku** (`fMain.pas`) — plik jest
najpierw odczytywany; gdy się nie da, obraz i historia zostają bez zmian.

**Pasek stanu po zamknięciu zdjęcia** (`fMain.pas`) — nazwa i czas
ostatniego efektu znikają razem ze zdjęciem.

**Błąd: seria zapisywała dwa zdjęcia pod jedną nazwą** (`fMain.pas`) —
`IMG_1.HEIC` i `IMG_1.JPG` dawały jeden plik; teraz drugi dostaje nazwę
`IMG_1 (2).jpg`.

**Błąd: utrata listy makr** (`uMacros.pas`, `fMain.pas`) — uszkodzony wpis nie
kasuje pozostałych makr, a nieodczytany plik nie zostaje nadpisany; kopia
listy w `macros.json.bak`.

**Błąd: zamykanie programu przy nieudanym zapisie ustawień** (`uPrefs.pas`) —
pełny dysk albo zablokowany plik ustawień nie pozwalał zamknąć okna.

**Błąd: przeglądanie katalogu z nieczytelnym plikiem** (`fMain.pas`) — po
komunikacie na ekranie zostaje poprzednie zdjęcie, a kolejne naciśnięcie
przechodzi za zły plik.

**Błąd: pusta lista EXIF** (`frmFileInfoDlg.pas`) — brak jednego znacznika
w pliku potrafił schować całą listę.

**Błąd: brak bibliotek wideo Windows** (`uMediaFoundation.pas`,
`uVideoWriter.pas`) — program uruchamia się także w odmianach Windows bez
pakietu multimediów.

**Pędzle Retuszu, gumka i wiaderko w zaznaczeniu** (`fMain.pas`):
- przy zaznaczeniu pędzle, gumka i wiaderko działają tylko w nim, jak
  efekty z menu: kształt lassa, elipsy i różdżki, z wtapianiem krawędzi
  (płynne przejście na brzegu); omijają też maskę ochronną;
- pociągnięcie pędzla albo gumki ograniczane raz, po puszczeniu przycisku,
  tylko na obszarze, po którym przejechał pędzel (także przy dużych
  skanach); wiaderko zatrzymuje się na granicy zaznaczenia i maski,
  kliknięcie poza zaznaczeniem albo w miejsce chronione nic nie robi;
- bez zaznaczenia i maski ochronnej działanie bez zmian.

**Pędzel zamiany koloru — kolorowanie czarno-białych zdjęć**
(`fMain.pas`):
- „Zachowaj cienie” bierze nowy kolor z jasnością piksela liczoną tak,
  jak widzi ją oko (Rec. 709), bez przejaskrawień; nowy kolor liczony od
  stanu sprzed pociągnięcia, więc przejeżdżanie w tym samym ruchu nie
  dokłada;
- Siła działa jak krycie: 100 daje pełny nowy kolor, mniej mieszankę
  z dawnym;
- Tolerancja poniżej 100 porównuje odcień i nasycenie, a nie jasność
  (jak „Zostaw jeden kolor”), więc łapie jaśniejsze i ciemniejsze miejsca
  tej samej tkaniny, a szarego tła nie rusza; przy szarym kolorze do
  zamiany (zdjęcie czarno-białe) porównanie po RGB; na granicy tolerancji
  kolor wygasa łagodnie; pojedyncze refleksy domalowuje się przy
  Tolerancji 100;
- przy Tolerancji 100 pędzel barwi wszystko pod sobą — razem z
  zaznaczeniem (np. lasso magnetyczne po chuście) koloruje czarno-białe
  zdjęcie bez wychodzenia poza obiekt.

**Kopiuj — sam zaznaczony fragment** (`fMain.pas`):
- Edycja → Kopiuj (Ctrl+C) przy zaznaczeniu kopiuje do schowka tylko jego
  prostokąt (jak Przytnij do zaznaczenia, ale obraz zostaje bez zmian);
  bez zaznaczenia — cały obraz jak dotąd. Dotyczy też przycisku w
  wyrzutni.

**Przytnij do zaznaczenia — skrót C** (`fMain.pas`, `fMain.dfm`,
`instrukcja/skrocona-instrukcja.html`):
- skrót C zamiast Ctrl+X (w innych programach Ctrl+X wycina do schowka,
  więc przycinał zdjęcie przez pomyłkę); jak W, R i Z nie działa w polu
  tekstowym ani przy otwartym oknie; instrukcja w 9 językach poprawiona.

**Zapis SVG — opis bez plotera i lasera** (`uLinocut.pas`, `i18n/*.tsv`,
`instrukcja/skrocona-instrukcja.html`):
- zapis SVG zamienia czarne plamy na kształty wektorowe, ale nie przygotowuje
  pliku do cięcia ani grawerowania (brak linii cięcia, podziału na cięcie
  i grawer); z instrukcji w 9 językach i z komunikatu o zbyt drobnych
  kropkach usunięto wzmianki o ploterze i laserze, nagłówek w instrukcji
  to teraz „Zapis SVG czarno-biały”.

**Skrócona instrukcja — funkcje wersji 2.0**
(`instrukcja/skrocona-instrukcja.html`):
- we wszystkich 9 językach nowe rozdziały Przejrzystość, Obrót o dowolny
  kąt i Jeden kolor; w Automatycznej korekcie czwarty przełącznik,
  Automatyczna jasność;
- w Zaznaczeniu lasso z prostymi odcinkami, czworokąt i Kopiuj samego
  zaznaczenia; w Retuszu pędzel nasycenia; w Ramce z danymi EXIF makra
  i przetwarzanie wsadowe;
- wszystkie języki ułożone według menu programu, w 13 rozdziałach, m.in.
  Korektor, Retusz, Fotografia, Efekty, Druk i Narzędzia; tabela „Menu
  w skrócie” usunięta, Wyrzutnia i Ustawienia w rozdziale Okno
  programu; każdy efekt, technika druku i narzędzie ma co najmniej jedno
  zdanie opisu;
- w Zaznaczeniu węzły lassa i lasso magnetyczne;
- nazwy poleceń w przekładach wzięte z katalogów `i18n/*.tsv`, więc są takie
  same jak w programie.

**Literówki w katalogach** (`i18n/german.tsv`, `i18n/spanish.tsv`):
- niemieckie „Duoton....” w menu ma trzy kropki zamiast czterech, hiszpańskie
  „tamanos” poprawione na „tamaños”.

**Katalog portugalski — formy europejskie** (`i18n/portuguese.tsv`):
- w oknie Timelapse i w kilku komunikatach brazylijskie „arquivo”
  i „salvar” zamienione na „ficheiro” i „guardar”, „quadro” na
  „fotograma”; poprawiona literówka „áltimo” na „último”.

**Krzywe — gładka linia krzywej** (`frmCurvesDlg.pas`):
- krzywa rysowana przez GDI+ z wygładzaniem krawędzi, na współrzędnych
  ułamkowych i z zaokrąglonymi załamaniami, zamiast GDI `Polyline` po
  zaokrąglonych pikselach (schodki na stromych odcinkach); siatka,
  histogram i punkty bez zmian, wynik krzywej na obrazie bez zmian.

**Cienie i światła — przyciski nad suwakami** (`frmShadowHighDlg.pas`,
`frmShadowHighDlg.dfm`): Automatycznie i Resetuj stoją pod wyborem kanału,
którego dotyczą, a na dole okna zostają tylko OK i Anuluj.

**Cienie i światła, Filtr połówkowy — wygładzone rysowanie**
(`frmShadowHighDlg.pas`, `frmGradFilterDlg.pas`):
- krzywa tonalna w „Cieniach i światłach” rysowana przez GDI+ z
  wygładzaniem krawędzi, tak jak w „Krzywych”;
- w „Filtrze połówkowym” skośna linia przejścia i czerwony uchwyt
  rysowane przez GDI+ z wygładzaniem, bez schodków; przycięcie do
  podglądu bez zmian; wyniki obu efektów bez zmian.

**Korekta perspektywy — bez migotania przy przeciąganiu**
(`uTitleBar.pas`, `frmPerspectiveDlg.pas`):
- podglądy okna (`pboxSrc`, `pboxDst`) dopisane do `MakePreviewsOpaque`;
- oba podglądy rysowane najpierw do bitmapy w pamięci i przenoszone na
  ekran jednym `Draw`; wcześniej przy każdym ruchu narożnika na ekranie
  pojawiało się szare tło przed obrazem i podgląd migał.

## [19-12.2026] — wersja 1.9.0

### Added

**Siatka pikseli** (`fMain.pas`, `fMain.dfm`, `uPrefs.pas`, `i18n/*.tsv`):
- Widok → Siatka pikseli (pod Płynnym skalowaniem podglądu): przy
  powiększeniu od 800% cienkie linie między pikselami obrazu;
- linia przyciemnia jasne piksele i rozjaśnia ciemne, więc jest widoczna
  na każdym tle; kontur zaznaczenia i maska ochronna leżą nad siatką;
- tylko na ekranie, nie zmienia obrazu ani zapisu;
- domyślnie wyłączona, wybór zapamiętany w ustawieniach.

**Odczyt PCX i Kodak Photo CD** (`uPcdPcx.pas`, `uImageIO.pas`, `fMain.pas`,
`uOpenImageDlg.pas`):
- Plik → Otwórz czyta PCX (`.pcx`, `.pcc`): czarno-białe, 16 kolorów EGA,
  256 kolorów z paletą, w szarości i 24-bitowe RGB;
- Kodak Photo CD (`.pcd`): zdjęcie 768 × 512 z płyty Photo CD, kolory
  przeliczone z zapisu Kodaka, zdjęcia pionowe obrócone według pliku;
- własne czytniki, bez dodatkowych bibliotek;
- okno Otwórz: podgląd oraz wymiary, głębia kolorów i nazwa formatu
  w ramce Informacje o pliku;
- Informacja o obrazie: kompresja (PCX bezstratna RLE, Photo CD bez
  kompresji), tryb kolorów (RGB, paleta z liczbą kolorów, szarość, Photo YCC
  przekonwertowany do sRGB), głębia bitowa; PCX także rozdzielczość
  z nagłówka (gdy równa w obu osiach, 50–2400 dpi) i wymiary w druku;
- oba formaty także w przeglądaniu folderu i przetwarzaniu wsadowym.

**Okno Otwórz — grupy formatów** (`uImageIO.pas`, `fMain.pas`):
- lista typów plików: JPEG, PNG, WebP; HEIC, HEIF, AVIF; Kodak Photo CD;
  TIFF, TGA, GIF; BMP, PCX; SVG; Retro (IFF, ILBM, LBM, SCR, KOA, PI1, NEO);
- otwiera także pliki `.jpe`, `.jfif` (JPEG) i `.dib` (BMP).

**Informacja o obrazie — szczegóły formatu PNG, GIF i TIFF**
(`uFormatDetails.pas`, `frmFileInfoDlg.pas`, `Fotografista.dpr`,
`Fotografista.dproj`, `i18n/*.tsv`):
- nowa sekcja Szczegóły formatu: dane zapisane przez programy graficzne
  i skanery, nie przez aparat; tylko wiersze, które plik ma;
- PNG: przeplot (Adam7), program, komentarz, źródło, data utworzenia,
  data zapisu i pozostałe teksty z nazwą jak w pliku; teksty w UTF-8
  z polskimi znakami;
- GIF: wersja (87a, 89a), przezroczystość, przeplot, komentarz;
- animowany GIF i PNG: klatki, powtórzenia (liczba albo bez końca), czas
  trwania;
- TIFF: liczba stron, nazwa dokumentu, nazwa strony, program, komputer,
  data zapisu;
- tytuł, opis, autor i prawa autorskie z PNG i TIFF w sekcji Opis zdjęcia
  ze źródłem (PNG) albo (TIFF), gdy plik nie ma ich w XMP ani IPTC;
  te same dane znikają z listy EXIF, bez powtórzeń.

**Informacja o obrazie — szczegóły formatu BMP, TGA, IFF, retro i SVG**
(`uFormatDetails.pas`, `uImageIO.pas`, `frmFileInfoDlg.pas`, `i18n/*.tsv`):
- BMP: wersja nagłówka (OS/2 1.x i 2.x, Windows 3, 4, 5), przezroczystość,
  przestrzeń kolorów (sRGB, Windows, ICC, kalibrowane RGB albo profil
  w osobnym pliku ze ścieżką);
- TGA: identyfikator obrazu, program z wersją, data zapisu, zadanie,
  komentarz, proporcje piksela, przezroczystość; tryb kolorów, głębia
  i kompresja (RLE albo brak);
- IFF ILBM: tryb ekranu Amigi (HAM6, HAM8, EHB, Lores, Hires, SuperHires,
  Lace), płaszczyzny bitowe, maska albo kolor przezroczysty, proporcje
  piksela, liczba aktywnych cykli kolorów, komentarz; tryb kolorów, głębia
  i kompresja ByteRun1;
- ZX Spectrum, Commodore 64 (Koala Painter) i Atari ST (DEGAS,
  NEOchrome): komputer, tryb ekranu, program, płaszczyzny bitowe, paleta
  z liczbą kolorów;
- SVG: wersja, program (Inkscape, Adobe Illustrator z wersją), nazwa
  dokumentu, wymiary w pliku z jednostkami;
- tytuł, opis, autor i prawa autorskie z TGA, IFF i SVG w sekcji Opis
  zdjęcia ze źródłem w nawiasie, gdy plik nie ma ich w XMP ani IPTC.

**Okno Otwórz — podgląd IFF** (`uOpenImageDlg.pas`):
- podgląd plików `.iff`, `.ilbm` i `.lbm` tym samym czytnikiem, który
  otwiera je w programie.

**Metoda przeliczania kolorów i kompensacja czerni** (BR-15;
`frmPrintPreviewDlg.pas`, `frmPrintPreviewDlg.dfm`, `uPrefs.pas`, `fMain.pas`,
`uImageIO.pas`, `i18n/*.tsv`):
- Podgląd wydruku… i Eksport CMYK do druku…: lista Metoda przeliczania
  kolorów — Percepcyjna, Względna kolorymetryczna (domyślna), Nasycenie,
  Absolutna kolorymetryczna;
- pole Kompensacja punktu czerni, domyślnie zaznaczone (jak w programach
  do przygotowania druku: metoda względna z kompensacją); przy metodzie
  absolutnej wyszarzone, a po powrocie do innej metody wraca poprzedni
  wybór;
- wybór wspólny dla obu okien, zapamiętany w ustawieniach; tą samą metodą
  program przelicza zdjęcia z profilem przy otwieraniu;
- O programie: wzmianka o bibliotece LittleCMS (licencja MIT) pod Skią;
- komunikat „Brak pliku lcms2.dll w katalogu programu.” zamiast błędu
  wczytania profilu, gdy biblioteki nie ma obok exe.

**Menu Widok** (`fMain.pas`, `fMain.dfm`,
`instrukcja\skrocona-instrukcja.html`, `i18n/*.tsv`):
- skale w podmenu Powiększenie: 5, 10, 25, 50, 100, 200, 400, 800
  i 1600%; Dopasuj do okna zostaje na wierzchu;
- kółko myszy i Powiększ / Pomniejsz chodzą od 5 do 1600% (15 kroków,
  powyżej 100% tylko całkowite krotności) zamiast 25–400% — małe obrazy
  z komputerów retro i bardzo duże zdjęcia;
- Pełny ekran: cały program na całym
  ekranie, bez ramki i paska tytułu, także nad paskiem zadań; menu i pasek
  stanu zostają, wszystko działa jak zwykle; to samo polecenie wraca
  do poprzedniego okna;
- Pokaż zaznaczenie (jak Show Marquee): chowa kontur i siatkę, zaznaczenie
  działa dalej; nowe zaznaczenie znów widoczne;
- Pokaż maskę ochronną: przełącznik kreskowania także w menu, z ptaszkiem;
- bez nowych skrótów klawiszowych;
- portugalski: „Full screen” po europejsku („Ecrã inteiro” zamiast
  brazylijskiego „Tela cheia”).

**Zapis SVG czarno-biały** (`uLinocut.pas`, `uImageIO.pas`, `fMain.pas`,
`i18n/*.tsv`):
- Plik → Zapisz jako… → „SVG (czarno-biały)”: gotowa grafika po Linorycie
  albo Progu i poprawkach pędzlem jako kształty wektorowe dla plotera,
  lasera i programów wektorowych;
- obrys czarnych plam jak w Linorycie (gładkie krawędzie, ostre narożniki),
  każda plama z dziurkami jako osobna ścieżka, wymiary w mm z DPI;
- obraz kolorowy albo w szarościach odrzucany z komunikatem; raster,
  roztrząsanie i szum po Progu także (miara długości krawędzi niezależna
  od rozdzielczości, najwyżej 12 000 kształtów);
- pliki z linorytu 15–210 KB, zapis 0,2–1,2 s także przy 8000 px.

**Eksport CMYK do druku** (`uColorICM.pas`, `uImageIO.pas`,
`frmPrintPreviewDlg.pas`, `fMain.pas`, `fMain.dfm`, `Fotografista.dpr`,
`i18n/*.tsv`):
- Plik → Eksport CMYK do druku… (pod Eksportem PDF): wybór profilu druku
  (ICC) z Windows (FOGRA, SWOP, Japan Color i inne) albo z dysku, wspólny
  z Podglądem wydruku; zapis TIFF (LZW) albo JPEG w CMYK;
- przeliczenie tym samym silnikiem (LittleCMS) i tą samą metodą co Podgląd
  wydruku, plik ma kolory z podglądu;
- profil druku osadzony w pliku; EXIF, XMP, IPTC i DPI jak przy zwykłym
  zapisie; JPEG bez nagłówka JFIF, DPI w EXIF; wymazane miejsca białe;
- tryb testowy `/zapisz <wejście> <wyjście> <profil.icc>`.


**Krzywe** (`frmCurvesDlg.pas`, `frmCurvesDlg.dfm`, `fMain.pas`, `fMain.dfm`,
`uMacros.pas`, `i18n/*.tsv`):
- Korektor → Krzywe… (pod Poziomami): krzywa tonalna RGB i osobno dla
  kanałów czerwonego, zielonego i niebieskiego;
- kliknięcie dodaje punkt (do 16 na kanał), przeciąganie przesuwa, przeciągnięcie
  poza pole albo dwuklik usuwa; punkty końcowe można przesuwać, nie usuwać;
- krzywa gładka i bez przestrzeleń między punktami (interpolacja
  monotoniczna); w tle blady histogram kanału, pod polem odczyt wejście /
  wyjście; „Resetuj” zeruje wybrany kanał, z Shift wszystkie kanały;
  „Pokaż czystą biel i czerń”;
- okno otwiera się z krzywymi z ostatniego OK (do zamknięcia programu;
  Anuluj ich nie zmienia);
- najpierw krzywa RGB, potem krzywa kanału, jedna tablica 256 wartości na
  kanał; działa w zaznaczeniu i w makrach (krok CURVES).

**Cienie i światła** (`frmShadowHighDlg.pas`, `frmShadowHighDlg.dfm`,
`fMain.pas`, `fMain.dfm`, `uMacros.pas`, `Fotografista.dpr`,
`instrukcja\skrocona-instrukcja.html`, `i18n/*.tsv`):
- Korektor → Cienie i światła… (pod Krzywymi): odtworzenie okna
  „Highlight Midtone Shadow” z PhotoImpacta 12 (podręcznik, s. 82–83);
- suwaki Światła, Półtony, Cienie od −100 do +100: w lewo ciemniej,
  w prawo jaśniej, skrajne wartości dają czerń albo biel; każdy piksel
  według własnej jasności, krzywa jak w Poziomach (Cienie podnoszą albo
  przycinają czerń, Światła przycinają albo obniżają biel, Półtony to
  gamma);
- kanał RGB albo czerwony, zielony, niebieski, każdy z własnymi
  ustawieniami; najpierw RGB, potem kanał barwy (jak w Krzywych);
- histogram wybranego kanału z linią krzywej (bez chwytania), skala
  histogramu 1, 2, 4, 8, 16; „Automatycznie” ustawia czerń i biel
  wybranego kanału z histogramu (bez 0,1% skrajnych pikseli);
  „Resetuj” zeruje kanał, z Shift wszystkie;
- ustawienia z ostatniego OK pamiętane do zamknięcia programu; działa
  w zaznaczeniu i w makrach (krok SHADHIGH, 12 liczb).

**Korekta aberracji chromatycznej** (`frmChromaAberDlg.pas`,
`frmChromaAberDlg.dfm`, `fMain.pas`, `fMain.dfm`, `uMacros.pas`,
`Fotografista.dpr`, `instrukcja\skrocona-instrukcja.html`, `i18n/*.tsv`):
- Korektor → Korekta aberracji chromatycznej… (pod Balansem kolorów):
  odtworzenie okna „Correct Chromatic Aberration” z PhotoImpacta 12
  (podręcznik, s. 88);
- kolor obwódki z gotowych próbek (turkusowa, fioletowa, żółta) albo
  pobrany kliknięciem w podgląd 100% (najbardziej barwny piksel 3 × 3
  oryginału); każde kliknięcie dodaje kolejny kolor do usuwanych;
- Poziom 1–30 (domyślnie 20) — tolerancja odcienia ±2° na jednostkę;
- piksel w kolorze obwódki traci barwę, jasność zostaje, tylko w pasie
  2 px (przy szerokości 1280 px, skalowanym z rozmiarem) przy krawędzi
  o skoku jasności ponad 20 — płaskie plamy tego koloru bez zmian;
  krawędzie liczone wierszami, bez buforów wielkości zdjęcia;
- cały obraz i podgląd 100% (tu z 400% zamiast 200%, do trafiania
  w obwódkę); fragment przesuwa się kliknięciem lub przeciąganiem
  w całym obrazie, nie samym ruchem myszy; ustawienia
  pamiętane do zamknięcia programu; w zaznaczeniu i w makrach (krok
  CHROMAB: poziom i kolory RRGGBB).

**Szarość z filtrami** (`frmGrayMixDlg.pas`, `frmGrayMixDlg.dfm`, `fMain.pas`,
`fMain.dfm`, `uMacros.pas`, `frmSelectiveColourDlg.pas`, `i18n/*.tsv`):
- Procesy fotograficzne → Szarość z filtrami… (pod Szarością): jasność
  8 zakresów barw w szarości, od −100 do +100, z płynnymi przejściami jak
  w Korekcji wybranych barw (wspólne procedury zakresów);
- lista Filtr: bez filtra, czerwony, pomarańczowy, żółty, zielony, niebieski
  — ustawia suwaki jak szkło przed obiektywem (np. czerwony ściemnia niebo);
- kliknięcie w podgląd wybiera suwak barwy pod kursorem; „Resetuj” zeruje
  suwaki; wszystkie suwaki na 0 dają wynik jak Szarość; w makrach (krok
  GRAYMIX).

**Siatka kompozycyjna w panelu Zaznaczenie** (`frmSelDlg.pas`,
`frmSelDlg.dfm`, `fMain.pas`, `uSelection.pas`, `i18n/*.tsv`):
- pod Proporcjami lista Siatka: bez siatki, trójpodział, złoty podział,
  przekątne; linie wewnątrz ramki prostokąta albo elipsy (czarna i biała
  kropkowana, jak kontur — widoczne na każdym tle);
- tylko na ekranie, nie trafia do obrazu; wyszarzona przy lassie, różdżce
  i regionie; wybór pamiętany do zamknięcia programu.

**Automatyczna korekta** (`uAutoCorrect.pas`, `fMain.pas`, `fMain.dfm`,
`uMacros.pas`, `i18n/*.tsv`):
- Korektor → Automatyczna korekta… (pod Histogramem, `frmAutoCorrectDlg`):
  okno z trzema przełącznikami — Automatyczne tony, Automatyczny kontrast,
  Automatyczne kolory — i podglądem, który zmienia się od razu (pomniejszona
  kopia); wybór pamiętany do zamknięcia programu;
- tony: każdy kanał osobno od czerni do bieli (więcej kontrastu, mniej
  zafarbu); kontrast: sama jasność, kolory bez zmian; kolory: jak tony
  i dodatkowo zafarb półtonów sprowadzony do szarości;
- wersja ostrożna: skrajne 0,1% pikseli pomijane, zdjęcie z pełnym zakresem
  prawie bez zmian; w zaznaczeniu liczone z całego zdjęcia; w makrach
  i przetwarzaniu wsadowym (kroki AUTOTONE, AUTOCONTRAST, AUTOCOLOR).

**Balans kolorów** (`frmColorBalanceDlg.pas`, `frmColorBalanceDlg.dfm`,
`fMain.pas`, `fMain.dfm`, `uMacros.pas`, `i18n/*.tsv`):
- Korektor → Balans kolorów… (za Korekcją wybranych barw): barwa osobno
  w cieniach, półtonach i światłach — trzy suwaki cyjan–czerwony,
  magenta–zielony, żółty–niebieski, płynne przejścia między zakresami;
- Zachowaj jasność (domyślnie), Resetuj, podgląd; zaznaczenie i makra
  (krok COLORBAL).

**Rozmiar płótna** (`frmCanvasSizeDlg.pas`, `frmCanvasSizeDlg.dfm`,
`fMain.pas`, `fMain.dfm`, `uMacros.pas`, `i18n/*.tsv`):
- Korektor → Rozmiar płótna… (na końcu, w grupie rozmiaru): pas wokół
  zdjęcia bez skalowania — Margines z każdej strony i Dodatkowo u dołu
  (passe-partout), oba 0–50% krótszego boku, kolor pasa z wyboru koloru;
  odczyt nowego rozmiaru w pikselach, podgląd;
- procenty, żeby makro i wsad dawały tę samą ramkę na różnych rozmiarach
  (krok CANVAS: margines|dół|kolor); przezroczystość i maska ochronna
  poszerzane razem z obrazem (nowy pas kryjący i niechroniony), zaznaczenie
  usuwane; ustawienia pamiętane do zamknięcia programu.

**Zmień DPI** (`frmDpiDlg.pas`, `frmDpiDlg.dfm`, `fMain.pas`, `fMain.dfm`,
`uMacros.pas`, `i18n/*.tsv`):
- Korektor → Zmień DPI… (pod Rozmiarem płótna): rozdzielczość obrazu
  do zapisu i druku, 1–2400 dpi, pole z liczbą i przyciski szybkiego
  wyboru od 72 do 600; odczyt wymiarów w pikselach i wymiarów w druku;
- piksele bez zmian, zmienia się tylko rozmiar w druku; krok w historii
  Cofnij, obraz oznaczony jako zmieniony;
- krok makra SETDPI; w przetwarzaniu wsadowym ustala DPI pliku
  wynikowego, bez niego zostaje DPI pliku źródłowego.

**Przypisz profil kolorów** (BR-16; `frmAssignProfileDlg.pas`,
`frmAssignProfileDlg.dfm`, `uLcms2.pas`, `uColorICM.pas`, `uImageIO.pas`,
`uUndo.pas`, `fMain.pas`, `fMain.dfm`, `Fotografista.dpr`,
`Fotografista.dproj`, `i18n/*.tsv`):
- Korektor → Przypisz profil kolorów… (pod Balansem kolorów): zdjęcie
  zapisane w Adobe RGB (1998), Display P3 albo ProPhoto RGB bez osadzonego
  profilu przeliczane do sRGB tak, jakby profil był w pliku; także własny
  profil RGB z pliku ICC; podgląd; zawsze cały obraz;
- profile budowane przez LittleCMS z parametrów przestrzeni, bez dołączonych
  plików ICC; Adobe RGB daje ten sam wynik co profil firmy Adobe;
- plik bez profilu z EXIF wskazującym Adobe RGB (R03): Adobe RGB zaznaczone
  na starcie; ostatni wybór pamiętany do zamknięcia programu;
- obraz już przeliczony z profilu osadzonego albo przypisanego: komunikat
  zamiast drugiego przeliczenia, także po zapisie; Cofnij przywraca obraz
  razem z tym stanem. Nie jest krokiem makra.

**Nowy układ menu Korektor** (`fMain.dfm`, `fMain.pas`, `i18n/*.tsv`):
- odbicia i obroty w podmenu „Obrót i lustro”, trzy polecenia automatyczne
  w oknie „Automatyczna korekta…” pod Histogramem;
- grupy w kolejności pracy: geometria, ocena (Histogram), jasność i tony
  (Jasność, Kontrast, Gamma, Poziomy, Krzywe, Emergo, Usuń mgłę,
  Wzmocnienie zdjęcia, Filtr połówkowy), kolor (Balans bieli, Balans HSB,
  Soczystość, Korekcja wybranych barw), szum i ostrość, rozmiar;
- polskie i czeskie „Obrót 180” dostały znak stopnia, jak w pozostałych
  językach. Działanie poleceń i makr bez zmian.

### Changed

**Układ okien z suwakami** (`uPreviewFit.pas`, 25 okien `frm*Dlg.pas`):
- kolumna suwaków o szerokości liczonej z czcionki (30 cyfr, 270 px przy
  12 pt), niezależnej od podglądu; etykieta nad suwakiem, dłuższa łamie
  się na kolejne wiersze; odczyt w wierszu suwaka, wyrównany do prawej;
- 23 okna z dwoma podglądami (cały obraz i fragment w 100%): podglądy
  obok siebie, pole 200% pod podglądem 100%; gdy zdjęcie jest poziome,
  a podgląd szerszy niż kolumna suwaków, suwaki przechodzą pod podglądy
  w dwóch kolumnach, każda wyśrodkowana pod swoim podglądem; w pozostałych
  przypadkach kolumna z lewej, podglądy z prawej;
- przyciski OK i Anuluj pod spodem, rozmiar okna z zawartości. Wyniki
  efektów bez zmian.

**Copper i Agony (gradient)** (`fMain.dfm`, `fMain.pas`, `uMacros.pas`,
`frmAmigaGradientDlg.dfm`, `frmAgonyDlg.dfm`, `i18n/*.tsv`):
- dawny „Gradient Amiga… (copper)” nazywa się „Copper…”, dymek: kolorowe
  poziome pasy przenikające się z obrazem;
- dawny „Amiga gradient (Agony)…” nazywa się „Agony (gradient)…”, dymek:
  gradient na wzór tła z gry Agony;
- nowe nazwy także w tytułach okien, historii Cofnij i makrach, we wszystkich
  9 językach. Działanie efektów i zapisane makra bez zmian.

**Okno Dwukolor, Trójkolor i Czterokolor — przyciski ustawień**
(`frmDuotoneDlg.pas`):
- „Zapisz ustawienie” i „Wczytaj ustawienie” we wszystkich językach bez
  nazwy Duotone — okno jest wspólne dla trzech efektów; po polsku bez zmian.

**Pasek stanu po zmianie języka** (`fMain.pas`):
- nazwa i czas ostatniej operacji znikają po zmianie języka, a pozostałe
  pola pokazują się w nowym języku (wcześniej zostawał napis w poprzednim).

**Tłumaczenia** (`i18n/*.tsv`):
- ta sama nazwa efektu w menu i w historii Cofnij: Glitch (czeski,
  francuski, hiszpański, portugalski, afrykanerski), Kafelkowanie
  (czeski, francuski, portugalski), Blask (portugalski, afrykanerski),
  Przycięcie (afrykanerski), Sztuczne bokeh i Wytłaczanie (niemiecki);
- niemieckie Wytłaczanie i Płaskorzeźba mają już różne nazwy;
- przetłumaczone teksty, które zostały po angielsku: Sprytne krzywe
  (niemiecki, francuski), Min. obszar i wymiary w pikselach (afrykanerski).

**Menu Edycja — stan pozycji** (`fMain.pas`, `fMain.dfm`, `i18n/*.tsv`):
- Przywróć oryginał wyszarzone, gdy obraz nie różni się od oryginału: po
  otwarciu pliku, wklejeniu, otwarciu fragmentu, zapisie i po samym
  przywróceniu; aktywne po każdej zmianie, po Cofnij i Ponów;
- Wyczyść historię wyszarzone, gdy nie ma nic do cofnięcia ani ponowienia;
- dymek Przywróć oryginał: wraca do obrazu z pliku albo ze schowka i można
  to cofnąć.

**Okno Jakość zapisu** (`frmQualityDlg.pas`, `frmQualityDlg.dfm`,
`uImageIO.pas`, `uPrefs.pas`, `i18n/*.tsv`):
- dwie kolumny: JPEG, WebP i GIF z lewej, TIFF i Informacje o zdjęciu
  z prawej; suwaki na całą szerokość ramek;
- nowa ramka GIF: Roztrząsanie (lepsze przejścia tonalne), domyślnie
  włączone jak dotąd; wyłączone — najbliższy kolor palety, czyste plamy
  koloru na grafice z wygładzonymi krawędziami; zapamiętane w ustawieniach;
- Zachowaj informacje o zdjęciu i Usuń lokalizację (GPS) w osobnej ramce
  z listą formatów (JPEG, TIFF, WebP, PNG), a nie w ramce JPEG.

**Cofnij i Ponów po zapisie** (`fMain.pas`):
- cofnięty albo ponowiony krok oznacza obraz jako niezapisany: gwiazdka
  w tytule i pytanie o zapis przy zamknięciu lub otwarciu innego pliku
  (wcześniej zmiana po zapisie przepadała bez pytania).

**Podpowiedzi menu w dymku** (`fMain.pas`, `fMain.dfm`):
- opis polecenia pokazuje się w dymku obok podświetlonej pozycji menu,
  po 1 sekundzie, czcionką programu (także 12 pt), zamiast na pasku stanu;
- przy pozycji z podmenu dymek po drugiej stronie, żeby nie zasłaniał
  podmenu; bez miejsca z boku — pod pozycją; znika przy zamknięciu menu;
- pasek stanu bez pola podpowiedzi, tylko informacje o obrazie.

**Zarządzanie kolorem na LittleCMS** (`uLcms2.pas`, `uColorICM.pas`,
`uImageIO.pas`, `AboutBoxUnit.pas`, `tools\setup_win32.iss`,
`tools\setup_win64.iss`, `tools\build_msix.cmd`, `tools\build_dist.cmd`):
- profile ICC przelicza biblioteka LittleCMS 2 (`lcms2.dll`, własna
  kompilacja z najnowszych źródeł, 32- i 64-bitowa) zamiast modułu kolorów
  Windows (`mscms.dll`); zdjęcia RGB z profilem (Adobe RGB, Display P3)
  także nią, nie przez GDI+ — jedno przeliczenie zamiast dwóch;
- Podgląd wydruku: jedna transformacja z kontrolą gamy, kolory poza gamą
  szare jak dotąd;
- `lcms2.dll` leży obok exe jak `sk4d.dll` i trafia do obu instalatorów,
  paczki MSIX i ZIP; biblioteka potrzebuje tylko `KERNEL32.dll`, działa
  od Windows 7.

**Zmiana rozmiaru — próbkowanie** (`frmResizeDlg.pas`, `frmResizeDlg.dfm`,
`uTransform.pas`, `fMain.pas`, `instrukcja\skrocona-instrukcja.html`,
`i18n/*.tsv`):
- okno w dwóch kolumnach, bez zmiany wysokości: z lewej Tryb (Ręcznie /
  Automatycznie), wymiary w pikselach, Zachowaj proporcje i Skala (%);
  z prawej Próbkowanie;
- cztery metody: Bez wygładzania (najbliższy sąsiad), Dwuliniowe,
  Dwusześcienne (domyślne) i Lanczos;
- bez wygładzania grafika pikselowa powiększona 2, 3 albo 4 razy zostaje
  ostra, bez rozmytych krawędzi;
- wynik okna przy ustawieniu domyślnym różni się od dotychczasowego
  (wcześniej uśrednianie pikseli przez Windows); Zmiana rozmiaru nie jest
  krokiem makra, skalowanie w przetwarzaniu wsadowym bez zmian;
- DPI obrazu bez zmian; Cofnij jak dotąd.

**Plik → Zakończ bez otwartego obrazu** (`fMain.pas`):
- pozycja jest aktywna także po starcie i po zamknięciu obrazu
  (wcześniej była wyłączona, dopóki nie otwarto zdjęcia).

**Pełny ekran zapamiętany** (`fMain.pas`, `uPrefs.pas`):
- program zamknięty w pełnym ekranie uruchamia się znowu w pełnym ekranie,
  gdy włączone jest zapamiętywanie położenia okna;
- położenie okna sprzed pełnego ekranu zapisuje się też przy wyjściu
  w pełnym ekranie (wcześniej zostawało położenie z poprzedniej sesji).

**Usuń tło na bardzo dużych zdjęciach** (`frmUsunTloDlg.pas`):
- znacznik odwiedzonych pikseli zajmuje bit, nie bajt (przy 100 Mpx
  12,5 MB zamiast 100 MB w jednym kawałku), a rozlewanie idzie całymi
  odcinkami wiersza jak różdżka — w wersji 32-bitowej nie brakuje już
  pamięci; usuwany obszar bez zmian.

**Zaznaczenie przy dużym zdjęciu i powiększeniu** (`uSelection.pas`):
- Widok Maska liczy przy przeciąganiu tylko kolumny potrzebne do podglądu,
  a nie całą szerokość zaznaczenia;
- maszerujące mrówki rysowane tylko w oknie: przy dużym powiększeniu część
  obwodu poza widokiem nie jest już liczona co 150 ms; wygląd bez zmian.

**Okno O programie — nowy tekst, wersja 1.9.0** (`AboutBoxUnit.pas`,
`Fotografista.dproj`, `tools/build_msix.cmd`, `i18n/*.tsv`):
- podtytuł „Edytor grafik rastrowych dla Windows”; trzy zdania o programie
  (Delphi i kod natywny, bez .NET i Javy, jeden obraz bez warstw) zamiast
  punktów technicznych; biblioteka Skia do SVG i strona programu.

**Otwieranie SVG z wymiarami w mm, cm, calach albo punktach** (`uSVG.pas`):
- rysunek wypełnia teraz cały obraz; wcześniej był o 6% mniejszy, z białym
  pasem po prawej i na dole (Skia liczyła te jednostki przy 90 dpi, rozmiar
  obrazu przy 96 dpi); pliki w pikselach bez zmian.

**Informacja o obrazie — nowy układ i dane z pliku** (`frmFileInfoDlg.pas`,
`uImageIO.pas`, `i18n/*.tsv`):
- sekcje Plik, Obraz, Kolor; format pełną nazwą (JPEG, TIFF) zamiast
  rozszerzenia; nowe wiersze: Kompresja (stratna / bezstratna i metoda,
  JPEG progresywny), Rozmiar na dysku (KB / MB), Wymiary w jednym wierszu,
  Rozdzielczość w jednym wierszu, Wymiary w druku (mm), Rozmiar w pamięci;
- sekcja Kolor: tryb kolorów pliku (RGB, RGBA, CMYK, szarość, paleta),
  głębia bitowa, profil kolorów (ICC) z nazwą zapisaną w profilu; plik bez
  profilu — przestrzeń ze znacznika EXIF (sRGB, Adobe RGB) z dopiskiem
  „(EXIF)”;
- lista EXIF bez znaczników pokazanych wyżej (wymiary, rozdzielczość,
  kompresja, tryb kolorów, gęstość JFIF, przestrzeń kolorów); bez osobnej
  sekcji „ICC profile” z surowymi bajtami.

**Okno Otwórz — pliki CMYK** (`uOpenImageDlg.pas`):
- plik CMYK opisany jako „CMYK” z nazwą profilu druku z pliku (np. „CMYK,
  Coated FOGRA39 (ISO 12647-2:2004)”), a nie jako „Kolor 32-bitowy”;
- ramka „Informacje o pliku” sięga zawsze do prawej krawędzi przycisku
  Otwórz, także po powiększeniu okna (wcześniej zostawała szeroka jak okno
  w rozmiarze domyślnym i ucinała dłuższe opisy).

**XMP i IPTC przy zapisie** (`uImageIO.pas`):
- przy włączonym zachowywaniu informacji o zdjęciu „Zapisz jako” przenosi
  z pliku źródłowego także XMP (tytuł, opis, słowa kluczowe, prawa autorskie,
  ocena) — z JPEG, PNG, TIFF, WebP, HEIC i AVIF do JPEG, PNG, TIFF i WebP;
- IPTC (podpis, słowa kluczowe, prawa autorskie) przechodzi z JPEG i TIFF
  do JPEG i TIFF;
- z XMP usuwany jest zapis obrotu i wymiarów obrazu, a przy „Usuń
  lokalizację (GPS)” także współrzędne;
- XMP ponad 64 KB nie trafia do JPEG (jeden segment pliku).

**Opis zdjęcia w Informacji o obrazie** (`frmFileInfoDlg.pas`, `uImageIO.pas`,
`i18n/*.tsv`):
- nowa sekcja pod EXIF ze źródłem w nagłówku, np. „Opis zdjęcia (XMP,
  IPTC)”: tytuł, opis, słowa kluczowe, autor, prawa autorskie,
  ocena (np. 4/5) i miejsce — z XMP, a gdy go brak, z IPTC; słowa kluczowe
  z obu bez powtórzeń; tylko wiersze, które plik ma;
- czyta JPEG, PNG, TIFF, WebP, HEIC i AVIF.

**Wyostrzenie z siłą i progiem** (`frmSharpenDlg.pas`, `frmSharpenDlg.dfm`,
`fMain.pas`, `uMacros.pas`):
- trzy suwaki jak w masce wyostrzającej innych programów: Promień (dawna
  Intensywność, ten sam zakres), Siła 0–300% i Próg 0–100;
- Próg zostawia bez zmian piksele o małej różnicy względem otoczenia, więc
  szum i gładka skóra nie są uwypuklane;
- przy Sile 100% i Progu 0 wynik jak dotąd; okno w układzie zwartym
  (suwaki z lewej, podgląd z prawej); krok makra promień|siła|próg.

**Błąd: program przestawał odpowiadać po kliknięciu różdżką** (`uSelection.pas`,
`DrawRegionOutline`)
- Obrys zaznaczenia różdżki rysowała funkcja Windows z regionu złożonego
  z prostokąta na każdy ciąg pikseli całego obrazu. Na zdjęciu (wiele
  drobnych plamek) rysowanie trwało bez końca, także przy każdym ruchu
  suwaka tolerancji. Teraz obrys jest wpisywany wprost w piksele widoku
  (czarny po wewnętrznej, biały po zewnętrznej stronie granicy), więc czas
  zależy tylko od wielkości okna, nie od kształtu zaznaczenia.
- Zalewanie różdżki (`BuildFillRegion`) wpisuje wynik wprost w bitmapę
  zaznaczenia (bez pośredniej tablicy i kopii), a przy ruchu suwaka
  tolerancji ta bitmapa jest używana ponownie zamiast tworzenia nowej.

**Szachownica przezroczystości i kreskowanie maski ochronnej bez zacięć**
(`fMain.pas`, `DrawCheckerRect`, `DrawProtMaskOverlay`)
- Obie warstwy są wpisywane wprost w piksele widoku. Wcześniej szachownica
  liczyła się po pikselach obrazu (przy pomniejszonym dużym zdjęciu
  z przezroczystością miliony wywołań GDI na odświeżenie), a kreskowanie
  maski rysowało osobno każdy kawałek maski (maska z różdżki na
  zaszumionym zdjęciu). Wygląd bez zmian.

**Błąd: nie dało się cofnąć usunięcia klawiszem Del** (`fMain.pas`,
`EraseSelectionPixels`)
- Pierwsze usunięcie zawartości zaznaczenia na obrazie bez przezroczystości
  zapisywało w historii stan bez maski przezroczystości, więc Cofnij
  przywracało obraz, ale wymazany obszar zostawał przezroczysty (od 1.8.0,
  przy każdym rodzaju zaznaczenia). Teraz maska powstaje przed zapisem
  do historii, jak w Gumce.

**Błąd: brak czasu nałożenia na pasku stanu** (`fMain.pas`)
- Cyjanotypia, Fotografia solna, Rentgen, Podczerwień fałszywobarwna,
  Noktowizor, Termowizja, Orton, Skala szarości i Negatyw pokazywały na
  pasku stanu samą nazwę operacji (czas 0 od pierwszej wersji). Teraz
  pokazują czas nałożenia jak pozostałe efekty.

**Szybszy podgląd Komiksu** (`uComicTools.pas`, `ComicBilateral`,
`ComicGauss`) — wynik co do bajtu ten sam (sprawdzone porównaniem starego
i nowego algorytmu na obrazie testowym przy kilku wartościach Sigma):
- filtr bilateralny: wybór przebiegu (poziomy lub pionowy) raz na piksel,
  nie przy każdym sąsiedzie;
- filtr bilateralny i rozmycie Gaussa: dla pikseli dalej od krawędzi niż
  promień filtra indeks sąsiada bez obcinania do brzegu obrazu.

**Natychmiastowa zmiana koloru tuszu w Komiksie Ben-Day – kolor**
(`uComicGazeta.pas`, `frmComicDlg.pas`) — wynik co do bajtu ten sam:
- pełny wynik w oknie zapamiętuje rodzaj każdego piksela (czerń, farba,
  papier) i maskę kreski;
- zmiana samego koloru tuszu składa wynik z tych danych w jednym przejściu,
  bez liczenia efektu od nowa w tle (ok. 2 bajty pamięci na piksel, tylko
  przy otwartym oknie).

**Powrót do stylu Komiksu bez czekania** (`frmComicDlg.pas`):
- okno pamięta ostatni pełny wynik każdego stylu z jego ustawieniami;
  powrót do stylu przy tych samych ustawieniach pokazuje wynik od razu,
  w Ben-Day – kolor także przy innym kolorze tuszu;
- przy szybkim przełączaniu wynik dokończony w tle dla innego stylu też
  trafia do pamięci; napis „Przetwarzanie…” tylko wtedy, gdy pokazany wynik
  nie pasuje do ustawień;
- pamięć stylu porównuje tylko ustawienia, których styl używa (np. zmiana
  koloru tuszu w Ben-Day – kolor nie unieważnia pamiętanego wyniku PRL);
- pierwszy wynik nowego stylu liczy się jak dotąd (do 4 obrazów w pamięci,
  tylko przy otwartym oknie).

**Szybsza Soczystość i szybszy Orton** (`frmHDR1Dlg.pas`, `uDuotone.pas`)
— wynik co do bajtu ten sam (na 31 Mpx Soczystość ok. 3 razy, Orton ok.
1,5 raza szybciej; resztę czasu Ortona zajmuje rozmycie Gaussa z Graphics32):
- Soczystość: podbicie kontrastu (przy domyślnych ustawieniach 10 przejść po
  obrazie) złożone w jedną tablicę 256 wartości i jedno przejście;
  zaokrąglenie wagi krzywej liczone raz na wartość, nie na piksel.
- Orton: mieszanie z rozmyciem z tablicy 256 × 256 liczonej raz na czas
  działania programu, zamiast działań zmiennoprzecinkowych na każdym kanale.

**Szybsze HAM6 i HAM8** (`uAmiga.pas`) — wynik co do bajtu ten sam
(sprawdzone porównaniem starego i nowego algorytmu na obrazie testowym):
- paleta bazowa z histogramu w jednym przejściu zamiast 16 lub 64;
- tryby ze zmianą jednej składowej liczone przed paletą, paleta przeszukiwana
  tylko wśród kolorów nie gorszych od nich, z przerwaniem po pierwszym
  kanale;
- pamięć ostatnio szukanych kolorów, odległości na liczbach 32-bitowych.

**Szybszy Sitodruk wielobarwny** (`uRiso.pas`, `DoRisoV2Cell`) — wynik co do
bajtu ten sam: jedno przejście po obrazie zamiast osobnego dla każdej farby
(kolejność nakładania farb bez zmian), próg rastra liczony raz na piksel,
barwa, nasycenie i jasność liczone raz na piksel źródła (bufor kilku wierszy).

**Znak wodny w wersji Debug** (`uWatermark.pas`) — Range check error przy
każdym nałożeniu znaku (indeks `PColor32Array` z Graphics32, zadeklarowanej
jako `array[0..0]`); teraz przesuwany wskaźnik. Wersja Release działała
poprawnie, bo nie ma kontroli zakresu.

**Szybszy Raster liniowy** (`frmLineRasterDlg.pas`, `BoxBlurSingle`) — wynik
co do bajtu ten sam: pionowy przebieg rozmycia wiersz po wierszu z sumą
bieżącą dla każdej kolumny, zamiast kolumna po kolumnie (odczyty po kolei
w pamięci zamiast skoków o szerokość obrazu).

**Szybsza Posteryzacja i Tworzenie nadruku** (`uQuantize.pas`, `DoQuantize`;
`uTshirt.pas`, `TshirtMapToInks`) — wynik co do bajtu ten sam:
- histogram kolorów aktualizowany raz na ciąg pikseli tego samego koloru
  (kolejność kolorów w słowniku, od której zależy median cut, bez zmian);
- najbliższy kolor palety z tablicy wszystkich kolorów (obraz od 256 tys.
  pikseli) i z przerywanym przeszukiwaniem;
- nadruk: kolor farby jak u poprzedniego piksela bez zapytania słownika.
  Dobór farb (`TshirtExtractPalette`) bez zmian.
- nadruk, czyszczenie małych plam (`TshirtClean`): tablice plam rosną
  dwukrotnie zamiast o jedną pozycję na plamę (dawniej kopia całej tablicy
  przy każdej plamie), wspólny stos, sąsiad piksela bez dzielenia indeksu.

**Szybsze palety Amigi** (`uAmiga.pas`, `RemapToPalette`: AGA 256, Workbench
256, EHB 64, OCS 32, MagicWB) — wynik co do bajtu ten sam: najbliższy kolor
palety liczony raz na kolor (tablica wszystkich kolorów przy obrazie od
256 tys. pikseli), przeszukiwanie palety przerywane po pierwszym kanale,
który już przekracza najlepszą odległość.

**Szybsza Płaskorzeźba** (`frmReliefDlg.pas`, `ReliefCore`) — wynik co do
bajtu ten sam: średnia 3 × 3 liczona osobno w wierszach i kolumnach,
oświetlenie z tablicy 511 × 511 wypełnianej przy pierwszej potrzebie
(zależy tylko od dwóch całkowitych różnic wysokości), składnik płaszczyzny
z tablicy 256 wartości.

**Mieszanie efektów liczy efekty tak jak menu** (`frmBlendDlg.pas`,
`uDuotone.pas`, `fMain.pas`)
- Mieszanie miało własne kopie efektów z wersji Hollywood (blend.hws), które
  liczyły inaczej niż menu: Termowizja z inną paletą, Cyjanotypia i Fotografia
  solna jako szarość z tonowaniem zamiast Dwukoloru, Rentgen jako szary
  negatyw z gammą; Noktowizor i Orton różniły się zaokrągleniem o 1.
  Teraz Mieszanie woła te same procedury co menu i makra — każdy efekt jest
  w programie raz. Wynik z menu i testu wydajności bez zmian (makro Skali
  szarości — zob. niżej).
- Rentgen, Noktowizor, Termowizja, Podczerwień fałszywobarwna i Orton
  przeniesione z głównego okna do `uDuotone.pas`; menu Negatyw i Skala
  szarości wołają tę samą procedurę co makro i Mieszanie.
- Błąd: Skala szarości z makra i z Mieszania obcinała jasność, a z menu
  zaokrąglała — piksel mógł się różnić o 1. Teraz wszędzie wzór z menu.
- Błąd: Orton z menu na zaznaczeniu liczył promień rozmycia z samego wycinka
  (słabsza poświata na małym zaznaczeniu); teraz z krótszego boku całego
  zdjęcia, jak pozostałe efekty na zaznaczeniu. Na całym obrazie bez zmian.

## [13-12.2026] — wersja 1.8.1

### Changed

**Błąd: suwak „Linie do grubości” nie działał przy dużym rozmiarze SVG**
(`frmSvgSizeDlg.pas`, `uSVG.pas`)
- Zakres suwaka był stały (2–40 px), a promień wycinania obcięty do 20 px.
  Kontury rosną z rozmiarem renderu, więc np. przy 12198 × 8197 żadne
  ustawienie ich nie usuwało, a podgląd (ok. 30 razy mniejszy) dostawał
  zawsze promień 1 px i nie zmieniał się przy ruchu suwaka.
- Górna granica promienia to teraz 2% dłuższego boku, nie mniej niż 20 px
  (`SvgMaxGap`); suwak ma zakres do dwukrotności tej granicy. Po zmianie
  rozmiaru w oknie pozycja suwaka przelicza się tak, by wycinane były te same
  linie rysunku. Przy domyślnym rozmiarze 1024 px bez zmian.
- Podgląd ogranicza rozmiar (`ClampSvgSize`) jak obraz po OK, także zanim
  kursor wyjdzie z pola z liczbą ponad granicę (uwaga Neona).

**Większy pędzel przy dużych zdjęciach** (`fMain.pas`, `frmToolsDlg.pas`)
— Gumka, pędzle Retuszu i maska ochronna miały najwyżej 100 px, czyli ok. 1%
boku zdjęcia 6000–12000 px. Granica to teraz 1/10 dłuższego boku obrazu,
co najmniej 100 px (`RetouchBrushMax`); suwak w panelu Retusz zmienia zakres
po otwarciu innego obrazu, a za duży pędzel zmniejsza się do nowej granicy
(przegląd Neona, porcja 3).

**Błąd: Wiaderko na dużym obrazie w wersji 32-bitowej — brak pamięci**
(`fMain.pas`, `TFloodFillTool.FloodFill`) — wypełnianie brało z góry bajt
i liczbę całkowitą na każdy piksel (12000 × 8000: ok. 480 MB naraz). Teraz
wypełnia odcinkami poziomymi: bit na piksel i stos rosnący z potrzeby
(przegląd Neona, porcja 3).

**Błąd: Różdżka oraz Powiększ/Zmniejsz zaznaczenie w wersji 32-bitowej
— brak pamięci** (`uSelection.pas`)
- Różdżka brała osobną tablicę odwiedzonych pikseli i stos z punktem na
  każdy piksel (przy 12000 × 8000 kilkaset MB naraz). Teraz wypełnia
  odcinkami poziomymi jak Wiaderko, a odwiedzone zaznacza w samej masce.
- Powiększ/Zmniejsz trzyma odległości w 2 bajtach na piksel zamiast 4
  (przegląd Neona, porcja 4).

**Większy zakres Powiększ/Zmniejsz i wtapiania przy dużych zdjęciach**
(`frmSelDlg.pas`, `fMain.pas`) — pola „Piksele” i „Wtapianie krawędzi”
w panelu Zaznaczenie miały najwyżej 250 px, czyli ok. 2% boku zdjęcia
12000 px. Granica to teraz 1/10 dłuższego boku obrazu, co najmniej 250 px
(`SelectionPxMax`); za duża wartość zmniejsza się po otwarciu mniejszego
obrazu (przegląd Neona, porcja 4).

**Błąd: lista „Proporcje” zostawała szara po usunięciu zaznaczenia**
(`frmSelDlg.pas`) — po „Powiększ” lub „Odwróć” i usunięciu zaznaczenia
lista była nieaktywna do zmiany kształtu. Teraz odświeża się przy każdej
zmianie zaznaczenia (przegląd Neona, porcja 4).

**Większa komórka w efektach Raster (Halftone) i Raster CMYK przy dużych
zdjęciach** (`frmHalftoneDlg.pas`, `frmRastrCmykDlg.pas`)
- Raster (Halftone) miał komórkę najwyżej 16 px, czyli przy zdjęciu
  12000 px ok. 750 komórek w poprzek — raster zawsze bardzo drobny.
- Raster CMYK liczył komórkę z rozmiaru zdjęcia, ale obcinał ją do 32 px,
  więc od ok. 30 MP suwak stał od razu na końcu.
- Górna granica w obu oknach to teraz dwa razy komórka domyślna Rastra CMYK,
  co najmniej 16 i 32 px (przy 12000 × 8000: 112 px). Raster CMYK startuje
  od komórki wyliczonej z rozmiaru, bez obcinania (przegląd Neona, porcja 5).

**Błąd: Błąd CMYK — podgląd rozjeżdżał się bardziej niż wynik**
(`frmCmykDlg.pas`) — przesunięcie kanałów w podglądzie (ok. 400 px) liczone
było od wymiarów zdjęcia: przy 12000 px kanały przesuwały się o 60%
szerokości podglądu, a po OK o 2%. Teraz od wymiarów podglądu (przegląd
Neona, porcja 6).

**Błędy: Raster kropkowany przy wąskim obrazie i przy zaznaczeniu**
(`uPoissonStipple.pas`, `frmPoissonDlg.pas`)
- Przy pasku 1 × 5000 i najmniejszej kropce (0,001 px) siatka pomocnicza
  miała miliardy pól — przepełnienie i brak pamięci. Kropka ma teraz
  co najmniej 1 px.
- Z zaznaczeniem podgląd liczył kropkę od krótszego boku wycinka, a wynik
  od krótszego boku całego zdjęcia, więc podgląd miał drobniejsze kropki.
  Teraz oba liczą tak samo (przegląd Neona, porcja 6).

**Większa komórka w efektach Raster liniowy i Kropkowanie przy dużych
zdjęciach** (`frmLineRasterDlg.pas`, `frmStippleDlg.pas`) — odstęp linii
miał najwyżej 16 px, a kropka Kropkowania 8 px. Górna granica rośnie teraz
z rozmiarem zdjęcia jak w efekcie Raster (Halftone): przy 12000 × 8000
odstęp do 112 px, kropka do 37 px. Wartości domyślne bez zmian (przegląd
Neona, porcja 6).

**Błąd: Soczystość — „Kontrast” na 0 i tak podbijał kontrast**
(`frmHDR1Dlg.pas`) — mimo opisu „0 = brak” obraz dostawał najsłabszy
stopień podbicia. Teraz 0 wyłącza podbicie, pozostałe wartości działają
jak dotąd (przegląd Neona, porcja 7).

**Redukcja szumu: „Szczegóły” wyszarzone przy szumie jasności 0**
(`frmDenoiseDlg.pas`) — suwak działa tylko razem z odszumianiem jasności,
więc przy 0 nic nie zmieniał (przegląd Neona, porcja 7).

**Płynniejszy suwak w Rozmyciu i Wyostrzeniu przy dużych zdjęciach**
(`frmBlurDlg.pas`, `frmSharpenDlg.pas`) — promień zmieniał się skokami:
przy szerokości 12000 px co 12 px, a z 1 od razu na 12. Teraz co ok. 4 px
(przegląd Neona, porcja 7).

**Błąd: Korekta perspektywy przy skrajnie wąskim obrazie**
(`frmPerspectiveDlg.pas`) — przy obrazie ponad 680 razy wyższym niż
szerokim dolne uchwyty lądowały poza oknem. Skala podglądu liczy się teraz
od dłuższego boku (przegląd Neona, porcja 8).

**Mniej pamięci w efektach Makieta i Sztuczne bokeh** (`uConvolution.pas`) — wynik
trafia wprost do obrazu, bez piątej pełnej kopii (przy 12000 × 8000
ok. 290 MB mniej). Przy braku pamięci rozmyte kopie są teraz zwalniane
(przegląd Neona, porcja 8).

**Mniej pamięci w efektach Węgiel, Kontur i Płaskorzeźba**
(`frmCharcoalDlg.pas`, `frmObrysDlg.pas`, `frmReliefDlg.pas`) — wynik bez
zmian, przy 12000 × 8000:
- Węgiel liczy krawędzie przesuwanym oknem zamiast tablicy sum całego
  obrazu (ok. 0,9 GB) i rozmywa wprost do wyniku: szczyt ok. 1 GB zamiast
  ok. 2,2 GB.
- Kontur nie robi osobnej kopii obrazu jasności (ok. 290 MB mniej).
- Płaskorzeźba trzyma wysokość w bajcie zamiast 4 bajtów na piksel
  (192 MB zamiast 768 MB) (przegląd Neona, porcja 9).

**Płynniejszy suwak w efekcie Węgiel przy dużych zdjęciach**
(`frmCharcoalDlg.pas`) — jak w Rozmyciu: promień zmieniał się co 12 px przy
szerokości 12000 px, teraz co ok. 4 px (przegląd Neona, porcja 9).

**Większa komórka i grubsza kreska w Krzyżowaniu i Grawerowaniu przy dużych
zdjęciach** (`frmCrosshatchDlg.pas`, `frmEngravingDlg.pas`) — komórka miała
najwyżej 16 px, a kreska 8 px. Górna granica komórki rośnie teraz
z rozmiarem zdjęcia jak w Rastrze liniowym (przy 12000 × 8000 do 112 px),
grubości — do połowy komórki. Wartości domyślne bez zmian (przegląd Neona,
porcja 9).

**Komiks: raster CMYK rośnie z rozmiarem zdjęcia bez limitu 32 px**
(`uComicKomiks2.pas`) — od ok. 7000 × 4500 px siatka przestawała rosnąć;
przy 12000 × 8000 ma teraz 56 px zamiast 32 (przegląd Neona, porcja 9).

**Błędy: Glitch — podgląd inny niż wynik i zapis poza obrazem**
(`frmGlitchDlg.pas`)
- Podgląd pomniejszał drżenie linii i przesunięcia pasm dwa razy (spadek
  po wersji Hollywood): przy suwaku 0 i tak drżał, a na dużym zdjęciu suwak
  w podglądzie prawie nic nie zmieniał. Teraz podgląd liczy jak wynik.
- Na wąskim zaznaczeniu dużego zdjęcia przesunięcie pasma mogło być
  większe niż szerokość zaznaczenia i program pisał poza obrazem. Teraz
  przesunięcie jest ograniczone do szerokości (przegląd Neona, porcja 10).

**Błąd: zniekształcenia dawały czarny obraz o szerokości lub wysokości
1 px** (`uDistort.pas`) — Beczka, Wir, Fale wodne, Dystorsja łukowa,
Zniekształcenie biegunowe i Rybie oko. Przy prawej i dolnej krawędzi
brany jest teraz piksel krawędzi zamiast czerni (przegląd Neona,
porcja 10).

**Nawigator w Konturze, Progu, Powielaczu i Blasku pokazuje to, co da OK**
(`frmObrysDlg.pas`, `frmLinocutDlg.pas`, `frmStencilDlg.pas`,
`frmGlowDlg.pas`) — pomniejszony podgląd liczył efekt z tymi samymi
promieniami w pikselach co całe zdjęcie, więc na dużym zdjęciu pokazywał
kreski i poświatę kilkanaście razy grubsze niż wynik. Teraz promienie w
nawigatorze maleją razem z obrazem. Wynik po OK i makra bez zmian.

**Mniej pamięci w Powielaczu** (`frmStencilDlg.pas`) — suma pomocnicza
krawędzi zajmuje 2 bajty zamiast 4 na piksel (przy 12000 × 8000 192 MB
zamiast 384 MB); wynik bez zmian (przegląd Neona, porcja 10).

**Błąd: Posteryzacja i dobór kolorów Duotonu — przekłamane kolory na dużych
jasnych powierzchniach** (`uQuantize.pas`) — suma kolorów w pudełku palety
przekraczała zakres liczby już przy ok. 8,5 mln jasnych pikseli (np. niebo
na zdjęciu 10 MP), więc kolor palety wychodził zły. Teraz sumy są 64-bitowe
(przegląd Neona, porcja 11).

**Błąd: Tło Amiga — wybór z listy po „Innym kolorze” był pomijany**
(`frmAmigaBGDlg.pas`) — tło dostawało wcześniej wybrany kolor własny. Teraz
wybór z listy go zastępuje (przegląd Neona, porcja 11).

**Stereogram: zasiew wyszarzony w trybie anaglifu, mniej pamięci**
(`frmStereogramDlg.pas`, `uStereogram.pas`) — anaglif nie losuje, więc
przełącznik i pole zasiewu są w nim nieaktywne. Anaglif liczy jasność
wierszami zamiast tablicy całego obrazu (przy 12000 × 8000 ok. 384 MB
mniej); wynik bez zmian (przegląd Neona, porcja 11).

**Mniej pamięci w Usuń tło i Znaku wodnym** (`frmUsunTloDlg.pas`,
`uWatermark.pas`) — wynik bez zmian, przy 12000 × 8000:
- Usuń tło nie rezerwuje z góry stosu na cały obraz (384 MB w jednym
  kawałku): stos rośnie w miarę potrzeby, a wnętrze tła usuniętego już
  w podglądzie jest czyszczone od razu, bez stosu.
- Znak wodny jest nakładany pasami po 512 wierszy zamiast na 32-bitowej
  kopii całego obrazu (ok. 24 MB zamiast 384 MB i bez drugiej kopii przy
  oddawaniu wyniku) (przegląd Neona, porcja 12).

**Wydajność: pole karty graficznej wyszarzone bez sprzętowego kodera**
(`frmPerformanceDlg.pas`) — bez kodera H.264 pole „Korzystaj z karty
graficznej tam, gdzie to możliwe” nic nie zmieniało (przegląd Neona,
porcja 12).

**Błąd: Tworzenie nadruku — „Min. obszar” usuwał na podglądzie co innego
niż po OK** (`frmTshirtDlg.pas`) — ta sama liczba pikseli trafiała do
podglądu (ok. 400 px) i do pełnego obrazu, więc na podglądzie znikały duże
plamy, a na zdjęciu tylko drobinki. Teraz próg w podglądzie jest zmniejszony
tak jak obraz. Licznik „Usunięte wyspy” liczy wyspy na całym zdjęciu (dotąd
podawał liczbę pikseli z podglądu): pokazuje, ile wysp usunie OK, i rośnie
płynnie (`uTshirt.pas` — `TshirtRegionSizes`). Wielkości plam całego
zdjęcia liczą się w tle zaraz po otwarciu okna i po zmianie liczby kolorów;
do tego czasu licznik pokazuje „…”. Wynik po OK i makra jak w 1.8.0.

**Błąd: Tworzenie nadruku — farby zależały od kolejności kliknięć**
(`frmTshirtDlg.pas`, `uMacros.pas`, `fMain.pas`)
- Przy zaznaczonym „Symuluj raster sitodruku” zmiana liczby kolorów (także
  kółkiem myszy) dawała farby domyślne zamiast kolorów zdjęcia, a każda
  liczba kolorów inne. Po odznaczeniu rastra zostawały.
- Farby startowe są teraz zawsze kolorami zdjęcia. Raster zmienia tylko
  sposób druku. Zmiana liczby kolorów ustawia farby od nowa; farby wybrane
  przyciskiem „Wybierz” zostają przy przełączaniu rastra i suwakach.
- Wyłączone wiersze farb nie pokazują już starych kolorów.
- Makro zapamiętuje farby wybrane ręcznie. Dotąd zawsze dawało kolory
  zdjęcia, więc inny wynik niż okno. Stare makra działają jak dotąd.

**Mniej pamięci w T-Shirt Design i separacji farb** (`uTshirt.pas`,
`uInkSeparation.pas`, `uRiso.pas`)
- T-Shirt Design z rastrem nie robi już trzeciej kopii obrazu, indeks farby
  zajmuje bajt zamiast 4 na piksel, a duże plamy nie trzymają listy swoich
  pikseli (przy 12000 × 8000 ok. 0,5 GB mniej).
- „Rozdziel na farby...” i Sitodruk wielobarwny w trybie „Według doboru
  operatora”
  zapisują krycie farby w bajcie zamiast 4 bajtów: przy 12000 × 8000
  i 4 farbach 384 MB zamiast 1,5 GB w jednym kawałku. Wersja 32-bitowa
  (przegląd Neona, porcja 5).

**Cofnij i Ponów: kopia stanu przed zmianą stosów** (`uUndo.pas`) — kopie
obrazu, maski i maski ochronnej na drugi stos powstają przed zdjęciem kroku;
przy błędzie stosy zostają spójne, a krok nie ginie. Zabezpieczenie na zapas:
`TBitmap.Assign` nie kopiuje pikseli, więc objaw był mało prawdopodobny
(przegląd Neona, porcja 2).

**Błąd: ładowanie częściowe dawało pusty fragment przy bardzo małym obrazie**
(`frmPartialLoadDlg.pas`) — siatka 2 × 2 (do 16 × 16) przy obrazie węższym
lub niższym niż liczba pól dawała pole 0 px, np. 1 × 1 albo pasek 1 × 5000.
Liczba kolumn i wierszy jest teraz ograniczona do liczby pikseli (przegląd
Neona, porcja 1).

**Błąd: „Usuń też ciemne powierzchnie” odsłaniało warstwę pod spodem**
(`uSVG.pas`)
- Usunięta duża ciemna powierzchnia brała to, co autor narysował pod nią:
  ciemny dach dostawał kolor nieba z tła, a suwak nic nie zmieniał, bo
  cienkie i grube miejsca dostawały ten sam kolor spod spodu.
- Teraz gruba ciemna powierzchnia staje się papierem (biel albo
  przezroczystość), a cieńsze od ustawienia suwaka wypełnia kolor spod
  spodu lub z sąsiedztwa. Grube obrysy zostają, jak dotąd. Bez drugiej
  opcji („Usuń cienkie ciemne linie”) bez zmian.

## [12-12.2026] — wersja 1.8.0

### Added

**Proporcje zaznaczenia** (`uSelection.pas`, `fMain.pas`,
`frmSelDlg.pas`/`.dfm`, `i18n/*.tsv`, `uI18n.pas`, instrukcja) — lista
„Proporcje” w panelu Zaznaczenie: dowolne, jak zdjęcie, 1:1, 4:3, 3:2, 16:10,
16:9, 2:1; prostokąt i elipsa. Wybór z listy daje ramkę poziomą o tym samym
środku i polu co narysowana, „Dowolne” ją przywraca; pion powstaje przy
rysowaniu myszą.

**Nazwy plików we wsadzie** (`frmBatchDlg.pas`/`.dfm`, `fMain.pas`,
`i18n/*.tsv`, `uI18n.pas`, instrukcja) — dopisek na początku i na końcu nazwy
pliku wynikowego, z przykładem pod polami; „Tylko kopiuj pod nową nazwą”
kopiuje pliki bajt w bajt, bez przeliczania zdjęć. Przy samym kopiowaniu
folder docelowy może być folderem źródłowym, jeśli dopisek daje nowe nazwy.

**Operacje na zaznaczeniu** (`uSelection.pas`, `uEffectScale.pas`,
`frmSelDlg.pas`/`.dfm`, `fMain.pas`, `frmShortcutsDlg.pas`, `i18n/*.tsv`,
`uI18n.pas`, `tools/i18n_common.ps1`, `FUNKCJE.md`, instrukcja) — w panelu
Zaznaczenie:
- „Odwróć zaznaczenie” (także Ctrl+Shift+I),
- „Powiększ” i „Zmniejsz” o podaną liczbę pikseli (1–250, rogi zaokrąglone;
  krawędź obrazu nie zwęża zaznaczenia),
- „Wtapianie krawędzi” (0–250 px) — miękkie przejście efektu, także w
  podglądzie i przy Del; kadrowanie i maska ochronna zostają z ostrą krawędzią.
- Widok „Maska” to teraz niebieskie półprzezroczyste krycie (wcześniej szraf),
  przy wtapianiu zanikające ku brzegom. Dymki przy „Powiększ”, „Zmniejsz” i
  „Wtapianie krawędzi”.

**Kolor pod kursorem** (`fMain.pas`, `frmShortcutsDlg.pas`, `i18n/*.tsv`,
`uI18n.pas`, `tools/i18n_common.ps1`, instrukcja) — przytrzymany klawisz I
pokazuje przy kursorze dymek z RGB i HEX piksela obrazu (dla wymazanych
miejsc także A). Po puszczeniu klawisza znika.

**SVG (grafika wektorowa)** (`uSVG.pas`, `frmSvgSizeDlg.pas`/`.dfm`,
`uImageIO.pas`, `uOpenImageDlg.pas`, `fMain.pas`, `frmTimelapseDlg.pas`,
`Fotografista.dpr`/`.dproj`, `i18n/*.tsv`, `uI18n.pas`,
`tools/i18n_common.ps1`, `FUNKCJE.md`)
— odczyt plików `.svg` przez Skię (ta sama `sk4d.dll` co WebP/AVIF; bez nowych
zależności). Tylko odczyt. SVG nie ma rozmiaru w pikselach, więc przy
otwieraniu pliku (Plik → Otwórz, przeciągnięcie, ostatnie pliki) pojawia się
okno „Rozmiar obrazu SVG”: szerokość i wysokość w pikselach (domyślnie dłuższy
bok 1024 px, a gdy rozmiar z `width`/`height` albo `viewBox` jest większy —
ten rozmiar; „Zachowaj proporcje” przelicza drugi wymiar) oraz tło — białe albo przezroczyste (przezroczyste idzie jak kanał
alfa PNG/WebP). Rysunek jest renderowany w docelowym rozmiarze, nie skalowany
z rastra. Rozmiar ograniczony do 16384 px i 100 Mpx (proporcje zostają).
Anuluj zostawia obecny obraz. Przegląd folderu (strzałki), wsad i Timelapse
okna nie pokazują — biorą rozmiar z pliku; Przywróć oryginał bierze ostatni
wybór. Filtr `SVG` i pozycja w „wszystkie obsługiwane”; okno Otwórz pokazuje
rozmiar z pliku i podgląd (Windows nie ma miniatury SVG). Okno „Rozmiar obrazu SVG” ma **podgląd na żywo** (do 400 px, z prawej): odświeża się po każdej zmianie rozmiaru, tła i opcji wycinania linii, także w trakcie ruchu suwaka; przezroczystość pokazana na szachownicy. Klasy CSS z bloku `<style>` (zapis z Illustratora; komentarz z napisem `<style>` nie myli już odczytu reguł) są wpisywane w elementy przed renderem, bo Skia ich nie stosuje i obraz wychodził czarny. Bardzo długie ścieżki (wektoryzowane zdjęcia, ścieżki po ponad 100 KB) czyta własny kod programu, w czasie liniowym, zamiast parsera Skii, który dla nich pracuje w czasie kwadratowym (plik 5,7 MB: z ok. 30 s do ułamka sekundy); rysuje je nadal Skia, w tej samej kolejności co reszta pliku. Pliki z gradientami, maskami, obrysem długich ścieżek itp. idą starą drogą. Pozostałe duże pliki wczytują się szybciej: rozmiar naturalny z samego znacznika `<svg>` bez parsowania całego pliku, a ostatnie trzy sparsowane drzewa są pamiętane (informacje, miniatura i obraz nie parsują pliku od nowa).
- Plik jest czyszczony przed parsowaniem: BOM, odstęp przed `<?xml` i tekst
  po ostatnim `</svg>` (na takich śmieciach parser Skii odmawia pracy). SVG
  z szerokością w procentach i bez wysokości bierze rozmiar z `viewBox`.
- **Usuń cienkie ciemne linie** (np. czarne kreski między kolorami
  w ilustracjach do Risografii): obrysy `stroke` i wypełnione kształty, o ile
  są ciemne (żaden kanał RGB powyżej 55; granat 8,32,63 to jeszcze kolor)
  i cienkie. Obrysy w kolorze i `url(...)` zostają. Render na przezroczystym
  tle bez ciemnych elementów i drugi z oryginału; miejsca usuniętych elementów
  wykrywane z różnicy koloru obu renderów. Cienkie = do ok. 2R px grubości,
  gdzie R to połowa suwaka **Linie do grubości (px)** (2–40, domyślnie 1,6%
  dłuższego boku); grubsze ciemne plamy (dach, cienie) zostają z oryginału
  (otwarcie morfologiczne, bez małych skupisk poniżej 100·R² pikseli, o ile nie
  są wyraźnie grube). Pod cienką linią zostaje kolor z renderu bez linii;
  z sąsiednich plam (rozchodzenie warstwami o 1 px, kolejka w czasie liniowym)
  wypełniane są tylko miejsca, gdzie pod linią nie ma nic.
- **Usuń też ciemne powierzchnie**: znikają także grube ciemne wypełnione
  kształty, a zostają grube obrysy. Pole nie zaznacza się samo. Na rysunkach
  nakładanych niestarannie mogą zostać czarne resztki albo odsłonić się to, co
  autor zakrył.
  Krycie takiego piksela zostaje z oryginału, więc zewnętrzny kontur jest
  wygładzony, a tło się nie rozlewa.
  Białe tło nakładane na końcu.
- Informacje o obrazie dla plików czytanych własnym czytnikiem (SVG, TGA,
  retro, IFF — GDI+ ich nie otwiera) pokazują wymiary i liczbę kolorów
  zamiast komunikatu „Nie można otworzyć pliku do odczytu metadanych”
  (`frmFileInfoDlg.pas`).
Nowe klucze 1414–1419 w 9 językach.

**Wsad i Timelapse: TGA, formaty retro, SVG** (`fMain.pas`,
`frmTimelapseDlg.pas`)
— przetwarzanie wsadowe i Timelapse przyjmują też `.tga`, `.scr`, `.koa`,
`.pi1`, `.neo` i `.svg`. We wsadzie te formaty zapisują się jako PNG
(ostre piksele retro, przezroczystość SVG), nie jako JPEG.

**TGA (Targa)** (`uTGA.pas`, `uImageIO.pas`, `uOpenImageDlg.pas`)
— odczyt plików `.tga`: 8/15/16/24/32 bity, dane bez kompresji i RLE, mapa
kolorów, oba kierunki osi (dolny/górny, lewy/prawy początek). Tylko odczyt;
filtr `TGA` i pozycja w „wszystkie obsługiwane”. Okno otwierania pokazuje
podgląd i wymiary (Windows nie zna TGA). Bez nowych kluczy tłumaczeń.

**Formaty retro: ZX Spectrum, C64 Koala, Atari ST Degas i NEOchrome**
(`uRetro.pas`, `uImageIO.pas`, `uOpenImageDlg.pas`)
— odczyt ekranów ZX Spectrum (`.scr`, 256×192), obrazów C64 Koala (`.koa`,
320×200), Atari ST Degas (`.pi1`) i NEOchrome (`.neo`, 320×200). Tylko odczyt,
bez skalowania — rozdzielczość ekranu źródłowego. Filtr `Retro` zastępuje
`IFF ILBM` (liczba pozycji filtra nie rośnie) i pokazuje w opisie obsługiwane
rozszerzenia. `.scr` jest także w liście „wszystkie obsługiwane” — prawdziwy
wygaszacz Windows odrzuca kontrola rozmiaru (ekran ZX ma dokładnie 6912 B),
z osobnym komunikatem. Okno otwierania pokazuje podgląd obrazu retro (Windows
nie ma dla tych formatów miniatury powłoki). Paleta Atari: Degas rozpoznaje
wariant ST i STe, NEOchrome ma zawsze paletę 9-bitową. Nowy klucz tłumaczenia:
komunikat o wygaszaczu.

**Korektor → Redukcja szumu** (`frmDenoiseDlg.pas`/`.dfm`, `fMain.pas`,
`fMain.dfm`, `uMacros.pas`, `Fotografista.dpr`/`.dproj`, `i18n/*.tsv`,
`uI18n.pas`, `instrukcja/skrocona-instrukcja.html`, `instrukcja.res`)
— osobno szum jasności i szum kolorów, bo zdjęcia nocne i stare zdjęcia
z telefonu mają różny szum. Jasność: non-local means (szybka wersja z sumami
okien) — piksel uśredniany z pikselami o podobnym otoczeniu, faktura
i krawędzie zostają; kolory: filtr prowadzony (guided filter) Cb/Cr
z jasnością jako przewodnikiem, większy promień — plamki znikają, kolor nie
wylewa się poza krawędzie, a zmiana koloru jest ograniczona do poziomu szumu,
więc małe nasycone szczegóły nie blakną. Suwak Szczegóły oddaje część usuniętej
faktury. Bloki JPEG: wygładzanie tylko na granicach bloków 8×8 i tylko przy
gładkich bokach (siatka liczona od rogu zdjęcia, także w zaznaczeniu). Pole
Usuń gorące piksele: piksel odstający od wszystkich 8 sąsiadów → mediana
sąsiadów. Gotowe ustawienia Zdjęcie nocne, Stare zdjęcie z telefonu, Własne.
Dwa podglądy (cały obraz + 100%), pole „200%” pod prawym podglądem
powiększa go dwukrotnie bez wygładzania (małe, stare zdjęcia). Filtr liczony pasami
wierszy (mało pamięci w wersji 32-bitowej), jasność na liczbach całkowitych. Krok makra `DENOISE`. Klucze 1353–1362 w 9 językach.

**Otwieranie pliku przy uruchomieniu** (`fMain.pas`)
— program wczytuje plik podany przy starcie: dwuklik w Eksploratorze
(gdy Fotografista jest ustawiony jako program do danego formatu), „Otwórz
za pomocą”, przeciągnięcie pliku na ikonę programu. Wcześniej program się
uruchamiał, ale zdjęcia nie wczytywał. Plik wczytywany po pokazaniu okna,
żeby dopasowanie powiększenia liczyło się na prawdziwym rozmiarze okna.

**Własne okno wyboru koloru z próbnikiem** (`uColorPicker.pas`, `uPrefs.pas`,
11 okien z wyborem koloru, `i18n/*.tsv`, `uI18n.pas`)
— zastępuje systemowe okno Kolor, które miało małą czcionkę Windows
i nie reagowało na 12 pt ani na motyw. Układ zwarty, wzorem PhotoImpact:
kwadrat nasycenie/jasność z paskiem odcienia, siatka 48 kolorów z ramką
wybranego, podgląd Nowy | Poprzedni (klik w Poprzedni wraca do koloru sprzed
otwarcia), pola Czerwony/Zielony/Niebieski i Odcień/Saturacja/Jasność
(strzałki i kółko myszy), HEX. Próbnik: okno koloru się chowa, kolor pobiera
się kliknięciem z dowolnego miejsca na ekranie (podgląd efektu, zdjęcie),
Esc anuluje. Pasek Ostatnio użyte (12 kolorów) wspólny dla wszystkich okien,
zapamiętywany w ustawieniach. Kolory niestandardowe: wiersz 12 pól pod siatką,
jak w systemowym oknie koloru Windows: kliknięcie pola wskazuje miejsce
(ramka; pole z kolorem ustawia go jako bieżący), przycisk „Dodaj do kolorów
niestandardowych” zapisuje bieżący kolor do wskazanego pola, zastępując stary,
a ramka przechodzi na następne pole (po ostatnim na pierwsze); po otwarciu
ramka na pierwszym pustym polu. Zapamiętywane w ustawieniach (`CustomColors`,
z pustymi polami), wspólne dla wszystkich okien.
Podpięte w oknach: Tło Amiga, Dwukolor,
Risografia, Kolorowanie, Paleta farb, Sitodruk, Tworzenie nadruku,
Filtr połówkowy, Interfejs, Znak wodny, panel Retusz. Klucze 1349–1352
i 1366–1367 w 9 językach.

**Korektor → Filtr połówkowy** (`frmGradFilterDlg.pas`/`.dfm`, `fMain.pas`,
`fMain.dfm`, `uMacros.pas`, `i18n/*.tsv`, `uI18n.pas`,
`instrukcja/skrocona-instrukcja.html`, `instrukcja.res`)
— wzorem filtra z PhotoImpact: przyciemnia albo zabarwia część zdjęcia
z łagodnym przejściem (filtr mnożący, biel = brak zmian). Suwaki Siła efektu,
Miękkość przejścia i Kierunek (0–359°); linię przejścia (biała z czarną
obwódką, widoczna na każdym tle) przesuwa się myszą na podglądzie. Kolor
u góry i u dołu, każdy z polem „Bez koloru”. Gotowe
ustawienia z kolorami PhotoImpact: Sepia #A9853C, Zielony #8AFF50,
Niebieski #0000FF oraz Własne. Pole „Pokaż czystą biel i czerń”. Krok makra
`GRADFILTER`. Klucze 1338–1348 w 9 językach; opis w skróconej instrukcji
(rozdział o korekcji, tabela menu, lista okien z czystą bielą i czernią).

**Klawisz Z: panel Zaznaczenie** (`fMain.pas`, `frmShortcutsDlg.pas`)
— pokazuje i chowa panel, tak jak W wyrzutnię i R panel Retusz; chowanie
działa jak zamknięcie panelu krzyżykiem. Dopisany w oknie Skróty klawiszowe.
W menu Narzędzia przy Zaznaczenie... widać teraz „Z”, a przy Retusz... „R”
(`fMain.dfm`), tak jak „W” przy wyrzutni.

**Pomoc → Skrócona instrukcja w 9 językach** (`instrukcja/skrocona-instrukcja.html`,
`instrukcja.rc`/`.res`, `fMain.pas`, `fMain.dfm`, `i18n/*.tsv`, `uI18n.pas`)
— instrukcja jako jedna strona HTML z przełącznikiem języków (PL, EN, CS,
FR, DE, IT, ES, PT, AF) w prawym górnym rogu; wydruk obejmuje tylko wybrany
język. Strona jest osadzona w EXE (zasób `INSTRUKCJA_HTML`); pozycja menu
zapisuje ją do `%TEMP%\Fotografista` i otwiera w przeglądarce w języku
programu. Nazwy poleceń w każdym języku wzięte z katalogów. W instrukcji
nowe akapity o oknie Otwórz (informacje o pliku, ładowanie częściowe)
i o samej instrukcji, menu Pomoc w nowej kolejności. Po każdej zmianie
strony: `brcc32 instrukcja.rc`. Klucze 1336, 1337. Punkty spisu treści
prowadzą do rozdziałów, adres strony i e-mail pomocy są klikalne (linki
bez podkreślenia); lista języków pogrubiona, z odstępem od prawej krawędzi.
Na ekranie większe litery (13 pt zamiast 10,5 pt) i proporcjonalnie szersza
kolumna tekstu; wydruk bez zmian.
W tabeli skrótów i w rozdziale o zaznaczeniu dopisany klawisz Z, w tabeli
także przesuwanie obrazu środkowym przyciskiem myszy.

**Okno Otwórz: informacje o pliku i ładowanie częściowe** (`uOpenImageDlg.pas`,
`openimage.rc`/`.res`, `frmPartialLoadDlg.pas`, `frmPartialLoadDlg.dfm`,
`fMain.pas`, `Fotografista.dpr`, `i18n/*.tsv`, `uI18n.pas`) — na wzór
Photo Impact. Plik > Otwórz pokazuje zawsze stare okno plików (szablon
z zasobu wymusza je przy każdym motywie), pod listą ramkę „Informacje
o pliku”: głębia kolorów, wymiary i rozmiar pliku, format, rozdzielczość,
data, z miniaturą z powłoki Windows. Dane z nagłówka przez WIC, bez
dekodowania pikseli; IFF ILBM z chunków BMHD/CAMG. Pole „Ładowanie
częściowe” otwiera po wczytaniu okno wyboru obszaru: siatka 1–16 × 1–16
(kliknięcie wybiera pole, przeciągnięcie prostokąt z pól) albo ramka
rysowana, przesuwana i rozciągana myszą; wymiary i rozmiar w pamięci
całego obrazu i obszaru. Fragment jak obraz ze schowka: bez ścieżki,
niezapisany, na pasku tytułu nazwa z dopiskiem „(fragment)”, Zapisz jako
otwiera się w folderze oryginału. Plik jest dekodowany w całości — wybór
kadru, nie oszczędność pamięci. Klucze 1325–1335. Inne okna wyboru pliku
bez zmian.

**Balans bieli: obszary neutralne** (`frmWBDlg.pas`, `frmWBDlg.dfm`,
`uPrefs.pas`, `i18n/*.tsv`, `uI18n.pas`) — pole „Pokaż obszary neutralne”
(klucz 1324) nad przyciskami. Włączone: na podglądzie na zielono piksele
dobre do kliknięcia pipetą (najjaśniejsze 20% obrazu jak w Automatycznym,
różnica kanałów do 16, żaden kanał ponad 253); na fioletowo przepalone
(wszystkie kanały ≥ 254), w których pipeta nic nie zmienia. Próg 16 dobrany
na benchmark.png: przy 32 zielone było też jasne drewno; biel z wyraźnym
zafarbem odpada przy nim tak samo. Maska liczona raz z oryginału przy
otwarciu okna, suwaki jej nie zmieniają; lupa ma te same znaczniki, liczone
na jej pikselach w pełnej rozdzielczości. Stan w `Prefs.ShowWBNeutral`
(INI, `[Colour] ShowWBNeutral`), domyślnie wyłączony. Oba nowe pola
(obszary neutralne i czysta biel i czerń) opisane w skróconej instrukcji
(`instrukcja/skrocona-instrukcja.html`, rozdział 3); PDF instrukcji do
przebudowy przy jej najbliższym wydaniu.

**Podgląd czystej bieli i czerni** (`uPreviewFit.pas`, `uPrefs.pas`,
`frmLevelsDlg`, `frmBrightnessDlg`, `frmContrastDlg`, `frmGammaDlg`,
`frmHDR1Dlg`, `frmUsunMgleDlg` — `.pas` i `.dfm`, `i18n/*.tsv`,
`uI18n.pas`) — w Poziomach, Jasności, Kontraście, Gammie, Soczystości
i Usuń mgłę pole „Pokaż czystą biel i czerń” (klucz 1323) nad przyciskami.
Emergo bez pola: jego tabela jasności kończy się na 254, więc niczego nie
przepala (światła spłaszcza do 252–254, ale lekko kolorowe nie są czystą
bielą — sprawdzone na benchmark.png).
Włączone: w podglądzie piksele o R = G = B = 255 na czerwono, o R = G = B = 0
na niebiesko. Znaczniki rysowane na kopii podglądu (`ClipMarkedPreview`),
wynik efektu bez zmian. Stan wspólny dla czterech okien, zapamiętany
w `Prefs.ShowClipping` (INI, `[Colour] ShowClipping`), domyślnie wyłączony.

**Risografia** (w wersji roboczej „Duplikator cyfrowy”; `uDuplicator.pas`,
`frmDuplicatorDlg.pas`, `frmDuplicatorDlg.dfm` — nowe, `fMain.pas`, `fMain.dfm`, `uMacros.pas`,
`Fotografista.dpr`, `Fotografista.dproj`, `i18n/*.tsv`, `uI18n.pas`,
`tools/i18n_common.ps1`) — nowa pozycja w menu Druk: symulator wydruku
z risografu (duplikatora cyfrowego), osobny kod (Sitodruk wielobarwny i Paleta
farb bez zmian). Działa także bez otwartego obrazu: otwiera się
z zapamiętanymi przebiegami (arkusz ma wymiary pierwszego z ich plików, a gdy
żadnego nie ma, program pyta o plik), oryginały przebiegów biorą się tylko
z plików („bieżący wygląd” i rozdział na farby wyłączone), a odbitka
otwiera się jako nowy, niezapisany obraz. Okno jak
panel operatora maszyny, w trzech kolumnach: przejścia (1–4, kolejność
zmieniana, miniatura oryginału w szarości), arkusz (wynik, podgląd 100%
z przesuwaniem lewym albo środkowym przyciskiem myszy, numer egzemplarza, kolor papieru, format A6–A3) i ustawienia
aktywnego przejścia. Oryginałem bębna jest bieżący obraz albo plik z dysku,
widziany w szarości jak na szybie skanera. Ustawienia (przebiegi, pliki,
papier, format) zapamiętane przy każdym zamknięciu okna, także po ponownym
uruchomieniu programu (`uPrefs.pas`); plik, którego już nie ma, wraca do
bieżącego wyglądu. Przyciski maszyny: tryb Kreska/Zdjęcie/Duo/Ołówek, poziom
skanowania 1–5 (Auto w Kresce), raster 53/106 lpi (liczony w 600 dpi
i uśredniany do piksela, rozstaw kropek dopasowany do całych pikseli — bez
szumu i bez rombów mory na małych obrazach; każda próbka kropki ma własny
próg według odległości od środka — przejścia tonalne bez pasów, a krycie
równe tonowi, bez skoku w miejscu, gdzie kropki się stykają; czysta biel
bez farby i pełna plama bez mikrodziurek), oszczędzanie farby, skala
50–200%, bęben (karta 20 farb), gęstość 1–5, położenie druku (pion ±15 mm,
poziom ±10 mm). Wygląd odbitki bez dodatkowych pokręteł: ziarno maszyny
600 dpi w odcieniach, płaskie pola, rzadkie drobinki braków farby w pełnych
polach, równe krycie (bez plam nierównego krycia — na gładkich przejściach
dawały „pęcherze”), lekko rozlana krawędź, mały rozjazd inny w każdym egzemplarzu, farby
półprzezroczyste (mnożenie na papierze). Krok makra `DUPLICATOR`. Raster
liczony bez dzielenia w pętli próbek, pole rozjazdu z tablic kolumn
i wierszy, wiersze obrazu liczone równolegle na wszystkich rdzeniach
(`TParallel.For`; losowanie drobinek i pól rozjazdu w jednym wątku) —
szybciej, wynik ten sam.
Klucze 1271–1317. Prototyp i ustalenia:
`tools/tmp/duplikator/`, `ZADANIA.md`.

**Risografia: przygotowanie plików do druku** (`uInkSeparation.pas` —
nowy, `frmDuplicatorDlg.pas`, `frmDuplicatorDlg.dfm`, `uDuplicator.pas`,
`fMain.pas`) — sekcja nad przebiegami z przyciskiem „Rozdziel na farby…”:
bieżący obraz dzielony na szare oryginały dla farb z bębnów przebiegów
(bichromia, trichromia, cztery farby). Dla każdego koloru liczone jest krycie
farb, które nałożone na papierze dają ten kolor — ten sam model farb
półprzezroczystych co w Risografii, czarna ma pierwszeństwo przed
kolorowymi. Pliki PNG `<obraz>_<nr>_<farba>.png` do wybranego folderu
(domyślnie folder obrazu); każdy przebieg dostaje swój plik jako oryginał.
Obok przycisku miniatura rozdzielanego obrazu (obraz z głównego okna), a
miniatury przebiegów pokazują oryginał wydrukowany farbą bębna na wybranym
papierze, nie w szarości — od razu widać, który plik jest dla której farby.
Klucze 1318, 1319, 1322. Prototyp: `tools/tmp/duplikator/podzial_na_farby.py`.

**Del wymazuje zawartość zaznaczenia** (`fMain.pas` — `EraseSelectionPixels`,
`frmShortcutsDlg.pas`, `i18n/*.tsv`, `instrukcja/skrocona-instrukcja.html`;
klucz 1374 „Wymaż zaznaczenie”)
- Del robi obszar zaznaczenia przezroczystym (jak Gumka, jedno Cofnij),
  dla każdego zaznaczenia: prostokąt, różdżka, lasso. Wcześniej Del usuwał
  sam obrys — to nadal robi prawy przycisk myszy. Obrys po Del zostaje.

**Informacje o pliku: wiersz Ścieżka** (`frmFileInfoDlg.pas`, `fMain.pas`,
`i18n/*.tsv`, `instrukcja/skrocona-instrukcja.html`)
- Pod nazwą pliku pełna ścieżka z nazwą pliku — do otwarcia zdjęcia
  otwartego z listy ostatnich w innym programie; tekst da się zaznaczyć
  i skopiować. Fragment wczytany częściowo: ścieżka oryginału z dopiskiem
  „(fragment)”; obraz wklejony ze schowka: „Schowek”. Klucz 1373.
- Błąd: dla fragmentu i obrazu ze schowka okno pokazywało pustą nazwę
  i format, „0.00 MB” i komunikat, że pliku nie da się otworzyć. Teraz
  fragment ma nazwę, format, rozmiar i EXIF oryginału, a szerokość i wysokość
  fragmentu; obraz ze schowka — tylko wymiary i liczbę kolorów.

**Korekcja wybranych barw** (`frmSelectiveColourDlg.pas`/`.dfm`, `fMain.pas`,
`fMain.dfm`, `uMacros.pas`, `Fotografista.dpr`, `Fotografista.dproj`,
`i18n/*.tsv`, `uI18n.pas`, `tools/i18n_common.ps1`,
`instrukcja/skrocona-instrukcja.html`, `instrukcja.res`)
- Korektor → Korekcja wybranych barw…: odcień (±30°), nasycenie i jasność
  osobno dla 8 zakresów barw (czerwienie, pomarańcze, żółcie, zielenie,
  turkusy, błękity, fiolety, purpury), jak HSL w innych programach.
- Kliknięcie w podgląd wybiera zakres barwy pod kursorem. Każdy zakres
  pamięta swoje ustawienia, OK nakłada wszystkie naraz; „Wyzeruj zakres”.
- Zakresy płynnie zachodzą na siebie (bez pasów na przejściach), szarości,
  biel i czerń bez zmian. O sile korekty decyduje lekko rozmyta kopia
  obrazu, więc korekta nie wydobywa szumu (zdjęcia ze starych telefonów). Działa w zaznaczeniu i z maską, krok makra
  SELCOLOUR (24 liczby). Klucze 1394–1410 w 9 językach.

### Changed

**Błąd: nieudany zapis niszczył istniejący plik** (`uImageIO.pas`,
`fMain.pas`) — kodery pisały wprost na plik docelowy, więc brak miejsca albo
zerwane połączenie zostawiały go uciętym. Teraz zapis idzie do pliku
tymczasowego obok i dopiero gotowy zastępuje stary.

**Błąd: metadane ginęły po cichu** — nieudane dopisanie EXIF, GPS, DPI albo
profilu było połykane. Teraz jest komunikat, a stary plik zostaje.

**Błąd: nieprzeliczone kolory zapisywane z etykietą sRGB** — przy wyłączonych
profilach ICC (albo nieudanej konwersji) plik dostaje profil RGB oryginału.

**Błąd: uszkodzony znacznik obrotu EXIF mógł wywołać Access Violation.**

**Błąd: eksport PDF i porównania nadpisywał plik bez pytania** (`fMain.pas`,
`uImageIO.pas`) — okna zapisu pytają teraz o zastąpienie, a PDF, jak zdjęcia,
powstaje w pliku tymczasowym i dopiero gotowy zastępuje stary.

**Błąd: duży TIFF w wersji 32-bitowej tracił po cichu EXIF** (`uImageIO.pas`)
— czytane są tylko katalogi metadanych, nie cały plik.

- Poprawka: pytania o zapis, nadpisanie i usunięcie miały angielskie
  przyciski Yes, No i Cancel w każdym języku (`fMain.pas`,
  `frmBatchDlg.pas`, `frmDuplicatorDlg.pas`, `frmTimelapseDlg.pas`).
- Okno „Rozmiar obrazu SVG”: liczba ponad granicę (100 milionów pikseli, bok
  do 16384) zmienia się po wyjściu z pola na tę, która naprawdę powstanie;
  granica opisana w instrukcji (`frmSvgSizeDlg.pas`,
  `instrukcja/skrocona-instrukcja.html`).
- Poprawka: powiększenie dużego obrazu dawało „Out of system resources” i pusty
  ekran (12198 × 8197 przy 200%). Bufor rysowania ma teraz rozmiar widocznej
  części, nie całego powiększonego obrazu (`fMain.pas`).
- Poprawka: po powiększeniu dużego obrazu pomniejszanie zatrzymywało się na
  25%; teraz wraca do widoku całego obrazu w oknie (`fMain.pas`).
- Poprawka: nieudany zapis listy makr mógł skasować wszystkie makra — zapis
  idzie przez plik tymczasowy (`uMacros.pas`).
- Poprawka: uszkodzony plik IFF ILBM mógł zawiesić program albo wywołać Access
  Violation (`uILBM.pas`).
- Poprawka: uszkodzona liczba presetów duotonu w `fotografista.ini` nie
  pozwalała uruchomić programu (`uPrefs.pas`).
- Poprawka: skalowanie we wsadzie potrafiło dać dłuższy bok o 1 piksel krótszy
  od zadanego (`fMain.pas`).
- Poprawka: różdżka, pipeta, wiaderko i pobranie koloru do zamiany brały przy
  powiększeniu sąsiedni piksel po kliknięciu w prawą lub dolną połowę piksela
  (`fMain.pas`).
- Poprawka: brak pamięci przy lassie zostawiał niezwolnioną bitmapę i pustą
  maskę zaznaczenia (`uSelection.pas`).

- Poprawka: zaznaczenie prostokątne o wymiarach W × H obejmowało o jeden
  piksel więcej w każdą stronę — „Ustaw wymiary zaznaczenia” 300 × 200 i
  „Przytnij do zaznaczenia” dawały obraz 301 × 201 (`uSelection.pas`).

**Informacje o obrazie: podsumowanie na górze, profil ICC osobno**
(`frmFileInfoDlg.pas`)
- Rozmiar pliku przeniesiony do sekcji Plik, liczba kolorów i stan profilu
  do sekcji Obraz. Usunięte dwie linie podsumowania pod listą EXIF (nazwa,
  rozmiar, liczba kolorów, aparat) — aparat zostaje tylko przy 0x0110.
- Profil ICC (0x8773) ma własną sekcję „ICC profile” zamiast kończyć listę
  EXIF po pustej linii.
- Liczba kolorów z separatorem tysięcy (74 731 zamiast 74.731), żeby nie
  wyglądała jak ułamek dziesiętny.
- Pusty `User comment` (0x9286) zgłaszany przez GDI+ przy braku EXIF nie jest
  już pokazywany ani liczony.
- Puste wartości (np. `Copyright holder` z samych spacji) też nie są pokazywane
  ani liczone; teksty EXIF bez dopchanych spacji z prawej.
- `File source` (0xA300) i `Scene type` (0xA301) pokazują opis kodu
  (aparat cyfrowy, zdjęcie wykonane bezpośrednio), a `Maker note` (0x927C)
  i `Print image matching` (0xC4A5) — rozmiar zamiast zrzutu bajtów.
- Czas naświetlania jako ułamek (0.0005 s → 1/2000 s), korekta ekspozycji
  z jednostką EV; `Subject area` (0x9214) jako współrzędne i wymiary
  (x, y, średnica albo x, y, szerokość × wysokość).
- Znaczniki miniatury (0x5012–0x503B) w osobnej sekcji „Thumbnail”: dane JPEG
  z wymiarami i rozmiarem („JPEG, 160×120, 5205 bytes”), a położenie i długość
  miniatury (0x0201/0x0202) bez osobnych wierszy; miniatura nie wchodzi
  do licznika EXIF.

**Balans bieli: czerwone przepalenia, kolor w etykiecie pola**
(`frmWBDlg.pas`/`.dfm`, `frmBrightnessDlg.dfm`, `frmContrastDlg.dfm`,
`frmGammaDlg.dfm`, `frmLevelsDlg.dfm`, `frmHDR1Dlg.dfm`,
`frmUsunMgleDlg.dfm`, `frmGradFilterDlg.dfm`, `i18n/*.tsv`, `uI18n.pas`)
— przepalone piksele podglądu są teraz czerwone, jak czysta biel w oknach
tonalnych (wcześniej magenta; czysta czerń dalej niebieska). Pole wyboru
nosi teraz nazwę „Pokaż obszary neutralne (zieleń)” — kolor w nawiasie
zastępuje osobną linię legendy, której nie ma. W pozostałych siedmiu oknach
dymek przy polu „Pokaż czystą biel i czerń” objaśnia, że czerwony oznacza
przepalone światła, a niebieski czystą czerń. Klucz 1412; 1411 usunięty,
1298 rekordów.

**Mieszanie efektów: nowe efekty i tryby** (`frmBlendDlg.pas`, `i18n/*.tsv`,
`uI18n.pas`, `tools/i18n_common.ps1`)
- Efekty A i B: dodane Detekcja krawędzi, Wytłaczanie i Rozmycie (stałe
  ustawienia, jak domyślne w ich oknach). Wnoszą rysunek, a nie tylko kolor:
  krawędzie z Mnożeniem dają kreskę na zdjęciu, wytłaczanie z Nakładką
  płaskorzeźbę.
- Tryby: dodane Kolor (barwy z B, jasność z A), Jasność (odwrotnie)
  i Światło łagodne (delikatniejsza Nakładka). Klucze 1391–1393 w 9 językach.

**Brakujący plik na liście ostatnio otwieranych** (`fMain.pas`, `i18n/*.tsv`,
`uI18n.pas`, `tools/i18n_common.ps1`)
— gdy brak całego dysku (odłączony dysk zewnętrzny, niedostępny udział
sieciowy): komunikat „Dysk E:\ jest niedostępny. Podłącz go i spróbuj
ponownie.”, wpis zostaje. Gdy dysk jest, a pliku nie ma: pytanie, czy usunąć
wpis z listy (Tak/Nie, domyślnie Tak). Wcześniej tylko ostrzeżenie, a martwy
wpis zostawał na zawsze. Oba okna mają tytuł „Fotografista” zamiast
angielskiego „Warning” i przetłumaczone przyciski. Klucze 1375–1376
w 9 językach.

**Podpowiedzi menu na pasku stanu** (`fMain.dfm`, `frmLauncherDlg.dfm`,
`i18n/*.tsv`, `uI18n.pas`)
— błędna treść: Wklej mówiło o „nowej warstwie” (program nie ma warstw,
9 języków), Jakość zapisu wymieniała JPEG 2000 zamiast WebP (9 języków),
po polsku Histogram pokazywał „Pokaż historię”, Makieta podpowiedź
Sztucznego bokeh, Strona programu „dokumentację online”. Literówki
w polskich podpowiedziach (Cofnij, Eksportuj PDF, Szarość, Czarno-biały,
Sitodruk, Wir, Termiczny, Skróty klawiszowe), palety retrokomputerów
z dopiskiem „z roztrząsaniem” jak w pozostałych językach, niemiecka
podpowiedź Strony programu bez kropki na końcu.
- Nowe podpowiedzi tam, gdzie ich brakowało albo powtarzały nazwę pozycji:
  Płynne skalowanie podglądu, Blask, Raster CMYK, Tworzenie nadruku (dotąd
  etykieta pola z okna efektu), Zaznaczenie, Retusz, Timelapse, Obraz
  z kostek do gry, Stereogram, Usuń tło, Usuń czerwone oczy, Znak wodny,
  Porównaj dwa obrazy, Tło Amiga. Klucze 1377–1390 w 9 językach.

**Wersja 1.8.0** (`Fotografista.dproj`, `AboutBoxUnit.pas`, `tools/build_msix.cmd`,
`tools/setup_win32.iss`, `tools/setup_win64.iss`,
`packaging/x64/AppxManifest.xml` poza gitem) — numer ustawiony w projekcie,
oknie O programie, paczce do sklepu i obu instalatorach.

**Błąd: zapis gubił gęstość (DPI) pliku** (`uImageIO.pas`)
- Program nie czytał DPI, a zapisany plik miał to, co wpisała biblioteka:
  JPEG z `TJPEGImage` — brak jednostki, JPEG z EXIF i TIFF — 96, PNG
  i WebP — nic. Skan 300 dpi po poprawce wstawiony do Worda wychodził kilka
  razy za duży, a drukarnia mogła zgłosić „za niską rozdzielczość”.
- Teraz zapis bierze DPI z pliku źródłowego (ten sam co dla EXIF: otwarty
  plik, w przetwarzaniu wsadowym plik wejściowy, w Risografii przy
  rozdzieleniu na farby — otwarte zdjęcie, `frmDuplicatorDlg.pas`), niezależnie
  od opcji „Zachowaj informacje o zdjęciu” — to nie dane osobiste. Pliki
  farb idą do druku, więc mają DPI zdjęcia (uwaga BigPickle; wcześniej zawsze
  96). Bez źródła (schowek, fragment, porównanie) albo bez DPI w pliku:
  96, jak przyjmuje Windows. Po zmianie wymiarów DPI zostaje, zmienia się
  rozmiar na papierze.
- Odczyt `ReadSourceDpi`: JPEG, PNG, BMP, TIFF przez GDI+
  (`GetHorizontalResolution`, jak w Informacjach o pliku); HEIC, AVIF i WebP
  ze znaczników EXIF 0x011A/0x0128 (`ExifResolution`).
- JPEG z blokiem EXIF (opcja „Zachowaj informacje o zdjęciu” i EXIF
  w źródle) ma DPI także w EXIF, z tą samą wartością co w JFIF. JPEG bez
  EXIF — tylko JFIF: doklejenie znaczników zawsze przełączyłoby każdy zapis
  JPEG z `TJPEGImage` na koder GDI+.
- Zapis po zakodowaniu pliku, jak profil sRGB: JPEG — gęstość w nagłówku
  JFIF (`SetJpegDpi`, brak JFIF — wstawiany za SOI), PNG — chunk `pHYs`
  (`SetPngDpi`, istniejący nadpisywany), BMP — pola w nagłówku
  (`SetBmpDpi`); TIFF — `TGPBitmap.SetResolution` przed zapisem; WebP —
  znaczniki rozdzielczości w bloku EXIF (`DpiExifItems`), więc WebP dostaje
  teraz blok EXIF zawsze. GIF bez DPI (format go nie ma).
- Bajty JFIF, `pHYs` i BMP sprawdzone poza programem (PIL i GDI+ czytają
  wpisane DPI): `tools/tmp/dpi/bajty.py`.

**Błąd: zdjęcie AVIF traciło EXIF przy zapisie** (`uImageIO.pas`)
- Przenoszenie EXIF (`ReadExifForCopy`) obsługiwało HEIC i WebP, ale nie
  AVIF: zdjęcie AVIF zapisane jako JPEG, TIFF albo WebP traciło datę,
  aparat i GPS mimo opcji „Zachowaj informacje o zdjęciu”. AVIF ma ten sam
  kontener co HEIC, więc blok EXIF czyta ta sama `HeicExifTiff`.

**Błąd: PNG gubił EXIF przy zapisie i nie przekazywał go dalej** (`uImageIO.pas`)
- „Zachowaj informacje o zdjęciu” obejmowało tylko JPEG, TIFF i WebP: JPEG
  zapisany jako PNG tracił datę, aparat i GPS, a EXIF z PNG (chunk `eXIf`)
  nie przechodził do innych formatów. GDI+ nie zapisuje ani nie czyta `eXIf`,
  więc blok TIFF obsługują własne `PngExifTiff` (odczyt) i `AddExifToPNG`
  (zapis przed pierwszym IDAT, stary `eXIf` usuwany).
- Informacje o pliku pokazują EXIF z PNG; PNG bez `eXIf` idzie zwykłą drogą
  GDI+ (profil ICC i gamma zostają w oknie).

**Błąd: TIFF gubił datę zdjęcia i GPS przy każdym zapisie** (`uImageIO.pas`,
`frmFileInfoDlg.pas`)
- Audyt metadanych (`tools/tmp/audyt_metadane/`, pliki źródłowe ze wszystkim,
  co dany format przechowuje, tabela z bajtów pliku): GDI+ czyta z pliku TIFF
  tylko katalog główny (IFD0), bez podkatalogów EXIF (0x8769) i GPS (0x8825).
  TIFF z Lightrooma, skanera albo zapisany przez sam program tracił więc datę
  zdjęcia, ekspozycję i GPS po otwarciu i zapisie w dowolnym formacie.
- Nowa `TiffExifTiff`: mały blok TIFF z IFD0 (bez danych obrazu, ICC, XMP,
  IPTC), IFD EXIF i IFD GPS, dalej jak HEIC/WebP/PNG przez `JpegWithExifTiff`.
  Znaczniki EXIF leżące płasko w IFD0 (tak zapisuje GDI+) idą do IFD EXIF.
  Sprawdzone odtworzeniem w Pythonie (`tiff_blok.py`) i odczytem przez GDI+.
- Informacje o pliku pokazują dla TIFF pełny EXIF z GPS.

**Błąd: GIF tracił przezroczystość** (`uImageIO.pas`, `fMain.pas`)
- Zapis GIF zawsze dawał białe tło (z ostrzeżeniem), choć format obsługuje
  przezroczystość jednym kolorem palety. Teraz `SaveBitmapAsGIF`: piksel
  z alfą < 128 przezroczysty; kolor przezroczysty to nowy wpis palety, a przy
  pełnej (256) najrzadziej używany kolor przechodzi na najbliższy.
  `SaveFormatKeepsAlpha` obejmuje GIF, więc ostrzeżenie o białym tle dla GIF
  znika; miękkie krawędzie wymazania stają się ostre (cecha formatu).
- Odczyt (`PaletteHasAlpha`, `DecodeGPBitmap`): GDI+ podaje GIF i PNG
  z paletą jako 8bppIndexed bez znacznika alfy, a przezroczystość trzyma
  w palecie. Test `IsAlphaPixelFormat` jej nie widział, więc przezroczystość
  GIF-a (i PNG z paletą) ginęła już przy otwarciu.

**Błąd: AVIF tracił przezroczystość przy otwarciu** (`uImageIO.pas` —
`ReadHeifAlphaMask`, `TryDecodeWIC`)
- AVIF otwiera kodek Windows (Skia go odrzuca), a ten oddaje obraz bez alfy
  (Bgr32): przezroczyste tło wychodziło czarne we wszystkich formatach
  zapisu. Alfa leży w pliku jako osobny obraz w szarościach (odwołanie
  `auxl`, własność `auxC` z typem alfy). Teraz kopia pliku w pamięci dostaje
  ten obraz jako główny (`pitm`) i ten sam kodek oddaje maskę. Mapy głębi
  i HDR z iPhone'a (też `auxl`) są pomijane. Maska innego rozmiaru albo
  nieczytelny kontener — obraz jak dotąd, bez przezroczystości. Ta sama droga
  działa dla HEIC z przezroczystością (niesprawdzone, brak pliku).

**Tryb wiersza poleceń do testów zapisu** (`uImageIO.pas` — `CmdLineSave`,
`Fotografista.dpr`)
- `Fotografista.exe /zapisz <wejście> <wyjście>`: otwiera i zapisuje plik jak
  przebieg wsadowy (profil wg Preferencji, maska przezroczystości, EXIF i DPI
  z pliku wejściowego), bez okien; kod wyjścia 0 / 1 (odczyt) / 2 (zapis),
  treść błędu w `<wyjście>.blad.txt`. Audyt metadanych
  (`tools/tmp/audyt_metadane/audyt.py`) zapisuje nim każde źródło do każdego
  formatu i czyta wynik z bajtów — bez ręcznego zapisywania.

**Data zmiany w EXIF = czas zapisu** (`uImageIO.pas`, `SetExifDateTimeNow`)
- Znacznik 0x0132 (File date/time) był kopiowany bez zmian, więc edytowany
  plik twierdził, że zmieniono go w dniu zdjęcia. Teraz dostaje czas zapisu
  (format z dwukropkami niezależnie od ustawień regionalnych), strefę czasową
  0x9010 i zerowe ułamki sekundy 0x9290. Data zdjęcia (0x9003) zostaje.

**Błąd: Informacje o pliku — tabele JPEG jako EXIF, sklejone wartości**
(`frmFileInfoDlg.pas`)
- GDI+ zwraca tabele kwantyzacji każdego JPEG-a (0x5090, 0x5091) jako
  właściwości obrazu, więc JPEG bez metadanych pokazywał „EXIF (2 properties)”
  i dwa niezrozumiałe wiersze. Teraz są pomijane w liście i w liczniku.
  Licznik nie obejmuje też profilu ICC (0x8773 leży poza EXIF, w bloku APP2);
  wiersz profilu zostaje.
- WebP, HEIC i AVIF otwiera Skia, więc GDI+ nie widział ich metadanych: okno
  pokazywało tylko rozmiar pliku i stan profilu. Teraz wymiary biorą się
  z pliku przez kodek Windows (`ReadImageSize`, WIC bez dekodowania pikseli;
  bitmapa w programie bywa zmniejszona limitem rozdzielczości lub edycją —
  jest tylko zapasem, gdy kodek nie zna formatu), DPI z `ReadSourceDpi`,
  a EXIF z bloku pliku przez mały JPEG w pamięci (`WebPExifTiff`/`HeicExifTiff`,
  `ReadExifTiffStream`).
- Wartości typu Short i Long (`FormatValue`) dopisywały się do tekstu
  z poprzedniego wiersza, bo wynik funkcji nie był zerowany: orientacja
  „iPhone 51” zamiast 1, jednostka rozdzielczości „4718592/655362” zamiast 2,
  wymiary EXIF jako rosnący ciąg liczb.
- Nazwy znaczników: GPS (0x0000–0x001F), miniatura i dane GDI+ (0x50xx),
  0x5041–0x5042 (indeks i wersja interoperacyjności), obiektyw i strefa
  czasowa z EXIF 2.3; poprawione błędne nazwy 0x0201–0x0203
  (położenie i długość miniatury, nie „JPEG lossless predictor”) oraz
  0x8830–0x8831. Nieznany znacznik pokazuje sam numer zamiast
  „0x013C (Unknown (0x013C))”. Nazwy i opisy wartości zostają po angielsku.
- Wartości (`FormatTag`): wszystkie ułamki, nie tylko pierwszy; ułamek
  całkowity jako liczba (72 zamiast 4718592/65536), reszta dziesiętnie;
  współrzędne GPS w stopniach, minutach i sekundach; czas GPS; kody jako opis
  (orientacja, program, pomiar, przestrzeń barw, balans bieli…); jednostki
  s, mm, m, px; wersje EXIF, FlashPix i interoperacyjności jako cztery znaki
  („0220”, „0100”); miniatura jednym wierszem
  („JPEG, 4740 bytes”) zamiast zrzutu bajtów; APEX z wartością dla fotografa
  („9.5565 (1/753 s)”, „2.5261 (f/2.4)”); stopnie przy kierunkach GPS;
  układ składowych jako „Y, Cb, Cr, -”.
- Lampa błyskowa (`FormatFlash`): pełny odczyt pola bitowego (błysk, tryb,
  odbicie, redukcja czerwonych oczu). Wcześniej tylko 4 kody, reszta jako
  „0x0009”, a bity 5 i 6 były opisane odwrotnie niż w specyfikacji.

**Druk: nowe nazwy efektów, Risografia v1 i v2 w jednym oknie**
(`fMain.pas`, `fMain.dfm`, `frmRisoDlg.pas`/`.dfm`, `frmRisoV3Dlg.dfm`,
`frmDuplicatorDlg.dfm`, `uMacros.pas`, `frmBenchmarkDlg.pas`, `i18n/*.tsv`,
`uI18n.pas`, `tools/i18n_common.ps1`, `instrukcja/skrocona-instrukcja.html`,
`instrukcja.res`)
- Nazwę „Risografia” nosi teraz symulator maszyny (w wersji roboczej
  „Duplikator cyfrowy”), jedyny efekt, który naprawdę odwzorowuje tę
  technikę.
- Risografia v1 i v2 → „Sitodruk wielobarwny”: obie miały to samo okno,
  ten sam raster i te same zestawy farb, różniły się tylko podziałem obrazu
  na farby. Teraz jedna pozycja menu, w oknie pole „Podział na farby:”
  „Według jasności” (dawna v1, domyślnie) albo „Według barwy” (dawna v2);
  wybór pamiętany do zamknięcia programu. Kroki makr `RISO1` i `RISO2`
  działają bez zmian; w szczegółach kroku widać podział na farby.
- Risografia v3 → „Paleta farb”: farby wybierane dowolnie, bez rastra,
  więc to nie risografia ani sitodruk. Algorytm bez zmian, krok `RISO3`.
- Menu Druk: Sitodruk, Sitodruk wielobarwny, Paleta farb, Risografia,
  Tworzenie nadruku. Podpowiedzi na pasku stanu dla każdej z trzech pozycji
  osobno (wcześniej v1–v3 miały wspólną).
- Klucze 1368–1372 nowe; usunięte 708, 750, 870, 937 i 1270 (numery
  wolne, nie wracają). Opis menu Druk w skróconej instrukcji poprawiony
  w 9 językach.
- Sitodruk wielobarwny: podgląd 100% obok podglądu całości, z ramką
  przesuwaną myszą i polem „200%” (wzór: Sitodruk). Dotąd efekt liczył się
  tylko na miniaturze 400 px, na której kropka rastra i przesunięcie warstw
  wychodziły kilka razy za duże w stosunku do zdjęcia. Fragment 100% liczony
  na pikselach zdjęcia z komórką rastra i rogiem siatki całego zdjęcia
  (`uRiso.pas`: `DoRisoV1Cell`, `DoRisoV2Cell`, `RisoCell`), z marginesem
  4 px na przesunięcie warstw — wygląda jak wynik po OK. Wynik efektu
  i kroki makr bez zmian.
- Sitodruk wielobarwny: trzeci podział na farby „Według doboru operatora”
  (EN „Operator's choice”; „Według kolorów” odrzucone — barwa i kolor
  to po polsku to samo). Kolory
  zdjęcia rozkładane na wybrane farby rachunkiem z Rozdzielania na farby
  (`uInkSeparation.pas`: nowa `PixelCoverage` — pokrycie każdej farby dla
  każdego piksela), dalej jak operator przy przygotowaniu sit: każde sito
  bez najdrobniejszych kropek (krycie poniżej 8%) i z domkniętymi cieniami
  (powyżej 92%), druk od najjaśniejszej farby do najciemniejszej, farba
  półprzezroczysta — nałożenie daje ciemne tony. Wspólna siatka 45° jak
  w dwóch pozostałych trybach, kropki kolejnych farb przesunięte o pół
  komórki: w jasnych miejscach obok siebie, w ciemnych zachodzą na siebie
  (`uRiso.pas`: `DoRisoV4`, `DoRisoV4Cell`, `cRisoV4Lo`/`Hi`,
  `cRisoV4Offs`). Odrzucone próby: osobny kąt każdej farby (rozety jak
  w druku offsetowym) i farby kryjące bez nakładania (obraz prawie w całości
  w jednej farbie). Kolory wierniejsze niż „Według barwy”; jasny
  napis na ciemnym tle (SHOT na zdjęciu właściciela, który w „Według barwy”
  znika) zostaje czytelny. Podgląd 100% jak w dwóch
  pozostałych trybach. Nowy krok makra `RISO4`, klucz 1372.

**Porównaj dwa obrazy: Zachowaj pierwotne rozmiary obrazów**
(`frmCompareDlg.pas`/`.dfm`, `fMain.pas`, `i18n/*.tsv`, `uI18n.pas`)
- Nowe pole w oknie. Dotąd oba obrazy dostawały wspólną wysokość (obok
  siebie) albo szerokość (jeden pod drugim), więc mniejszy — np. zrzut
  starego okna obok nowego — był rozciągany. Z polem oba mają tę samą skalę
  (1, chyba że większy przekracza 1080 px wysokości / 1920 px szerokości),
  obok siebie wyrównane do góry, jeden pod drugim do lewej. Wolne miejsce
  obok mniejszego obrazu jest przezroczyste (maska alfa, jak po Gumce; PNG
  zachowuje przezroczystość, JPEG zapisuje je na biało), szczelina z kreską
  zostaje. Napis pod polami mówi wtedy o limicie większego obrazu. Klucze
  1363–1365 w 9 językach.

**Pole „200%” we wszystkich oknach z podglądem 100%** (`uPreviewFit.pas`,
`frmBWDlg`, `frmCharcoalDlg`, `frmComicDlg`, `frmCrosshatchDlg`, `frmDiceDlg`,
`frmDiceImgDlg`, `frmEngravingDlg`, `frmFilmGrainDlg`, `frmGlowDlg`,
`frmHalftoneDlg`, `frmLineRasterDlg`, `frmLinocutDlg`, `frmLinocut2Dlg`,
`frmObrysDlg`, `frmOleoDlg`, `frmPixelateDlg`, `frmPoissonDlg`,
`frmRasterKrzyzowyDlg`, `frmRasterPunktowyDlg`, `frmRastrCmykDlg`,
`frmReliefDlg`, `frmScreenPrintDlg`, `frmStencilDlg`, `frmStippleDlg`,
`frmDenoiseDlg` — `.pas`/`.dfm`)
- Pod prawym podglądem (100%) pole „200%”: podgląd pokazuje ćwiartkę
  fragmentu, każdy piksel jako kwadrat 2 × 2, bez wygładzania; środek
  fragmentu zostaje przy przełączaniu. Przy małych zdjęciach podgląd 100%
  niewiele pokazywał. Wspólne procedury `PlaceZoom2Check`, `ToggleZoom2`,
  `DrawZoomBitmap` w `uPreviewFit.pas`; w Redukcji szumu pole przeniesione
  z wiersza listy gotowych ustawień pod podgląd, jak w pozostałych oknach.
- Raster krzyżowy, Raster punktowy, Obraz z kostek, Poisson i Płaskorzeźba:
  kolumna suwaków pod podglądami miała szerokość pary podglądów, więc przy
  efekcie na małym zaznaczeniu suwaki i napisy kurczyły się do kilkudziesięciu
  pikseli. Teraz szerokość = max(para podglądów, najszerszy napis, suwak
  na 25 cyfr) — `MinControlColumnW` w `uPreviewFit.pas`.

**Zwarte okna: suwaki z lewej, podgląd z prawej** (`uPreviewFit.pas`,
`frmGlitchDlg.pas`, `frmBokehDlg.pas`, `frmMakietaDlg.pas`, `frmHDR1Dlg.pas`,
`frmWBDlg.pas`, `frmLevelsDlg.pas`, `frmUsunTloDlg.pas`, `frmHSBDlg.pas`,
`frmCmykDlg.pas`, `frmAgonyDlg.pas`, `frmWaterRippleDlg.pas`)
- Glitch, Sztuczne bokeh, Makieta, Soczystość, Balans bieli, Poziomy, Usuń
  tło, Balans HSB, Błąd CMYK i Gradient Amiga (Agony) miały podgląd na
  górze, a pod nim suwaki z wartością w osobnym wierszu — Glitch zajmował
  prawie całą wysokość ekranu. Teraz suwaki stoją w kolumnie z lewej
  (etykieta nad suwakiem, wartość w tym samym wierszu co suwak, pod nimi
  pole wyboru), podgląd z prawej, jak w Risografii, Stereogramie, Tworzeniu
  nadruku i Znaku wodnym; w Balansie bieli przycisk Auto z lewej w rzędzie
  OK/Anuluj. Fale wodne miały podgląd z lewej — przełożony na prawą stronę.
  Wspólny układ: `LayoutSlidersPreviewRight` / `PlaceSliderColumn`
  w `uPreviewFit.pas`. Filtr połówkowy (nowy w tej wersji) ma ten sam układ
  od razu.

**Błąd: W i R przejmowały skróty z Ctrl** (`fMain.pas`)
- Ctrl+W (Zamknij) pokazywał wyrzutnię zamiast zamykać obraz,
  a Ctrl+Shift+R (Rozmiar zaznaczenia) przełączał panel Retusz
- W, R i Z działają teraz tylko jako sama litera, bez Ctrl i Alt, i nie
  w polu tekstowym ani na liście

**Okno Skróty klawiszowe: luźniejszy układ w dwóch kolumnach** (`frmShortcutsDlg.pas`)
- sekcje w dwóch kolumnach zamiast jednej (okno było za wysokie); podział
  w kolejności sekcji, w miejscu dającym najbardziej wyrównane kolumny
- odstępy liczone z czcionki (`CtrlGap`/`RowGap`/`SectionGap`) zamiast stałych
  w pikselach; pierwszy wiersz grupy pod pogrubionym tytułem ramki, a nie
  zawsze 16 px pod jej górą — przy 12 pt tytuł nachodził na wiersz
- rozmiar okna z `FitToContent`, przycisk Zamknij przez `FitButton`
  i `AlignButtonsRight` zamiast sztywnych `ClientWidth`/`ClientHeight`

**Przyciski: dopasowanie szerokości także w oknach z jednym przyciskiem**
(`uTitleBar.pas`)
- dotąd po tłumaczeniu i zmianie czcionki przeliczana była tylko para
  OK/Anuluj; okna z samym Zamknij (Skróty klawiszowe, Informacje o pliku)
  zostawały z szerokością z `.dfm` i dłuższy napis mógł się nie mieścić
- nowe `FitSingleButton`: przycisk tylko rośnie, przy prawej krawędzi
  w lewo; pomija okna, w których obok Zamknij są inne przyciski

**Tłumaczenia: poprawki nazw w menu** (`i18n/*.tsv`, `uI18n.pas`,
`frmComicDlg.pas`, `instrukcja/skrocona-instrukcja.html`, `instrukcja.res`)
— DE: menu Pomoc „Helfen” → „Hilfe”. CS: Korektor „Úpravy” → „Korekce”
(miał tę samą nazwę co Edycja), Powielacz „Rastříkovače” → „Cyklostyl”,
fotografia solna „Sůl-tisk” → „Solný tisk”. FR: „Comparaison
d’exportation…” → „Exporter la comparaison…” (też podpowiedź). EN: style
Komiksu z półpauzą i po brytyjsku („Ben-Day – colour”), literały
w `frmComicDlg.pas` razem z kluczem. Zmierz wydajność: krótka nazwa w FR,
DE, IT, ES, PT, AF jak w EN. Instrukcja poprawiona tak samo. Nagłówek
w Informacjach o pliku we wszystkich językach jako wyliczenie: „Nazwa pliku,
rozmiar, liczba kolorów i aparat:” (było „Nazwa pliku i rozmiar, liczba
kolorów, aparat:”); EN razem z literałem w `frmFileInfoDlg.pas`.

**Menu Pomoc: kolejność jak w programach Windows** (`fMain.dfm`)
— Skróty klawiszowe, Wyrzutnia, Strona programu, Zmierz wydajność,
a „O programie” na końcu (wcześniej na drugim miejscu). Bez nowych pozycji
i tekstów.

**Skrócona instrukcja: myślnik jako pauza** (`instrukcja/skrocona-instrukcja.html`)
— 51 myślników zapisanych półpauzą zamienionych na pauzę ze spacjami (normy
PWN, jak w katalogach; nazwy stylów Komiksu zgodne teraz z programem).
Zakresy liczb („v1–v3”, „60–80%”) zostają z półpauzą bez spacji. PDF
instrukcji do przebudowy przy jej najbliższym wydaniu.

**Porównaj dwa obrazy: układ jeden pod drugim** (`frmCompareDlg.pas`,
`frmCompareDlg.dfm`, `fMain.pas`, `i18n/*.tsv`, `uI18n.pas`,
`tools/i18n_common.ps1`) — kratka „Jeden pod drugim” w oknie wyboru plików:
lewy obraz trafia nad prawy, wspólna jest szerokość (szerszy z obu, najwyżej
1920 px), rozdziela je pozioma szara kreska (`ComposeStacked`). Pod kratką
informacja o wymiarze wyniku: „Wspólna wysokość: najwyżej 1080 px” obok
siebie albo „Wspólna szerokość: najwyżej 1920 px” nad sobą. Stan kratki
pamiętany do zamknięcia programu, jak ścieżki. Limity w stałych
`cCompareMaxHeight`/`cCompareMaxWidth` (`frmCompareDlg.pas`); Eksport
porównania bez zmian. Klucze 1267–1269.

**Wyniki testu wydajności bez przewijania** (`frmBenchmarkDlg.pas`) — raport
kończył się pustą linią, której nie liczyła wysokość pola, więc trzeba było
przewijać o jedną linię (widać przy czcionce 12 pt).

## [05-12.2026] — wersja 1.7.0

### Added

**Usuń mgłę** (`frmUsunMgleDlg.pas`, `frmUsunMgleDlg.dfm` — nowe, `fMain.pas`,
`fMain.dfm`, `uMacros.pas`, `Fotografista.dpr`, `Fotografista.dproj`,
`i18n/*.tsv`, `uI18n.pas`, `tools/i18n_common.ps1`) — nowa pozycja pod Emergo.
Zdejmuje mleczną poświatę (np. odblask lampy błyskowej w szybie), która
podnosi czerń do szarości. To lokalnie dopasowany punkt czerni: w każdej
okolicy (4,5% dłuższego boku, na obrazie roboczym ~816 px) najciemniejszy
poziom osobno dla R, G, B, mapa wygładzona i przepuszczona przez filtr
prowadzony po jasności (bez obwódek wokół konturów), potem
`(I − B) / (1 − B)`. Pomysł z dark channel prior (He, Sun, Tang 2009), ale
bez założenia, że scena bez mgły ma wszędzie czerń. Gdzie w okolicy jest
czerń, obraz się nie zmienia — inaczej niż przy globalnym punkcie czerni,
który zaczernia ciemne partie. Okno z podglądem i suwakiem Siła (0–100,
domyślnie 100), działa na zaznaczeniu, krok makra `DEHAZE` (parametr: siła).
Próba i porównanie w `tools/tmp/mgla/`. Klucze 1264–1266 („Remove haze...”,
„Remove haze”, podpowiedź); suwak używa istniejącego „Strength (0-100):”.

**Porównaj dwa obrazy** (`frmCompareDlg.pas`, `frmCompareDlg.dfm` — nowe,
`fMain.pas`, `fMain.dfm`, `Fotografista.dpr`, `Fotografista.dproj`,
`i18n/*.tsv`, `uI18n.pas`, `tools/i18n_common.ps1`) — nowa pozycja na końcu
menu Narzędzia, dostępna także bez wczytanego obrazu (jak Timelapse). Okno:
pola Lewy obraz i Prawy obraz, każde z przyciskiem Wybierz… (okno Otwórz dla
jednego pliku, startuje w folderze z pola albo drugiego obrazu), ścieżkę można
też wpisać lub wkleić (cudzysłowy z „Kopiuj jako ścieżkę” są pomijane);
przycisk Zamień przekłada obrazy między stronami; OK aktywne, gdy oba pliki
istnieją. Ścieżki pamiętane do zamknięcia programu. Układ z czcionki
(`RefitButtons`, wzorzec `frmSelSizeDlg`). Obrazy obok siebie jak w Eksporcie
porównania (`ComposeSideBySide`). Wynik zastępuje bieżący obraz jak wklejenie
ze schowka: poprzedni w Cofnij, Przywróć oryginał wraca do wyniku, obraz
niezapisany, bez pliku, zaznaczenie usunięte. Klucze 1240–1244 („Compare two
images...”, „Compare two images”, „Left image:”, „Right image:”, „Swap”)
w 9 katalogach, reużyty „Choose...”; limit walidatora 1133 → 1138.

**Osadzone profile kolorów (ICC)** (`uImageIO.pas`, `uPrefs.pas`, `fMain.pas`,
`frmTimelapseDlg.pas`, `frmInterfaceDlg.pas`, `frmInterfaceDlg.dfm`,
`frmFileInfoDlg.pas`, `i18n/*.tsv`, `uI18n.pas`, `tools/i18n_common.ps1`,
`uColorICM.pas` — nowy, `Fotografista.dpr`, `Fotografista.dproj`) —
zdjęcia z iPhone'a (Display P3) i z aparatów w Adobe RGB wyglądają wierniej,
bez dotychczasowego przygaszenia kolorów. Nowa opcja w Ustawienia → Interfejs,
domyślnie włączona (`[Colour] LoadICCProfile`). Pliki z profilem RGB (Adobe RGB, Display P3,
Apple RGB, ICC v2 i v4) są przy otwieraniu przeliczane do sRGB przez GDI+
(`GdipCreateBitmapFromFileICM`); WebP/HEIC/AVIF tą samą drogą, bo Skia
zapisuje profil w pośrednim PNG. Pliki bez profilu i z profilem sRGB bez
zmian. Pliki CMYK (np. z drukarni, FOGRA39) i w skali szarości z profilem
(JPEG, TIFF) przelicza do sRGB moduł kolorów Windows (`uColorICM.pas`,
`mscms.dll`, bez nowej biblioteki), bo GDI+ tych profili nie stosuje:
surowe piksele z WIC (32bppCMYK / 8bppGray), konwersja wiersz po wierszu,
obrót wg EXIF jak dotąd. `mscms.dll` ładowany dopiero przy pierwszym takim
pliku (pełna ścieżka katalogu systemowego), nie na sztywno: brak biblioteki
albo funkcji nie blokuje startu programu, plik otwiera się wtedy bez
profilu. Wcześniej CMYK otwierał się z przekłamanymi kolorami
(różnica do 111 na 255 względem Little CMS, teraz najwyżej 4). Profile
obcięte albo uszkodzone oraz CMYK/szarość 16-bitowe nie są stosowane;
nieudana konwersja → ponowne wczytanie bez profilu.
Ustawienie zapamiętywane przy otwarciu pliku: Przywróć oryginał i Eksport
porównania wczytują plik tak samo, nawet po zmianie opcji. Przetwarzanie
wsadowe, Porównaj dwa obrazy i Timelapse odczytują opcję raz na przebieg.
Narzut tylko dla plików z profilem (~0,2 s na zdjęcie 24 MP, czyli ~40 s
na 200 klatek Timelapse). Zapis nie osadza profilu (zapisane piksele są
w sRGB). Informacje o pliku: nazwa profilu z tagu `desc`/`mluc` zamiast zrzutu
surowych bajtów oraz wiersz „Przekonwertowano do sRGB” / „Osadzony profil nie
został zastosowany”. Klucze 1245–1248 w 9 katalogach; limit walidatora
1138 → 1142.

**Podgląd wydruku** (`frmPrintPreviewDlg.pas`, `frmPrintPreviewDlg.dfm` —
nowe, `uColorICM.pas`, `uPrefs.pas`, `fMain.pas`, `fMain.dfm`,
`Fotografista.dpr`, `Fotografista.dproj`, `i18n/*.tsv`, `uI18n.pas`,
`tools/i18n_common.ps1`) — nowa pozycja Widok → Podgląd wydruku… na końcu
menu, za separatorem. Okno: pole Pokaż podgląd wydruku, Profil druku (lista
profili drukarek CMYK z katalogu kolorów Windows — FOGRA27/29/39, SWOP,
Japan Color i inne; domyślnie CoatedFOGRA39) z przyciskiem Przeglądaj… do
pliku `.icc`/`.icm` z dysku (sprawdzany od razu, zły → „Nie można
załadować”), pole Zaznacz na szaro kolory poza gamą druku i opis („Kolory
na ekranie są przeliczone przez wybrany profil druku. Plik na dysku się nie
zmienia.”). Obraz na ekranie przechodzi sRGB → profil druku → sRGB przez moduł
kolorów Windows (`mscms.dll`, intencja względna kolorymetryczna); sam obraz,
zapis i Cofnij bez zmian. Przy pomniejszeniu z płynnym skalowaniem
przeliczany jest tylko pomniejszony podgląd, od 100% pełna kopia obrazu
(tylko obrazy 24-bitowe). Włączony podgląd widać na pasku stanu obok
formatu („Podgląd wydruku: CoatedFOGRA39”), pozycja menu jest wtedy
zaznaczona. Profil i kontrola gamy zapamiętane (`[Colour] ProofProfile`,
`ProofGamut`), sam podgląd po starcie zawsze wyłączony. Klucze 1257–1262
w 9 katalogach; limit walidatora 1150 → 1156.

**HEIC i IFF w przetwarzaniu wsadowym i Timelapse** (`fMain.pas`,
`frmTimelapseDlg.pas`) — oba widzą teraz pliki HEIC/HEIF/AVIF i IFF ILBM,
czyli te same formaty co okno Otwórz (dotąd folder zdjęć z iPhone'a był dla
nich pusty). Przetwarzanie wsadowe zapisuje je jako JPEG o tej samej nazwie — działa jak konwerter HEIC → JPEG z poprawnymi
kolorami i obrotem. Plik wynikowy dostaje datę modyfikacji oryginału, żeby
galerie układały zdjęcia chronologicznie (EXIF z HEIC nie jest jeszcze
przenoszony).

**Zachowanie informacji o zdjęciu przy zapisie** (`uImageIO.pas`, `uPrefs.pas`,
`fMain.pas`, `frmQualityDlg.pas`, `frmQualityDlg.dfm`, `i18n/*.tsv`,
`uI18n.pas`, `tools/i18n_common.ps1`) — zapis JPEG i TIFF przenosi z pliku
źródłowego datę zrobienia zdjęcia, aparat, obiektyw, parametry ekspozycji
i lokalizację GPS (dotąd zapis JPEG gubił wszystkie metadane). Orientacja
zapisywana jako normalna, bo piksele są już obrócone; profil ICC, miniatura
i dane producenta nie są przenoszone. Dotyczy zapisu otwartego pliku
i przetwarzania wsadowego. W oknie Jakość eksportu: „Zachowaj informacje
o zdjęciu (data, aparat, miejsce)” (domyślnie włączone) i „Usuń lokalizację
(GPS)” (domyślnie wyłączone). JPEG z metadanymi kodowany przez GDI+, bez
metadanych jak dotąd przez `TJPEGImage`. Klucze 1249–1251 w 9 katalogach;
limit walidatora 1142 → 1145.

**Informacje o zdjęciu — WebP i HEIC** (`uImageIO.pas`, `uPrefs.pas`,
`fMain.pas`) — zapis WebP też przenosi informacje o zdjęciu (ta sama biała
lista i opcja bez GPS co dla JPEG/TIFF): Skia nie zapisuje metadanych, więc
blok EXIF dopisywany jest do gotowego pliku — chunk `EXIF` od nagłówka TIFF,
bez prefiksu `Exif\0\0` (jak libwebp), flaga EXIF w `VP8X`, a prosty WebP
dostaje `VP8X` z wymiarami ze strumienia. Źródłem może być teraz także
HEIC/HEIF (dotąd GDI+ go nie czytał i zapis gubił datę, aparat i GPS):
własny odczyt kontenera (`meta`, `iinf`, `iloc`, `idat` jak w libheif;
nagłówek TIFF pod 4 + przesunięcie z danych elementu, w obu wariantach —
iPhone z prefiksem `Exif\0\0` i bez). Uszkodzony albo nietypowy plik — zapis
jak dotąd, bez EXIF. Dotyczy też przetwarzania wsadowego (HEIC → JPEG/WebP).

**Zapis z osadzonym profilem sRGB** (`uImageIO.pas`, `uColorICM.pas`) —
piksele programu są w sRGB, więc zapisany plik mówi to wprost, zawsze, bez
opcji: JPEG (segment APP2 `ICC_PROFILE`), TIFF (znacznik 34675) i WebP (chunk
`ICCP`, flaga w `VP8X`) dostają systemowy profil Windows „sRGB IEC61966-2.1”
(3144 bajty), PNG — chunk `sRGB` (13 bajtów). Dopisywane do gotowego pliku jak
EXIF, przez plik tymczasowy. Plik, który ma już profil, nietypowy albo błąd
zapisu — bez zmian. BMP i GIF bez zmian. Dotyczy też przetwarzania wsadowego
i eksportu porównania; PDF nie.

### Changed

**Wersja 1.7.0** (`Fotografista.dproj`, `AboutBoxUnit.pas`, `tools/build_msix.cmd`,
`tools/setup_win32.iss`, `tools/setup_win64.iss`,
`instrukcja/skrocona-instrukcja.html`, `instrukcja/skrocona-instrukcja.pdf`,
`packaging/x64/AppxManifest.xml` poza gitem) — numer ustawiony we wszystkich
miejscach. PDF wygenerowany ponownie przez Edge: te same 7 stron i ten sam
tekst, zmienił się tylko numer wersji.

**Instalatory: angielski jako język domyślny** (`tools/setup_win32.iss`,
`tools/setup_win64.iss`) — angielski przeniesiony na pierwsze miejsce listy
języków. Gdy języka systemu nie ma na liście, Inno wybiera pierwszy wpis;
dotąd był nim polski, więc kupujący spoza Polski dostawali polskie okno
wyboru języka. Afrikaans w instalatorze nie ma: Inno Setup 6 nie dostarcza
`Afrikaans.isl`, a własny plik językowy trzeba by dopasowywać przy każdej
aktualizacji Inno (decyzja autora). Sam program afrikaans ma. Uzasadnienie
także w komentarzu nad `[Languages]` w obu skryptach.

**Informacja o obrazie — opis linii podsumowania** (`frmFileInfoDlg.pas`,
`i18n/*.tsv`, `uI18n.pas`, `tools/i18n_common.ps1`) — nad ostatnią linią
(nazwa pliku i rozmiar, liczba kolorów, aparat) jest teraz opis, bo sama
liczba kolorów nic nie mówiła. Klucz 1263, liczba rekordów 1157.

**Francuskie spacje przed znakami interpunkcji** (`i18n/french.tsv`,
`uI18n.pas`, `tools/fr_typo.py`, `tools/gen_i18n.py`) — błąd: w 14 tekstach
(535, 1153, 1154, 1183, 1184, 1191, 1238, 1239, 1242, 1243, 1253, 1254, 1260,
1263) przed dwukropkiem, pytajnikiem i w cudzysłowie « » stała zwykła spacja
zamiast nierozdzielającej; tekst mógł się przełamać przed znakiem. Przyczyna:
narzędzie, którym bot dopisuje teksty, zamienia spację nierozdzielającą na
zwykłą. W 9 dalszych tekstach (1133, 1136, 1139, 1140, 1141, 1144, 1145, 1146,
1147) spacji przed dwukropkiem brakowało całkiem. Poprawione skryptem
`tools/fr_typo.py`; generator tłumaczeń odmawia teraz pracy, dopóki taki błąd
jest w pliku.

**Typografia polska, włoska i portugalska** (`i18n/polish.tsv`,
`i18n/italian.tsv`, `i18n/portuguese.tsv`, `uI18n.pas`) — błędy w tekstach
dopisanych od października, wg norm PWN:
- myślnik: łącznik „-” zamiast pauzy w 6 tekstach (1124, 1148, 1149, 1155,
  1158, 1233) i półpauza zamiast pauzy w 6 (1163–1167, 1239: nazwy stylów
  Komiksu i komunikat o pamięci); wszędzie pauza „—”, jak w pozostałych 70
- zakres liczb „Próg (1-100)” (236): półpauza zamiast łącznika
- polskie zamknięcie cudzysłowu: niemieckie “ zamiast ” w 4 pytaniach
  (978, 979, 983, 984: makra i istniejący plik)
- włoski i portugalski: proste cudzysłowy "Windows" zamiast «Windows» (535)

**Kontrola typografii przy każdym generowaniu tłumaczeń**
(`tools/typografia.py`, `tools/gen_i18n.py`, `tools/audyt_linguistic_qa.ps1`)
— reguły typograficzne (wielokropek, hiszpańskie ¿ ¡, cudzysłowy każdego
języka, rola kreski w polskim, znaki niewidoczne, francuskie spacje) sprawdza
teraz generator i odmawia pracy przy naruszeniu. Dotąd sprawdzał je tylko
osobny skrypt PowerShell, nieuruchamiany od 3 października, więc błędy
z nowych tekstów przechodziły. Tabela cudzysłowów poprawiona: polski
zamyka cudzysłów znakiem ” (PWN), nie niemieckim “.

**Francuski dwukropek doklejany w programie** (`uI18n.pas`, `fMain.pas`,
`uMacros.pas`, `frmComicDlg.pas`, `frmFileInfoDlg.pas`, `frmTimelapseDlg.pas`,
`frmBenchmarkDlg.pas`) — błąd: w ok. 75 miejscach program doklejał do
tłumaczonej etykiety dwukropek bez spacji („Nom:”), także w opisach
kroków makra, pasku stanu, komunikatach wsadu i Timelapse, Teście wydajności
i oknie Informacja o obrazie. Teraz robi to jedna funkcja `LabelColon`: po
francusku z twardą spacją przed dwukropkiem, w innych językach bez zmian. Przy
okazji opisy kroków makra po francusku tracą zakres suwaka tak jak w innych
językach (wcześniej spacja przed dwukropkiem go zatrzymywała).

**Powiększanie bez migotania** (`fMain.pas`) — przy powiększaniu
i pomniejszaniu (kółko myszy, menu) obraz migał: każda zmiana pozycji suwaka
od razu kopiowała na ekran stary obraz w nowe miejsce. Teraz na czas zmiany
układu rysowanie jest wstrzymane, stary obraz zostaje do jednego odrysowania
nowego. Sprawdzone przez użytkownika w programie.

**Informacje o zdjęciu z pliku WebP** (`uImageIO.pas`) — błąd: po zapisie
jako WebP program traktował WebP jako bieżący plik, a kolejny zapis (np. do
JPEG) wychodził bez daty, aparatu i GPS, bo z WebP nie były one odczytywane.
Teraz blok EXIF z pliku WebP (chunk `EXIF`, także w wariancie z prefiksem
`Exif`) idzie tą samą drogą co z HEIC. Sprawdzone poza programem na pliku
WebP zapisanym przez program: data, aparat, ekspozycja i GPS na miejscu.

**TIFF — data, ekspozycja i GPS widoczne w Eksploratorze** (`uImageIO.pas`) —
błąd: koder TIFF w GDI+ zapisuje dane o zdjęciu płasko w katalogu głównym
pliku, a lokalizację GPS pomija w ogóle. Eksplorator czyta datę wykonania,
ekspozycję i GPS tylko z osobnych podkatalogów EXIF i GPS, więc pokazywał
w zapisanym TIFF sam aparat. Teraz do gotowego pliku dopisywane są oba
podkatalogi (dane zostają też w katalogu głównym, bo tylko stamtąd czyta je
GDI+ przy kolejnym zapisie). Sprawdzone na kopii pliku TIFF z programu:
Eksplorator pokazuje datę, czas naświetlania, przysłonę, ISO i współrzędne;
plik otwierają GDI+ i WIC. Ograniczenie: GDI+ nie czyta GPS z żadnego TIFF,
więc przy zapisie TIFF → JPEG data i aparat przechodzą, lokalizacja nie.

**Przetwarzanie wsadowe zachowuje przezroczystość** (`fMain.pas`) — błąd:
wsad wczytywał obrazy bez kanału alfa, więc PNG, TIFF i WebP z
przezroczystością wychodziły bez niej. Teraz przezroczystość jest wczytywana
jak w edytorze i idzie za obrazem w krokach makra, które zmieniają geometrię
(odbicia, obroty, prostowanie, Zmień rozmiar i przytnij) oraz przy
skalowaniu wsadu. Tła Amigi ją usuwają, jak w edytorze. Zapis jak Zapisz
jako: PNG, WebP i TIFF bez kompresji JPEG z kanałem alfa, pozostałe formaty
z białym tłem w przezroczystych miejscach.

**IFF ILBM — tryb HAM** (`uILBM.pas`) — błąd: w obrazach HAM kolor startowy
wiersza przechodził z końca poprzedniego wiersza zamiast z koloru tła
(COLOR00), jak na Amidze, co mogło dawać przebarwienia przy lewej krawędzi.
Pliki OCS, EHB, 2-kolorowe i 24-bitowe sprawdzone na prawdziwych plikach;
HAM nieprzetestowany (brak pliku).

**Timelapse — zapis WMV** (`frmTimelapseDlg.pas`) — błąd: gdy w systemie
brak kodera H.264, film zapisuje się jako WMV w pliku `.wmv`, a okno
podsumowania pokazywało ścieżkę `.mp4`, której nie ma; po przerwaniu
zostawał niedokończony plik `.wmv`. Teraz komunikat i usuwanie dotyczą
faktycznie zapisanego pliku.

**Wklej bez obrazu w schowku** (`fMain.pas`, `i18n/*.tsv`, `uI18n.pas`,
`tools/i18n_common.ps1`) — błąd: gdy w schowku nie było obrazu (np. plik
skopiowany w Eksploratorze), Wklej po cichu nic nie robiło. Teraz komunikat
„Schowek nie zawiera obrazu.”. Klucz 1256 w 9 katalogach; limit walidatora
1149 → 1150.

**Generator tłumaczeń bez PowerShella** (`tools/gen_i18n.py` — nowy) —
odpowiednik `tools/gen_i18n.ps1` w Pythonie (zasada projektu: plików
językowych nie przepisuje PowerShell). Te same kontrole (jeden BOM, CRLF,
identyczne ID, brak duplikatów EN i pustych tekstów), zapis bajtowy UTF-8
z BOM i CRLF. Sprawdzony na katalogach z ostatniego commita: wynik bajt
w bajt identyczny z `uI18n.pas` wygenerowanym przez wersję `.ps1`. Bez
bramki `audit_i18n.ps1` (zgodność `T()` z katalogiem trzeba sprawdzić
osobno). Uruchomienie w Git Bash: `python tools/gen_i18n.py`.

**Angielskie teksty po brytyjsku** (`i18n/english.tsv`,
`frmInterfaceDlg.dfm`, `uI18n.pas`) — klucze 1245–1246: „colour” zamiast
„color”.

**Komentarz kompresji TIFF** (`uPrefs.pas`) — komentarz mówił „1=Flate”,
a program i okno Jakość eksportu zapisują wtedy TIFF bez kompresji;
komentarz poprawiony, zachowanie bez zmian.

**Ustawienia → Interfejs w dwóch kolumnach** (`frmInterfaceDlg.pas`) —
okno było za wysokie. Lewa kolumna: kolor tła, zapamiętywanie okna,
czcionka, ostatnie pliki i motyw; prawa: celownik pędzla i profile kolorów
(ICC). Obie kolumny tej samej szerokości, przyciski pod niższą z nich.

**Otwieranie HEIC, HEIF i AVIF przez kodek Windows** (`uImageIO.pas`) — błąd:
pliki HEIC i AVIF się nie otwierały (komunikat „Brak kodeka do odczytu pliku”),
mimo zainstalowanych rozszerzeń HEIF/HEVC, z których korzystają Eksplorator
i IrfanView. Program dekodował je wyłącznie przez Skia, a `sk4d.dll` na
Windows nie ma dekodera HEIC ani AVIF (sprawdzone na zdjęciach z iPhone'a
i plikach AVIF: PNG otwiera, HEIC/AVIF odrzuca). Teraz, gdy Skia odmówi,
plik dekoduje kodek Windows (WIC, 32 bity, przezroczystość do maski jak
z innych formatów). WIC oddaje obraz już obrócony według kontenera, więc
bez dodatkowego obracania. Profil kolorów (zdjęcia z iPhone'a: Display P3)
jest przeliczany do sRGB jak w JPEG-ach: koder PNG WIC zapisuje obraz
z profilem (`iCCP`) w pamięci, a dalej ta sama droga co dotąd ze Skia
(GDI+ ICM, zapas bez profilu). Sprawdzone na zdjęciach z iPhone'a 12 MP:
odczyt z profilem ok. 2–2,5 s. Przy wyłączonej opcji profili albo pliku bez
profilu piksele idą wprost, bez pośredniego PNG.
Komunikat o braku kodeka tylko wtedy, gdy zawiedzie także kodek Windows.
Dotyczy też przetwarzania wsadowego, Timelapse i Przywróć oryginał.

**Przetwarzanie wsadowe — brakujący folder docelowy** (`fMain.pas`) — błąd:
folder docelowy wpisany ręcznie, którego nie było, nie był zakładany; każdy
zapis kończył się błędem (w teście 15 z 18 plików), a pliki WebP liczone
były jako przetworzone, choć nic nie zapisano. Teraz folder jest zakładany
przed startem.

**Zapis WebP — nieudany zapis zgłaszany jako błąd** (`uImageIO.pas`,
`i18n/*.tsv`, `uI18n.pas`, `tools/i18n_common.ps1`) — błąd: Skia
(`EncodeToFile`) nie rzuca wyjątku, tylko zwraca False, a program tego nie
sprawdzał, więc nieudany zapis WebP (brak folderu, brak miejsca) uchodził za
udany — przy Zapisz jako i w przetwarzaniu wsadowym. Teraz komunikat „Błąd
zapisu WebP”. Klucz 1255 w 9 katalogach; limit walidatora 1148 → 1149.

**Polskie komunikaty Timelapse — literówka** (`i18n/polish.tsv`, `uI18n.pas`)
— siedem komunikatów o błędach wideo (klucze 1050–1056) miało „Nie mołna”
zamiast „Nie można”.

**Tworzenie nadruku — literówki** (`i18n/polish.tsv`, `uI18n.pas`) —
„Liczba kolorow:” i „2. Mapowanie kolorow na farby” (klucze 719–720)
poprawione na „kolorów”.

**Zapis — wymazania Gumką i Usuń tło trafiają do pliku** (`fMain.pas`,
`uImageIO.pas`, `i18n/*.tsv`, `uI18n.pas`, `tools/i18n_common.ps1`) — błąd:
wymazania są tylko w masce alfa (na ekranie szachownica), a zapis brał sam
obraz, więc plik wychodził jak oryginał. Teraz PNG, WebP i TIFF (LZW, bez
kompresji) zapisują maskę jako kanał alfa (`BuildMaskedSaveBitmap`,
`SaveFormatKeepsAlpha`, przezroczystość także częściowa; WebP przez
`TSkImage.MakeRasterCopy`, TIFF przez bitmapę GDI+ ARGB), a JPEG, BMP, GIF
i TIFF z kompresją JPEG dostają wymazane miejsca na białym tle — przed zapisem
ostrzeżenie z nazwą formatu, Anuluj wraca do okna Zapisz jako. Bez wymazań
zapis bez zmian. Eksport PDF, Eksport porównania i Kopiuj też dają wymazane
miejsca na białym tle (dotąd oryginał).

**Otwieranie — przezroczystość z pliku zachowana** (`uImageIO.pas`,
`fMain.pas`) — PNG, GIF, TIFF, WebP, AVIF z przezroczystym tłem traciły je
przy otwarciu (dekodowanie do 24 bitów), więc po zapisie tło wychodziło
czarne albo z przypadkowymi kolorami. Teraz kanał alfa trafia do maski
przezroczystości (ta sama co dla Gumki: szachownica na płótnie, zapis jak
wyżej); obraz zostaje 24-bitowy. Pliki w pełni kryjące — bez maski, jak
dotąd. Przywróć oryginał przywraca też przezroczystość pliku, a jego krok
Cofnij zapamiętuje maski (wcześniej Cofnij po Przywróć gubiło wymazania).
Przetwarzanie wsadowe, Timelapse i porównania czytają pliki jak dotąd, bez
maski (`LoadImageFileEx`, `AWantAlpha`). Przy okazji `SaveBitmapAsPNG`: gałąź 32-bitowa kopiowała
wiersz 4-bajtowy jako 3-bajtowy (kolory rozjechane; dotąd nieużywana).
Klucz 1254; limit walidatora 1147 → 1148.

**Pędzel maski ochronnej — widoczne kreskowanie** (`fMain.pas`) — pędzel
z zestawu Retusz chronił obszar, ale nie zostawiał śladu na obrazie: czerwona
nakładka rysuje się tylko przy włączonym podglądzie maski, a włączało go
wyłącznie Chroń zaznaczenie. Teraz pociągnięcie pędzlem też go włącza;
kreskowanie pojawia się po puszczeniu przycisku myszy.

**Retusz — Pokaż i Wyczyść maskę ochronną przy pędzlu maski**
(`frmToolsDlg.pas`, `frmToolsDlg.dfm`, `fMain.pas`) — maskę namalowaną
pędzlem dało się ukryć (żeby obejrzeć obraz pod kreskowaniem) i usunąć
w całości tylko z panelu Zaznaczenie. Teraz pole „Pokaż maskę ochronną”
i przycisk „Wyczyść maskę ochronną” są też w panelu Retusz pod suwakiem
rozmiaru, widoczne przy pędzlu maski ochronnej, wyszarzone bez maski (jak
w panelu Zaznaczenie). Pole jest zgodne z polem w panelu Zaznaczenie; kolejne
pociągnięcie pędzla włącza podgląd z powrotem. Wyczyszczenie to jeden krok
Cofnij. Istniejące klucze i18n, bez nowych.

**Przywróć oryginał czyści zaznaczenie przy zmianie wymiarów** (`fMain.pas`) —
po obrocie, kadrowaniu albo zmianie rozmiaru Przywróć oryginał zostawiało
zaznaczenie we współrzędnych zmienionego obrazu i nie pasowało ono do
zdjęcia. Teraz znika, jak przy Cofnij zmieniającym wymiary. Gdy wymiary się
nie zmieniają (cofnięte same efekty), zaznaczenie zostaje.

**Przetwarzanie wsadowe — makro opcjonalne, bez cichego nadpisywania**
(`fMain.pas`, `frmBatchDlg.pas`, `i18n/*.tsv`, `uI18n.pas`,
`tools/i18n_common.ps1`) — okno otwiera się także bez zapisanych makr
(dotąd komunikat „Brak zapisanych makr” blokował samo skalowanie i zmianę
formatu); makro wymagane tylko przy odznaczonym „Bez makra”, przy pustej
liście pole jest zaznaczone. Folder docelowy nie może być folderem źródłowym
(wynik nadpisywał oryginały). Pliki, które zostałyby nadpisane — istniejące
w folderze docelowym albo dwa źródła o tej samej nazwie, np. `IMG_1.HEIC`
i `IMG_1.JPG` — trzeba potwierdzić przed startem. Klucze 1252–1253;
limit walidatora 1145 → 1147.

**Wczytywanie obrazów** (`uImageIO.pas`) — wynik `LockBits` jest sprawdzany
(wcześniej ignorowany: przy błędzie kopiowano niezainicjowane dane).
WebP/HEIC/AVIF dekodowane z pośredniego PNG przez GDI+ zamiast `TPngImage`;
raster Skia zwalniany przed dekodowaniem, PNG bez drugiej kopii w pamięci
(`TBytesStream`) — mniejsze szczytowe zużycie pamięci, istotne w wersji 32-bit.

**Eksport porównania — skalowanie z uśrednianiem i pionowa kreska**
(`fMain.pas`) — sklejanie wydzielone do `ComposeSideBySide`, wspólnej
z Porównaj dwa obrazy. Obie połówki skalowane przez `HalftoneStretch` zamiast
`Canvas.StretchDraw` (wyrzucanie kolumn bez uśredniania, prążki). Kreska
rozdzielająca rysowana jako pionowy pas 2 px; wcześniej `LineTo` szło
od (x, 0) do (x+1, dół), czyli lekko ukośnie. Układ (białe tło, odstępy,
wysokość najwyżej 1080 px) bez zmian.

**Nazwa Emergo na pasku stanu i w Cofnij** (`i18n/*.tsv`, `uI18n.pas`) — klucz
753 „Emergo” (nazwa operacji po zastosowaniu efektu) był w 7 językach
przetłumaczony jak Blask (DE „Glow”, CS „Záře”, FR „Lueur”, IT „Bagliore”,
ES „Resplandor”, PT „Brilho”, AF „Gloed”). Teraz wszędzie „Emergo”, jak w menu.

## [28-11.2026] — wersja 1.6.0

### Changed

**Otwarcie obrazka usuwa zaznaczenie** (`fMain.pas`) — zaznaczenie zrobione
na poprzednim obrazku zostawało po otwarciu innego. Teraz jest usuwane, tak jak
przy zamknięciu obrazka.

**Bez migotania obrazu po efekcie** (`fMain.pas`) — po zastosowaniu efektu
obraz znikał (puste tło) na czas przeliczania podglądu i pojawiał się już
zmieniony; przy rastrach (np. Risografia v2) wyraźnie, bo podgląd jest
dodatkowo wygładzany. Przyczyna: `PaintBox.Invalidate` bez `csOpaque` kazał
Windows wymazać tło pod obrazem. Teraz PaintBox jest nieprzezroczysty — stary
obraz zostaje, aż nowy jest gotowy (jak w Photoshopie).

**Bez migotania podglądu przy ruchu suwakiem** (`uPreviewFit.pas`) — w oknach
efektów i korekcji (np. Balans HSB) podgląd trzepotał przy szybkim ruchu
suwaka: przeliczał się przy każdym kroku, a na ekran trafiał nierówno. Teraz
wspólny timer (`TPreviewThrottle`) przelicza podgląd najwyżej co 30 ms
(ok. 30 klatek/s) i od razu go rysuje; po puszczeniu suwaka zawsze widać
ostatnią pozycję. Podpinany automatycznie do suwaków we wszystkich 38 oknach,
które ustawiają podgląd przez `FitPreviewToDialog` — okna bez zmian. Podgląd
jest też nieprzezroczysty (`csOpaque`), bez wymazywania tła pod nim.
W Posteryzacji (`frmQuantizeDlg.pas`) podgląd migał dodatkowo przez szeroką,
przezroczystą liczbę pod suwakiem — jej zmiana wymazywała tło; teraz jest
nieprzezroczysta, w kolorze tła motywu.
Obie poprawki działają teraz we **wszystkich oknach** (`uTitleBar.pas`): przy
otwarciu każde okno dostaje wspólny timer na swoje suwaki, a odczyty liczbowe
przy suwakach i same podglądy są nieprzezroczyste (Węgiel migał jak
stroboskop) — także w oknach z własnym układem podglądu
(np. Ziarno filmowe, gdzie migotanie było najlepiej widać przy zaznaczeniu).

**Maski tworzone przy pierwszym użyciu** (`fMain.pas`, `uUndo.pas`) — maska
przezroczystości i maska ochronna powstawały w pełnym rozmiarze przy każdym
wczytaniu, wklejeniu, Kafelkach, tle Amigi itd. (zdjęcie 36 Mpx: 2 × 36 MB),
choć większość zdjęć nigdy nie używa Gumki ani Ochrony. Teraz brak maski
oznacza „całe zdjęcie kryjące” / „nic nie chronione” (`ResetAlphaMask`,
`ResetProtMask`), a maska powstaje dopiero przy Gumce, Ochronie, Ochroń
zaznaczenie i Usuń tło. Cofnij/Ponów (`var AMask, AProt`) przywracają maskę
z historii także wtedy, gdy w tej chwili jej nie ma (wcześniej np. starta
gumką przezroczystość ginęłaby po Cofnij Kafelków).

**Efekty przy zaznaczeniu — siatka od rogu zdjęcia** (`uEffectScale.pas`,
`fMain.pas`, `uRiso.pas`, `frmScreenPrintDlg.pas`, `uTshirt.pas`,
`uRastrCMYK.pas`, `frmRasterPunktowyDlg.pas`, `frmRasterKrzyzowyDlg.pas`,
`frmHalftoneDlg.pas`, `frmCrosshatchDlg.pas`, `frmStippleDlg.pas`,
`frmEngravingDlg.pas`, `frmDiceDlg.pas`, `frmDiceImgDlg.pas`,
`frmPixelateDlg.pas`, `uComicGazeta.pas`, `uComicCzarnoBialy.pas`,
`uAmiga.pas`, `frmReliefDlg.pas`, `frmLineRasterDlg.pas`) — przy zaznaczeniu
siatka rastrów, kafelków i komórek zaczynała się w rogu wycinka, więc wzór
był przesunięty względem tego samego efektu na całym zdjęciu. Teraz, jak w
Photoshopie, liczy się od rogu zdjęcia (`gEffectOrgFX/FY`, `EffectOrgX/Y`):
Risografia v1/v2, Sitodruk, Tworzenie nadruku, Raster CMYK (też w Komiksie
PRL — raster), Raster punktowy, Raster krzyżowy, Raster, Krzyżowanie,
Kropkowanie, Grawerowanie, Kostkowanie, Obraz z kostek, Pikselizacja, kropki
Komiksu, wzór 2×2 C64, ziarno Płaskorzeźby, Raster liniowy — także w
podglądzie 100%. Kafelki: obraz poszerzony o brakującą część komórki
(`EffectAlignedRun`, `EffectPadBitmap`). Risografia v3 celowo bez zmian.
Bez zaznaczenia i w makrach bez zmian.

**Cofnij — bezpiecznik pamięci i informacja na pasku stanu** (`uUndo.pas`,
`fMain.pas`, `Fotografista.dpr`) — każdy krok Cofnij to pełna kopia zdjęcia
(36 Mpx ≈ 108 MB, z maskami więcej), więc limit kroków nie chronił przed
brakiem pamięci: wersja 32-bitowa kończyła pamięć po ok. 10 krokach. Teraz
przed zapisem kroku program sprawdza wolną pamięć (`UndoFreeMemory`: mniejsza
z wolnej przestrzeni adresowej i pamięci zatwierdzalnej); gdy brakuje zapasu
na efekt, zwalnia Ponów i usuwa najstarsze kroki Cofnij. Pasek stanu pokazuje
liczbę kroków i limit (np. „Cofnij: Węgiel (7/20)”), wolną pamięć oraz
komunikat, gdy bezpiecznik usunął kroki. Wersja 32-bitowa z flagą
`IMAGE_FILE_LARGE_ADDRESS_AWARE` — do 4 GB na 64-bitowym Windows.

**Obracanie o 90° i 180° — szybsze** (`fMain.pas`) — przy każdym zdjęciu program
trzyma dwie maski w pełnym rozmiarze (przezroczystości i ochronną), tworzone
przy otwarciu. Obrót o 90° obracał je wywołując `ScanLine` dla każdego piksela
(5000×7000 ≈ 70 mln wywołań) — teraz wiersze liczone raz, jak przy samym
obrazie. Po obrocie obszar startych pikseli był ustawiany na całe zdjęcie,
więc każde odrysowanie przeglądało całą maskę (ociężałość z gumką i ochroną
aż do Cofnij/Ponów) — teraz ten obszar obraca się razem z maską.

**Efekty i ochrona przy zaznaczeniu różdżką, lasso albo maską — szybsze**
(`uSelection.pas`, `fMain.pas`) — przywracanie pikseli spoza zaznaczenia po
efekcie oraz Chroń zaznaczenie / Odwołaj ochronę sprawdzały przynależność
każdego piksela osobno, z `ScanLine` na każde wywołanie. Nowe
`TSelection.RowMask` liczy cały wiersz naraz; prostokąt i elipsa bez zmian.

**Lustra, kadrowanie, zmiana rozmiaru i dopasowanie z przycięciem po gumce**
(`fMain.pas`) — obszar startych pikseli nie jest już ustawiany na całe
zdjęcie: przy lustrach odbija się jak piksele, przy pozostałych jest
przeliczany z nowej maski (ta sama ociężałość co przy obrocie).

**Cofnij/Ponów zmieniające wymiary obrazu czyszczą zaznaczenie** (`fMain.pas`) —
zaznaczenie nie jest krokiem historii; po cofnięciu obrotu (kadrowania,
zmiany rozmiaru) zaznaczenie zrobione na obróconym obrazie zostawało
i nie pasowało do zdjęcia (wyraźne przy różdżce). Teraz znika, jak przy
samym obrocie. Cofnięcie efektu bez zmiany wymiarów zostawia zaznaczenie.
Decyzja właściciela: bez wpisu zaznaczenia do historii (wpływ na makra).
Dodatkowo (`uUndo.pas`: `UndoDepth`) zaznaczenie zapamiętuje, przy którym
kroku historii powstało: Cofnij kroku sprzed zaznaczenia najpierw usuwa samo
zaznaczenie (obrót → różdżka → Węgiel: Cofnij = Węgiel, Cofnij = zaznaczenie,
Cofnij = obrót). Ponów nie przywraca usuniętego zaznaczenia.

**Węgiel przy zaznaczeniu — liczony na wycinku** (`fMain.pas`, `frmCharcoalDlg.pas`) —
dotąd każdy efekt liczył się na całym zdjęciu (także podgląd), a zaznaczenie
działało dopiero przy przywracaniu pikseli (7020×5100, mała legitymacja: ponad
9 s). Teraz Węgiel dostaje prostokąt zaznaczenia z marginesem (najgrubsza
kreska + rozmycie + zapas), podgląd pokazuje ten fragment; grubość kreski
liczona z szerokości całego zdjęcia (`RefWidth`), kontrast — w obrębie
wycinka. Bez zaznaczenia i w makrach bez zmian. Próba — pozostałe efekty
po przeglądzie, które nie zależą od całego zdjęcia.

**Podgląd efektów przy zaznaczeniu — efekt tylko w zaznaczeniu**
(`fMain.pas`, `uEffectScale.pas`, 60 okien efektów `frm*Dlg.pas`) — podgląd w
oknie efektu pokazywał efekt na całym wycinku, także na marginesie wokół
zaznaczenia. Teraz, jak w Photoshopie, poza zaznaczeniem (i na pikselach
chronionych) podgląd i podgląd 100% pokazują oryginał. `RunOnSelectionCrop`
buduje maskę wycinka (kształt zaznaczenia i ochrona, jak
`RestoreOutsideSelection`); okna przed narysowaniem podglądu wołają
`EffectMaskPreview` / `EffectMaskZoom`. Węgiel przechodzi na
`RunOnSelectionCrop` (margines jak dotąd). Bez zaznaczenia i w makrach bez
zmian.

**Efekty przy zaznaczeniu — margines według zasięgu efektu** (`fMain.pas`,
`uEffectScale.pas`, `uConvolution.pas`) — wycinek miał stały margines 64 px,
a efekty o większym zasięgu przy brzegu zaznaczenia nie widziały dalszych
sąsiadów (słabsze rozmycie, poświata). Teraz, jak w Photoshopie, margines
równa się zasięgowi efektu przy największej wartości suwaka w pełnej
rozdzielczości: Rozmycie, Wyostrzenie (3% szerokości), Obraz olejny (1%),
Pikselizacja (5%), Orton i Mieszanie efektów (1/20 krótszego boku), Błąd
CMYK (2% dłuższego boku), Komiks (skala robocza), Glitch (17% szerokości),
Linoryt (12% dłuższego boku), Raster liniowy (200 px); pozostałe co najmniej
64 px. Sztuczne bokeh i Makieta: rozmycie bierze piksele spoza zaznaczenia
(margines 5% szerokości), a środek i pas nadal liczone względem zaznaczenia
(`gEffectGeom*` w `RenderGraduatedBlur`). Bez zaznaczenia i w makrach bez
zmian.

**Efekty przy zaznaczeniu — etap 2, grupa 4: efekty zależne od położenia
względem zaznaczenia** (`fMain.pas`, `uConvolution.pas`) — Winietowanie,
Sztuczne bokeh, Makieta, Dystorsja, Dystorsja łukowa, Wir, Fale wodne, Rybie
oko, Zniekształcenie biegunowe, Gradient Amiga i Gradient Amiga (Agony) przy
zaznaczeniu liczą się na prostokącie zaznaczenia bez marginesu
(`RunOnSelectionCrop(..., True)`): środek, pas i promień wyznacza
zaznaczenie, a nie całe zdjęcie (wcześniej np. winieta przyciemniała brzegi
zdjęcia, a do zaznaczenia trafiał tylko jej fragment). Sztuczne bokeh i
Makieta: siła rozmycia nadal jak na całym zdjęciu (`RenderGraduatedBlur` ×
`gEffectRefScale`). Znak wodny i Stereogram bez zmian — liczone na całym
zdjęciu. Bez zaznaczenia i w makrach bez zmian.

**Efekty przy zaznaczeniu — etap 2, grupa 3: Komiks, Glitch, Próg, Linoryt,
Raster liniowy, Orton, Mieszanie efektów na wycinku** (`fMain.pas`,
`uComicCzarnoBialy.pas`, `uComicGazeta.pas`, `uComicKomiks1.pas`,
`uComicKomiks2.pas`, `frmGlitchDlg.pas`, `uLinocut.pas`, `frmBlendDlg.pas`) —
przy zaznaczeniu liczone tylko na prostokącie zaznaczenia z marginesem.
Komiks: skala robocza, kropka Ben-Day i siatka rastra z powierzchni całego
zdjęcia. Glitch: przesunięcia, linie kineskopu i bloki jak na całym zdjęciu,
liczba bloków i pasm według powierzchni wycinka. Linoryt: zmniejszenie i
kafelki wyrównania kontrastu jak na całym zdjęciu. Orton (też w Mieszaniu
efektów): promień rozmycia z krótszego boku całego zdjęcia. Próg i Raster
liniowy mają stałe wielkości w pikselach — tylko wycinek. Bez zaznaczenia i
w makrach bez zmian.

**Efekty przy zaznaczeniu — etap 2, grupa 2: rastry na wycinku** (`uEffectScale.pas`,
`fMain.pas`, `frmScreenPrintDlg.pas`, `uRiso.pas`, `uTshirt.pas`,
`frmRastrCmykDlg.pas`, `uPoissonStipple.pas`, `frmCmykDlg.pas`) — Sitodruk,
Risografia v1/v2, Tworzenie nadruku, Raster CMYK, Raster kropkowany i Błąd
CMYK liczą wielkość kropki (przesunięcie) z powierzchni albo krótszego boku
obrazu; wycinek ma inne proporcje niż zdjęcie. Nowe w `uEffectScale`: skala
wysokości, `EffectAreaScale` (dla `Sqrt(W * H)`) i `EffectMinSide` (dla
`Min(W, H)`) — kropka na wycinku jak na całym zdjęciu. Paleta Tworzenia
nadruku liczona z zaznaczenia. Bez zaznaczenia i w makrach bez zmian.

**Efekty przy zaznaczeniu — etap 2, grupa 1: Rozmycie, Wyostrzenie,
Pikselizacja, Obraz olejny na wycinku** (`uEffectScale.pas` — nowy, `fMain.pas`,
`frmBlurDlg.pas`, `frmSharpenDlg.pas`, `frmPixelateDlg.pas`, `frmOleoDlg.pas`) —
promień tych efektów liczony jest z szerokości obrazu (`ScaledRadius`); na
wycinku byłby mniejszy. Wspólna skala `gEffectRefScale` (szerokość zdjęcia /
szerokość wycinka, ustawiana przez `RunOnSelectionCrop` na czas okna, poza tym
1) mnożona w `ScaledRadius` — promień jak na całym zdjęciu, w podglądzie,
podglądzie 100% i wyniku. Bez zaznaczenia i w makrach bez zmian.

**Cofnij kadrowania przywraca zaznaczenie kadru** (`fMain.pas`) — po Cofnij
zaznaczenie znikało i nie dało się poprawić kadru. Teraz kadrowanie zapamiętuje
zaznaczenie; Cofnij tego kadrowania przywraca je z uchwytami (prostokąt
i elipsa jak były, po różdżce/lasso — prostokąt kadru). Kolejne Cofnij usuwa
samo zaznaczenie. Ponów kadrowania — zaznaczenie znika jak przy zmianie wymiarów.

**Efekty przy zaznaczeniu — etap 1: 38 efektów liczonych na wycinku**
(`fMain.pas`) — wspólna procedura `RunOnSelectionCrop`: przy aktywnym
zaznaczeniu okno efektu dostaje prostokąt zaznaczenia ze stałym marginesem
64 px, podgląd pokazuje ten fragment, wynik wraca na miejsce, reszta jak
dotąd. Efekty, których ustawienia nie zależą od wymiarów obrazu: Kontrast,
Jasność, Gamma, Poziomy, Balans bieli, HSB, Wzmocnienie zdjęcia (oba),
Emergo, Kolorowanie, Dwu/Trój/Czterokolor, Sepia, Czarno-biały, Solaryzacja,
Ziarno filmowe, Kontur, Wytłaczanie, Płaskorzeźba, Detekcja krawędzi, Blask,
Posteryzacja, Błędne wywołanie, Szablon, Grawerowanie, Raster punktowy,
Raster krzyżowy, Krzyżowanie, Raster, Kropkowanie, Kostkowanie, Obraz
z kostek, Risografia v3, C64, ZX Spectrum, Game Boy, NES. Statystyki
(poziomy, kolory Dwukoloru itp.) liczone z zaznaczenia. Efekty bez okna
(palety, HAM, Szarość, Negatyw…) bez zmian — jeden szybki przebieg.
Etap 2 (później): efekty z promieniem/kropką/położeniem względem całego
zdjęcia, w tym Błąd CMYK (przesunięcie względem pełnych wymiarów).

**Zamknięcie panelu Zaznaczenie przywraca prostokąt** (`frmSelDlg.pas`) —
różdżka i lasso działały dalej po zamknięciu panelu (kliknięcie tworzyło
zaznaczenie). Teraz kształt wraca do prostokąta: samo kliknięcie nic nie
zaznacza. Aktywne zaznaczenie eliptyczne zostaje (decyzja właściciela).

**Panele Zaznaczenie i Retusz** (`frmSelDlg.pas`, `frmToolsDlg.pas`) — przy obu
otwartych panelach przejście do Zaznaczenia zostawiało gumkę lub pędzel
z Retuszu i nie dało się zaznaczać. Teraz panel, który staje się aktywny,
ustawia swoje narzędzie.

**Kontrola parametrów** (`uParamCheck.pas`) — `System.Types` w `uses`
(podpowiedź kompilatora H2443 przy `Point`).

**Wersja 1.6.0** (`Fotografista.dproj`, `AboutBoxUnit.pas`, `tools/build_msix.cmd`,
`tools/setup_win32.iss`, `tools/setup_win64.iss`,
`instrukcja/skrocona-instrukcja.html`, `instrukcja/skrocona-instrukcja.pdf`,
`packaging/x64/AppxManifest.xml` poza gitem) — numer ustawiony we wszystkich
miejscach (decyzja właściciela: zakres zmian od 1.5.0 to nowe funkcje, nie same
poprawki; 1.5.1 wydana tylko w repozytorium release, symulator RZ370 = 1.7.0).
`check_version.ps1`: zgodne.

## [08-11.2026] — wersja 1.5.1

### Added

**Raster kropkowany w makrach** (`frmPoissonDlg.pas`, `uMacros.pas`, `fMain.pas`) —
krok `POISSON` (rozmiar kropki w dziesiątych częściach % krótszego boku | krzywa
tonalna), panel szczegółów kroku pokazuje oba suwaki jak w oknie. Bez nowych
kluczy i18n (nazwa i napisy suwaków już były). Ziarno losowania jest stałe
(`uPoissonStipple.pas`), więc makro daje ten sam wynik co okno.

**Tworzenie nadruku w makrach** (`frmTshirtDlg.pas`, `uMacros.pas`, `fMain.pas`) —
krok `TSHIRT` (liczba kolorów | raster | mnożnik rozmiaru punktu | min. obszar).
Decyzja właściciela: paleta liczona od nowa na każdym zdjęciu, z miniatury
400 px jak w oknie (`DoTshirt`), a farbami są kolory tej palety, czyli farby
domyślne z chwili otwarcia okna. Farby wybrane ręcznie nie są zapisywane:
makro odtwarza wtedy farby domyślne, nie wybrane. Konsekwencje do opisania
w instrukcji. Bez nowych kluczy i18n.

**Emergo — suwak Rozjaśnienie** (`frmEmergoDlg.pas`, `frmEmergoDlg.dfm`,
`fMain.pas`, `uMacros.pas`, `i18n/*.tsv`, `uI18n.pas`, `tools/i18n_common.ps1`) —
jak w wersji Hollywood (`p_FxLabLumScale`, `image_fx.hws:308`): nad
Intensywnością suwak 0–100, start 100. Udział krzywej Kodaka w jasności:
100 = pełne działanie jak dotąd (wynik bit w bit), mniej = bliżej jasności
oryginału. Krok makra `EMERGO` to intensywność|rozjaśnienie; stare makra
z jednym parametrem działają jak dotąd. Klucz 1237 „Brightening (0-100):”
(tłumaczenia z katalogu Hollywood, klucz 922), limit 1130 → 1131.

### Changed

**Palety Commodore 64** (`uAmiga.pas`) — prawdziwe wartości Pepto i Colodore
w kolejności VIC-II. Dawne tablice nie miały żółtego ani cyjanu, a nazwy palet
były zamienione. Efekt C64 wygląda inaczej, także w istniejących makrach.

**Paleta NES (Nestopia)** (`uAmiga.pas`) — prawdziwa paleta Nestopii
(`pc10Palette` z `NstVideoRenderer.cpp`), 64 wpisy w kolejności PPU, 53 różne
barwy. Dawna tablica miała 56 wpisów z dużą ilością czerni, około 37 barw,
i była przybliżeniem. Efekt NES wygląda inaczej, także w istniejących makrach.

**Tworzenie nadruku — czyszczenie wysp przy włączonym rastrze** (`uTshirt.pas`,
`frmTshirtDlg.pas`) — wyspy były czyszczone po rastrze, a wtedy każda kropka
sita to osobna mała wyspa: większy próg zjadał kropki i zostawały lite plamy.
Teraz `TshirtRender` najpierw buduje mapę farb, na niej czyści małe plamy
(`TshirtClean`, kolor sąsiedniej plamy), a dopiero potem nakłada kropki; krycie
jak dotąd z jasności piksela. Licznik „Usunięte wyspy:” liczy piksele
przemalowane na mapie farb, nie kropki, więc pokazuje mniejsze liczby. Próg 0 i 1
oraz tryb bez rastra bez zmian.

**Skrócona instrukcja — Płynne skalowanie podglądu**
(`instrukcja/skrocona-instrukcja.html`, `instrukcja/skrocona-instrukcja.pdf`) —
w „Oglądaniu” opis opcji z menu Widok: włączona pokazuje wygładzone tony,
wyłączona fakturę kropek rastra; zapisany plik bez zmian. PDF dalej 7 stron.

**Skrócona instrukcja — Komiks**
(`instrukcja/skrocona-instrukcja.html`, `instrukcja/skrocona-instrukcja.pdf`) —
w rozdziale 3 za „Efektami”: cztery style (Ben-Day – czerń, Ben-Day – kolor
z kolorem tuszu, PRL – łagodny, PRL – raster), raster PRL rosnący z
rozdzielczością, dwa podglądy (cały wynik i fragment 100% za kursorem),
wskazówka: przy Ben-Day najpierw Emergo. PDF dalej 7 stron.

**Skrócona instrukcja — makro Tworzenia nadruku**
(`instrukcja/skrocona-instrukcja.html`, `instrukcja/skrocona-instrukcja.pdf`) —
w rozdziale 10 uwaga: makro dobiera paletę na nowo do każdego zdjęcia i używa
farb domyślnych, farby wybrane ręcznie nie są zapamiętywane. PDF dalej 7 stron.

**Znak wodny — błąd przy otwarciu bez tekstu i logo** (`uTitleBar.pas`) —
okno otwierane bez zapamiętanego tekstu i logo (np. za pierwszym razem) ma
wyłączony przycisk OK, a wspólne `TFotoForm.DoShow` ustawiało na nim fokus;
VCL zgłaszało wtedy „Cannot focus a disabled or invisible window”. Fokus trafia
teraz na OK/Zamknij tylko, gdy przycisk może go przyjąć — dotyczy wszystkich
okien.

**Układ okien przy 12 pt i długich językach** (`frmResizeDlg.pas`,
`frmResizeCropDlg.pas`, `frmCrossProcessDlg.pas`, `frmTshirtDlg.pas`,
`frmStereogramDlg.pas`, `frmContrastDlg.pas`, `frmDistortDlg.pas`,
`frmFileInfoDlg.dfm`, `frmWaterRippleDlg.pas`) — znalezione kontrolą układu
w działającym programie (afrykanerski i niemiecki, 12 pt):
- Zmiana rozmiaru, Kontrast, Tworzenie nadruku: wysokość przełączników i pól
  wyboru z czcionki (ucinało dół liter);
- Dopasuj do rozmiaru z przycięciem: przycisk Full HD na wysokość obu pól,
  pole Wysokość nie wychodzi już poza panel;
- Błędne wywołanie i Fala na wodzie: ramka wyboru poszerza się (razem z oknem),
  gdy najdłuższa pozycja nie mieści się w kolumnie;
- Tworzenie nadruku: szerokość napisu farby liczona z przetłumaczonego tekstu
  (po niemiecku i polsku ucinało ostatnią cyfrę);
- Stereogram: pole Losowy zasiew nie nachodzi na pole liczby;
- Zniekształcenie biegunowe: odczyt mieści „100%”; Informacje o pliku: przycisk
  Zamknij 25 px.

**Kontrola układu, etap 2 — tylko build Debug** (`fMain.pas`) — w menu Pomoc
pozycja „Kontrola układu – otwórz po kolei wszystkie okna”: klika 96 pozycji
menu z oknami (bez Testu wydajności), każde okno zamyka przez Anuluj, wynik
w `kontrola_ukladu.txt`. Bez klucza i18n, bez wpływu na wersję sklepową.

**Stereogram — podgląd po zmianie zasiewu** (`frmStereogramDlg.pas`,
`frmStereogramDlg.dfm`) — przełączenie „Losowy zasiew” i wpisanie liczby
zasiewu nie odświeżały podglądu, a OK liczył już z nowym ustawieniem: podgląd
pokazywał inny wzór niż wynik. Teraz obie kontrolki przeliczają podgląd.

**Kontrola parametrów — tylko build Debug** (`uParamCheck.pas`, `fMain.pas`,
`uLayoutCheck.pas`) — w menu Pomoc pozycja „Kontrola parametrów – zmień po
kolei każdą kontrolkę”: to samo przejście po oknach, ale w oknie z podglądem
przed Anuluj zmieniane są po kolei suwaki, pola wyboru, przełączniki i listy;
porównanie pikseli podglądu z ekranu, wynik w `kontrola_parametrow.txt`.
Gdy podgląd się nie zmienia — druga próba z pozostałymi suwakami na 3/4
zakresu. Pomija okna z wyłączonym OK (np. Znak wodny bez logo i tekstu);
kontrola układu nie zgłasza już celowo wyższych przycisków Full HD.
Znalazła błąd Stereogramu (wyżej). Bez wpływu na wersję sklepową.

**Wersja 1.5.1** (`Fotografista.dproj`, `AboutBoxUnit.pas`, `tools/build_msix.cmd`,
`tools/setup_win32.iss`, `tools/setup_win64.iss`,
`instrukcja/skrocona-instrukcja.html`, `instrukcja/skrocona-instrukcja.pdf`,
`packaging/x64/AppxManifest.xml` poza gitem) — numer ustawiony we wszystkich
miejscach, w dproj dodane `VerInfo_Release` = 1. `check_version.ps1`: zgodne.

## [31-10.2026] — wersja 1.5.0

### Added

**Usuń czerwone oczy** (`uDistort.pas`, `fMain.pas`, `fMain.dfm`, `i18n/*.tsv`,
`uI18n.pas`, `tools/i18n_common.ps1`) — nowa pozycja w Narzędziach, bez okna: działa
na zaznaczeniu źrenicy, każde oko to osobne cofanie. Kolor odbłysku odczytywany
z zaznaczenia, więc obejmuje też zwierzęta, ale tylko eksperymentalnie: na kocie
z próbki zostaje cienka obwódka. Bez makra. Klucze 1235–1236, limit 1128 → 1130.

**Rybie oko** (`uDistort.pas`, `frmDistortDlg.pas`, `fMain.pas`, `fMain.dfm`,
`uMacros.pas`, `i18n/*.tsv`, `uI18n.pas`, `tools/i18n_common.ps1`) — nowa pozycja
w Zniekształceniach. Stara pozycja „Rybie oko” w Biegunowej nim nie była, a Beczka
nawet przy dużej sile go nie daje. Suwak Siła 0–100% (kąt do 75°)
i kratka Koło: bez niej narożniki zostają na miejscu, a Siła 0 nic nie zmienia; z nią
koło wpisane w krótszy bok na czarnym tle (co poza nim, wypada), widoczne także przy Sile 0. Krok makra `FISHEYE` (siła|koło). Klucze 1231–1234, limit
1124 → 1128.

**Usuń tło — próbka w oddaleniu od narożnika** (`frmUsunTloDlg.pas`,
`frmUsunTloDlg.dfm`, `fMain.pas`, `i18n/*.tsv`, `uI18n.pas`,
`tools/i18n_common.ps1`) — kratka „Próbka w oddaleniu od narożnika”, domyślnie
wyłączona, i suwak Odległość 1–25% krótszego boku. Kolor brany ze średniej bloku
na przekątnej od wybranego narożnika i z tego bloku rusza wypełnianie, więc
nietypowy narożnik go nie zatrzymuje. Blok odpowiada 5×5 pikselom zdjęcia,
w podglądzie najmniej 1 piksel, więc na dużym zdjęciu obejmuje więcej (Vermeer:
około 7×7). Na podglądzie ramka w miejscu próbki, większa od samego bloku, żeby
była widoczna.
Ustawienia pamiętane do zamknięcia programu, jak narożnik i tolerancja. Przy
wyłączonej kratce bez zmian. Klucze 1224–1225, limit 1152 → 1154.

**Następne i poprzednie zdjęcie z folderu** (`fMain.pas`, `fMain.dfm`,
`frmShortcutsDlg.pas`, `i18n/*.tsv`, `uI18n.pas`, `tools/i18n_common.ps1`) —
Plik → Następne zdjęcie (PageDown) i Poprzednie zdjęcie (PageUp), bez
przechodzenia przez okno Otwórz:
- pliki z tych samych rozszerzeń co okno Otwórz (`GetImageFilter`), kolejność
  jak w Eksploratorze (`StrCmpLogicalW`, IMG_2 przed IMG_10),
- na końcu folderu pozycja wyszarzona, bez zawijania; wyszarzona też dla
  obrazu ze schowka, który nie ma folderu,
- pasek stanu podaje pozycję przed nazwą, np. „12/48  IMG_0610.JPG”,
- przeglądane zdjęcia nie trafiają na listę ostatnich plików,
- plik usunięty z folderu jest pomijany; po pliku, którego nie da się wczytać,
  kolejne naciśnięcie idzie dalej.
Klucze 1220–1223, limit 1148 → 1152; skróty dopisane w oknie Skróty klawiszowe.

**Znak wodny** (`uWatermark.pas`, `frmWatermarkDlg.pas`, `frmWatermarkDlg.dfm`,
`fMain.pas`, `fMain.dfm`, `uMacros.pas`, `uPrefs.pas`, `Fotografista.dpr`,
`Fotografista.dproj`, `i18n/*.tsv`, `uI18n.pas`) — nowa pozycja Narzędzia →
Znak wodny…:
- tekst (czcionka, kolor, cień pod tekstem) albo logo PNG z przezroczystością,
- położenie: 9 kotwic (rogi, środki krawędzi, środek) albo „Powtórz na całym
  zdjęciu” – znak ukośnie (30°), co drugi rząd przesunięty o pół kroku,
- wielkość i margines w % krótszego boku zdjęcia (ten sam wygląd na każdej
  rozdzielczości i w podglądzie), krycie 10–100%,
- okno: kontrolki z lewej, podgląd z prawej, pod nim Położenie; układ z
  czcionki,
- ostatnie ustawienia zapamiętane (`[Tools] Watermark`, Base64 z UTF-8, bo
  `TIniFile` zapisuje ANSI); krok makra `WATERMARK` – Przetwarzanie wsadowe
  podpisuje całą serię (logo czytane z pliku przy każdym kroku).
Klucze 1205–1214 (9 języków), limit 1133 → 1143; PL klucza 315 „Krycie” →
„Krycie:” (dwukropek jak w innych językach; klucz używany tylko tutaj).
Panel szczegółów kroku w Zarządzaniu makrami pokazuje tekst albo nazwę pliku
logo, położenie, wielkość, margines, krycie i cień zamiast surowych parametrów
(`uMacros.pas`, `WatermarkMacroDetails`). Klucze 1215–1219 (środki krawędzi
i środek), limit 1143 → 1148.

**Linoryt** (`uLinocut.pas`, `frmLinocut2Dlg.pas`, `frmLinocut2Dlg.dfm`,
`frmLinocutDlg.pas`, `fMain.pas`, `fMain.dfm`, `uMacros.pas`,
`Fotografista.dpr`, `Fotografista.dproj`, `i18n/*.tsv`, `uI18n.pas`,
`tools/i18n_common.ps1`) — nowy efekt w Efektach, w dawnym miejscu
Linorytu (między kreskami za „Przesunięcie CMYK...”). Duże, gładkie
płaszczyzny czerni i bieli o ostrych krawędziach, jak wycięte dłutem.
Przebieg dopracowany w prototypie (`tools\tmp\linoryt\wektor.py`, Vermeer
i katedra): obraz zmniejszony do 100–640 px na dłuższym boku (suwak
„Uproszczenie” 1–10, domyślnie 6 ≈ 340 px) — to zmniejszenie decyduje, co
zostaje; szarość, CLAHE 6×6 (miejscowe wyrównanie tonów, bez niego jasne
zdjęcia traciły szczegóły), kroki Progu (rozmycie 3, wyostrzenie 6, próg
z suwaka; wspólne `SharpenFixedRadius`), usunięcie plam i dziurek mniejszych
niż suwak „Min. powierzchnia (px):” (0–50 px obrazu roboczego, domyślnie 3;
licznik „Usunięte wyspy:” — oba napisy jak w Tworzeniu nadruku),
obrys plam po krawędziach pikseli, narożniki od 60° zostają ostre, reszta
wygładzona, wypełnienie Graphics32 (`PolyPolygonFS`) w pełnej rozdzielczości
i próg do czystej czerni/bieli. Kształty liczone raz po zmianie suwaka;
podgląd i fragment 1:1 rysowane z nich, pełny obraz pasami po 512 wierszy.
Makro `LINOCUT2` (próg|uproszczenie|min. powierzchnia; brak trzeciego =
domyślne 3). Klucze „Linoryt...”/„Linoryt” (81,
297) wróciły do użytku; nowe 1194 „Simplification:” i 1195 podpowiedź
„Linocut - large shapes with smooth cut edges” w 9 katalogach; limit
walidatora 1122 → 1124. Odrzucone po drodze (kontur z krawędzi, kreski
i wióry) — w `ZADANIA.md`.

**Karta graficzna — „Korzystaj z karty graficznej tam, gdzie to możliwe”**
(`uPrefs.pas`, `frmPerformanceDlg.pas`, `frmPerformanceDlg.dfm`,
`uMediaFoundation.pas`, `uVideoWriter.pas`, `frmTimelapseDlg.pas`,
`i18n/*.tsv`, `uI18n.pas`, `tools/i18n_common.ps1`) — pole w Ustawienia →
Wydajność, domyślnie włączone (`Prefs.UseGPU`, sekcja Performance). Dziś
dotyczy zapisu Timelapse do MP4: Sink Writer dostaje
`MF_READWRITE_ENABLE_HARDWARE_TRANSFORMS = TRUE` (`mfreadwrite.h:2071`;
domyślnie Media Foundation nie używa koderów sprzętowych), więc Windows może
wybrać koder karty (Intel Quick Sync, NVIDIA NVENC, AMD VCE/VCN). Gdy kodera
nie ma (brak sprzętu, sterownik zastępczy, maszyna wirtualna) albo odrzuci
rozmiar czy ustawienia (GOP 1, tryb jakości), zapis po cichu wraca do kodera
programowego jak dotąd (dalej H.264, potem WMV). Błąd karty w trakcie zapisu
klatek nie jest przechwytywany — kończy się komunikatem jak każdy błąd zapisu.
Nowy klucz 1196 w 9 katalogach; limit walidatora 1124 → 1125.
Pod polem opis, co karta faktycznie robi: „Koder wideo karty graficznej:
<nazwa od sterownika>” (każdy koder w osobnej linii) albo „Brak sprzętowego
kodera wideo (wideo kodowane przez procesor)” — `HardwareH264EncoderNames`
w `uMediaFoundation.pas` (`MFTEnumEx`, `mfapi.h:2038`, z
`MFT_ENUM_FLAG_HARDWARE` i wyjściem H.264; nazwa z
`MFT_FRIENDLY_NAME_Attribute`, `mftransform.h:1648`; `IMFActivate`
i `MFT_REGISTER_TYPE_INFO` z `mfobjects.h`). Ramki okna Wydajność dostają
szerokość najszerszej linii — wcześniej były węższe od pola wyboru i zostawał
pusty pas po prawej. Klucze 1199–1200; limit 1127 → 1129.
Po zapisie Timelapse pasek stanu podaje koder, który faktycznie zapisał film,
np. „Timelapse (NVIDIA H.264 Encoder MFT): 29,483 s” albo „Timelapse (koder
programowy): …” — `TVideoWriter.QueryEncoderInfo` (`uVideoWriter.pas`):
`IMFSinkWriter.GetServiceForStream` z `GUID_NULL` pyta koder strumienia
(MS Learn, Remarks), `IMFTransform.GetAttributes` (`mftransform.h:256`);
sprzętowy = obecny `MFT_ENUM_HARDWARE_URL_Attribute` (`mftransform.h:1647`,
MS Learn „Hardware MFTs”), nazwa z `MFT_FRIENDLY_NAME_Attribute`, w zapasie
producent z `MFT_ENUM_HARDWARE_VENDOR_ID_Attribute` (`:1633`; 10DE NVIDIA,
8086 Intel, 1002/1022 AMD). Wcześniej użyty koder trzeba było zgadywać
z Menedżera zadań. Klucze 1201–1202 („software encoder”, „hardware encoder”);
limit 1129 → 1131.
Pomiar właściciela (laptop Intel + NVIDIA): bez wpisu w ustawieniach grafiki
Windows zapis szedł koderem Intela, a ustawienie „Wysoka wydajność” trzeba było
dodawać ręcznie — dla zwykłego użytkownika nie do zrobienia. Teraz program sam
wskazuje wydajną kartę: `CreatePerformanceD3DManager` (`uVideoWriter.pas`)
wybiera kartę DXGI z największą własną pamięcią graficzną (bez programowej;
`IDXGIFactory6` z wyborem wg wydajności nie ma w `Winapi.DXGI`), tworzy na
niej urządzenie D3D11 (`D3D11_CREATE_DEVICE_VIDEO_SUPPORT`, `d3d11.h:15011`)
z ochroną wielowątkową i menedżer `IMFDXGIDeviceManager` (`mfobjects.h:6555`;
`MFCreateDXGIDeviceManager` przez `GetProcAddress`, bo tylko Windows 8+),
przekazany przez `MF_SINK_WRITER_D3D_MANAGER` (`mfreadwrite.h:1207`).
Łańcuch zabezpieczeń: sprzętowy na wskazanej karcie → sprzętowy wybrany przez
Windows → programowy H.264 → WMV.
Nazewnictwo dla użytkownika (wcześniej okno pokazywało kodery NVIDIA/Intel,
a pasek „Microsoft AVC DX12 Encoder HMFT” — koder pośredniczący Windows, którego
nie było na liście): okno Wydajność pokazuje karty z listy Windows (DXGI),
pierwsza z dopiskiem „(używana)” przy włączonym polu — ta sama reguła wyboru co
przy zapisie (`EnumPerformanceAdapters`, `GraphicsAdapterNames`); pasek stanu
„Timelapse (karta graficzna): …” albo „(procesor)” — z atrybutu sprzętowego
faktycznie użytego kodera. Klucze 1199/1201/1202 (z tego samego dnia,
niewydane) zmienione na „Graphics card:”, „processor”, „graphics card”; nowy
1203 „in use”; limit 1131 → 1132.

### Removed

**Stare kroki makr Dystorsji, Łuku i Wiru** (`uDistort.pas`, `fMain.pas`,
`uMacros.pas`, `i18n/*.tsv`, `uI18n.pas`, `tools/i18n_common.ps1`) — kroki `BARREL`,
`ARC` i `SWIRL` z numerem wariantu, ich kod i klucze 324–341 usunięte, limit
1156 → 1138. Decyzja właściciela: program nie ma jeszcze użytkowników, więc zgodność
ze starymi makrami nie ma znaczenia. Zapisane makro z takim krokiem ten krok pomija,
a na liście pokazuje jego kod zamiast nazwy.

### Changed

**Powiększanie względem środka widoku** (`fMain.pas`) — powiększanie i pomniejszanie
przeskakiwało do lewego górnego rogu: pozycję suwaków ustawiano przed zmianą ich
zakresu, a `UpdateLayout` stawiał obraz w (0,0). Teraz punkt ze środka widoku
zostaje w środku. Kółko myszy powiększa względem punktu pod kursorem. Cofnij i Ponów zmieniające rozmiar obrazu
(np. kadrowanie) dopasowują go do okna, tak samo jak samo kadrowanie.

**Skrócona instrukcja — uzupełniona o 1.5.0** (`instrukcja/skrocona-instrukcja.html`,
`instrukcja/skrocona-instrukcja.pdf`) — nowe rozdziały: Zniekształcenia z typowymi
ustawieniami (mała planeta, tunel, kalejdoskop, rozeta, pierścień, rybie oko), Znak
wodny, Usuwanie tła; przeglądanie zdjęć z folderu, skróty PageDown i PageUp, pytanie
o niezapisane zmiany. Poprawione nieaktualne: 37 motywów, tryb automatyczny, nazwa
ustawienia zmniejszania zdjęć. PDF ma teraz 7 stron.

**Dystorsja biegunowa — suwaki zamiast listy** (`uDistort.pas`, `frmDistortDlg.pas`,
`fMain.pas`, `uMacros.pas`, `i18n/*.tsv`, `uI18n.pas`, `tools/i18n_common.ps1`) —
12 pozycji to były tylko kombinacje kąta i promieni, a nazwy mówiły co innego
(„Rybie oko” i „Wir” nimi nie były). Teraz: Kąt 15–720°, Promień 10–200%, Otwór
0–90%, Obrót ±180° i kratka Na lewą stronę (bez niej dół zdjęcia w środku, jak mała
planeta). Start od Kąta 180°, bo jest symetryczny; przy 360° widać szew. Brzegi:
odbicie lustrzane. Krok makra `POLAR` to teraz kąt|promień|otwór|obrót|na lewą
stronę, stare kroki dadzą inny wynik. Klucze 1228–1230; usunięte 348–354, 356, 357,
688, 689; limit 1132 → 1124. To ostatnia lista zniekształceń: usunięte też wspólne
okno z listą (`ShowDistortDlg`).

**Fale wodne — wzór jak w wersji Hollywood, suwaki zamiast listy** (`uDistort.pas`,
`frmWaterRippleDlg.pas`, `frmWaterRippleDlg.dfm`, `fMain.pas`, `uMacros.pas`,
`i18n/*.tsv`, `uI18n.pas`, `tools/i18n_common.ps1`) — port Delphi miał własny wzór
z wykładniczym zanikiem, więc fale były słabe i kończyły się blisko źródła, a „Gęste”
były prawie niewidoczne. Wzór odtworzony z wyniku `WaterRippleBrush` w Hollywood
(na zdjęciu 1920×1080: korelacja 0,81 i niemal ten sam wygląd). Hollywood ma siłę
zależną od rozdzielczości; tu jest ułamkiem dłuższego boku z tamtego zdjęcia, żeby
podgląd i wynik wyglądały tak samo. Sześć pozycji listy zastępują: Źródło (Środek
albo jeden z czterech narożników, 10% od krawędzi), Siła 0–200% (100% = wygląd
z Hollywood, 0 = bez zmian) i Gęstość 3–60 fal na dłuższym boku. Brzegi: odbicie
lustrzane. Krok makra `WATERRIPPLE` to teraz źródło|siła|gęstość, stare kroki dadzą
inny wynik. Klucze 342–347 usunięte, limit 1138 → 1132.

**Wir — suwaki Kąt i Promień zamiast listy** (`uDistort.pas`, `frmDistortDlg.pas`,
`fMain.pas`, `uMacros.pas`) — sześć pozycji zastępuje suwak Kąt od -360° do +360°
(plus i minus to dwa kierunki, 0 bez zmian). Nowy suwak Promień 10–300%: 100% to
koło wpisane w krótszy bok, jak dotąd, mniej skręca tylko środek obrazu, więcej
sięga narożników i dalej (Vermeer: narożniki przy około 175%). Miejsca, gdzie
skręcenie sięga poza zdjęcie, wypełnia odbicie lustrzane. Wzór skręcenia bez zmian;
dawne pozycje to te same kąty przy Promieniu 100%. Naprawione przy okazji: ostatnia
kolumna i ostatni wiersz obrazu były czarne (`GetPixelBilinear`). Nowy krok makra
`SWIRL2` (kąt|promień). Bez nowych kluczy. Suwaki w oknach Dystorsji, Łuku i Wiru niższe, żeby
etykiety stały na wysokości toru.

**Dystorsja łukowa — jeden suwak, cały łuk w kadrze** (`uDistort.pas`,
`frmDistortDlg.pas`, `fMain.pas`, `uMacros.pas`) — sześć pozycji zastępuje suwak
Kąt od -180° do +180°: plus to łuk w górę, minus w dół, 0 bez zmian (OK wtedy nic
nie robi). Stary wzór trzymał środek łuku pod obrazem na płótnie tej samej
wielkości, więc końce łuku wypadały poza kadr, a „obrót” wyprowadzał obraz
z płótna. Teraz cały łuk jest wpasowany w płótno (`ApplyArcFit`): rozmiar pliku bez
zmian, ale obraz maleje przy dużym kącie (Vermeer: 48% przy 45°, 29% przy 180°),
wokół czarne tło. Pełne koło należy do Dystorsji biegunowej. Nowy krok makra
`ARC2` (kąt).

**Dystorsja — suwak zamiast listy** (`uDistort.pas`, `frmDistortDlg.pas`,
`fMain.pas`, `uMacros.pas`, `i18n/*.tsv`, `uI18n.pas`, `tools/i18n_common.ps1`) —
sześć pozycji (słaba, średnia, mocna beczka i poduszka) zastępuje jeden suwak od
Beczki przez 0 do Poduszki. Wzór bez zmian, dawne pozycje to -25, -60, -100, +25,
+60, +100. Okno startuje od 0; przy 0 OK niczego nie zmienia. Nowy krok makra
`LENSDIST` (siła). Puste
miejsca przy poduszce i czarna ostatnia kolumna i wiersz wypełnione odbiciem
lustrzanym, jak w Wirze. Klucze
1226–1227, limit 1154 → 1156; PL klucza 89 „Dystorsja beczkowa...” → „Dystorsja...”.

**Prostowanie — suwak co 0,1°** (`frmStraightenDlg.pas`, `frmStraightenDlg.dfm`,
`fMain.pas`, `uMacros.pas`) — suwak miał tylko całe stopnie, więc zdjęcia
przekrzywionego np. o 0,7° nie dało się wyprostować dokładnie. Zakres bez zmian
(±10°), krok 0,1°; strzałki na klawiaturze przesuwają o jeden krok. Makro
`STRAIGHTEN` zapisuje kąt z kropką, stare makra (całe stopnie) działają jak
dotąd.

**Pliki LBM 24-bitowe — czarna plansza** (`uILBM.pas`) — plik Deep ILBM
(24 plany, bez palety, np. zapisany wersją Hollywood) otwierał się bez komunikatu
jako czarny obraz, bo piksele czytane były jako indeksy nieistniejącej palety.
Teraz plany 0–7, 8–15 i 16–23 to kanały R, G, B; przy 32 planach alfa jest
pomijana. Kod plików z paletą, EHB i HAM bez zmian. Właściciel zgłosił czarną
planszę także przy pliku 3-planowym z paletą (Adaś_2.lbm). Po tej zmianie oba pliki
otwierają się dobrze, ale zmiana nie obejmuje 3 planów, a analiza pliku nie
wyjaśnia, skąd czerń przy tym drugim – przyczyna nieustalona.

**Wersja 1.5.0** (`Fotografista.dproj`, `AboutBoxUnit.pas`, `tools/build_msix.cmd`,
`tools/setup_win32.iss`, `tools/setup_win64.iss`,
`instrukcja/skrocona-instrukcja.html`, `instrukcja/skrocona-instrukcja.pdf`,
`packaging/x64/AppxManifest.xml` poza gitem) — numer ustawiony we wszystkich
miejscach. `check_version.ps1`: zgodne.

**Risografia v2 — nowy wygląd mało nasyconych partii** (`uRiso.pas`) — na ciemnym tle
powiększonego JPEG-a powstawały duże prostokątne plamy różnej jasności i koloru.
W ciemnym pikselu barwa jest niestabilna: różnica o 1 poziom kanału obraca ją
o kilkanaście stopni, np. (21,18,25) H=266, (22,17,24) H=283, a od barwy zależy
dobór farb i wielkość kropki. Teraz piksel o różnicy kanałów poniżej 20/255
trafia w całości do najciemniejszej farby palety. Bloków jest mniej, ale nie
znikają na każdym zdjęciu, a ciemne partie robią się jednolite i ciemniejsze
(zdjęcie 1920×1080 z ciemnym drewnem: zmienione 23,5% pikseli). Próg działa też
w jasnych tonach, więc na zdjęciach bez czerni mogą pojawić się ciemne plamy
i szare łaty o ostrych krawędziach; zostawione świadomie, dalsze strojenie
niewarte nakładu. To zmiana wyglądu efektu, nie sama poprawka błędu: warunek nie
sprawdza jasności (`uRiso.pas:305`), więc na Vermeerze całe tło i część chusty,
policzka oraz ramienia są jednolicie w najciemniejszej farbie. Decyzja właściciela
z 31.10.2026: zostaje. Odwzorowanie urządzenia to osobny, planowany symulator. Symulacja starej wersji zgodna bit
w bit z wynikiem programu (`tools/tmp/riso2/sim.py`). Risografia v1 i v3 bez
zmian.

**Niezapisane zmiany — pytanie przed każdym wczytaniem** (`fMain.pas`) —
Otwórz, lista ostatnich plików i przeciągnięcie pliku na okno wczytywały nowy
obraz bez pytania, więc niezapisany efekt przepadał razem z historią Cofnij.
Teraz wszystkie te drogi i Następne/Poprzednie zdjęcie pytają jak Zamknij
(`ConfirmUnsavedChanges`, wspólne z Zamknij); Anuluj zostawia obecny obraz.

**Usuń tło — wynik zgodny z podglądem** (`frmUsunTloDlg.pas`) — na pełnym
zdjęciu wypełnianie brało dużo mniej niż pokazywał podgląd, a przy jasnym
pikselu w rogu (Vermeer, „Góra-lewo”: róg (79,80,98) przy tle ~(35,38,38))
stawało w samym rogu. Kolor startu był brany z jednego piksela narożnika;
w podglądzie 400 px ten piksel to już średnia kilku. Teraz kolor startu to
średnia R, G, B z kwadratu w rogu wielkości jednego piksela podglądu (7×7 na
zdjęciu 1861×2663; w podglądzie 1×1, czyli jak dotąd), a wypełnianie startuje
z każdego piksela kwadratu mieszczącego się w tolerancji. Podgląd zmniejszany
z uśrednianiem (`StretchBlt` z HALFTONE zamiast `Canvas.StretchDraw`, który
przestawia na `STRETCH_DELETESCANS`). Pomiar skryptem
(`tools\tmp\usuntlo_pomiar.py`, tolerancja 32/48/64): podgląd 45/80/83%,
wynik było 0/0/0%, jest 44/80/83%. Mediana zamiast średniej brała więcej niż
podgląd (71% przy 32). Potem okazało się, że sam procent nie wystarcza: na surowych
pikselach wypełnianie przeciekało cienkimi ścieżkami w ciemne partie postaci
i rozbijało się na pęknięciach farby, czego podgląd nie pokazywał. Teraz wynik
powstaje z maski podglądu (`FloodFromPreview`): ta sama procedura na tej samej
kopii co w oknie, wnętrze obszaru usuwane w całości, a w pasie jednej komórki
podglądu przy granicy o krawędzi decydują piksele zdjęcia i tolerancja.
Symulacja na Vermeerze: tolerancja 13 — podgląd 30,5%, wynik 30,3%, wcześniej
37,3% z wejściem w szyję i chustę. Zdjęcia nie większe od podglądu bez zmian.

**Pasek stanu — szerokości paneli z tekstu** (`fMain.pas`) — panele nazwy,
wymiarów, głębi i powiększenia miały stałe 300/110/70/55 px z `.dfm`, więc
długa nazwa pliku i wymiary czterocyfrowe przy większej czcionce były ucinane
na granicy panelu. Teraz `FitStatusPanels` liczy szerokość każdego z tekstu
(+ dwie szerokości „W”), puste panele mają 0; nazwa najwyżej 1/3 paska,
dłuższa skracana wielokropkiem w środku (początek i rozszerzenie zostają
czytelne; pełna nazwa na pasku tytułu). Wołane po każdym `UpdateStatusBar`
i po napisie „Nagrywanie makra...”.

**Okna Otwórz i Zapisz jako — rozciąganie** (`fMain.pas`) — przy aktywnym
motywie VCL Delphi pokazuje stare okno plików (`Vcl.Dialogs.pas:2600`), które
bez `ofEnableSizing` nie ma chwytaków i zawsze ma ten sam rozmiar; program
nadpisywał domyślne opcje i tę gubił. Teraz okna dają się rozciągać, a Windows
pamięta rozmiar i położenie między uruchomieniami.

**Cofnij i Ponów — widok zostaje w miejscu** (`fMain.pas`) — przy
powiększonym i przewiniętym obrazie każde Cofnij/Ponów przestawiało widok do
lewego górnego rogu (`UpdateLayout` stawia obraz w (0,0)), więc nie dało się
porównywać efektów na tym samym fragmencie. Teraz `UpdateLayout` tylko przy
zmianie rozmiaru obrazu (np. cofnięcie kadrowania); przy tym samym rozmiarze
samo odrysowanie, jak po nałożeniu efektu.

**Płynne skalowanie podglądu — raster bez mory przy 60–100%** (`uMipMap.pas`,
`fMain.pas`) — wygładzanie podglądu rastra (Risografia, Sitodruk, Nadruk)
działało tylko poniżej 60% powiększenia (`MinZoomForL0`); od 60% do 100%
rysowane było ostre źródło. Zdjęcie zmniejszone przy otwieraniu do Full HD
lub 4K mieści się w oknie przy ~80–90%, więc mimo włączonego wygładzania
widać było morę. Teraz w tym zakresie podgląd rysuje rozmytą
pełnowymiarową kopię źródła (`TMipPyramid.SoftLevel0`), w dwóch pasmach:
80–100% promień 1.2, 60–80% promień 1.8. Kopia liczona dopiero przy wejściu
w pasmo, w pamięci jedna naraz. Bez zmian: zwykłe zdjęcia, 100% i więcej,
poniżej 60%, wynik efektu i zapisany plik.

**Maksymalna rozdzielczość robocza — zmniejszanie z uśrednianiem**
(`uImageIO.pas`) — `ApplyMaxResolution` ustawiał HALFTONE, ale rysował przez
`Canvas.StretchDraw`, a `TBitmap.Draw` przestawia tryb na
`STRETCH_DELETESCANS` (`Vcl.Graphics.pas:8448-8460`): przy otwarciu zdjęcia
jako 4K/Full HD/SVGA brana była co n-ta kolumna i wiersz bez uśredniania
(mora na drobnych wzorach, schodki). Teraz `StretchBlt` z HALFTONE wprost —
jak `HalftoneStretch` w podglądzie.
Nazwa w oknie Wydajność (`frmPerformanceDlg.pas`, `frmPerformanceDlg.dfm`):
„Maksymalna rozdzielczość robocza:” → „Zmniejszaj zdjęcia przy otwieraniu
do:” (klucz 685, używany tylko tu, 9 języków); pierwsza pozycja „Oryginał
(bez zmniejszania)” — nowy klucz 1204 zamiast współdzielonego 361 „Original”
(używanego też w Mieszaniu efektów, Kafelkowaniu i Timelapse); limit
1132 → 1133.

**Właściwości pliku .exe** (`Fotografista.dproj`) — we wszystkich kompilacjach
(Release i Debug, Win32 i Win64) prawa autorskie były puste, a język
„Angielski (Stany Zjednoczone)”; Debug miał do tego wersję 1.0.0.0 (przy
wydaniu 1.4.0 zmieniono tylko Release). Teraz w czterech konfiguracjach
`LegalCopyright=© 2026 Adam Bogumił Mierzwa`, `VerInfo_Locale` 1045 (polski),
Debug 1.4.0.0 jak Release. `check_version.ps1`: zgodne.

**Pasek stanu — wysokość z czcionki** (`fMain.pas`) — `Height = 22` z `.dfm`
zostawał przy każdej czcionce, więc przy 12 pt tekst był lekko ucinany.
Systemowy pasek dopasowałby się sam przy `WM_SIZE`, ale VCL ten komunikat
połyka (`Vcl.ComCtrls.pas:7902-7907`, żeby pasek nie przesuwał się wbrew
`Align`) i niczego nie liczy w zamian. Nowe `FitStatusBarHeight`: wysokość
tekstu + 1/3 na obramowanie, min. 22 px; wołane przy starcie, w podglądzie
okna Interfejs, po OK i po Anuluj. Przy otwartym zdjęciu po zmianie wysokości
dopasowanie zdjęcia jak w `FormResize` (pole obrazu maleje bez zdarzenia
zmiany rozmiaru okna).

**Nazwy operacji zgodne z menu — grupa A** (`fMain.pas`, `uMacros.pas`,
`frmRastrCmykDlg.dfm`, `frmBlendDlg.pas`, `i18n/*.tsv`, `uI18n.pas`,
`tools/i18n_common.ps1`) — zestawienie skryptem (`tools\tmp\menu_vs_nazwy.py`):
180 pozycji menu vs nazwa zgłaszana do paska stanu i Cofnij, 30 różnic;
poprawione trzy błędne:
- Raster CMYK: pasek, Cofnij, etykieta makra i tytuł okna miały wielokropek
  z menu („Raster CMYK...”); nowy klucz 1197 „Raster CMYK” (= 1020 bez
  wielokropka) w 9 katalogach; limit walidatora 1125 → 1126.
- Podczerwień fałszywobarwna: na pasku, w Cofnij, w makrach i na liście
  Mieszania efektów było skrócone „Podczerwień” (klucz 390) — teraz napis
  z menu (65); mapa nazw makr (`MacroCodeForOpName`) zmieniona razem z nim,
  zapisane makra bez zmian (kod `FALSEIR`).
- NES: „NES — Nestopia” → „NES (Nestopia)” jak menu i tytuł okna (749).
Grupy B i C (pozostałe 27): nazwy na pasku stanu i w Cofnij były skrótami
z czasów Hollywood (mniejsze ekrany Amigi), np. „Paleta WB 1.x”,
„Kadrowanie”, „HAM6”, „Commodore 64”, a po angielsku inne słowa niż w menu
(„Cross process” przy „Incorrect development”). Teraz 24 efekty zgłaszają
pełną nazwę z menu (istniejące klucze bez wielokropka; skrypt
`tools\tmp\pelne_nazwy_fmain.py` podmienia tylko w handlerze danej pozycji,
w „Przywróć oryginał” także etykietę Cofnij). MagicWB: nowy klucz 1198
„MagicWB palette (8 colors)” (= 100 bez wielokropka); limit 1126 → 1127.
`uMacros.pas`: etykiety kroków (`cMacroLabels`) i mapa nazw (`cOpMap` — WB1,
WB2, HAM6, HAM8 nagrywane po nazwie operacji) zmienione razem, zapisane makra
bez zmian (kody). Zostają tylko oba warianty Tła Amigi — po polsku identyczne,
po angielsku różnica wielkości litery („Background”/„background”).

**Risografia v1 — nazwa na pasku stanu i w Cofnij** (`fMain.pas`) — było samo
„Risografia” (`T('Risograph')`), choć v2 i v3 mają wersję; teraz istniejący
klucz „Risograph v1” (936). Makro bez zmian (kod `RISO1` z okna).

**Timelapse — czas na pasku stanu** (`frmTimelapseDlg.pas`, `fMain.pas`) — po
zapisie filmu pasek stanu nie podawał czasu (Timelapse nie zmienia obrazu, więc
nie przechodził przez `FinishEffect`). `RunTimelapse` mierzy teraz eksport od
startu do zamknięcia pliku, przed oknem podsumowania, i `fMain` wpisuje
„Timelapse: X s” przez `SetOperationInfo`. Przy pokazie, anulowaniu albo braku
zdjęć czasu nie ma. Istniejący klucz „Timelapse”.

**Timelapse — okno postępu ucinało nazwy plików** (`frmTimelapseDlg.pas`) —
szerokość etykiety liczona z „Przetwarzanie... 0/0”, więc „IMG_0610.JPG
(12/192)” kończyło się wielokropkiem. `TProgressForm.FitToNames` mierzy przed
pokazaniem okna najdłuższą nazwę z licznikiem i dopasowuje okno raz (bez
skakania w trakcie); limit połowy szerokości ekranu, dalej wielokropek.
Przyczyna ucinania (także ogonków liter w przycisku Anuluj przy 12 pt): okno
tworzone w kodzie (`CreateNew`) dostaje czcionkę programu dopiero
w `TFotoForm.AfterConstruction` (`uTitleBar.pas:225-229`), po konstruktorze —
pomiary w konstruktorze szły małą czcionką domyślną. Teraz `Font.Assign(
Application.DefaultFont)` + `ParentFont := True` na początku konstruktora (jak
`TTimelapsePlayer`); szerokość przycisku przez `FitButton` zamiast `TextWidth +
24`. Pozostałe okna z `CreateNew` sprawdzone: postęp wsadowy i menedżer makr
(`fMain`) oraz Zniekształcenia ustawiają czcionkę przed pomiarami, okna Testu
wydajności liczą układ w `RefitButtons` po konstrukcji — bez zmian.

**Roztrząsanie w efektach z paletą — jak w wersji Amigowej** (`uAmiga.pas`) —
MagicWB, OCS 32, EHB, AGA 256, Workbench 256, C64 (tryb 0), ZX Spectrum,
Game Boy i NES z włączonym roztrząsaniem wyglądały inaczej niż w wersji
Hollywood: mniej niebieskiego, cienie płaskie albo zbyt jasne. Wzorcem jest
Hollywood, bo tam mapowanie palety robi biblioteczna funkcja `RemapBrush`,
której wynik znają amigowcy.
- Było: trzy osobne kopie algorytmu Atkinsona (`ApplyMagicWB`, `ApplyOCS32`,
  `RemapToPalette`), który gubi 1/4 błędu.
- Jest: jedna procedura `RemapToPalette` z algorytmem Floyda-Steinberga
  (jedyny tryb roztrząsania w Hollywood), z błędem każdego kanału obciętym do
  ±32. Pełny błąd bez obcięcia rozjaśniał cienie: szarość zamiast czerni
  i niebieskiego.
- Próg 32 dobrany porównaniem z wynikiem Hollywood (MagicWB, zdjęcie
  2440×3500): udziały 8 kolorów różnią się najwyżej o 0,5 pp, średnia jasność
  R/G/B 32/33/37 wobec 32/34/38 w Hollywood.
- Bez roztrząsania wynik bez zmian (zrzut identyczny bajt w bajt).

**Płynne skalowanie podglądu — w menu Widok** (`fMain.pas`, `fMain.dfm`,
`frmPerformanceDlg.pas`, `frmPerformanceDlg.dfm`, `uPrefs.pas`) — pozycja
z ptaszkiem na końcu menu Widok, oddzielona kreską; pole usunięte z okna
Ustawienia → Wydajność. To nie sprawa wydajności (pomniejszony podgląd jest
liczony raz i trzymany w buforze), tylko wybór, co pokazuje pomniejszony
podgląd efektów rastrowych: tony (włączone) albo fakturę kropek (wyłączone).
Przełączenie od razu przerysowuje podgląd i zapisuje ustawienie. Domyślnie
włączone — dotyczy nowych instalacji, zapisany wybór zostaje. Klucz i18n 731
bez zmian.

**Linoryt → Próg, w Artystycznych** (`fMain.dfm`, `fMain.pas`,
`frmLinocutDlg.dfm`, `uMacros.pas`, `i18n/*.tsv`, `uI18n.pas`,
`tools/i18n_common.ps1`) — efekt „Linoryt” robił w praktyce próg (szarość,
rozmycie, wyostrzenie, czerń/biel), bez śladu dłuta; nazwa wprowadzała
w błąd. Teraz „Próg...” w Efekty → Artystyczne, za „Czarno-biały...”
(z Efektów usunięta pozycja i jedna z dwóch kresek wokół niej). Tytuł okna,
nazwa w makrach i w Cofnij: „Próg” (istniejący klucz 407). Nowe klucze 1192
„Threshold...” (menu) i 1193 „Threshold - sharp B&W contrast” (podpowiedź)
w 9 katalogach; limit walidatora 1120 → 1122. Klucze „Linoryt” zostają na
przyszły efekt. Kod makra `LINOCUT` bez zmian — zapisane makra działają.
Napis suwaka po polsku: „Prog (1–100):” → „Próg (1-100):” (brak „ó”,
półpauza zamiast łącznika jak w pozostałych językach).

## [25-10.2026] — wersja 1.4.0

### Added

**Mieszanie efektów — Tryb i zamiana A/B** (`frmBlendDlg.pas`,
`frmBlendDlg.dfm`, `i18n/*.tsv`, `uI18n.pas`, `tools/i18n_common.ps1`) — nowa
lista „Tryb:”: Normalna (dotychczasowe działanie), Mnożenie, Ekran, Nakładka,
Różnica. Suwak „Mieszanie (0=A, 100=B)” działa w każdym trybie:
`out = A + (M − A) · T`, gdzie M to wynik trybu dla A i B (`BlendChannel`), więc
przy trybie Normalnym wynik jest identyczny jak dotąd. Przycisk „Zamień A i B”
pod listą Efekt B (tryby zależą od kolejności; szerokość z napisu,
`RefitButtons`). Klucze i18n: 438–441 istniejące (pozostałość po usuniętych
Warstwach), nowe 1174 „Swap A and B” i 1175 „Difference” w 9 katalogach;
limit walidatora 1102 → 1104. Mieszanie nadal poza makrami (decyzja: osobne
laboratorium efektów).

### Changed

**Wersja 1.4.0 i instalatory EXE** (`Fotografista.dproj`, `AboutBoxUnit.pas`,
`tools/build_msix.cmd`, `tools/setup_win32.iss`, `tools/setup_win64.iss`) —
numer 1.4.0 w O programie, zasobach wersji Release Win32/Win64 i nazwie
paczki MSIX (`check_version.ps1`: zgodne). Nowy skrypt instalatora 64-bit
(Inno Setup, `Program Files`, tylko Windows 64-bit, AppId inny niż 32-bit —
obie instalacje niezależne); wynik `dist\Fotografista_1.4.0_Win32_Setup.exe`
i `dist\Fotografista_1.4.0_Win64_Setup.exe`.

**Skróty klawiszowe — Del i R** (`frmShortcutsDlg.pas`) — okno nie pokazywało
działających skrótów: Del (Usuń zaznaczenie, sekcja Obraz) i R (panel
Retusz, sekcja Narzędzia); istniejące klucze 1189 i 1059.

**Skrócona instrukcja użytkownika (PDF)** (`instrukcja/skrocona-instrukcja.html`,
`instrukcja/skrocona-instrukcja.pdf`) — 6 stron A4: instalacja, okno
programu, pierwsze kroki, menu w skrócie, zaznaczenie i maska ochronna,
Retusz, makra, Wyrzutnia, ustawienia, skróty, kontakt. Źródło w HTML, PDF
generowany przez Edge (`msedge --headless --print-to-pdf`).

**Pomoc — „Strona programu”** (`fMain.dfm`, `i18n/*.tsv`, `uI18n.pas`) —
pozycja „Dokumentacja online” otwierała stronę programu, na której nie ma
dokumentacji (instrukcja będzie w PDF); przemianowana na „Strona programu”
(klucz 766 zmieniony w miejscu, 9 języków). Adres i podpowiedź bez zmian.

**Tłumaczenie — Cyjanotypia** (`i18n/polish.tsv`, `uI18n.pas`) — nazwa efektu
(klucz 62) po polsku „Cyanotypia” poprawiona na „Cyjanotypia”, jak już
w podpowiedzi (klucz 149).

**Komiks — nazwy odmian Ben-Day** (`frmComicDlg.pas`, `uComicCzarnoBialy.pas`,
`uComicGazeta.pas`, `i18n/*.tsv`, `uI18n.pas`) — „Pop-art – czerń” i „Pop-art
– dwie farby” przemianowane na „Ben-Day – czerń” i „Ben-Day – kolor” (klucze
1165–1166 zmienione w miejscu, 9 języków). Druga odmiana to czerń i jeden
wybrany kolor, nie dwie farby do wyboru; „pop-art” był nazwą potoczną —
wynik przypomina stary komiks gazetowy. Makra zapisują numer odmiany, więc
istniejące działają i pokazują nową nazwę.

**Pola liczb całkowitych — tylko cyfry** (`frmTileDlg.dfm`, `frmResizeDlg.dfm`,
`frmResizeCropDlg.dfm`, `frmSelSizeDlg.dfm`, `frmBatchDlg.dfm`,
`frmStereogramDlg.dfm`) — 12 pól (wymiary, skala, liczba kafelków, długa
krawędź, ziarno) czytanych przez `StrToIntDef` przyjmowało dowolny tekst,
a np. „12,5” po cichu dawało wartość zastępczą. Teraz `NumbersOnly = True`:
Windows nie pozwala wpisać nic poza cyframi (dymek „Niedopuszczalny znak”).
Wklejony tekst dalej trafia na wartość zastępczą. Pola Timelapse (ułamki,
przecinek i kropka) bez zmian.

**Szraf zaznaczenia niebieski** (`uSelection.pas`) — wypełnienie zaznaczenia
(widok Maska) rysowane stałą `cSelHatchColor` RGB(0, 128, 255) zamiast
czerwieni; czerwony zostaje dla maski ochronnej.

**Skalowanie z uśrednianiem pikseli — podgląd i wynik** (`fMain.pas`,
`uTransform.pas`) — wszędzie ustawiany był tryb HALFTONE, a potem
`Canvas.StretchDraw`, który w VCL przy obrazie 24/32-bit przestawia tryb na
`STRETCH_DELETESCANS` (`Vcl.Graphics.pas:8459-8461`): wyrzucanie kolumn
i wierszy bez uśredniania, prążki (moiré) na drobnym, regularnym wzorze.
- Podgląd przy pomniejszaniu („Płynne skalowanie podglądu”): nowa
  `HalftoneStretch` (`StretchBlt` z HALFTONE) w `BuildPlainPreview`,
  `BuildSmoothPreview` i zapasowym rysowaniu `PaintBoxPaint`. Prążki np. przy
  Obrazie z kostek po dopasowaniu do okna (skala ~49,7 %) znikały dopiero po
  kółku myszy (równe 50 %) i wracały po odświeżeniu okna. Tylko ekran.
- Zmiana rozmiaru i skalowanie w przetwarzaniu wsadowym:
  `ImageResize(..., Smooth = True)`; Dopasuj z przycięciem (`ImageResizeCrop`,
  także krok makra) zawsze z uśrednianiem. Style Komiksu zostają przy
  dotychczasowym skalowaniu (`Smooth` domyślnie `False`) — dopracowane
  wizualnie na nim.

**Kafelkowanie — Full HD i rozmiar kafelka** (`frmTileDlg.pas`,
`frmTileDlg.dfm`, `uTransform.pas`, `fMain.pas`, `i18n/*.tsv`, `uI18n.pas`,
`tools/i18n_common.ps1`) — dotąd obraz powielany 1:1, więc duże zdjęcie
dawało jeden ucięty kafelek.
- Przycisk „Full HD 1920×1080” obok pól wymiaru (klucz 790).
- Ramka „Rozmiar kafelka”: Oryginał (jak dotąd) / Skala (%) / Kafelków
  w poziomie (szerokość docelowa / liczba, wysokość w proporcji zdjęcia);
  pole aktywne tylko przy wybranej opcji. Kafelek skalowany raz
  z uśrednianiem (`ImageTile(..., TileW, TileH)`), nadmiar obcinany.
- Nowe klucze 1190–1191 („Tile size”, „Tiles horizontally:”), reużyte 361
  „Original” i 606 „Scale (%):”; limit walidatora 1118 → 1120.

**Dopasuj do rozmiaru z przycięciem — układ** (`frmResizeCropDlg.pas`) —
pola wymiaru mierzone po utworzeniu uchwytu (`HandleNeeded`: wysokość TEdit
z czcionki ustawia dopiero `CreateWnd`; wcześniej 23 px z `.dfm`
i rozjechane wiersze), większy odstęp etykieta–pole, ramka Kotwiczenie przez
`FitRadioGroupHeight`.

**Obraz z kostek do gry — liczba kostek** (`frmDiceImgDlg.pas`,
`frmDiceImgDlg.dfm`) — wartość w wierszu „Liczba kostek:”, zaraz za
etykietą (wcześniej wyśrodkowana pod nią).

**Maska ochronna i zaznaczenie — obsługa z panelu Zaznaczenie**
(`frmSelDlg.pas`, `frmSelDlg.dfm`, `fMain.pas`, `fMain.dfm`,
`uSelection.pas`, `i18n/*.tsv`, `uI18n.pas`, `tools/i18n_common.ps1`) —
dotąd ochronę włączało się tylko w podmenu Narzędzia → Maska ochronna, a po
„Chroń zaznaczenie” zostawała sama maska (bez zaznaczenia): nie dało się jej
wybrać, przesunąć ani odwołać bez rysowania zaznaczenia od nowa; nie było
też polecenia usuwającego zaznaczenie.
- Panel Zaznaczenie: na prawo od listy kształtów kolumna jednej szerokości
  (napisy od lewej, `TSpeedButton` z `Margin`) w kolejności dawnego
  podmenu — „Chroń zaznaczenie”, „Odwołaj ochronę”, pole „Pokaż maskę
  ochronną”, „Wyczyść maskę ochronną”; pod przełącznikami Kontur/Maska
  przycisk „Usuń zaznaczenie”. Wyszarzanie wg stanu (Chroń przy
  zaznaczeniu, Usuń przy zaznaczeniu, pozostałe gdy maska istnieje),
  odświeżane przy każdym przerysowaniu obrazu (`PaintBoxPaint`).
- „Odwołaj ochronę” bez zaznaczenia: maska wraca jako zaznaczenie
  (`TSelection.SetRegionFromMask`), ochrona zdjęta, jeden krok Cofnij.
  Z zaznaczeniem — jak dotąd, ochrona zdjęta w zaznaczeniu. Wcześniej
  przycisk nigdy nie był aktywny, bo „Chroń zaznaczenie” usuwa zaznaczenie.
  Lista kształtów zostaje przy kształcie wybranym przez użytkownika.
- Zaznaczenie obszarowe (lasso, różdżka, z maski) rozpoznawane po samym
  zaznaczeniu (`HasRegion`), nie po kształcie z listy: zmiana listy dotyczy
  dopiero następnego zaznaczenia (`Contains`, `HitTest`, `Draw`,
  `TSelectionTool`, maska efektu w `fMain`).
- Zaznaczenie obszarowe ma 8 uchwytów ramki: skalowanie (`BeginRegionScale`
  / `PreviewRegionScale` / `CommitRegionScale`); kotwica naprzeciw uchwytu,
  przeciągnięcie za nią odbija kształt. Podgląd: przeskalowana ścieżka
  lassa albo ramka; po puszczeniu lasso rasteryzowane ze ścieżki, region bez
  ścieżki — najbliższy sąsiad (ostre krawędzie). Wnętrze = przesuwanie,
  także przy wybranej różdżce.
- Przesuwanie zaznaczenia bez ścieżki lassa (z maski): `CommitRegionMove`
  przesuwa piksele regionu (`ShiftRegion`) — wcześniej robił `Clear`
  i zaznaczenie znikało; podgląd przesuwania z obrysem w nowym położeniu.
- Klawisz Del i przycisk „Usuń zaznaczenie” (`TfrmMain.ClearSelection`)
  usuwają samo zaznaczenie (nie piksele), jak PPM na obrazie; Del nie
  działa w polach tekstowych i listach.
- Maska jak obiekt: przeciągnięcie LPM po widocznej masce (narzędzie
  zaznaczenia) chwyta spójną plamę pod kursorem i przesuwa ją — stykające się
  plamy są jednym obiektem, oddzielne zostają na miejscu; poza obrazem
  obcinana. Zaznaczenie pod kursorem ma pierwszeństwo, Alt + przeciągnięcie
  rysuje zaznaczenie jak dotąd. Jeden krok Cofnij („Maska ochronna”),
  zapisywany dopiero przy pierwszym ruchu — samo kliknięcie go nie tworzy.
- Klucz 1098 skrócony do „Unprotect” / „Odwołaj ochronę” (9 języków, także
  nazwa kroku Cofnij). Nowe klucze 1187–1189 („Select protected area”
  i podpowiedź — przycisk ukryty, zostaje do innego działania; „Deselect” /
  „Usuń zaznaczenie”); limit walidatora 1115 → 1118.

**Menu Narzędzia uporządkowane** (`fMain.dfm`, `fMain.pas`) — na górze
panele robocze Zaznaczenie i Retusz (Retusz był wśród operacji), pod nimi
Ustaw wymiary zaznaczenia i Przytnij do zaznaczenia, dalej operacje
(Timelapse, Kafelkowanie, Obraz z kostek, Stereogram, Usuń tło). Podmenu
Maska ochronna usunięte — dublowało panel Zaznaczenie; handlery
`mnuProt*Click` zostają (wołane z panelu).

**Launcher — ikony w kolorach motywu** (`frmLauncherDlg.pas`) — ikony SVG
rysowane były, jak w wersji Hollywood, na stałym jasnoszarym tle `$E8E8E8`:
na ciemnych motywach jasne kafelki. Teraz ikony z przezroczystym tłem
(PNG z kanałem alfa w `TImageCollection` + `TVirtualImageList`, podane przez
`TSpeedButton.Images`) — pod ikoną tło, które rysuje sam motyw paska;
rysunek przemalowany na kolor tekstu przycisków paska w danym stylu
(`GetStyleFontColor(sfToolItemTextNormal)`; Skia `TSkColorFilter.MakeBlend`
w trybie `SrcIn` — kształt i wygładzenie bez zmian, pliki SVG bez zmian).
Pierwsza wersja (tło `clBtnFace`) dawała w części stylów VCL znów jasne
kafelki — `clBtnFace` nie jest tam kolorem paska narzędzi. Po zmianie motywu ikony rysowane od nowa
(`CM_STYLECHANGED`). Pusty przycisk (miejsce na propozycje użytkowników)
zostaje. Odstęp `CtrlGap` między ikonami (przyciski paska `24 + CtrlGap`);
okno co najmniej na cały pasek (bez zawijania do drugiego rzędu), ramki
Zoom / Edycja i ich przyciski na szerokość okna.

**Timelapse — ścieżki folderów jak w Przetwarzaniu wsadowym**
(`frmTimelapseDlg.pas`, `frmTimelapseDlg.dfm`) — ścieżka źródłowa i wynikowa
w polach edycji (`edSrcPath`, `edDstPath`) zamiast etykiet: stała szerokość
ok. 40 znaków, po wybraniu folderu pole pokazuje koniec ścieżki
(`ShowPathEnd`, jak w `frmBatchDlg`), ścieżkę można też wpisać lub wkleić.
Okno nie poszerza się już do pełnej długości ścieżki. Kolejność Tab: pole,
potem jego przycisk Wybierz….

**Szerokość okien bez pustego pasa po prawej** (`uTitleBar.pas` + 32 okna) —
`FitToContent` mierzył okno, gdy przyciski stały jeszcze w pozycjach z
`.dfm`; dopiero potem `AlignButtonsRight` przesuwał je w prawo, a nadmiar
szerokości zostawał (wykryte w oknie Wydajność). Nowy helper
`TFotoForm.ButtonsToLeft` ustawia przyciski od lewego marginesu przed
pomiarem — para dalej wyznacza minimalną szerokość okna. Wywołanie przed
`FitToContent` (przyciski i margines jak w `AlignButtonsRight` danego okna)
w: Czarno-biały, Przetwarzanie wsadowe, Test wydajności (wstęp), Węgiel,
Komiks, Krzyżowanie, Kostkowanie, Obraz z kostek do gry, Grawerowanie,
Ziarno filmowe, Blask, Raster (Halftone), Histogram, Interfejs, Język,
Raster liniowy, Linoryt, Kontur, Obraz olejny, Korekta perspektywy,
Pikselizacja, Raster kropkowany, Raster krzyżowy, Raster punktowy, Raster
CMYK, Płaskorzeźba, Risografia v1/v2, Sitodruk, Ustaw wymiary zaznaczenia,
Powielacz, Stereogram, Kropkowanie. Bez zmian
(przyciski ustawiane celowo przed pomiarem albo na panelu o liczonej
szerokości): Timelapse, Narzędzia, Zaznaczenie, Zmiana rozmiaru, Dopasuj z
przycięciem; Wydajność poprawiona wcześniej ręcznie. Komiks: po zwężeniu
okna napis „Pop-art – dwie farby” dochodził do kółka „PRL – raster” —
`GroupNeedW` (`frmComicDlg.pas`) liczy teraz odstęp przed następną kolumną
(jedyne z 32 okien z ramkami wyboru w kilku kolumnach).

**Komiks — nowy układ okna** (`frmComicDlg.pas`, `frmComicDlg.dfm`) — pod
nawigatorem ramki Styl i Kolor tuszu obok siebie, pozycje w jednej kolumnie
(Kolor tuszu tak wąski, jak wymagają nazwy farb i tytuł ramki, Styl —
reszta); pod podglądem 100% trzy suwaki (Kolory, Czułość krawędzi, Grubość).
Wcześniej suwaki zajmowały tylko lewą połowę, a pod Kolorem tuszu zostawało
puste pole. Obie kolumny mają wspólną górę i dół (suwaki rozłożone na
wysokość ramek, a gdy się nie mieszczą — ramki wydłużone). Szerokość ramek
liczy też tytuł ramki (AF „Inkkleur” wchodził na krawędź). Margines z
lewej, z prawej i na dole okna jednakowy (`SectionGap`); przyciski pod
zawartością (wcześniej pozycja z `.dfm`, 8 px od dolnej krawędzi). Kolejność
Tab jak układ: Styl, Kolor tuszu, suwaki, przyciski. Przy wąskim podglądzie
okno się poszerza (napisy Stylu, suwak min. 25 znaków).

**Tłumaczenie okien przed układem** (`uTitleBar.pas`, `uI18n.pas`) — okno
tłumaczyło się dopiero przy aktywacji (`ActiveFormChanged`), czyli po
układzie liczonym w funkcjach `Show…`: układ mierzył angielskie napisy
z `.dfm`, a przetłumaczony przycisk (AF „Kanselleer”) rósł potem w prawo
i zjadał margines. Teraz `TFotoForm.AfterConstruction` tłumaczy okno zaraz
po `OnCreate` i dopasowuje parę OK/Anuluj (`FitOkCancelPair`, wydzielone
z `RefitButtons`; wirtualne `RefitButtons` dalej przy pokazaniu).
`TranslateForm` pomija okno przetłumaczone już w bieżącym języku
(`gFormLang`) — kolejne wywołanie przy aktywacji (`TfrmMain.FormActiveChanged`,
który zastępuje `uI18n.ActiveFormChanged`) przywracało napisy z `.dfm`
w miejsce ustawionych po utworzeniu (tytuł Risografii v1/v2, okna
zniekształceń). Zmiana języka (`SetLanguage`) bez zmian: tłumaczy wszystkie
okna. Para OK/Anuluj przy prawej krawędzi, poszerzana po tłumaczeniu, rośnie
w lewo (`FitOkCancelPair`) — prawy margines z układu zostaje. Przyciski
w jednym rzędzie nie nachodzą na siebie (odstęp co najmniej `CtrlGap * 2`,
para wycentrowana lub po lewej rozsuwa się w prawo). Tworzenie nadruku
(`frmTshirtDlg.pas`): przyciski ustawiane na sztywno dla szerokości 85 px —
teraz `AlignButtonsRight` z rzeczywistej szerokości (AF „Kanselleer”
dochodził do krawędzi okna); jedyne okno z takim założeniem. Inne
retrokomputery (`frmC64Dlg`, `frmZXSpectrumDlg`, `frmGameBoyDlg`,
`frmNESDlg`): przy 12 pt ramka Dithering kleiła się do przycisków (pozycje
z `.dfm` pod 9 pt), a kółka i napisy leżały na dolnej krawędzi ramek —
wysokość ramek z czcionki i liczby wierszy (nowy `TFotoForm.FitRadioGroupHeight`,
wzór z okna Wydajność), Dithering pod Paletą z odstępem `RowGap * 2`,
przyciski pod ostatnią ramką z odstępem `SectionGap`, wysokość okna
z zawartości. Tak samo palety Amigi (`frmPaletteDlg` — w `.dfm` ramka
nachodziła na przyciski), Proces krzyżowy, Posteryzacja i Czarno-biały (tu
ramka Dithering w `.dfm` zaczynała się na odczycie suwaka — teraz pod nim)
oraz Stereogram (wysokość ramki Tryb w jego `LayoutDialog`). Wykaz ramek
z wysokością tylko z `.dfm`: `tools/tmp/ramki_bez_wysokosci.txt`. Jakość
zapisu (`frmQualityDlg.pas`): ramki liczyły już wysokość z zawartości, ale
przełączniki kompresji TIFF miały z `.dfm` 20 px i krok 22 px (przy 12 pt
tekst 21 px) — wysokość z czcionki, krok z treści, wiersz Jakość JPEG w TIFF
pod nimi. Launcher bez zmian: przyciski w ramkach mają stałą wysokość 25 px
i mieszczą się pod tytułem ramki także przy 12 pt.

**Cofnij — limit kroków w Ustawieniach** (`uUndo.pas`, `uPrefs.pas`,
`frmPerformanceDlg.pas`, `frmPerformanceDlg.dfm`, `fMain.pas`,
`i18n/*.tsv`, `uI18n.pas`, `tools/i18n_common.ps1`) — dotąd stały limit 20
stanów (`MAX_UNDO`, od pierwszego commitu, nie decyzja właściciela), bez
informacji dla użytkownika. Teraz w oknie Ustawienia → Wydajność ramka „Kroki
Cofnij:” 20 / 50 / 100 / Bez limitu (`Prefs.UndoLimit`, sekcja Performance w
ustawieniach; 0 = bez limitu). Domyślnie Win64 bez limitu, jak w wersji
Hollywood; Win32 20 (kompilacja dla jednej osoby na Windows 7 32-bit, 2 GB
przestrzeni adresowej procesu). Zmniejszenie limitu od razu usuwa najstarsze
kroki ponad nowy limit (`UndoSetLimit`). Okno Wydajność węższe — szerokość
z ramek, nie z pozycji przycisków z `.dfm` (wcześniej pusty pas po prawej).
Nowe klucze 1185–1186 („Undo steps:”,
„Unlimited”) w 9 katalogach; limit walidatora 1113 → 1115. Przy okazji
szczegóły kroku Risografii v3 w Zarządzaniu makrami z jawnych kluczy „Layer
1...”–„Layer 5...” zamiast klucza sklejanego z liczby (odrzucał go audyt i18n).

**Przywróć oryginał — obraz wklejony ze schowka** (`fMain.pas`) — dotąd
działało tylko dla obrazu z pliku; po wklejeniu był komunikat „Source file
not found on disk…” i nic. Teraz przy wklejeniu zapamiętywana jest kopia
obrazu (`FPasteOriginal`) i Przywróć oryginał wraca do niej (obraz zostaje
oznaczony jako niezapisany). Kopia zwalniana przy otwarciu, zapisaniu
(od zapisu oryginałem jest plik) i zamknięciu obrazu. Plik usunięty lub
przeniesiony z dysku — bez zmian, dotychczasowy komunikat. Niepodpięta
`UndoRestoreOriginal` (`uUndo.pas`) świadomie nieużyta: najstarszy stan
stosu Cofnij to po wklejeniu obraz sprzed wklejenia, a stos ma limit.

**Makra — Dopasuj do rozmiaru z przycięciem nagrywane** (`uMacros.pas`,
`fMain.pas`) — krok `RESIZECROP` (szerokość, wysokość, narożnik), odtwarzany
przez `ImageResizeCrop` razem z maskami ochrony i przezroczystości, jak przy
wywołaniu z menu; w Zarządzaniu makrami szczegóły „Szerokość / Wysokość /
Kotwiczenie” (istniejące klucze i18n). Pozwala w Przetwarzaniu wsadowym
sprowadzić serię zdjęć do jednego formatu przez wybrane makro; istniejące
ostrzeżenie okna wsadowego o łączeniu kroku zmiany rozmiaru ze skalowaniem do
dłuższego boku zaczyna działać. Zmiana rozmiaru i Kafelkowanie świadomie poza
makrami (stałe wymiary rozciągają zdjęcia o innych proporcjach; kafelkowanie
tylko dla małych obrazów).

**Makra — Risografia v1, v2 i v3 nagrywane** (`frmRisoDlg.pas`,
`frmRisoV3Dlg.pas`, `uMacros.pas`, `fMain.pas`) — wszystkie trzy wersje były
przy nagrywaniu makra pomijane bez komunikatu. Teraz kroki `RISO1` / `RISO2`
z numerem palety (wspólna lista 21 palet z `uRiso`), odtwarzane przez
`DoRisoV1` / `DoRisoV2`, oraz `RISO3` z liczbą warstw i kolorami użytych
warstw (farby wybrane w oknie przy OK), odtwarzany przez `DoRisoV3`;
niepoprawny parametr = krok pominięty. W Zarządzaniu makrami nazwy wersji
i szczegóły „Paleta: …” / „Liczba warstw” i „Warstwa N: R=.. G=.. B=..”
(istniejące klucze i18n, bez nowych). Same efekty bez zmian.

**Tłumaczenia — teksty pomijające T()** (`uPrefs.pas`, `uImageIO.pas`,
`uILBM.pas`, `i18n/*.tsv`, `uI18n.pas`, `tools/i18n_common.ps1`) — wynik
audytu (`tools/tmp/audyt_bez_T_wynik.md`): „(none)” w pustym menu ostatnich
plików przez T() (istniejący klucz 17, dotąd nieużywany); „All supported” w
filtrze okna Otwórz i 8 komunikatów błędów wczytywania (IFF/ILBM, „File not
found: %s”, „Cannot load: %s”) przez T() — nowe klucze 1176–1184 w 9
katalogach; limit walidatora 1104 → 1113. Pozostawione po angielsku (decyzja):
nazwy pól EXIF w Informacjach o pliku, tekst praw autorskich w O programie,
nazwy rozdzielczości Amigi.

**Komiks — podgląd liczony w tle, OK bez drugiego liczenia**
(`frmComicDlg.pas`) — po zmianie ustawień okno liczyło efekt na całym
zdjęciu (nawigator i podgląd 100%) w wątku głównym, z klepsydrą: okno i
komputer stały na czas liczenia, a OK liczyło wszystko jeszcze raz. Teraz
pełny obraz liczy wątek roboczy (`TComicWorker`, kopia obrazu, wzorzec jak
`TPoissonWorker`), okno reaguje, miniatura pokazuje szybki podgląd do czasu
wyniku; wynik dla nieaktualnych ustawień jest odrzucany, a po nim liczy się
bieżący. OK przejmuje gotowy (albo liczący się) wynik dla tych samych
ustawień (`ApplyFull`). `gComicAccent` → `threadvar` (miniatura i wątek
liczą równolegle). Efekt (`DoComic`, style) bez zmian. Zamknięcie okna w
trakcie liczenia czeka na koniec wątku (`DoComic` nie ma punktów przerwania).
`ImageResize` (`uTransform.pas`, używana przez wszystkie style) blokuje oba
płótna na czas `StretchDraw` — bez tego `FreeMemoryContexts` w wątku głównym
zwalniał DC w trakcie rysowania w wątku (zawieszenie przy ruchu myszy po
miniaturze); wynik zmiany rozmiaru bez zmian. Bez migotania: szybki podgląd
z miniatury (inna skala rastra) tylko do pierwszego pełnego wyniku; potem
nawigator i podgląd 100% zostają przy ostatnim pełnym wyniku (ruch myszy
dalej przesuwa fragment), a pod ramką Kolor tuszu napis „Przetwarzanie…”
(klucz istniejący) do czasu nowego wyniku.

**Płaskorzeźba — podgląd 100%** (`frmReliefDlg.pas`, `frmReliefDlg.dfm`) —
podgląd liczony na miniaturze 400 px pokazywał relief w innej skali (duże,
miękkie formy) niż wynik po OK na pełnym zdjęciu (drobny, ostry relief). Efekt
bez zmian; okno dostało podgląd 100% obok miniatury, jak Raster punktowy:
fragment 1:1 wyniku na pełnej rozdzielczości, wybierany ruchem myszy po
miniaturze (ramka). Fragment liczony z wycinka z marginesem 2 px
(`ReliefCore` z położeniem wycinka — ziarno materiału zależy od współrzędnych;
`DoRelief` = `ReliefCore(…, 0, 0)`, wynik pełnego obrazu identyczny jak dotąd).
Zgodność fragmentu z pełnym wynikiem sprawdzona skryptem
(`tools/tmp/mieszanie_sim/relief_fragment_test.py`: 5 materiałów, 4 położenia,
różnica 0). Układ okna z zawartości (`LayoutPreviews`, `FitToContent`). Lista
Materiał zaraz za napisem, szerokość z najdłuższej nazwy materiału we
wszystkich 9 językach (`FitMaterialList`, wołane też z `RefitButtons` — po
tłumaczeniu okna napis nie dotyka listy).

**Tłumaczenia — nazwa Tworzenia nadruku i opis Rastra kropkowanego**
(`i18n/german.tsv`, `i18n/spanish.tsv`, `i18n/portuguese.tsv`,
`i18n/czech.tsv`, `uI18n.pas`) — klucz 864 („Creating overprint”) miał w DE,
ES i PT formę komunikatu o postępie zamiast nazwy efektu: DE „Druck wird
erstellt” → „Aufdruck erstellen”, ES „Creando la estampación” → „Creación de
estampado”, PT „A criar a estampagem” → „Criação de estampagem”. Klucz 1155
(opis Rastra kropkowanego) w CS zaczynał się nazwą innego efektu (Raster
punktowy, „Tečkovaný raster”) — teraz „Kropkovaný raster - …”. Bez nowych
kluczy; bramka i18n OK.

## [22-10.2026] — wersja 1.3.0

### Added

**Automatyczny balans bieli** (`frmWBDlg.pas`, `frmWBDlg.dfm`) — w oknie
balansu bieli dodany przycisk „Automatic". Wyznacza najjaśniejsze 20% pikseli
(próg z histogramu luminancji), liczy dla nich średnią ważoną kanałów R/G/B —
waga maleje z nasyceniem koloru, `(255 − (max−min))² / 255`, więc o wyniku
decydują piksele bliskie szarości, a jaskrawe barwy niemal się nie liczą — i
ustawia suwaki tą samą metodą co kliknięcie próbki bieli (cel = najwyższy
kanał, maks. 253, tłumienie 0,8), po czym odświeża podgląd.

**Komiks** (`frmComicDlg.pas`, `frmComicDlg.dfm`, `uComicTools.pas`,
`uComicCzarnoBialy.pas`, `uComicGazeta.pas`, `uComicKomiks1.pas`,
`uComicKomiks2.pas`, `fMain.pas`, `fMain.dfm`, `uMacros.pas`, `i18n/*.tsv`,
`uI18n.pas`, `tools/i18n_common.ps1`) — nowy efekt w menu Artystyczne, po
Węglu. Każdy styl to osobny efekt we własnym unicie; łączy je tylko okno, a
lista stylów, aktywne kontrolki i nazwy pochodzą z jednej tabeli
(`cComicStyles`). Cztery style:
- „Pop-art – czerń” — raster Ben-Day: płaskie plamy wg jasności, ton plamy
  z udziału powierzchni (papier 15%, rzadkie kropki 35%, gęste 30%, czerń
  20%), kropki równej wielkości na siatce 45° (okres `Sqrt(W·H)/120`).
  Granice 6 poziomów jasności plam liczone z rozkładu jasności obrazu
  (`ComicLevelKeys` w `uComicTools.pas`, wspólne dla obu stylów Pop-art), nie
  co 255/6 — przy stałych granicach ciemny lub jasny obraz wpadał prawie cały
  w jeden poziom i część tonów była pusta (czarne tło portretu: bez czerni i
  bez gęstych kropek / farby akcentu).
- „Pop-art – dwie farby” — jak wyżej, ale ton gęstych kropek drukowany
  farbą akcentu (pokrycie 60%, siatka 15°); farba do wyboru w ramce „Kolor
  tuszu”: czerwona, zielona, niebieska, żółta.
- „PRL – łagodny” — płaskie plamy (bilateral, poziom jasności × sektor
  odcienia) i kreska XDoG z filtrem kształtu.
- „PRL – raster” — jak wyżej, z kontrastem, czarnymi cieniami i rastrem CMYK
  z Druk – Raster CMYK (siatka `Sqrt(W·H)/175`, 2–32 px); krótkie kreski
  tylko na granicy dużych, kontrastowych plam (bez „przecinków” z faktury
  liści), łączenie przerw i wygładzenie konturu.

Suwaki Kolory (2–16, wyszarzony w stylach Pop-art), Czułość krawędzi i
Grubość (1–100); parametry skalowane do rozmiaru obrazu, więc podgląd
zgadza się z wynikiem. Okno ma podgląd 100% obok nawigatora (fragment 1:1
wyniku na pełnym obrazie, liczony 0,4 s po zmianie); nawigator pokazuje
pomniejszony wynik pełnego obrazu. Nazwa stylu trafia na pasek stanu i do
historii Cofnij. Makro `COMIC` (styl | kolory | czułość | grubość | farba;
krótsze makra uzupełniane: grubość = czułość, farba czerwona). Klucze i18n
1159–1167 we wszystkich 9 katalogach (1160–1162 z wersji roboczej, obecnie
nieużywane); limit walidatora integralności 1087 → 1096 rekordów.

**Kontrola układu okien — tylko build Debug** (`uLayoutCheck.pas`, `fMain.pas`,
`Fotografista.dpr`, `Fotografista.dproj`) — przy każdym otwarciu okna (po
tłumaczeniu i przeliczeniu układu, w `TfrmMain.FormActiveChanged`) liczbowe
sprawdzenie widocznych kontrolek: wyjście poza rodzica, napis szerszy lub
wyższy niż kontrolka (przycisk, pole wyboru, przełącznik, tytuł ramki,
etykieta, także zawijana), nachodzenie sąsiednich kontrolek, przycisk o
wysokości innej niż domyślna, okno większe niż ekran, czcionka okna inna niż
czcionka programu. Wynik dopisywany do
`kontrola_ukladu.txt` obok EXE, każde okno raz na kombinację język +
czcionka + rozmiar; wnętrze kontrolek złożonych (strzałki `TSpinEdit`)
pomijane — poza przełącznikami w ramkach `TRadioGroup`, które są sprawdzane
jak zwykłe przełączniki. Odczyty wartości przy suwakach (etykieta 18 px bez AutoSize,
reguła AGENTS.md) zapisywane jako `INFO`, nie liczone jako problem. W buildzie
Release wywołanie nie jest kompilowane.

### Changed

**Makra — Emergo nagrywany** (`frmEmergoDlg.pas`, `uMacros.pas`, `fMain.pas`)
— Emergo był przy nagrywaniu makra pomijany bez komunikatu (okno nie
ustawiało kroku, a nazwa nie była na liście `MacroCodeForOpName`). Teraz krok
`EMERGO` z parametrem Intensywność (0–100), odtwarzany przez `DoEmergo`; w
Zarządzaniu makrami nazwa „Emergo” i etykieta suwaka z okna (istniejące
klucze i18n, bez nowych).

**Makra — korekcja kolorów nagrywana** (`frmWBDlg.pas`, `frmHSBDlg.pas`,
`frmHDR1Dlg.pas`, `frmWzmocnienieDlg.pas`, `uMacros.pas`, `fMain.pas`) — tak
samo jak Emergo były pomijane: Balans bieli (krok `WHITEBAL`: R|G|B), Balans
HSB (`HSB`: odcień|nasycenie|jasność), Soczystość (`VIVID`: siła|nasycenie|
kontrast|krzywa cieni), Wzmocnienie zdjęcia (`ENHANCE`: siła|Smart Curves).
Funkcje efektów `DoWhiteBalance`, `DoHSB`, `DoWzmocnienie` udostępnione w
interfejsie okien (do odtwarzania). W panelu szczegółów etykiety suwaków z
okien (istniejące klucze i18n, bez nowych).

**Makra — kolejne 16 efektów nagrywanych** (`frmObrysDlg.pas`,
`frmGlitchDlg.pas`, `frmCmykDlg.pas`, `frmStencilDlg.pas`, `frmC64Dlg.pas`,
`frmZXSpectrumDlg.pas`, `frmGameBoyDlg.pas`, `frmNESDlg.pas`,
`frmDuotoneDlg.pas`, `frmDistortDlg.pas`, `frmWaterRippleDlg.pas`,
`uMacros.pas`, `fMain.pas`) — też były pomijane bez komunikatu:
- Kontur (`OUTLINE`), Glitch (`GLITCH`, 6 suwaków), Błąd CMYK (`CMYKMISREG`:
  C|M|Y), Powielacz (`MIMEOGRAPH`: ziarnistość|krawędzie|toner|farba|zużycie);
- Commodore 64 (`C64`: paleta|roztrząsanie), ZX Spectrum (`ZXSPECTRUM`),
  Game Boy (`GAMEBOY`: paleta|roztrząsanie), NES (`NES`); roztrząsanie 1/0;
- Dystorsja, Dystorsja łukowa, Wir, Zniekształcenie biegunowe (`BARREL`,
  `ARC`, `SWIRL`, `POLAR`: numer wariantu) — wspólne okno dostaje kod kroku
  od wywołującego (`ShowDistortDlg`, parametr `MacroCode`); Fale wodne
  (`WATERRIPPLE`: wariant|siła|gęstość);
- Dwukolor, Trójkolor, Czterokolor (`DUOTONE`, `TRITONE`, `QUADTONE`: kolory
  od cieni do świateł).
`DoObrys`, `DoCmykMisreg`, `DoStencil` udostępnione w interfejsie okien,
Glitch przez `DoGlitchValues`. W panelu szczegółów nazwy wariantów, palet i
roztrząsania z list okien, kolory jako R/G/B (istniejące klucze i18n, bez
nowych). Zostają poza makrami: Mieszanie efektów, Risografie v1–v3,
Tworzenie nadruku, Raster kropkowany (wymagają przemyślenia) oraz
Kadrowanie, Korekta perspektywy, Usuń tło, Zmiana rozmiaru, Dopasuj z
przycięciem, Kafelkowanie (zależne od konkretnego zdjęcia).

**Makra — Cofnij po jednym kroku** (`fMain.pas`) — odtworzenie makra
zapisywało jeden stan Cofnij przed całym makrem, więc Cofnij cofało całe makro
naraz. Teraz stan przed każdym krokiem (`RunMacro`), Cofnij cofa po jednym
kroku. Limit stosu (20 stanów, `MAX_UNDO`) bez zmian — makro dłuższe niż 20
kroków wypycha najstarsze stany. Po odtworzeniu makra pole ostatniej operacji
na pasku stanu pokazuje nazwę makra (wcześniej nazwę ostatniego kroku).

**Cofnij / Ponów — nazwy operacji jak w wersji Hollywood** (`uUndo.pas`,
`fMain.pas`, `fMain.dfm`) — przywrócony mechanizm z `image_undo.hws`
(`g_undo_names`, `p_UpdateUndoMenu`), zgubiony przy przepisywaniu:
- stos Cofnij/Ponów pamięta nazwę każdej operacji; nowe pole paska stanu
  (po powiększeniu, jak `sb_undo`) pokazuje „Cofnij: X    Ponów: Y”, szerokość
  z tekstu; dotąd pasek po Cofnij dalej pokazywał nazwę cofniętej operacji.
  Nazwę nadaje `FinishEffect` (efekty, kroki makr); narzędzia Retuszu
  (gumka, pędzle wg trybu, wiaderko, maska ochronna), Wklej, Przywróć
  oryginał i polecenia maski ochronnej podają ją przy zapisie stanu.
- Anulowanie okna efektu nie zostawia już pustego kroku Cofnij: stan zapisany
  przed oknem jest wstępny i zostaje na stosie dopiero w `FinishEffect`
  (`UndoCommit`); po Anuluj znika przy następnym zapisie, Cofnij lub Ponów, a
  stos Ponów zostaje nietknięty. Limit 20 stanów liczony przy zatwierdzeniu.
- Cofnij/Ponów w menu Edycja wyłączane, gdy nie ma czego cofnąć/ponowić —
  wcześniej tylko „Wyczyść historię” je wyłączało i potem już nie wracały.
- Pola paska za nowym polem przesunięte o jedno (zaznaczenie 5, podpowiedź 6,
  ostatnia operacja 7). Klucze i18n istniejące (Undo, Redo, nazwy narzędzi
  i poleceń), bez nowych.

**Tworzenie nadruku — wymiana farb** (`frmTshirtDlg.pas`, `uTshirt.pas`) —
naprawione: farby jednocześnie dzieliły obraz na plamy i je kolorowały, więc
wymiana farby przesuwała granice plam zamiast zmienić ich kolor. Teraz podział
robi paleta oryginału (`TshirtExtractPalette`), a farba J tylko koloruje plamę
J (`TshirtReplaceColors`) — w obu trybach: bez sitodruku i z sitodrukiem
(`TshirtRender` dostał parametr `Palette`). Farby startowe bez sitodruku =
kolory palety; z sitodrukiem = najbliższa z dotychczasowych farb domyślnych,
każda najwyżej raz.

**Powielacz — nazwy** (`frmStencilDlg.pas`, `i18n/*.tsv`, `uI18n.pas`,
`tools/i18n_common.ps1`) — skrót „PRL” w opisie ujednolicony we wszystkich
językach (CS miał „PLR”, FR/IT/ES/PT „RPP”). Farby w ramce „Kolor tuszu” po
polsku w formie męskiej (tusz): Czarny (PRL), Fioletowy (Zachód), Granatowy
(offset), Czerwony (stemple), Zielony; szósta farba zamiast „Sepia” (nazwa
efektu, nie tuszu) ma nowy klucz 1168 „Brown (faded)” — PL „Brązowy
(spełznięty)”, tusz utleniony z biegiem lat. Limit walidatora 1096 → 1097.
Przy okazji „Kolor tuszu” w Komiksie: Czerwony, Zielony, Niebieski, Żółty.

**Czcionka programu w oknach bez .dfm i w komunikatach** (`uTitleBar.pas`,
`fMain.pas`, `frmDuotoneDlg.pas`, `frmTimelapseDlg.pas`, `Fotografista.dpr`)
— naprawione: okna tworzone w kodzie i komunikaty miały czcionkę systemową,
bez reakcji na ustawienie 8–12 pt. Przyczyny: forma bez `.dfm` nie dostaje
czcionki w `Loaded`, a `ParentFont := True` bez rodzica nic nie robi
(`Vcl.Controls.pas:6979-6980`); `MessageDlg`/`InputQuery` biorą
`Screen.MessageFont`, którego program nie ustawiał. Teraz `TFotoForm`
przypisuje czcionkę programu formom bez `.dfm` (test wydajności, postęp
Timelapse), zwykłe formy z kodu (postęp przetwarzania wsadowego, Zarządzanie
makrami, preset Duotone, odtwarzacz Timelapse) robią `Font.Assign`, a
`Screen.MessageFont` ma rozmiar czcionki programu przy starcie i po zmianie
w oknie Interfejs. Przyciski komunikatów (`MessageDlg`, pytanie o zapis,
`InputQuery`) VCL liczy z czcionki komunikatów (14 jednostek dialogu), więc
przy 12 pt były wyższe niż w reszcie programu — teraz dostają domyślną
wysokość przycisku (`NormalizeDialogButtons` w `TfrmMain.FormActiveChanged`).
Okna systemu Windows (kolor, folder, otwórz/zapisz) bez
zmian. Audyt `tools/audyt_sztywne_okna.ps1` łapie też `inherited CreateNew`.

**Okna — układ z zawartości** (audyt `tools/audyt_sztywne_okna.ps1`) — okna
ze sztywnymi wymiarami przerabiane na układ liczony z czcionki i tekstów:
- Ustaw wymiary zaznaczenia (`frmSelSizeDlg.pas`) — pole zawsze pod etykietą
  (przy 12 pt etykieta wchodziła na pole), kolumny z dłuższej etykiety,
  OK/Anuluj do prawej.
- Kafelkowanie (`frmTileDlg.pas`) — układ wierszowy bez zmian; pole zaraz za
  najdłuższą etykietą, wysokość okna z wierszy (bez pustego pasa nad
  przyciskami).
- Wydajność (`frmPerformanceDlg.pas`) — ramka rozdzielczości z liczby pozycji
  i najdłuższego tekstu, pole „Płynne skalowanie podglądu” z wysokością z
  czcionki (było 17 px), OK/Anuluj do prawej.
- Przetwarzanie wsadowe (`frmBatchDlg.pas`) — układ bez zmian, liczony:
  kolumna etykiet z najdłuższej etykiety, pola z przyciskami „Wybierz…”,
  pola wyboru z tekstu, Start/Zamknij do prawej z marginesem (Zamknij
  dotykał prawej krawędzi okna).
- Interfejs (`frmInterfaceDlg.pas`) — pionowy stos sekcji bez zmian wyglądu,
  pozycje liczone z wysokości kontrolek (było co 64 px), szerokość kolumny z
  najdłuższego tekstu, opis koloru tła zawijany; przeliczane także przy
  zmianie czcionki podglądem z tego okna.
- Risografia V1/V2 (`frmRisoDlg.pas`, tylko okno — efekt bez zmian) — lista
  pokazuje wszystkie zestawy farb bez przewijania, szerokość z najdłuższej
  nazwy (przeliczana przy zmianie czcionki); podgląd z proporcji zdjęcia obok
  listy, nie ze sztywnej szerokości okna; OK/Anuluj do prawej.
- O programie (`AboutBoxUnit.pas`) — jeden margines z czcionki z obu stron
  (długi wiersz dotykał prawej krawędzi), kolumna tekstu zaraz za logo,
  linia oddzielająca na całą szerokość treści (było 496 px), copyright od
  lewego marginesu (było 26 px); przeliczane także po zmianie czcionki; pole
  logo w rozmiarze obrazka (było 150×220, obrazek 114×41 wyśrodkowany).
- Okno postępu przetwarzania wsadowego (`fMain.pas`, tworzone w kodzie) —
  czcionka programu (wcześniej domyślna systemowa, bez reakcji na 8–12 pt),
  szerokość z najdłuższej nazwy pliku w serii (limit połowy ekranu, dalej
  skracanie wielokropkiem), wysokość okna i szerokość przycisku Anuluj z
  czcionki.
- Zarządzanie makrami (`fMain.pas`, tworzone w kodzie) — czcionka programu,
  listy makr i kroków po 8 wierszy (lista kroków miała ok. 4), kolumna
  przycisków o szerokości najdłuższego napisu (było 85 px), Zamknij równo z
  dołem listy kroków; rozmiar okna z zawartości (było 480×340 z ramką).
- Wczytaj preset Duotone (`frmDuotoneDlg.pas`, tworzone w kodzie) — czcionka
  programu, lista ok. 10 wierszy z szerokością z najdłuższej nazwy, przyciski
  o wspólnej szerokości z napisów (było 90 px); rozmiar okna z zawartości
  (było 320×220).
- Test wydajności (`frmBenchmarkDlg.pas`, trzy okna tworzone w kodzie) —
  wprowadzenie: opis zawijany na ok. 50 znaków, wysokość z tekstu; postęp:
  lista na wszystkie 12 operacji bez przewijania, szerokość z najdłuższej
  nazwy; wyniki: raport Courier New w rozmiarze czcionki programu (było stałe
  9 pt), pole w rozmiarze treści do 80% ekranu; przyciski z napisów, do
  prawej (było 430×165 / 240×230 / 540×450). Liczby w raporcie z ustawień
  regionalnych Windows (po polsku `1 253,54`) — wcześniej raport mieszał
  przecinek (wyniki uśredniane) i kropkę (pozostałe); szablon i18n 737
  `%.2f` → `%.2n` (separator tysięcy) we wszystkich językach. Naprawione:
  czeski szablon miał niepoprawny format `%,2f`, przez który test wydajności
  po czesku przerywał się wyjątkiem. Naprawione: w oknie wyników do pierwszego
  kliknięcia widniał jasny pasek — ślad poziomego paska przewijania stylu,
  utworzonego przy domyślnym rozmiarze pola (185×89), zanim pole zostało
  powiększone; raport przekazywany do okna przy tworzeniu, a rozmiar pola
  liczony z tekstu raportu przed utworzeniem jego okna.
- Przetwarzanie wsadowe — po wybraniu folderu pole ścieżki pokazuje jej
  koniec (nazwę folderu).
- Timelapse (`frmTimelapseDlg.pas`) — naprawione: przełączniki sortowania i
  trybu (Alfabetycznie / Według daty utworzenia, Zapisz do pliku / Pokaż jako
  prezentację) miały stałe 17 px z `.dfm`, więc przy 12 pt obcinały dół liter
  (g, y); wysokość z czcionki jak pole wyboru w oknie Wydajność. To samo w
  Retuszu (`frmToolsDlg.pas`, para przełączników wszystkich rodzin narzędzi),
  Zaznaczeniu (`frmSelDlg.pas`, Kontur / Maska) i Stereogramie
  (`frmStereogramDlg.pas`, Losowy zasiew).
- Komiks (`frmComicDlg.pas`) — naprawione: przy zdjęciu pionowym (podglądy
  węższe niż 400 px) ramka „Kolor tuszu” zasłaniała prawą krawędź ramki
  „Styl” i wystawała poza okno, bo obie miały stałe 400 px z `.dfm`. Teraz
  każda ma szerokość swojej kolumny: „Styl” do kolumny podglądu 100%,
  „Kolor tuszu” do prawego marginesu okna. Gdy napisy przełączników nie
  mieszczą się w kolumnie (DE „Pop-Art – zwei Farben” przy zdjęciu
  pionowym), okno jest szersze — nie wyższe, bo wysokość ogranicza ekran.
- Risografia v3 (`frmRisoV3Dlg.pas`, tylko okno — efekt bez zmian) — pole
  „Liczba warstw” zaraz za etykietą (było na stałym miejscu z `.dfm`; przy
  12 pt etykieta wchodziła na pole, po niemiecku o 47 px).
- Dwukolor / Trójkolor / Czterokolor (`frmDuotoneDlg.pas`, `.dfm`) —
  naprawione: przyciski kolorów były obcinane do stałej szerokości okna, a
  plakietki stały na miejscach z `.dfm` i zasłaniał je przycisk lewej
  kolumny (po angielsku i niemiecku). Teraz dwie kolumny par plakietka +
  przycisk z szerokością z napisów, okno szersze w razie potrzeby, napisy
  przycisków do lewej (przy plakietce), odstępy między grupami z czcionki,
  podgląd na środku i OK/Anuluj do prawej liczone po tłumaczeniu okna
  (`RefitButtons`). Napisy przycisków kolorów bez końcowego dwukropka we
  wszystkich językach (jak po polsku): ID 647–650 i 950 w 8 plikach
  `i18n/*.tsv`, nowe klucze EN w kodzie i `.dfm`, `uI18n.pas` przegenerowany.
- Kolorowanie (`frmKolorowanieDlg.pas`, `.dfm`) — plakietka wybranego koloru
  przed przyciskiem „Wybierz kolor…”, jak w Dwu-/Trój-/Czterokolorze
  (wcześniej kolor widać było tylko w podglądzie).
- Płaskorzeźba (`frmReliefDlg.pas`) — naprawione: nazwy materiałów były
  wpisane w kod po polsku bez `T()`, więc w każdym języku były po polsku,
  choć tłumaczenia istniały (ID 601–605); teraz z kluczy EN przez `T()`.
- Okno główne (`fMain.pas`) — odstęp z czcionki między paskiem menu a polem
  obrazu (`ApplyCanvasGap`, przy starcie i po zmianie czcionki); wcześniej
  obraz zaczynał się tuż pod paskiem i litery menu stykały się ze zdjęciem.
- Zarządzanie makrami, postęp przetwarzania wsadowego, Wczytaj preset Duotone
  (`fMain.pas`, `frmDuotoneDlg.pas`) — przyciski o standardowej wysokości jak
  w pozostałych oknach (wcześniej liczonej z czcionki, wyższe od reszty).

**Okno Język** (`frmLanguageDlg.pas`, `frmLanguageDlg.dfm`) — układ liczony z
zawartości zamiast sztywnych 280×320 px. `TRadioGroup` (dzieli całą wysokość
między pozycje i zawsze rezerwuje pas na tytuł u góry) zastąpiona ramką
`TGroupBox` z przełącznikami rozmieszczanymi w kodzie: równy margines u góry
i u dołu, szerokość z najdłuższej widocznej nazwy języka, wszystko z
czcionki; OK/Anuluj wyrównane do prawej.

**Układ okien po tłumaczeniu** (`fMain.pas`, `uI18n.pas`) — naprawione:
`TfrmMain.FormActiveChanged` zastępuje obsługę z `uI18n` i tłumaczył okno bez
`RefitButtons`, więc układ każdego okna zostawał policzony w `DoShow` dla
tekstów angielskich, a dłuższe tłumaczenia bywały obcinane. Teraz po
`TranslateForm` wołane jest `RefitButtons`. Nowa funkcja `TAllLanguages`
(`uI18n.pas`, poza blokiem generowanym) zwraca tłumaczenia klucza we
wszystkich 9 językach — do rezerwowania miejsca na najdłuższe.

**Histogram — okno** (`frmHistogramDlg.pas`, `frmHistogramDlg.dfm`,
`fMain.pas`, `i18n/*.tsv`, `uI18n.pas`, `tools/i18n_common.ps1`) — naprawione:
wyrównanie działało od razu na obrazie (wpis w Cofnij i krok makra przy
każdym kliknięciu, kolejne kliknięcia się nakładały), a okno miało tylko
„Zamknij”. Teraz wybór w sekcji „Wyrównanie” (Bez wyrównania / Wyrównaj
kanały RGB / Wyrównaj jasność) pokazuje podgląd na obrazie, zawsze liczony
od oryginału; OK stosuje raz (jeden wpis w Cofnij i krok `EQUALIZE`),
Anuluj przywraca obraz. Opisany układ: sekcja „Informacja” — „Rozkład barw”
[Wszystkie] [R] [G] [B] [Jasność] zmienia tylko wykres; jasność ostatnia w
obu rzędach; pozycje liczone z szerokości tekstów. Wykres „Wszystkie”
nakłada kanały addytywnie (R+G żółty, część wspólna R+G+B jasnoszara, sama
jasność ciemnoszara) — wcześniej czerwony zasłaniał pozostałe; wykres
wyśrodkowany w oknie. Klucze i18n 1169–1173; limit
walidatora 1097 → 1102.

**Porządki — nieużywane funkcje** (`frmHistogramDlg.pas`, `uDistort.pas`,
`uImageIO.pas`, `uTshirt.pas`, `tools/audyt_nieuzywane.ps1`) — nowy audyt
funkcji z sekcji interface, których nic nie wywołuje (wynik w
`tools/tmp/audyt_nieuzywane.txt`). Usunięty martwy kod: `ShowHistogramDlg`
(okno otwiera `mnuHistogramClick`), `ApplyWaterRipple` (zastąpiona przez
`ApplyWaterRippleEx`), `GetFileFormatName`, `TshirtPosterize` (zastąpiona
przez `TshirtExtractPalette` + `TshirtMapToInks` + `TshirtReplaceColors`).
`UndoRestoreOriginal` zostaje — pomysł do przemyślenia (przywracanie
oryginału bez pliku na dysku). Bez zmian w działaniu programu.

**Przeciąganie plików na okno** (`fMain.pas`) — naprawione: upuszczony plik
nie był otwierany. Rejestracja `DragAcceptFiles` była wykonywana raz, w
`FormCreate`, a dalsza część `FormCreate` odtwarza okno (`Position :=
poDesigned` przy zapamiętanej pozycji woła `RecreateWnd`, `Vcl.Forms.pas:7371`;
zmiana stylu VCL wysyła `CM_RECREATEWND`, `Vcl.Forms.pas:6553`). Nowe okno nie
miało rejestracji. Rejestracja przeniesiona do `TfrmMain.CreateWnd`, więc
obejmuje każde odtworzenie okna.

**Maski po Kafelkowaniu i Tłach Amigi** (`fMain.pas`) — naprawione: Kafelkowanie,
Tło Amigi i Tło Amigi (rozciągnięte, MagicWB) zmieniały rozmiar obrazu bez
ruszania maski alfa i ochronnej. Maski o starym rozmiarze były po cichu
pomijane: znikała szachownica wymazanych miejsc, ochrona przestawała działać,
gumka nie dawała efektu. Teraz te operacje (także kroki makra `AMIGABG`,
`AMIGABGS`) odtwarzają obie maski jako puste i czyszczą zaznaczenie, a do
Cofnij trafiają z maskami (`UndoPushMasked`). W makrze tylko dla obrazu w
edytorze — przetwarzanie wsadowe podaje inną bitmapę.

**Cofnij/Ponów — widoczność wymazanych miejsc** (`fMain.pas`) — po Cofnij/Ponów
`FAlphaDirtyRect` jest przeliczany z treści maski alfa (nowa procedura
`RecalcAlphaDirtyRect`, odpowiednik `RecalcProtCoverCount`). Wcześniej
przywrócona maska bywała niewidoczna, gdy wcześniejsza operacja wyzerowała
prostokąt przez `EnsureAlphaMask`.

**Makra — zaznaczenie i maska ochronna** (`fMain.pas`) — odtwarzane makro
działało na całym obrazie, ignorując zaznaczenie i maskę ochronną. Teraz każdy
krok (`RunMacroStep`) jest ograniczany tak jak efekt ręczny (`NeedEffectBackup`
+ `RestoreOutsideSelection`). Wyjątek: kroki geometrii (`FLIPH`, `FLIPV`,
`ROTL`, `ROTR`, `ROT180`, `STRAIGHTEN`, `AMIGABG`, `AMIGABGS`), które same
przekształcają maski.

**Makra — przetwarzanie wsadowe a maski** (`fMain.pas`) — kroki `FLIPH`,
`FLIPV`, `ROTL`, `ROTR`, `ROT180` i `STRAIGHTEN` przekształcały maski obrazu
otwartego w edytorze także wtedy, gdy przetwarzanie wsadowe podawało inną
bitmapę. Maski są teraz ruszane tylko dla obrazu w edytorze.

**Zarządzanie makrami — panel szczegółów kroku** (`fMain.pas`, `uMacros.pas`,
`frmComicDlg.pas`) — po lewej stronie okna panel z parametrami kroku
wybranego na liście kroków; lista kroków pokazuje same nazwy. Komiks: nazwa
ze stylem („Komiks: Pop-art – dwie farby”), w panelu parametry z etykietami
(czułość krawędzi, grubość, kolor tuszu — tylko te, których styl używa);
20 efektów z jednym suwakiem: etykieta suwaka z okna efektu bez zakresu
(np. Sepia „Intensywność: 50”, Gamma „Gamma: 100”); palety Amigi
(OCS 32, EHB 64, AGA 256, Workbench 256, MagicWB) „Roztrząsanie: Tak/Nie”;
Stereogram: tryb wyjścia, odstęp, głębia, losowy zasiew; 28 kroków z kilkoma
parametrami (m.in. Bokeh, Poziomy, rastry, Kontrast, Cross-processing,
Płaskorzeźba, Sitodruk, Tło Amigi, Prostowanie, Wyrównanie histogramu) —
etykiety suwaków, nazwy pozycji list, Tak/Nie, kolory jako R/G/B; kroki bez
parametrów (odbicia, obroty) — pusty panel; kroki spoza spisu: parametry
ponumerowane w kolejności zapisu. Wszystkie etykiety z istniejących kluczy
i18n (bez nowych tekstów). Nazwy materiałów Płaskorzeźby w jednej stałej
(`frmReliefDlg.pas`, okno bez zmian). Krok bez kodu (stare makra) widoczny jako „?”. Odtwarzany krok Komiksu ma na pasku stanu i
w historii Cofnij nazwę ze stylem, jak efekt uruchomiony ręcznie.

**Makra — Stereogram z losowym zasiewem** (`frmStereogramDlg.pas`) —
naprawione: przy zaznaczonym „Losowy zasiew” efekt losował wzór, ale krok
makra zapisywał wartość z pola zasiewu, więc odtworzone makro dawało zawsze
ten sam wzór. Teraz zapisywany jest zasiew -1 (losowy), jak w samym efekcie.
Makra nagrane wcześniej zachowują stały wzór.

**Makra — zarządzanie w trakcie nagrywania** (`fMain.pas`) — „Zarządzaj
makrami” jest niedostępne podczas nagrywania. Odtworzenie innego makra
nagrywało tylko część jego kroków.

**Makra — Obraz olejny** (`frmOleoDlg.pas`, `fMain.pas`) — krok `OILPAINT`
zapisuje wartość suwaka, a promień liczy z szerokości obrazu przy wykonaniu
(jak `BLUR`/`SHARPEN`/`PIXELATE`). Wcześniej zapisywany był promień w pikselach
dla obrazu z chwili nagrania. Stare makra z `OILPAINT` dadzą inną siłę efektu.

**Makra — etykieta Wytłaczania** (`uMacros.pas`) — krok `EMBOSS` był opisany
jako „Płaskorzeźba” (klucz `Bas-relief`, taki sam jak `RELIEF`). Teraz
„Wytłaczanie” (klucz `Emboss`), zgodnie z nazwą efektu.

**Makra — uszkodzony macros.json** (`uMacros.pas`) — błąd odczytu pliku makr
(zły JSON, inny typ korzenia, brak pola) przerywał start programu. Teraz lista
makr startuje pusta, a plik jest kopiowany do `macros.json.bad`, zanim pierwszy
zapis go nadpisze.

**Odbicie, obrót, prostowanie — zaznaczenie** (`fMain.pas`) — operacje te
czyszczą zaznaczenie (jak Zmiana rozmiaru i Kadrowanie), także jako kroki
makra. Wcześniej prostokąt zostawał w starych współrzędnych.

**Timelapse — nieczytelne pierwsze zdjęcie** (`frmTimelapseDlg.pas`) — przy
eksporcie w oryginalnej rozdzielczości wymiary brane są z pierwszego zdjęcia,
które da się wczytać. Gdy nie wczyta się żadne, program pokazuje podsumowanie
zamiast tworzyć wideo 0×0.

**Ustaw wymiary zaznaczenia** (`frmSelSizeDlg.pas`) — naprawione: wpisane
wartości były ignorowane po kliknięciu OK i po Enterze, a zaznaczenie
zostawało w rozmiarze startowym. Okno zwraca teraz wartości odczytane
z pól.

**Końce linii** (`.gitattributes`) — dodana reguła `*.iss text eol=lf`
(`tools/setup_win32.iss`).

## [09-10.2026] — wersja 1.2.0

Różnica względem wersji 1.1.1 ze sklepu.

### Added

**Reorganizacja rastrów wzorkowych** (`fMain.pas`, `fMain.dfm`, `i18n/*.tsv`,
`uI18n.pas`, `tools/i18n_common.ps1`) — dotychczasowe efekty rastrowe
przeniesione z menu Druk do nowego podmenu „Rastry wzorkowe” („Pattern
rasters”): Grawerowanie, Krzyżowanie, Raster, Kropkowanie, Kostkowanie. W menu
Druk w ich miejscu pojawiły się nowe, rozszerzone wersje (poniżej); Kostkowanie
zyskało nową wersję w menu Narzędzia. Dodano klucze i18n z zakresu 1126–1155 we
wszystkich 9 katalogach; walidator integralności (`i18n_common.ps1`) ustawiony
na 1084 rekordy.

**Raster liniowy** (`frmLineRasterDlg.pas`, `frmLineRasterDlg.dfm`, `fMain.pas`,
`fMain.dfm`, `uMacros.pas`, `Fotografista.dpr`, `i18n/*.tsv`, `uI18n.pas`) —
nowa wersja Grawerowania. Linie o zmiennej grubości zależnej od jasności;
suwaki: rozmiar komórki (4–16 px), maksymalna grubość linii (1–8), kąt linii
(0–179°), dopasowanie do kształtu (0–100). Makro `LINERASTER`.

**Raster krzyżowy** (`frmRasterKrzyzowyDlg.pas`, `frmRasterKrzyzowyDlg.dfm`,
`fMain.pas`, `fMain.dfm`, `uMacros.pas`, `Fotografista.dpr`, `i18n/*.tsv`,
`uI18n.pas`) — nowa wersja Krzyżowania. Dwa zestawy linii pod kątami 0–179°;
rozmiar komórki (4–64 px), maksymalna grubość linii (1–64). Makro `RASTERKRZ`.

**Raster punktowy** (`frmRasterPunktowyDlg.pas`, `frmRasterPunktowyDlg.dfm`,
`fMain.pas`, `fMain.dfm`, `uMacros.pas`, `Fotografista.dpr`, `i18n/*.tsv`,
`uI18n.pas`) — nowa wersja Rastra (dawnego Halftone). Obrócona siatka punktów
o rozmiarze zależnym od jasności; rozmiar komórki (4–64 px), kąt siatki
(0–45°), maksymalny rozmiar punktu (10–100%), krzywa tonalna (30–300),
wygładzenie krawędzi (0,0–2,0 px). Makro `RASTERPUNKT`.

**Raster kropkowany (Poisson)** (`frmPoissonDlg.pas`, `frmPoissonDlg.dfm`,
`uPoissonStipple.pas`, `fMain.pas`, `fMain.dfm`, `Fotografista.dpr`,
`i18n/*.tsv`, `uI18n.pas`) — nowa wersja Kropkowania. Rozkład punktów Poissona
o promieniu zależnym od jasności (ciemno małe, jasno duże kropki); wielkość
kropki (0,1–10,0% krótszego boku), krzywa tonalna (10–500, 100 = liniowa).
Deterministyczne ziarno lokalne (bez globalnego RandSeed). Okno z podglądem
nawigatora i fragmentem 1:1 liczonym w tle; pełny wynik przy OK liczony w
wątku roboczym, Cancel przerywa bez zmiany obrazu. Bez wpisu w makrach.

**Obraz z kostek do gry** (`frmDiceImgDlg.pas`, `frmDiceImgDlg.dfm`,
`uMacros.pas`, `fMain.pas`, `fMain.dfm`, `Fotografista.dpr`, `i18n/*.tsv`,
`uI18n.pas`, `tools/i18n_common.ps1`) — nowa wersja Kostkowania w menu
Narzędzia („Image from dice..."). Mozaika z kostek 1–6 oczek w 6 poziomach
jasności: czarna ściana, białe oczka (jasne = 6 oczek, ciemne = 1 oczko; poprawione
2026-10-25, wcześniej opis odwrotny). Komórka = ściana kostki + 1 px
białej przerwy; suwak „Cell size” (24–64 px, krok 2, domyślnie 32 px; wewnętrznie
pozycja × 2) wybiera szczegółowość; wiersz „Number of dice:” pokazuje liczbę
kostek = kolumny × wiersze, z zaokrągleniem w górę przy krawędziach (częściowa
kostka renderowana w całości). Jasność komórki brana z obrazu zmniejszonego do
siatki kolumny × wiersze (StretchDraw, HALFTONE). Wzorzec oczka jest jeden dla
wszystkich kostek (maska „stamp”, okrąg w całkowitych współrzędnych), więc
wszystkie oczka mają identyczny kształt; promień R = Round(ściana/11)
zmniejszany tak, by oczka miały co najmniej 3 px marginesu od krawędzi ściany
(odstęp między oczkami sąsiednich kostek = 2·3+1 = 7 px). Makro `DICEIMG`.
Dodane 4 klucze i18n (ID 1131, 1132, 1133, 1136) we wszystkich 9 katalogach.

**Korekta perspektywy** (`uTransform.pas`, `frmPerspectiveDlg.pas`,
`frmPerspectiveDlg.dfm`, `fMain.pas`, `fMain.dfm`, `Fotografista.dpr`,
`i18n/*.tsv`, `uI18n.pas`) — nowe narzędzie w menu Korektor. Modalne okno
podglądu z czterema uchwytami narożników; przeciąganie ich na krawędzie
prostokąta usuwa zbieżność linii (perspektywa architektury, korekta kadru).
Podgląd odświeżany w trakcie przeciągania. Przekształcenie przez homografię
liczoną z prostokąta wyjściowego na czworokąt (`uTransform.pas`, macierz 3×3,
konwencja współrzędnych krawędziowych). Czworokąt wklęsły wykrywany przez
`QuadIsConvex` — wtedy warp zwraca `nil` i obraz zostaje bez zmian. Warp
wymaga 24-bitowego źródła. Maska alfa (wytarte miejsca) jest przekształcana
razem z obrazem, maska ochronna jest odtwarzana jako pusta, świadomie bez
przenoszenia geometrii zaznaczenia; Cofnij przywraca obie razem z obrazem. Ścieżka
macro pominięta (brak mapowania w `MacroCodeForOpName`). Dodane 4 klucze i18n
(ID 1122–1125) we wszystkich 9 katalogach; walidator integralności podniesiony
do 1056 rekordów.

**Celownik pędzla — ustawienie wyglądu** (`uPrefs.pas`, `frmInterfaceDlg.pas`,
`frmInterfaceDlg.dfm`, `fMain.pas`, `i18n/*.tsv`) — Ustawienia > Interfejs
mają listę „Brush crosshair" i pole krzyżyka w okręgu.
- `Circle outline` (domyślnie, dotychczasowe zachowanie) rysuje własny okrąg
  pędzla; `Crosshair (precise)` zostawia systemowy krzyżyk (`crCross`) bez
  okręgu. Dotyczy pędzla, gumki i maski ochronnej
- wybór zapisany jako indeks w `[Interface]\BrushCursorMode` (0/1, poza
  zakresem → 0), więc kolejność pozycji listy nie może się zmieniać
- pole „Show crosshair in brush outline" (`[Interface]\BrushCrosshairCenter`,
  domyślnie wyłączone) dorysowuje w środku okręgu krzyżyk dwukolorowy,
  tylko gdy promień ≥ 5 px. W trybie Crosshair pole jest wyszarzone, a jego
  stan zostaje zachowany
- zmiana działa od razu przy aktywnym pędzlu, gumce lub masce:
  `mnuSettingsInterfaceClick` wywołuje ponownie `Activate` narzędzia
- `UpdateBrushCursor` wychodzi na początku, gdy tryb ≠ 0, więc w trybie
  Crosshair próbnik też nie rysuje okręgu (wcześniej go rysował mimo `crCross`)
- klucze i18n 1118–1121 w 9 językach; licznik rekordów w bramce
  (`tools/i18n_common.ps1`) 1048 → 1052

### Changed

**Domknięcie rastrów wzorkowych** (`Fotografista.dproj`, `fMain.dfm`,
`i18n/*.tsv`, `uI18n.pas`, `tools/i18n_common.ps1`) — dopisano brakujące 5
unitów do listy `DCCReference` w `.dproj` (`frmDiceImgDlg`,
`frmRasterKrzyzowyDlg`, `frmRasterPunktowyDlg`, `frmPoissonDlg`,
`uPoissonStipple`); wcześniej `.dproj` miał 57 wpisów wobec 62 w `.dpr`, więc
IDE nie pokazywało tych formularzy w Menedżerze projektów. Dodano też
podpowiedź (`Hint`) dla pozycji „Raster kropkowany” (`mnuPoisson`) — jedynej
nowej pozycji menu bez podpowiedzi (klucz i18n 1155 we wszystkich 9 katalogach;
walidator integralności na 1084 rekordy).

**Korekta perspektywy — margines i obrys podglądu** (`frmPerspectiveDlg.pas`) —
obraz w oknie źródłowym odsunięty o margines `FPad` równy zasięgowi narożnego
uchwytu (`(Round((cHandleSize + 2) * FDpiScale) div 2) + 1`, 7 px @100% DPI),
dzięki czemu wszystkie cztery krawędzie quada i wszystkie narożne uchwyty są w
pełni widoczne; wcześniej prawa i dolna krawędź oraz uchwyty narożne były
obcinane przez GDI na granicy canvasu. Obrys kadru dwuwarstwowy — 3 px czarny
pod spodem i 1 px biały na wierzchu — jest widoczny zarówno na jasnym, jak i
ciemnym tle zdjęcia. Linia rysowana 1 px poza obrazem na krawędziach
lewej/górnej (korekta `X<=0`/`Y<=0`). Bez zmian w wyniku przekształcenia.

**„Zapisz jako" startował z rozszerzeniem w nazwie** (`fMain.pas`) — pole nazwy
otwierało się z pełną nazwą pliku (np. `obraz.png`); teraz startuje bez
rozszerzenia (`ChangeFileExt(FFilePath, '')`). Rozszerzenie nadal nadaje
wybrany format przy zapisie (`FilterIndex`), więc zapisany plik jest bez zmian.

**Wczytywanie WebP, HEIC, HEIF i AVIF** (`uImageIO.pas`) — program nie otwierał
tych plików (komunikat „Range check error"). `LoadSkiaImageToBitmap` kodowała obraz
do BMP, a Skia4Delphi nie koduje BMP, więc wynik był pustą tablicą, a `Bytes[0]`
wychodziło poza zakres. Teraz kodowanie do PNG, sprawdzenie pustego wyniku i
wczytanie przez `TPngImage`, wynik w `pf24bit`. Wczytanie jest wolniejsze niż PNG
(ok. 1,5 s wobec 0,5 s w teście).

**Adres dokumentacji online** (`fMain.pas`, `mnuHelpOnlineDocsClick`) — pozycja
otwiera stronę programu na własnej domenie zamiast strony dokumentacji wersji
Hollywood. Nazwa pozycji menu bez zmian, bo dokumentacja ma tam trafić

## [10.2026] — wersja 1.1.1

Różnica względem wersji sklepowej z 08-09.2026. Elementy już opisane w tej
sekcji — pędzle malowania, klonu, jasności i ostrości, siła per rodzina,
limit skoku dodge/burn, pędzel zamiany koloru, balans bieli, maska ochronna,
zaznaczenia, usuwanie tła — nie są powtarzane. Poniżej tylko to, co doszło
lub zmieniło zachowanie.

### Added

**Wspólna bramka integralności katalogów** (`tools/i18n_common.ps1`,
`tools/i18n_common_test.ps1`) — moduł używany przez wszystkie trzy skrypty i18n
(`gen_i18n`, `audit_i18n`, `audyt_i18n_nietlumaczone`). Kontroluje: dokładnie
jeden BOM w całym pliku, wyłącznie CRLF, końcowy CRLF, format `ID<TAB>tekst`,
1048 rekordów, brak zduplikowanych ID, brak U+FFFD. Liczenie wystąpień BOM
w całym pliku zamyka klasę błędów, która przechodziła po cichu — podwójny BOM
nie wykrywał żaden wcześniejszy skrypt. Test regresyjny sprawdza 6 uszkodzeń
na własnych fixture'ach, w tym podwójny BOM.

**S5 — zgodność formy wielokropka z konwencją języka**
(`tools/audyt_i18n_nietlumaczone.ps1`) — FR `…` (U+2026), pozostałe katalogi
`...`, EN wyłączony (jest kluczem kontraktu `.dfm` / `T()`). Świadomie bez
tabeli wyjątków: każdy rozjazd to błąd treści, a nie „zaakceptowana decyzja".
Stan wejściowy **0 naruszeń w 8 katalogach** (111× `...` w EN i 7 tłumaczeniach,
111× `…` we FR), więc reguła jest detektorem regresji, a nie tabelą dopasowaną
do bieżących danych.

**Audyt formy językowej** (`tools/audyt_linguistic_qa.ps1`) — osobny, tylko do
odczytu raport poza istniejącym S1–S5. Obejmuje 9 katalogów (z EN jako
kontraktem) i raportuje: interpunkcję hiszpańską na początku zdania (`¿` `¡`),
formę cudzysłowu per język, wielokropki oraz — informacyjnie — separatory
liczbowe. Raport w `tools/tmp/linguistic_qa.txt`.
- konwencje cudzysłowów są **zatwierdzoną tabelą binarną** (bez wyjątków):
  PL/CS/DE `„…”` (U+201E…U+201C), IT/ES/PT `«…»` (U+00AB…U+00BB, PT-PT =
  europejski). EN wyłączony — prosty `"` jest tam dopuszczalny jako klucz
  kontraktu `.dfm` / `T()`. **AF również wyłączony**: afrykanerski naśladuje
  konwencję brytyjską, więc zostaje przy prostym `"` (decyzja użytkownika
  2026-10-01). Pomiar katalogu AF potwierdza, że wyłączenie jest bezstratne:
  0 glifów typograficznych, 8 prostych cudzysłowów — dokładnie jak w EN
- **Pułapka Unicode:** w konwencji DE/CS U+201C pełni rolę **zamknięcia**, mimo
  nazwy `LEFT DOUBLE QUOTATION MARK` (wątek Unicode Mail List, Otto Stolz,
  2006). U+201D w PL/CS/DE to błąd, nie wariant. Reguła L3c wykrywa to
  pozycyjnie — po glifie otwarcia sprawdza, **który** glif parę zamyka.
- **stan po normalizacji: wszystkie reguły L1–L3 = 0 naruszeń** w 9 katalogach
- reguła L4 (separatory liczbowe) **nie została zaimplementowana** — pomiar
  katalogów nie znalazł realnych przypadków: jedyne kropki dziesiętne to
  specyfikatory `printf`, a grupowanie to zawsze `0`
- skrypt nie zmienia katalogów i nie przechodzi w tryb „fix" — ma być
  bezpiecznym detektorem, nie automatem edycji

**Jednorazowy skrypt normalizujący** (`tools/fix_fr_typography.ps1`) —
zamiana `U+202F` → `U+00A0` przed `:` oraz wewnątrz guillemetów. Uruchamiany
ręcznie, nie wbudowany w audyt. Zawiera twardą bramkę: liczba dwukropków
przed i po musi się zgodzić (dodana po incydencie, w którym pierwsza wersja
skryptu zjadła 189 znaków `:` — pętla `StringBuilder` zamieniała spację,
nie dokładając samego dwukropka; katalog odtworzony z `HEAD`, zweryfikowany
bajt po bajcie, `git diff` pusty).

**Jednorazowy skrypt normalizujący** (`tools/fix_quote_glifs.ps1`) — ujednolicenie
glifów cudzysłowu do zatwierdzonej tabeli: PL/CS/DE → `„…”`, IT/ES/PT → `«…»`,
plus `¡Aleluya! Por fin.` w hiszpańskim 625. **26 komórek** w 6 katalogach
(801 w IT/PT, 978/979/983/984 wszędzie, 625 w ES).
AF i EN celowo nietknięte — oba katalogi mają wyłącznie proste `"`.
Skrypt wyposażony w cztery bramki: integralność TSV przed i po, **round-trip**
(odwrócenie zamiany musi odtworzyć oryginał), niezmieniona liczba dwukropków,
raport każdej zmienionej komórki.
- dwie bramki okazały się konieczne — pierwsza wersja skryptu zawierała
  `$STRAIGHT = '"'`, co w PowerShell daje **dwa** znaki (podwójny cudzysłów
  delimituje string), więc `-split` niczego nie dzielił i skrypt raportował
  „pary: 22 / zmienionych: 0". Druga wersja rekonstruowała wartość przez
  `$parts -join`, co generowało **dodatkowe** cudzysłowy (`"""%s"?`) — złapane
  przez round-trip, zanim cokolwiek trafiło na dysk. Dopiero wersja
  podmieniająca znaki w miejscu (`Substring`, od prawej do lewej) przeszła
  wszystkie bramki; najpierw zweryfikowana na kopbach w `tools/tmp/probe*`
- reguła L3c z pierwszej wersji audytu zgłaszała **fałszywe naruszenie** na
  poprawnym niemieckim 801: skanowała cały string w poszukiwaniu „obcych"
  glifów, więc samo poprawne `„` otwarcie było uznane za złe zamknięcie.
  Przepisana na wykrywanie pozycyjne i pokryta 11 przypadkami testowymi
  (`tools/tmp/test_l3c.txt`) — łapie pułapkę U+201D i nie reaguje na poprawne
  pary w żadnym z 7 języków

### Changed

**Wersja EXE nie zgadzała się z wersją paczki** (`Fotografista.dproj`) —
`FileVersion`/`ProductVersion` w `Win64|Release` stały na `1.0.6.0` od pierwszego
commita, m.in. w commitach „O programie: wersja 1.1" i „MSIX 1.1.0.0". Skutek
realny, nie teoretyczny: opublikowana paczka miała w manifeście `1.1.0.0`, a
`Fotografista.exe` w środku `1.0.6.0`. Ustawione `1.1.1.0`.
- `tools/check_version.ps1` — nowy strażnik krzyżujący cztery źródła numeru:
  `dproj` `Win64|Release` (referencja: `FileVersion` **i** `ProductVersion` w tej
  samej linijce, bo obie trafiają do EXE i obie widać we Właściwościach
  pliku), `RealAppVersion`, `AppxManifest` `Identity/@Version`, `set VER` w
  `build_msix.cmd`. Wypisuje plik, linię i wartość do poprawy. Brak pliku to
  „pominięto", nie błąd — `packaging/` jest gitignorowany, więc czysty clone
  nadal musi umieć zbudować paczkę ZIP
- `tools/test_check_version.ps1` — regresja na własnym drzewie w `tools\tmp\`
  (prawdziwe repo nietknięte). Trzy wstrzyknięte uszkodzenia: rozdzaj
  `FileVersion`/`ProductVersion` w jednej linijce, całkowity brak
  `ProductVersion`, stan czysty. 3/3
- `build_msix.cmd` woła strażnika jako **pierwszy** test sekcji „kontrola
  wejścia", przed kopiowaniem do `packaging\x64` i przed pytaniem o hasło;
  rozjazd kończy się `exit 1`. Twardy blok, nie ostrzeżenie: `1.0.6.0`
  przeszło całą ścieżkę publikacji aż do Storea właśnie dlatego, że nikt tego
  nie porównał
- `release/` ma `dproj` celowo na `1.1.0.0` (tag `v1.1`) i strażnik raportuje
  tam rozjazd. To prawda, nie usterka: `release/` nie służy do budowania, a
  numer faktycznie opublikowany nie może być cofnięty

**Skrypty buildowe były związane z jednym dyskiem** (`tools/build_msix.cmd`,
`tools/build_dist.cmd`, `tools/fix_buttons.ps1`, `tools/fix_fr_typography.ps1`,
`tools/fix_quote_glifs.ps1`, `tools/recover_buttons.ps1`,
`tools/recover_dfm.ps1`) — `C:\Fotografista\Delphi` zastąpione `%~dp0` (`.cmd`)
i `$PSScriptRoot` (`.ps1`), więc działają w każdym sklonowanym repo, niezależnie
od dysku. Wariant `.ps1` to wzorzec już obecny w 12 skryptach `tools/`.
- hasło do certyfikatu nie jest już zapisane w `build_msix.cmd`; bramka pyta je
  interaktywnie (`set /p`) i odmawia pakowania przy pustym

**Maska alfa nie podążała za obrazem przy zmianach geometrii** (`fMain.pas`) —
osiem nowych wrapperów `Alpha*` dla `FAlphaMask`, podpiętych wszędzie tam, gdzie
przepuszczano już `Prot*` dla `FProtMask`.
- `AlphaRotateLeft` / `AlphaRotateRight` / `AlphaRotate180` / `AlphaFlipH` /
  `AlphaFlipV` / `AlphaCrop` / `AlphaResize` / `AlphaResizeCrop` — geometria
  identyczna jak `Prot*` (te same indeksy, ten sam nearest-neighbour);
  dodatkowo każda oznacza `FAlphaDirtyRect` nowym prostokątem, bo
  `DrawCheckerRect` traktuje pusty rect jako „zero kosztu" i szachownica
  zostałaby stara
- odbicia: `ProtFlipH` / `ProtFlipV` były już w menu, ale makro wołało same
  prymitywy. `FLIPH` / `FLIPV` w `ApplyMacroStep` dostają teraz komplet, tak jak
  `ROTL` / `ROTR` / `ROT180`. `NotifyBitmapResized` **tu nie wchodzi** — flip nie
  zmienia wymiarów, a `UpdateZoomFit` zresetowałby zoom, którego użytkownik nie
  ruszał
- obrót o 90°, kadrowanie do zaznaczenia, resize i resize z przycięciem miały
  **tylko** `Prot*`. Po zmianie rozmiaru maska zostawała stara, a wartowniki
  rozmiaru w `DrawCheckerRect` i `DrawProtMaskOverlay` kończą wtedy rysowanie
  po cichu — objaw to brak nakładki przezroczystości, nie komunikat błędu
- ścieżka makra (`ApplyMacroStep`) wołała same prymitywy (`DoRotateLeft`,
  `DoRotateRight`, `DoRotate180`, `DoFlipH`, `DoFlipV`, `RotateAndCrop`) bez
  żadnego wrappera. Kroki `ROTL` / `ROTR` / `ROT180` / `FLIPH` / `FLIPV` /
  `STRAIGHTEN` dostają komplet teraz
- `RunMacro`: `UndoPush` → `UndoPushMasked(FBitmap, FAlphaMask, FProtMask)`.
  Bez tego dodanie masek do makra wprowadziłoby **drugi** błąd — cofniecie
  przywracałoby bitmapę, a zostawiało maskę obróconą. `UndoPushMasked` przyjmuje
  `nil` dla obu masek (`uUndo.pas:79-91`), więc kroki ich nie dotykające nie płacą
  za to nic
- nowa `NotifyBitmapResized` jako jedyna brama zmiany rozmiaru, wołana jawnie
  z każdego miejsca. Celowo **nie** wplatana w `FinishEffect` — maska potrzebuje
  kąta i geometrii, które zna tylko wywołujący, a `FinishEffect` otrzymuje
  wyłącznie nazwę operacji i czas. Świadomie pominięta przy obrocie 180° i
  odbiciach: nie zmieniają wymiarów, a `UpdateZoomFit` zresetowałby zoom,
  którego użytkownik nie ruszał
- `ProtResizeCrop` dostał pełną geometrię `ImageResizeCrop`
  (`uTransform.pas:153-159`) — liczy `ExcessW`, `ExcessH`, `CropX` i `CropY`
  z obu osi (`fMain.pas:6963-6973`), więc maska przycina tak samo jak obraz.
  Wcześniejsza wersja liczyła tylko `CropY` i w osi X nie przycinała wcale
- `AlphaRotateAngle`: `FAlphaDirtyRect` przeniesiony **przed** przypisaniem
  maski, żeby `FAlphaMask := NewMask` było ostatnią instrukcją w `try`. W drugą
  stronę wyjątek zostawiłby `except` ze zwolnieniem bitmapy już przypisanej do
  pola, czyli z wiszącym wskaźnikiem
- prostoowanie skanu: wywołanie `UpdateLayout` wprost w handlerze zamienione na
  `NotifyBitmapResized`, żeby szła ta sama ścieżka co przy resize i obrocie
- **rozważone, do osobnej decyzji:** przeniesienie obsługi masek do warstwy
  geometrii — `RotateAndCrop(Bmp, ProtMask, AlphaMask, Angle)` w
  `uTransform.pas`. Procedura ma tylko dwa miejsca wywołania (handler menu i
  ścieżka makra), więc zmiana podpisu jest tania i dałaby wszystkim wywołującym
  maskę za darmo, zamiast polegać na tym, że każde miejsce pamięta o trzech
  warstwach naraz. W tym etapie **niewdrożone**

**Kolejność narożników w oknie resize/crop jest celowa** (`frmResizeCropDlg.pas`) —
`rgCorner` ma `Columns = 2`, a VCL wypełnia grupę **kolumnami**, nie wierszami.
Kolejność pozycji (`frmResizeCropDlg.pas:45-48`) to celowo `Top-left`,
`Bottom-left`, `Top-right`, `Bottom-right`, żeby narożniki stały tam, gdzie są na
obrazie: lewy górny i lewy dolny w lewej kolumnie, prawy górny i prawy dolny w
prawej.
- wewnętrzna numeracja `Corner` w `ImageResizeCrop` (`uTransform.pas:153-159`) jest
  **wierszowa**: `0` = lewy górny, `1` = prawy górny (`CropX = ExcessW`),
  `2` = lewy dolny (`CropY = ExcessH`), pozostałe = prawy dolny. Nie pokrywa się
  z kolejnością pozycji w UI
- `VisualToCorner = (0, 2, 1, 3)` (`frmResizeCropDlg.pas:130`) to świadome
  tłumaczenie między tymi dwoma porządkami: `Bottom-left` → `2`, `Top-right` →
  `1`. **Nie jest błędem i nie powinno być upraszczane do identity** — przy
  mapowaniu 1:1 prawy górny wylądowałby w dole lewej kolumny, więc wybór
  wyglądałby jak z innego obrazu niż oglądany

**Lista motywów obcinała najdłuższą nazwę** (`frmInterfaceDlg.dfm`) —
`cmbTheme` (`Style = csDropDownList`) miał `Width = 200`. W tym trybie VCL bierze
szerokość rozwiniętej listy z `Width` (`TCustomComboBox.GetDropDownWidth`,
`Vcl.StdCtrls.pas:4527-4532` — gdy `FDropDownWidth = 0`, zwraca `Width`), więc
`Windows 10 Blue Whale LE`, najdłuższa nazwa w `TStyleManager.StyleNames`,
została ucięta bez możliwości rozszerzenia przez użytkownika.
- `Width` 200 → **224**, dobrane pod **maksymalną dozwoloną czcionkę 12 pt**
  (`spinFontSize.MaxValue = 12`): sam tekst to 201 px, dołożone 17 px na
  strzałkę rozwijania (`SM_CXVSCROLL`) i ~5 px marginesu. W zakresie 8–12 pt
  mieści się wtedy każda nazwa, a nie tylko przy 9 pt
- druga linia: `AutoDropDownWidth = True` — VCL poszerza listę do najszerszej
  pozycji sam, gdy `MaxItemWidth > Width` (`Vcl.StdCtrls.pas:4889-4915`),
  jako zabezpieczenie na przyszłe nazwy
- okno **nieposzerzone**: `16 + 224 = 240 < ClientWidth = 340`
- **pułapka:** samo `AutoDropDownWidth` nie dawało efektu — przy 9 pt tekst ma
  151 px, więc warunek `MaxItemWidth > Width` był fałszywy i VCL słusznie nic
  nie poszerzał. Nazwy motywów trzeba było mierzyć w **największej
  dozwolonej czcionce**, nie w domyślnej

**Suwaki: usunięte kreski podziałki** (`uTitleBar.pas`, `uCanvasTools.pas`) —
`TickStyle := tsNone` dla wszystkich 92 suwaków w 76 formularzach, **bez
wyjątku**.
- powód: `tsAuto` sam liczy gęstość kresek z `Min`/`Max` i szerokości kontrolki,
  więc dwa okna o różnych zakresach dostawały różną liczbę kresek — to
  `tsAuto` w działaniu, nie niespójność ustawień. Licznik pod suwakiem jest
  dokładniejszy niż podziałka
- przed zmianą `TickStyle` nie występował w **żadnym** `.dfm`; wszystkie suwaki
  brały wartość domyślną `tsAuto`
- nowy `TFotoForm.DisableTrackBarTicks`, wołany z `AfterConstruction` obok
  `ReflowTrackBarRows`. Iteracja **rekurencyjna** (`DisableTrackBarTicksIn`),
  bo 7 z 92 suwaków leży głębiej niż bezpośrednie dziecko formy — pętla po
  `Control` ich nie widzi
- `TBrushSizeSlider` (suwak rozmiaru pędzla, `uCanvasTools.pas`) to osobny
  komponent `TCustomControl`, niewidoczny z formy, więc ustawia `tsNone` sam
  w konstruktorze

**Pasek fokusu na suwaku przy otwarciu okna** (`uTitleBar.pas`) —
`TFotoForm.DoShow` ustawia `ActiveControl` na `btnOK`, a gdy go nie ma, na
`btnClose`.
- powód: `TTrackBarStyleHook.Paint` kończy się `if Focused then
  Canvas.DrawFocusRect(...)` — to bezpośrednie wywołanie GDI, nie element
  motywu Windows, więc na ciemnych motywach dawało białą kropkowaną ramkę
- **świadomie nie wyłączamy obwódki:** `DrawFocusRect` nie przyjmuje koloru,
  motyw jej nie obejmuje, a `TTrackBar` nie ma właściwości sterującej tym
  rysunkiem. Zmieniamy więc domyślny wybór fokusu, nie sam rysunek
- obwódka nadal pojawia się, ale dopiero po świadomym wejściu `Tabem` na
  suwak; nawigacja klawiaturowa nietknięta
- zabezpieczenie `FindComponent(...) is TButton` — nie wywala się na oknach
  bez tej kontrolki ani o inny typ klasy
- pokrycie **73 z 76** formularzy. Pominięte celowo `frmToolsDlg` (3 suwaki) i
  `frmSelDlg` (1 suwak) — pływające panele roboczne (R), nie dialogi modalne.
  `frmLauncherDlg` i `frmMain` mają 0 suwaków, więc ich nie dotyczy

**Kolejność przycisków OK / Anuluj** (`frmResizeCropDlg`, `frmResizeDlg`,
`frmTileDlg`) — trzy okna miały odwróconą kolejność `[Anuluj] [OK]`
względem pozostałych 67 okien z parą `btnOK` / `btnCancel`. Zamienione
`Left` i `TabOrder`, pary wyrównane do wzorca
`AlignButtonsRight([btnOK, btnCancel], CtrlGap * 3)`.
- `.pas`: `AlignButtonsRight([btnCancel, btnOK], ...)` → `[btnOK, btnCancel]`
  w `frmResizeCropDlg.pas:122` i `frmResizeDlg.pas:139` — te dwa okna
  nadpisują `Left` w runtime przez `LayoutDialog`, więc poprawka samego
  `.dfm` byłaby zresetowana przy każdym otwarciu okna
- `.dfm`: `frmResizeCropDlg` 230↔321, `frmResizeDlg` 100↔191,
  `frmTileDlg` 150↔241. `Width = 85`, `Height = 25` i `Caption` bez zmian
- `frmTileDlg` poprawiony wyłącznie w `.dfm` — nie ma własnego kodu layoutu,
  pozycje przycisków pochodzą wprost z DFM
- `TabOrder` zamieniony tak, by tabulator szedł w kolejności wizualnej
  (najpierw OK, potem Anuluj), zgodnie z resztą okien
- stan po zmianie: 67 okien z parą w `.dfm` — wszystkie zgodne;
  `frmBenchmarkDlg` tworzy przyciski w kodzie i był zgodny od początku

**Globalne przeliczanie szerokości przycisków** (`uTitleBar.pas`,
`uI18n.pas`, `frmHistogramDlg`, `frmInterfaceDlg`, `frmKolorowanieDlg`,
`frmToolsDlg`, `frmTshirtDlg`) — nowa warstwa pomiaru szerokości z
treści, wspólna dla wszystkich okien, plus punkt zaczepienia `RefitButtons`
dla layoutu zależnego od czcionki i języka.
- `ButtonPad` = `2 * Canvas.TextWidth('W')` — margines poziomy liczony
  z fontu, wspólny dla `FitButton` i `FitButtonGroup`
- `FitButton(B, AMinWidth = 85)` = `Max(AMinWidth, TextWidth(Caption) +
  ButtonPad)`, `FitButtonGroup` wyrównuje grupę do najszerszego. Oba
  wołane po `TranslateForm`, więc uwzględniają długość tłumaczenia
- `RefitButtons` (`public`, `virtual`) przelicza parę `btnOK` / `btnCancel`
  we wszystkich oknach, gdzie para nosi te nazwy. Przycisk może **tylko
  urosnąć** (`Max(B.Width, potrzeba)`): nigdy nie mniejszy się i nie jest
  wyrównywany do najszerszego, więc 8 okien z celowo dobranym
  `Width = 80` zachowuje swoją szerokość, a `btnOK` nie skacze do 130 tam,
  gdzie jest wolna przerwa
- pozycja przesuwana wyłącznie przy realnym wyjściu poza prawą krawędź
  wspólnego rodzica (`Over := R - HostCtl.ClientWidth`) i tylko gdy para jest
  w prawej połowie kontenera — układ wycentrowany lub lewoszedny nietknięty.
  `Align <> alNone` → wyjście, bo VCL przelicza pozycję sam
- wyzwalacze: `DoShow`, nowy handler `CMParentFontChanged`, oraz
  `SetLanguage` / `ActiveFormChanged` w `uI18n.pas` — otwarcie okna, zmiana
  czcionki, zmiana języka. `uI18n.pas` dostał do `uses` `System.IOUtils`,
  `Winapi.Windows`, `uTitleBar`
- pięć okien nadpisuje `RefitButtons` własnym pomiarem (`btnAll`, `btnLum`,
  `btnClose`, `btnCanvasBG`, `btnPickColor`, `btnColorChoose`/`2`, grupa
  `btnInk0..5`) — wszystkie wołają `inherited`, więc para OK / Anuluj
  przeliczana jest również w nich
- pokrycie: 67 okien z parą `btnOK` / `btnCancel` w `.dfm`. `frmShortcutsDlg`
  ma tylko `btnOK`, `frmFileInfoDlg` tylko `btnClose` — bez zmian

**Okna „Zmień rozmiar" i „Przytnij" na layout liczony z treści**
(`frmResizeDlg.pas`, `frmResizeCropDlg.pas`, `frmResizeDlg.dfm`,
`frmResizeCropDlg.dfm`) — wymiary i pozycje liczone runtime, `.dfm`
zostaje wartością startową dla IDE.
- `FormCreate` woła `TranslateForm(Self)` **przed** pomiarem i dodaniem
  przetłumaczonych pozycji `rgCorner` — inaczej pomiar szedłby po angielsku.
  W `frmResizeCropDlg` usunięto ręczne liczenie szerokości `btnFullHD` przez
  `TBitmap`, zastąpiono `FitButton`
- nowa `LayoutDialog` w obu oknach: `StackBelow` łańcuchowo z `CtrlGap` /
  `RowGap` / `SectionGap` / `ButtonPad`, `FitButton`, `FitButtonGroup`,
  `AlignButtonsRight`, `FitToContent`, `FitHeight`
- `pnlAnchor.Top` i `pnlBottom.Top` liczone `StackBelow(..., SectionGap)`
  zamiast pozycji z `.dfm` — odpowiedź na zgłoszone ucinanie ogonka `p` przy
  12 pt; potwierdzenie wizualne po rebuildzie
- `LayoutDialog` wołana przed `ShowModal`, nie z `OnShow`, żeby
  `ShowResizeCropDlg` widział już poprawne rozmiary
- usunięto z `.dfm` `Align`, który nadpisywał pozycje liczone z treści:
  `alTop` na `pnlTop`, `alClient` na `pnlAnchor`, `alBottom` na `pnlBottom`
  oraz `alRight` na obu przyciskach `frmResizeCropDlg`. `ClientWidth` /
  `ClientHeight` w `.dfm` pozostają jako wartości startowe
- koszt: `frmResizeDlg` zwęża się z 420 do 290 px; `frmResizeCropDlg`
  zachowuje 420 px, ale etykiety `Width (px):` / `Height (px):` rosną
  z 83 / 79 do 105 px

**Layout okna „Jakość zapisu"** (`frmQualityDlg.pas`) — etykiety nachodziły na
suwaki przy większej czcionce, a wysokość okna była wpisana na sztywno.
- `TFotoForm.ReflowTrackBarRows` liczy suwaki tylko wśród **bezpośrednich**
  dzieci hosta (`uTitleBar.pas:459-475`). `TQualityDlg` nie nadpisuje
  `UseCustomTitleBar`, więc `ContentParent` = `Self`, a bezpośrednie dzieci to
  `gbJPEG` / `gbWebP` / `gbTIFF` / `btnOK` / `btnCancel` — `N = 0` i procedura
  wychodzi zanim policzy cokolwiek. Wszystkie trzy suwaki tego okna siedzą
  w `TGroupBox`, więc od lat nie było reflowu, `FitHeight` ani
  `AlignButtonsRight`
- `FormCreate` wywołuje nową `LayoutGroups`, która robi reflow **pojedynczo na
  każdą grupę** (każda ma płaski układ, więc algorytm helpera ma zastosowanie)
- wysokość każdej grupy liczona z realnego konturu jej ostatniego dziecka +
  `CtrlGap * 2` — zamiast wpisanych w `.dfm` `85` / `85` / `195` (`gbTIFF` miał
  26 px martwej przestrzeni przy 4 px w pozostałych grupach)
- `Top` grup i przycisków liczony **łańcuchowo**: `Poprzedni.Top +
  Poprzedni.Height + SectionGap`, akumulator startuje `Groups[0].Left`. Zero
  stałych `105` / `198`; przy innej czcionce i dłuższych tłumaczeniach wszystko
  wynika z treści
- `AlignButtonsRight([btnOK, btnCancel], CtrlGap * 3)` aktywuje prawe
  wyrównanie przycisków (DFM miał `Left = 192` / `284`, helper daje 190 / 283)
- `FitHeight(CtrlGap * 3)` zamyka wysokość okna. `ClientWidth` celowo
  **pozostaje** z `.dfm` — `FitToContent` liczy tylko bezpośrednie dzieci, więc
  nie widziałby szerokości etykiet w grupach i dałby błędne 376 px
- koszt: przy 9 pt okno urośnie z 437 do ok. 476 px, przy 12 pt do ok. 503 px.
  Wiersze dostają realne odstępy (`RowGap` = `TextHeight div 3`) zamiast
  obecnych 1 px, za to przestają zależeć od rozmiaru czcionki — jak w 48
  pozostałych `TFotoForm` z suwakiem
- blok radia w `gbTIFF` (`rbLZW` / `rbNone` / `rbJPEG`) przesuwany o brakujący
  odstęp: `Shift := Max(0, lblTIFFCompression.Top + lblTIFFCompression.Height +
  RowGap - rbLZW.Top)`. `lblTIFFCompression` ma `AutoSize`, więc przy 12 pt jego
  dolna krawędź dochodziła dokładnie do `Top = 34` pierwszego radia — 0 px luku.
  `ReflowTrackBarRows` tego nie naprawia, bo jego druga seria
  (`uTitleBar.pas:573-586`) przesuwa wyłącznie kontrolki z `Top > LastLabelOrigTop`
  (108 px), a radia leżą wyżej. Przesunięcie jest `Max(0, …)`, więc przy 8 pt
  wynosi 0 i nic nie rusza; dolną granicę grupy i tak wyznacza czytnik suwaka,
  więc `Height` grupy i `ClientHeight` pozostają bez zmian
- **audyt** (`tools/tmp/audit_trackbar_nested.ps1` →
  `audit_trackbar_nested.txt`): 51 `TFotoForm` ma `TTrackBar`, z czego **48**
  ma go bezpośrednim dzieckiem formy (reflow działa), a **3** zagnieżdżony —
  `frmQualityDlg` (3 suwaki), `frmTshirtDlg` (`tbMinArea`, `tbCellMult`) i
  `frmWaterRippleDlg` (`trkStrength`, `trkDensity`). Te dwa ostatnie mają ten
  sam defekt i **nie zostały ruszone**
- helpera **nie** zmieniano: `ReflowTrackBarRows` w `uTitleBar.pas:433-639`
  szuka „następnej kontrolki pod ostatnią etykietą" po to, by ją przesunąć —
  iteracja w głąb `TGroupBox` przesuwałaby zawartość grup zamiast samych grup.
  Układ płaski jest założeniem algorytmu

**Layout launchera** (`frmLauncherDlg.dfm`, `frmLauncherDlg.pas`) — podpisy grup
`Zoom` i `Edit` były „przyklejone" do opisywanej treści, a prawy margines
wewnątrz grup wychodził o połowę za mały.
- `TCustomGroupBox.AdjustClientRect` (`Vcl.StdCtrls.pas:2180-2187`) robi
  `Inc(Rect.Top, Canvas.TextHeight('0'))` — podpis zajmuje pas u góry client
  area, więc dzieci grupy startują **pod** podpisem, nie obok niego. Oba
  panele miały pierwszy rząd na `Top = 18` przy `TextHeight = 15`, czyli
  **3 px** odstępu; przy dopuszczalnych 12 pt (`TextHeight` ~20) podpis
  nachodził na przyciski. Teraz `Top = 26` (odstęp 11 px przy 9 pt, 6 px
  przy 12 pt)
- `AdjustClientRect` wykonuje też dwa `InflateRect(Rect, -1, -1)`
  (`Ctl3D` = True), czyli `ClientWidth = Width - 4`. `FitButtons` liczył
  `Width := 8 + btn.Width + 8`, więc przy `btn.Width = 144` client = 156, a
  treść zajmowała 8..152 — prawy margines wychodził **4 px zamiast 8**.
  Poprawione na `12 + btn.Width + 8` (4 px ramki + 8 px marginesu)
- rozstaw w pionie: `grpZoom.Height` 74 → 92, `grpEdit` 88 → 92, `grpEdit.Top`
  130 → 148 (odstęp między grupami 16 px), okno `ClientHeight` 230 → 252,
  `ClientWidth` 172 → 176 i `ToolBar.Width` 172 → 176. Odstęp wierszy 6 px
  (`btnZoomFit` 44 → 57, `btnRevert` 48 → 57) — wcześniej w `grpZoom`
  pierwszy i drugi ród stykały się co 1 px
- bramka `tools/gen_i18n.ps1` przechodzi na zmodyfikowanym `.dfm`, `Caption`
  grup nietknięte, `uI18n.pas` bez zmian

**Naprawa podmiany tłumaczeń w kontrolkach i tytułach okien** (`uI18n.pas`,
`frmLauncherDlg.pas`, `i18n/polish.tsv`) — napisy zostawały w języku
poprzednim po zmianie języka.
- `TranslateControlTree` porównywał nowe tłumaczenie z **zapamiętanym
  oryginałem EN**, a nie z **bieżącym** napisem kontrolki. Gdy tłumaczenie
  jest identyczne z kluczem EN, warunek `if N <> Texts.Caption` był fałszywy,
  `SetPropValue` nie był wołany i kontrolka trzymała napis z poprzedniego
  języka. Objaw: grupa `Zoom` w panelu Wyrzutnia pozostawała `Powiększenie`
  po przełączeniu na EN/DE/FR/IT/ES/PT
- audyt `tools/tmp/audit_i18n_eq_en.ps1`: **141 z 1047 rekordów** ma w którymś
  języku tłumaczenie = EN, więc były potencjalnie zablokowane (`Zoom`, `OK`,
  `Sepia`, `Lasso`, `Amiga`, `MagicWB`, `Timelapse`, `Glitch`, `Raster`…).
  Poprawiony sam warunek, nie treść katalogów
- `TranslateForm` podmieniał `Caption` formy **w miejscu**, bez cache — tytuł
  okna zostawał na stałe w pierwszym języku, w którym został przetłumaczony.
  Oryginał trzymany jest teraz w `gControlOriginals` (`TForm` → `TControl`,
  sprzątanie przez `TI18nNotifier` działa bez zmian)
- `frmLauncherDlg.FormCreate` woła `TranslateForm(Self)`. Panel powstaje
  dopiero przy otwarciu Wyrzutni, czyli **po** `SetLanguage` w
  `Fotografista.dpr`, więc wcześniej tłumaczył go dopiero `FormActiveChanged`
- literówka w polskim katalogu: `Otwórzplik obrazu` → `Otwórz plik obrazu`
  (`i18n/polish.tsv`), przegenerowane `tools/gen_i18n.ps1` — bramka i18n OK
  przed i po, w bloku `TextTable` zmieniła się **jedna** linia

**Dokumentacja VCL poza katalogiem tymczasowym** (`doc/help/`, `.gitignore`,
`ZRODLA_DOKUMENTACJI.md`) — dekompresja CHM-ów IDE (`hh.exe -decompile`,
42 153 pliki / 473 748 303 B) przeniesiona z `tools/tmp/chm/` do
`doc/help/topics/` + `doc/help/vcl/`. Ścieżka `tools/tmp/` sugerowała zasób
jednorazowy, a to jest **jedyna lokalna referencja API VCL** w projekcie —
`doc/` poza tym katalogiem nie zawiera ani jednego pliku `.htm`. Przeniesienie
to rename w obrębie woluminu `C:`: liczba plików i suma bajtów przed oraz po
identyczne, nic nie skopiowano ani nie utracono.
- potwierdzona proweniencja: oryginalne `topics.chm` (109 404 388 B) i
  `vcl.chm` (41 690 586 B) leżą w `Studio\37.0\Help\Doc\`; mtime wszystkich
  rozpakowanych plików = mtime odpowiedniego CHM-a co do sekundy
  (`topics` 2026-06-08 19:38, `vcl` 2026-04-25 01:18)
- poprawiony błędny licznik w notatce: 43 079 → **42 153** (10 866 + 31 287).
  To był błąd zapisu, nie brakujące pliki
- `ZRODLA_DOKUMENTACJI.md` podaje teraz lokalne ścieżki do obu CHM-ów oraz
  sposób odtworzenia **bez sieci**; docwiki zostaje jako fallback na wypadek
  zniknięcia instalacji IDE
- `doc/help/` dopisane do `.gitignore` (linia 33)
- **rozpakowane dwa kolejne CHM-y** z tej samej instalacji: `system.chm` →
  `doc/help/system/` (20 779 plików, referencja RTL — `Classes` 1 865,
  `SysUtils` 1 504, `System.Types` 520) oraz `codeexamples.chm` →
  `doc/help/codeexamples/` (1 756 plików). Stan `doc/help/` to teraz
  **64 688 plików / 669 544 870 B** w czterech katalogach
- **`hh.exe -decompile` przestał działać** na tej instalacji Windows
  (10.0.26100, build 26100): kończy się bez błędu, exit code pusty, tworzy
  0 plików — sprawdzone na najmniejszym CHM (`dinkumware.chm`, 859 KB) dwoma
  sposobami wywołania (PowerShell `&`, `cmd /c start /wait`). Notatka podawała
  tę zepsutą instrukcję jako jedyny sposób odtworzenia; zastąpiona przez
  `7z x <plik.chm> -o<katalog> -y` (7-Zip 26.03, `Type = Chm`). 7-Zip
  zachowuje znaczniki czasu z CHM, więc dowód proweniencji działa tak samo
- zapisany brak w dokumentacji: **`TSkSVGDOM` nie występuje w żadnym**
  z czterech CHM-ów (0 trafień). Dokumentacja Skia siedzi w `vcl.chm`
  (702 pliki `Vcl.Skia.*`), ale dotyczy starszej jednostki `Vcl.Skia`.
  Deklaracja, której projekt faktycznie używa, jest w
  `source\rtl\common\System.Skia.pas` — `TSkSVGDOM = class(TSkReferenceCounted,
  ISkSVGDOM)` w linii **3641** (jednostka 13 456 linii). **Ścieżka bywa myląca:**
  to `source\rtl\common\`, nie `source\vcl\`, gdzie leży starsza
  `Vcl.Skia.pas` (6 837 linii) będąca tylko konsumentem `TSkSVGDOM.Make`
  (linia 2072)

**Tłumaczenia** (`i18n/*.tsv`, `uI18n.pas`) — 67 poprawionych komórek w 8
katalogach, wynik audytu wartości (nie bramki kontraktowej):
- błędy treści: PL 642 „CMYK misregistration" → „Siła przesunięcia:",
  PL 497 „Amiga Gradient" → „Amiga gradient" (jak w EN), FR 428
  „Vignette" → „Miniature", klucz 731 „Smooth preview scaling" w 6 językach
  (FR/DE/IT/ES/PT/AF — wcześniej błędnie tłumaczone z „Performance
  measurement")
- brakujący wielokropek w 11 komórkach: 598 (FR/DE), 609 (CS/FR/DE/IT/ES/PT/AF),
  1022 (CS/AF) — wyrównanie z EN „Relief…", „Emergo…", „Stereogram…"
- hiszpański: 26 kluczy z utraconym znakiem (`Tamano`→`Tamaño`,
  `Anadir`→`Añadir`, `Pequeno`→`Pequeño`, `Diseno`→`Diseño`) oraz 471/593 —
  odwrócona interpunkcja `?Desea` → `¿Desea`
- usunięto 18 końcowych spacji (PL 7, CS 2, FR 1, IT 2, ES 3, PT 3) oraz
  zbędne dwukropki w PL 804/805 (EN „Color depth" / „Loading engine" —
  dwukropka w EN nie ma)

**Typografia francuska** (`i18n/french.tsv`, `uI18n.pas`) — 400 komórek
znormalizowanych wg reguł z dokumentu „Typografia francuska". EN **nie**
zostało zmienione: tekst angielski jest kluczem kontraktu `.dfm` / `T()`, więc
konwersja EN wymagałaby przebudowy kluczy i jest osobnym tematem.
- apostrofy: 127 komórek `'` (U+0027) → `’` (U+2019)
- wielokropek: 101 komórka `...` → `…` (U+2026). Francuski staje się przez to
  jedynym językiem z U+2026 — decyzja świadoma: dokument uzasadnia ją
  zgodnością z EN, a EN faktycznie ma 111× `...` i 0× `…`
- spacje nierozdzielające przed `:`: 184× `U+202F` → `U+00A0` (162 komórki
  wcześniej dostawały `U+202F` zamiast `U+0020`, 22 z `U+202F` zamiast `U+00A0`),
  oraz 5 wstawionych tam, gdzie spacji nie było wcale (1046, 1047, 1048, 1058,
  1063) — **korekta pierwszej wersji tej normalizacji**, patrz niżej
- spacje wąskie przed `?` / `!`: 9× `U+202F` (bez zmian)
- cudzysłowy: 5 komórek (801, 978, 979, 983, 984) — `U+202F` → `U+00A0`
  po `«` i przed `»`
- **KOREKTA — podziału znaków nie rozumiał pierwszy przebieg.** OQLF
  (Vitrine linguistique, organ rządowy Quebecu) rozróżnia dwie kategorie
  i przypisuje je różnym Unicode: `vitrinelinguistique.oqlf.gouv.qc.ca/24565`
  — *« L'espace insécable [...] est employé avant ou après certains signes de
  ponctuation, comme les chevrons, le deux-points et les guillemets »*
  oraz *« L'espace fine est une espace insécable réduite utilisée devant le point
  d'interrogation, le point d'exclamation et le point-virgule »*;
  tabela `/22039` — *« Deux-points : Une espace insécable »*. Czyli dwukropek,
  procent i guillemety to `U+00A0`, a `;` `!` `?` to `U+202F`. Pierwszy przebieg
  trzymał `: ; ? !` razem pod `U+202F`, co było nadgeneralizacją reguły
  `espace fine` na dwukropek. Ta rozbieżność nie była widoczna w katalogu,
  bo procent od początku używał `U+00A0` — teraz obie grupy są zgodne.
  Wariant kanadyjski (fr-CA / TERMIUM) dopuszcza brak spacji przed `;` `!` `?`;
  katalog jest europejski francuski, więc obowiązuje `U+202F`
- procent: 6 komórek (122–125, 630, 928) — spacja przed `%` → U+00A0.
  **Nie** ruszono 13 komórek ze specyfikatorami `printf` (`%s`, `%d`, `%.2f`)
- świadomie bez zmian: 758 i 765 (`U+00A0` przed em-dash — dokument francuski
  tego nie obejmuje)
- nietknięte: stosunek `1:1` w kluczu 121 — dwukropek cyfra:cyfra to nie
  interpunkcja
- **5 komórek (34–38)** — `100%`, `50%`, `25%`, `200%`, `400%` otrzymały
  U+00A0 przed `%`. Reguła **S4F** została przy okazji zaostrzona (wcześniej
  szukała wyłącznie spacji przed procentem, więc `100%` przechodziło) i sama
  znalazła te rozjazdy: były niespójne z kluczem 630 `Aperçu 100 %`
  poprawionym wcześniej. Świadomie nietknięte 606 `Échelle (%)` i 1025
  `Échelle du point [%]` — tam przed `%` nie stoi liczba, więc reguła ich
  nie dotyczy

**Audyt wartości** (`tools/audyt_i18n_nietlumaczone.ps1`)
- nowe sekcje S1 (tłumaczenie = angielskie źródło innego klucza), S2
  (wielokropek w tłumaczeniu, brak w EN) i kontrola spacji wiodących/końcowych
- S2 rozszerzone o znak `…` (U+2026) — dotąd widoczne były wyłącznie
  tłumaczenia zapisane trzema kropkami. Guardy formy: `1:1` nie jest
  dwukropkiem, a `%s` / `%d` / `%.2f` nie procentem
- skrypt nadal kończy `exit 0` dla **znaleziek wartości**, ale ułamek
  integralności TSV daje `exit 1` — uszkodzone kodowanie nie jest kwestią gustu
- **S4E** szuka teraz *braku* `U+00A0` przed `:`, **S4F** — *braku* `U+202F`
  przed `;` `?` `!` (wcześniej oba znaki szukały `U+202F` razem, co było błędem
  normatywnym — patrz *Typografia francuska*). Proporcja `1:1` wyłączona
  wyrażeniem cyfra:cyfra, bez wpisu w tabeli wyjątków
- przebudowa reguł wielokropka — dawne **S2R** i **S2X** usunięte wraz z
  notką „klasa udokumentowana, świadomie nietknięta". Zasada: pozycja menu,
  która otwiera okno, ma wielokropek; EN jest źródłem, więc to on rozstrzyga,
  które klucze go noszą, a tłumaczenie ma go powtórzyć:
  - **S2** — EN kończy wielokropkiem, tłumaczenie nie (było **71 pozycji**,
    po poprawce **0**)
  - **S3** — tłumaczenie kończy wielokropkiem, EN nie (było **22 pozycje**,
    po poprawce **0**: 478/479/766 w 7 językach, 732 tylko w czeskim)
- **S4** — typografia francuska jako **osobna reguła wyjątku**: U+2019,
  U+2026, U+00A0 w cudzysłowach i przed `:`, U+202F przed `;` `?` `!`, procent,
  spacje wokół `…`. Reguła twarda, daje **0 naruszeń** — detektor regresji
- francuski **nie** jest wyłączony z S2/S3 — ma te same braki wielokropka co
  pozostałe języki. Wyjątkiem jest wyłącznie S4 (forma i odstępy), bo francuska
  typografia jest inna
- **forma wielokropka nie jest osobnym regulatem** — wynika z konwencji języka,
  zmierzonej na katalogach: PL 106× `...`, FR 102× `…`, pozostałe 6 około 100×
  `...`. Dawniej istniał tu dopuszczony wyjątek dla 826/828, bo te dwa rekordy
  miały U+2026 w 6 językach, a `...` wszędzie indziej. To anomalia danych, nie
  reguła — znormalizowano te **12 komórek** do `...` i **usunięto wyjątek**.
  Polski i francuski już były zgodne (PL `...`, FR `…`) i nie były ruszane
- **22 usunięte wielokropki** (`i18n/czech|french|german|italian|spanish|portuguese|afrikaans.tsv`) —
  tłumaczenia miały wielokropek tam, gdzie angielskie źródło go nie ma, więc
  pozycja menu nie otwiera okna. Dotyczy 4 ID:
  - **766** `Online documentation` — 7 języków (fr `…`, reszta `...`). Zakładka
    Pomoc: `Online documentation`, `Performance measurement`, `Launcher`,
    `Keyboard shortcuts`, `About` — żadna nie otwiera okna ustawień, więc
    wielokropka nie ma. Polski był jedynym poprawnym katalogiem
  - **732** `Performance measurement` — tylko czech
  - **478/479** `HAM6`/`HAM8 - … + Hold-Modify` — po 7 języków. Sekcja efektów,
    `mnuHAM6Click`/`mnuHAM8Click` stosują efekt, nie otwierają okna
  - `Hold-Modify` / `Hou-Wysig` to nazwa trybu, zawiera kropkę, ale nie jest
    wielokropkiem — nietknięta
  - polski i angielski **w ogóle nietknięte** (potwierdzone haszami)
  - Wynik etapu 1: **S3 22 → 0**, S2 bez zmian (71)
- **71 dopisanych wielokropków** (`i18n/*.tsv`, 8 katalogów) — etap 2, po
  zatwierdzeniu listy. Lista wyprowadzona **z danych** tą samą regułą co
  walidator (EN ma wielokropek, tłumaczenie nie), a nie z listy wpisanej na
  sztywno. Rozkład: pl 5, cs 9, fr 9, de 9, it 10, es 10, pt 10, af 9.
  Dotyczy 14 ID: 19, 55, 76, 80, 209, 570, 572, 584, 598, 684, 717, 821,
  1022, 1023 — to pozycje menu i okna otwierające okno ustawień
  - forma wg konwencji języka: PL `...`, FR `…` (U+2026), pozostałe 6 `...`
  - wyłącznie interpunkcja na końcu wartości — żadnej zmiany treści
- **Stan audytu po obu etapach: S1 0, S2 0, S3 0, S4 0**, spacje 0,
  bramka kontraktowa `exit 0`. Nie pozostało ani jednego wpisu w `$knownS2`
  ani `$knownS3` — obie tabele są puste
- 9 francuskich pozycji przeniesionych do `$known` w sekcji stem — `Vignette`,
  `Duotone`, `Interface`, `Timelapse`, `Tilt-shift (miniature)`, `ZX Spectrum`,
  `NES (Nestopia)`, `Game Boy — DMG / Pocket`, `C64 — Pepto / Colodore`.
  Francuskie słowa brzmiące identycznie jak angielskie, ta sama klasa co
  `Relief` i `Glitch`. Sekcja stem: 9 → 0 pozycji do rozważenia
- wyjątki z uzasadnieniem: 497 (wspólne słowo „gradient"), 609 (nazwa własna
  efektu), 294 PL/DE (sporny termin Halftone = Raster)

**Generator katalogów** (`tools/gen_i18n.ps1`)
- odczyt TSV zmieniony z gołego `Get-Content` na
  `[System.IO.File]::ReadAllLines($path, [System.Text.Encoding]::UTF8)`.
  PowerShell 5.1 czytał pliki jako ANSI, więc generator działał wyłącznie
  dzięki obecności BOM — jego utrata cicho zniszczyłaby diakrytyki PL/FR/DE/CS
  oraz znaki spoza ASCII (`…`, `’`, `U+202F`). Wynik bez zmian — po
  regeneracji `uI18n.pas` identyczny bajt w bajt

### Added

**Makra** (`uMacros.pas`, `fMain.pas`, 17 okien efektów)
- 18 nowych kodów w `cMacroLabels` (indeksy 43–60): STEREOGRAM, CHARCOAL,
  QUANTIZE, BOKEH, ENGRAVING, CROSSHATCH, HALFTONE, STIPPLE, DICE, RASTRCMYK,
  COLORIZE, SCREENPRINT, MAKIETA, LINOCUT, AGONY, AMIGAGRADIENT, AMIGABG,
  AMIGABGS
- rejestracja i odtwarzanie w 17 oknach: frmAgonyDlg, frmAmigaBGDlg,
  frmAmigaBGSDlg, frmAmigaGradientDlg, frmBokehDlg, frmCharcoalDlg,
  frmCrosshatchDlg, frmDiceDlg, frmEngravingDlg, frmHalftoneDlg,
  frmKolorowanieDlg, frmLinocutDlg, frmMakietaDlg, frmQuantizeDlg,
  frmRastrCmykDlg, frmScreenPrintDlg, frmStippleDlg

**Panel Zaznaczenia** (`frmSelDlg.dfm`, `frmSelDlg.pas`, `fMain.dfm/.pas`)
- pozycja menu Zaznaczanie przeniesiona na górę menu Narzędzia
- tytuł okna i etykiety przeniesione do i18n (1101 „Selection…", 1102
  „Selection", 1103 „Mask")
- `frmMain.DebouncedWandFromSeed` — tolerancja różdżki przestaje odświeżać
  podgląd na każdy tick suwaka
- `SelDlgInst.SyncStatus` wywoływane po `LoadImage`, `CloseImage` i
  `SetRetouchTolerance` — panel przestaje pokazywać nieaktualny stan
- naprawiony `.dfm` osadzony pod klasą `TSelDlg`

**Publikowanie** (`tools/build_dist.cmd`, `tools/build_msix.cmd`,
`Fotografista.dproj`, `AboutBoxUnit.pas`)
- skrypty `build_dist` i `build_msix` dla MSIX 1.1.0.0
- domyślna konfiguracja `Release` w projekcie
- „O programie" — `RealAppVersion = '1.1'`

**Bramka i18n** (`tools/audit_i18n.ps1`, `tools/gen_i18n.ps1`)
- nowy skrypt `audit_i18n.ps1` sprawdza, czy każdy napis w `Caption`/`Text`/
  `Hint` (`.dfm`), każdy literał `T('...')` (`.pas`) i każdy prefiks
  `T('...' + ...)` ma klucz EN w `english.tsv` — porównanie znak po znaku,
  z rozwikłaniem konkatenacji `'tekst' + #8212 + 'tekst'`
- sprawdza też zgodność wygenerowanego `uI18n.pas` z TSV (po tekstach EN)
- `gen_i18n.ps1` uruchamia bramkę przed zapisem (blokada przed pominięciem
  błędu) i po zapisie (potwierdzenie zgodności tabeli); przy błędzie kończy
  się kodem 1 i nie zapisuje `uI18n.pas`
- celowo nietłumaczone wartości (etykiety dysków, nazwy formatów, definicje
  tuszy, separatory) pomijane wzorcami; wyjątki wymagają jawnego wpisu
  w allowliście skryptu wraz z uzasadnieniem
- błędy `T()` przy braku klucza są ciche (zwracają angielski literał), więc
  bramka zamienia rozbieżność katalog ↔ UI w błąd kompilacji skryptu

**Panel Retusz — zamiana koloru** (`frmToolsDlg.dfm`, `frmToolsDlg.pas`,
`fMain.pas`)
- checkbox **Zachowaj modelunek cieni** (`chkRetainShading`), domyślnie
  włączony — jasność oryginału zostaje zachowana, a konwersja HSL zmienia
  tylko barwę i nasycenie
- klucz i18n 1113 „Retain shading" w 9 językach

### Changed

**Pędzel zamiany koloru** (`fMain.pas`, `bmColorReplace`) — powtarzalne
malowanie zamiast kumulowania farby
- bezwzględne przypisanie koloru (`P[X] := Mix`) zamiast mieszania oryginału z
  nowym — powtórne przejście daje ten sam piksel
- jasność liczona z bieżącego piksela, nie z `Pb`, więc powtórne przejścia nie
  ciemnią obrazu
- maska `pf8bit` `FStrokeReplace` blokuje ponowne trafienie piksela w obrębie
  jednego pociągnięcia; brak stanu między pociągnięciami i brak wpływu na
  historię
- **siła skaluje promień malowanego dysku** (0 = nic, 100 = pełny pędzel), a pas
  kolorów wybiera **wyłącznie tolerancja** — wcześniej przy sile 100 pas
  rozszerzał się do 255, więc suwak tolerancji był martwy w konfiguracji
  domyślnej
- `TfrmMain.RetouchEffectiveRadius` — jeden promień dla malowania, kroku stempli
  i pierścienia kursora; krok stempla równy promieniowi, więc ślad nie
  rozpada się na kropki przy małej sile
- `TBrushTool.MouseUp` oznaczone `virtual`, aby `TRetouchBrushTool` zwalniał
  maskę po zakończeniu pociągnięcia

**Panel Retusz** (`frmToolsDlg.dfm`, `frmToolsDlg.pas`)
- usunięta etykieta „Tool" nad selektorem rodziny — combo przesunięte do lewej
  krawędzi kolumny
- ujednolicone nazwy pędzli: „Paint brush", „Clone brush",
  „Color replacement brush"; etykiety kolorów „Color to replace" i
  „Replacement color"

**Menu** (`fMain.dfm`)
- przywrócona pozycja „Retouch…" w menu Narzędzia

**Tłumaczenia** (`i18n/*.tsv`, `uI18n.pas`, `frmAmigaBGDlg.dfm`,
`frmAmigaBGSDlg.dfm`, `frmRisoV3Dlg.dfm`)
- klucze 1101–1103 (panel Zaznaczenia), 1104–1108 („Batch processing",
  „Distort", „Load preset", „Save preset", „Fill color") oraz 1113
  („Retain shading") w 9 językach
- klucze 1114–1117 — podpowiedzi pozycji maski ochronnej w `fMain.dfm`
  („Protect the selected area from effects", „Remove protection from the
  selected area", „Shows protected areas with diagonal red overlay",
  „Remove all protected areas") w 9 językach
- poprawione 3 podpisy okien, które nie pasowały do istniejących kluczy EN
  przez wielkość liter, więc nigdy się nie tłumaczyły: `Amiga background`,
  `Amiga background (stretched, MagicWB)`, `Risograph v3`
- ujednolicona pisownia oznaczenia wersji Risographa — małe `v`, zgodnie
  z `Risograph v1...` i `Risograph v2...` w menu (21 wartości w 9 językach):
  - klucz 709 (pozycja menu, `fMain.dfm:612`) — EN `Risograph V3...` →
    `Risograph v3...`; towarzyszące mu 7 języków z wielkim `V` → małe `v`,
    polski `Risografia V3` → `Risografia v3...` (bez trzech kropek)
  - klucz 959 (tytuł `frmRisoV3Dlg.dfm`) — wielkie `V3` → małe `v3`
    we wszystkich 8 tłumaczeniach
  - klucze 708 i 937 — polski `Risografia V2` → `Risografia v2...` (klucz
    menu, bez kropek) i `Risografia v2` (tytuł okna)
  - klucz 936 (tytuł okna Risographa V1 ustawiany w `frmRisoDlg.pas:55`) —
    polski `Risografia V1` → `Risografia v1`; jedyny pozostały wielki `V`
    w katalogu
- uzupełnione brakujące tłumaczenia pozycji menu Risographa V3 (klucz 709),
  która jako jedyna z całej serii `v1`/`v2`/`v3` została w 6 językach
  w angielskim, mimo że bracia przetłumaczono: czech `Risograf v3...`,
  francuski `Risographie v3...`, niemiecki `Risografie v3...`,
  włoski `Risografia v3...`, hiszpański `Risografía v3...`,
  afrykański `Risografie v3...`
- ujednolicony czeski wariant określenia: klucz 959 `Risografie v3` →
  `Risograf v3`, bo czeskie 708/709/936/937 używają formy `Risograf`

**Repozytorium i narzędzia** (`.gitattributes`, `.gitignore`, `tools/`)
- `.gitattributes` — cel „świeży clone = dokładnie ten working tree":
  `* text=auto`, pliki binarne `-text`, `eol=crlf` dla Delphi/IDE i danych,
  `eol=lf` dla skryptów i dokumentacji, listy wyjątków dla plików o EOL
  przeciwnym do grupy oraz binarne DFM (TPF0)
- `.gitignore` — `tools/tmp/`, `tools/audyt_missing_keys.txt`
- `tools/audyt_i18n_nietlumaczone.ps1` — raport (nie bramka, zawsze kod 0)
  wartości pozostawionych w języku angielskim. Grupuje klucze po „stemie"
  (bez numeru wersji) i zgłasza te, które mają brata przetłumaczonego, a same
  zostały po angielsku — to wyłapało nieprzetłumaczoną pozycję menu
  Risographa V3. Uzasadnione wyjątki (`Glitch`, `Relief`, `Stereogram`,
  `WB 256`) są na liście z komentarzem; cokolwiek poza nią trafia do sekcji
  „NOWE, DO ROZWAŻENIA"
- `ZRODLA_DOKUMENTACJI.md` — skąd odtwarzać materiały RTL/VCL i skrypty
- rekonstrukcja `.git` z kopii oraz skrypt pakujący na pendrive
  (`spakuj_git_na_pendraj`)

### Removed

**Martwy kod** (`frmSelDlg.pas`, `uSelection.pas`, `frmWBDlg.pas`)
- `TSelDlg.SyncFromMain`, `TSelDlg.WindowTimer`, nieużywany `RowTop` w
  layoucie, zmienna `Y2` w pętli rysowania
- `frmWBDlg` — martwe `SrcW` i `SrcH`

---

## [08-09.2026] — wersja sklepowa

Nowe narzędzia korekcyjne, maska ochronna i próbnik w balansie bieli. Wersja
Delphi — przebudowa aplikacji, niezależna od wcześniejszej wersji Hollywood.

### Added

**Usuwanie tła**
- Usuwanie tła — wybór narożnika startowego i suwak tolerancji (`frmUsunTloDlg.pas`)

**Gumka**
- Gumka z trybami **Wymaż / Przywróć** — odwracalne w ramach jednego obrazu,
  operacja na masce alfa (piksele RGB nietknięte) (`TEraserTool`, `fMain.pas`)

**Nowy system zaznaczeń**
- Prostokąt, elipsa, lasso, różdżka z tolerancją (`uSelection.pas`,
  `THitShape = (hsRect, hsEllipse, hsLasso, hsWand)`)
- Podgląd zaznaczenia jako obrys (marching ants) albo maska (quick mask)
- Różdżka i lasso działają na masce bitowej, nie tylko prostokącie

**Panel retuszu — pędzle** (`frmToolsDlg.pas`, jeden zestaw z przełącznikiem trybów)
- Pędzel malowania — kumulujące krycie farbą (tryb spray)
- Pędzel klonujący — Alt+klik = próbka, malowanie kopią pikseli źródła
- Pędzel jasności — rozjaśnianie / przyciemnianie (dodge/burn), kumulatywny,
  skok jednego stempla ograniczony (`cRetouchMaxStep`), domyślna siła 10
- Pędzel ostrości — wyostrzanie / rozmywanie (`uConvolution`)
- Pędzel zamiany koloru — dwa kolory, dwa tryby: malowanie z próbki (LPM) i
  próbkowanie (PPM)
- Zalewanie, próbnik koloru, pędzel maski ochronnej
- Gumka (patrz wyżej) jako pierwsza pozycja zestawu
- Siła zapamiętywana osobno dla każdej rodziny pędzla

**Maska ochronna** (`fMain.dfm`, grupa menu „Protection mask")
- Ochrona zaznaczenia — zabezpiecza obszar przed efektami
- Cofnięcie ochrony z zaznaczenia
- Podgląd maski — czerwona kreskowana nakładka na chronionych obszarach
- Wyczyszczenie maski

### Changed

**Balans bieli** (`frmWBDlg.pas`)
- Próbnik — klik w punkt uznawany za biel, próbka uśredniona z otoczenia 5×5 px
  pobierana z oryginału w skali 1:1 (nie z pomniejszonego podglądu)
- Lupa 1:1 pod kursorem (120×120 px z krzyżem)
- Automatyczne tłumienie korekcji — kanały dochodzą do 80% drogi do
  neutralnego odcienia zamiast pełnego wyrównania, wartości suwaków
  wyliczane logarytmicznie

---

## Uwagi

- Rejestr commitów: `git log` w katalogu `Delphi/`.
- Plan rozwoju: `ROADMAP.md`.

