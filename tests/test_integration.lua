-- Runs the real exiftool on a copy of a small JPEG, through the same argfile and
-- command line the plugin uses. Needs exiftool on PATH (or EXIFTOOL=/path).

local ExifArgs = require "ExifArgs"
local Exiftool = require "Exiftool"
local Json = require "Json"

local t = {}

local exe = os.getenv("EXIFTOOL") or "exiftool"

local function sh(cmd)
  local p = io.popen(cmd)
  local out = p:read("*a")
  p:close()
  return out
end

local function q(s) return Exiftool.quote(s, "mac") end

-- os.execute returns a number in Lua 5.1 / LuaJIT and true in 5.2+.
local function succeeded(cmd)
  local r = os.execute(cmd)
  return r == 0 or r == true
end

local function tmpdir()
  return (sh("mktemp -d"):gsub("%s+$", ""))
end

local function readJson(path)
  return Json.decode(sh(q(exe) .. " -j -n -G1 -LensModel -XMP-aux:Lens -FocalLength -FocalLengthIn35mmFormat -MaxApertureValue -LensInfo -FNumber -ExposureTime -Make -Model -ISO -ExposureIndex -UserComment -LensSerialNumber " .. q(path)))[1]
end

local function writeFile(path, text)
  local f = assert(io.open(path, "wb"))
  f:write(text)
  f:close()
end

local function readFile(path)
  local f = io.open(path, "rb")
  local text = f and f:read("*a") or ""
  if f then f:close() end
  return text
end

local function run(args, paths, keepBackup, dir)
  local argfile, out, okList = dir .. "/run.args", dir .. "/run.out", dir .. "/run.ok"
  os.remove(okList)
  writeFile(argfile, ExifArgs.argfile(args, paths, keepBackup, okList))
  os.execute(Exiftool.command(exe, argfile, out, "mac"))
  local text = readFile(out)
  local result = Exiftool.parseOutput(text)
  result.ok = Exiftool.pathSet(readFile(okList))
  return result, text
end

function t.writesLensAndFilmToAFileWithAnAwkwardPath()
  local dir = tmpdir()
  local sub = dir .. "/LR Plugin's 写真"
  os.execute("mkdir -p " .. q(sub))
  local photo = sub .. "/frame 01.jpg"
  os.execute("cp " .. q(T.root .. "/tests/fixtures/tiny.jpg") .. " " .. q(photo))

  local args, errors = ExifArgs.build({
    lens = { model = "Simera 35mm f1.4", focalLength = "35", focal35 = "35", maxAperture = "1.4", serial = "S/N 'x' $HOME" },
    shot = { fNumber = "2.8", exposureTime = "1/125" },
    body = { make = "Leica", model = "M6" },
    film = { name = "Kodak Portra 400", iso = "400" },
    roll = { ei = "800" },
    scanner = { name = "Nikon Z6 + ES-2" },
  })
  T.eq(errors, {})
  local result, raw = run(args, { photo }, false, dir)
  T.eq(result.updated, 1, raw)
  T.eq(#result.errors, 0, raw)

  local m = readJson(photo)
  T.eq(m["ExifIFD:LensModel"], "Simera 35mm f1.4")
  T.eq(m["XMP-aux:Lens"], "Simera 35mm f1.4")
  T.eq(m["ExifIFD:FocalLength"], 35)
  T.eq(m["ExifIFD:FocalLengthIn35mmFormat"], 35)
  -- Stored as an APEX value, so it comes back as 1.4000000020...
  T.ok(math.abs(m["ExifIFD:MaxApertureValue"] - 1.4) < 1e-6, "MaxApertureValue " .. tostring(m["ExifIFD:MaxApertureValue"]))
  T.eq(m["ExifIFD:LensInfo"], "35 35 1.4 1.4")
  T.eq(m["ExifIFD:FNumber"], 2.8)
  T.eq(m["ExifIFD:ExposureTime"], 0.008)
  T.eq(m["IFD0:Make"], "Leica")
  T.eq(m["IFD0:Model"], "M6")
  T.eq(m["ExifIFD:ISO"], 400)
  T.eq(m["ExifIFD:ExposureIndex"], 800)
  T.eq(m["ExifIFD:LensSerialNumber"], "S/N 'x' $HOME")
  T.eq(m["ExifIFD:UserComment"], "Film: Kodak Portra 400; EI: 800; Scanner: Nikon Z6 + ES-2")

  -- No backup copy by default.
  T.eq(io.open(photo .. "_original", "rb"), nil)

  -- Writing the same values again changes nothing.
  local again = run(args, { photo }, false, dir)
  T.eq(again.updated + again.unchanged, 1)

  os.execute("rm -rf " .. q(dir))
end

-- A made-up sidecar shaped like Lightroom's: the old lens sits in exifEX and aux.
local SIDECAR = [[<x:xmpmeta xmlns:x="adobe:ns:meta/">
 <rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
  <rdf:Description rdf:about=""
    xmlns:exif="http://ns.adobe.com/exif/1.0/"
    xmlns:exifEX="http://cipa.jp/exif/1.0/"
    xmlns:aux="http://ns.adobe.com/exif/1.0/aux/"
    xmlns:crs="http://ns.adobe.com/camera-raw-settings/1.0/"
   exif:FocalLength="51/1"
   exifEX:LensModel="Old Zoom 24-70mm"
   aux:Lens="Old Zoom 24-70mm"
   aux:LensInfo="24/1 70/1 28/10 28/10"
   aux:LensSerialNumber="OLD-1"
   crs:Exposure2012="+0.50"/>
 </rdf:RDF>
</x:xmpmeta>
]]

function t.writesTheLensIntoARawSidecar()
  local dir = tmpdir()
  local xmp = dir .. "/frame 01.xmp"
  writeFile(xmp, SIDECAR)
  local args = ExifArgs.build({
    lens = { model = "Simera 35mm f1.4", focalLength = "35", maxAperture = "1.4", serial = "S-2" },
    film = { name = "Kodak Portra 400", iso = "400" },
  })
  local result, raw = run(ExifArgs.sidecarArgs(args), { xmp }, false, dir)
  T.eq(result.updated, 1, raw)
  T.eq(#result.errors, 0, raw)
  T.ok(result.ok[xmp], "sidecar listed as written")

  local m = Json.decode(sh(q(exe) .. " -j -n -a -G1 -XMP:all " .. q(xmp)))[1]
  T.eq(m["XMP-exifEX:LensModel"], "Simera 35mm f1.4")
  T.eq(m["XMP-aux:Lens"], "Simera 35mm f1.4")
  T.eq(m["XMP-aux:LensInfo"], "35 35 1.4 1.4")
  T.eq(m["XMP-exifEX:LensInfo"], "35 35 1.4 1.4")
  T.eq(m["XMP-aux:LensSerialNumber"], "S-2")
  T.eq(m["XMP-exif:FocalLength"], 35)
  T.eq(m["XMP-exif:ISO"], 400)
  T.eq(m["XMP-exif:UserComment"], "Film: Kodak Portra 400")
  T.eq(m["XMP-crs:Exposure2012"], "+0.50", "develop settings stay")
  os.execute("rm -rf " .. q(dir))
end

function t.lensOnlyLeavesOtherTagsAlone()
  local dir = tmpdir()
  local photo = dir .. "/a.jpg"
  os.execute("cp " .. q(T.root .. "/tests/fixtures/tiny.jpg") .. " " .. q(photo))
  run({ "-Make=Camera Maker", "-Model=Digital Body", "-ISO=200", "-LensMake=Camera Maker" }, { photo }, false, dir)

  local args = ExifArgs.build({ lens = { model = "Elmar 90mm f4", focalLength = "90", maxAperture = "4" } })
  local result = run(args, { photo }, false, dir)
  T.eq(result.updated, 1)
  local m = readJson(photo)
  T.eq(m["ExifIFD:LensModel"], "Elmar 90mm f4")
  T.eq(m["IFD0:Make"], "Camera Maker")
  T.eq(m["IFD0:Model"], "Digital Body")
  T.eq(m["ExifIFD:ISO"], 200)
  T.eq(m["ExifIFD:UserComment"], nil)
  -- The body's guess at the lens make is cleared when the preset has no make.
  local make = Json.decode(sh(q(exe) .. " -j -LensMake " .. q(photo)))[1].LensMake
  T.eq(make, nil)
  os.execute("rm -rf " .. q(dir))
end

function t.successListNamesOnlyWrittenFiles()
  local dir = tmpdir()
  local good, unchanged, locked = dir .. "/good.jpg", dir .. "/same.jpg", dir .. "/locked file.jpg"
  for _, p in ipairs({ good, unchanged, locked }) do
    os.execute("cp " .. q(T.root .. "/tests/fixtures/tiny.jpg") .. " " .. q(p))
  end
  run({ "-LensModel=X" }, { unchanged }, false, dir)
  os.execute("chmod a-w " .. q(locked))
  local result, raw = run({ "-LensModel=X" }, { good, unchanged, locked, dir .. "/gone.jpg" }, false, dir)
  os.execute("chmod u+w " .. q(locked))
  T.ok(result.ok[good], "updated file listed\n" .. raw)
  T.ok(result.ok[unchanged], "unchanged file listed\n" .. raw)
  T.ok(not result.ok[locked], "read-only file must not be listed\n" .. raw)
  T.ok(not result.ok[dir .. "/gone.jpg"], "missing file must not be listed")
  os.execute("rm -rf " .. q(dir))
end

function t.keepsFinderTagsAndOtherXattrs()
  local dir = tmpdir()
  local photo = dir .. "/tagged.jpg"
  os.execute("cp " .. q(T.root .. "/tests/fixtures/tiny.jpg") .. " " .. q(photo))
  if not succeeded("xattr -w com.example.edgeprint kept " .. q(photo) .. " 2>/dev/null") then
    os.execute("rm -rf " .. q(dir))
    return -- no xattr command here (Linux CI)
  end
  local result = run({ "-LensModel=X" }, { photo }, false, dir)
  T.eq(result.updated, 1)
  T.eq(sh("xattr -p com.example.edgeprint " .. q(photo) .. " 2>/dev/null"):gsub("%s+$", ""), "kept")
  os.execute("rm -rf " .. q(dir))
end

function t.missingFileIsReported()
  local dir = tmpdir()
  local result = run({ "-LensModel=X" }, { dir .. "/gone.jpg" }, false, dir)
  T.eq(result.updated, 0)
  T.ok(#result.errors >= 1, "expected an error line")
  os.execute("rm -rf " .. q(dir))
end

function t.keepBackupLeavesOriginal()
  local dir = tmpdir()
  local photo = dir .. "/b.jpg"
  os.execute("cp " .. q(T.root .. "/tests/fixtures/tiny.jpg") .. " " .. q(photo))
  run({ "-LensModel=X" }, { photo }, true, dir)
  local f = io.open(photo .. "_original", "rb")
  T.ok(f, "backup missing")
  f:close()
  os.execute("rm -rf " .. q(dir))
end

return t
