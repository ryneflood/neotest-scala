local M = {}

---The URI of the build target containing the tests, as Metals knows it. This is bloop's format
---(`<project directory URI>/?id=<project>`), which Metals uses with its default build server
---(bloop) for sbt and Mill projects.
---@async
---@param root string
---@param bloop_project string
---@return string
function M.default_build_target_uri(root, bloop_project)
    local directory = root
    local ok, content = pcall(require("neotest.lib").files.read, root .. "/.bloop/" .. bloop_project .. ".json")
    if ok and content then
        local decoded_ok, config = pcall(vim.json.decode, content)
        if decoded_ok and type(config) == "table" and config.project and config.project.directory then
            directory = config.project.directory
        end
    end
    return vim.uri_from_fname(directory) .. "/?id=" .. bloop_project
end

---@param tree neotest.Tree
---@return string[]
local function test_names_below(tree, class_id)
    local names = {}
    for _, node in tree:iter_nodes() do
        local position = node:data()
        if position.type == "test" then
            table.insert(names, position.id:sub(#class_id + 2))
        end
    end
    return names
end

---Build an nvim-dap configuration that nvim-metals runs through Metals' debug adapter.
---@param tree neotest.Tree
---@param target neotestscala.RunTarget
---@param build_target_uri string|nil
---@return table|nil
function M.strategy_config(tree, target, build_target_uri)
    local position = tree:data()

    if position.type == "dir" then
        return nil
    end

    if position.type == "file" then
        return {
            type = "scala",
            request = "launch",
            name = "NeotestScala",
            metals = { runType = "testFile", path = position.path },
        }
    end

    local metals
    if position.kind == "class" then
        metals = { testClass = position.id }
    elseif build_target_uri then
        local class_id = target.suites[1]
        -- a ScalaTestSuitesDebugRequest, for single tests or the tests in a suite
        metals = {
            target = { uri = build_target_uri },
            requestData = {
                suites = { { className = class_id, tests = test_names_below(tree, class_id) } },
                jvmOptions = {},
                environmentVariables = {},
            },
        }
    else
        -- without a build target, debug the whole test class
        metals = { testClass = target.suites[1] }
    end

    return {
        type = "scala",
        request = "launch",
        -- nvim-metals passes the `metals` table to Metals unchanged for this name
        name = "from_lens",
        metals = metals,
    }
end

return M
