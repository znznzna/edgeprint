local ExifArgs = require "ExifArgs"
local I18n = require "I18n"

local t = {}

local simera = { model = "Simera 35mm f1.4", focalLength = "35", focal35 = "35", maxAperture = "1.4", serial = "" }

function t.lensOnly()
  local args, errors = ExifArgs.build({ lens = simera })
  T.eq(errors, {})
  T.eq(args, {
    "-LensModel=Simera 35mm f1.4",
    "-XMP-aux:Lens=Simera 35mm f1.4",
    "-LensMake=",
    "-FocalLength=35",
    "-FocalLengthIn35mmFormat=35",
    "-MaxApertureValue=1.4",
    "-LensInfo=35 35 1.4 1.4",
  })
end

function t.sidecarArgsUseXmpTags()
  local args = ExifArgs.build({
    lens = simera, shot = { fNumber = "2", exposureTime = "1/125" },
    body = { make = "Leica", model = "M6" }, film = { name = "Kodak Portra 400", iso = "400" },
  })
  T.eq(ExifArgs.sidecarArgs(args), {
    "-XMP:LensModel=Simera 35mm f1.4",
    "-XMP-aux:Lens=Simera 35mm f1.4",
    "-XMP:LensMake=",
    "-XMP:FocalLength=35",
    "-XMP:FocalLengthIn35mmFormat=35",
    "-XMP:MaxApertureValue=1.4",
    "-XMP:LensInfo=35 35 1.4 1.4",
    "-XMP:FNumber=2",
    "-XMP:ApertureValue=2",
    "-XMP:ExposureTime=1/125",
    "-XMP:Make=Leica",
    "-XMP:Model=M6",
    "-XMP:ISO=400",
    "-XMP:UserComment=Film: Kodak Portra 400",
  })
end

function t.sidecarArgsKeepValuesWithEquals()
  T.eq(ExifArgs.sidecarArgs({ "-UserComment=Film: a=b" }), { "-XMP:UserComment=Film: a=b" })
end

function t.emptyFieldsAreNotWritten()
  local args = ExifArgs.build({ lens = { model = "Built in lens" } })
  T.eq(args, { "-LensModel=Built in lens", "-XMP-aux:Lens=Built in lens", "-LensMake=" })
end

function t.lensMakeIsWrittenWhenSet()
  local args = ExifArgs.build({ lens = { model = "APO-ULTRON 90mm f2", make = "Voigtländer" } })
  T.contains(args, "-LensMake=Voigtländer")
  T.notContains(args, "^%-LensMake=$", "must not clear a make that is set")
end

function t.lensWithoutModelIsAnError()
  I18n.setLanguage("en")
  local _, errors = ExifArgs.build({ lens = { model = "  ", focalLength = "50" } })
  T.contains(errors, "The lens preset has no model.")
  I18n.setLanguage("ja")
  _, errors = ExifArgs.build({ lens = { model = "X", focalLength = "abc" } })
  T.contains(errors, "焦点距離（mm）:「abc」は正の数ではありません。")
  I18n.setLanguage("en")
end

function t.shotValues()
  local args, errors = ExifArgs.build({ shot = { fNumber = "f/2.8", exposureTime = "1/125s" } })
  T.eq(errors, {})
  T.eq(args, { "-FNumber=2.8", "-ApertureValue=2.8", "-ExposureTime=1/125" })
end

function t.badShotValuesAreReported()
  local args, errors = ExifArgs.build({ shot = { fNumber = "wide", exposureTime = "1/0" } })
  T.eq(#args, 0)
  T.eq(#errors, 2)
end

function t.parsePositive()
  T.eq(ExifArgs.parsePositive("1,4"), 1.4)
  T.eq(ExifArgs.parsePositive("F1.4"), 1.4)
  T.eq(ExifArgs.parsePositive("35mm"), 35)
  T.eq(ExifArgs.parsePositive(" 35 mm "), 35)
  T.eq(ExifArgs.parsePositive(".5"), 0.5)
  T.eq(ExifArgs.parsePositive("0"), nil)
  T.eq(ExifArgs.parsePositive("-2"), nil)
  T.eq(ExifArgs.parsePositive("1e3"), nil)
  T.eq(ExifArgs.parsePositive("35-70"), nil)
end

function t.parseExposure()
  T.eq(ExifArgs.parseExposure("1/125"), "1/125")
  T.eq(ExifArgs.parseExposure(" 1 / 60 "), "1/60")
  T.eq(ExifArgs.parseExposure('2"'), "2")
  T.eq(ExifArgs.parseExposure("0.5s"), "0.5")
  T.eq(ExifArgs.parseExposure("30 sec"), "30")
  T.eq(ExifArgs.parseExposure("1/0"), nil)
  T.eq(ExifArgs.parseExposure("bulb"), nil)
end

function t.filmPhoto()
  local args, errors = ExifArgs.build({
    lens = { model = "Summicron 50mm f2", focalLength = 50, maxAperture = 2 },
    body = { make = "Leica", model = "M6" },
    film = { name = "Kodak Portra 400", make = "Kodak", stock = "Portra 400", iso = "400" },
    roll = { ei = "800", developer = "", devTime = "" },
    scanner = { name = "Nikon Z6 + ES-2" },
  })
  T.eq(errors, {})
  T.contains(args, "-Make=Leica")
  T.contains(args, "-Model=M6")
  T.contains(args, "-ISO=400")
  T.contains(args, "-ExposureIndex=800")
  T.contains(args, "-UserComment=Film: Kodak Portra 400; EI: 800; Scanner: Nikon Z6 + ES-2")
  T.contains(args, "-LensInfo=50 50 2 2")
end

function t.rollDataNeedsAFilm()
  I18n.setLanguage("en")
  -- EI alone would replace a full "Film: …; EI: …; Scanner: …" comment with "EI: 800".
  local args, errors = ExifArgs.build({ roll = { ei = "800" } })
  T.contains(errors, "Choose a film to write EI, developer or scanner details.")
  T.notContains(args, "^%-UserComment", "no partial comment")
  _, errors = ExifArgs.build({ scanner = { name = "Nikon Z6" } })
  T.eq(#errors, 1)
  -- Body only (no film) is fine and writes no comment.
  args, errors = ExifArgs.build({ body = { make = "Leica", model = "M6" } })
  T.eq(errors, {})
  T.notContains(args, "^%-UserComment", "body only writes no comment")
end

function t.userCommentDeveloper()
  T.eq(ExifArgs.userComment({ roll = { developer = "Rodinal 1+50", devTime = "11:00" } }), "Developer: Rodinal 1+50, 11:00")
  T.eq(ExifArgs.userComment({ roll = { devTime = "11:00" } }), "Developer: 11:00")
  T.eq(ExifArgs.userComment({}), "")
end

function t.lineBreaksNeverReachTheArgfile()
  local args = ExifArgs.build({ lens = { model = "Evil\n-TagsFromFile=/etc/passwd" } })
  T.eq(args[1], "-LensModel=Evil -TagsFromFile=/etc/passwd")
  for _, a in ipairs(args) do T.ok(not a:find("[\r\n]"), "line break in " .. a) end
end

function t.argfileLayout()
  local text = ExifArgs.argfile({ "-LensModel=X" }, { "/a b/c.dng", "/d.jpg" }, false)
  T.eq(text, "-charset\nfilename=utf8\n-m\n-overwrite_original_in_place\n-LensModel=X\n/a b/c.dng\n/d.jpg\n")
  local keep = ExifArgs.argfile({}, { "/d.jpg" }, true)
  T.ok(not keep:find("overwrite_original"), "backup mode must not overwrite")
  T.raises(function() ExifArgs.argfile({}, { "/bad\npath" }, false) end, "line break")
  local listed = ExifArgs.argfile({ "-LensModel=X" }, { "/d.jpg" }, false, "/tmp/ok list.txt")
  T.ok(listed:find("\n%-efile10\n/tmp/ok list.txt\n", 1) ~= nil, "success list option missing: " .. listed)
end

function t.preview()
  T.eq(ExifArgs.preview("/opt/homebrew/bin/exiftool", { "-LensModel=Simera 35mm f1.4", "-FocalLength=35" }),
    "/opt/homebrew/bin/exiftool '-LensModel=Simera 35mm f1.4' -FocalLength=35 <files>")
  T.eq(ExifArgs.preview(nil, { "-Model=It's" }), "exiftool '-Model=It'\\''s' <files>")
end

return t
