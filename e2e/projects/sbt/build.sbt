ThisBuild / scalaVersion := "3.9.0"

lazy val mu = (project in file("mu"))
  .settings(libraryDependencies += "org.scalameta" %% "munit" % "1.3.6" % Test)

lazy val st = project
  .in(file("st"))
  .settings(libraryDependencies += "org.scalatest" %% "scalatest" % "3.2.19" % Test)

lazy val zt = (project in file("zt"))
  .settings(
    libraryDependencies ++= Seq(
      "dev.zio" %% "zio-test" % "2.1.26" % Test,
      "dev.zio" %% "zio-test-sbt" % "2.1.26" % Test
    )
  )
