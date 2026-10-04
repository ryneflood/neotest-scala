package neotest

import scala.collection.mutable.ListBuffer

final case class ProcessResult(exitCode: Int, lines: List[String])

object Process:
  /** Run a command, echoing its (merged) output to our stdout as it arrives so
    * it shows up in neotest's output window, and collect it for parsing.
    *
    * stdin is closed: `bloop test` doesn't exit until its stdin is closed.
    */
  def run(command: List[String], cwd: os.Path = os.pwd): ProcessResult =
    val lines = ListBuffer.empty[String]
    val result = os
      .proc(command)
      .call(
        cwd = cwd,
        stdin = "",
        stdout = os.ProcessOutput.Readlines { line =>
          println(line)
          lines += line
        },
        mergeErrIntoOut = true,
        check = false
      )
    ProcessResult(result.exitCode, lines.toList)
