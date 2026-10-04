local test_command_builder = require("neotest-scala.test_command_builder")

describe("test_command_builder.build_command", function()
    it("builds the runner's arguments for test classes", function()
        local command = test_command_builder.build_command({ "/bin/scala-runner" }, {
            runner = "bloop",
            project = "foo-test",
            framework = "munit",
            kind = "file",
            suites = { "foo.bar.FooSuite", "foo.bar.BarSuite" },
            output_dir = "/tmp/out",
        })

        assert.are.same({
            "/bin/scala-runner",
            "--runner", "bloop",
            "--project", "foo-test",
            "--framework", "munit",
            "--only", "foo.bar.FooSuite",
            "--only", "foo.bar.BarSuite",
            "--kind", "file",
            "--to", "/tmp/out",
        }, command)
    end)

    it("passes a test's path and name as single arguments, without quoting", function()
        local command = test_command_builder.build_command({ "java", "-jar", "runner.jar" }, {
            runner = "mill",
            project = "foo.test",
            framework = "scalatest",
            kind = "test",
            suites = { "foo.StackSpec" },
            test_path = "A Stack with $dollar and \"quotes\"",
            test_name = "with $dollar and \"quotes\"",
            output_dir = "/tmp/out",
        })

        assert.are.same({
            "java", "-jar", "runner.jar",
            "--runner", "mill",
            "--project", "foo.test",
            "--framework", "scalatest",
            "--only", "foo.StackSpec",
            "--test", "A Stack with $dollar and \"quotes\"",
            "--test-name", "with $dollar and \"quotes\"",
            "--kind", "test",
            "--to", "/tmp/out",
        }, command)
    end)
end)
