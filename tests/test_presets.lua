local I18n = require "I18n"
local Presets = require "Presets"

local t = {}

function t.joinName()
  T.eq(Presets.joinName("Leica", "M6"), "Leica M6")
  T.eq(Presets.joinName("Fake Leica", "Fake Leica"), "Fake Leica")
  T.eq(Presets.joinName("MINOLTA", "Minolta Autocord"), "Minolta Autocord")
  T.eq(Presets.joinName("", "Charmera"), "Charmera")
  T.eq(Presets.joinName("Kodak", ""), "Kodak")
end

function t.sanitizeDropsUnknownFieldsAndNamesBlankOnes()
  local p = Presets.sanitize("lenses", { model = "  Planar  50mm  f1.4 ", aperturevalue = "2", exposuretime = "1/60" })
  T.eq(p.name, "Planar 50mm f1.4")
  T.eq(p.aperturevalue, nil)
  T.eq(p.exposuretime, nil)
  T.eq(Presets.sanitize("bodies", { make = " ", model = "" }), nil)
  T.eq(Presets.sanitize("lenses", { name = "Elmar 90" }).model, "Elmar 90", "name-only lens gets a model")
  T.eq(Presets.sanitize("films", { make = "FUJIFILM", stock = "", iso = "400" }).name, "FUJIFILM 400")
  T.raises(function() Presets.sanitize("nope", {}) end, "unknown preset kind")
end

function t.fromTableSortsAndDropsDuplicates()
  local store, warnings = Presets.fromTable({
    lenses = { { name = "b" }, { name = "A", model = "A" }, { name = "B", model = "dup" } },
  })
  T.eq(Presets.names(store, "lenses"), { "A", "b" })
  T.eq(#warnings, 1)
  T.eq(#store.films, 0)
end

function t.newerFileVersionWarns()
  local _, warnings = Presets.fromTable({ version = 99 })
  T.eq(#warnings, 1)
end

function t.decodeBrokenFile()
  local store, errors = Presets.decode("{ not json")
  T.eq(store, nil)
  T.eq(#errors, 1)
end

function t.putFindRemove()
  local store = Presets.empty()
  T.ok(Presets.put(store, "bodies", { make = "Leica", model = "M6" }))
  T.eq(Presets.find(store, "bodies", "leica m6").name, "Leica M6")
  local _, err = Presets.put(store, "bodies", { name = "LEICA M6" })
  T.ok(err and err:find("already exists"), "duplicate must be refused")

  -- Rename keeps one entry.
  T.ok(Presets.put(store, "bodies", { name = "Leica M6 (black)", make = "Leica", model = "M6" }, "Leica M6"))
  T.eq(Presets.names(store, "bodies"), { "Leica M6 (black)" })
  -- Saving under the same name with different case is a rename, not a duplicate.
  T.ok(Presets.put(store, "bodies", { name = "LEICA M6 (black)" }, "Leica M6 (black)"))
  T.eq(Presets.names(store, "bodies"), { "LEICA M6 (black)" })

  T.ok(Presets.remove(store, "bodies", "LEICA M6 (black)"))
  T.ok(not Presets.remove(store, "bodies", "gone"))
  T.eq(#store.bodies, 0)
end

function t.mergeSkipsExisting()
  local store = Presets.empty()
  Presets.put(store, "films", { make = "Kodak", stock = "Portra 400", iso = "400" })
  local incoming = Presets.fromTable({ films = { { name = "kodak portra 400" }, { make = "ILFORD", stock = "HP5 Plus" } } })
  local counts = Presets.merge(store, incoming)
  T.eq(counts.films, { added = 1, skipped = 1 })
  T.eq(Presets.names(store, "films"), { "ILFORD HP5 Plus", "Kodak Portra 400" })
end

function t.loadSaveRoundTrip()
  local files = {}
  local io = {
    read = function(p) return files[p] end,
    write = function(p, text) files[p] = text return true end,
  }
  local store = Presets.load("/x.json", io)
  T.eq(#store.lenses, 0)
  Presets.put(store, "lenses", { model = "Elmar 90mm f4", focalLength = "90", maxAperture = "4" })
  T.ok(Presets.save("/x.json", store, io))
  local back = Presets.load("/x.json", io)
  T.eq(back.lenses[1], { name = "Elmar 90mm f4", make = "", model = "Elmar 90mm f4", focalLength = "90", focal35 = "", maxAperture = "4", serial = "" })
end

function t.groupedByMakeWithNoMakeLast()
  local store = Presets.empty()
  Presets.put(store, "lenses", { make = "Voigtländer", model = "Nokton 40mm f1.4" })
  Presets.put(store, "lenses", { model = "Simera 35mm f1.4" })
  Presets.put(store, "lenses", { make = "Leica", model = "Summicron 50mm f2" })
  Presets.put(store, "lenses", { make = "LEICA ", model = "Elmar 90mm f4" })
  local groups = Presets.grouped(store, "lenses")
  T.eq(#groups, 3)
  T.eq(groups[1].make, "LEICA", "makes differing in case share a group")
  T.eq(#groups[1].presets, 2)
  T.eq(groups[1].presets[1].name, "Elmar 90mm f4", "name order inside a group")
  T.eq(groups[2].make, "Voigtländer")
  T.eq(groups[3].make, "")
end

function t.menuItemsHeadOnlyWhenMakesDiffer()
  I18n.setLanguage("en")
  local none = { title = "none", value = "" }
  local store = Presets.empty()
  Presets.put(store, "bodies", { make = "Leica", model = "M6" })
  Presets.put(store, "bodies", { make = "Leica", model = "M3" })
  T.eq(Presets.menuItems(store, "bodies", none), {
    none, { title = "Leica M3", value = "Leica M3" }, { title = "Leica M6", value = "Leica M6" },
  }, "one make needs no headings")

  Presets.put(store, "bodies", { name = "Holga" })
  local items = Presets.menuItems(store, "bodies", none)
  T.eq(#items, 1 + 2 * 2 + 3)
  T.eq(items[2], { separator = true })
  T.eq(items[3].title, "▼ Leica")
  T.ok(Presets.isHeading(items[3].value))
  T.eq(items[7].title, "▼ No make")
  T.eq(items[8].value, "Holga")
  T.ok(not Presets.isHeading("Holga") and not Presets.isHeading(""))
  T.ok(not Presets.find(store, "bodies", items[3].value), "a heading never names a preset")
end

function t.copyIsIndependent()
  local store = Presets.empty()
  Presets.put(store, "lenses", { model = "Elmar 90mm f4" })
  local copy = Presets.copy(store)
  Presets.put(copy, "lenses", { model = "Summar 50mm f2" })
  Presets.remove(copy, "lenses", "Elmar 90mm f4")
  T.eq(Presets.names(store, "lenses"), { "Elmar 90mm f4" })
  T.eq(Presets.names(copy, "lenses"), { "Summar 50mm f2" })
end

return t
