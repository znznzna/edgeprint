local Text = require "Text"

local t = {}

function t.cleanSquashBlank()
  T.eq(Text.clean("  Kodak\r\nPortra  400 "), "Kodak Portra  400")
  T.eq(Text.squash("  Kodak\nPortra   400 "), "Kodak Portra 400")
  T.eq(Text.clean("a\1b\tc"), "a b c", "control characters never reach an argfile or a preset name")
  T.eq(Text.clean(nil), "")
  T.eq(Text.clean(2.8), "2.8")
  T.ok(Text.blank(nil) and Text.blank(" \n ") and not Text.blank("0"))
end

function t.readFile()
  T.eq(Text.readFile(T.root .. "/tests/no-such-file"), nil)
  T.ok(#Text.readFile(T.root .. "/tests/fixtures/lenstagger-prefs.txt") > 0)
end

return t
