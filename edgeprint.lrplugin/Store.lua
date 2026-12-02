--[[
Reads and writes the preset file: <Lightroom app data>/Edgeprint/presets.json.
The file sits outside the plugin folder so updating the plugin never touches it.
]]

local LrFileUtils = import "LrFileUtils"
local LrPathUtils = import "LrPathUtils"

local I18n = require "I18n"
local Presets = require "Presets"
local Text = require "Text"

local Store = {}

function Store.folder()
  return LrPathUtils.child(LrPathUtils.getStandardFilePath("appData"), "Edgeprint")
end

function Store.path()
  return LrPathUtils.child(Store.folder(), "presets.json")
end

local fileIo = {
  read = function(path)
    if LrFileUtils.exists(path) ~= "file" then return nil end
    return Text.readFile(path)
  end,
  write = function(path, text)
    LrFileUtils.createAllDirectories(LrPathUtils.parent(path))
    -- Write next to the target and swap, so a crash never leaves half a file.
    local tmp = path .. ".tmp"
    local failure = I18n.t("error.storeWrite", path)
    local f = io.open(tmp, "wb")
    if not f then return false, failure end
    local wrote = f:write(text)
    local closed = f:close()
    if not wrote or not closed then
      LrFileUtils.delete(tmp)
      return false, failure
    end
    -- Only a complete new file replaces the old one; the old one is kept as .bak.
    local backup = path .. ".bak"
    local hadOld = LrFileUtils.exists(path) == "file"
    if hadOld then
      if LrFileUtils.exists(backup) then LrFileUtils.delete(backup) end
      LrFileUtils.move(path, backup)
    end
    LrFileUtils.move(tmp, path)
    if LrFileUtils.exists(path) ~= "file" then
      if hadOld then LrFileUtils.move(backup, path) end
      LrFileUtils.delete(tmp)
      return false, failure
    end
    return true
  end,
}

Store.io = fileIo

--- Returns store, warnings. A broken file is not overwritten: the caller gets
--- an empty store plus a warning, and saving is refused until the file is fixed.
function Store.load()
  local store, warnings = Presets.load(Store.path(), fileIo)
  if not store then
    store = Presets.empty()
    store.readOnly = true
  end
  return store, warnings
end

function Store.save(store)
  if store.readOnly then
    return false, I18n.t("error.storeReadOnly", Store.path())
  end
  return Presets.save(Store.path(), store, fileIo)
end

--- Saves `changed` (an edited copy of `store`) and, only when that worked, puts its presets
--- into `store`, so open dialogs never hold presets that are not on disk. Returns ok, err.
function Store.commit(store, changed)
  if store.readOnly then
    return false, I18n.t("error.storeReadOnly", Store.path())
  end
  local ok, err = Presets.save(Store.path(), changed, fileIo)
  if ok then
    for _, kind in ipairs(Presets.KINDS) do store[kind] = changed[kind] end
  end
  return ok, err
end

return Store
