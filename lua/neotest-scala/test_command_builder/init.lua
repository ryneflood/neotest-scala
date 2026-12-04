local M = {}

---@class neotestscala.RunnerInvocation
---@field runner string bloop, mill or scala-cli
---@field project string the runner's name for the test project
---@field framework string
---@field kind string
---@field suites string[]
---@field test_path string|nil
---@field test_name string|nil
---@field output_dir string where the runner writes its results

---Build the command to run tests with the runner, as a list of arguments.
---@param runner_command string[] the command that starts the runner
---@param invocation neotestscala.RunnerInvocation
---@return string[]
function M.build_command(runner_command, invocation)
    local command = vim.list_extend({}, runner_command)
    vim.list_extend(command, {
        "--runner",
        invocation.runner,
        "--project",
        invocation.project,
        "--framework",
        invocation.framework,
    })
    for _, suite in ipairs(invocation.suites) do
        vim.list_extend(command, { "--only", suite })
    end
    if invocation.test_path then
        vim.list_extend(command, { "--test", invocation.test_path })
    end
    if invocation.test_name then
        vim.list_extend(command, { "--test-name", invocation.test_name })
    end
    vim.list_extend(command, { "--kind", invocation.kind, "--to", invocation.output_dir })
    return command
end

return M
