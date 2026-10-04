package demo.munit

class MathSuite extends munit.FunSuite {
  test("adds numbers") {
    assertEquals(1 + 1, 2)
  }
  test("fails on purpose") {
    assertEquals(1 + 1, 3)
  }
  test("name with (parens) and $dollar") {
    assert(true)
  }
  test("later".ignore) {
    assert(false)
  }
}
