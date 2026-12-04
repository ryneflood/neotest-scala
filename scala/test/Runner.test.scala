package neotest

import zio.json.*
import zio.json.ast.Json

class CommandlineArgumentsParserSuite extends munit.FunSuite {
  test("parses the arguments for running a single test") {
    val args = List(
      "--runner", "bloop",
      "--project", "foo.test",
      "--framework", "scalatest",
      "--only", "foo.bar.StackSpec",
      "--test", "A Stack starts empty",
      "--test-name", "starts empty",
      "--kind", "test",
      "--to", "/tmp/out"
    )

    assertEquals(
      CommandlineArgumentsParser.parseArgs(args),
      Right(
        Options(
          runner = "bloop",
          framework = "scalatest",
          outputDirectory = os.Path("/tmp/out"),
          project = "foo.test",
          testSuites = List("foo.bar.StackSpec"),
          testPath = Some("A Stack starts empty"),
          testName = Some("starts empty"),
          kind = Kind.Test
        )
      )
    )
  }

  test("parses several test suites") {
    val args = List(
      "--runner", "mill", "--project", "foo.test", "--framework", "munit",
      "--only", "a.A", "--only", "b.B", "--kind", "dir", "--to", "/tmp/out"
    )
    val options = CommandlineArgumentsParser.parseArgs(args).toOption.get
    assertEquals(options.testSuites, List("a.A", "b.B"))
    assertEquals(options.kind, Kind.Dir)
    assertEquals(options.testPath, None)
  }

  test("reports missing and unexpected arguments instead of crashing") {
    assertEquals(
      CommandlineArgumentsParser.parseArgs(List("--runner", "bloop")),
      Left("Missing required argument --framework")
    )
    assert(CommandlineArgumentsParser.parseArgs(List("oops")).isLeft)
    assert(
      CommandlineArgumentsParser
        .parseArgs(List("--runner", "bloop", "--framework", "munit", "--to", "/tmp", "--project", "p", "--kind", "file"))
        .left
        .exists(_.contains("--only"))
    )
  }
}

class RunnerAdaptersSuite extends munit.FunSuite {
  private val reports = os.Path("/tmp/out/scalatest-reports")

  private def options(
      framework: String,
      kind: Kind = Kind.File,
      testSuites: List[String] = List("foo.bar.FooSuite"),
      testPath: Option[String] = None,
      testName: Option[String] = None
  ) = Options("bloop", framework, os.Path("/tmp/out"), "foo.test", testSuites, testPath, testName, kind)

  test("bloop: runs several suites at once") {
    assertEquals(
      BloopRunnerAdapter().prepareCommand(options("munit"), List("a.A", "b.B"), reports),
      List("bloop", "test", "foo.test", "-o", "a.A", "-o", "b.B", "--", "-v")
    )
  }

  test("bloop: selects a single munit test by its fully qualified name") {
    val opts = options("munit", Kind.Test, testPath = Some("adds numbers"), testName = Some("adds numbers"))
    assertEquals(
      BloopRunnerAdapter().prepareCommand(opts, opts.testSuites, reports),
      List("bloop", "test", "foo.test", "-o", "foo.bar.FooSuite", "--", "-v", "-z", "foo.bar.FooSuite.adds numbers")
    )
  }

  test("bloop: selects a ScalaTest test by its exact name, and a describe by substring") {
    val test = options("scalatest", Kind.Test, testPath = Some("A Stack starts empty"))
    assertEquals(
      BloopRunnerAdapter().prepareCommand(test, test.testSuites, reports).dropWhile(_ != "--"),
      List("--", "-t", "A Stack starts empty", "-u", reports.toString)
    )
    val describe = options("scalatest", Kind.Namespace, testPath = Some("A Stack"))
    assertEquals(
      BloopRunnerAdapter().prepareCommand(describe, describe.testSuites, reports).dropWhile(_ != "--"),
      List("--", "-z", "A Stack", "-u", reports.toString)
    )
  }

  test("bloop: selects a zio test by name and asks for parseable output") {
    val opts = options("zio-test", Kind.Test, testPath = Some("Arith adds"), testName = Some("adds"))
    assertEquals(
      BloopRunnerAdapter().prepareCommand(opts, opts.testSuites, reports).dropWhile(_ != "--"),
      List("--", "-t", "adds", "-renderer", "intellij")
    )
  }

  test("scala-cli: passes framework arguments after --") {
    val opts = options("scalatest", Kind.Test, testPath = Some("upper cases"))
    assertEquals(
      ScalaCliRunnerAdapter().prepareCommand(opts.copy(project = "."), "demo.StringFunSuite", reports),
      List(
        "scala-cli", "test", ".", "--test-only", "demo.StringFunSuite", "--suppress-outdated-dependency-warning",
        "--", "-t", "upper cases", "-u", reports.toString
      )
    )
  }

  test("mill: runs testOnly on the test module without asking for console reporting") {
    val zio = options("zio-test", Kind.Test, testPath = Some("Arith adds"), testName = Some("adds"))
    assertEquals(
      MillRunnerAdapter().prepareCommand(zio),
      List("mill", "--ticker", "false", "foo.test.testOnly", "foo.bar.FooSuite", "--", "-t", "adds")
    )
    assertEquals(
      MillRunnerAdapter().prepareCommand(options("munit", testSuites = List("a.A", "b.B"))),
      List("mill", "--ticker", "false", "foo.test.testOnly", "a.A", "b.B")
    )
    assertEquals(MillRunnerAdapter().resultsFile(options("munit")), os.pwd / "out" / "foo" / "test" / "testOnly.dest" / "out.json")
  }
}

class RunnerSuite extends munit.FunSuite {
  test("writes results, with each test's output in its own file") {
    val directory = os.temp.dir()
    val outcome = RunOutcome(
      List(
        TestResult("a.A.one", TestStatus.Passed),
        TestResult("a.A.two", TestStatus.Failed, List("boom", "at A.scala:3"))
      )
    )

    val resultsFile = Runner.writeResults(directory, outcome)
    val json = os.read(resultsFile).fromJson[Json].toOption.get
    val results = json.asObject.get.get("results").get.asArray.get

    assertEquals(results.size, 2)
    assertEquals(results(0).asObject.get.get("status"), Some(Json.Str("passed")))
    assertEquals(results(0).asObject.get.get("output"), None)
    val outputFile = results(1).asObject.get.get("output").get.asString.get
    assertEquals(os.read(os.Path(outputFile)), "boom\nat A.scala:3")
  }

  test("reports a build failure as an error, with just the error lines") {
    val lines = List(
      "Compiling foo.test (1 Scala source)",
      "\u001b[31m[E]\u001b[0m [E1] foo/test/src/A.scala:6:3",
      "\u001b[31m[E]\u001b[0m      ')' expected, but '}' found",
      "Failed to compile 'foo.test'"
    )
    val outcome = RunOutcome.fromProcess(ProcessResult(1, lines), List.empty)
    assertEquals(
      outcome.error,
      Some("[E] [E1] foo/test/src/A.scala:6:3\n[E]      ')' expected, but '}' found")
    )
    // failing tests aren't an error
    assertEquals(RunOutcome.fromProcess(ProcessResult(32, lines), List(TestResult("a", TestStatus.Failed))).error, None)
  }
}
