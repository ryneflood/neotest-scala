package neotest

/** Parses munit's console output, which looks like:
  *
  * {{{
  * foo.bar.MathSuite:
  *   + adds numbers 0.006s
  * ==> X foo.bar.MathSuite.fails on purpose  0.012s munit.ComparisonFailException: .../MathSuite.scala:8
  * 7:  test("fails on purpose") {
  * ...
  * ==> i foo.bar.MathSuite.not yet ignored 0.0s
  * }}}
  *
  * Each test's output is its result line plus the lines up to the next test
  * or suite.
  */
object MunitTestOutputParser:
  private val SuiteHeader = """^([\w.$]+):$""".r
  private val Passed = """^\s+\+\s(.+?)\s+[0-9]+\.[0-9]+s\s*$""".r
  private val Failed = """^==>\s*X\s(.+?)\s+[0-9]+\.[0-9]+s.*$""".r
  // progress lines: `<test> started` before each test when verbose, and
  // munit 1.x's `Test run <suite> started/finished` and `<suite>: finished`
  private val Progress = """^(?:[\w.$]+\..+ started|Test run .+|[\w.$]+: finished .*)$""".r
  private val Skipped = """^==>\s*[is]\s(.+?)(?:\s+ignored|\s+skipped)?\s+[0-9]+\.[0-9]+s.*$""".r

  def stripColorCodes(line: String): String =
    line.replaceAll("\u001B\\[[;\\d]*m", "")

  def parseTestOutput(testSuiteNames: List[String])(
      lines: List[String]
  ): List[TestResult] =
    final case class State(
        suite: Option[String] = None,
        results: Vector[TestResult] = Vector.empty
    ):
      def add(status: TestStatus, name: String, line: String) =
        // failed and skipped tests are reported by their fully qualified name
        val id = suite match
          case Some(suite) if !name.startsWith(s"$suite.") => s"$suite.$name"
          case _                                          => name
        copy(results = results :+ TestResult(id, status, List(line)))

      def appendOutput(line: String) =
        results.lastOption match
          case Some(last) =>
            copy(results = results.init :+ last.copy(output = last.output :+ line))
          case None => this

    val summaryStart = lines.indexWhere(_.startsWith("========"))
    val testLines = if summaryStart >= 0 then lines.take(summaryStart) else lines

    testLines
      .foldLeft(State()) { (state, line) =>
        stripColorCodes(line) match
          case SuiteHeader(suite) if testSuiteNames.contains(suite) =>
            state.copy(suite = Some(suite))
          case Passed(name)  => state.add(TestStatus.Passed, name.trim, line)
          case Failed(name)  => state.add(TestStatus.Failed, name.trim, line)
          case Skipped(name) => state.add(TestStatus.Skipped, name.trim, line)
          case Progress()    => state
          case _             => state.appendOutput(line)
      }
      .results
      .toList
