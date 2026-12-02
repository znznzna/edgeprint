# Edgeprint design

Status: v0.1 in progress (2026-12-02)

## Why

LensTagger (the plugin Edgeprint replaces for its author) works, but:

- Writing takes three steps: fill fields → *Update Command* → *Run Command*.
- Choosing a preset needs a separate *Load Preset* click.
- Film presets bundle body + film, so the list grows as bodies × films
  (85 presets that are really ~22 bodies and ~30 films).
- Shot values (f-stop, shutter) get saved into lens presets by accident.
- Expert settings (exiftool path, sidecar, Windows filename options) sit on the main screen.

Edgeprint is a clean-room reimplementation. No LensTagger code is used or decompiled.

## Principles

1. **Lens only is the main case.** Digital bodies with manual lenses need lens data only.
   Body and film are optional and set in a separate *Film* dialog, so the main dialog stays short.
   (LrView does not reclaim the space of hidden views, so a collapsible section was not an option.)
2. **One button writes.** Picking a preset applies it immediately. The command is built
   behind the scenes and can be shown read-only.
3. **Presets are separate per kind** (lens / body / film / scanner) and combined at write time.
4. **Presets never hold shot values.** F-stop and shutter are entered per write.
5. **Everything that does not touch Lightroom is plain Lua 5.1** and tested outside Lightroom.

## Data

`<LrPathUtils appData>/Edgeprint/presets.json` (macOS: `~/Library/Application Support/Adobe/Lightroom/Edgeprint/presets.json`).
A file outside the plugin folder survives `git pull` updates and can be backed up or edited.

```json
{
  "version": 1,
  "lenses":   [{"name": "Simera 35mm f1.4", "make": "", "model": "Simera 35mm f1.4",
                "focalLength": 35, "focal35": 35, "maxAperture": 1.4, "serial": ""}],
  "bodies":   [{"name": "Leica M6", "make": "Leica", "model": "M6"}],
  "films":    [{"name": "Kodak Portra 400", "make": "Kodak", "stock": "Portra 400", "iso": 400}],
  "scanners": [{"name": "Nikon Z6 + ES-2", "make": "Nikon", "model": "Z6 + ES-2"}]
}
```

Plugin prefs (`LrPrefs`) keep only settings and the last selection.

## What gets written

| Input | Tags |
|---|---|
| Lens | `LensModel`, `XMP-aux:Lens`, `LensMake` (cleared when the preset has none), `LensSerialNumber`, `FocalLength`, `FocalLengthIn35mmFormat`, `MaxApertureValue`, `LensInfo` (`f f a a` for primes) |
| Shot | `FNumber`, `ApertureValue`, `ExposureTime` |
| Body | `Make`, `Model` |
| Film | `ISO` (box speed), `ExposureIndex` (EI, per roll) |
| Film / developer / scanner text | `UserComment` as `Film: …; EI: …; Developer: …; Scanner: …`, written whole and only with a film chosen |
| Film (Lightroom side) | keyword `Film > <film name>` on the photos whose file was written or already had these values (setting, on by default) |

EXIF has a single Make/Model, so for scans Make/Model is the film camera and the scanner goes to `UserComment`.
Empty fields are not written (existing values stay), except `LensMake`: a lens preset without a make clears it,
because bodies such as the Leica M10 write their own make there even for uncoded lenses.
`UserComment` is one text, so EI / developer / scanner without a film is refused: an "EI only" write would
otherwise replace the whole comment.

When a film is chosen, `UserComment` is rebuilt from this write's values: developer or scanner left empty
this time are dropped from it.

exiftool runs with `-overwrite_original_in_place`: the new data is copied back into the original file, which keeps
Finder tags, other extended attributes and the creation date. (`-overwrite_original` renames a new file over the
original and loses them. It would survive a drive being unplugged mid-write better; keeping tags was preferred,
and `_original` backups can be turned on. With backups on, exiftool renames the original to `_original`, so the
attributes stay on the backup, not on the updated file.)

exiftool 12.60 or later is required (`-efile10`); Edgeprint checks `exiftool -ver` before writing.

## Write sequence

Lightroom must not overwrite what exiftool writes, and must not lose unsaved catalog edits.

1. `photo:saveMetadata()` for every target (undocumented API; flushes catalog edits to the file;
   for RAW, the `.xmp` and the RAW are watched, the `.xmp` even before it exists: the first save creates it;
   a change to either counts). LrC 15+ can return before the file is written,
   so wait until each photo's file (for RAW: the RAW or its `.xmp`) changes and then stays still for a second (30 s per batch).
   **Only files seen saved go on**; the rest are skipped and reported. Writing them anyway would let a
   late Lightroom save overwrite exiftool, or `readMetadata` pull stale values (ratings, keywords) back.
   This assumes an explicit save always rewrites the file, even with nothing new to save.
2. Run exiftool **once** with an argfile (`-@`). Values never pass through the shell.
   Proprietary RAW written in that run also has its `.xmp` sidecar (when there is one) written in a second run,
   with every tag as `XMP:<tag>` (updates the tag in every XMP namespace that holds it; `XMP-aux:Lens` keeps its namespace). Lightroom does not rewrite `exifEX:LensModel` on its
   own saves, so the sidecar would otherwise keep the old lens. A RAW counts as done only when both were written or already up to date.
   `-efile10` makes exiftool list the files it updated or found unchanged; only those count as done.
3. `photo:readMetadata()` for the done files (when at least one was updated).
4. Read back `lens` via `getFormattedMetadata` and report photos that did not update.
5. Add the film keyword to the photos (virtual copies included) whose file is done.

If the undocumented APIs are missing, Edgeprint writes the files and tells the user to run
*Metadata → Read Metadata from Files*.

Virtual copies share a master file, so targets are de-duplicated by path. Offline files are skipped and reported,
and get no keyword.

## Migration from LensTagger

*Plugin Manager → Edgeprint → Import from LensTagger* reads LensTagger's prefs
(macOS: `defaults read com.adobe.LightroomClassicCC7 sdk_de.essl.lenstagger`,
parsed as a Lua table in an empty environment) or a `.ltpreset` JSON file (lenses only).

- Lens presets: drop f-stop / shutter values. Collapse repeated spaces.
- Film presets: split `"M6 / Kodak Portra400"` (camera model holding the film name) into a body and a film.
  Insert a space before a trailing ISO number (`Portra400` → `Portra 400`), drop the make prefix from the stock,
  and merge entries whose names match ignoring case and non-alphanumerics.
- Paper / paper developer / toner fields are dropped.

Existing photos are not rewritten.

## Not in v0.1

- Zoom lenses (focal length per write).
- Windows is coded for (paths, quoting, exiftool.exe) but untested.
