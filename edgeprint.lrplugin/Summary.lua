--[[
Short texts shown in the dialog. Plain Lua 5.1, no Lightroom APIs.
]]

local I18n = require "I18n"
local ExifArgs = require "ExifArgs"
local Text = require "Text"

local Summary = {}

local T = I18n.t
local blank, clean = Text.blank, Text.clean

local function num(s)
  local n = ExifArgs.parsePositive(s)
  return n and ExifArgs.formatNumber(n) or clean(s)
end

--- "35mm · 35mm in 35mm · max f/1.4 · S/N 123" (empty parts left out).
function Summary.lens(lens)
  if not lens then return "" end
  local parts = {}
  if not blank(lens.focalLength) then parts[#parts + 1] = T("lens.focal", num(lens.focalLength)) end
  if not blank(lens.focal35) and num(lens.focal35) ~= num(lens.focalLength) then
    parts[#parts + 1] = T("lens.focal35", num(lens.focal35))
  end
  if not blank(lens.maxAperture) then parts[#parts + 1] = T("lens.maxAperture", num(lens.maxAperture)) end
  if not blank(lens.serial) then parts[#parts + 1] = T("lens.serial", clean(lens.serial)) end
  return table.concat(parts, " · ")
end

--- One value for a set of photos: the value if all agree, "(mixed)", or "(not set)".
function Summary.common(values)
  local first, mixed = nil, false
  for i, v in ipairs(values) do
    v = v or ""
    if i == 1 then first = v elseif v ~= first then mixed = true break end
  end
  if mixed then return T("dialog.mixed") end
  if blank(first) then return T("dialog.notSet") end
  return first
end

function Summary.header(count, currentLenses)
  local sel = count == 1 and T("dialog.selected1") or T("dialog.selected", count)
  return sel .. "  ·  " .. T("dialog.currentLens", Summary.common(currentLenses))
end

function Summary.writeButton(count)
  return count == 1 and T("dialog.write1") or T("dialog.write", count)
end

--- "Leica M6 · Kodak Portra 400 · EI 800 · Nikon Z6" or the "not a film photo" text.
function Summary.film(sel)
  if not sel.filmMode then return T("dialog.filmNone") end
  local parts = {}
  for _, k in ipairs({ "body", "film" }) do
    if not blank(sel[k]) then parts[#parts + 1] = sel[k] end
  end
  if not blank(sel.ei) then parts[#parts + 1] = "EI " .. clean(sel.ei) end
  local dev = clean(sel.developer)
  if not blank(sel.devTime) then dev = dev == "" and clean(sel.devTime) or (dev .. " " .. clean(sel.devTime)) end
  if dev ~= "" then parts[#parts + 1] = dev end
  if not blank(sel.scanner) then parts[#parts + 1] = sel.scanner end
  if #parts == 0 then return T("dialog.filmNone") end
  return table.concat(parts, " · ")
end

return Summary
