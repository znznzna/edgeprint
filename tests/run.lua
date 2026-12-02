-- Minimal test runner for the plain-Lua modules (LuaJIT / Lua 5.1).
-- Usage: luajit tests/run.lua [unit|integration|all]

local mode = arg[1] or "unit"
local root = arg[0]:match("^(.*)/tests/run%.lua$") or "."
package.path = root .. "/edgeprint.lrplugin/?.lua;" .. root .. "/tests/?.lua;" .. package.path

local T = { passed = 0, failed = 0, root = root }
_G.T = T

local function fmt(v)
  if type(v) == "string" then return string.format("%q", v) end
  return tostring(v)
end

local function deepEqual(a, b)
  if type(a) ~= type(b) then return false end
  if type(a) ~= "table" then return a == b end
  for k, v in pairs(a) do if not deepEqual(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

function T.eq(actual, expected, msg)
  if not deepEqual(actual, expected) then
    error(string.format("%s\n  expected: %s\n  actual:   %s", msg or "not equal", fmt(expected), fmt(actual)), 2)
  end
end

function T.ok(v, msg)
  if not v then error(msg or "expected truthy", 2) end
end

function T.contains(list, item, msg)
  for _, v in ipairs(list) do if v == item then return end end
  error(string.format("%s\n  missing: %s\n  in: {%s}", msg or "item not found", fmt(item), table.concat(list, ", ")), 2)
end

function T.notContains(list, pattern, msg)
  for _, v in ipairs(list) do
    if tostring(v):find(pattern) then error(string.format("%s: %s", msg or "unexpected item", fmt(v)), 2) end
  end
end

function T.raises(fn, pattern)
  local ok, err = pcall(fn)
  if ok then error("expected an error", 2) end
  if pattern and not tostring(err):find(pattern) then
    error("error did not match " .. pattern .. ": " .. tostring(err), 2)
  end
end

local function runFile(name)
  local tests = dofile(root .. "/tests/" .. name .. ".lua")
  local names = {}
  for k in pairs(tests) do names[#names + 1] = k end
  table.sort(names)
  for _, k in ipairs(names) do
    local ok, err = xpcall(tests[k], debug.traceback)
    if ok then
      T.passed = T.passed + 1
    else
      T.failed = T.failed + 1
      io.stderr:write(string.format("FAIL %s: %s\n%s\n\n", name, k, err))
    end
  end
end

local unit = { "test_json", "test_text", "test_exifargs", "test_presets", "test_import", "test_exiftool", "test_request", "test_summary", "test_presettable", "test_lua51" }
local integration = { "test_integration" }

local files = {}
if mode == "unit" or mode == "all" then for _, f in ipairs(unit) do files[#files + 1] = f end end
if mode == "integration" or mode == "all" then for _, f in ipairs(integration) do files[#files + 1] = f end end
for _, f in ipairs(files) do runFile(f) end

print(string.format("%d passed, %d failed", T.passed, T.failed))
os.exit(T.failed == 0 and 0 or 1)
