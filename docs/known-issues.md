# Known issues

## Open

- **KI-3** Windows untested (quoting, `%APPDATA%`, LensTagger prefs import is macOS only).
- **KI-4** Zoom lenses: focal length cannot be set per write.

## Closed

- 2026-12-03 KI-2: proprietary RAW kept the old lens in its `.xmp` sidecar. Lightroom showed the new lens
  (`readMetadata` reads the RAW's EXIF), but the sidecar `saveMetadata` had just written kept the old
  `exifEX:LensModel`, and Lightroom's own saves do not rewrite that tag. The sidecar now gets the XMP equivalents
  too. Lightroom's non-standard `exif:LensMake` is left to Lightroom: exiftool cannot write it.
- 2026-12-03 RAW without a sidecar was always skipped as "not saved": the RAW was watched, but `saveMetadata`
  only creates the `.xmp`. The sidecar is now watched even when missing (ARW, LrC 16.0.1 / macOS).
- 2026-12-02 Dialogs, lens / film writing, read-back and keywords checked on LrC 16.0.1 / macOS.
- 2026-12-02 KI-1: `saveMetadata()` rewrites the file even when nothing changed (second identical write was not skipped),
  and a rating changed just before writing survived the read-back. LrC 16.0.1 / macOS.
