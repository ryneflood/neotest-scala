package demo.scalatest

import org.scalatest.funsuite.AnyFunSuite

class StringFunSuite extends AnyFunSuite {
  test("upper cases") {
    assert("a".toUpperCase == "A")
  }
  test("fails on purpose") {
    assert("a" == "b")
  }
  ignore("later") {
    assert(false)
  }
}
