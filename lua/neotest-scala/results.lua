local lib = require("neotest.lib")

local M = {}

---@param line string
---@return string
function M.strip_ansi(line)
    local stripped = line:gsub("\27%[[%d;]*m", "")
    return stripped
end

---@param path string
---@return string[]
local function read_lines(path)
    local ok, content = pcall(lib.files.read, path)
    if not ok or not content then
        return {}
    end
    return vim.split(content, "\n", { plain = true })
end

---The first few non-empty lines of a test's output, for neotest's short summary.
---@param lines string[]
---@return string|nil
local function summarize(lines)
    local summary = {}
    for _, line in ipairs(lines) do
        local stripped = vim.trim(M.strip_ansi(line))
        if stripped ~= "" then
            table.insert(summary, stripped)
            if #summary == 5 then
                break
            end
        end
    end
    return #summary > 0 and table.concat(summary, "\n") or nil
end

---Find where a failed test failed: the first `<file name>:<line>` in its output that refers to the
---test's own file (frameworks report it in the failure message or the stack trace).
---@param lines string[]
---@param file_path string
---@return integer|nil 0-based line number
function M.failure_line(lines, file_path)
    local file_name = vim.fs.basename(file_path)
    local pattern = vim.pesc(file_name) .. ":(%d+)"
    for _, line in ipairs(lines) do
        local line_number = M.strip_ansi(line):match(pattern)
        if line_number then
            return tonumber(line_number) - 1
        end
    end
    return nil
end

---@class neotestscala.CompileError
---@field path string as reported by the build tool, absolute or relative to the project
---@field line integer 0-based
---@field message string

---Find compilation errors in a build tool's output, e.g. bloop's
---`[E] [E1] foo/src/A.scala:6:3` followed by `[E]      ')' expected, but '}' found`, or
---`[error] ./A.scala:6:3` / `[error] /abs/A.scala:6:3: message` from scala-cli and Mill.
---@param text string
---@return neotestscala.CompileError[]
function M.parse_compile_errors(text)
    local lines = vim.split(M.strip_ansi(text), "\n", { plain = true })
    local errors = {}
    for i, line in ipairs(lines) do
        local path, line_number, rest = line:match("([^%s%[%]]+%.scala):(%d+):%d+:?%s*(.*)$")
        if path then
            local message = vim.trim(rest)
            if message == "" and lines[i + 1] then
                message = vim.trim((lines[i + 1]:gsub("^%s*%[%w+%]", ""):gsub("^%s*%[%w+%]", "")))
            end
            table.insert(errors, {
                path = path:gsub("^%./", ""),
                line = tonumber(line_number) - 1,
                message = message ~= "" and message or "Compilation failed",
            })
        end
    end
    return errors
end

---@param absolute string
---@param reported string
local function same_file(absolute, reported)
    return absolute == reported or vim.endswith(absolute, "/" .. reported)
end

---Mark every test in the run as failed with the error, putting any compilation errors on their files.
---@param tree neotest.Tree
---@param message string
---@param output string|nil
---@return table<string, neotest.Result>
local function error_results(tree, message, output)
    local results = {}
    local files = {}
    for _, node in tree:iter_nodes() do
        local position = node:data()
        files[position.path] = true
        if position.type == "test" then
            results[position.id] = { status = "failed", short = message, output = output }
        end
    end
    if vim.tbl_isempty(results) then
        results[tree:data().id] = { status = "failed", short = message, output = output }
    end

    for _, err in ipairs(M.parse_compile_errors(message)) do
        for file in pairs(files) do
            if same_file(file, err.path) then
                results[file] = results[file] or { status = "failed", short = message, output = output, errors = {} }
                results[file].errors = results[file].errors or {}
                table.insert(results[file].errors, { line = err.line, message = err.message })
            end
        end
    end
    return results
end

---Read the results the runner wrote to `results.json` in the spec's output directory.
---@async
---@param spec neotest.RunSpec
---@param result neotest.StrategyResult
---@param tree neotest.Tree
---@return table<string, neotest.Result>
function M.read(spec, result, tree)
    if spec.context.dap then
        -- tests run under the debugger report their results in the debug console
        return {}
    end
    local results_file = spec.context.output_dir .. "/results.json"
    local ok, content = pcall(lib.files.read, results_file)
    local decoded_ok, data = false, nil
    if ok and content then
        decoded_ok, data = pcall(vim.json.decode, content, { luanil = { object = true, array = true } })
    end

    if not decoded_ok or type(data) ~= "table" then
        -- the runner itself failed; its output may still explain why
        local output = table.concat(read_lines(result.output), "\n")
        local message = "neotest-scala: the test runner didn't report any results, see the output for details"
        if output ~= "" and #M.parse_compile_errors(output) > 0 then
            message = message .. "\n" .. output
        end
        return error_results(tree, message, result.output)
    end

    local test_results = data.results or {}
    if data.error and #test_results == 0 then
        return error_results(tree, data.error, result.output)
    end

    -- the build tool's output has whatever the tests printed (e.g. debug logging), which the
    -- runner can't attribute to single tests, so show it after each test's own output
    local run_output = result.output and table.concat(read_lines(result.output), "\n") or ""

    local results = {}
    for index, test in ipairs(test_results) do
        local node = tree:get_key(test.id)
        local lines = test.output and read_lines(test.output) or {}
        local output = test.output or result.output
        if test.output and vim.trim(run_output) ~= "" then
            output = spec.context.output_dir .. "/test-" .. index .. "-with-run-output.log"
            lib.files.write(
                output,
                table.concat(lines, "\n") .. "\n\n──── Output of the test run ────\n\n" .. run_output
            )
        end
        local neotest_result = {
            status = test.status,
            output = output,
            short = summarize(lines),
        }
        if test.status == "failed" and node then
            local line = M.failure_line(lines, node:data().path)
            if line then
                neotest_result.errors = { { line = line, message = neotest_result.short or "Test failed" } }
            end
        end
        results[test.id] = neotest_result
    end
    return results
end

return M
