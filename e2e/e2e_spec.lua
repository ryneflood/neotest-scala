-- End-to-end tests: run the fixture projects' tests the way neotest does (build_spec, run the
-- command in the spec's cwd, then results) with the real build tools.
--
-- Needs the JVM toolchain from the Nix shell. Uses bin/scala-runner unless NEOTEST_SCALA_RUNNER
-- gives another command, e.g. `java -jar .tests/scala-runner.jar` (see `just build-runner-jar`).
-- The sbt fixture is exported to bloop the first time, which takes a while.

local async = require("nio").tests
local nio = require("nio")
local discovery = require("neotest-scala.discovery")
local lib = require("neotest.lib")

local projects = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h") .. "/projects"
local runner_command = os.getenv("NEOTEST_SCALA_RUNNER")
local adapter = require("neotest-scala")({
    runner_command = runner_command and vim.split(runner_command, " ", { trimempty = true }) or nil,
})


---@async
local function exec(command, cwd)
    local result = nio.wrap(function(cb)
        vim.system(command, { cwd = cwd, text = true }, function(out)
            cb(out)
        end)
    end, 1)()
    return result
end

---Run a position like neotest does, returning its results.
---@async
---@param tree neotest.Tree the file's tree
---@param id string|nil the position to run (the whole file when nil)
local function run(tree, id)
    local node = id and tree:get_key(id) or tree
    assert(node, "no position " .. tostring(id))
    local specs = adapter.build_spec({ tree = node })
    specs = specs.command and { specs } or specs

    local all = {}
    for _, spec in ipairs(specs) do
        local out = exec(spec.command, spec.cwd)
        local output = nio.fn.tempname()
        lib.files.write(output, (out.stdout or "") .. (out.stderr or ""))
        for result_id, result in pairs(adapter.results(spec, { output = output, code = out.code }, node)) do
            all[result_id] = result
        end
    end
    return all
end

---@param results table<string, neotest.Result>
local function statuses(results)
    local by_id = {}
    for id, result in pairs(results) do
        by_id[id] = result.status
    end
    return by_id
end

---@async
local function discover(path)
    local tree = discovery.discover_positions(path)
    assert(tree, "nothing discovered in " .. path)
    return tree
end

local munit = {
    file = "MathSuite.scala",
    class = "demo.munit.MathSuite",
    expected = {
        ["demo.munit.MathSuite.adds numbers"] = "passed",
        ["demo.munit.MathSuite.fails on purpose"] = "failed",
        ["demo.munit.MathSuite.name with (parens) and $dollar"] = "passed",
        ["demo.munit.MathSuite.later"] = "skipped",
    },
    single = "demo.munit.MathSuite.name with (parens) and $dollar",
    failing = { id = "demo.munit.MathSuite.fails on purpose", line = 7 },
}

local fun_suite = {
    file = "StringFunSuite.scala",
    class = "demo.scalatest.StringFunSuite",
    expected = {
        ["demo.scalatest.StringFunSuite.upper cases"] = "passed",
        ["demo.scalatest.StringFunSuite.fails on purpose"] = "failed",
        ["demo.scalatest.StringFunSuite.later"] = "skipped",
    },
    single = "demo.scalatest.StringFunSuite.upper cases",
    failing = { id = "demo.scalatest.StringFunSuite.fails on purpose", line = 9 },
}

local fun_spec = {
    file = "StackSpec.scala",
    class = "demo.scalatest.StackSpec",
    expected = {
        ["demo.scalatest.StackSpec.A Stack starts empty"] = "passed",
        ["demo.scalatest.StackSpec.A Stack when pushed is non-empty"] = "passed",
        ["demo.scalatest.StackSpec.A Stack when pushed fails on purpose"] = "failed",
    },
    single = "demo.scalatest.StackSpec.A Stack when pushed is non-empty",
    suite = {
        id = "demo.scalatest.StackSpec.A Stack when pushed",
        expected = {
            ["demo.scalatest.StackSpec.A Stack when pushed is non-empty"] = "passed",
            ["demo.scalatest.StackSpec.A Stack when pushed fails on purpose"] = "failed",
        },
    },
    failing = { id = "demo.scalatest.StackSpec.A Stack when pushed fails on purpose", line = 14 },
}

local zio = {
    file = "ArithSpec.scala",
    class = "demo.zio.ArithSpec",
    expected = {
        ["demo.zio.ArithSpec.Arith adds"] = "passed",
        ["demo.zio.ArithSpec.Arith fails on purpose"] = "failed",
        ["demo.zio.ArithSpec.Arith later"] = "skipped",
    },
    single = "demo.zio.ArithSpec.Arith adds",
    suite = {
        id = "demo.zio.ArithSpec.Arith",
        expected = {
            ["demo.zio.ArithSpec.Arith adds"] = "passed",
            ["demo.zio.ArithSpec.Arith fails on purpose"] = "failed",
            ["demo.zio.ArithSpec.Arith later"] = "skipped",
        },
    },
    failing = { id = "demo.zio.ArithSpec.Arith fails on purpose", line = 10 },
}

---@param name string
---@param path_of fun(case: table): string
---@param cases table[]
local function describe_project(name, path_of, cases)
    describe(name, function()
        for _, case in ipairs(cases) do
            describe(case.class, function()
                async.it("runs the file", function()
                    local results = run(discover(path_of(case)))
                    assert.are.same(case.expected, statuses(results))
                end)

                async.it("runs the test class", function()
                    local tree = discover(path_of(case))
                    assert.are.same(case.expected, statuses(run(tree, case.class)))
                end)

                if case.suite then
                    async.it("runs a suite", function()
                        local tree = discover(path_of(case))
                        assert.are.same(case.suite.expected, statuses(run(tree, case.suite.id)))
                    end)
                end

                async.it("runs a single test", function()
                    local tree = discover(path_of(case))
                    assert.are.same({ [case.single] = "passed" }, statuses(run(tree, case.single)))
                end)

                async.it("reports where a test failed", function()
                    local tree = discover(path_of(case))
                    local result = run(tree, case.failing.id)[case.failing.id]
                    assert.are.same("failed", result.status)
                    assert.is_truthy(result.short, "no short summary")
                    assert.are.same(case.failing.line, result.errors and result.errors[1].line)
                    assert.is_truthy(lib.files.read(result.output):find("%S"), "empty output")
                end)
            end)
        end
    end)
end

describe_project("Mill (mill runner)", function(case)
    local module = ({ munit = "mu", scalatest = "st", zio = "zt" })[case.class:match("^demo%.(%w+)")]
    local package = case.class:match("^demo%.(%w+)")
    return ("%s/mill/%s/test/src/demo/%s/%s"):format(projects, module, package, case.file)
end, { munit, fun_suite, fun_spec, zio })

describe_project("scala-cli", function(case)
    local package = case.class:match("^demo%.(%w+)")
    local project = "scala-cli-" .. package
    return ("%s/%s/test/%s"):format(projects, project, case.file:gsub("%.scala$", ".test.scala"))
end, { munit, fun_suite, fun_spec, zio })

describe("sbt (bloop runner)", function()
    async.it("exports the build to bloop", function()
        if not lib.files.exists(projects .. "/sbt/.bloop/mu-test.json") then
            local out = exec({ "sbt", "-batch", "bloopInstall" }, projects .. "/sbt")
            assert.are.same(0, out.code, out.stdout)
        end
    end)
end)

describe_project("sbt (bloop runner)", function(case)
    local module = ({ munit = "mu", scalatest = "st", zio = "zt" })[case.class:match("^demo%.(%w+)")]
    local package = case.class:match("^demo%.(%w+)")
    return ("%s/sbt/%s/src/test/scala/demo/%s/%s"):format(projects, module, package, case.file)
end, { munit, fun_suite, fun_spec, zio })

describe("build failures", function()
    async.it("reports a compilation error on the tests, with a diagnostic where it is", function()
        nio.scheduler()
        local root = vim.fn.tempname()
        vim.fn.mkdir(root .. "/test", "p")
        local source = lib.files.read(projects .. "/scala-cli-munit/test/MathSuite.test.scala")
        lib.files.write(root .. "/project.scala", lib.files.read(projects .. "/scala-cli-munit/project.scala"))
        lib.files.write(root .. "/test/MathSuite.test.scala", (source:gsub("assertEquals%(1 %+ 1, 2%)", "assertEquals(1 + 1, 2")))
        local path = root .. "/test/MathSuite.test.scala"

        local results = run(discover(path))

        assert.are.same("failed", results["demo.munit.MathSuite.adds numbers"].status)
        assert.is_truthy(results[path], "no result for the file")
        assert.are.same(5, results[path].errors[1].line)
    end)
end)

describe("cleanup", function()
    async.it("stops the Mill daemon", function()
        exec({ "mill", "shutdown" }, projects .. "/mill")
    end)
end)
