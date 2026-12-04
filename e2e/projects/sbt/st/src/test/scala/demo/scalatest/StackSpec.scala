package demo.scalatest

import org.scalatest.funspec.AnyFunSpec

class StackSpec extends AnyFunSpec {
  describe("A Stack") {
    it("starts empty") {
      assert(List.empty[Int].isEmpty)
    }
    describe("when pushed") {
      it("is non-empty") {
        assert(List(1).nonEmpty)
      }
      it("fails on purpose") {
        assert(List(1).isEmpty)
      }
    }
  }
}
