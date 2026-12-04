package neotest

import zio.json.*

enum TestStatus:
  case Passed, Failed, Skipped

object TestStatus:
  given JsonEncoder[TestStatus] =
    JsonEncoder.string.contramap(_.toString.toLowerCase)

/** The result of a single test.
  *
  * The id is the test's fully qualified class name, a `.`, and the names of
  * the suites containing the test (if any) and the test itself, separated by
  * spaces, e.g. `foo.bar.StackSpec.A Stack when pushed is non-empty`. This is
  * the same id the Lua side gives the test's position.
  */
final case class TestResult(
    id: String,
    status: TestStatus,
    output: List[String] = List.empty
)

/** What the runner reports back to Neovim, written to `results.json`. */
final case class RunResult(
    results: List[TestResultWithOutputFile],
    error: Option[String]
)

final case class TestResultWithOutputFile(
    id: String,
    status: TestStatus,
    output: Option[String]
)

object RunResult:
  given JsonEncoder[TestResultWithOutputFile] = DeriveJsonEncoder.gen
  given JsonEncoder[RunResult] = DeriveJsonEncoder.gen
