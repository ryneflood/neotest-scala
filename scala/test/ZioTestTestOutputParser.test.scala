package neotest

class ZiotestTeamcityOutputParserSuite extends munit.FunSuite {
  private val teamcityOutput = """
##teamcity[testSuiteStarted name='FooSuite']
##teamcity[testSuiteStarted name='BarSuite']
##teamcity[testStarted name='Foo 1' locationHint='file:///home/ryne/workspace/tmp/mill-bloop-zio-test/bar/test/src/bar/AnotherHelloWorldSpec.scala:19' captureStandardOutput='true']
##teamcity[testFinished name='Foo 1' duration='91']
##teamcity[testStarted name='Bar 1' locationHint='file:///home/ryne/workspace/tmp/mill-bloop-zio-test/bar/test/src/bar/AnotherHelloWorldSpec.scala:22' captureStandardOutput='true']
##teamcity[testFailed name='Bar 1' message='Assertion failed:' details='  |[31m✗ There was a difference|[0m|n  |[31m  |[0m|[4mExpected|[0m|n  |[31m  |[0m"Hello World, from Bar."|n  |[31m  |[0m|[4mDiff|[0m|[2m |[31m-expected |[32m+obtained|[0m|n  |[31m  |[0m|[0m|[2mHello|[0m|[2m |[0m|[2mWorld|[0m|[2m, |[0m|[2mfrom|[0m|[2m |[0m|[2mBar|[0m|[31m-|[4m.|[0m|n  |[1mHello.msg == |[0m|[1m|[33m"Hello World, from Bar."|[0m|[0m|[1m|[0m|n  |[2m.msg = |[0m"Hello World, from Bar"|n  |[2mHello = |[0mbar.Hello$@30c49e7f|n  |[36mat /home/ryne/workspace/tmp/mill-bloop-zio-test/bar/test/src/bar/AnotherHelloWorldSpec.scala:21 |[0m|n']
##teamcity[testSuiteFinished name='BarSuite']
##teamcity[testStarted name='Foo 2' locationHint='file:///home/ryne/workspace/tmp/mill-bloop-zio-test/bar/test/src/bar/AnotherHelloWorldSpec.scala:12' captureStandardOutput='true']
##teamcity[testFinished name='Foo 2' duration='91']
##teamcity[testSuiteStarted name='Baz Suite']
##teamcity[testStarted name='Nested Test' locationHint='file:///home/ryne/workspace/tmp/mill-bloop-zio-test/bar/test/src/bar/AnotherHelloWorldSpec.scala:27' captureStandardOutput='true']
##teamcity[testFinished name='Nested Test' duration='91']
##teamcity[testSuiteFinished name='Baz Suite']
##teamcity[testStarted name='Bar 2' locationHint='file:///home/ryne/workspace/tmp/mill-bloop-zio-test/bar/test/src/bar/AnotherHelloWorldSpec.scala:15' captureStandardOutput='true']
##teamcity[testFailed name='Bar 2' message='Assertion failed:' details='  |[31m✗ There was a difference|[0m|n  |[31m  |[0m|[4mExpected|[0m|n  |[31m  |[0m"Hello World, from Bar."|n  |[31m  |[0m|[4mDiff|[0m|[2m |[31m-expected |[32m+obtained|[0m|n  |[31m  |[0m|[0m|[2mHello|[0m|[2m |[0m|[2mWorld|[0m|[2m, |[0m|[2mfrom|[0m|[2m |[0m|[2mBar|[0m|[31m-|[4m.|[0m|n  |[1mHello.msg == |[0m|[1m|[33m"Hello World, from Bar."|[0m|[0m|[1m|[0m|n  |[2m.msg = |[0m"Hello World, from Bar"|n  |[2mHello = |[0mbar.Hello$@30c49e7f|n  |[36mat /home/ryne/workspace/tmp/mill-bloop-zio-test/bar/test/src/bar/AnotherHelloWorldSpec.scala:14 |[0m|n']
##teamcity[testStarted name='Baz' locationHint='file:///home/ryne/workspace/tmp/mill-bloop-zio-test/bar/test/src/bar/AnotherHelloWorldSpec.scala:31' captureStandardOutput='true']
##teamcity[testFinished name='Baz' duration='29']
##teamcity[testSuiteFinished name='FooSuite']

Execution took 0.3s
6 tests, 4 passed, 2 failed

===============================================
Total duration: 0.3s
1 failed

Failed:
- bar.FooSpec:
  * FooSuite - BarSuite - Bar 1 - ##teamcity[testStarted name='Bar 1' locationHint='file:///home/ryne/workspace/tmp/mill-bloop-zio-test/bar/test/src/bar/AnotherHelloWorldSpec.scala:22' captureStandardOutput='true']
##teamcity[testFailed name='Bar 1' message='Assertion failed:' details='  |[31m✗ There was a difference|[0m|n  |[31m  |[0m|[4mExpected|[0m|n  |[31m  |[0m"Hello World, from Bar."|n  |[31m  |[0m|[4mDiff|[0m|[2m |[31m-expected |[32m+obtained|[0m|n  |[31m  |[0m|[0m|[2mHello|[0m|[2m |[0m|[2mWorld|[0m|[2m, |[0m|[2mfrom|[0m|[2m |[0m|[2mBar|[0m|[31m-|[4m.|[0m|n  |[1mHello.msg == |[0m|[1m|[33m"Hello World, from Bar."|[0m|[0m|[1m|[0m|n  |[2m.msg = |[0m"Hello World, from Bar"|n  |[2mHello = |[0mbar.Hello$@30c49e7f|n  |[36mat /home/ryne/workspace/tmp/mill-bloop-zio-test/bar/test/src/bar/AnotherHelloWorldSpec.scala:21 |[0m|n']
  * FooSuite - Bar 2 - ##teamcity[testStarted name='Bar 2' locationHint='file:///home/ryne/workspace/tmp/mill-bloop-zio-test/bar/test/src/bar/AnotherHelloWorldSpec.scala:15' captureStandardOutput='true']
##teamcity[testFailed name='Bar 2' message='Assertion failed:' details='  |[31m✗ There was a difference|[0m|n  |[31m  |[0m|[4mExpected|[0m|n  |[31m  |[0m"Hello World, from Bar."|n  |[31m  |[0m|[4mDiff|[0m|[2m |[31m-expected |[32m+obtained|[0m|n  |[31m  |[0m|[0m|[2mHello|[0m|[2m |[0m|[2mWorld|[0m|[2m, |[0m|[2mfrom|[0m|[2m |[0m|[2mBar|[0m|[31m-|[4m.|[0m|n  |[1mHello.msg == |[0m|[1m|[33m"Hello World, from Bar."|[0m|[0m|[1m|[0m|n  |[2m.msg = |[0m"Hello World, from Bar"|n  |[2mHello = |[0mbar.Hello$@30c49e7f|n  |[36mat /home/ryne/workspace/tmp/mill-bloop-zio-test/bar/test/src/bar/AnotherHelloWorldSpec.scala:14 |[0m|n']
===============================================
The test execution was successfully closed.
"""

  private def parse(output: String) =
    ZiotestTeamcityOutputParser.parseTestOutput("bar.AnotherHelloWorldSpec")(output.split("\n").toList)

  test("parses nested suites, keeping each test's suites in its id") {
    assertEquals(
      parse(teamcityOutput).map(r => (r.id, r.status)),
      List(
        "bar.AnotherHelloWorldSpec.FooSuite BarSuite Foo 1" -> TestStatus.Passed,
        "bar.AnotherHelloWorldSpec.FooSuite BarSuite Bar 1" -> TestStatus.Failed,
        "bar.AnotherHelloWorldSpec.FooSuite Foo 2" -> TestStatus.Passed,
        "bar.AnotherHelloWorldSpec.FooSuite Baz Suite Nested Test" -> TestStatus.Passed,
        "bar.AnotherHelloWorldSpec.FooSuite Bar 2" -> TestStatus.Failed,
        "bar.AnotherHelloWorldSpec.FooSuite Baz" -> TestStatus.Passed
      )
    )
  }

  test("unescapes failure details and restores their colours") {
    val failure = parse(teamcityOutput).find(_.status == TestStatus.Failed).get
    val output = failure.output.mkString("\n")

    assert(!output.contains("|["), output)
    assert(!output.contains("|n"), output)
    assert(output.contains("\u001b[31m✗ There was a difference"), output)
    assert(output.contains("AnotherHelloWorldSpec.scala:21"), output)
    assertEquals(failure.output.head, "Assertion failed:")
  }

  test("parses ignored tests, tests outside a suite, and keeps a failure reported as finished") {
    val output = """|##teamcity[testStarted name='top level']
                    |##teamcity[testFailed name='top level' message='boom |'quoted|'' details='line 1|nline 2']
                    |##teamcity[testFinished name='top level' duration='1']
                    |##teamcity[testIgnored name='later']
                    |##teamcity[testFinished name='later' duration='0']
                    |""".stripMargin

    assertEquals(
      parse(output).map(r => (r.id, r.status, r.output)),
      List(
        ("bar.AnotherHelloWorldSpec.top level", TestStatus.Failed, List("boom 'quoted'", "line 1", "line 2")),
        ("bar.AnotherHelloWorldSpec.later", TestStatus.Skipped, List.empty)
      )
    )
  }

  test("unescape") {
    assertEquals(ZiotestTeamcityOutputParser.unescape("a||b|'c|[d|]e|nf"), "a|b'c[d]e\nf")
  }
}
