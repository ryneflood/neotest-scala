local async = require("nio").tests
local dap = require("neotest-scala.dap")
local discovery = require("neotest-scala.discovery")
local helpers = require("helpers")
local run_target = require("neotest-scala.run_target")

local spec = [[
package foo
class StackSpec extends AnyFunSpec {
  describe("A Stack") {
    it("starts empty") {}
    it("pops") {}
  }
}
]]

local uri = "file:///project/?id=foo-test"

---@param id string|nil
local function config_for(path, id)
    local tree = discovery.discover_positions(path)
    local node = id and helpers.node(tree, id) or tree
    return dap.strategy_config(node, run_target.from_tree(node)[1], uri)
end

describe("dap.strategy_config", function()
    async.it("debugs a file", function()
        local path = helpers.write_scala(spec)
        assert.are.same({
            type = "scala",
            request = "launch",
            name = "NeotestScala",
            metals = { runType = "testFile", path = path },
        }, config_for(path))
    end)

    async.it("debugs a test class", function()
        local path = helpers.write_scala(spec)
        assert.are.same({ testClass = "foo.StackSpec" }, config_for(path, "foo.StackSpec").metals)
    end)

    async.it("debugs a single test", function()
        local path = helpers.write_scala(spec)
        local config = config_for(path, "foo.StackSpec.A Stack pops")

        assert.are.same("from_lens", config.name)
        assert.are.same({
            target = { uri = uri },
            requestData = {
                suites = { { className = "foo.StackSpec", tests = { "A Stack pops" } } },
                jvmOptions = {},
                environmentVariables = {},
            },
        }, config.metals)
    end)

    async.it("debugs every test in a suite", function()
        local path = helpers.write_scala(spec)
        local config = config_for(path, "foo.StackSpec.A Stack")

        assert.are.same({ "A Stack starts empty", "A Stack pops" }, config.metals.requestData.suites[1].tests)
    end)
end)

describe("dap.default_build_target_uri", function()
    async.it("uses the bloop project's directory when it's been exported", function()
        local root = helpers.make_project({
            [".bloop/core-test.json"] = vim.json.encode({ project = { name = "core-test", directory = "/project/core" } }),
        })
        assert.are.same("file:///project/core/?id=core-test", dap.default_build_target_uri(root, "core-test"))
        assert.are.same("file://" .. root .. "/?id=other-test", dap.default_build_target_uri(root, "other-test"))
    end)
end)
