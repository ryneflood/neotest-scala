package neotest

class MunitTestOutputParserSuite extends munit.FunSuite {
  private val singleSuiteTestOutput = """
bar.FooSuite:
  + Foo 0.01s
  + Bar 0.001s
==> X bar.FooSuite.Baz  0.021s munit.ComparisonFailException: /home/ryne/workspace/tmp/mill-bloop-neotest/bar/test/src/bar/TestSuite.scala:13
12:  test("Baz"):
13:    assertEquals("Bar", "Baz")
14:  
values are not the same
=> Obtained
Bar
=> Diff (- obtained, + expected)
-Bar
+Baz
    at munit.Assertions.failComparison(Assertions.scala:278)
Execution took 32ms
3 tests, 2 passed, 1 failed

The test execution was successfully closed.
===============================================
Total duration: 32ms
1 failed

Failed:
- bar.FooSuite:
  * bar.FooSuite.Baz - munit.ComparisonFailException: /home/ryne/workspace/tmp/mill-bloop-neotest/bar/test/src/bar/TestSuite.scala:13
12:  test("Baz"):
13:    assertEquals("Bar", "Baz")
14:  
values are not the same
=> Obtained
Bar
=> Diff (- obtained, + expected)
-Bar
+Baz
===============================================
"""

  private val testOutputMultipleSuites = """
[32mbar.BarSuite:[0m
[32m  + [0m[32mFoo[0m [90m0.007s[0m
[91m==> X [0m[91mbar.BarSuite[0m.[91mBar[0m  [90m0.014s[0m munit.ComparisonFailException: /home/ryne/workspace/tmp/mill-bloop-neotest/bar/test/src/bar/TestSuite.scala:20
19:  test("Bar"):
[7m20:    assertEquals("Bar", "Baz")[0m
21:    
values are not the same
[1m=> Obtained[0m
Bar
[1m=> Diff[0m ([91m- obtained[0m, [92m+ expected[0m)
[91m-Bar[0m
[92m+Baz[0m
[90m    at [0m[90mmunit.Assertions.failComparison[0m[90m([0m[90mAssertions.scala[0m:[90m278[0m[90m)[0m
Execution took 21ms
2 tests, 1 passed, 1 failed

[32mbar.BazSuite:[0m
[91m==> X [0m[91mbar.BazSuite[0m.[91mFoo[0m  [90m0.001s[0m munit.ComparisonFailException: /home/ryne/workspace/tmp/mill-bloop-neotest/bar/test/src/bar/TestSuite.scala:24
23:  test("Foo"):
[7m24:    assertEquals("Foo", "Baz")[0m
25:
values are not the same
[1m=> Obtained[0m
Foo
[1m=> Diff[0m ([91m- obtained[0m, [92m+ expected[0m)
[91m-Foo[0m
[92m+Baz[0m
[90m    at [0m[90mmunit.Assertions.failComparison[0m[90m([0m[90mAssertions.scala[0m:[90m278[0m[90m)[0m
[91m==> X [0m[91mbar.BazSuite[0m.[91mBaz[0m  [90m0.002s[0m munit.ComparisonFailException: /home/ryne/workspace/tmp/mill-bloop-neotest/bar/test/src/bar/TestSuite.scala:27
26:  test("Baz"):
[7m27:    assertEquals("Baz", "Foo")[0m
values are not the same
[1m=> Obtained[0m
Baz
[1m=> Diff[0m ([91m- obtained[0m, [92m+ expected[0m)
[91m-Baz[0m
[92m+Foo[0m
[90m    at [0m[90mmunit.Assertions.failComparison[0m[90m([0m[90mAssertions.scala[0m:[90m278[0m[90m)[0m
Execution took 3ms
2 tests, 2 failed

[32mbar.FooSuite:[0m
[32m  + [0m[32mFoo[0m [90m0.001s[0m
[32m  + [0m[32mBar[0m [90m0.0s[0m
[91m==> X [0m[91mbar.FooSuite[0m.[91mBaz[0m  [90m0.001s[0m munit.ComparisonFailException: /home/ryne/workspace/tmp/mill-bloop-neotest/bar/test/src/bar/TestSuite.scala:13
12:  test("Baz"):
[7m13:    assertEquals("Bar", "Baz")[0m
14:  
values are not the same
[1m=> Obtained[0m
Bar
[1m=> Diff[0m ([91m- obtained[0m, [92m+ expected[0m)
[91m-Bar[0m
[92m+Baz[0m
[90m    at [0m[90mmunit.Assertions.failComparison[0m[90m([0m[90mAssertions.scala[0m:[90m278[0m[90m)[0m
Execution took 2ms
3 tests, 2 passed, 1 failed

The test execution was successfully closed.
===============================================
Total duration: 26ms
3 failed

Failed:
- bar.BarSuite:
  * bar.BarSuite.Bar - munit.ComparisonFailException: /home/ryne/workspace/tmp/mill-bloop-neotest/bar/test/src/bar/TestSuite.scala:20
19:  test("Bar"):
[7m20:    assertEquals("Bar", "Baz")[0m
21:    
values are not the same
[1m=> Obtained[0m
Bar
[1m=> Diff[0m ([91m- obtained[0m, [92m+ expected[0m)
[91m-Bar[0m
[92m+Baz[0m
- bar.BazSuite:
  * bar.BazSuite.Foo - munit.ComparisonFailException: /home/ryne/workspace/tmp/mill-bloop-neotest/bar/test/src/bar/TestSuite.scala:24
23:  test("Foo"):
[7m24:    assertEquals("Foo", "Baz")[0m
25:
values are not the same
[1m=> Obtained[0m
Foo
[1m=> Diff[0m ([91m- obtained[0m, [92m+ expected[0m)
[91m-Foo[0m
[92m+Baz[0m
  * bar.BazSuite.Baz - munit.ComparisonFailException: /home/ryne/workspace/tmp/mill-bloop-neotest/bar/test/src/bar/TestSuite.scala:27
26:  test("Baz"):
[7m27:    assertEquals("Baz", "Foo")[0m
values are not the same
[1m=> Obtained[0m
Baz
[1m=> Diff[0m ([91m- obtained[0m, [92m+ expected[0m)
[91m-Baz[0m
[92m+Foo[0m
- bar.FooSuite:
  * bar.FooSuite.Baz - munit.ComparisonFailException: /home/ryne/workspace/tmp/mill-bloop-neotest/bar/test/src/bar/TestSuite.scala:13
12:  test("Baz"):
[7m13:    assertEquals("Bar", "Baz")[0m
14:  
values are not the same
[1m=> Obtained[0m
Bar
[1m=> Diff[0m ([91m- obtained[0m, [92m+ expected[0m)
[91m-Bar[0m
[92m+Baz[0m
===============================================
"""

  private def parse(suites: List[String], output: String) =
    MunitTestOutputParser.parseTestOutput(suites)(output.split("\n").toList)

  test("strips color codes") {
    val input =
      "\u001b[91m==> X \u001b[0m\u001b[91mbar.BarSuite\u001b[0m.\u001b[91mBar\u001b[0m  \u001b[90m0.014s\u001b[0m munit.ComparisonFailException"
    assertEquals(
      MunitTestOutputParser.stripColorCodes(input),
      "==> X bar.BarSuite.Bar  0.014s munit.ComparisonFailException"
    )
  }

  test("parses the output of a single suite") {
    val results = parse(List("bar.FooSuite"), singleSuiteTestOutput)

    assertEquals(
      results.map(r => (r.id, r.status)),
      List(
        "bar.FooSuite.Foo" -> TestStatus.Passed,
        "bar.FooSuite.Bar" -> TestStatus.Passed,
        "bar.FooSuite.Baz" -> TestStatus.Failed
      )
    )
    assert(results(2).output.mkString("\n").contains("values are not the same"))
  }

  test("parses colored output of multiple suites") {
    val results = parse(List("bar.FooSuite", "bar.BarSuite", "bar.BazSuite"), testOutputMultipleSuites)

    assertEquals(
      results.map(r => (r.id, r.status)),
      List(
        "bar.BarSuite.Foo" -> TestStatus.Passed,
        "bar.BarSuite.Bar" -> TestStatus.Failed,
        "bar.BazSuite.Foo" -> TestStatus.Failed,
        "bar.BazSuite.Baz" -> TestStatus.Failed,
        "bar.FooSuite.Foo" -> TestStatus.Passed,
        "bar.FooSuite.Bar" -> TestStatus.Passed,
        "bar.FooSuite.Baz" -> TestStatus.Failed
      )
    )
    val failure = results.find(_.id == "bar.BazSuite.Foo").get
    assert(failure.output.mkString("\n").contains("values are not the same"))
    // a test's output stops at the next test
    assert(!failure.output.mkString("\n").contains("bar.BazSuite.Baz"))
  }

  test("parses test names with special characters and skipped tests") {
    val output = """|Test run demo.MathSuite started
                    |demo.MathSuite:
                    |demo.MathSuite.name with (parens) and $dollar started
                    |  + name with (parens) and $dollar 0.001s
                    |==> i demo.MathSuite.later ignored 0.0s
                    |==> X demo.MathSuite.a.b.c  0.003s java.lang.AssertionError: boom
                    |demo.MathSuite: finished 0.04s
                    |Test run demo.MathSuite finished: 1 failed, 1 ignored, 3 total 0.048s
                    |""".stripMargin
    assertEquals(
      parse(List("demo.MathSuite"), output).map(r => (r.id, r.status)),
      List(
        "demo.MathSuite.name with (parens) and $dollar" -> TestStatus.Passed,
        "demo.MathSuite.later" -> TestStatus.Skipped,
        "demo.MathSuite.a.b.c" -> TestStatus.Failed
      )
    )
    assertEquals(parse(List("demo.MathSuite"), output).last.output.size, 1)
  }

  test("ignores output that doesn't belong to a test") {
    assertEquals(parse(List("demo.MathSuite"), "Compiling project\nCompiled project\n"), List.empty)
  }
}
