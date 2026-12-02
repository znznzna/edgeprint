--[[
Small text and file helpers shared by the other modules. Plain Lua 5.1, no Lightroom APIs.
]]

local Text = {}

--- One line, trimmed: line breaks and other control characters become spaces
--- (argfiles and edit fields are line based).
function Text.clean(s)
  if s == nil then return "" end
  return (tostring(s):gsub("%c+", " "):gsub("^%s+", ""):gsub("%s+$", ""))
end

--- Like clean, and runs of spaces become one ("  Planar  50mm " -> "Planar 50mm").
function Text.squash(s)
  return (Text.clean(s):gsub("%s%s+", " "))
end

function Text.blank(s)
  return Text.clean(s) == ""
end

--- Whole file as text, or nil when it cannot be opened.
function Text.readFile(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local text = f:read("*a")
  f:close()
  return text
end

return Text
