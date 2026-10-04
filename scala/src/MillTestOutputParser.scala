package neotest

import zio.json.*
import zio.json.ast.Json

/** Parses the results Mill writes to `out/<module>/testOnly.dest/out.json`
  * after running tests: a `[message, [event, ...]]` pair where each event is
  * an sbt test-interface event like
  *
  * {{{
  * {
  *   "fullyQualifiedName": "foo.bar.StackSpec",
  *   "selector": "A Stack when pushed fails",
  *   "status": "Failure",
  *   "exceptionName": "org.scalatest.exceptions.TestFailedException",
  *   "exceptionMsg": "List(1) was not empty",
  *   "exceptionTrace": [{ "declaringClass": "...", "methodName": "...", "fileName": ["StackSpec.scala"], "lineNumber": 15 }]
  * }
  * }}}
  *
  * This is the same for every framework, apart from how they name tests:
  *   - munit: the fully qualified name and selector are both `<class>.<test>`
  *   - ScalaTest: the fully qualified name is the class, the selector the
  *     test's full name (`<suite> <nested suite> <test>`)
  *   - zio-test: the fully qualified name is the class, the selector the suite
  *     and test names joined by ` - `
  */
object MillTestOutputParser:
  final case class StackFrame(
      declaringClass: String,
      methodName: String,
      fileName: List[String] = List.empty,
      lineNumber: Int = -1
  )

  final case class Event(
      fullyQualifiedName: String,
      selector: String,
      status: String,
      exceptionName: Option[String] = None,
      exceptionMsg: Option[String] = None,
      exceptionTrace: Option[List[StackFrame]] = None
  )

  given JsonDecoder[StackFrame] = DeriveJsonDecoder.gen
  given JsonDecoder[Event] = DeriveJsonDecoder.gen

  def testId(event: Event, framework: String): String =
    val name = event.fullyQualifiedName
    val selector = event.selector
    if selector.isEmpty || selector == name then name
    else if selector.startsWith(s"$name.") then selector
    else if framework == "zio-test" then s"$name.${selector.replace(" - ", " ")}"
    else s"$name.$selector"

  def status(event: Event): TestStatus =
    event.status match
      case "Success"                                  => TestStatus.Passed
      case "Skipped" | "Ignored" | "Canceled" | "Pending" => TestStatus.Skipped
      case _                                          => TestStatus.Failed

  def output(event: Event): List[String] =
    val header = (event.exceptionName, event.exceptionMsg) match
      case (Some(name), Some(msg)) => s"$name: $msg"
      case (Some(name), None)      => name
      case (None, Some(msg))       => msg
      case (None, None)            => ""
    val trace = event.exceptionTrace.getOrElse(List.empty).map { frame =>
      val location = frame.fileName.headOption match
        case Some(file) if frame.lineNumber >= 0 => s"$file:${frame.lineNumber}"
        case Some(file)                          => file
        case None                                => "Unknown Source"
      s"    at ${frame.declaringClass}.${frame.methodName}($location)"
    }
    (header.linesIterator.toList ++ trace).filter(_.nonEmpty)

  def parseTestOutput(framework: String)(json: String): Either[String, List[TestResult]] =
    for
      ast <- json.fromJson[Json]
      events <- ast match
        case Json.Arr(elements) if elements.size == 2 =>
          elements(1).as[List[Event]]
        case _ => Left("Unexpected format")
    yield events.map(event => TestResult(testId(event, framework), status(event), output(event)))
