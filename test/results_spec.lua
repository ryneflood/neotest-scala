local async = require("nio").tests
local discovery = require("neotest-scala.discovery")
local helpers = require("helpers")
local lib = require("neotest.lib")
local results = require("neotest-scala.results")

local suite = [[
package demo

class MathSuite extends munit.FunSuite {
  test("adds") {
    assertEquals(1 + 1, 2)
  }
  test("fails") {
    assertEquals(1 + 1, 3)
  }
}
]]

---@param data table|nil the content of results.json, or nil for none
---@param files? table<string, string> output files to create in the output directory
local function spec_with(data, files)
    local output_dir = vim.fn.tempname()
    vim.fn.mkdir(output_dir, "p")
    for name, content in pairs(files or {}) do
        lib.files.write(output_dir .. "/" .. name, content)
    end
    if data then
        lib.files.write(output_dir .. "/results.json", vim.json.encode(data))
    end
    return { context = { output_dir = output_dir } }, output_dir
end

describe("results.read", function()
    async.it("reads results, with each test's output, summary and failure location", function()
        local path = helpers.write_scala(suite, "MathSuite.scala")
        local tree = discovery.discover_positions(path)
        local spec, output_dir = spec_with(nil, {
            ["test-1.log"] = table.concat({
                "\27[91m==> X \27[0mdemo.MathSuite.fails  0.012s munit.ComparisonFailException: /src/demo/MathSuite.scala:8",
                "7:  test(\"fails\") {",
                "8:    assertEquals(1 + 1, 3)",
            }, "\n"),
        })
        lib.files.write(
            output_dir .. "/results.json",
            vim.json.encode({
                results = {
                    { id = "demo.MathSuite.adds", status = "passed" },
                    { id = "demo.MathSuite.fails", status = "failed", output = output_dir .. "/test-1.log" },
                },
            })
        )

        local read = results.read(spec, { output = "/tmp/full-output", code = 1 }, tree)

        assert.are.same({ status = "passed", output = "/tmp/full-output" }, read["demo.MathSuite.adds"])
        local failed = read["demo.MathSuite.fails"]
        assert.are.same("failed", failed.status)
        assert.matches("==> X \27%[0mdemo.MathSuite.fails", lib.files.read(failed.output))
        assert.matches("^==> X demo.MathSuite.fails", failed.short)
        assert.are.same(7, failed.errors[1].line)
    end)

    async.it("shows the test run's output (e.g. what tests printed) after a test's own output", function()
        local path = helpers.write_scala(suite, "MathSuite.scala")
        local tree = discovery.discover_positions(path)
        local spec, output_dir = spec_with(nil, {
            ["test-1.log"] = "java.lang.Exception: 0 was not equal to 2\n    at /src/demo/MathSuite.scala:8",
            ["run.log"] = "Running Test Class demo.MathSuite\nIncoming data: List()\n  + adds",
        })
        lib.files.write(
            output_dir .. "/results.json",
            vim.json.encode({
                results = {
                    { id = "demo.MathSuite.adds", status = "passed" },
                    { id = "demo.MathSuite.fails", status = "failed", output = output_dir .. "/test-1.log" },
                },
            })
        )

        local read = results.read(spec, { output = output_dir .. "/run.log", code = 1 }, tree)

        assert.matches("Incoming data: List%(%)", lib.files.read(read["demo.MathSuite.adds"].output))
        local failed = read["demo.MathSuite.fails"]
        local content = lib.files.read(failed.output)
        assert.matches("^java.lang.Exception: 0 was not equal to 2", content)
        assert.matches("Output of the test run", content)
        assert.matches("Incoming data: List%(%)", content)
        assert.matches("^java.lang.Exception: 0 was not equal to 2", failed.short)
        assert.are.same(7, failed.errors[1].line)
    end)

    async.it("reports a compilation error on every test, with diagnostics on the file", function()
        local root = helpers.make_project({ ["mu/test/src/demo/MathSuite.scala"] = suite })
        local path = root .. "/mu/test/src/demo/MathSuite.scala"
        local tree = discovery.discover_positions(path)
        local spec = spec_with({
            results = {},
            error = "[E] [E1] mu/test/src/demo/MathSuite.scala:6:3\n[E]      ')' expected, but '}' found",
        })

        local read = results.read(spec, { output = "/tmp/full-output", code = 1 }, tree)

        assert.are.same("failed", read["demo.MathSuite.adds"].status)
        assert.matches("expected, but", read["demo.MathSuite.fails"].short)
        assert.are.same({ { line = 5, message = "')' expected, but '}' found" } }, read[path].errors)
    end)

    async.it("explains when the runner didn't report anything", function()
        local path = helpers.write_scala(suite, "MathSuite.scala")
        local tree = discovery.discover_positions(path)

        local read = results.read(spec_with(nil), { output = "/does/not/exist", code = 1 }, tree)

        assert.are.same("failed", read["demo.MathSuite.adds"].status)
        assert.matches("didn't report any results", read["demo.MathSuite.adds"].short)
    end)

    async.it("doesn't report results for debugging sessions", function()
        local path = helpers.write_scala(suite, "MathSuite.scala")
        local tree = discovery.discover_positions(path)

        assert.are.same({}, results.read({ context = { dap = true } }, { output = "", code = 0 }, tree))
    end)
end)

describe("results.parse_compile_errors", function()
    it("parses errors from bloop, scala-cli and Mill", function()
        local output = table.concat({
            "\27[31m[E]\27[0m [E1] mu/test/src/A.scala:6:3",
            "[E]      ')' expected, but '}' found",
            "[error] ./test/B.test.scala:2:10",
            "[error] Not found: foo",
            "[error] /abs/path/C.scala:4:1: type mismatch",
        }, "\n")

        assert.are.same({
            { path = "mu/test/src/A.scala", line = 5, message = "')' expected, but '}' found" },
            { path = "test/B.test.scala", line = 1, message = "Not found: foo" },
            { path = "/abs/path/C.scala", line = 3, message = "type mismatch" },
        }, results.parse_compile_errors(output))
    end)
end)

describe("results output cleaning", function()
    it("keeps a test's failure without the frameworks' and JDK's stack frames", function()
        assert.are.same({
            "java.lang.Exception:   - adds",
            "    ✗ 0 was not equal to 2",
            "    at /src/demo/SyncSpec.scala:26",
            "    at demo.SyncSpec.helper(SyncSpec.scala:40)",
        }, results.clean_test_output({
            "java.lang.Exception:   - adds",
            "    ✗ 0 was not equal to 2",
            "    at /src/demo/SyncSpec.scala:26",
            "    at zio.test.sbt.ZTestEvent$.convertTestEvent(ZTestEvent.scala:39)",
            "    at demo.SyncSpec.helper(SyncSpec.scala:40)",
            "    at zio.internal.FiberRuntime.run(FiberRuntime.scala:160)",
            "    at java.util.concurrent.ThreadPoolExecutor.runWorker(ThreadPoolExecutor.java:1144)",
            "    at java.lang.Thread.run(Thread.java:1583)",
            "",
        }))
    end)

    it("keeps what the tests printed and their report, without the build's output and repeated summaries", function()
        local run = {
            "compiling 1 Scala source to out/source/compile.dest/classes ...",
            "[warn] source/src/DiffStaffPipeline.scala:44:22",
            "      case Ior.Right(curr) =>",
            "                     ^^^^",
            "unused pattern variable",
            "",
            "[warn] one warning found",
            "done compiling",
            "Picked up _JAVA_OPTIONS: -Xmx8g -Xss4m",
            "Running Test Class demo.SyncSpec",
            "\27[32m+\27[0m Sync Staff Pipeline",
            "STUFF",
            "STUFF",
            "  - produces an addition",
            "    ✗ 0 was not equal to 2",
            "    at /src/demo/SyncSpec.scala:26",
            "",
            "0 tests passed. 1 tests failed. 0 tests ignored.",
            "",
            "",
            "  - Sync Staff Pipeline / produces an addition",
            "    ✗ 0 was not equal to 2",
            "    at /src/demo/SyncSpec.scala:26",
            "",
            "Executed in 260 ms",
            "",
            "Completed tests",
            "[error] source.test.testOnly 1 tests failed: ",
            "  demo.SyncSpec Sync Staff Pipeline - produces an addition",
            "",
        }

        assert.are.same({
            "\27[32m+\27[0m Sync Staff Pipeline",
            "STUFF",
            "STUFF",
            "  - produces an addition",
            "    ✗ 0 was not equal to 2",
            "    at /src/demo/SyncSpec.scala:26",
        }, results.clean_run_output(run))
    end)

    it("keeps compilation errors and other output it doesn't recognise", function()
        local run = {
            "[error] source/src/A.scala:6:3: ')' expected",
            "Test run demo.MathSuite started",
            "==> X demo.MathSuite.fails",
        }
        assert.are.same(run, results.clean_run_output(run))
    end)
end)
