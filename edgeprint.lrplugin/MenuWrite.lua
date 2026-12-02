local LrTasks = import "LrTasks"

LrTasks.startAsyncTask(function()
  require("Run").dialog()
end)
