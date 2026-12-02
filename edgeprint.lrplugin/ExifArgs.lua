--[[
Turns a write request into exiftool arguments. Plain Lua 5.1, no Lightroom APIs.

A request is:
  {
    lens    = { model, make, serial, focalLength, focal35, maxAperture } or nil,
    shot    = { fNumber = "2.8", exposureTime = "1/125" } or nil,
    body    = { make, model } or nil,
    film    = { name, make, stock, iso } or nil,
    roll    = { ei, developer, devTime } or nil,
    scanner = { name, make, model } or nil,
  }

ExifArgs.build(request) returns (args, errors). `args` holds one exiftool argument per entry,
ready for an argfile (`-@`): no shell quoting is involved. Empty fields produce no argument,
so existing values in the file stay. `errors` lists human-readable validation problems;
callers must not write when it is non-empty.
]]

local I18n = require "I18n"
local Text = require "Text"

local ExifArgs = {}

local T = I18n.t
-- Argfiles are line based, so every value goes through clean (no line breaks).
local clean, isBlank = Text.clean, Text.blank

--- "35", "1.4", "0.3333" (at most four decimals, no trailing zeros).
function ExifArgs.formatNumber(n)
  if n % 1 == 0 then return string.format("%d", n) end
  return (string.format("%.4f", n):gsub("0+$", ""):gsub("%.$", ""))
end
local formatNumber = ExifArgs.formatNumber

--- Parses a positive number written the way photographers write it:
--- "1.4", "f/1.4", "F1.4", "1,4", "35mm", "35 mm".
function ExifArgs.parsePositive(s)
  local t = clean(s):lower():gsub(",", ".")
  t = t:gsub("^f%s*/?%s*", ""):gsub("%s*mm$", "")
  if not t:match("^%d*%.?%d+$") then return nil end
  local n = tonumber(t)
  if not n or n <= 0 then return nil end
  return n
end

--- Parses a shutter speed: "1/125", "1/125s", "0.5", "2", "2s", '2"'.
--- Returns the canonical exiftool value ("1/125", "2") or nil.
function ExifArgs.parseExposure(s)
  local t = clean(s):lower():gsub('%s*[s"]$', ""):gsub("%s*sec$", "")
  local num, den = t:match("^(%d+)%s*/%s*(%d+)$")
  if num then
    num, den = tonumber(num), tonumber(den)
    if num <= 0 or den <= 0 then return nil end
    return formatNumber(num) .. "/" .. formatNumber(den)
  end
  local n = ExifArgs.parsePositive(t)
  if not n then return nil end
  return formatNumber(n)
end

local function addText(args, tag, value)
  local v = clean(value)
  if v ~= "" then args[#args + 1] = "-" .. tag .. "=" .. v end
end

local function addNumber(args, errors, tag, value, label)
  if isBlank(value) then return nil end
  local n = ExifArgs.parsePositive(value)
  if not n then
    errors[#errors + 1] = T("error.notNumber", T(label), clean(value))
    return nil
  end
  args[#args + 1] = "-" .. tag .. "=" .. formatNumber(n)
  return n
end

--- Text for EXIF UserComment, e.g. "Film: Kodak Portra 400; EI: 800; Scanner: Nikon Z6".
--- Returns "" when there is nothing to say.
function ExifArgs.userComment(request)
  local parts = {}
  local film = request.film
  if film and not isBlank(film.name) then parts[#parts + 1] = "Film: " .. clean(film.name) end
  local roll = request.roll or {}
  if not isBlank(roll.ei) then parts[#parts + 1] = "EI: " .. clean(roll.ei) end
  local dev = clean(roll.developer)
  if not isBlank(roll.devTime) then
    dev = dev == "" and clean(roll.devTime) or (dev .. ", " .. clean(roll.devTime))
  end
  if dev ~= "" then parts[#parts + 1] = "Developer: " .. dev end
  local scanner = request.scanner
  if scanner and not isBlank(scanner.name) then parts[#parts + 1] = "Scanner: " .. clean(scanner.name) end
  return table.concat(parts, "; ")
end

function ExifArgs.build(request)
  local args, errors = {}, {}
  request = request or {}

  local lens = request.lens
  if lens then
    if isBlank(lens.model) then
      errors[#errors + 1] = T("error.lensModelEmpty")
    else
      addText(args, "LensModel", lens.model)
      addText(args, "XMP-aux:Lens", lens.model)
    end
    -- Bodies like the Leica M10 write their own make here even for uncoded lenses,
    -- so a preset without a make clears the tag instead of leaving a wrong one.
    if isBlank(lens.make) then
      args[#args + 1] = "-LensMake="
    else
      addText(args, "LensMake", lens.make)
    end
    addText(args, "LensSerialNumber", lens.serial)
    local focal = addNumber(args, errors, "FocalLength", lens.focalLength, "field.focalLength")
    addNumber(args, errors, "FocalLengthIn35mmFormat", lens.focal35, "field.focal35")
    local maxAp = addNumber(args, errors, "MaxApertureValue", lens.maxAperture, "field.maxAperture")
    if focal and maxAp then
      local f, a = formatNumber(focal), formatNumber(maxAp)
      args[#args + 1] = string.format("-LensInfo=%s %s %s %s", f, f, a, a)
    end
  end

  local shot = request.shot or {}
  if not isBlank(shot.fNumber) then
    local n = ExifArgs.parsePositive(shot.fNumber)
    if n then
      args[#args + 1] = "-FNumber=" .. formatNumber(n)
      args[#args + 1] = "-ApertureValue=" .. formatNumber(n)
    else
      errors[#errors + 1] = T("error.notNumber", T("dialog.fNumber"), clean(shot.fNumber))
    end
  end
  if not isBlank(shot.exposureTime) then
    local e = ExifArgs.parseExposure(shot.exposureTime)
    if e then
      args[#args + 1] = "-ExposureTime=" .. e
    else
      errors[#errors + 1] = T("error.notShutter", clean(shot.exposureTime))
    end
  end

  local body = request.body
  if body then
    addText(args, "Make", body.make)
    addText(args, "Model", body.model)
  end

  local film = request.film
  if film then
    addNumber(args, errors, "ISO", film.iso, "field.iso")
  end
  local roll = request.roll or {}
  addNumber(args, errors, "ExposureIndex", roll.ei, "film.ei")

  -- UserComment holds film, EI, developer and scanner together, so it is always written
  -- whole, from a chosen film. Without one, a later "EI only" write would wipe the rest.
  local scanner = request.scanner
  local hasRollData = not isBlank(roll.ei) or not isBlank(roll.developer) or not isBlank(roll.devTime)
    or (scanner ~= nil and not isBlank(scanner.name))
  if film and not isBlank(film.name) then
    addText(args, "UserComment", ExifArgs.userComment(request))
  elseif hasRollData then
    errors[#errors + 1] = T("error.filmRequired")
  end

  return args, errors
end

--- The same write for a raw file's .xmp sidecar: every tag goes to its XMP equivalent.
--- "XMP:<tag>" updates the tag in every XMP namespace that already holds it (exifEX and aux both
--- have LensInfo / LensSerialNumber) and creates it in the standard one otherwise. Lightroom does not
--- rewrite exifEX:LensModel on its own saves, so without this the sidecar keeps the old lens.
--- (Lightroom also writes a non-standard exif:LensMake, which exiftool cannot write; Lightroom
--- refreshes it from the catalog on its next save.)
function ExifArgs.sidecarArgs(tagArgs)
  local out = {}
  for _, a in ipairs(tagArgs) do
    local tag, rest = a:match("^%-([^=]+)(=.*)$")
    if not tag then error("not a tag argument: " .. a) end
    if not tag:match("^XMP") then tag = "XMP:" .. tag end
    out[#out + 1] = "-" .. tag .. rest
  end
  return out
end

--- Options that go before the tag arguments in every run.
--- keepBackup = true leaves exiftool's "<file>_original" copies.
function ExifArgs.commonOptions(keepBackup)
  local opts = { "-charset", "filename=utf8", "-m" }
  -- _in_place copies the new data back into the original file, so Finder tags, extended
  -- attributes and the creation date stay. (-overwrite_original renames a new file over the
  -- original and drops them.)
  if not keepBackup then opts[#opts + 1] = "-overwrite_original_in_place" end
  return opts
end

--- Full argfile text: options, tag arguments, then one file path per line.
--- `okListPath`, when given, makes exiftool list the files it updated or left unchanged
--- (-efile10 = 8 updated + 2 unchanged), so failures are known per file.
function ExifArgs.argfile(tagArgs, paths, keepBackup, okListPath)
  local lines = ExifArgs.commonOptions(keepBackup)
  if okListPath then
    if okListPath:find("[\r\n]") then error("list path contains a line break: " .. okListPath) end
    lines[#lines + 1] = "-efile10"
    lines[#lines + 1] = okListPath
  end
  for _, a in ipairs(tagArgs) do lines[#lines + 1] = a end
  for _, p in ipairs(paths) do
    if p:find("[\r\n]") then error("file path contains a line break: " .. p) end
    lines[#lines + 1] = p
  end
  return table.concat(lines, "\n") .. "\n"
end

--- Human-readable preview, as one would type it in a terminal.
function ExifArgs.preview(exiftoolPath, tagArgs)
  local function q(s)
    if s:match("^[%w%-%./:=_]+$") then return s end
    return "'" .. s:gsub("'", "'\\''") .. "'"
  end
  local parts = { q(exiftoolPath or "exiftool") }
  for _, a in ipairs(tagArgs) do parts[#parts + 1] = q(a) end
  parts[#parts + 1] = "<files>"
  return table.concat(parts, " ")
end

return ExifArgs
