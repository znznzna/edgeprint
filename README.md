# Edgeprint

**English** | [日本語](README.ja.md)

A Lightroom Classic plug-in that writes lens and film data into photos taken with
manual lenses and film cameras — the information that never made it into the EXIF.

- **Pick a lens, press one button.** No "update command, then run command".
- **Lenses, cameras, films and scanners are separate presets**, combined when you write.
  Ten bodies and twenty films are thirty presets, not two hundred.
- **Shot values (f-stop, shutter) are typed per write** and never saved into presets.
- **Lightroom picks the change up by itself**: Edgeprint saves Lightroom's metadata to the
  file first, writes with exiftool, then has Lightroom read the file back.
- **Write Same as Last Time** menu item, so a whole roll is one shortcut away.
- Imports LensTagger presets and cleans up spelling variants (`Portra400` / `Portra 400`).
- English and Japanese UI (follows Lightroom, or pick one in Plug-in Manager).

<p>
  <img src="docs/images/dialog.png" width="480" alt="Edgeprint dialog: lens, this shot, film">
  <img src="docs/images/lens-menu.png" width="360" alt="Lens menu grouped by make">
</p>

## Requirements

- Lightroom Classic 10 or later (tested on 16.0.1, macOS).
- [ExifTool](https://exiftool.org/) 12.60 or later. On macOS: `brew install exiftool`.
  Edgeprint looks in `/opt/homebrew/bin`, `/usr/local/bin`, `/opt/local/bin` and `/usr/bin`,
  or you can choose the executable in Plug-in Manager.

## Install

Download `edgeprint.lrplugin.zip` from the [latest release](https://github.com/znznzna/edgeprint/releases/latest) and unzip it.
In Lightroom Classic: **File → Plug-in Manager → Add**, and choose the `edgeprint.lrplugin` folder.

Or clone the repository and choose `edgeprint/edgeprint.lrplugin`:

```sh
git clone https://github.com/znznzna/edgeprint.git
```

To update later: replace the `edgeprint.lrplugin` folder with the new zip's (or `git pull`), then **Reload Plug-in** in Plug-in Manager.
If an update adds new files and you see "Could not load toolkit script", restart Lightroom Classic (reloading does not pick up new files).
Your presets are stored outside the plug-in folder and are not touched by updates.

## Use

1. Select photos in the Library.
2. **Library → Plug-in Extras → Edgeprint…**
3. Choose a lens (or **New…** to add one). Optionally type the f-stop and shutter speed.
4. For film photos, **Film → Set…** and choose the camera, film and scanner; EI and developer are per roll.
5. Press **Write to N Photos**.

<img src="docs/images/film.png" width="460" alt="Film details: camera, film, EI, developer, scanner">

**Library → Plug-in Extras → Edgeprint: Write Same as Last Time** repeats the last write on the
current selection without a dialog. You can give it a keyboard shortcut in
*System Settings → Keyboard → Keyboard Shortcuts → App Shortcuts* (macOS) using the exact menu title.

### What gets written

| Input | Tags |
|---|---|
| Lens | `LensModel`, `XMP-aux:Lens`, `LensMake`, `LensSerialNumber`, `FocalLength`, `FocalLengthIn35mmFormat`, `MaxApertureValue`, `LensInfo` |
| This shot | `FNumber`, `ApertureValue`, `ExposureTime` |
| Camera (film) | `Make`, `Model` |
| Film | `ISO`, `ExposureIndex` (EI), and `UserComment` = `Film: …; EI: …; Developer: …; Scanner: …` (rebuilt whole on every write with a film, so EI / developer / scanner need a film chosen, and ones left empty are dropped from it) |
| Lightroom | keyword `Film > <film name>` (can be turned off) |

Empty fields are not written, so whatever the file already has stays. The one exception is `LensMake`:
bodies such as the Leica M10 fill it with their own make even for uncoded lenses, so a lens preset without a make clears it.
Files are updated in place, so Finder tags and other file attributes stay. No `_original` backup copies are kept
unless you turn them on in Plug-in Manager — worth doing if you write to drives that might get unplugged.
With backups on, exiftool renames the original to `<file>_original`, so the tags stay with that copy, not the updated file.

Before writing, Edgeprint has Lightroom save its metadata to each file, so unsaved edits (ratings, keywords)
are not lost when the file is read back. A file Lightroom has not finished saving within 30 seconds is skipped
and reported; run Edgeprint on it again a moment later.

### Presets

**Library → Plug-in Extras → Edgeprint: Manage Presets…** (also in the Edgeprint dialog and Plug-in Manager)
shows every preset in an editable table, one tab per kind and sorted by make: edit cells in place, tick *Delete*, or fill the empty
rows at the bottom to add. *Save* writes everything at once; problems (duplicate names, non-numbers) are listed
by row and the table reopens with your edits kept.

<img src="docs/images/presets.png" width="720" alt="Preset manager: every lens preset in an editable table">

Presets live in one JSON file:

- macOS: `~/Library/Application Support/Adobe/Lightroom/Edgeprint/presets.json`
- Windows: `%APPDATA%\Adobe\Lightroom\Edgeprint\presets.json`

In the lens, camera, film and scanner menus, presets are grouped under their make (and "No make") as soon as not all presets share one make.

Plug-in Manager has a button that opens its folder. Edgeprint keeps the previous version as `presets.json.bak`.

### Coming from LensTagger

**Plug-in Manager → Edgeprint → Import from LensTagger…** (macOS) reads LensTagger's lens and film
presets from Lightroom's preferences. On any platform, **Import .ltpreset File…** imports lens presets
from a LensTagger preset export.

During import:
- film presets are split into a camera and a film, and the film name is removed from the camera model
  (`M6 / Kodak Portra400` → camera `Leica M6`, film `Kodak Portra 400`);
- spelling variants that differ only in case, spaces or punctuation are merged;
- f-stop and shutter values stored in lens presets are dropped.

Photos already written by LensTagger are not changed.

## Limits

- Proprietary RAW (ARW, CR3, NEF, …): the RAW is written, and then its `.xmp` sidecar when there is one. Checked with Sony ARW.
  Lightroom's own `exif:LensMake` in the sidecar is refreshed by Lightroom on its next metadata save.
- Zoom lenses: the focal length is part of the lens preset.
- Windows: paths, quoting and `exiftool.exe` are handled, but it has not been tested. Reports welcome.
- Re-reading files relies on `saveMetadata` / `readMetadata`, which Lightroom does not document.
  If they are missing, Edgeprint tells you to use **Metadata → Read Metadata from Files**.

## Development

The parts that do not need Lightroom (JSON, argument building, presets, LensTagger import, exiftool output parsing)
are plain Lua 5.1 and tested with LuaJIT:

```sh
brew install luajit exiftool
.claude/verify.sh        # unit tests
.claude/verify.sh full   # + integration tests with the real exiftool
```

Design notes: [docs/plans/design.md](docs/plans/design.md).

Edgeprint is an independent implementation. It contains no code from LensTagger.

## License

MIT

