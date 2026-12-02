--[[
Plugin settings and the last selection, stored in Lightroom's plugin prefs.
Presets themselves live in a JSON file (see Store.lua).
]]

local LrFileUtils = import "LrFileUtils"
local LrPrefs = import "LrPrefs"

local Exiftool = require "Exiftool"

local Settings = {}

Settings.DEFAULTS = {
  exiftoolPath = "",
  readBack = true,        -- save + re-read metadata around the exiftool run
  filmKeywords = true,    -- add "Film > <name>" keywords
  keywordParent = "Film",
  keepBackup = false,     -- leave exiftool's <file>_original copies
  language = "auto",      -- "auto" (Lightroom's), "en" or "ja"
}

function Settings.platform()
  return WIN_ENV and "win" or "mac"
end

function Settings.prefs()
  local prefs = LrPrefs.prefsForPlugin()
  for k, v in pairs(Settings.DEFAULTS) do
    if prefs[k] == nil then prefs[k] = v end
  end
  return prefs
end

local function exists(path)
  return LrFileUtils.exists(path) == "file"
end

--- The exiftool to use: the configured path if it exists, otherwise the first one found.
--- Returns path or nil.
function Settings.exiftool()
  local configured = Settings.prefs().exiftoolPath
  if configured and configured ~= "" and exists(configured) then return configured end
  return Exiftool.find(Settings.platform(), exists)
end

function Settings.lastRequest()
  return Settings.prefs().last
end

function Settings.setLastRequest(selection)
  Settings.prefs().last = selection
end

return Settings
