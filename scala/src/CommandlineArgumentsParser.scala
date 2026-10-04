package neotest

enum Kind:
  case Dir, File, Namespace, Test

/** @param testPath
  *   the names of the suites containing the test to run (if any) and the test
  *   itself, separated by spaces; only set when running a single test or a
  *   suite inside a test class
  * @param testName
  *   the name of the single test or suite being run (the last part of
  *   `testPath`)
  */
final case class Options(
    runner: String,
    framework: String,
    outputDirectory: os.Path,
    project: String,
    testSuites: List[String],
    testPath: Option[String],
    testName: Option[String],
    kind: Kind
)

object CommandlineArgumentsParser:
  def parseArgs(args: Seq[String]): Either[String, Options] =
    val pairs = args.grouped(2).toList

    val malformed = pairs.collectFirst {
      case Seq(key, _) if !key.startsWith("--") => key
      case Seq(key)                            => key
    }

    def all(name: String) = pairs.collect { case Seq(`name`, value) => value }
    def optional(name: String) = all(name).headOption
    def required(name: String) =
      optional(name).toRight(s"Missing required argument $name")

    for
      _ <- malformed.map(arg => s"Unexpected argument: $arg").toLeft(())
      runner <- required("--runner")
      framework <- required("--framework")
      outputDirectory <- required("--to")
      project <- required("--project")
      kindName <- required("--kind")
      kind <- Kind.values
        .find(_.toString.equalsIgnoreCase(kindName))
        .toRight(s"Unknown --kind: $kindName")
      testSuites = all("--only")
      _ <-
        if testSuites.isEmpty then Left("At least one --only is required")
        else Right(())
    yield Options(
      runner = runner,
      framework = framework,
      outputDirectory = os.Path(outputDirectory, os.pwd),
      project = project,
      testSuites = testSuites,
      testPath = optional("--test"),
      testName = optional("--test-name"),
      kind = kind
    )
