return {
  LrSdkVersion = 10.0,
  LrSdkMinimumVersion = 10.0,
  LrToolkitIdentifier = "io.github.znznzna.edgeprint",
  LrPluginName = "Edgeprint",
  LrPluginInfoUrl = "https://github.com/znznzna/edgeprint",
  LrPluginInfoProvider = "PluginInfoProvider.lua",

  LrLibraryMenuItems = {
    { title = LOC "$$$/Edgeprint/Menu/Write=Edgeprint…", file = "MenuWrite.lua", enabledWhen = "photosSelected" },
    { title = LOC "$$$/Edgeprint/Menu/Repeat=Edgeprint: Write Same as Last Time", file = "MenuRepeat.lua", enabledWhen = "photosSelected" },
    { title = LOC "$$$/Edgeprint/Menu/Presets=Edgeprint: Manage Presets…", file = "MenuPresets.lua" },
  },
  LrExportMenuItems = {
    { title = LOC "$$$/Edgeprint/Menu/Write=Edgeprint…", file = "MenuWrite.lua", enabledWhen = "photosSelected" },
    { title = LOC "$$$/Edgeprint/Menu/Repeat=Edgeprint: Write Same as Last Time", file = "MenuRepeat.lua", enabledWhen = "photosSelected" },
    { title = LOC "$$$/Edgeprint/Menu/Presets=Edgeprint: Manage Presets…", file = "MenuPresets.lua" },
  },

  VERSION = { major = 0, minor = 2, revision = 0 },
}
