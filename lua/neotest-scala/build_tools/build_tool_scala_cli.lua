local types = require("neotest-scala.types")

---@class neotestscala.ScalaCliBuildTool : neotestscala.BuildTool
local M = {
    type = types.PROJECT_TYPES.SCALA_CLI,
    root_markers = { "project.scala" },
    default_runner = "scala-cli",
}

---scala-cli runs the project in the current (root) directory.
function M.get_project_name()
    return "."
end

function M.runner_project()
    return "."
end

return M
