local LrTasks = import "LrTasks"

LrTasks.startAsyncTask(function()
  require("Run").presets()
end)
