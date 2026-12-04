package neotest

import scala.util.Try

/** Parses the JUnit-style XML reports ScalaTest writes with `-u <directory>`,
  * one file per suite:
  *
  * {{{
  * <testsuite name="foo.bar.StackSpec" ...>
  *   <testcase name="A Stack starts empty" classname="foo.bar.StackSpec" .../>
  *   <testcase name="A Stack is broken" ...>
  *     <failure message="..." type="...">stack trace</failure>
  *   </testcase>
  *   <testcase name="A Stack is pending" ...><skipped/></testcase>
  * </testsuite>
  * }}}
  */
object ScalatestXmlTestOutputParser:
  /** Wait until there's a complete report for each suite. With bloop, the
    * tests run in the bloop server, which can still be writing reports after
    * the `bloop test` client exits.
    */
  def awaitReports(
      directory: os.Path,
      testSuites: List[String],
      timeoutMillis: Long = 10000
  ): Unit =
    def complete(suite: String) =
      val report = directory / s"TEST-$suite.xml"
      os.exists(report) && parseTestSuite(os.read(report)).nonEmpty
    val deadline = System.currentTimeMillis() + timeoutMillis
    while !testSuites.forall(complete) && System.currentTimeMillis() < deadline do
      Thread.sleep(50)

  def loadAndParseXmlFiles(directory: os.Path): List[TestResult] =
    if !os.exists(directory) then List.empty
    else
      os.list(directory)
        .filter(_.ext == "xml")
        .sortBy(_.last)
        .toList
        .flatMap(file => parseTestSuite(os.read(file)))

  def parseTestSuite(xmlContent: String): List[TestResult] =
    Try(scala.xml.XML.loadString(xmlContent)).toOption.toList.flatMap { root =>
      val suiteName = root \@ "name"

      (root \ "testcase").toList.map { testCase =>
        val id = s"$suiteName.${testCase \@ "name"}"
        val failure = (testCase \ "failure") ++ (testCase \ "error")

        if failure.nonEmpty then
          val node = failure.head
          val message = node \@ "message"
          // colorize the message red, followed by the stack trace
          val output =
            (if message.nonEmpty then List(s"\u001b[31m$message\u001b[0m", "")
             else List.empty) ++ node.text.linesIterator.toList
          TestResult(id, TestStatus.Failed, output)
        else if (testCase \ "skipped").nonEmpty then
          TestResult(id, TestStatus.Skipped)
        else TestResult(id, TestStatus.Passed)
      }
    }
