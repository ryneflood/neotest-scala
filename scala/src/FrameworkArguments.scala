package neotest

/** Arguments passed to the test framework (after `--`) to select which tests
  * to run and how to report them.
  */
object FrameworkArguments:
  /** @param reporting
    *   whether to ask the framework for output this runner parses (not needed
    *   when the build tool reports structured results itself, like Mill)
    */
  def apply(
      options: Options,
      reporting: Boolean = true,
      scalatestReportsDirectory: Option[os.Path] = None
  ): List[String] =
    options.framework match
      case "zio-test" =>
        val filter = options.testName.toList.flatMap(name => List("-t", name))
        // the IntelliJ renderer reports results in the (parseable) TeamCity format
        if reporting then filter ::: List("-renderer", "intellij") else filter

      case "scalatest" =>
        val filter = options.testPath.toList.flatMap { path =>
          // -t selects a test by its exact full name, -z every test whose
          // name contains the text (all the tests in a `describe`)
          if options.kind == Kind.Test then List("-t", path)
          else List("-z", path)
        }
        val reports = scalatestReportsDirectory.toList.flatMap(dir =>
          List("-u", dir.toString)
        )
        filter ::: reports

      case _ =>
        // munit selects a test by its fully qualified name
        val filter = (options.testSuites.headOption, options.testPath) match
          case (Some(suite), Some(path)) => List("-z", s"$suite.$path")
          case _                         => List.empty
        // munit 1.x only reports passed tests when verbose
        if reporting then "-v" :: filter else filter
