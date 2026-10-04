local async = require("nio").tests
local discovery = require("neotest-scala.discovery")
local helpers = require("helpers")
local run_target = require("neotest-scala.run_target")

local fun_spec = [[
    package foo.bar
    import org.scalatest.funspec.AnyFunSpec

    class StackSpec extends AnyFunSpec {
      describe("A Stack") {
        it("starts empty") {}
        describe("when pushed") {
          it("is non-empty") {}
        }
      }
    }

    class QueueSpec extends AnyFunSpec {
      it("is a queue") {}
    }
]]

describe("run_target.from_tree", function()
    async.it("runs every test class in a file", function()
        local path = helpers.write_scala(fun_spec)
        local tree = discovery.discover_positions(path)

        assert.are.same({
            {
                kind = "file",
                file = path,
                framework = "scalatest",
                suites = { "foo.bar.StackSpec", "foo.bar.QueueSpec" },
            },
        }, run_target.from_tree(tree))
    end)

    async.it("runs a test class", function()
        local path = helpers.write_scala(fun_spec)
        local tree = discovery.discover_positions(path)

        local targets = run_target.from_tree(helpers.node(tree, "foo.bar.QueueSpec"))

        assert.are.same({ "foo.bar.QueueSpec" }, targets[1].suites)
        assert.are.same("namespace", targets[1].kind)
        assert.is_nil(targets[1].test_path)
    end)

    async.it("runs a nested suite, by its path below the test class", function()
        local path = helpers.write_scala(fun_spec)
        local tree = discovery.discover_positions(path)

        local target = run_target.from_tree(helpers.node(tree, "foo.bar.StackSpec.A Stack when pushed"))[1]

        assert.are.same({ "foo.bar.StackSpec" }, target.suites)
        assert.are.same("A Stack when pushed", target.test_path)
        assert.are.same("when pushed", target.test_name)
    end)

    async.it("runs a single test", function()
        local path = helpers.write_scala(fun_spec)
        local tree = discovery.discover_positions(path)

        local target = run_target.from_tree(helpers.node(tree, "foo.bar.StackSpec.A Stack when pushed is non-empty"))[1]

        assert.are.same("test", target.kind)
        assert.are.same({ "foo.bar.StackSpec" }, target.suites)
        assert.are.same("A Stack when pushed is non-empty", target.test_path)
        assert.are.same("is non-empty", target.test_name)
    end)

    async.it("runs every file in a directory, detecting each file's framework", function()
        local munit = helpers.write_scala([[
            package a
            class ASuite extends munit.FunSuite { test("a") {} }
        ]], "ASuite.scala")
        local zio = helpers.write_scala([[
            package b
            object BSpec extends ZIOSpecDefault { def spec = suite("b")(test("b") { assertTrue(true) }) }
        ]], "BSpec.scala")
        local tree = helpers.dir_tree("/project", {
            discovery.discover_positions(munit),
            discovery.discover_positions(zio),
        })

        local targets = run_target.from_tree(tree)

        assert.are.same({
            { kind = "dir", file = munit, framework = "munit", suites = { "a.ASuite" } },
            { kind = "dir", file = zio, framework = "zio-test", suites = { "b.BSpec" } },
        }, targets)
    end)
end)
