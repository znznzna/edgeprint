local Exiftool = require "Exiftool"

local t = {}

function t.findPrefersExtraThenCandidates()
  local present = { ["/usr/local/bin/exiftool"] = true, ["/custom/exiftool"] = true }
  local exists = function(p) return present[p] == true end
  T.eq(Exiftool.find("mac", exists), "/usr/local/bin/exiftool")
  T.eq(Exiftool.find("mac", exists, { "/custom/exiftool" }), "/custom/exiftool")
  T.eq(Exiftool.find("win", exists), nil)
end

function t.quoting()
  T.eq(Exiftool.quote("/Users/me/LR Plugin/it's", "mac"), "'/Users/me/LR Plugin/it'\\''s'")
  T.eq(Exiftool.quote("C:\\Program Files\\exiftool.exe", "win"), '"C:\\Program Files\\exiftool.exe"')
  T.raises(function() Exiftool.quote('C:\\a"b', "win") end, "double quote")
end

function t.command()
  T.eq(Exiftool.command("/opt/homebrew/bin/exiftool", "/tmp/a b.args", "/tmp/o.out", "mac"),
    "'/opt/homebrew/bin/exiftool' -@ '/tmp/a b.args' > '/tmp/o.out' 2>&1")
  T.eq(Exiftool.command("C:\\exiftool.exe", "C:\\t\\a.args", "C:\\t\\o.out", "win"),
    '""C:\\exiftool.exe" -@ "C:\\t\\a.args" > "C:\\t\\o.out" 2>&1"')
end

function t.parseOutput()
  local r = Exiftool.parseOutput([[
Warning: [minor] Fixed incorrect URI for xmlns:MicrosoftPhoto - /a.jpg
Error: File not found - /missing.dng
    2 image files updated
    1 image files unchanged
    1 files weren't updated due to errors
]])
  T.eq(r.updated, 2)
  T.eq(r.unchanged, 1)
  T.eq(r.failed, 1)
  T.eq(#r.errors, 1)
  T.eq(#r.warnings, 1)
  T.eq(Exiftool.parseOutput("    1 image file updated\r\n").updated, 1)
  T.eq(Exiftool.parseOutput(nil).updated, 0)
end

function t.versionAtLeast()
  T.ok(Exiftool.versionAtLeast("13.55\n", "12.60"))
  T.ok(Exiftool.versionAtLeast("12.60", "12.60"))
  T.ok(Exiftool.versionAtLeast("12.100", "12.60"), "minor compared as a number")
  T.ok(not Exiftool.versionAtLeast("12.59", "12.60"))
  T.ok(not Exiftool.versionAtLeast("11.99", "12.60"))
  T.ok(not Exiftool.versionAtLeast("sh: exiftool: not found", "12.60"))
  T.ok(not Exiftool.versionAtLeast(nil, "12.60"))
end

function t.pathSet()
  local set = Exiftool.pathSet("/a b/c.dng\r\nC:\\Photos\\x.jpg\n\n")
  T.ok(set[Exiftool.pathKey("/a b/c.dng")], "mac path")
  T.ok(set[Exiftool.pathKey("C:/Photos/x.jpg")], "windows path, either slash")
  T.ok(set[Exiftool.pathKey("C:\\Photos\\x.jpg")], "windows path, backslash")
  T.eq(Exiftool.pathSet(nil), {})
end

function t.versionCommandQuotesLikeTheWriteCommand()
  T.eq(Exiftool.versionCommand("/opt/my tools/exiftool", "/tmp/v.out", "mac"), "'/opt/my tools/exiftool' -ver > '/tmp/v.out' 2>&1")
  T.eq(Exiftool.versionCommand("C:\\exiftool.exe", "C:\\t\\v.out", "win"), '""C:\\exiftool.exe" -ver > "C:\\t\\v.out" 2>&1"')
end

return t
