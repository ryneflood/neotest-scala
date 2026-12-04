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

-- stack frames from test frameworks, effect systems and the JDK, which say nothing about the test
local framework_frame_prefixes = {
    "zio.",
    "java.",
    "javax.",
    "jdk.",
    "sun.",
    "scala.",
    "sbt.",
    "munit.",
    "org.scalatest.",
    "org.junit.",
    "cats.effect.",
    "mill.",
}

---@param line string without ANSI escape codes
---@return boolean
local function is_framework_frame(line)
    local frame = line:match("^%s*at%s+([%w_%.%$]+)%(")
    if not frame then
        return false
    end
    for _, prefix in ipairs(framework_frame_prefixes) do
        if vim.startswith(frame, prefix) then
            return true
        end
    end
    return false
end

---Remove blank lines at the start and end, and runs of blank lines.
---@param lines string[]
---@return string[]
local function squeeze_blank_lines(lines)
    local squeezed = {}
    for _, line in ipairs(lines) do
        local blank = vim.trim(M.strip_ansi(line)) == ""
        if not (blank and (#squeezed == 0 or vim.trim(M.strip_ansi(squeezed[#squeezed])) == "")) then
            table.insert(squeezed, line)
        end
    end
    while #squeezed > 0 and vim.trim(M.strip_ansi(squeezed[#squeezed])) == "" do
        table.remove(squeezed)
    end
    return squeezed
end

---A test's own output without the stack frames of test frameworks and the JDK.
---@param lines string[]
---@return string[]
function M.clean_test_output(lines)
    local cleaned = {}
    for _, line in ipairs(lines) do
        if not is_framework_frame(M.strip_ansi(line)) then
            table.insert(cleaned, line)
        end
    end
    return squeeze_blank_lines(cleaned)
end

-- lines of the build tool's output that are only about the build or repeat the results
local noise_patterns = {
    "^compiling %d+ .* sources? to ",
    "^done compiling$",
    "^Picked up [%w_]+_OPTIONS:",
    "^Mill version .* is different than configured",
    "^Configured version is .*%.mill%-version%)$",
    "^Running Test Class ",
    "^Executed in %d+ m?s$",
    "^Completed tests$",
}

---The output of a test run without what the build tool printed about the build, e.g. compiling
---and compiler warnings, or its and the framework's repeated summaries of failed tests.
---@param lines string[]
---@return string[]
function M.clean_run_output(lines)
    local cleaned = {}
    -- what's being skipped: a compiler warning (until a blank line), zio-test's summary of
    -- failures (until `Executed in`), or Mill's list of failed tests (its indented lines)
    local skipping = nil
    for _, line in ipairs(lines) do
        local plain = M.strip_ansi(line)
        local trimmed = vim.trim(plain)
        local keep = true
        if skipping == "warning" then
            keep = false
            if trimmed == "" then
                skipping = nil
            end
        elseif skipping == "summary" then
            keep = false
            if trimmed:match("^Executed in ") then
                skipping = nil
            end
        elseif skipping == "failed tests" and plain:match("^%s") then
            keep = false
        else
            skipping = nil
            if plain:match("^%[warn%]") then
                keep = false
                if not trimmed:match("warnings? found$") then
                    skipping = "warning"
                end
            elseif trimmed:match("^%d+ tests? passed%. %d+ tests? failed%. %d+ tests? ignored%.$") then
                keep = false
                skipping = "summary"
            elseif plain:match("^%[error%] .+ %d+ tests? failed:") then
                keep = false
                skipping = "failed tests"
            else
                for _, pattern in ipairs(noise_patterns) do
                    if trimmed:match(pattern) then
                        keep = false
                        break
                    end
                end
            end
        end
        if keep then
            table.insert(cleaned, line)
        end
    end
    return squeeze_blank_lines(cleaned)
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
    local run_output = result.output and M.clean_run_output(read_lines(result.output)) or {}

    local results = {}
    for index, test in ipairs(test_results) do
        local node = tree:get_key(test.id)
        local lines = test.output and read_lines(test.output) or {}
        local sections = {}
        if #lines > 0 then
            table.insert(sections, table.concat(M.clean_test_output(lines), "\n"))
        end
        if #run_output > 0 then
            table.insert(sections, table.concat(run_output, "\n"))
        end
        local output = result.output
        if #sections > 0 then
            output = spec.context.output_dir .. "/test-" .. index .. "-output.log"
            lib.files.write(output, table.concat(sections, "\n\n──── Output of the test run ────\n\n") .. "\n")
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
