-- Lightroom runs Lua 5.1. LuaJIT (used for the tests) accepts a few newer constructs,
-- so check the plugin sources for them, and that every file at least compiles.

local t = {}

local function pluginFiles()
  local files = {}
  local p = io.popen('ls "' .. T.root .. '/edgeprint.lrplugin"')
  for name in p:lines() do
    if name:match("%.lua$") then files[#files + 1] = T.root .. "/edgeprint.lrplugin/" .. name end
  end
  p:close()
  return files
end

-- Removes comments and string literals so the checks only see code.
local function codeOnly(src)
  src = src:gsub("%-%-%[(=*)%[.-%]%1%]", "")
  src = src:gsub("%[(=*)%[.-%]%1%]", '""')
  src = src:gsub('"[^"\n]*"', '""'):gsub("'[^'\n]*'", "''")
  src = src:gsub("%-%-[^\n]*", "")
  return src
end

function t.everyFileCompiles()
  local files = pluginFiles()
  T.ok(#files >= 10, "plugin files not found")
  for _, path in ipairs(files) do
    local chunk, err = loadfile(path)
    T.ok(chunk, err)
  end
end

function t.noLua52Constructs()
  local banned = {
    { "%f[%w]goto%f[%W]", "goto" },
    { "::[%w_]+::", "label" },
    { "//", "integer division" },
    { "[^~=<>]~[^=]", "bitwise not/xor" },
    { "<<", "shift" },
    { ">>", "shift" },
    { "%f[%w]table%.unpack", "table.unpack" },
    { "%f[%w]table%.pack", "table.pack" },
    { "%f[%w]utf8%.", "utf8 library" },
    { "%f[%w]string%.pack", "string.pack" },
    { "&", "bitwise and" },
  }
  for _, path in ipairs(pluginFiles()) do
    local f = assert(io.open(path, "rb"))
    local code = codeOnly(f:read("*a"))
    f:close()
    for _, b in ipairs(banned) do
      T.ok(not code:find(b[1]), path:match("[^/]+$") .. " uses " .. b[2])
    end
  end
end

return t
