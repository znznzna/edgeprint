--[[
Settings in Plug-in Manager: exiftool, behaviour, presets and LensTagger import.
]]

local LrDialogs = import "LrDialogs"
local LrFileUtils = import "LrFileUtils"
local LrPathUtils = import "LrPathUtils"
local LrShell = import "LrShell"
local LrTasks = import "LrTasks"
local LrView = import "LrView"

local I18n = require "I18n"
local LensTaggerImport = require "LensTaggerImport"
local Presets = require "Presets"
local Run = require "Run"
local Settings = require "Settings"
local Store = require "Store"
local Text = require "Text"
local Exiftool = require "Exiftool"

local T = I18n.t
local bind = LrView.bind

local SETTING_KEYS = { "exiftoolPath", "readBack", "filmKeywords", "keywordParent", "keepBackup", "language" }

local function languageItems()
  local list = { { title = T("settings.languageAuto"), value = "auto" } }
  for _, lang in ipairs(I18n.LANGUAGES) do
    list[#list + 1] = { title = I18n.NATIVE_NAMES[lang], value = lang }
  end
  return list
end

local function exiftoolStatus(path)
  local found = (path ~= "" and LrFileUtils.exists(path) == "file") and path
    or Exiftool.find(Settings.platform(), function(p) return LrFileUtils.exists(p) == "file" end)
  return found and T("settings.exiftoolFound", found) or T("settings.exiftoolMissing")
end

-- LensTagger keeps its presets in Lightroom's own preferences (macOS).
local function lensTaggerPrefsText()
  if Settings.platform() ~= "mac" then return nil end
  local out = LrPathUtils.child(LrPathUtils.getStandardFilePath("temp"), "edgeprint-lt-prefs.txt")
  local cmd = "defaults read com.adobe.LightroomClassicCC7 sdk_de.essl.lenstagger > " .. Exiftool.quote(out, "mac") .. " 2>/dev/null"
  LrTasks.execute(cmd)
  local text = Text.readFile(out)
  LrFileUtils.delete(out)
  return text
end

local function mergeImported(incoming)
  local store, warnings = Store.load()
  if store.readOnly then
    LrDialogs.message("Edgeprint", table.concat(warnings, "\n"), "critical")
    return
  end
  local counts = Presets.merge(store, incoming)
  local added, skipped = 0, 0
  for _, kind in ipairs(Presets.KINDS) do
    added, skipped = added + counts[kind].added, skipped + counts[kind].skipped
  end
  if added + skipped == 0 then
    LrDialogs.message("Edgeprint", T("settings.importNothing"), "info")
    return
  end
  local ok, err = Store.save(store)
  if not ok then
    LrDialogs.message("Edgeprint", tostring(err), "critical")
    return
  end
  LrDialogs.message("Edgeprint", T("settings.importDone",
    counts.lenses.added, counts.bodies.added, counts.films.added, counts.scanners.added, skipped), "info")
end

local function importFromLensTagger()
  LrTasks.startAsyncTask(function()
    local text = lensTaggerPrefsText()
    local incoming = text and LensTaggerImport.fromPrefsText(text)
    if not incoming then
      LrDialogs.message("Edgeprint", T("settings.importNothing"), "info")
      return
    end
    mergeImported(incoming)
  end)
end

local function importLtpreset()
  LrTasks.startAsyncTask(function()
    local picked = LrDialogs.runOpenPanel {
      title = T("settings.importLtpreset"),
      canChooseFiles = true, canChooseDirectories = false, allowsMultipleSelection = false,
      fileTypes = { "ltpreset" },
    }
    if not picked or not picked[1] then return end
    local incoming = LensTaggerImport.fromLtpresetText(Text.readFile(picked[1]) or "")
    if not incoming then
      LrDialogs.message("Edgeprint", T("settings.importNothing"), "info")
      return
    end
    mergeImported(incoming)
  end)
end

return {
  startDialog = function(props)
    Run.init()
    local prefs = Settings.prefs()
    for _, k in ipairs(SETTING_KEYS) do props[k] = prefs[k] end
    props.exiftoolStatus = exiftoolStatus(props.exiftoolPath or "")
    props:addObserver("exiftoolPath", function() props.exiftoolStatus = exiftoolStatus(props.exiftoolPath or "") end)
    -- Takes effect for dialogs opened afterwards; this panel is rebuilt when Plug-in Manager reopens.
    props:addObserver("language", function()
      Settings.prefs().language = props.language
      Run.init()
    end)
  end,

  endDialog = function(props)
    local prefs = Settings.prefs()
    for _, k in ipairs(SETTING_KEYS) do prefs[k] = props[k] end
  end,

  sectionsForTopOfDialog = function(f, props)
    return {
      {
        title = "Edgeprint",
        bind_to_object = props,
        f:row {
          f:static_text { title = T("settings.exiftool"), width = LrView.share "settingsLabel" },
          f:edit_field { value = bind "exiftoolPath", width_in_chars = 36, immediate = true },
          f:push_button { title = T("settings.choose"), action = function()
            LrTasks.startAsyncTask(function()
              local picked = LrDialogs.runOpenPanel { canChooseFiles = true, canChooseDirectories = false, allowsMultipleSelection = false }
              if picked and picked[1] then props.exiftoolPath = picked[1] end
            end)
          end },
          f:push_button { title = T("settings.auto"), action = function() props.exiftoolPath = "" end },
        },
        f:row {
          f:spacer { width = LrView.share "settingsLabel" },
          f:static_text { title = bind "exiftoolStatus", fill_horizontal = 1, width_in_chars = 60 },
        },
        f:checkbox { title = T("settings.readBack"), value = bind "readBack" },
        f:row {
          f:checkbox { title = T("settings.filmKeywords"), value = bind "filmKeywords" },
          f:edit_field { value = bind "keywordParent", width_in_chars = 12, enabled = bind "filmKeywords" },
        },
        f:checkbox { title = T("settings.keepBackup"), value = bind "keepBackup" },
        f:row {
          f:static_text { title = T("settings.language"), width = LrView.share "settingsLabel" },
          f:popup_menu { value = bind "language", items = languageItems() },
          f:static_text { title = T("settings.languageHint"), size = "small" },
        },
      },
      {
        title = T("settings.presets"),
        f:static_text { title = T("settings.presetsPath", Store.path()), width_in_chars = 70 },
        f:row {
          f:push_button { title = T("settings.manage"), action = function()
            LrTasks.startAsyncTask(function() Run.presets() end)
          end },
          f:push_button { title = T(Settings.platform() == "win" and "settings.revealWin" or "settings.reveal"), action = function()
            LrFileUtils.createAllDirectories(Store.folder())
            LrShell.revealInShell(Store.folder())
          end },
          f:push_button { title = T("settings.import"), action = importFromLensTagger, enabled = Settings.platform() == "mac" },
          f:push_button { title = T("settings.importLtpreset"), action = importLtpreset },
        },
      },
    }
  end,
}
