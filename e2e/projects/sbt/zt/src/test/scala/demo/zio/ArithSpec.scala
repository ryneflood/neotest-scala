package demo.zio

import zio.test.*

object ArithSpec extends ZIOSpecDefault {
  def spec = suite("Arith")(
    test("adds") {
      assertTrue(1 + 1 == 2)
    },
    test("fails on purpose") {
      assertTrue(1 + 1 == 3)
    },
    test("later") {
      assertTrue(false)
    } @@ TestAspect.ignore
  )
}
