local LrTasks = import "LrTasks"

LrTasks.startAsyncTask(function()
  require("Run").repeatLast()
end)
