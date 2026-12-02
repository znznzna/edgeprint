--[[
Shared entry for the menu items: collect photos, write, report.
]]

local LrApplication = import "LrApplication"
local LrDialogs = import "LrDialogs"
local LrFunctionContext = import "LrFunctionContext"
local LrLocalization = import "LrLocalization"

local I18n = require "I18n"
local Request = require "Request"
local Settings = require "Settings"
local Store = require "Store"
local Writer = require "Writer"

local T = I18n.t

local Run = {}

function Run.init()
  I18n.setLanguage(I18n.resolve(Settings.prefs().language, LrLocalization.currentLanguage()))
end

local function report(r)
  if r.canceled then return end
  local notes = {}
  if #r.offline > 0 then notes[#notes + 1] = T("result.offline", #r.offline) end
  if #r.notSaved > 0 then notes[#notes + 1] = T("result.notSaved", #r.notSaved) end
  if #r.notRefreshed > 0 then notes[#notes + 1] = T("result.notRefreshed", #r.notRefreshed) end
  if r.manualRead and (r.written or 0) > 0 then notes[#notes + 1] = T("result.manualRead") end
  for _, e in ipairs(r.errors) do notes[#notes + 1] = e end
  for _, w in ipairs(r.warnings) do notes[#notes + 1] = w end

  local anyDone = (r.written or 0) + (r.unchanged or 0) > 0
  if not r.ok and not anyDone then
    LrDialogs.message(T("result.failed"), table.concat(notes, "\n\n"), "critical")
  elseif #notes > 0 then
    LrDialogs.message(T("result.problems"), table.concat(notes, "\n\n"), "warning")
  elseif (r.written or 0) == 0 then
    LrDialogs.showBezel(T("result.unchanged"))
  else
    LrDialogs.showBezel(T("result.done", r.written))
  end
end

local function targetPhotos()
  local photos = LrApplication.activeCatalog():getTargetPhotos()
  if #photos == 0 then
    LrDialogs.message("Edgeprint", T("result.noPhotos"), "info")
    return nil
  end
  return photos
end

local function write(photos, store, sel)
  local request, missing = Request.resolve(store, sel)
  if #missing > 0 then
    LrDialogs.message(T("result.failed"), table.concat(missing, "\n"), "critical")
    return
  end
  LrFunctionContext.callWithContext("Edgeprint.Write", function(context)
    local r = Writer.write(context, photos, request)
    if r.ok then Settings.setLastRequest(Request.remember(sel)) end
    report(r)
  end)
end

local function loadStore()
  local store, warnings = Store.load()
  if #warnings > 0 then
    LrDialogs.message("Edgeprint", table.concat(warnings, "\n"), "warning")
  end
  return store
end

function Run.dialog()
  Run.init()
  local photos = targetPhotos()
  if not photos then return end
  local store = loadStore()
  local Dialog = require "Dialog"
  local sel = Dialog.run(photos, store)
  if sel then write(photos, store, sel) end
end

function Run.presets()
  Run.init()
  require("PresetManager").run(loadStore())
end

function Run.repeatLast()
  Run.init()
  local sel = Settings.lastRequest()
  if not sel then
    LrDialogs.message("Edgeprint", T("result.noLast"), "info")
    return
  end
  local photos = targetPhotos()
  if not photos then return end
  write(photos, loadStore(), sel)
end

return Run
