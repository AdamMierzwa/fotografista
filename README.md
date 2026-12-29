# Fotografista

Professional graphics editor · 100% native VCL / Object Pascal

A desktop image editor written entirely in Object Pascal, with direct access to
the rendering pipeline and no web-framework overhead. The current version
number and the list of changes are in [`CHANGELOG.md`](CHANGELOG.md).

![Fotografista](screenshot.png)

---

## Requirements

| | |
|---|---|
| IDE | Embarcadero RAD Studio **13** (Delphi 13) |
| Framework | VCL |
| Platform | Win64 (Win32 also builds, for Windows 7) |
| Runtime | `Fotografista.exe`, `sk4d.dll` (Skia, shipped with RAD Studio) and `lcms2.dll` (Little CMS 2.20) in the same folder |

Building requires no extra downloads. Graphics32 is included in this
repository and is already on the project's unit search path. Skia (`System.Skia`
and `sk4d.dll`) comes with RAD Studio. `lcms2.dll` is loaded at run time, so
the program compiles without it; colour profile conversion needs it next to
the executable.

---

## Building

1. Clone or download this repository.
2. Open `Fotografista.dproj` in RAD Studio.
3. Select the **Win64** platform.
4. Build and run (`F9`).

The project uses only relative paths, so it builds correctly wherever the
repository is placed. The unit search path already contains
`.\Lib\Graphics32\Source`, which is the only path the project adds to the IDE
defaults. Do not remove it.

> **Note:** `Fotografista.dproj` carries `<ProjectVersion>20.3</ProjectVersion>`
> from an older IDE generation. This is stale metadata; the project builds and
> runs on RAD Studio 13. It is left untouched to avoid unrelated churn.

---

## Usage

1. **Open an image** — `File › Open...` (`Ctrl+O`), or drop a file onto the
   window. `PgDn` and `PgUp` open the next and previous photo in the same
   folder.
2. **Edit** — tones, colours, sharpness and size are under **Adjust**, blemish
   and object removal and the brushes under **Retouch**, looks and effects
   under **Photography**, **Effects** and **Print**. The `W` Launcher and `R`
   Retouch panels keep the most used commands and brushes at hand.
3. **Select and crop** — open the selection panel with `Z`, draw a rectangle,
   ellipse or lasso, or pick an area with the magic wand or the smart lasso,
   then press `C` to crop to it. Effects work only inside the selection.
4. **Save or export** — `File › Save as...` (`Ctrl+S`) writes PNG, JPEG, BMP,
   GIF, TIFF, WebP or black-and-white SVG. **Export PDF**, **CMYK export for
   print**, **Export comparison** and **Timelapse** produce the other outputs
   described under Capabilities.

---

## What is in here

```text
Fotografista.dpr / .dproj   project entry point and configuration
*.pas, *.dfm                application units and forms (excluding Lib/)
uI18n.pas                   generated translation unit (do not edit by hand)
i18n/                       translation catalogues, one .tsv file per language
instrukcja/                 user guide in 9 languages (HTML and PDF)
wyglady/                    built-in colour looks (LUT)
Styles/                     Embarcadero VCL theme files (.vsf), loaded at runtime
Lib/Graphics32/             Graphics32 library
tools/                      translation, QA and build scripts
vendor/                     pinned dependency versions
CHANGELOG.md                change history
```

### Capabilities

Every command below is in the menus of the running program.

Three panels stay on top of the main window: the **Launcher** (`W`) with the
most used commands, the **Retouch** panel (`R`) with the brushes, and the
**Selection** panel (`Z`) with the selection tools and the protection mask.

**File** — open, next and previous photo in the folder, save as, export PDF
(the photo on an A4 page with the smallest possible margins), CMYK export for
print (TIFF or JPEG with the chosen print profile), export comparison (the
original next to the result, as a PNG), set as wallpaper, image info.

**Edit** — undo, redo, repeat the last effect, copy, paste, revert to
original, history list, clear history.

**View** — zoom from 5% to 1600%, fit to window, full screen, show selection,
show protection mask, smooth preview scaling, pixel grid, and print preview:
the colours as they come out with a chosen print profile, optionally with
out-of-gamut colours marked.

**Adjust** — rotate and mirror (also by any angle), perspective correction,
histogram, automatic correction, brightness, contrast, gamma, levels, curves,
shadows and highlights, Emergo, haze removal, photo enhancement, white
balance, HSB balance, Vivid, selective colour, colour balance, assign colour
profile, noise reduction, sharpen, clarity, chromatic aberration correction,
resize, fit to size with crop, change DPI.

**Retouch** — blemish removal (spots, scratches and cracks), object removal
with the background filled in (also just the date stamped by a camera), shadow
removal and finger over the lens (both experimental), red eye removal,
restoring the colours of faded old prints, background removal, eraser; brushes
for cloning, painting, brightness, focus, saturation, colour temperature and
colour replacement; the effect brush, which paints the last effect in or wipes
it off; bucket and protection mask.

**Photography** — greyscale (also with colour filters), keep one colour,
colourise, duotone, tritone, quad-tone, sepia, cyanotype, salt print,
Autochrome, solarise, incorrect development, negative, Orton, looks from LUT
files (ten built in, or your own `.cube`), colours from another photo, film
grain, vignette, spotlight, glow, graduated filter, star filter, blur, radial
blur, motion blur, fake bokeh, tilt-shift.

**Effects** — oil paint, charcoal, comic, mosaic with grout, image from
letters, outline, edge detection, emboss, relief, black & white, threshold,
posterise, pixelate, false-colour infrared, night vision, thermal, X-Ray,
wind, glitch, and Effect Blend, which mixes two chosen effects. Relief is
carved in plaster, marble, stone, sandstone, bronze, silver, old silver or
gold.

- *Distortions* — barrel, arc, swirl, water ripple, polar distortion, fisheye.
- *Amiga* — Workbench 1.x (OCS) and 2.x/3.x palettes, OCS 32, EHB 64, AGA 256,
  Workbench 256 and MagicWB palettes, HAM6 and HAM8, Copper, a gradient in the
  style of Agony, and Amiga backgrounds.
- *Other retro computers* — C64 (Pepto / Colodore), ZX Spectrum, Game Boy
  (DMG / Pocket), NES (Nestopia), Macintosh (black and white, 16 or 256
  colours).

The Amiga palettes, HAM and the other retro computers can also draw the photo
at the screen resolution of the original machine.

**Print** — dot, line and cross rasters, raster CMYK, Poisson raster, pattern
rasters (engraving, crosshatch, halftone, stipple, dice), linocut, mimeograph,
screen print, multicolour screen print (CMYK sets or any two of 18 inks), ink
palette, risograph (also with separation into inks for real printing), CMYK
misregistration, T-Shirt Design.

**Tools** — selection (rectangle, ellipse, lasso, magic wand, smart lasso),
select by colour or tones, selection size, crop to selection, frame and
passe-partout, photo print (like a print from an old family album, with a
white border and a straight or deckled edge), EXIF data frame, watermark,
timelapse, tiling, image from dice, stereogram, compare two images, hidden
message, recovery from damaged files.

**Macro** — record effects and play them back, batch processing of a whole
folder (also format conversion and renaming), eight built-in macros, and
sharing macros as `.fmacro` files.

**Settings** — language, export quality, interface (theme, font size 8–12 pt,
recent files, window position, brush cursor, embedded colour profiles) and
performance (undo steps, downscaling on opening, graphics card use).

**Help** — quick guide, keyboard shortcuts, panels, performance measurement,
program website, about.

Keyboard shortcuts:

| Keys | Command | Keys | Command |
|---|---|---|---|
| `Ctrl+O` | Open | `Ctrl+P` / `Ctrl+M` | Zoom in / out |
| `Ctrl+S` | Save as | `Ctrl+0` | Fit to window |
| `Ctrl+W` | Close | `Ctrl+1` | 100% |
| `Ctrl+Q` | Quit | `PgDn` / `PgUp` | Next / previous photo |
| `Ctrl+Z` / `Ctrl+Y` | Undo / redo | `Space` + left button, or middle button | Move the image |
| `Ctrl+F` | Repeat the last effect | `I` (hold) | Colour under the cursor |
| `Ctrl+C` / `Ctrl+V` | Copy / paste | `P` (hold) | Previous state |
| `W` | Launcher | `A` / `S` (hold) | Add to / subtract from selection |
| `R` | Retouch panel | `Ctrl+Shift+I` | Invert selection |
| `Z` | Selection panel | `Ctrl+Shift+R` | Selection size |
| `C` | Crop to selection | `Del` | Erase selection |

### Formats

| | |
|---|---|
| Read and write | PNG, JPEG, BMP, GIF, TIFF, WebP |
| Read, with a codec from the Microsoft Store | HEIC, HEIF, AVIF, JPEG XL (Windows 11 24H2 or later), camera RAW (DNG, CR2, CR3, NEF, ARW, ORF, RW2, RAF, PEF) |
| Read only | TGA, PCX, Kodak Photo CD (up to 3072 × 2048), SVG, Macintosh PICT and MacPaint, Amiga IFF ILBM, ZX Spectrum, Commodore 64 (Koala Painter), Atari ST (DEGAS, NEOchrome) |
| Write only | SVG for black-and-white images, PDF, CMYK TIFF and JPEG |

Timelapse writes an MP4 video using H.264 (it falls back to WMV3 in a `.wmv`
file only if the system has no H.264 encoder).

Colour profiles: with embedded colour profiles switched on (the default),
files with an RGB, CMYK or greyscale ICC profile are converted to sRGB on
opening and saved as sRGB. With them switched off, the file keeps its original
RGB profile. CMYK export embeds the chosen print profile.

Photo information: the date, camera, lens, exposure settings, GPS location,
title, keywords and copyright of the source file are kept on saving, as far as
the target format allows. This can be switched off, and the location can be
removed on its own.

Limitations: images are edited and saved with 8 bits per channel, so files
with more are reduced when opened. An animated GIF opens as its first frame
only, and saving writes a single frame. Transparency is kept in PNG, WebP and
TIFF (except JPEG-compressed TIFF), and in GIF without partial transparency;
JPEG and BMP get a white background in erased areas.

### Interface

There are 38 themes to choose from. Most of them are Embarcadero VCL styles
loaded at startup from the `Styles` folder; if the folder is missing, the
application still runs with fewer themes. The interface is available in
9 languages: Afrikaans, Czech, English, French, German, Italian, Polish,
Portuguese and Spanish.

### Translations

`i18n/*.tsv` are the sources. `tools/gen_i18n.py` (Python 3) regenerates
`uI18n.pas` from them. `uI18n.pas` is generated output and should not be edited
directly.

---

## Third-party components

| Component | License |
|---|---|
| Graphics32 3.0 | MPL 1.1 (dual MPL 1.1 / LGPL 2.1; MPL chosen) |
| fpdf | MIT |
| Skia4Delphi 7.1.0 (shipped with RAD Studio) | MIT |
| Skia (`sk4d.dll`, shipped with RAD Studio) | BSD 3-Clause |
| Little CMS 2.20 (`lcms2.dll`) | MIT |

Full details, including the third-party code bundled *inside* Graphics32, are
in [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md). Pinned dependency
versions are in [`vendor/VERSIONS.md`](vendor/VERSIONS.md).

---

## License

**This is not an open-source project.** No open-source license applies.

The Fotografista code is proprietary and source-available: you may read it and
build it locally for personal evaluation. You may not copy, modify,
redistribute, publish, sublicense, sell, or fork it. See [`LICENSE`](LICENSE).

The bundled third-party components are excluded from that license and remain
governed by their own terms.

---

## Change history

See [`CHANGELOG.md`](CHANGELOG.md).

## Technikalia

Fotografista to edytor graficzny napisany w całości w Object Pascal (Delphi 13)
przy użyciu VCL.

### Architektura

- **Obraz:** 24-bitowe bitmapy VCL, przezroczystość w osobnej masce.
- **Biblioteki:** Graphics32 3.0 (bez zmian względem wersji źródłowej), Skia
  z RAD Studio (m.in. WebP i SVG), Little CMS 2.20 i moduł kolorów Windows
  (profile ICC), GDI+ i WIC (odczyt i zapis plików).
- **Obsługa obrazów:** odczyt i zapis PNG, JPEG, BMP, GIF, TIFF i WebP; odczyt
  RAW, HEIC, AVIF i JPEG XL przez kodeki systemu Windows, a także SVG, TGA,
  PCX, Photo CD, PICT i formatów retro; zapis czarno-białego SVG.
- **Podwójne buforowanie:** obraz rysowany najpierw w pamięci, potem na
  ekran, bez migotania.

### Cechy techniczne

- Zaznaczenie: prostokąt, elipsa, lasso, różdżka, lasso magnetyczne, wybór
  według koloru lub tonów; maska ochronna.
- Korekcja kolorów: m.in. krzywe, poziomy, cienie i światła, balans bieli,
  balans kolorów, pliki LUT.
- Efekty z podglądem na żywo, w tym na samym zaznaczeniu.
- Retusz: usuwanie skaz, obiektów, daty i cienia, odnawianie starych odbitek,
  pędzel efektu, klonowanie i pozostałe pędzle.
- Odzyskiwanie obrazów z uszkodzonych plików.
- Makra i przetwarzanie wsadowe całych folderów.
- Timelapse: eksport do MP4 (H.264, awaryjnie WMV3).
- Eksport do PDF i CMYK, porównanie przed/po, podgląd wydruku.

Projekt jest w pełni natywny — nie korzysta z Electron ani WebView, dzięki
czemu zużywa mało zasobów i szybko reaguje.
