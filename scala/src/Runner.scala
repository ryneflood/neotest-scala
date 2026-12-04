package neotest

import zio.*
import zio.json.*

/** Runs tests with a build tool (bloop, scala-cli, Mill) and parses their
  * results.
  */
trait TestRunnerAdapter:
  def runTests(options: Options): RunOutcome

/** @param error
  *   set when the tests couldn't be run (e.g. a compilation error), with the
  *   relevant part of the build tool's output
  */
final case class RunOutcome(results: List[TestResult], error: Option[String] = None)

object RunOutcome:
  /** Lines worth showing when a build fails without running any tests. */
  private[neotest] def errorSummary(lines: List[String]): String =
    val plain = lines.map(MunitTestOutputParser.stripColorCodes)
    val errors = plain.filter(line =>
      line.contains("[E]") || line.contains("[error]") || line.startsWith("Error")
    )
    (if errors.nonEmpty then errors else plain.takeRight(50)).mkString("\n")

  /** Results parsed from the build tool's output, or an error when there are
    * none and the build tool failed.
    */
  def fromProcess(process: ProcessResult, results: List[TestResult]): RunOutcome =
    if results.isEmpty && process.exitCode != 0 then
      RunOutcome(List.empty, Some(errorSummary(process.lines)))
    else RunOutcome(results)

private def parseConsoleOutput(
    options: Options,
    testSuites: List[String],
    process: ProcessResult,
    scalatestReports: os.Path
): List[TestResult] =
  val lines = process.lines
  options.framework match
    case "zio-test"  => ZiotestTeamcityOutputParser.parseTestOutput(testSuites.head)(lines)
    case "scalatest" =>
      // only wait for the reports of suites ScalaTest started (it prints a
      // `<SuiteName>:` header), not when e.g. compilation failed
      val plain = lines.map(MunitTestOutputParser.stripColorCodes(_).trim).toSet
      val started = testSuites.filter(suite => plain.contains(suite.split('.').last + ":"))
      ScalatestXmlTestOutputParser.awaitReports(scalatestReports, started)
      ScalatestXmlTestOutputParser.loadAndParseXmlFiles(scalatestReports)
    case _           => MunitTestOutputParser.parseTestOutput(options.testSuites)(lines)

private def resetDirectory(directory: os.Path): os.Path =
  os.remove.all(directory)
  os.makeDir.all(directory)
  directory

final case class BloopRunnerAdapter() extends TestRunnerAdapter:
  private[neotest] def prepareCommand(
      options: Options,
      testSuites: List[String],
      scalatestReports: os.Path
  ): List[String] =
    val frameworkArguments = FrameworkArguments(options, scalatestReportsDirectory = Some(scalatestReports))
    List("bloop", "test", options.project)
      ::: testSuites.flatMap(suite => List("-o", suite))
      ::: (if frameworkArguments.nonEmpty then "--" :: frameworkArguments else List.empty)

  def runTests(options: Options): RunOutcome =
    // zio-test's output only identifies tests by name, so run its suites one by one
    val batches =
      if options.framework == "zio-test" then options.testSuites.map(List(_))
      else List(options.testSuites)

    val outcomes = batches.map { testSuites =>
      val reports = resetDirectory(options.outputDirectory / "scalatest-reports")
      val process = Process.run(prepareCommand(options, testSuites, reports))
      val results = parseConsoleOutput(options, testSuites, process, reports)
      RunOutcome.fromProcess(process, results)
    }
    RunOutcome(outcomes.flatMap(_.results), outcomes.flatMap(_.error).headOption)

final case class ScalaCliRunnerAdapter() extends TestRunnerAdapter:
  private[neotest] def prepareCommand(
      options: Options,
      testSuite: String,
      scalatestReports: os.Path
  ): List[String] =
    val frameworkArguments = FrameworkArguments(options, scalatestReportsDirectory = Some(scalatestReports))
    List(
      "scala-cli",
      "test",
      options.project,
      "--test-only",
      testSuite,
      "--suppress-outdated-dependency-warning"
    ) ::: (if frameworkArguments.nonEmpty then "--" :: frameworkArguments else List.empty)

  def runTests(options: Options): RunOutcome =
    // `--test-only` takes a single pattern; run the suites one at a time so
    // they don't compete for the build server
    val outcomes = options.testSuites.map { suite =>
      val reports = resetDirectory(options.outputDirectory / "scalatest-reports")
      val process = Process.run(prepareCommand(options, suite, reports))
      val results = parseConsoleOutput(options, List(suite), process, reports)
      RunOutcome.fromProcess(process, results)
    }
    RunOutcome(outcomes.flatMap(_.results), outcomes.flatMap(_.error).headOption)

/** Runs tests with Mill's `testOnly`, which writes structured results for
  * every framework to `out/<module>/testOnly.dest/out.json`.
  *
  * The project is the test module, e.g. `foo.test`.
  */
final case class MillRunnerAdapter() extends TestRunnerAdapter:
  private[neotest] def prepareCommand(options: Options): List[String] =
    val frameworkArguments = FrameworkArguments(options, reporting = false)
    List("mill", "--ticker", "false", s"${options.project}.testOnly")
      ::: options.testSuites
      ::: (if frameworkArguments.nonEmpty then "--" :: frameworkArguments else List.empty)

  private[neotest] def resultsFile(options: Options): os.Path =
    options.project.split('.').foldLeft(os.pwd / "out")(_ / _) / "testOnly.dest" / "out.json"

  def runTests(options: Options): RunOutcome =
    val resultsFile = this.resultsFile(options)
    os.remove(resultsFile, checkExists = false): Unit

    val process = Process.run(prepareCommand(options))
    val results =
      if os.exists(resultsFile) then
        MillTestOutputParser.parseTestOutput(options.framework)(os.read(resultsFile)).getOrElse(List.empty)
      else List.empty
    RunOutcome.fromProcess(process, results)

object Runner extends ZIOAppDefault:
  private def getRunner(runner: String): Either[String, TestRunnerAdapter] =
    runner match
      case "bloop"     => Right(BloopRunnerAdapter())
      case "scala-cli" => Right(ScalaCliRunnerAdapter())
      case "mill"      => Right(MillRunnerAdapter())
      case _           => Left(s"Unsupported runner: $runner")

  /** Write each test's output to its own file (neotest shows it per test) and
    * the results to `results.json`.
    */
  private[neotest] def writeResults(outputDirectory: os.Path, outcome: RunOutcome): os.Path =
    os.makeDir.all(outputDirectory)
    val results = outcome.results.zipWithIndex.map { (result, index) =>
      val output =
        if result.output.isEmpty then None
        else
          val file = outputDirectory / s"test-$index.log"
          os.write.over(file, result.output.mkString("\n"))
          Some(file.toString)
      TestResultWithOutputFile(result.id, result.status, output)
    }
    val resultsFile = outputDirectory / "results.json"
    os.write.over(resultsFile, RunResult(results, outcome.error).toJsonPretty)
    resultsFile

  override def run =
    for
      args <- ZIOAppArgs.getArgs
      outcome <- ZIO.attempt {
        val options = CommandlineArgumentsParser.parseArgs(args).fold(error => throw IllegalArgumentException(error), identity)
        val runner = getRunner(options.runner).fold(error => throw IllegalArgumentException(error), identity)
        (options.outputDirectory, runner.runTests(options))
      }.either
      _ <- outcome match
        case Right((outputDirectory, outcome)) =>
          ZIO.attempt(writeResults(outputDirectory, outcome))
        case Left(throwable) =>
          // still report the failure to Neovim when we know where to
          val outputDirectory = args.sliding(2).collectFirst { case Chunk("--to", dir) => dir }
          val message = s"neotest-scala runner failed: ${throwable.getMessage}"
          Console.printLineError(message) *>
            ZIO.foreachDiscard(outputDirectory)(dir =>
              ZIO.attempt(writeResults(os.Path(dir, os.pwd), RunOutcome(List.empty, Some(message))))
            )
    yield ()
