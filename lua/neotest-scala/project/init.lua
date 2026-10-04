local lib = require("neotest.lib")

---@class neotestscala.BuildTool
---@field type neotestscala.ProjectType
---@field root_markers string[] files that mark the root of a project
---@field default_runner string the runner used unless configured otherwise
---@field find_root? fun(path: string): string|nil override for finding the project root
---@field runner_project async fun(runner: string, root: string, file_path: string): string|nil the name `runner` knows the test project containing `file_path` by

local M = {}

local build_tools = {
    require("neotest-scala.build_tools.build_tool_sbt"),
    require("neotest-scala.build_tools.build_tool_mill"),
    require("neotest-scala.build_tools.build_tool_scala_cli"),
}

local all_markers = {}
for _, build_tool in ipairs(build_tools) do
    vim.list_extend(all_markers, build_tool.root_markers)
end

---@class neotestscala.Project
---@field root string
---@field build_tool neotestscala.BuildTool

---Find the project containing a path: the nearest directory with a build file of any supported
---build tool.
---@param path string a file or directory
---@return neotestscala.Project|nil
function M.find(path)
    local nearest = lib.files.match_root_pattern(unpack(all_markers))(path)
    if not nearest then
        return nil
    end
    for _, build_tool in ipairs(build_tools) do
        for _, marker in ipairs(build_tool.root_markers) do
            if lib.files.exists(nearest .. lib.files.sep .. marker) then
                local root = build_tool.find_root and build_tool.find_root(nearest) or nearest
                return { root = root, build_tool = build_tool }
            end
        end
    end
    return nil
end

---@param path string
---@return neotestscala.ProjectType|nil
function M.get_project_type(path)
    local project = M.find(path)
    return project and project.build_tool.type
end

---@param path string
---@return neotestscala.BuildTool|nil
function M.get_project_build_tool(path)
    local project = M.find(path)
    return project and project.build_tool
end

---@param path string
---@return string|nil
function M.get_project_root(path)
    local project = M.find(path)
    return project and project.root
end

---The path of a file relative to a directory, split into its components.
---@param root string
---@param file_path string
---@return string[]
function M.relative_segments(root, file_path)
    local relative = vim.fs.relpath(root, file_path) or file_path
    return vim.split(relative, "/", { plain = true, trimempty = true })
end

return M
