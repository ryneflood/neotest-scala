local build_tool_scala_cli = require("neotest-scala.build_tools.build_tool_scala_cli")

describe("scala-cli build tool", function()
    it("runs the project in its root directory", function()
        assert.are.same(".", build_tool_scala_cli.runner_project("scala-cli", "/project", "/project/test/A.test.scala"))
    end)
end)
