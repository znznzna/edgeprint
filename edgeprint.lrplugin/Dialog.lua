--[[
The main dialog: pick a lens, optionally type this shot's values and film details,
then write with one button. Must be called from an async task.
]]

local LrApplication = import "LrApplication"
local LrBinding = import "LrBinding"
local LrColor = import "LrColor"
local LrDialogs = import "LrDialogs"
local LrFunctionContext = import "LrFunctionContext"
local LrTasks = import "LrTasks"
local LrView = import "LrView"

local ExifArgs = require "ExifArgs"
local I18n = require "I18n"
local PresetEditor = require "PresetEditor"
local PresetManager = require "PresetManager"
local Presets = require "Presets"
local Request = require "Request"
local Settings = require "Settings"
local Summary = require "Summary"

local T = I18n.t
local bind = LrView.bind

local Dialog = {}

local FILM_KEYS = { "filmMode", "body", "film", "scanner", "ei", "developer", "devTime" }

local function items(store, kind)
  return Presets.menuItems(store, kind, { title = T("dialog.none"), value = "" })
end

-- Picker row: popup + Edit… + New…. `itemsKey` holds the popup items in `props`.
local function pickerRow(f, props, store, kind, key, itemsKey, onChange)
  local function edit(name)
    LrTasks.startAsyncTask(function()
      local picked = PresetEditor.run(store, kind, name)
      props[itemsKey] = items(store, kind)
      props[key] = picked or ""
      if onChange then onChange() end
    end)
  end
  -- A make heading is only a label: picking one puts the previous choice back.
  local previous = props[key]
  props:addObserver(key, function(p, k, v)
    if Presets.isHeading(v) then p[k] = previous else previous = v end
  end)
  return f:row {
    f:popup_menu { value = bind(key), items = bind(itemsKey), width_in_chars = 28 },
    f:push_button {
      title = T("dialog.edit"),
      enabled = bind { key = key, transform = function(v) return v ~= nil and v ~= "" end },
      action = function() edit(props[key]) end,
    },
    f:push_button { title = T("dialog.new"), action = function() edit(nil) end },
  }
end

-- Film details in their own dialog, so the main dialog stays short for lens-only use.
local function filmDialog(store, props)
  LrFunctionContext.callWithContext("Edgeprint.Film", function(context)
    local f = LrView.osFactory()
    local film = LrBinding.makePropertyTable(context)
    for _, k in ipairs(FILM_KEYS) do film[k] = props[k] end
    film.bodyItems = items(store, "bodies")
    film.filmItems = items(store, "films")
    film.scannerItems = items(store, "scanners")
    if (film.scanner or "") == "" and not film.filmMode then film.scanner = props.defaultScanner or "" end

    local label = function(key)
      return f:static_text { title = T(key), alignment = "right", width = LrView.share "filmLabel" }
    end
    local contents = f:column {
      bind_to_object = film,
      spacing = f:control_spacing(),
      f:row { label("film.body"), pickerRow(f, film, store, "bodies", "body", "bodyItems") },
      f:row { label("film.film"), pickerRow(f, film, store, "films", "film", "filmItems") },
      f:row {
        label("film.ei"), f:edit_field { value = bind "ei", width_in_chars = 6, immediate = true, placeholder_string = "800" },
        f:static_text { title = T("film.developer") }, f:edit_field { value = bind "developer", width_in_chars = 14, immediate = true },
        f:static_text { title = T("film.devTime") }, f:edit_field { value = bind "devTime", width_in_chars = 6, immediate = true, placeholder_string = "9:30" },
      },
      f:row { label("film.scanner"), pickerRow(f, film, store, "scanners", "scanner", "scannerItems") },
      f:static_text { title = T("film.rollHint"), size = "small" },
    }

    local result = LrDialogs.presentModalDialog { title = T("film.title"), contents = contents }
    if result == "ok" then
      for _, k in ipairs(FILM_KEYS) do props[k] = film[k] end
      props.filmMode = true
      if (film.scanner or "") ~= "" then Settings.prefs().defaultScanner = film.scanner end
    end
  end)
end

--- Shows the dialog for `photos`. Returns the selection to write, or nil on cancel.
function Dialog.run(photos, store)
  return LrFunctionContext.callWithContext("Edgeprint.Dialog", function(context)
    local f = LrView.osFactory()
    local props = LrBinding.makePropertyTable(context)
    local prefs = Settings.prefs()

    -- Start from the last selection, minus this shot's values (they rarely repeat).
    local last = Settings.lastRequest() or {}
    for _, k in ipairs(Request.REMEMBER) do props[k] = last[k] end
    props.fNumber, props.exposureTime = "", ""
    for k, kind in pairs(Request.SLOTS) do
      if props[k] and not Presets.find(store, kind, props[k]) then props[k] = "" end
      props[k] = props[k] or ""
    end
    props.filmMode = props.filmMode and true or false
    props.defaultScanner = prefs.defaultScanner
    props.lensItems = items(store, "lenses")

    local catalog = LrApplication.activeCatalog()
    local current = {}
    local meta = catalog:batchGetFormattedMetadata(photos, { "lens" })
    for _, photo in ipairs(photos) do current[#current + 1] = meta[photo] and meta[photo].lens or "" end
    props.header = Summary.header(#photos, current)

    local function refresh()
      local sel = Request.remember(props)
      props.lensDetail = Summary.lens(Presets.find(store, "lenses", props.lens))
      props.filmText = Summary.film(sel)
      local request, missing = Request.resolve(store, sel)
      local args, errors = ExifArgs.build(request)
      for _, m in ipairs(missing) do errors[#errors + 1] = m end
      props.args = args
      if #errors > 0 then
        props.errorText = table.concat(errors, "\n")
      elseif Request.isEmpty(request, args) then
        props.errorText = T("dialog.nothing")
      else
        props.errorText = ""
      end
      props.canWrite = props.errorText == ""
    end
    for _, k in ipairs(Request.REMEMBER) do props:addObserver(k, refresh) end
    refresh()

    local contents = f:column {
      bind_to_object = props,
      spacing = f:control_spacing(),
      fill_horizontal = 1,
      f:static_text { title = bind "header", fill_horizontal = 1 },
      f:group_box {
        title = T("dialog.lens"), fill_horizontal = 1,
        pickerRow(f, props, store, "lenses", "lens", "lensItems", refresh),
        f:static_text { title = bind "lensDetail", fill_horizontal = 1, width_in_chars = 50 },
      },
      f:group_box {
        title = T("dialog.shot"), fill_horizontal = 1,
        f:row {
          f:static_text { title = T("dialog.fNumber") },
          f:edit_field { value = bind "fNumber", width_in_chars = 5, immediate = true, placeholder_string = "2.8" },
          f:static_text { title = T("dialog.exposure") },
          f:edit_field { value = bind "exposureTime", width_in_chars = 7, immediate = true, placeholder_string = "1/125" },
        },
        f:static_text { title = T("dialog.shotHint"), size = "small" },
      },
      f:group_box {
        title = T("dialog.filmLine"), fill_horizontal = 1,
        f:row {
          f:static_text { title = bind "filmText", fill_horizontal = 1, width_in_chars = 36 },
          f:push_button { title = T("dialog.filmSet"), action = function()
            LrTasks.startAsyncTask(function() filmDialog(store, props) end)
          end },
          f:push_button {
            title = T("dialog.filmClear"),
            enabled = bind "filmMode",
            action = function() props.filmMode = false end,
          },
        },
      },
      f:row {
        f:push_button { title = T("dialog.managePresets"), action = function()
          LrTasks.startAsyncTask(function()
            if PresetManager.run(store) then
              props.lensItems = items(store, "lenses")
              for k, kind in pairs(Request.SLOTS) do
                if props[k] ~= "" and not Presets.find(store, kind, props[k]) then props[k] = "" end
              end
              refresh()
            end
          end)
        end },
        f:push_button { title = T("dialog.showCommand"), action = function()
          LrDialogs.message(T("dialog.commandTitle"), ExifArgs.preview(Settings.exiftool(), props.args or {}), "info")
        end },
        f:static_text {
          title = bind "errorText", text_color = LrColor(0.75, 0.1, 0.1),
          fill_horizontal = 1, height_in_lines = 2, width_in_chars = 36,
        },
      },
    }

    local result = LrDialogs.presentModalDialog {
      title = T("dialog.title"),
      contents = contents,
      actionVerb = Summary.writeButton(#photos),
      actionBinding = { enabled = { bind_to_object = props, key = "canWrite" } },
    }
    if result ~= "ok" then return nil end
    return Request.remember(props)
  end)
end

return Dialog
