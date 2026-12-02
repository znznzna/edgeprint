local Presets = require "Presets"
local Request = require "Request"
local ExifArgs = require "ExifArgs"

local t = {}

local function store()
  local s = Presets.empty()
  Presets.put(s, "lenses", { model = "Simera 35mm f1.4", focalLength = "35", maxAperture = "1.4" })
  Presets.put(s, "bodies", { make = "Leica", model = "M6" })
  Presets.put(s, "films", { make = "Kodak", stock = "Portra 400", iso = "400" })
  return s
end

function t.filmFieldsOnlyCountInFilmMode()
  local sel = { lens = "Simera 35mm f1.4", body = "Leica M6", film = "Kodak Portra 400", ei = "800", filmMode = false }
  local req, problems = Request.resolve(store(), sel)
  T.eq(problems, {})
  T.eq(req.lens.model, "Simera 35mm f1.4")
  T.eq(req.body, nil)
  T.eq(req.film, nil)
  T.notContains(ExifArgs.build(req), "^%-Model=", "body must not be written outside film mode")

  sel.filmMode = true
  req = Request.resolve(store(), sel)
  T.eq(req.body.model, "M6")
  T.eq(req.roll.ei, "800")
end

function t.missingPresetsAreReported()
  local req, problems = Request.resolve(store(), { lens = "Gone 50mm", filmMode = true, film = "Gone Film" })
  T.eq(req.lens, nil)
  T.eq(#problems, 2)
end

function t.isEmpty()
  local req = Request.resolve(store(), { lens = "" })
  T.ok(Request.isEmpty(req, ExifArgs.build(req)))
  req = Request.resolve(store(), { filmMode = true, film = "Kodak Portra 400" })
  T.ok(not Request.isEmpty(req, ExifArgs.build(req)))
end

function t.rememberKeepsOnlyKnownKeys()
  local r = Request.remember({ lens = "x", fNumber = "2", junk = true })
  T.eq(r.lens, "x")
  T.eq(r.junk, nil)
end

return t
