# Known issues

## Open

- **KI-2** Proprietary RAW with `.xmp` sidecar: exiftool writes the RAW, but Lightroom reads the sidecar.
  Writing the XMP equivalents into the sidecar would fix it.
- **KI-3** Windows untested (quoting, `%APPDATA%`, LensTagger prefs import is macOS only).
- **KI-4** Zoom lenses: focal length cannot be set per write.

## Closed

- 2026-12-02 Dialogs, lens / film writing, read-back and keywords checked on LrC 16.0.1 / macOS.
- 2026-12-02 KI-1: `saveMetadata()` rewrites the file even when nothing changed (second identical write was not skipped),
  and a rating changed just before writing survived the read-back. LrC 16.0.1 / macOS.
