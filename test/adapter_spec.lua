local async = require("nio").tests
local discovery = require("neotest-scala.discovery")
local helpers = require("helpers")

local adapter = require("neotest-scala")({ runner_command = { "scala-runner" } })

---@param command string[]
---@param flag string
---@return string[]
local function values_of(command, flag)
    local values = {}
    for i, arg in ipairs(command) do
        if arg == flag then
            table.insert(values, command[i + 1])
        end
    end
    return values
end

describe("adapter", function()
    describe("root", function()
        it("finds the root of Mill, sbt and scala-cli projects", function()
            for _, name in ipairs({ "mill-project", "sbt-project", "scala-cli-project" }) do
                local dir = helpers.resource("projects/" .. name)
                assert.are.same(dir, adapter.root(dir))
            end
        end)

        it("doesn't match other projects", function()
            assert.is_nil(adapter.root(helpers.resource("projects/unsupported-project")))
        end)
    end)

    describe("is_test_file", function()
        for _, case in ipairs({
            { "foo.bar.baz", false },
            { "FooSuite.scala", true },
            { "FooTest.scala", true },
            { "FooSpec.scala", true },
            { "/a/test/src/foo/FooSpec.scala", true },
            { "Foo.test.scala", true },
            { "FooSpecBar.scala", false },
            { "FooSuiteBar.scala", false },
            { "FooTestBar.scala", false },
            { "Latest.scala", false },
        }) do
            it(("%s a test file: %s"):format(case[2] and "is" or "isn't", case[1]), function()
                assert.are.same(case[2], adapter.is_test_file(case[1]))
            end)
        end

        it("can be configured", function()
            local configured = require("neotest-scala")({
                is_test_file = function(path)
                    return vim.endswith(path, "Checks.scala")
                end,
            })
            assert.is_true(configured.is_test_file("FooChecks.scala"))
            assert.is_false(configured.is_test_file("FooSpec.scala"))
        end)
    end)

    describe("filter_dir", function()
        it("skips build output and tool directories", function()
            assert.is_false(adapter.filter_dir("target", "core/target", "/p"))
            assert.is_false(adapter.filter_dir("out", "out", "/p"))
            assert.is_false(adapter.filter_dir(".bloop", ".bloop", "/p"))
            assert.is_false(adapter.filter_dir("project", "project", "/p"))
            assert.is_true(adapter.filter_dir("test", "foo/test", "/p"))
            assert.is_true(adapter.filter_dir("project", "foo/project", "/p"))
        end)
    end)

    describe("build_spec", function()
        local munit_suite = [[
            package demo
            class MathSuite extends munit.FunSuite {
              test("adds $dollar") {}
            }
        ]]
        local zio_spec = [[
            package demo
            object ArithSpec extends ZIOSpecDefault { def spec = suite("Arith")(test("adds") { assertTrue(true) }) }
        ]]

        async.it("runs a Mill test with the mill runner, in the project's root", function()
            local root = helpers.make_project({
                ["build.mill"] = "",
                ["mu/test/src/demo/MathSuite.scala"] = munit_suite,
            })
            local tree = discovery.discover_positions(root .. "/mu/test/src/demo/MathSuite.scala")

            local spec = adapter.build_spec({ tree = helpers.node(tree, "demo.MathSuite.adds $dollar") })

            assert.are.same(root, spec.cwd)
            assert.are.same("scala-runner", spec.command[1])
            assert.are.same({ "mill" }, values_of(spec.command, "--runner"))
            assert.are.same({ "mu.test" }, values_of(spec.command, "--project"))
            assert.are.same({ "munit" }, values_of(spec.command, "--framework"))
            assert.are.same({ "demo.MathSuite" }, values_of(spec.command, "--only"))
            assert.are.same({ "adds $dollar" }, values_of(spec.command, "--test"))
            assert.are.same({ spec.context.output_dir }, values_of(spec.command, "--to"))
            assert.is_nil(spec.strategy)
        end)

        async.it("uses the configured runner, and sbt-bloop's project names", function()
            local root = helpers.make_project({
                ["build.sbt"] = 'lazy val core = (project in file("core"))',
                ["core/src/test/scala/demo/MathSuite.scala"] = munit_suite,
            })
            local tree = discovery.discover_positions(root .. "/core/src/test/scala/demo/MathSuite.scala")

            local spec = adapter.build_spec({ tree = tree })

            assert.are.same({ "bloop" }, values_of(spec.command, "--runner"))
            assert.are.same({ "core-test" }, values_of(spec.command, "--project"))
            assert.are.same({ "file" }, values_of(spec.command, "--kind"))

            local bloop_mill = require("neotest-scala")({ runner_command = { "r" }, runners = { mill = "bloop" } })
            local mill_root = helpers.make_project({ ["build.mill"] = "", ["mu/test/src/MathSuite.scala"] = munit_suite })
            local mill_tree = discovery.discover_positions(mill_root .. "/mu/test/src/MathSuite.scala")
            assert.are.same({ "bloop" }, values_of(bloop_mill.build_spec({ tree = mill_tree }).command, "--runner"))
        end)

        async.it("runs a directory with one spec per framework", function()
            local root = helpers.make_project({
                ["build.mill"] = "",
                ["mu/test/src/demo/MathSuite.scala"] = munit_suite,
                ["mu/test/src/demo/OtherSuite.scala"] = munit_suite:gsub("MathSuite", "OtherSuite"),
                ["zt/test/src/demo/ArithSpec.scala"] = zio_spec,
            })
            local tree = helpers.dir_tree(root, {
                discovery.discover_positions(root .. "/mu/test/src/demo/MathSuite.scala"),
                discovery.discover_positions(root .. "/mu/test/src/demo/OtherSuite.scala"),
                discovery.discover_positions(root .. "/zt/test/src/demo/ArithSpec.scala"),
            })

            local specs = adapter.build_spec({ tree = tree })

            assert.are.same(2, #specs)
            assert.are.same({ "mu.test" }, values_of(specs[1].command, "--project"))
            assert.are.same({ "demo.MathSuite", "demo.OtherSuite" }, values_of(specs[1].command, "--only"))
            assert.are.same({ "zt.test" }, values_of(specs[2].command, "--project"))
            assert.are.same({ "zio-test" }, values_of(specs[2].command, "--framework"))
            assert.are_not.same(specs[1].context.output_dir, specs[2].context.output_dir)
        end)

        async.it("builds a debug configuration for the dap strategy", function()
            local root = helpers.make_project({ ["build.mill"] = "", ["mu/test/src/MathSuite.scala"] = munit_suite })
            local tree = discovery.discover_positions(root .. "/mu/test/src/MathSuite.scala")

            local spec = adapter.build_spec({ tree = helpers.node(tree, "demo.MathSuite"), strategy = "dap" })

            assert.are.same({ testClass = "demo.MathSuite" }, spec.strategy.metals)
            assert.is_true(spec.context.dap)
        end)

        async.it("explains when the framework isn't supported", function()
            local root = helpers.make_project({
                ["build.mill"] = "",
                ["mu/test/src/OddSpec.scala"] = 'class OddSpec extends Unknown { test("x") {} }',
            })
            local tree = discovery.discover_positions(root .. "/mu/test/src/OddSpec.scala")

            local ok, err = pcall(adapter.build_spec, { tree = tree })

            assert.is_false(ok)
            assert.matches("couldn't detect the test framework", err)
        end)
    end)
end)
