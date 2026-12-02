local Json = require "Json"

local t = {}

function t.roundTripsPresetShape()
  local v = { version = 1, lenses = { { name = "Simera 35mm f1.4", focalLength = 35, maxAperture = 1.4 } }, films = {} }
  local back = Json.decode(Json.encode(v, true))
  T.eq(back.lenses[1].name, "Simera 35mm f1.4")
  T.eq(back.lenses[1].maxAperture, 1.4)
  T.eq(#back.films, 0)
end

function t.sortsKeysAndPrettyPrints()
  T.eq(Json.encode({ b = 1, a = { 1, 2 } }, true), '{\n  "a": [\n    1,\n    2\n  ],\n  "b": 1\n}')
  T.eq(Json.encode({ b = 1, a = "x" }), '{"a":"x","b":1}')
end

function t.emptyTableIsArrayUnlessMarked()
  T.eq(Json.encode({}), "[]")
  T.eq(Json.encode(Json.object({})), "{}")
end

function t.escapesAndUnicode()
  local s = 'quote " backslash \\ newline \n tab \t 大怪獣ブースカ'
  T.eq(Json.decode(Json.encode(s)), s)
  T.eq(Json.decode('"\\u00e9\\u30d6"'), "é" .. "ブ")
  T.eq(Json.decode('"\\ud83d\\ude00"'), "\240\159\152\128")
end

function t.numbers()
  T.eq(Json.decode("-12.5e1"), -125)
  T.eq(Json.encode(2.8), "2.8")
  T.eq(Json.encode(35), "35")
  T.raises(function() Json.encode(0 / 0) end, "cannot encode")
end

function t.literalsAndBom()
  T.eq(Json.decode("\239\187\191 [true, false, null, 1] "), { true, false, nil, 1 })
end

function t.rejectsBrokenInput()
  T.raises(function() Json.decode('{"a": 1,}') end, "expected string key")
  T.raises(function() Json.decode('[1 2]') end, "expected ','")
  T.raises(function() Json.decode('"open') end, "unterminated")
  T.raises(function() Json.decode('{} x') end, "trailing")
  T.raises(function() Json.decode('"a\nb"') end, "control character")
end

function t.rejectsCycles()
  local a = {}
  a.self = a
  T.raises(function() Json.encode(a) end, "circular")
end

return t
