package neotest

/** Parses the output of zio-test's IntelliJ renderer (`-renderer intellij`),
  * which reports results in the TeamCity service message format:
  *
  * {{{
  * ##teamcity[testSuiteStarted name='Arith']
  * ##teamcity[testStarted name='adds' locationHint='...']
  * ##teamcity[testFinished name='adds' duration='12']
  * ##teamcity[testFailed name='fails' message='Assertion failed:' details='...']
  * ##teamcity[testIgnored name='later']
  * ##teamcity[testSuiteFinished name='Arith']
  * }}}
  */
object ZiotestTeamcityOutputParser:
  private val Message = """^##teamcity\[(\w+)((?:\s+\w+='(?:[^'|]|\|.)*')*)\s*\]$""".r
  private val Attribute = """(\w+)='((?:[^'|]|\|.)*)'""".r

  /** Undo TeamCity's escaping of special characters. */
  def unescape(value: String): String =
    """\|(.)""".r.replaceAllIn(
      value,
      m =>
        java.util.regex.Matcher.quoteReplacement(m.group(1) match
          case "n" => "\n"
          case "r" => "\r"
          case c   => c // |' |[ |] and || stand for the character itself
        )
    )

  /** The renderer drops the escape character from ANSI colour codes. */
  private def restoreColorCodes(line: String): String =
    """(?<!\u001b)\[(\d+(?:;\d+)*)m""".r.replaceAllIn(line, m => s"\u001b[${m.group(1)}m")

  private def parseMessage(line: String): Option[(String, Map[String, String])] =
    // zio's ANSI colour codes are escaped as `|[` and can contain spaces etc,
    // so match on the message after stripping the leading output noise
    val start = line.indexOf("##teamcity[")
    if start < 0 then None
    else
      line.substring(start) match
        case Message(name, attributes) =>
          Some(
            name -> Attribute
              .findAllMatchIn(attributes)
              .map(m => m.group(1) -> unescape(m.group(2)))
              .toMap
          )
        case _ => None

  def parseTestOutput(testClassName: String)(lines: List[String]): List[TestResult] =
    final case class State(
        suites: List[String] = List.empty,
        results: Vector[TestResult] = Vector.empty
    ):
      def id(testName: String) =
        s"$testClassName.${(suites :+ testName).mkString(" ")}"

      def add(result: TestResult) =
        results.indexWhere(_.id == result.id) match
          case -1 => copy(results = results :+ result)
          // a failed test is also reported as finished; keep the failure
          case i if result.status == TestStatus.Failed =>
            copy(results = results.updated(i, result))
          case _ => this

    // the summary after the `=====` line repeats the failures
    lines
      .takeWhile(line => !line.startsWith("=============="))
      .foldLeft(State()) { (state, line) =>
        parseMessage(line) match
          case Some(("testSuiteStarted", attrs)) =>
            state.copy(suites = state.suites :+ attrs.getOrElse("name", ""))
          case Some(("testSuiteFinished", _)) =>
            state.copy(suites = state.suites.dropRight(1))
          case Some(("testFailed", attrs)) =>
            val output = (attrs.get("message").toList ++ attrs.get("details").toList)
              .flatMap(_.linesIterator)
              .map(restoreColorCodes)
            state.add(
              TestResult(state.id(attrs.getOrElse("name", "")), TestStatus.Failed, output)
            )
          case Some(("testIgnored", attrs)) =>
            state.add(TestResult(state.id(attrs.getOrElse("name", "")), TestStatus.Skipped))
          case Some(("testFinished", attrs)) =>
            state.add(TestResult(state.id(attrs.getOrElse("name", "")), TestStatus.Passed))
          case _ => state
      }
      .results
      .toList
