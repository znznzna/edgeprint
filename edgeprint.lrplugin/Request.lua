--[[
Turns what the user picked in the dialog (preset names + typed values) into a write
request for ExifArgs. Plain Lua 5.1, no Lightroom APIs.

A selection is:
  {
    lens = "<lens preset name>" or "",
    fNumber = "", exposureTime = "",
    filmMode = true/false,          -- body, film, roll and scanner only count when true
    body = "<name>", film = "<name>", scanner = "<name>",
    ei = "", developer = "", devTime = "",
  }
]]

local I18n = require "I18n"
local Presets = require "Presets"
local Text = require "Text"

local Request = {}

local blank = Text.blank

--- Selection key -> preset kind.
Request.SLOTS = { lens = "lenses", body = "bodies", film = "films", scanner = "scanners" }

--- Returns request, problems. `problems` names presets that no longer exist.
function Request.resolve(store, sel)
  sel = sel or {}
  local request, problems = {}, {}

  local function pick(slot)
    local kind, name = Request.SLOTS[slot], sel[slot]
    if blank(name) then return nil end
    local p = Presets.find(store, kind, name)
    if not p then problems[#problems + 1] = I18n.t("error.presetGone", I18n.t("kind." .. kind), name) end
    return p
  end

  request.lens = pick("lens")
  request.shot = { fNumber = sel.fNumber, exposureTime = sel.exposureTime }

  if sel.filmMode then
    request.body = pick("body")
    request.film = pick("film")
    request.scanner = pick("scanner")
    request.roll = { ei = sel.ei, developer = sel.developer, devTime = sel.devTime }
  end

  return request, problems
end

--- True when the request would write nothing at all.
function Request.isEmpty(request, args)
  return #args == 0 and not request.film
end

--- Fields worth remembering for "write the same again".
Request.REMEMBER = { "lens", "fNumber", "exposureTime", "filmMode", "body", "film", "scanner", "ei", "developer", "devTime" }

function Request.remember(sel)
  local out = {}
  for _, k in ipairs(Request.REMEMBER) do out[k] = sel[k] end
  return out
end

return Request
