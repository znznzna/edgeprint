local I18n = require "I18n"
local Presets = require "Presets"
local PresetTable = require "PresetTable"

local t = {}

local function store()
  local s = Presets.empty()
  Presets.put(s, "lenses", { model = "Simera 35mm f1.4", focalLength = "35", maxAperture = "1.4" })
  Presets.put(s, "lenses", { model = "Elmar 90mm f4", focalLength = 90, maxAperture = 4 })
  Presets.put(s, "films", { make = "Kodak", stock = "Portra 400", iso = "400" })
  return s
end

function t.rowsHaveEveryPresetPlusBlankRows()
  local rows = PresetTable.toRows(store(), "lenses")
  T.eq(#rows, 2 + PresetTable.BLANK_ROWS)
  T.eq(rows[1].name, "Elmar 90mm f4")
  T.eq(rows[1].focalLength, "90", "numbers become text for edit fields")
  T.ok(rows[3].blank)
  T.eq(rows[3].model, "")
end

function t.unchangedRowsGiveTheSameStore()
  local s = store()
  local rows = {}
  for _, kind in ipairs(Presets.KINDS) do rows[kind] = PresetTable.toRows(s, kind) end
  local out, _, count = PresetTable.apply(s, rows)
  T.eq(count, 0)
  T.eq(Presets.names(out, "lenses"), Presets.names(s, "lenses"))
  T.eq(Presets.names(out, "films"), { "Kodak Portra 400" })
end

function t.editDeleteAndAddInOnePass()
  local s = store()
  local rows = PresetTable.toRows(s, "lenses")
  rows[1].make = "Leica"                -- edit Elmar
  rows[2].delete = true                 -- delete Simera
  rows[3].model = "APO-ULTRON 90mm f2"  -- add in a blank row
  rows[3].maxAperture = "2"
  local list, problems = PresetTable.fromRows("lenses", rows)
  T.eq(problems, {})
  T.eq(#list, 2)
  T.eq(list[1].make, "Leica")
  T.eq(list[2].name, "APO-ULTRON 90mm f2", "blank name is filled from the model")
end

function t.problemsNameTheRow()
  I18n.setLanguage("en")
  local rows = PresetTable.toRows(store(), "lenses")
  rows[1].focalLength = "ninety"
  rows[3].name = "elmar 90MM F4"        -- clashes with row 1 ignoring case
  rows[4].serial = "123"                -- something typed, but no name / model
  local _, problems = PresetTable.fromRows("lenses", rows)
  T.eq(#problems, 3)
  T.ok(problems[1]:find("^row 1: "), problems[1])
  T.ok(problems[2]:find("^row 3: "), problems[2])
  T.ok(problems[3]:find("^row 4: "), problems[3])
end

function t.deletedRowsAreNotChecked()
  local rows = PresetTable.toRows(store(), "lenses")
  rows[1].focalLength = "ninety"
  rows[1].delete = true
  local list, problems = PresetTable.fromRows("lenses", rows)
  T.eq(problems, {})
  T.eq(#list, 1)
end

function t.renameToFreeNameWorks()
  local rows = PresetTable.toRows(store(), "films")
  rows[1].name = "Kodak Portra 400 (pushed)"
  local list, problems = PresetTable.fromRows("films", rows)
  T.eq(problems, {})
  T.eq(list[1].name, "Kodak Portra 400 (pushed)")
end

function t.rowsAreGroupedByMake()
  local s = store()
  Presets.put(s, "lenses", { make = "Zeiss", model = "Biogon 35mm f2" })
  Presets.put(s, "lenses", { make = "Leica", model = "Summaron 35mm f2.8" })
  local rows = PresetTable.toRows(s, "lenses")
  T.eq({ rows[1].name, rows[2].name, rows[3].name, rows[4].name },
    { "Summaron 35mm f2.8", "Biogon 35mm f2", "Elmar 90mm f4", "Simera 35mm f1.4" })
  T.eq(rows[4].id, 4)
end

return t
