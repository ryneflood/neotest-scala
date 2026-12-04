package neotest

class MillTestOutputParserSuite extends munit.FunSuite {
  // trimmed from the out.json Mill 1.1 writes after `testOnly`
  private val munitOutput = """
    ["", [
      {"fullyQualifiedName": "demo.MathSuite.adds numbers", "selector": "demo.MathSuite.adds numbers", "duration": 7, "status": "Success"},
      {
        "fullyQualifiedName": "demo.MathSuite.fails on purpose",
        "selector": "demo.MathSuite.fails on purpose",
        "duration": 14,
        "status": "Failure",
        "exceptionName": "munit.ComparisonFailException",
        "exceptionMsg": "/src/demo/MathSuite.scala:8\n7:  test(\"fails on purpose\") {\nvalues are not the same",
        "exceptionTrace": [
          {"declaringClass": "munit.FunSuite", "methodName": "assertEquals", "fileName": ["FunSuite.scala"], "lineNumber": 13},
          {"declaringClass": "demo.MathSuite", "methodName": "$init$$$anonfun$2", "fileName": ["MathSuite.scala"], "lineNumber": 8}
        ]
      },
      {"fullyQualifiedName": "demo.MathSuite.later", "selector": "demo.MathSuite.later", "duration": 0, "status": "Ignored"}
    ]]
  """

  test("parses munit results, which use the fully qualified test name") {
    val results = MillTestOutputParser.parseTestOutput("munit")(munitOutput).toOption.get

    assertEquals(
      results.map(r => (r.id, r.status)),
      List(
        "demo.MathSuite.adds numbers" -> TestStatus.Passed,
        "demo.MathSuite.fails on purpose" -> TestStatus.Failed,
        "demo.MathSuite.later" -> TestStatus.Skipped
      )
    )
    assertEquals(
      results(1).output,
      List(
        "munit.ComparisonFailException: /src/demo/MathSuite.scala:8",
        "7:  test(\"fails on purpose\") {",
        "values are not the same",
        "    at munit.FunSuite.assertEquals(FunSuite.scala:13)",
        "    at demo.MathSuite.$init$$$anonfun$2(MathSuite.scala:8)"
      )
    )
  }

  test("parses ScalaTest results, which put the test's full name in the selector") {
    val output = """["", [
      {"fullyQualifiedName": "demo.StackSpec", "selector": "A Stack when pushed is non-empty", "status": "Success"},
      {"fullyQualifiedName": "demo.StackSpec", "selector": "A Stack is pending", "status": "Pending"}
    ]]"""

    assertEquals(
      MillTestOutputParser.parseTestOutput("scalatest")(output).toOption.get.map(r => (r.id, r.status)),
      List(
        "demo.StackSpec.A Stack when pushed is non-empty" -> TestStatus.Passed,
        "demo.StackSpec.A Stack is pending" -> TestStatus.Skipped
      )
    )
  }

  test("parses zio-test results, which join suite and test names with ' - '") {
    val output = """["", [
      {"fullyQualifiedName": "demo.ArithSpec", "selector": "Arith - nested - adds", "status": "Success"},
      {"fullyQualifiedName": "demo.ArithSpec", "selector": "Arith - fails", "status": "Error", "exceptionMsg": "boom"}
    ]]"""

    assertEquals(
      MillTestOutputParser.parseTestOutput("zio-test")(output).toOption.get.map(r => (r.id, r.status, r.output)),
      List(
        ("demo.ArithSpec.Arith nested adds", TestStatus.Passed, List.empty),
        ("demo.ArithSpec.Arith fails", TestStatus.Failed, List("boom"))
      )
    )
  }

  test("reports malformed output as an error") {
    assert(MillTestOutputParser.parseTestOutput("munit")("{}").isLeft)
    assert(MillTestOutputParser.parseTestOutput("munit")("not json").isLeft)
  }
}
