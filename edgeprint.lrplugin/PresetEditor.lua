--[[
Dialog for creating, editing and deleting one preset.
Must be called from an async task.
]]

local LrBinding = import "LrBinding"
local LrDialogs = import "LrDialogs"
local LrFunctionContext = import "LrFunctionContext"
local LrView = import "LrView"

local I18n = require "I18n"
local Presets = require "Presets"
local Store = require "Store"

local T = I18n.t

local PresetEditor = {}

local FIELD_WIDTH = {
  name = 30, make = 30, model = 30, stock = 30,
  focalLength = 6, focal35 = 6, maxAperture = 6, iso = 6, serial = 16,
}

--- Opens the editor. `name` = existing preset name, or nil for a new one.
--- Saves the store on change. Returns the preset name to select afterwards
--- (the new or renamed one, "" after delete, or `name` unchanged on cancel).
function PresetEditor.run(store, kind, name)
  return LrFunctionContext.callWithContext("Edgeprint.PresetEditor", function(context)
    local f = LrView.osFactory()
    local props = LrBinding.makePropertyTable(context)
    local existing = name and Presets.find(store, kind, name) or nil
    for _, field in ipairs(Presets.FIELDS[kind]) do
      props[field] = existing and tostring(existing[field] or "") or ""
    end

    local rows = { spacing = f:control_spacing(), bind_to_object = props }
    for _, field in ipairs(Presets.FIELDS[kind]) do
      rows[#rows + 1] = f:row {
        f:static_text { title = T("field." .. field), alignment = "right", width = LrView.share "label" },
        f:edit_field { value = LrView.bind(field), width_in_chars = FIELD_WIDTH[field] or 20, immediate = true },
      }
    end
    rows[#rows + 1] = f:static_text { title = T("edit.nameHint"), size = "small" }

    local title = existing and T("edit.titleEdit", T("kind." .. kind)) or T("edit.titleNew", T("kind." .. kind))
    local result = LrDialogs.presentModalDialog {
      title = title,
      contents = f:column(rows),
      actionVerb = T("edit.save"),
      otherVerb = existing and T("edit.delete") or nil,
    }

    if result == "other" and existing then
      if LrDialogs.confirm(T("edit.deleteConfirm", existing.name), nil, T("edit.delete")) ~= "ok" then
        return name
      end
      local changed = Presets.copy(store)
      Presets.remove(changed, kind, existing.name)
      local ok, err = Store.commit(store, changed)
      if not ok then
        LrDialogs.message("Edgeprint", tostring(err), "critical")
        return name
      end
      return ""
    end
    if result ~= "ok" then return name end

    local preset = {}
    for _, field in ipairs(Presets.FIELDS[kind]) do preset[field] = props[field] end
    local changed = Presets.copy(store)
    local saved, err = Presets.put(changed, kind, preset, existing and existing.name or nil)
    if not saved then
      LrDialogs.message("Edgeprint", tostring(err), "warning")
      return name
    end
    local ok, saveErr = Store.commit(store, changed)
    if not ok then
      LrDialogs.message("Edgeprint", tostring(saveErr), "critical")
      return name
    end
    return saved.name
  end)
end

return PresetEditor
