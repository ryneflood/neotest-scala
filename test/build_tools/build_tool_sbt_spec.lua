local async = require("nio").tests
local build_tool_sbt = require("neotest-scala.build_tools.build_tool_sbt")
local helpers = require("helpers")

local build_sbt = [[
lazy val root = project.in(file("."))
  .settings(name := "Root Project")

lazy val foo = (project in file("foo"))
  .settings(
    name := "Foo Project",
    libraryDependencies += "dev.zio" %% "zio-test" % "2.1.13" % Test
  )

lazy val oof = (notAProject in file("foo"))

lazy val baz = (project in file("foo-baz")).dependsOn(foo)

lazy val nested = project
  .in(file("modules/nested"))

lazy val api = project

val scalaVersionValue = "3.5.0"
]]

describe("sbt build tool", function()
    async.it("finds the projects in build.sbt", function()
        local root = helpers.make_project({ ["build.sbt"] = build_sbt })
        assert.are.same({
            { id = "root", directory = "." },
            { id = "foo", directory = "foo" },
            { id = "baz", directory = "foo-baz" },
            { id = "nested", directory = "modules/nested" },
            { id = "api", directory = "api" },
        }, build_tool_sbt.find_projects(root .. "/build.sbt"))
    end)

    async.it("finds the project containing a file", function()
        local root = helpers.make_project({ ["build.sbt"] = build_sbt })
        local function project_of(path)
            return build_tool_sbt.get_project_name(root, root .. "/" .. path)
        end

        assert.are.same("foo", project_of("foo/src/test/scala/FooSuite.scala"))
        assert.are.same("baz", project_of("foo-baz/src/test/scala/BazSuite.scala"))
        assert.are.same("nested", project_of("modules/nested/src/test/scala/NestedSuite.scala"))
        assert.are.same("api", project_of("api/src/test/scala/ApiSuite.scala"))
        assert.are.same("root", project_of("src/test/scala/RootSuite.scala"))
    end)

    async.it("names the test project like sbt-bloop does", function()
        local root = helpers.make_project({ ["build.sbt"] = build_sbt })
        local file = root .. "/foo/src/test/scala/FooSuite.scala"
        assert.are.same("foo-test", build_tool_sbt.runner_project("bloop", root, file))
    end)

    async.it("works with the fixture project", function()
        local root = helpers.resource("projects/sbt-project")
        assert.are.same("bar", build_tool_sbt.get_project_name(root, root .. "/bar/src/test/scala/BarSuite.scala"))
        assert.are.same("baz", build_tool_sbt.get_project_name(root, root .. "/foo-baz/src/test/scala/A.scala"))
    end)
end)
