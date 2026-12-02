--[[
Presets as editable table rows, for the preset manager. Plain Lua 5.1, no Lightroom APIs.

A row is { id = n, delete = bool, <field> = "<text>", ... } with every field as a string.
Rows come back from the dialog in the same shape; fromRows turns them into a preset list
and reports problems so the dialog can be shown again with the user's input kept.
]]

local ExifArgs = require "ExifArgs"
local I18n = require "I18n"
local Presets = require "Presets"
local Text = require "Text"

local PresetTable = {}

PresetTable.BLANK_ROWS = 5

-- Fields that must be a positive number when filled in.
PresetTable.NUMERIC = {
  lenses = { focalLength = true, focal35 = true, maxAperture = true },
  films = { iso = true },
}

local function text(v)
  if v == nil then return "" end
  return tostring(v)
end

--- Rows for one kind: every preset grouped by make, then BLANK_ROWS empty rows for new ones.
function PresetTable.toRows(store, kind)
  local rows = {}
  for _, g in ipairs(Presets.grouped(store, kind)) do
    for _, p in ipairs(g.presets) do
      local row = { id = #rows + 1, delete = false }
      for _, f in ipairs(Presets.FIELDS[kind]) do row[f] = text(p[f]) end
      rows[#rows + 1] = row
    end
  end
  for i = 1, PresetTable.BLANK_ROWS do
    local row = { id = #store[kind] + i, delete = false, blank = true }
    for _, f in ipairs(Presets.FIELDS[kind]) do row[f] = "" end
    rows[#rows + 1] = row
  end
  return rows
end

local function isEmptyRow(kind, row)
  for _, f in ipairs(Presets.FIELDS[kind]) do
    if text(row[f]):match("%S") then return false end
  end
  return true
end

--- Builds the preset list from edited rows. Rows marked delete and rows left empty are dropped.
--- Returns list, problems (problems empty means the list can be saved).
function PresetTable.fromRows(kind, rows)
  local list, problems, seen = {}, {}, {}
  local T = I18n.t
  local numeric = PresetTable.NUMERIC[kind] or {}
  for n, row in ipairs(rows) do
    if not row.delete and not isEmptyRow(kind, row) then
      for field in pairs(numeric) do
        local v = text(row[field])
        if v:match("%S") and not ExifArgs.parsePositive(v) then
          problems[#problems + 1] = T("table.rowProblem", n, T("error.notNumber", T("field." .. field), Text.clean(v)))
        end
      end
      local preset = Presets.sanitize(kind, row)
      if not preset then
        problems[#problems + 1] = T("table.rowProblem", n, T("error.nameEmpty"))
      else
        local key = preset.name:lower()
        if seen[key] then
          problems[#problems + 1] = T("table.rowProblem", n, T("error.exists", preset.name))
        else
          seen[key] = true
          list[#list + 1] = preset
        end
      end
    end
  end
  return list, problems
end

--- Applies edited rows for every kind to a copy of `store`.
--- `rowsByKind` = { lenses = rows, ... }. Returns newStore, problems ({ kind = {...} }), total problem count.
function PresetTable.apply(store, rowsByKind)
  local out = Presets.empty()
  local problems, count = {}, 0
  for _, kind in ipairs(Presets.KINDS) do
    if rowsByKind[kind] then
      local list, p = PresetTable.fromRows(kind, rowsByKind[kind])
      out[kind] = list
      problems[kind] = p
      count = count + #p
    else
      out[kind] = store[kind]
    end
  end
  -- Sort and normalize through the regular loader.
  local clean = Presets.fromTable(out)
  return clean, problems, count
end

return PresetTable
