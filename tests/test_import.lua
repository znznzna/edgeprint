local Import = require "LensTaggerImport"
local Presets = require "Presets"

local t = {}

local function fixture(name)
  local f = assert(io.open(T.root .. "/tests/fixtures/" .. name, "rb"))
  local text = f:read("*a")
  f:close()
  return text
end

function t.helpers()
  T.eq(Import.spaceIso("Portra400"), "Portra 400")
  T.eq(Import.spaceIso("UltraMax400"), "UltraMax 400")
  T.eq(Import.spaceIso("MONOPAN50"), "MONOPAN 50")
  T.eq(Import.spaceIso("HP5"), "HP5")
  T.eq(Import.spaceIso("800T"), "800T")
  T.eq(Import.spaceIso("PANF+ 50"), "PANF+ 50")
  T.eq(Import.stripMake("FUJIFILM", "FUJIFILM400"), "400")
  T.eq(Import.stripMake("CANDIDO", "CANDIDO 800T"), "800T")
  T.eq(Import.stripMake("Kodak", "Kodak"), "Kodak")
  T.eq(Import.bodyModel("M6 / Kodak Portra400"), "M6")
  T.eq(Import.bodyModel(" Perle / Kodak Gold 200"), "Perle")
  T.eq(Import.bodyModel("Charmera"), "Charmera")
  T.eq(Import.matchKey("Delta 400"), Import.matchKey("DELTA400"))
  T.ok(Import.matchKey("HP5") ~= Import.matchKey("HP5+ 400"))
  T.eq(Import.matchKey("大怪獣 ブースカ"), "大怪獣ブースカ")
end

function t.fromPrefsTextSplitsBodiesAndFilms()
  local store, warnings = Import.fromPrefsText(fixture("lenstagger-prefs.txt"))
  T.ok(store, "import failed: " .. table.concat(warnings or {}, ", "))
  T.eq(Presets.names(store, "bodies"), { "CONTAX Aria", "HOLGA 120fn", "Kodak Charmera", "Leica M3", "Leica M6", "PENTAX 6x7", "ZENZA BRONICA S2" })
  -- Portra400 / Portra 400 merge; Delta 400 / DELTA 400 merge; FUJIFILM400 loses its make prefix.
  T.eq(Presets.names(store, "films"), { "FUJIFILM 400", "ILFORD DELTA 400", "ILFORD HP5+", "Kodak Portra 400" })
  local portra = Presets.find(store, "films", "Kodak Portra 400")
  T.eq(portra.stock, "Portra 400")
  T.eq(portra.iso, "400")
  T.eq(Presets.names(store, "scanners"), { "Nikon Z6 + ES-2" })
end

function t.lensPresetsDropShotValues()
  local store = Import.fromPrefsText(fixture("lenstagger-prefs.txt"))
  T.eq(Presets.names(store, "lenses"), { "Built in lens", "Nameless", "Planar 50mm f1.4" })
  local planar = Presets.find(store, "lenses", "Planar 50mm f1.4")
  T.eq(planar, { name = "Planar 50mm f1.4", make = "", model = "Planar 50mm f1.4", focalLength = "50", focal35 = "50", maxAperture = "1.4", serial = "1234567" })
  T.eq(Presets.find(store, "lenses", "Nameless").model, "Only Name 28mm f2.8")
end

function t.ltpresetJson()
  local store = Import.fromLtpresetText('{"Elmar 90mm f4":{"lensmodel":"Elmar 90mm f4","focallength":"90","maxaperture":"4","aperturevalue":"8"}}')
  T.eq(Presets.names(store, "lenses"), { "Elmar 90mm f4" })
  local _, errors = Import.fromLtpresetText("not json")
  T.eq(#errors, 1)
end

function t.prefsParserHasNoAccessToGlobals()
  T.eq(select(2, Import.fromPrefsText("prefs = { x = os.getenv('HOME') }"))[1]:find("attempt to index") ~= nil, true)
  T.eq(Import.parsePrefsText("os.exit(1)"), nil)
  T.eq(Import.parsePrefsText("\27LuaJ prefs ="), nil)
  local _, err = Import.parsePrefsText("prefs = 1")
  T.eq(err, "no prefs table")
end

return t
