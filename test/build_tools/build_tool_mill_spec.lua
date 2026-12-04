local build_tool_mill = require("neotest-scala.build_tools.build_tool_mill")

describe("Mill build tool", function()
    local root = "/project"

    it("finds the test module from the default layout", function()
        assert.are.same("foo.test", build_tool_mill.get_project_name(root, "/project/foo/test/src/foo/FooSuite.scala"))
        assert.are.same("foo.bar.test", build_tool_mill.get_project_name(root, "/project/foo/bar/test/src/BarSuite.scala"))
        -- a package directory called `test` doesn't confuse it
        assert.are.same("foo.test", build_tool_mill.get_project_name(root, "/project/foo/test/src/test/src/A.scala"))
    end)

    it("finds the test module from the Maven/sbt-style layout", function()
        assert.are.same("foo.test", build_tool_mill.get_project_name(root, "/project/foo/src/test/scala/foo/FooSuite.scala"))
    end)

    it("returns nothing for files outside a test module", function()
        assert.is_nil(build_tool_mill.get_project_name(root, "/project/foo/src/Main.scala"))
    end)

    it("uses the module name for every runner", function()
        local file = "/project/foo/test/src/FooSuite.scala"
        assert.are.same("foo.test", build_tool_mill.runner_project("mill", root, file))
        assert.are.same("foo.test", build_tool_mill.runner_project("bloop", root, file))
    end)
end)
