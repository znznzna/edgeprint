--[[
Preset manager: every preset of every kind in an editable table, one tab per kind.
Edit cells in place, tick Delete, fill the empty rows at the bottom to add. Save writes all at once.
Must be called from an async task.
]]

local LrBinding = import "LrBinding"
local LrDialogs = import "LrDialogs"
local LrFunctionContext = import "LrFunctionContext"
local LrView = import "LrView"

local I18n = require "I18n"
local Presets = require "Presets"
local PresetTable = require "PresetTable"
local Store = require "Store"

local T = I18n.t
local bind = LrView.bind

local PresetManager = {}

local COLUMN_CHARS = {
  name = 22, make = 12, model = 20, stock = 16,
  focalLength = 5, focal35 = 5, maxAperture = 5, iso = 5, serial = 10,
}

local function key(kind, id, field)
  return kind .. "_" .. id .. "_" .. field
end

local function tableView(f, props, kind, rows)
  local fields = Presets.FIELDS[kind]
  local header = { spacing = f:label_spacing() }
  for _, field in ipairs(fields) do
    header[#header + 1] = f:static_text {
      title = T("field." .. field), size = "small",
      width = LrView.share(kind .. "_col_" .. field),
    }
  end
  header[#header + 1] = f:static_text { title = T("table.delete"), size = "small", width = LrView.share(kind .. "_col_delete") }

  local lines = { spacing = f:label_spacing(), f:row(header) }
  for _, row in ipairs(rows) do
    local cells = { spacing = f:label_spacing() }
    for _, field in ipairs(fields) do
      cells[#cells + 1] = f:edit_field {
        value = bind(key(kind, row.id, field)),
        width_in_chars = COLUMN_CHARS[field] or 12,
        width = LrView.share(kind .. "_col_" .. field),
        immediate = true,
      }
    end
    cells[#cells + 1] = f:checkbox {
      value = bind(key(kind, row.id, "delete")),
      enabled = not row.blank,
      width = LrView.share(kind .. "_col_delete"),
    }
    lines[#lines + 1] = f:row(cells)
  end

  return f:column {
    spacing = f:control_spacing(),
    f:scrolled_view {
      width = 960, height = 420, horizontal_scroller = false,
      f:column(lines),
    },
    f:static_text { title = T("table.hint", PresetTable.BLANK_ROWS), size = "small" },
  }
end

local function readRows(props, kind, rows)
  local out = {}
  for i, row in ipairs(rows) do
    local edited = { id = row.id, delete = props[key(kind, row.id, "delete")] == true }
    for _, field in ipairs(Presets.FIELDS[kind]) do edited[field] = props[key(kind, row.id, field)] or "" end
    out[i] = edited
  end
  return out
end

--- Shows the manager. `store` is updated in place and saved when the user saves.
--- Returns true when something was saved.
function PresetManager.run(store)
  if store.readOnly then
    LrDialogs.message("Edgeprint", T("error.storeReadOnly", Store.path()), "critical")
    return false
  end

  local rowsByKind = {}
  for _, kind in ipairs(Presets.KINDS) do rowsByKind[kind] = PresetTable.toRows(store, kind) end
  local currentTab = "lenses"

  while true do
    local result, edited = LrFunctionContext.callWithContext("Edgeprint.PresetManager", function(context)
      local f = LrView.osFactory()
      local props = LrBinding.makePropertyTable(context)
      for _, kind in ipairs(Presets.KINDS) do
        for _, row in ipairs(rowsByKind[kind]) do
          props[key(kind, row.id, "delete")] = row.delete or false
          for _, field in ipairs(Presets.FIELDS[kind]) do props[key(kind, row.id, field)] = row[field] or "" end
        end
      end
      props.tab = currentTab

      local tabs = { value = bind "tab" }
      for _, kind in ipairs(Presets.KINDS) do
        tabs[#tabs + 1] = f:tab_view_item {
          title = T("kind." .. kind), identifier = kind,
          tableView(f, props, kind, rowsByKind[kind]),
        }
      end

      local r = LrDialogs.presentModalDialog {
        title = T("table.title"),
        contents = f:column { bind_to_object = props, f:tab_view(tabs) },
        actionVerb = T("edit.save"),
        resizable = true,
      }
      local rows = {}
      for _, kind in ipairs(Presets.KINDS) do rows[kind] = readRows(props, kind, rowsByKind[kind]) end
      currentTab = props.tab or currentTab
      return r, rows
    end)

    if result ~= "ok" then return false end
    rowsByKind = edited

    local newStore, problems, count = PresetTable.apply(store, edited)
    if count == 0 then
      local ok, err = Store.commit(store, newStore)
      if not ok then LrDialogs.message("Edgeprint", tostring(err), "critical") end
      return ok
    end

    -- Show what is wrong and reopen with the user's input kept.
    local lines = {}
    for _, kind in ipairs(Presets.KINDS) do
      for _, p in ipairs(problems[kind] or {}) do lines[#lines + 1] = T("kind." .. kind) .. ": " .. p end
    end
    LrDialogs.message(T("table.problems"), table.concat(lines, "\n"), "warning")
    for _, kind in ipairs(Presets.KINDS) do
      if #(problems[kind] or {}) > 0 then currentTab = kind break end
    end
  end
end

return PresetManager
