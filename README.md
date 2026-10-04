# neotest-scala

[Neotest](https://github.com/nvim-neotest/neotest) adapter for Scala.

| Test framework | Styles |
| --- | --- |
| [munit](https://scalameta.org/munit/) | `FunSuite` (and suites built on it, like `CatsEffectSuite`) |
| [ScalaTest](https://www.scalatest.org/) | `AnyFunSuite`, `AnyFunSpec` (nested `describe`s) |
| [zio-test](https://zio.dev/reference/test/) | `ZIOSpecDefault` (nested `suite`s) |

| Build tool | Runs tests with |
| --- | --- |
| [Mill](https://mill-build.org/) (1.x `build.mill` and 0.x `build.sc`) | Mill's `testOnly` (or bloop, see `runners`) |
| [sbt](https://www.scala-sbt.org/) | [bloop](https://scalacenter.github.io/bloop/) (export the build with [sbt-bloop](https://scalacenter.github.io/bloop/docs/build-tools/sbt) and `sbt bloopInstall`) |
| [scala-cli](https://scala-cli.virtuslab.org/) (projects with a `project.scala`) | `scala-cli test` |

You can run a directory, a file, a test class, a nested suite or a single test. Results include
each test's output, failure locations as diagnostics, skipped tests, and compilation errors.

Tests can also be debugged with [nvim-dap](https://github.com/mfussenegger/nvim-dap) through
[nvim-metals](https://github.com/scalameta/nvim-metals):

```lua
require("neotest").run.run({ strategy = "dap" })
```

## Requirements

- Neovim 0.11+
- The tree-sitter parser for Scala (e.g. `:TSInstall scala` with nvim-treesitter)
- The build tool's command (`mill`, `bloop` or `scala-cli`) on your `PATH`

Tests are run by a small helper program, `bin/scala-runner`, which runs the build tool and
collects the results. The bundled binary is built for x86_64 Linux; on other platforms, build it
yourself (see [Development](#development)) and point `runner_command` at it.

## Installation

With [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{
  "nvim-neotest/neotest",
  dependencies = {
    "nvim-neotest/nvim-nio",
    "nvim-lua/plenary.nvim",
    "nvim-treesitter/nvim-treesitter",
    "ryneflood/neotest-scala",
  },
  config = function()
    require("neotest").setup({
      adapters = {
        require("neotest-scala"),
      },
    })
  end,
}
```

## Configuration

All options are optional:

```lua
require("neotest-scala")({
  -- The runner used for each build tool. Mill projects can also be run with bloop
  -- (after `mill mill.contrib.bloop.Bloop/install`).
  runners = { mill = "mill", sbt = "bloop", ["scala-cli"] = "scala-cli" },

  -- How to start the test runner, e.g. a locally built one.
  runner_command = { "/path/to/scala-runner" },

  -- Which files contain tests. By default, files named like `FooSuite.scala`,
  -- `FooSpec.scala`, `FooTest(s).scala` or `Foo.test.scala`.
  is_test_file = function(file_path) return vim.endswith(file_path, "Spec.scala") end,

  -- The build target Metals debugs single tests in. Defaults to bloop's target for the
  -- test project, which is what Metals uses with its default build server.
  build_target_uri = function(root, bloop_project) return "file://" .. root .. "/?id=" .. bloop_project end,
})
```

## Development

The [Nix flake](flake.nix) provides everything needed (`nix develop`, or `direnv allow`), and the
[justfile](justfile) the common tasks:

| Command | |
| --- | --- |
| `just test` | Lua unit tests. Fetches plenary, nvim-nio, neotest and tree-sitter-scala into `.tests/` the first time |
| `just test-scala` | The runner's unit tests |
| `just e2e` | End-to-end tests that run the projects in `e2e/projects` with Mill, scala-cli and sbt/bloop |
| `just build-runner-jar` | Builds the runner as a JAR in `.tests/` (faster than a native build for development) |
| `just build-runner-native` | Builds `bin/scala-runner` with GraalVM, in Docker |

To try changes to the runner without a native build, build the JAR and use it:

```sh
just build-runner-jar
NEOTEST_SCALA_RUNNER="java -jar $PWD/.tests/scala-runner.jar" just e2e
```

```lua
require("neotest-scala")({ runner_command = { "java", "-jar", "/path/to/neotest-scala/.tests/scala-runner.jar" } })
```

### How it works

- **Discovery** (`lua/neotest-scala/discovery.lua`): tree-sitter finds test classes (classes and
  objects extending something), `suite`/`describe` blocks and `test`/`it` calls. A position's id
  is its class's fully qualified name, then the names of its suites and the test separated by
  spaces, e.g. `foo.StackSpec.A Stack when pushed is non-empty`.
- **Running** (`adapter/init.lua`, `run_target.lua`): the adapter works out the project, build
  tool, framework and test classes, and starts `scala-runner` in the project's root with an output
  directory.
- **The runner** (`scala/`): runs the build tool with the right framework arguments, parses its
  results (Mill's `out.json`, ScalaTest's XML reports, munit's output, zio-test's TeamCity
  output) and writes `results.json` and each test's output to the output directory.
- **Results** (`results.lua`): turns `results.json` into neotest results.
