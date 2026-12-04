local M = {}

---@enum neotestscala.ProjectType
M.PROJECT_TYPES = {
    SBT = "sbt",
    MILL = "mill",
    SCALA_CLI = "scala-cli",
}

---@enum neotestscala.TestFramework
M.TEST_FRAMEWORKS = {
    MUNIT = "munit",
    ZIO_TEST = "zio-test",
    SCALATEST = "scalatest",
}

return M
