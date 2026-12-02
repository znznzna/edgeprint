--[[
Finding and running exiftool. Plain Lua 5.1; the caller passes in how to run a
command and how to check for files, so this works inside and outside Lightroom.

Values never pass through the shell: tag arguments and file paths go into an argfile
(`exiftool -@ argfile`). Only the exiftool path, the argfile path and the output path are
quoted on the command line.
]]

local Exiftool = {}

Exiftool.CANDIDATES = {
  mac = {
    "/opt/homebrew/bin/exiftool",
    "/usr/local/bin/exiftool",
    "/opt/local/bin/exiftool",
    "/usr/bin/exiftool",
  },
  win = {
    "C:\\Windows\\exiftool.exe",
    "C:\\Program Files\\exiftool\\exiftool.exe",
    "C:\\Program Files (x86)\\exiftool\\exiftool.exe",
    "C:\\exiftool\\exiftool.exe",
  },
}

--- First existing candidate, or nil. `exists(path) -> boolean`.
function Exiftool.find(platform, exists, extra)
  local list = {}
  for _, p in ipairs(extra or {}) do list[#list + 1] = p end
  for _, p in ipairs(Exiftool.CANDIDATES[platform] or {}) do list[#list + 1] = p end
  for _, p in ipairs(list) do
    if p and p ~= "" and exists(p) then return p end
  end
  return nil
end

function Exiftool.quote(s, platform)
  if platform == "win" then
    if s:find('"') then error("path contains a double quote: " .. s) end
    return '"' .. s .. '"'
  end
  return "'" .. s:gsub("'", "'\\''") .. "'"
end

-- exe + options, all output to `outPath`.
local function shellLine(exe, options, outPath, platform)
  local cmd = Exiftool.quote(exe, platform) .. " " .. options .. " > " .. Exiftool.quote(outPath, platform) .. " 2>&1"
  if platform == "win" then
    -- LrTasks.execute hands the string to cmd.exe /c, which strips one pair of
    -- outer quotes when the line starts with a quote.
    cmd = '"' .. cmd .. '"'
  end
  return cmd
end

--- Command line that runs exiftool on an argfile and sends all output to `outPath`.
function Exiftool.command(exe, argfilePath, outPath, platform)
  return shellLine(exe, "-@ " .. Exiftool.quote(argfilePath, platform), outPath, platform)
end

--- Command line that writes exiftool's version ("13.55") to `outPath`.
function Exiftool.versionCommand(exe, outPath, platform)
  return shellLine(exe, "-ver", outPath, platform)
end

--- Summary of exiftool's output.
--- Returns { updated = n, unchanged = n, failed = n, errors = {...}, warnings = {...} }.
function Exiftool.parseOutput(text)
  local r = { updated = 0, unchanged = 0, failed = 0, errors = {}, warnings = {} }
  for line in (text or ""):gmatch("[^\r\n]+") do
    local n = line:match("^%s*(%d+) image files? updated")
    if n then r.updated = r.updated + tonumber(n) end
    n = line:match("^%s*(%d+) image files? unchanged")
    if n then r.unchanged = r.unchanged + tonumber(n) end
    n = line:match("^%s*(%d+) files? weren't updated due to errors")
    if n then r.failed = r.failed + tonumber(n) end
    if line:match("^Error") then r.errors[#r.errors + 1] = line end
    if line:match("^Warning") then r.warnings[#r.warnings + 1] = line end
  end
  return r
end

--- Paths listed one per line by exiftool's -efile option, as a set (path -> true).
--- Look the set up with Exiftool.pathKey(path): exiftool may print Windows paths with "/".
function Exiftool.pathKey(path)
  return (path:gsub("\\", "/"))
end

function Exiftool.pathSet(text)
  local set = {}
  for line in (text or ""):gmatch("[^\r\n]+") do set[Exiftool.pathKey(line)] = true end
  return set
end

-- -efile with a number (used to learn which files were written) needs 12.60.
Exiftool.MIN_VERSION = "12.60"

--- True when the output of `exiftool -ver` ("13.55\n") is at least `min` ("12.60").
function Exiftool.versionAtLeast(text, min)
  local major, minor = (text or ""):match("(%d+)%.(%d+)")
  local wantMajor, wantMinor = min:match("(%d+)%.(%d+)")
  if not major then return false end
  major, minor, wantMajor, wantMinor = tonumber(major), tonumber(minor), tonumber(wantMajor), tonumber(wantMinor)
  return major > wantMajor or (major == wantMajor and minor >= wantMinor)
end

return Exiftool
