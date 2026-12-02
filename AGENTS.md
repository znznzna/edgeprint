# Edgeprint

Lightroom Classic plug-in (Lua 5.1) that writes lens / film metadata with exiftool. Public repo (MIT).
Design and decisions: `docs/plans/design.md`. Known issues: `docs/known-issues.md`.

## Layout

- `edgeprint.lrplugin/` — the plug-in. Files that `import` Lightroom modules (`Lr*`) only run inside Lightroom:
  `Dialog`, `PresetEditor`, `PresetManager`, `Writer`, `Run`, `Settings`, `Store`, `PluginInfoProvider`, `Menu*`, `Info`.
  Everything else is plain Lua 5.1 with no Lightroom APIs and has tests: `Json`, `ExifArgs`, `Presets`,
  `LensTaggerImport`, `Exiftool`, `Request`, `Summary`, `PresetTable`, `I18n`, `Text`.
- `tests/` — `luajit tests/run.lua [unit|integration|all]`. Integration tests run the real exiftool.

## Rules

- Verify: `.claude/verify.sh` (fast = unit) / `.claude/verify.sh full` (+ exiftool integration) before committing.
- Lightroom runs Lua 5.1: no `goto`, bit operators, `table.unpack`, `utf8`. `tests/test_lua51.lua` checks this.
- Never put values through the shell: tag values and file paths go into the exiftool argfile (`-@`).
- Keep logic out of the `Lr*` files where possible, so it can be tested.
- New UI strings go into `I18n.lua` in English and Japanese (the test checks placeholders match).
- Do not commit anyone's real presets (they contain lens serial numbers). Test data is made up.
- No LensTagger code: do not decompile or copy it. Only its preset *data* format is read for import.
- CI uses GitHub-hosted runners (public repo).
