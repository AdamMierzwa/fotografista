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
2. **Edit** — colour and geometry live under **Adjust**, effects under
   **Effects** and **Print**. The `W` Launcher and `R` Retouch panels give
   quick access to zoom, undo and the painting, cloning, brightness, focus and
   masking brushes.
3. **Select and crop** — open the **Selection** panel from **Tools**, drag a
   rectangular, elliptical, lasso or magic-wand selection on the canvas, then
   crop to it with `Ctrl+X`. Most effects can be applied to the selection only.
4. **Save or export** — `File › Save as...` (`Ctrl+S`) writes PNG, JPEG, BMP,
   GIF, TIFF or WebP; **Export PDF**, **Export comparison** and **Timelapse**
   produce the additional outputs described under Capabilities.

---

## What is in here

```text
Fotografista.dpr / .dproj   project entry point and configuration
*.pas, *.dfm                application units and forms (excluding Lib/)
uI18n.pas                   generated translation unit (do not edit by hand)
i18n/                       translation catalogues, one .tsv file per language
Styles/                     Embarcadero VCL theme files (.vsf), loaded at runtime
Lib/Graphics32/             Graphics32 library
tools/                      translation, QA and build scripts
vendor/                     pinned dependency versions
CHANGELOG.md                change history
```

### Capabilities

Every entry below is a menu command in the running program.

Three commands open non-modal panels that stay on top of the main window:
**Launcher** (`W`) and **Retouch** (`R`) toggle open and closed when invoked
again, while **Selection** opens its panel (or raises it if already open). The
Launcher holds quick toolbar, zoom and edit buttons; the Retouch panel holds
the painting, cloning, retouching and masking brushes; the Selection panel
holds the selection tools and the protection mask.

**File** — open, next and previous photo in the folder, save as, export PDF
(the image is scaled to fill an A4 page as far as it can, ignoring DPI —
useful when the system or printer adds unwanted margins), export comparison
(the original image next to the current one, separated by a divider line and
saved as a PNG), image info, recent files, close, quit.

**Edit** — undo, redo, copy, paste, revert to original, clear history.

**View** — zoom in, zoom out, fit to window, fixed steps 25%, 50%, 100%, 200%,
400%, smooth preview scaling, and print preview: the on-screen colours are
converted through a chosen printing profile (the CMYK profiles installed with
Windows, such as FOGRA39 or SWOP, or an `.icc`/`.icm` file), optionally with
out-of-gamut colours highlighted in grey. The image and the file are not
changed.

**Adjust** — mirror horizontally and vertically, rotate left, right and by
180°, straighten scan, perspective correction, histogram, contrast,
brightness, gamma, levels, white balance, HSB balance, sharpen, Vivid, photo
enhancement, Emergo, resize, fit to size with crop.

**Effects › Photographic processes** — colourise, duotone, tritone, quad-tone
(with saveable presets), sepia, cyanotype, salt print, X-Ray, false-colour
infrared, night vision, thermal, incorrect development (C-41/E-6), Orton, film
grain, solarize, greyscale, negative.

**Effects › Artistic** — black & white, threshold, oil paint, charcoal, comic,
outline, edge detection, blur, emboss, relief, glow, posterize, pixelate,
vignette, fake bokeh, tilt-shift, glitch.

**Effects › Distortions** — barrel, arc, swirl, water ripple, polar distortion
(twelve modes including full and half angle, ring, smooth, tunnel, outer
stretch, inverted tunnel and 30° slice), fisheye.

**Effects › Effect Blend** — applies two chosen effects and mixes between the
two results with a single 0–100 slider.

**Print** — CMYK misregistration, linocut, mimeograph, line raster, cross
raster, dot raster, dotted raster, pattern rasters (engraving, crosshatch,
halftone, stipple, dice), screen print, a risograph-inspired halftone in three
versions (v1, v2, and a multi-layer v3 where each layer gets its own ink
colour), T-Shirt Design — which reproduces the preparation of a screen-printed
garment image in four stages: posterization, mapping the colours onto inks,
removing stray detail, and rendering the screenprint raster — and raster CMYK.

**Macro** — start recording, stop and save, cancel, batch processing over a
source folder, manage macros.

**Tools** — selection panel (rectangle, ellipse, lasso, magic wand, protection
mask: protect and unprotect the selection, show, clear), retouch panel, set
selection size numerically, crop to selection, timelapse with video export,
tiling to fill target dimensions, image from dice, stereogram (including
anaglyph for red-cyan glasses), remove background from a chosen corner with
tolerance, remove red eye, watermark, compare two images (two files side by
side as a new image).

**Retouch panel** — eraser and brushes for painting, cloning, brightness,
focus, colour replacement, bucket fill and colour sampling (eyedropper), plus a
protection mask brush that covers or uncovers areas so edits skip them. Each
takes a brush size, strength and tolerance, with a fill and replacement colour.

**Amiga** — Workbench 1.x (OCS) and 2.x/3.x palettes, OCS 32, EHB 64, AGA 256,
Workbench 256 and MagicWB 8 palettes, HAM6 and HAM8, Amiga gradient, Amiga
gradient in Agony style, Amiga background, and a stretched background using
MagicWB.

**Other retro computers** — C64 (Pepto / Colodore), ZX Spectrum, Game Boy
(DMG / Pocket), NES (Nestopia).

**Settings** — language; export quality (JPEG and WebP quality, TIFF
compression, keeping photo information with an option to remove the GPS
location); interface (canvas background colour, interface font size 8–12 pt,
number of recent files, theme, brush crosshair, remember window size and
position, embedded colour profiles); performance (downscaling on opening, undo
steps, graphics card use).

**Help** — launcher, about, keyboard shortcuts, performance measurement,
program website.

Keyboard shortcuts: `Ctrl+O` open, `PgDn` / `PgUp` next / previous photo,
`Ctrl+S` save as, `Ctrl+W` close, `Ctrl+Q` quit, `Ctrl+Z` undo, `Ctrl+Y` redo,
`Ctrl+C` copy, `Ctrl+V` paste, `Ctrl+P` zoom in, `Ctrl+M` zoom out, `Ctrl+0`
fit to window, `Ctrl+1` 100%, `Space` + left mouse button or middle mouse
button to move the image, `Ctrl+Shift+R` selection size, `Ctrl+X` crop to
selection, `Del` deselect, `W` launcher, `R` retouch panel.

### Formats

On read: BMP, JPEG, PNG, GIF, TIFF, WebP, HEIC, HEIF, AVIF and IFF ILBM
(Amiga). On write: PNG, JPEG, BMP, GIF, TIFF and WebP. Timelapse writes an MP4
video using H.264 (it falls back to WMV3 in a `.wmv` file only if the system
has no H.264 encoder).

Colour profiles: with embedded colour profiles switched on (the default),
files with an RGB, CMYK or greyscale ICC profile are converted to sRGB on
opening. Files are saved in sRGB without an embedded profile.

Photo information: saving JPEG, TIFF and WebP keeps the date, camera, lens,
exposure settings and GPS location of the source file (switchable, with an
option to drop the location).

Limitations: images are edited and saved with 8 bits per channel, so 16-bit
PNG and TIFF files are reduced to 8 bits when opened. 16-bit CMYK and
greyscale files, and files with a damaged profile, open without colour
conversion. An animated GIF opens as its first frame only, and saving writes a
single frame. Transparency is kept: it opens into a separate mask and is saved
in PNG, WebP and TIFF (except JPEG-compressed TIFF), while JPEG, BMP and GIF get
a white background in erased areas, with a warning before saving. HEIC, HEIF
and AVIF are decoded by the Windows image extensions from the Microsoft Store;
without them these files do not open. Transparency in AVIF files is lost,
because the Windows codec returns AVIF images without an alpha channel.

### Interface

The interface ships with 35 Embarcadero VCL themes, loaded at startup from the
`Styles` folder (`fMain.pas` loads every `Styles\*.vsf`; if the folder is
missing the application still runs, but no themes are offered). It is
available in 9 languages: Afrikaans, Czech, English, French, German, Italian,
Polish, Portuguese and Spanish.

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
  z RAD Studio (WebP, HEIC/AVIF, ikony SVG), moduł kolorów Windows (profile
  ICC), GDI+ i WIC (odczyt i zapis plików).
- **Obsługa obrazów:** odczyt JPEG, PNG, BMP, GIF, TIFF, WebP, HEIC/HEIF, AVIF,
  IFF ILBM (Amiga); zapis PNG, JPEG, BMP, GIF, TIFF, WebP.
- **Podwójne buforowanie:** obraz rysowany najpierw w pamięci, potem na
  ekran, bez migotania.

### Cechy techniczne

- Zaznaczenie: prostokąt, elipsa, lasso, różdżka; maska ochronna.
- Korekcja kolorów: jasność, kontrast, gamma, poziomy, balans bieli, balans
  HSB, kolorowanie.
- Efekty z podglądem na żywo, w tym na samym zaznaczeniu.
- Retusz: klonowanie, jasność, ostrość, gumka, zamiana koloru.
- Timelapse: eksport do MP4 (H.264, awaryjnie WMV3).
- Eksport do PDF, porównanie przed/po, podgląd wydruku.

Projekt jest w pełni natywny — nie korzysta z Electron ani WebView, dzięki
czemu zużywa mało zasobów i szybko reaguje.
