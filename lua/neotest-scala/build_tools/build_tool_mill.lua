local types = require("neotest-scala.types")

---@class neotestscala.MillBuildTool : neotestscala.BuildTool
local M = {
    type = types.PROJECT_TYPES.MILL,
    -- build.mill (and build.mill.yaml) for Mill 1.x, build.sc for Mill 0.x
    root_markers = { "build.mill", "build.mill.yaml", "build.sc" },
    default_runner = "mill",
}

---Find the test module containing a file from its path, for the default layout
---(`foo/bar/test/src/...` is in `foo.bar.test`) and the Maven/sbt-style one
---(`foo/src/test/scala/...` is in `foo.test`).
---@param root string
---@param file_path string
---@return string|nil
function M.get_project_name(root, file_path)
    local segments = require("neotest-scala.project").relative_segments(root, file_path)

    -- the first match is the module boundary; deeper ones are package directories
    for i = 1, #segments - 1 do
        if segments[i] == "test" and segments[i + 1] == "src" then
            return table.concat(vim.list_slice(segments, 1, i), ".")
        end
        if segments[i] == "src" and segments[i + 1] == "test" then
            local module = vim.list_slice(segments, 1, i - 1)
            table.insert(module, "test")
            return table.concat(module, ".")
        end
    end
    return nil
end

function M.runner_project(_, root, file_path)
    -- Mill's bloop export names projects after their modules too
    return M.get_project_name(root, file_path)
end

return M
