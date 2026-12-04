local async = require("nio").tests
local discovery = require("neotest-scala.discovery")
local helpers = require("helpers")
local types = require("neotest-scala.types")

---@param source string
---@return string[]
local function discovered_ids(source)
    local path = helpers.write_scala(source)
    local ids = helpers.ids(discovery.discover_positions(path))
    table.remove(ids, 1) -- the file
    return ids
end

describe("discovery", function()
    describe("discover_positions", function()
        async.it("finds munit tests, including Scala 3 syntax and test modifiers", function()
            local ids = discovered_ids([[
                package foo.bar

                class FooSuite extends munit.FunSuite:
                  test("Foo.Bar"):
                    assertEquals(1, 1)

                  test("only this".only) {
                    assert(true)
                  }

                  test("tagged".tag(Slow)) {}

                  test("""triple quoted""") {}
            ]])

            assert.are.same({
                "foo.bar.FooSuite",
                "foo.bar.FooSuite.Foo.Bar",
                "foo.bar.FooSuite.only this",
                "foo.bar.FooSuite.tagged",
                "foo.bar.FooSuite.triple quoted",
            }, ids)
        end)

        async.it("finds ScalaTest AnyFunSuite tests", function()
            assert.are.same(
                { "foo.bar.StringFunSuite", "foo.bar.StringFunSuite.upper cases" },
                discovered_ids([[
                    package foo.bar
                    import org.scalatest.funsuite.AnyFunSuite
                    class StringFunSuite extends AnyFunSuite {
                      test("upper cases") { assert("a".toUpperCase == "A") }
                    }
                ]])
            )
        end)

        async.it("finds nested ScalaTest AnyFunSpec describes", function()
            assert.are.same(
                {
                    "foo.bar.StackSpec",
                    "foo.bar.StackSpec.A Stack",
                    "foo.bar.StackSpec.A Stack starts empty",
                    "foo.bar.StackSpec.A Stack when pushed",
                    "foo.bar.StackSpec.A Stack when pushed is non-empty",
                },
                discovered_ids([[
                    package foo.bar
                    class StackSpec extends AnyFunSpec {
                      describe("A Stack") {
                        it("starts empty") {}
                        describe("when pushed") {
                          it("is non-empty") {}
                        }
                      }
                    }
                ]])
            )
        end)

        async.it("finds zio-test suites in several objects", function()
            assert.are.same(
                {
                    "bar.FooSpec",
                    "bar.FooSpec.Foo",
                    "bar.FooSpec.Foo Foo Bar",
                    "bar.FooSpec.Foo Baz",
                    "bar.FooSpec.Foo Baz Oof",
                    "bar.BarSpec",
                    "bar.BarSpec.Bar",
                    "bar.BarSpec.Bar Test But Not a Suite",
                },
                discovered_ids([[
                    package bar
                    import zio.test._

                    object FooSpec extends ZIOSpecDefault:
                      def spec =
                        suite("Foo")(
                          test("Foo Bar") { assertTrue(true) },
                          suite("Baz")(
                            test("Oof") { assertTrue(true) }
                          )
                        )

                    object BarSpec extends zio.test.ZIOSpecDefault:
                      def spec = suite("Bar")(test("Test But Not a Suite") { assertTrue(true) })
                ]])
            )
        end)

        async.it("handles files without a package and chained package clauses", function()
            assert.are.same({ "NoPackageSuite", "NoPackageSuite.works" }, discovered_ids([[
                class NoPackageSuite extends munit.FunSuite { test("works") {} }
            ]]))
            assert.are.same({ "a.b.c.Chained", "a.b.c.Chained.works" }, discovered_ids([[
                // a license header
                package a.b
                package c

                class Chained extends munit.FunSuite { test("works") {} }
            ]]))
        end)

        async.it("ignores classes without tests and calls that aren't tests", function()
            assert.are.same({ "foo.FooSuite", "foo.FooSuite.real" }, discovered_ids([[
                package foo
                case class Helper(x: Int) extends Ordered[Helper] { def compare(o: Helper) = 0 }
                class FooSuite extends munit.FunSuite {
                  testOnly("not a test") {}
                  test("real") {}
                }
            ]]))
        end)

        async.it("doesn't fail on suites in an object that isn't a test class", function()
            local path = helpers.write_scala([[
                package foo
                object SharedSpec {
                  def spec = suite("shared")(
                    test("a") { assertTrue(true) }
                  )
                }
                object FooSpec extends ZIOSpecDefault {
                  def spec = suite("foo")(test("b") { assertTrue(true) })
                }
            ]])
            local ids = helpers.ids(discovery.discover_positions(path))

            assert.is_true(vim.tbl_contains(ids, path .. "::shared"))
            assert.is_true(vim.tbl_contains(ids, "foo.FooSpec.foo b"))
        end)
    end)

    describe("detect_framework", function()
        local cases = {
            { "class A extends munit.FunSuite", types.TEST_FRAMEWORKS.MUNIT },
            { "import munit.FunSuite\nclass A extends FunSuite", types.TEST_FRAMEWORKS.MUNIT },
            { "class A extends munit.CatsEffectSuite", types.TEST_FRAMEWORKS.MUNIT },
            { "class A extends AnyFunSuite", types.TEST_FRAMEWORKS.SCALATEST },
            { "class A extends AnyFunSpec with Matchers", types.TEST_FRAMEWORKS.SCALATEST },
            { "class A extends AnyWordSpec", types.TEST_FRAMEWORKS.SCALATEST },
            { "import org.scalatest.FunSuite\nclass A extends FunSuite", types.TEST_FRAMEWORKS.SCALATEST },
            { "object A extends ZIOSpecDefault", types.TEST_FRAMEWORKS.ZIO_TEST },
            { "object A extends ZIOSpec[Env]", types.TEST_FRAMEWORKS.ZIO_TEST },
            { "object A extends zio.test.ZIOSpecDefault", types.TEST_FRAMEWORKS.ZIO_TEST },
            { "class A extends Something", nil },
        }
        for _, case in ipairs(cases) do
            async.it(("detects %s in `%s`"):format(case[2], case[1]:gsub("\n", "; ")), function()
                assert.are.same(case[2], discovery.detect_framework(case[1] .. " {}"))
            end)
        end
    end)
end)
