# Edgeprint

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

日本語の説明は[下](#日本語)にあります。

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

```sh
git clone https://github.com/znznzna/edgeprint.git
```

In Lightroom Classic: **File → Plug-in Manager → Add**, and choose `edgeprint/edgeprint.lrplugin`.
To update later: `git pull`, then **Reload Plug-in** in Plug-in Manager. If an update adds new files and you see
"Could not load toolkit script", restart Lightroom Classic (reloading does not pick up new files).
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

- DNG, JPEG and TIFF are the target formats. Proprietary RAW files with `.xmp` sidecars are written,
  but Lightroom may keep showing the sidecar's values.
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

---

## 日本語

オールドレンズやフィルムカメラで撮った写真に、EXIF に入らなかったレンズとフィルムの情報を書き込む
Lightroom Classic 用のプラグインです。

- レンズを選んでボタンを 1 回押すだけ。コマンドを組み立てて実行する 2 段階の操作はありません
- レンズ・カメラ・フィルム・スキャナーは別々のプリセットで、書き込むときに組み合わせます
- F 値とシャッター速度は毎回入力し、プリセットには保存しません
- 書き込む前に Lightroom のメタデータをファイルに保存し、書き込んだあとに読み直すので、手動で「メタデータ → メタデータをファイルから読み込む」を実行しなくて済みます
- 「Edgeprint: 前回と同じ内容で書き込む」メニューがあり、ショートカットキーを割り当てられます
- LensTagger のプリセットを取り込めます（`Portra400` と `Portra 400` のような表記ゆれはまとめます）

### 必要なもの

- Lightroom Classic 10 以降（16.0.1 / macOS で確認）
- [ExifTool](https://exiftool.org/) 12.60 以降（macOS なら `brew install exiftool`）

### インストール

```sh
git clone https://github.com/znznzna/edgeprint.git
```

Lightroom Classic の「ファイル → プラグインマネージャー → 追加」で `edgeprint/edgeprint.lrplugin` を選びます。
更新するときは `git pull` してから、プラグインマネージャーで「プラグインを再読み込み」を押します。更新でファイルが増えて「Could not load toolkit script」と出たときは、Lightroom Classic を再起動してください（再読み込みでは新しいファイルを拾いません）。プリセットはプラグインのフォルダの外にあるので、更新しても消えません。

### 使い方

1. ライブラリで写真を選ぶ
2. 「ライブラリ → プラグインエクストラ → Edgeprint…」を開く
3. レンズを選ぶ（なければ「新規…」）。必要なら F 値とシャッター速度を入力する
4. フィルム写真なら「フィルム → 設定…」でカメラ・フィルム・スキャナーを選ぶ（EI と現像はロールごとの値）
5. 「N 枚に書き込む」を押す

プリセットは「ライブラリ → プラグインエクストラ → Edgeprint: プリセットを管理…」（Edgeprint のダイアログとプラグインマネージャーからも開けます）で、種類ごとのタブに、メーカー順の表で一覧できます。セルをその場で直す・「削除」にチェック・一番下の空の行に入力して追加、をまとめてやって「保存」します。

レンズ・カメラ・フィルム・スキャナーのプルダウンは、メーカーが全部同じでなければ、メーカーごとの見出し（メーカーが空のものは「メーカーなし」）で区切られます。
