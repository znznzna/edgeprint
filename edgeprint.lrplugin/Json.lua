--[[
Minimal JSON encode/decode for preset files. Plain Lua 5.1, no Lightroom APIs.

Arrays are tables with consecutive integer keys starting at 1; objects are string-keyed tables.
An empty table encodes as `[]` unless it is marked with Json.object.
Object keys are written in sorted order so preset files diff cleanly.
]]

local Json = {}

local objectMarker = {}

function Json.object(t)
  return setmetatable(t or {}, { __index = { [objectMarker] = true } })
end

local escapes = {
  ['"'] = '\\"', ["\\"] = "\\\\", ["\b"] = "\\b", ["\f"] = "\\f",
  ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t",
}

local function encodeString(s)
  return '"' .. s:gsub('[%c"\\]', function(c)
    return escapes[c] or string.format("\\u%04x", c:byte())
  end) .. '"'
end

local function isArray(t)
  if t[objectMarker] then return false end
  local n = 0
  for k in pairs(t) do
    if type(k) ~= "number" or k < 1 or k % 1 ~= 0 then return false end
    n = n + 1
  end
  for i = 1, n do
    if t[i] == nil then return false end
  end
  return true
end

local function encodeValue(v, indent, depth, seen)
  local kind = type(v)
  if kind == "nil" then return "null" end
  if kind == "boolean" then return tostring(v) end
  if kind == "number" then
    if v ~= v or v == math.huge or v == -math.huge then
      error("Json.encode: cannot encode " .. tostring(v))
    end
    if v % 1 == 0 and math.abs(v) < 2 ^ 53 then return string.format("%d", v) end
    return string.format("%.14g", v)
  end
  if kind == "string" then return encodeString(v) end
  if kind ~= "table" then error("Json.encode: cannot encode " .. kind) end
  if seen[v] then error("Json.encode: circular reference") end
  seen[v] = true

  local pad = indent and ("\n" .. string.rep(indent, depth + 1)) or ""
  local closePad = indent and ("\n" .. string.rep(indent, depth)) or ""
  local colon = indent and ": " or ":"
  local parts = {}
  local out
  if isArray(v) then
    for i = 1, #v do
      parts[i] = pad .. encodeValue(v[i], indent, depth + 1, seen)
    end
    out = #parts == 0 and "[]" or ("[" .. table.concat(parts, ",") .. closePad .. "]")
  else
    local keys = {}
    for k in pairs(v) do
      if type(k) ~= "string" then error("Json.encode: object keys must be strings") end
      keys[#keys + 1] = k
    end
    table.sort(keys)
    for i, k in ipairs(keys) do
      parts[i] = pad .. encodeString(k) .. colon .. encodeValue(v[k], indent, depth + 1, seen)
    end
    out = #parts == 0 and "{}" or ("{" .. table.concat(parts, ",") .. closePad .. "}")
  end
  seen[v] = nil
  return out
end

function Json.encode(v, pretty)
  return encodeValue(v, pretty and "  " or nil, 0, {})
end

-- Decoding -------------------------------------------------------------------

local function decodeError(str, pos, msg)
  local line = 1
  for _ in str:sub(1, pos - 1):gmatch("\n") do line = line + 1 end
  error(string.format("Json.decode: %s at line %d (char %d)", msg, line, pos), 0)
end

local function skipSpace(str, pos)
  return str:find("[^ \t\r\n]", pos) or #str + 1
end

local function utf8Char(code)
  if code < 0x80 then return string.char(code) end
  if code < 0x800 then
    return string.char(0xC0 + math.floor(code / 0x40), 0x80 + code % 0x40)
  end
  if code < 0x10000 then
    return string.char(0xE0 + math.floor(code / 0x1000),
      0x80 + math.floor(code / 0x40) % 0x40, 0x80 + code % 0x40)
  end
  return string.char(0xF0 + math.floor(code / 0x40000),
    0x80 + math.floor(code / 0x1000) % 0x40,
    0x80 + math.floor(code / 0x40) % 0x40, 0x80 + code % 0x40)
end

local decodeValue

local function decodeString(str, pos)
  local buf = {}
  local i = pos + 1
  while true do
    local c = str:sub(i, i)
    if c == "" then decodeError(str, pos, "unterminated string") end
    if c == '"' then return table.concat(buf), i + 1 end
    if c == "\\" then
      local e = str:sub(i + 1, i + 1)
      local simple = ({ ['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" })[e]
      if simple then
        buf[#buf + 1] = simple
        i = i + 2
      elseif e == "u" then
        local hex = str:sub(i + 2, i + 5)
        if not hex:match("^%x%x%x%x$") then decodeError(str, i, "bad \\u escape") end
        local code = tonumber(hex, 16)
        i = i + 6
        if code >= 0xD800 and code <= 0xDBFF then
          local low = str:match("^\\u(%x%x%x%x)", i)
          if not low then decodeError(str, i, "missing low surrogate") end
          code = 0x10000 + (code - 0xD800) * 0x400 + (tonumber(low, 16) - 0xDC00)
          i = i + 6
        end
        buf[#buf + 1] = utf8Char(code)
      else
        decodeError(str, i, "bad escape")
      end
    elseif c:byte() < 0x20 then
      decodeError(str, i, "control character in string")
    else
      local j = str:find('["\\%c]', i) or #str + 1
      buf[#buf + 1] = str:sub(i, j - 1)
      i = j
    end
  end
end

local function decodeArray(str, pos)
  local arr, n = {}, 0
  pos = skipSpace(str, pos + 1)
  if str:sub(pos, pos) == "]" then return arr, pos + 1 end
  while true do
    local v
    v, pos = decodeValue(str, pos)
    n = n + 1
    arr[n] = v
    pos = skipSpace(str, pos)
    local c = str:sub(pos, pos)
    if c == "]" then return arr, pos + 1 end
    if c ~= "," then decodeError(str, pos, "expected ',' or ']'") end
    pos = skipSpace(str, pos + 1)
  end
end

local function decodeObject(str, pos)
  local obj = Json.object({})
  pos = skipSpace(str, pos + 1)
  if str:sub(pos, pos) == "}" then return obj, pos + 1 end
  while true do
    if str:sub(pos, pos) ~= '"' then decodeError(str, pos, "expected string key") end
    local key
    key, pos = decodeString(str, pos)
    pos = skipSpace(str, pos)
    if str:sub(pos, pos) ~= ":" then decodeError(str, pos, "expected ':'") end
    local v
    v, pos = decodeValue(str, skipSpace(str, pos + 1))
    rawset(obj, key, v)
    pos = skipSpace(str, pos)
    local c = str:sub(pos, pos)
    if c == "}" then return obj, pos + 1 end
    if c ~= "," then decodeError(str, pos, "expected ',' or '}'") end
    pos = skipSpace(str, pos + 1)
  end
end

decodeValue = function(str, pos)
  pos = skipSpace(str, pos)
  local c = str:sub(pos, pos)
  if c == "{" then return decodeObject(str, pos) end
  if c == "[" then return decodeArray(str, pos) end
  if c == '"' then return decodeString(str, pos) end
  if str:sub(pos, pos + 3) == "true" then return true, pos + 4 end
  if str:sub(pos, pos + 4) == "false" then return false, pos + 5 end
  if str:sub(pos, pos + 3) == "null" then return nil, pos + 4 end
  local num = str:match("^-?%d+%.?%d*[eE]?[-+]?%d*", pos)
  if num and num ~= "" and num ~= "-" then
    local n = tonumber(num)
    if n then return n, pos + #num end
  end
  decodeError(str, pos, "unexpected character")
end

function Json.decode(str)
  if type(str) ~= "string" then error("Json.decode: expected string", 0) end
  -- Tolerate a UTF-8 BOM (files saved by some Windows editors).
  if str:sub(1, 3) == "\239\187\191" then str = str:sub(4) end
  local v, pos = decodeValue(str, 1)
  pos = skipSpace(str, pos)
  if pos <= #str then decodeError(str, pos, "trailing data") end
  return v
end

return Json
