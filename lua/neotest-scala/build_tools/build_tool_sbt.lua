local lib = require("neotest.lib")
local treesitter = require("neotest-scala.treesitter")
local types = require("neotest-scala.types")

---@class neotestscala.SbtBuildTool : neotestscala.BuildTool
local M = {
    type = types.PROJECT_TYPES.SBT,
    root_markers = { "build.sbt" },
    default_runner = "bloop",
}

---Subprojects can have their own build.sbt, so the root is the topmost directory with one.
---@param nearest string
---@return string
function M.find_root(nearest)
    local root = nearest
    local parent = vim.fs.dirname(root)
    while parent ~= root and lib.files.exists(parent .. lib.files.sep .. "build.sbt") do
        root = parent
        parent = vim.fs.dirname(root)
    end
    return root
end

local val_query = [[
  (val_definition
    pattern: (identifier) @id
    value: (_) @value)
]]

---@class neotestscala.SbtProject
---@field id string the project's id (the name of the `lazy val` it's defined by)
---@field directory string its base directory, relative to the build's root

---Find the projects defined in a build.sbt, e.g.
---`lazy val core = (project in file("modules/core"))`, `lazy val util = project.in(file("util"))`
---or `lazy val api = project` (whose directory is its id).
---@async
---@param build_file string
---@return neotestscala.SbtProject[]
function M.find_projects(build_file)
    local content = lib.files.read(build_file)
    local projects = {}

    for captures in treesitter.iter_matches(val_query, content) do
        local id = vim.treesitter.get_node_text(captures.id, content)
        local value = vim.treesitter.get_node_text(captures.value, content):gsub("%s+", "")

        -- whitespace is removed, so `project in file(...)` reads `projectinfile(...)`
        local directory = value:match('^%(?project%.?in%(?file%("([^"]+)"%)')
            or value:match('^Project%("[^"]*",file%("([^"]+)"%)')
        if not directory and (value == "project" or value:match("^project%.")) then
            directory = id
        end
        if directory then
            directory = directory:gsub("^%./", ""):gsub("/$", "")
            table.insert(projects, { id = id, directory = directory == "" and "." or directory })
        end
    end

    return projects
end

---Find the id of the project containing a file: the one with the most specific directory.
---@async
---@param root string
---@param file_path string
---@return string|nil
function M.get_project_name(root, file_path)
    local build_file = root .. lib.files.sep .. "build.sbt"
    local relative = table.concat(require("neotest-scala.project").relative_segments(root, file_path), "/")

    local best, best_length = nil, -1
    for _, project in ipairs(M.find_projects(build_file)) do
        local directory = project.directory
        local matches = directory == "." or relative == directory or vim.startswith(relative, directory .. "/")
        local length = directory == "." and 0 or #directory
        if matches and length > best_length then
            best, best_length = project.id, length
        end
    end
    return best
end

---@async
function M.runner_project(runner, root, file_path)
    local project = M.get_project_name(root, file_path)
    if project and runner == "bloop" then
        -- sbt-bloop exports each project's tests as a separate `<id>-test` project
        return project .. "-test"
    end
    return project
end

return M
