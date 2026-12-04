local lib = require("neotest.lib")
local nio = require("nio")
local dap = require("neotest-scala.dap")
local discovery = require("neotest-scala.discovery")
local project = require("neotest-scala.project")
local results = require("neotest-scala.results")
local run_target = require("neotest-scala.run_target")
local test_command_builder = require("neotest-scala.test_command_builder")

---@class neotestscala.Config
---@field runner_command? string[] the command that starts the test runner (defaults to the bundled `bin/scala-runner`)
---@field runners? table<neotestscala.ProjectType, string> the runner used for each build tool, e.g. `{ mill = "bloop" }`
---@field is_test_file? fun(file_path: string): boolean
---@field build_target_uri? async fun(root: string, bloop_project: string): string the build target Metals debugs tests in

local function bundled_runner()
    for _, path in ipairs(vim.api.nvim_get_runtime_file("bin/scala-runner", true)) do
        if vim.endswith(path, ("neotest-scala%sbin%sscala-runner"):format(lib.files.sep, lib.files.sep)) then
            return path
        end
    end
    error("neotest-scala: bin/scala-runner not found in the runtimepath")
end

---Test files are named like `FooSuite.scala`, `FooSpec.scala`, `FooTest(s).scala` or `Foo.test.scala`.
---@param file_path string
---@return boolean
local function default_is_test_file(file_path)
    if not vim.endswith(file_path, ".scala") then
        return false
    end
    local name = vim.fs.basename(file_path):sub(1, -#".scala" - 1)
    for _, suffix in ipairs({ "Tests?", "Specs?", "Suites?" }) do
        -- a capitalized suffix, so `Latest.scala` isn't a test file
        if name:match("%w" .. suffix .. "$") or name:match("^" .. suffix .. "$") then
            return true
        end
    end
    return name:match("[%._%-]test$") ~= nil or name:match("[%._%-]spec$") ~= nil
end

-- build output and tool directories never contain tests
local ignored_dirs = {
    [".bloop"] = true,
    [".bsp"] = true,
    [".direnv"] = true,
    [".git"] = true,
    [".idea"] = true,
    [".metals"] = true,
    [".scala-build"] = true,
    ["node_modules"] = true,
    ["out"] = true,
    ["target"] = true,
}

---@param config neotestscala.Config|nil
---@return neotest.Adapter
return function(config)
    config = config or {}
    local runners = config.runners or {}

    ---@async
    ---@param target neotestscala.RunTarget
    local function resolve(target)
        local found = project.find(target.file)
        if not found then
            error("neotest-scala: no sbt, Mill or scala-cli project found for " .. target.file, 0)
        end
        if not target.framework then
            error("neotest-scala: couldn't detect the test framework used in " .. target.file, 0)
        end
        local runner = runners[found.build_tool.type] or found.build_tool.default_runner
        local runner_project = found.build_tool.runner_project(runner, found.root, target.file)
        if not runner_project then
            error("neotest-scala: couldn't find the test project containing " .. target.file, 0)
        end
        return found, runner, runner_project
    end

    ---@type neotest.Adapter
    return {
        name = "neotest-scala",

        root = function(dir)
            local found = project.find(dir)
            return found and found.root
        end,

        filter_dir = function(name, rel_path)
            if ignored_dirs[name] then
                return false
            end
            -- sbt's build definition
            return rel_path ~= "project"
        end,

        is_test_file = config.is_test_file or default_is_test_file,

        discover_positions = function(path)
            return discovery.discover_positions(path)
        end,

        ---@param args neotest.RunArgs
        ---@return neotest.RunSpec|neotest.RunSpec[]|nil
        build_spec = function(args)
            local targets = run_target.from_tree(args.tree)
            if #targets == 0 then
                return nil
            end
            local runner_command = config.runner_command or { bundled_runner() }

            -- run each project's tests for each framework together
            local groups, order = {}, {}
            for _, target in ipairs(targets) do
                local found, runner, runner_project = resolve(target)
                local key = table.concat({ found.root, runner, runner_project, target.framework }, "\0")
                if not groups[key] then
                    groups[key] = { project = found, runner = runner, runner_project = runner_project, targets = {} }
                    table.insert(order, key)
                end
                table.insert(groups[key].targets, target)
            end

            local specs = {}
            for _, key in ipairs(order) do
                local group = groups[key]
                local first = group.targets[1]
                local suites = {}
                for _, target in ipairs(group.targets) do
                    vim.list_extend(suites, target.suites)
                end

                local output_dir = nio.fn.tempname()
                local command = test_command_builder.build_command(runner_command, {
                    runner = group.runner,
                    project = group.runner_project,
                    framework = first.framework,
                    kind = first.kind,
                    suites = suites,
                    test_path = first.test_path,
                    test_name = first.test_name,
                    output_dir = output_dir,
                })

                local strategy
                if args.strategy == "dap" and #targets == 1 then
                    local build_target_uri = (config.build_target_uri or dap.default_build_target_uri)(
                        group.project.root,
                        group.project.build_tool.runner_project("bloop", group.project.root, first.file)
                    )
                    strategy = dap.strategy_config(args.tree, first, build_target_uri)
                end

                table.insert(specs, {
                    command = command,
                    cwd = group.project.root,
                    strategy = strategy,
                    context = { output_dir = output_dir, dap = strategy ~= nil },
                })
            end

            return #specs == 1 and specs[1] or specs
        end,

        ---@async
        ---@param spec neotest.RunSpec
        ---@param result neotest.StrategyResult
        ---@param tree neotest.Tree
        ---@return table<string, neotest.Result>
        results = function(spec, result, tree)
            return results.read(spec, result, tree)
        end,
    }
end
