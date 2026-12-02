local I18n = require "I18n"
local Summary = require "Summary"

local t = {}

function t.lensLine()
  I18n.setLanguage("en")
  T.eq(Summary.lens({ focalLength = "35", focal35 = "35", maxAperture = "1.4", serial = "" }), "35mm · max f/1.4")
  T.eq(Summary.lens({ focalLength = "80", focal35 = "50", maxAperture = "2.8", serial = "123" }), "80mm · 50mm in 35mm · max f/2.8 · S/N 123")
  T.eq(Summary.lens(nil), "")
end

function t.commonValue()
  I18n.setLanguage("ja")
  T.eq(Summary.common({ "A", "A" }), "A")
  T.eq(Summary.common({ "A", "B" }), "（複数）")
  T.eq(Summary.common({ "", nil }), "（未設定）")
  T.eq(Summary.header(3, { "A", "A", "A" }), "3 枚を選択中  ·  現在のレンズ: A")
  T.eq(Summary.writeButton(1), "1 枚に書き込む")
  I18n.setLanguage("en")
end

function t.filmLine()
  I18n.setLanguage("en")
  T.eq(Summary.film({ filmMode = false, film = "X" }), "None")
  T.eq(Summary.film({ filmMode = true, body = "Leica M6", film = "Kodak Portra 400", ei = "800", developer = "Rodinal", devTime = "11:00" }),
    "Leica M6 · Kodak Portra 400 · EI 800 · Rodinal 11:00")
end

function t.languageSetting()
  T.eq(I18n.resolve("auto", "ja"), "ja")
  T.eq(I18n.resolve("auto", "de"), "en")
  T.eq(I18n.resolve("en", "ja"), "en")
  T.eq(I18n.resolve(nil, nil), "en")
  T.eq(I18n.resolve("xx", "ja"), "ja")
  for _, lang in ipairs(I18n.LANGUAGES) do T.ok(I18n.NATIVE_NAMES[lang], "no name for " .. lang) end
end

function t.japaneseCoversEveryUserFacingKey()
  -- Keys that may stay English in Japanese (same text in both).
  local same = { ["dialog.title"] = true, ["settings.exiftool"] = true,
    ["lens.focal"] = true, ["lens.serial"] = true, ["film.ei"] = true, ["field.iso"] = true }
  for key in pairs(I18n.tables.en) do
    T.ok(I18n.tables.ja[key] or same[key], "Japanese is missing " .. key)
  end
end

function t.everyLanguageHasTheSamePlaceholders()
  for lang, strings in pairs(I18n.tables) do
    for key, s in pairs(strings) do
      local en = I18n.tables.en[key]
      T.ok(en, lang .. " has a key English lacks: " .. key)
      local function marks(x)
        local out = {}
        for m in x:gmatch("%^%d") do out[#out + 1] = m end
        table.sort(out)
        return table.concat(out)
      end
      T.eq(marks(s), marks(en), lang .. " placeholders differ for " .. key)
    end
  end
end

return t
