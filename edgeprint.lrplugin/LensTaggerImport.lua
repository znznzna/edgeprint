--[[
Converts LensTagger presets into Edgeprint presets. Plain Lua 5.1, no Lightroom APIs.

Sources:
  * LensTagger plugin prefs (a Lua table literal "prefs = { ... }"):
      op_Presets      lens presets   { [name] = { lensname, lensmodel, focallength, ... } }
      op_FilmPresets  film presets   { [name] = { cameramake, cameramodel, filmmake, filmtype, filmiso, scannermake, ... } }
  * a .ltpreset file (JSON, lens presets only, same fields as op_Presets).

LensTagger film presets bundle a body and a film, and the camera model often carries the
film name too ("M6 / Kodak Portra400"). Import splits them into separate body and film
presets and merges spelling variants. Shot values (f-stop, shutter) are dropped.
]]

local Json = require "Json"
local Presets = require "Presets"
local Text = require "Text"

local Import = {}

local trim = Text.squash

--- Key used to decide that two spellings mean the same thing:
--- case and everything except letters and digits are ignored.
function Import.matchKey(s)
  return (trim(s):lower():gsub("[^%w\128-\255]", ""))
end

--- "Portra400" -> "Portra 400", "UltraMax400" -> "UltraMax 400". Leaves "800T", "HP5", "CN100"? -> "CN 100".
--- Only splits when the word has at least two letters before the trailing number,
--- so "HP5" and "FP4" stay as they are.
function Import.spaceIso(stock)
  stock = trim(stock)
  return (stock:gsub("(%a%a+)(%d%d+)$", "%1 %2"))
end

--- Removes a leading make from a stock name: ("FUJIFILM", "FUJIFILM 400") -> "400".
function Import.stripMake(make, stock)
  make, stock = trim(make), trim(stock)
  if make == "" then return stock end
  local lowerStock, lowerMake = stock:lower(), make:lower()
  if lowerStock:sub(1, #lowerMake) == lowerMake then
    local rest = trim(stock:sub(#make + 1))
    if rest ~= "" then return rest end
  end
  return stock
end

--- Camera model without the film part: "M6 / Kodak Portra400" -> "M6".
function Import.bodyModel(model)
  model = trim(model)
  local head = model:match("^(.-)%s*/")
  if head and trim(head) ~= "" then return trim(head) end
  return model
end

local function nonEmpty(s)
  s = trim(s)
  return s ~= "" and s or nil
end

-- Picks one spelling among variants: the most common, then the one with spaces
-- (more readable), then the alphabetically first.
local function pickSpelling(counts)
  local best, bestCount
  for spelling, n in pairs(counts) do
    local better = false
    if not best or n > bestCount then
      better = true
    elseif n == bestCount then
      local s1, s2 = select(2, spelling:gsub(" ", "")), select(2, best:gsub(" ", ""))
      better = s1 > s2 or (s1 == s2 and spelling < best)
    end
    if better then best, bestCount = spelling, n end
  end
  return best
end

-- Collects presets keyed by matchKey(name) and keeps the most common spelling.
local Collector = {}
Collector.__index = Collector

local function newCollector(kind)
  return setmetatable({ kind = kind, groups = {}, order = {} }, Collector)
end

function Collector:add(preset)
  local clean = Presets.sanitize(self.kind, preset)
  if not clean then return end
  local key = Import.matchKey(clean.name)
  if key == "" then return end
  local g = self.groups[key]
  if not g then
    g = { spellings = {}, byName = {}, n = 0 }
    self.groups[key] = g
    self.order[#self.order + 1] = key
  end
  g.n = g.n + 1
  g.spellings[clean.name] = (g.spellings[clean.name] or 0) + 1
  -- Keep the variant with the most filled-in fields for each spelling.
  local prev = g.byName[clean.name]
  local function filled(p)
    local n = 0
    for _, v in pairs(p) do if v ~= "" then n = n + 1 end end
    return n
  end
  if not prev or filled(clean) > filled(prev) then g.byName[clean.name] = clean end
end

function Collector:result()
  local out = {}
  for _, key in ipairs(self.order) do
    local g = self.groups[key]
    out[#out + 1] = g.byName[pickSpelling(g.spellings)]
  end
  return out
end

local function lensFromLensTagger(name, p)
  local model = nonEmpty(p.lensmodel) or nonEmpty(p.lensname) or nonEmpty(p.lenstype) or trim(name)
  return {
    name = trim(name) ~= "" and trim(name) or model,
    model = model,
    focalLength = trim(p.focallength),
    focal35 = trim(p.focal35),
    maxAperture = trim(p.maxaperture),
    serial = trim(p.lensserial),
  }
end

-- Sorted keys so the import order (and the chosen spelling on ties) is stable.
local function sortedPairs(t)
  local keys = {}
  for k in pairs(t) do if type(k) == "string" then keys[#keys + 1] = k end end
  table.sort(keys)
  local i = 0
  return function()
    i = i + 1
    local k = keys[i]
    if k ~= nil then return k, t[k] end
  end
end

--- Builds an Edgeprint store from LensTagger data.
--- `lensPresets` and `filmPresets` are name -> fields tables (either may be nil).
function Import.convert(lensPresets, filmPresets)
  local lenses = newCollector("lenses")
  local bodies = newCollector("bodies")
  local films = newCollector("films")
  local scanners = newCollector("scanners")

  for name, p in sortedPairs(lensPresets or {}) do
    if type(p) == "table" then lenses:add(lensFromLensTagger(name, p)) end
  end

  for _, p in sortedPairs(filmPresets or {}) do
    if type(p) == "table" then
      local make = trim(p.cameramake)
      local model = Import.bodyModel(p.cameramodel)
      if model == "" then model = make end
      if make ~= "" or model ~= "" then
        bodies:add({ make = make, model = model })
      end

      local filmMake = trim(p.filmmake)
      local stock = Import.spaceIso(Import.stripMake(filmMake, p.filmtype))
      local iso = trim(p.filmiso)
      if filmMake ~= "" or stock ~= "" then
        films:add({ make = filmMake, stock = stock, iso = iso })
      end

      if nonEmpty(p.scannermake) or nonEmpty(p.scannermodel) then
        scanners:add({ make = trim(p.scannermake), model = trim(p.scannermodel) })
      end
    end
  end

  return Presets.fromTable({
    version = Presets.VERSION,
    lenses = lenses:result(),
    bodies = bodies:result(),
    films = films:result(),
    scanners = scanners:result(),
  })
end

--- Parses LensTagger's prefs text ("prefs = { ... }") without giving it any functions.
function Import.parsePrefsText(text)
  if type(text) ~= "string" or not text:find("prefs%s*=") then
    return nil, "not LensTagger prefs"
  end
  -- loadstring also accepts precompiled bytecode; only ever run source text.
  if text:byte(1) == 27 then return nil, "not LensTagger prefs" end
  local loader = loadstring or load
  local chunk, err = loader(text, "=LensTagger prefs")
  if not chunk then return nil, err end
  local env = {}
  if setfenv then setfenv(chunk, env) end
  local ok, runErr = pcall(chunk)
  if not ok then return nil, runErr end
  if type(env.prefs) ~= "table" then return nil, "no prefs table" end
  return env.prefs
end

function Import.fromPrefsText(text)
  local prefs, err = Import.parsePrefsText(text)
  if not prefs then return nil, { err } end
  return Import.convert(prefs.op_Presets, prefs.op_FilmPresets)
end

function Import.fromLtpresetText(text)
  local ok, t = pcall(Json.decode, text)
  if not ok or type(t) ~= "table" then return nil, { "not a LensTagger .ltpreset file" } end
  return Import.convert(t, nil)
end

return Import
