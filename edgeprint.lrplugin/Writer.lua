--[[
Writes a request into the selected photos' files and makes Lightroom pick it up.

Sequence (see docs/plans/design.md):
  1. photo:saveMetadata()  -- flush catalog edits to the file, then wait for the file to settle
  2. exiftool -@ argfile   -- one run for all files, one more for raw sidecars (.xmp)
  3. photo:readMetadata()  -- Lightroom re-reads the file
  4. check that the lens shows up, add film keywords

saveMetadata / readMetadata are undocumented LrPhoto methods. When they are missing the
files are still written and the user is told to read metadata from files by hand.
Must run inside an async task.
]]

local LrApplication = import "LrApplication"
local LrDate = import "LrDate"
local LrFileUtils = import "LrFileUtils"
local LrPathUtils = import "LrPathUtils"
local LrProgressScope = import "LrProgressScope"
local LrTasks = import "LrTasks"

local ExifArgs = require "ExifArgs"
local I18n = require "I18n"
local Exiftool = require "Exiftool"
local Settings = require "Settings"
local Text = require "Text"

local Writer = {}

local SAVE_SETTLE = 1     -- a changed file must stay unchanged this long
local SAVE_TIMEOUT = 30    -- per batch; files not saved by then are skipped
local READ_TIMEOUT = 10

local function mtime(path)
  local attrs = LrFileUtils.fileAttributes(path)
  return attrs and attrs.fileModificationDate
end

-- Raw files keep Lightroom's metadata in a .xmp sidecar next to them.
local function sidecarPath(path, format)
  if format == "RAW" then return LrPathUtils.replaceExtension(path, "xmp") end
  return nil
end

-- Files that saveMetadata may rewrite. Lightroom creates a raw file's sidecar on the first
-- save, so it is watched even when missing. The raw itself is watched too.
local function watchedFiles(path, format)
  local files = { path }
  local sidecar = sidecarPath(path, format)
  if sidecar then table.insert(files, 1, sidecar) end
  return files
end

local function hasMethod(photo, name)
  local ok, fn = pcall(function() return photo[name] end)
  return ok and type(fn) == "function"
end

--- Unique files among the photos (virtual copies share their master's file).
--- Returns targets { {photo, path, format} }, offline { photo }.
local function collectTargets(photos)
  local targets, offline, seen = {}, {}, {}
  for _, photo in ipairs(photos) do
    local path = photo:getRawMetadata("path")
    if not seen[path] then
      seen[path] = true
      if path and LrFileUtils.exists(path) == "file" then
        targets[#targets + 1] = { photo = photo, path = path, format = photo:getRawMetadata("fileFormat") }
      else
        offline[#offline + 1] = path or "?"
      end
    end
  end
  return targets, offline
end

-- Asks Lightroom to save each photo's metadata and waits until each file has been
-- rewritten and then stayed still. Only those files are safe to write: for any other,
-- a late save from Lightroom could land after exiftool, or readMetadata could pull
-- stale values back into the catalog. Returns saved, unsaved (lists of targets).
local function saveAndSettle(targets, progress)
  local watch = {}
  for i, t in ipairs(targets) do
    local files = {}
    for j, f in ipairs(watchedFiles(t.path, t.format)) do files[j] = { path = f, before = mtime(f) } end
    watch[i] = { target = t, files = files }
  end
  for i, w in ipairs(watch) do
    w.called = pcall(function() w.target.photo:saveMetadata() end)
    progress:setPortionComplete(i, #targets * 3)
  end

  -- Saved = at least one watched file changed (or appeared), then none changed for SAVE_SETTLE.
  local start = LrDate.currentTime()
  while true do
    local now = LrDate.currentTime()
    local pending = false
    for _, w in ipairs(watch) do
      if w.called and not w.settled and not w.gone then
        if mtime(w.target.path) == nil then
          w.gone = true            -- drive unplugged or file moved: skip it
        else
          for _, f in ipairs(w.files) do
            local m = mtime(f.path)
            if m ~= f.before and m ~= f.last then
              f.last, w.changedAt = m, now
            end
          end
          if w.changedAt and now - w.changedAt >= SAVE_SETTLE then w.settled = true end
        end
        if not w.settled and not w.gone then pending = true end
      end
    end
    if not pending or now - start >= SAVE_TIMEOUT or progress:isCanceled() then break end
    LrTasks.sleep(0.2)
  end

  local saved, unsaved = {}, {}
  for _, w in ipairs(watch) do
    if w.settled then saved[#saved + 1] = w.target else unsaved[#unsaved + 1] = w.target end
  end
  return saved, unsaved
end

local function tempPath(suffix)
  local name = string.format("edgeprint-%d-%d%s", math.floor(LrDate.currentTime() * 1000), math.random(100000, 999999), suffix)
  return LrPathUtils.child(LrPathUtils.getStandardFilePath("temp"), name)
end

local function writeText(path, text)
  local f, err = io.open(path, "wb")
  if not f then error("cannot write " .. path .. ": " .. tostring(err)) end
  f:write(text)
  f:close()
end

local function readText(path)
  return Text.readFile(path) or ""
end

--- Runs exiftool on the given paths. Returns parsed output (see Exiftool.parseOutput) plus .raw and .exitCode.
function Writer.runExiftool(exe, tagArgs, paths, keepBackup)
  local argfile, outfile, okfile = tempPath(".args"), tempPath(".out"), tempPath(".ok")
  writeText(argfile, ExifArgs.argfile(tagArgs, paths, keepBackup, okfile))
  local code = LrTasks.execute(Exiftool.command(exe, argfile, outfile, Settings.platform()))
  local raw = readText(outfile)
  local ok = Exiftool.pathSet(readText(okfile))
  LrFileUtils.delete(argfile)
  LrFileUtils.delete(outfile)
  LrFileUtils.delete(okfile)
  local result = Exiftool.parseOutput(raw)
  result.raw, result.exitCode, result.ok = raw, code, ok
  if code ~= 0 and result.updated == 0 and #result.errors == 0 then
    result.errors[1] = I18n.t("error.exiftoolStart", tostring(code), exe)
  end
  return result
end

--- exiftool's version text ("13.55"), or "" when it cannot be run.
function Writer.exiftoolVersion(exe)
  local out = tempPath(".ver")
  LrTasks.execute(Exiftool.versionCommand(exe, out, Settings.platform()))
  local text = readText(out)
  LrFileUtils.delete(out)
  return text
end

local function waitForLens(targets, model)
  local pending = {}
  for _, t in ipairs(targets) do pending[#pending + 1] = t end
  local start = LrDate.currentTime()
  while #pending > 0 and LrDate.currentTime() - start < READ_TIMEOUT do
    local still = {}
    for _, t in ipairs(pending) do
      if t.photo:getFormattedMetadata("lens") ~= model then still[#still + 1] = t end
    end
    pending = still
    if #pending > 0 then LrTasks.sleep(0.5) end
  end
  return pending
end

local function addFilmKeyword(photos, film, parentName)
  local catalog = LrApplication.activeCatalog()
  catalog:withWriteAccessDo("Edgeprint: film keyword", function()
    local parent
    if parentName and parentName ~= "" then
      parent = catalog:createKeyword(parentName, {}, false, nil, true)
    end
    local kw = catalog:createKeyword(film.name, {}, true, parent, true)
    for _, photo in ipairs(photos) do photo:addKeyword(kw) end
  end, { timeout = 30 })
end

--- Writes `request` to `photos`. Returns a report:
---   { ok, written, offline = {paths}, notSaved = {paths}, notRefreshed = {paths}, errors = {...},
---     warnings = {...}, manualRead = bool, canceled = bool }
function Writer.write(context, photos, request)
  local prefs = Settings.prefs()
  local report = { ok = false, written = 0, offline = {}, notSaved = {}, notRefreshed = {}, errors = {}, warnings = {} }

  local args, problems = ExifArgs.build(request)
  if #problems > 0 then
    report.errors = problems
    return report
  end
  if #args == 0 then
    report.errors[1] = I18n.t("dialog.nothing")
    return report
  end
  local exe = Settings.exiftool()
  if not exe then
    report.errors[1] = I18n.t("error.noExiftool")
    return report
  end

  local version = Writer.exiftoolVersion(exe)
  if not Exiftool.versionAtLeast(version, Exiftool.MIN_VERSION) then
    local found = version:match("%d+%.%d+") or "?"
    report.errors[1] = I18n.t("error.exiftoolOld", found, Exiftool.MIN_VERSION, exe)
    return report
  end

  local targets, offline = collectTargets(photos)
  report.offline = offline
  if #targets == 0 then
    report.errors[1] = I18n.t("error.allOffline")
    return report
  end

  local progress = LrProgressScope { title = "Edgeprint", functionContext = context }
  local supported = hasMethod(targets[1].photo, "saveMetadata") and hasMethod(targets[1].photo, "readMetadata")
  local roundTrip = prefs.readBack and supported
  report.manualRead = prefs.readBack and not supported

  if roundTrip then
    progress:setCaption(I18n.t("progress.save"))
    local saved, unsaved = saveAndSettle(targets, progress)
    if progress:isCanceled() then
      report.canceled = true
      return report
    end
    for _, t in ipairs(unsaved) do report.notSaved[#report.notSaved + 1] = t.path end
    targets = saved
    if #targets == 0 then
      report.errors[1] = I18n.t("error.nothingSaved")
      return report
    end
  end

  progress:setCaption(I18n.t("progress.write"))
  local paths = {}
  for i, t in ipairs(targets) do paths[i] = t.path end
  local result = Writer.runExiftool(exe, args, paths, prefs.keepBackup)

  -- Raw files written above: their .xmp sidecar gets the same values as XMP tags, or it keeps the old lens.
  local sidecars = {}
  for _, t in ipairs(targets) do
    local sidecar = sidecarPath(t.path, t.format)
    if sidecar and result.ok[Exiftool.pathKey(t.path)] and LrFileUtils.exists(sidecar) == "file" then
      t.sidecar = sidecar
      sidecars[#sidecars + 1] = sidecar
    end
  end
  local sideResult = { updated = 0, unchanged = 0, errors = {}, warnings = {}, ok = {} }
  if #sidecars > 0 then
    sideResult = Writer.runExiftool(exe, ExifArgs.sidecarArgs(args), sidecars, prefs.keepBackup)
  end
  for _, r in ipairs({ result, sideResult }) do
    for _, e in ipairs(r.errors) do report.errors[#report.errors + 1] = e end
    for _, w in ipairs(r.warnings) do report.warnings[#report.warnings + 1] = w end
  end
  progress:setPortionComplete(2, 3)

  -- Files exiftool wrote or found already up to date (and their sidecar, when there is one).
  local done, donePaths = {}, {}
  for _, t in ipairs(targets) do
    if result.ok[Exiftool.pathKey(t.path)] and (not t.sidecar or sideResult.ok[Exiftool.pathKey(t.sidecar)]) then
      done[#done + 1] = t
      donePaths[t.path] = true
    end
  end
  -- A raw whose file was already up to date but whose sidecar was not still counts as written.
  -- (Approximate for mixed batches: the larger of the two runs' counts, never more than the done files.)
  report.written = math.min(math.max(result.updated, sideResult.updated), #done)
  report.unchanged = math.max(#done - report.written, 0)

  if roundTrip and result.updated + sideResult.updated > 0 then
    progress:setCaption(I18n.t("progress.read"))
    for _, t in ipairs(done) do pcall(function() t.photo:readMetadata() end) end
    if request.lens then
      for _, t in ipairs(waitForLens(done, request.lens.model)) do
        report.notRefreshed[#report.notRefreshed + 1] = t.path
      end
    end
  end

  -- Keywords only for photos whose file was actually written (virtual copies included).
  if request.film and prefs.filmKeywords and #done > 0 then
    local keywordPhotos = {}
    for _, photo in ipairs(photos) do
      if donePaths[photo:getRawMetadata("path")] then keywordPhotos[#keywordPhotos + 1] = photo end
    end
    progress:setCaption(I18n.t("progress.keyword"))
    local ok, err = LrTasks.pcall(addFilmKeyword, keywordPhotos, request.film, prefs.keywordParent)
    if not ok then report.warnings[#report.warnings + 1] = I18n.t("error.keyword", tostring(err)) end
  end

  progress:done()
  report.ok = #report.errors == 0
  return report
end

return Writer
