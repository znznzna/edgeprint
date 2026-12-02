--[[
UI strings. English is the source; other languages fall back to it key by key.
Plain Lua 5.1: the language is set by the caller (Lightroom's LrLocalization.currentLanguage()).
Placeholders are ^1, ^2, ... like Lightroom's LOC.
]]

local I18n = {}

local en = {
  ["dialog.title"] = "Edgeprint",
  ["dialog.selected"] = "^1 photos selected",
  ["dialog.selected1"] = "1 photo selected",
  ["dialog.currentLens"] = "Current lens: ^1",
  ["dialog.mixed"] = "(mixed)",
  ["dialog.notSet"] = "(not set)",
  ["dialog.write"] = "Write to ^1 Photos",
  ["dialog.write1"] = "Write to 1 Photo",
  ["dialog.none"] = "— don't write —",
  ["dialog.makeHeading"] = "▼ ^1",
  ["dialog.noMake"] = "No make",
  ["dialog.edit"] = "Edit…",
  ["dialog.new"] = "New…",
  ["dialog.lens"] = "Lens",
  ["dialog.shot"] = "This shot",
  ["dialog.fNumber"] = "F-stop",
  ["dialog.exposure"] = "Shutter",
  ["dialog.shotHint"] = "Leave empty to keep what the file has.",
  ["dialog.filmLine"] = "Film",
  ["dialog.filmNone"] = "None",
  ["dialog.filmSet"] = "Set…",
  ["dialog.filmClear"] = "Clear",
  ["dialog.showCommand"] = "Show Command…",
  ["dialog.managePresets"] = "Manage Presets…",
  ["dialog.commandTitle"] = "exiftool command",
  ["dialog.nothing"] = "Pick a lens or set film details.",

  ["lens.focal"] = "^1mm",
  ["lens.focal35"] = "^1mm in 35mm",
  ["lens.maxAperture"] = "max f/^1",
  ["lens.serial"] = "S/N ^1",

  ["film.title"] = "Film Details",
  ["film.body"] = "Camera",
  ["film.film"] = "Film",
  ["film.scanner"] = "Scanner",
  ["film.ei"] = "EI",
  ["film.developer"] = "Developer",
  ["film.devTime"] = "Time",
  ["film.rollHint"] = "EI and developer are for this roll and are not saved in presets.",

  ["kind.lenses"] = "Lens",
  ["kind.bodies"] = "Camera",
  ["kind.films"] = "Film",
  ["kind.scanners"] = "Scanner",
  ["edit.titleNew"] = "New ^1 Preset",
  ["edit.titleEdit"] = "Edit ^1 Preset",
  ["edit.save"] = "Save",
  ["edit.delete"] = "Delete",
  ["edit.deleteConfirm"] = "Delete the preset “^1”?",
  ["edit.nameHint"] = "Leave Name empty to build it from the other fields.",

  ["table.title"] = "Edgeprint Presets",
  ["table.delete"] = "Delete",
  ["table.hint"] = "Edit any cell. Tick Delete to remove a preset. Fill the ^1 empty rows at the bottom to add new ones; reopen for more.",
  ["table.problems"] = "Some presets need fixing",
  ["table.rowProblem"] = "row ^1: ^2",

  ["field.name"] = "Name",
  ["field.make"] = "Make",
  ["field.model"] = "Model",
  ["field.focalLength"] = "Focal length (mm)",
  ["field.focal35"] = "In 35mm (mm)",
  ["field.maxAperture"] = "Max aperture",
  ["field.serial"] = "Serial no.",
  ["field.stock"] = "Film stock",
  ["field.iso"] = "ISO",

  ["result.done"] = "Edgeprint: wrote ^1 files",
  ["result.unchanged"] = "Edgeprint: nothing changed (the files already had these values)",
  ["result.problems"] = "Edgeprint finished with problems",
  ["result.failed"] = "Edgeprint could not write",
  ["result.offline"] = "^1 files were skipped because they are offline or missing.",
  ["result.notSaved"] = "^1 files were skipped because Lightroom had not finished saving their metadata. Try them again in a moment.",
  ["result.notRefreshed"] = "^1 photos may not show the new lens yet. Select them and choose Metadata > Read Metadata from Files.",
  ["result.manualRead"] = "This Lightroom cannot re-read files from a plug-in. Choose Metadata > Read Metadata from Files to see the changes.",
  ["result.noLast"] = "Nothing to repeat yet. Write once with Edgeprint… first.",
  ["result.noPhotos"] = "Select photos first.",

  ["settings.exiftool"] = "exiftool",
  ["settings.exiftoolFound"] = "Using ^1",
  ["settings.exiftoolMissing"] = "exiftool not found. Install it (macOS: brew install exiftool) or choose it here.",
  ["settings.choose"] = "Choose…",
  ["settings.auto"] = "Find Automatically",
  ["settings.readBack"] = "Save Lightroom's metadata first and read the files back after writing",
  ["settings.filmKeywords"] = "Add the film as a keyword under:",
  ["settings.keepBackup"] = "Keep exiftool's backup copies (<file>_original)",
  ["settings.presets"] = "Presets",
  ["settings.presetsPath"] = "Stored in ^1",
  ["settings.reveal"] = "Show in Finder",
  ["settings.revealWin"] = "Show in Explorer",
  ["settings.import"] = "Import from LensTagger…",
  ["settings.manage"] = "Manage Presets…",
  ["settings.importLtpreset"] = "Import .ltpreset File…",
  ["settings.importDone"] = "Imported ^1 lenses, ^2 cameras, ^3 films, ^4 scanners (^5 already existed).",
  ["settings.importNothing"] = "No LensTagger presets were found.",

  ["error.notNumber"] = "^1: “^2” is not a positive number.",
  ["error.notShutter"] = "Shutter: “^1” is not a shutter speed (for example 1/125 or 2).",
  ["error.lensModelEmpty"] = "The lens preset has no model.",
  ["error.presetGone"] = "The ^1 preset “^2” no longer exists.",
  ["error.nameEmpty"] = "Enter a name.",
  ["error.exists"] = "A preset named “^1” already exists.",
  ["error.duplicate"] = "Ignored a duplicate ^1 preset “^2”.",
  ["error.presetFileBroken"] = "The preset file could not be read.",
  ["error.presetFileNewer"] = "The preset file was saved by a newer Edgeprint (format ^1). Update the plug-in.",
  ["error.storeReadOnly"] = "Edgeprint will not overwrite a preset file it could not read: ^1",
  ["error.storeWrite"] = "Could not save presets to ^1",
  ["error.noExiftool"] = "exiftool was not found. Install it or set its path in Plug-in Manager > Edgeprint.",
  ["error.allOffline"] = "None of the selected photos' files can be found (offline or missing).",
  ["error.nothingSaved"] = "Lightroom did not finish saving metadata to the files, so nothing was written. Wait a moment and try again.",
  ["error.filmRequired"] = "Choose a film to write EI, developer or scanner details.",
  ["error.keyword"] = "Could not add the film keyword: ^1",
  ["error.exiftoolStart"] = "exiftool could not be started (exit code ^1): ^2",
  ["error.exiftoolOld"] = "exiftool ^1 is too old; Edgeprint needs ^2 or later. Update it (macOS: brew upgrade exiftool): ^3",

  ["progress.save"] = "Saving Lightroom's metadata to the files",
  ["progress.write"] = "Writing with exiftool",
  ["progress.read"] = "Reading the files back into Lightroom",
  ["progress.keyword"] = "Adding the film keyword",

  ["settings.language"] = "Language",
  ["settings.languageAuto"] = "Same as Lightroom",
  ["settings.languageHint"] = "Menu names follow Lightroom's language.",
}

local ja = {
  ["dialog.selected"] = "^1 枚を選択中",
  ["dialog.selected1"] = "1 枚を選択中",
  ["dialog.currentLens"] = "現在のレンズ: ^1",
  ["dialog.mixed"] = "（複数）",
  ["dialog.notSet"] = "（未設定）",
  ["dialog.write"] = "^1 枚に書き込む",
  ["dialog.write1"] = "1 枚に書き込む",
  ["dialog.none"] = "— 書き込まない —",
  ["dialog.makeHeading"] = "▼ ^1",
  ["dialog.noMake"] = "メーカーなし",
  ["dialog.edit"] = "編集…",
  ["dialog.new"] = "新規…",
  ["dialog.lens"] = "レンズ",
  ["dialog.shot"] = "撮影設定",
  ["dialog.fNumber"] = "F 値",
  ["dialog.exposure"] = "シャッター",
  ["dialog.shotHint"] = "空欄ならファイルの値をそのまま残します。",
  ["dialog.filmLine"] = "フィルム",
  ["dialog.filmNone"] = "なし",
  ["dialog.filmSet"] = "設定…",
  ["dialog.filmClear"] = "解除",
  ["dialog.showCommand"] = "コマンドを表示…",
  ["dialog.managePresets"] = "プリセットを管理…",
  ["dialog.commandTitle"] = "exiftool コマンド",
  ["dialog.nothing"] = "レンズを選ぶか、フィルムを設定してください。",

  ["lens.focal"] = "^1mm",
  ["lens.focal35"] = "35mm 判換算 ^1mm",
  ["lens.maxAperture"] = "開放 f/^1",
  ["lens.serial"] = "S/N ^1",

  ["film.title"] = "フィルムの情報",
  ["film.body"] = "カメラ",
  ["film.film"] = "フィルム",
  ["film.scanner"] = "スキャナー",
  ["film.ei"] = "EI",
  ["film.developer"] = "現像液",
  ["film.devTime"] = "時間",
  ["film.rollHint"] = "EI と現像はこのロールだけの値で、プリセットには保存されません。",

  ["kind.lenses"] = "レンズ",
  ["kind.bodies"] = "カメラ",
  ["kind.films"] = "フィルム",
  ["kind.scanners"] = "スキャナー",
  ["edit.titleNew"] = "新しい^1プリセット",
  ["edit.titleEdit"] = "^1プリセットを編集",
  ["edit.save"] = "保存",
  ["edit.delete"] = "削除",
  ["edit.deleteConfirm"] = "プリセット「^1」を削除しますか？",
  ["edit.nameHint"] = "名前を空欄にすると、ほかの欄から自動で付けます。",

  ["table.title"] = "Edgeprint のプリセット",
  ["table.delete"] = "削除",
  ["table.hint"] = "どのセルもその場で直せます。「削除」にチェックすると消えます。新しく足すときは一番下の空の行（^1 行）に入れてください。足りなければ保存して開き直します。",
  ["table.problems"] = "直す必要があるプリセットがあります",
  ["table.rowProblem"] = "^1 行目: ^2",

  ["field.name"] = "名前",
  ["field.make"] = "メーカー",
  ["field.model"] = "モデル",
  ["field.focalLength"] = "焦点距離（mm）",
  ["field.focal35"] = "35mm 判換算（mm）",
  ["field.maxAperture"] = "開放 F 値",
  ["field.serial"] = "シリアル番号",
  ["field.stock"] = "銘柄",
  ["field.iso"] = "ISO",

  ["result.done"] = "Edgeprint: ^1 ファイルに書き込みました",
  ["result.unchanged"] = "Edgeprint: 変更なし（すでに同じ値でした）",
  ["result.problems"] = "Edgeprint: 一部で問題が発生しました",
  ["result.failed"] = "Edgeprint: 書き込めませんでした",
  ["result.offline"] = "オフラインまたは見つからないため、^1 ファイルをスキップしました。",
  ["result.notSaved"] = "Lightroom のメタデータ保存が完了していなかったため、^1 ファイルをスキップしました。少し待ってからもう一度試してください。",
  ["result.notRefreshed"] = "^1 枚の写真はまだ新しいレンズが表示されていないかもしれません。該当の写真を選択して「メタデータ > メタデータをファイルから読み込む」を実行してください。",
  ["result.manualRead"] = "このバージョンの Lightroom ではプラグインからファイルを読み直せません。「メタデータ > メタデータをファイルから読み込む」で反映してください。",
  ["result.noLast"] = "まだ前回の内容がありません。先に「Edgeprint…」で一度書き込んでください。",
  ["result.noPhotos"] = "先に写真を選んでください。",

  ["settings.exiftoolFound"] = "使用中: ^1",
  ["settings.exiftoolMissing"] = "exiftool が見つかりません。インストール（macOS: brew install exiftool）するか、ここで選択してください。",
  ["settings.choose"] = "選択…",
  ["settings.auto"] = "自動で探す",
  ["settings.readBack"] = "書き込む前に Lightroom のメタデータをファイルに保存し、書き込んだあとに読み直す",
  ["settings.filmKeywords"] = "フィルム名をキーワードに追加する（親キーワード）:",
  ["settings.keepBackup"] = "exiftool のバックアップ（<ファイル>_original）を残す",
  ["settings.presets"] = "プリセット",
  ["settings.presetsPath"] = "保存先: ^1",
  ["settings.reveal"] = "Finder で表示",
  ["settings.revealWin"] = "エクスプローラーで表示",
  ["settings.import"] = "LensTagger から取り込む…",
  ["settings.manage"] = "プリセットを管理…",
  ["settings.importLtpreset"] = ".ltpreset ファイルから取り込む…",
  ["settings.importDone"] = "レンズ ^1 件、カメラ ^2 件、フィルム ^3 件、スキャナー ^4 件を取り込みました（^5 件はすでにありました）。",
  ["settings.importNothing"] = "LensTagger のプリセットが見つかりませんでした。",

  ["error.notNumber"] = "^1:「^2」は正の数ではありません。",
  ["error.notShutter"] = "シャッター:「^1」はシャッター速度として読めません（例: 1/125、2）。",
  ["error.lensModelEmpty"] = "レンズのプリセットにモデルが入力されていません。",
  ["error.presetGone"] = "^1のプリセット「^2」はもう存在しません。",
  ["error.nameEmpty"] = "名前を入力してください。",
  ["error.exists"] = "「^1」という名前のプリセットはすでにあります。",
  ["error.duplicate"] = "^1のプリセット「^2」が重複していたため、重複分を無視しました。",
  ["error.presetFileBroken"] = "プリセットファイルを読み込めませんでした。",
  ["error.presetFileNewer"] = "プリセットファイルがより新しいバージョンの Edgeprint で保存されています（形式 ^1）。プラグインを更新してください。",
  ["error.storeReadOnly"] = "読み込めなかったプリセットファイルは上書きしません: ^1",
  ["error.storeWrite"] = "プリセットを保存できませんでした: ^1",
  ["error.noExiftool"] = "exiftool が見つかりません。インストールするか、「プラグインマネージャー > Edgeprint」で場所を指定してください。",
  ["error.allOffline"] = "選んだ写真のファイルがどれも見つかりません（オフラインか、移動・削除されています）。",
  ["error.nothingSaved"] = "Lightroom のメタデータ保存が完了しなかったため、何も書き込んでいません。少し待ってからもう一度試してください。",
  ["error.filmRequired"] = "EI・現像・スキャナーを書き込むときは、フィルムも選んでください。",
  ["error.keyword"] = "フィルムのキーワードを追加できませんでした: ^1",
  ["error.exiftoolStart"] = "exiftool を起動できませんでした（終了コード ^1）: ^2",
  ["error.exiftoolOld"] = "exiftool ^1 は古すぎます。^2 以降に更新してください（macOS: brew upgrade exiftool）: ^3",

  ["progress.save"] = "Lightroom のメタデータをファイルに保存中",
  ["progress.write"] = "exiftool で書き込み中",
  ["progress.read"] = "Lightroom でファイルを読み直し中",
  ["progress.keyword"] = "フィルムのキーワードを追加中",

  ["settings.language"] = "表示言語",
  ["settings.languageAuto"] = "Lightroom と同じ",
  ["settings.languageHint"] = "メニュー名は Lightroom の言語に従います。",
}

I18n.tables = { en = en, ja = ja }

local current = en

--- Languages offered in settings. Titles are in their own language on purpose.
I18n.LANGUAGES = { "en", "ja" }
I18n.NATIVE_NAMES = { en = "English", ja = "日本語" }

--- The language to use: the setting ("auto", "en", "ja") or, for "auto", Lightroom's language.
function I18n.resolve(setting, lightroomLanguage)
  if setting and I18n.tables[setting] then return setting end
  local lr = (lightroomLanguage or ""):sub(1, 2)
  return I18n.tables[lr] and lr or "en"
end

function I18n.setLanguage(lang)
  current = I18n.tables[(lang or ""):sub(1, 2)] or en
end

function I18n.t(key, ...)
  local s = current[key] or en[key]
  if not s then error("missing string: " .. tostring(key)) end
  local args = { ... }
  return (s:gsub("%^(%d)", function(i)
    local v = args[tonumber(i)]
    return v == nil and "" or tostring(v)
  end))
end

return I18n
