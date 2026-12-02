--[[
Preset store: lenses, bodies, films and scanners, kept separately and combined at write time.
Plain Lua 5.1, no Lightroom APIs. File access is passed in, so tests run without Lightroom.

Shape (also the JSON file layout):
  { version = 1, lenses = {...}, bodies = {...}, films = {...}, scanners = {...} }
Every preset has a unique, non-empty `name` within its kind.
]]

local I18n = require "I18n"
local Json = require "Json"
local Text = require "Text"

local Presets = {}

Presets.VERSION = 1

Presets.KINDS = { "lenses", "bodies", "films", "scanners" }

-- Fields each kind keeps. Anything else is dropped on load, so shot values or
-- LensTagger leftovers can never sneak back into a preset.
Presets.FIELDS = {
  lenses = { "name", "make", "model", "focalLength", "focal35", "maxAperture", "serial" },
  bodies = { "name", "make", "model" },
  films = { "name", "make", "stock", "iso" },
  scanners = { "name", "make", "model" },
}

local trim = Text.squash

--- Display name built from parts, without repeating the make
--- ("Leica" + "M6" -> "Leica M6", "Fake Leica" + "Fake Leica" -> "Fake Leica").
function Presets.joinName(make, rest)
  make, rest = trim(make), trim(rest)
  if make == "" then return rest end
  if rest == "" then return make end
  if rest:lower():sub(1, #make) == make:lower() then return rest end
  return make .. " " .. rest
end

function Presets.defaultName(kind, p)
  if kind == "lenses" then return trim(p.model) end
  if kind == "films" then
    local name = Presets.joinName(p.make, p.stock)
    if trim(p.stock) == "" and trim(p.iso) ~= "" then
      name = trim(name .. " " .. trim(p.iso))
    end
    return name
  end
  return Presets.joinName(p.make, p.model)
end

--- Copies only the known fields, trimmed. Returns nil for a preset that has no usable name.
function Presets.sanitize(kind, p)
  local fields = Presets.FIELDS[kind]
  if not fields then error("unknown preset kind: " .. tostring(kind)) end
  local out = {}
  for _, f in ipairs(fields) do
    local v = p[f]
    if type(v) == "number" then
      out[f] = v
    else
      out[f] = trim(v)
    end
  end
  if out.name == "" then out.name = Presets.defaultName(kind, out) end
  -- A lens is written by its model; a lens saved with only a name uses the name.
  if kind == "lenses" and out.model == "" then out.model = out.name end
  if out.name == "" then return nil end
  return out
end

function Presets.empty()
  local store = { version = Presets.VERSION }
  for _, kind in ipairs(Presets.KINDS) do store[kind] = {} end
  return store
end

local function sortKind(list)
  table.sort(list, function(a, b)
    local la, lb = a.name:lower(), b.name:lower()
    if la == lb then return a.name < b.name end
    return la < lb
  end)
end

--- Builds a clean store from decoded JSON (or any table). Duplicate names keep the first one.
--- Returns store, warnings.
function Presets.fromTable(t)
  local store = Presets.empty()
  local warnings = {}
  if type(t) ~= "table" then return store, { I18n.t("error.presetFileBroken") } end
  if type(t.version) == "number" and t.version > Presets.VERSION then
    warnings[#warnings + 1] = I18n.t("error.presetFileNewer", t.version)
  end
  for _, kind in ipairs(Presets.KINDS) do
    local seen = {}
    for _, p in ipairs(type(t[kind]) == "table" and t[kind] or {}) do
      local clean = type(p) == "table" and Presets.sanitize(kind, p) or nil
      if clean then
        local key = clean.name:lower()
        if seen[key] then
          warnings[#warnings + 1] = I18n.t("error.duplicate", I18n.t("kind." .. kind), clean.name)
        else
          seen[key] = true
          store[kind][#store[kind] + 1] = clean
        end
      end
    end
    sortKind(store[kind])
  end
  return store, warnings
end

function Presets.decode(text)
  local ok, t = pcall(Json.decode, text)
  if not ok then return nil, { I18n.t("error.presetFileBroken") .. "\n" .. tostring(t) } end
  return Presets.fromTable(t)
end

function Presets.encode(store)
  return Json.encode(store, true) .. "\n"
end

--- A separate store with the same presets, to edit before saving.
function Presets.copy(store)
  return (Presets.fromTable(store))
end

function Presets.find(store, kind, name)
  if not name or name == "" then return nil end
  for i, p in ipairs(store[kind]) do
    if p.name == name then return p, i end
  end
  local lower = name:lower()
  for i, p in ipairs(store[kind]) do
    if p.name:lower() == lower then return p, i end
  end
  return nil
end

function Presets.names(store, kind)
  local out = {}
  for i, p in ipairs(store[kind]) do out[i] = p.name end
  return out
end

--- Presets grouped by make: { { make = "Leica", presets = {...} }, ... }.
--- Makes compare ignoring case and spaces, are sorted by name, and presets without a make come last
--- (their group has make = ""). Within a group the store's name order is kept.
function Presets.grouped(store, kind)
  local groups, byKey = {}, {}
  for _, p in ipairs(store[kind]) do
    local make = trim(p.make)
    local key = make:lower():gsub("%s", "")
    local g = byKey[key]
    if not g then
      g = { make = make, key = key, presets = {} }
      byKey[key] = g
      groups[#groups + 1] = g
    end
    g.presets[#g.presets + 1] = p
  end
  table.sort(groups, function(a, b)
    if (a.key == "") ~= (b.key == "") then return b.key == "" end
    return a.key < b.key
  end)
  for _, g in ipairs(groups) do g.key = nil end
  return groups
end

-- Value of a make heading in a popup. Never a preset name: Text.clean turns control characters into spaces.
Presets.HEADING = "\1heading"

function Presets.isHeading(value)
  return type(value) == "string" and value:sub(1, #Presets.HEADING) == Presets.HEADING
end

--- Popup items: `first` (the "none" item), then the presets. When the presets have different makes
--- (no make counts as one), each make
--- gets a separator and a heading item; picking a heading is undone by the dialog.
function Presets.menuItems(store, kind, first)
  local list = { first }
  local groups = Presets.grouped(store, kind)
  local headed = #groups > 1
  for i, g in ipairs(groups) do
    if headed then
      list[#list + 1] = { separator = true }
      local make = g.make ~= "" and g.make or I18n.t("dialog.noMake")
      list[#list + 1] = { title = I18n.t("dialog.makeHeading", make), value = Presets.HEADING .. i }
    end
    for _, p in ipairs(g.presets) do
      list[#list + 1] = { title = p.name, value = p.name }
    end
  end
  return list
end

--- Adds or replaces a preset. `oldName` renames an existing preset.
--- Returns the stored preset, or nil and an error message.
function Presets.put(store, kind, preset, oldName)
  local clean = Presets.sanitize(kind, preset)
  if not clean then return nil, I18n.t("error.nameEmpty") end
  local existing, existingIndex = Presets.find(store, kind, clean.name)
  local _, oldIndex = Presets.find(store, kind, oldName)
  if existing and existingIndex ~= oldIndex then
    return nil, I18n.t("error.exists", existing.name)
  end
  if oldIndex then
    store[kind][oldIndex] = clean
  else
    store[kind][#store[kind] + 1] = clean
  end
  sortKind(store[kind])
  return clean
end

function Presets.remove(store, kind, name)
  local _, i = Presets.find(store, kind, name)
  if i then table.remove(store[kind], i) end
  return i ~= nil
end

--- Merges `incoming` into `store`. Presets whose name already exists are skipped.
--- Returns counts { added = n, skipped = n } per kind.
function Presets.merge(store, incoming)
  local counts = {}
  for _, kind in ipairs(Presets.KINDS) do
    local c = { added = 0, skipped = 0 }
    for _, p in ipairs(incoming[kind] or {}) do
      if Presets.find(store, kind, p.name) then
        c.skipped = c.skipped + 1
      elseif Presets.put(store, kind, p) then
        c.added = c.added + 1
      end
    end
    counts[kind] = c
  end
  return counts
end

-- File access ------------------------------------------------------------------

--- io = { read = function(path) -> text|nil, write = function(path, text) -> ok, err }
function Presets.load(path, io)
  local text = io.read(path)
  if not text then return Presets.empty(), {} end
  return Presets.decode(text)
end

function Presets.save(path, store, io)
  return io.write(path, Presets.encode(store))
end

return Presets
