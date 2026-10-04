tests_dir := justfile_directory() / ".tests"
nvim_test := "nvim --headless --noplugin -u test/minimal_init.lua"

default: test

# Fetch the Lua test dependencies and build the tree-sitter-scala parser into .tests/
bootstrap:
  #!/usr/bin/env bash
  set -euo pipefail
  mkdir -p "{{tests_dir}}/site/parser"
  for repo in nvim-lua/plenary.nvim nvim-neotest/nvim-nio nvim-neotest/neotest tree-sitter/tree-sitter-scala; do
    dir="{{tests_dir}}/$(basename "$repo")"
    [ -d "$dir" ] || git clone --quiet --depth 1 "https://github.com/$repo.git" "$dir"
  done
  parser="{{tests_dir}}/site/parser/scala.so"
  if [ ! -f "$parser" ]; then
    src="{{tests_dir}}/tree-sitter-scala/src"
    cc -shared -fPIC -O2 -I "$src" "$src/parser.c" "$src/scanner.c" -o "$parser"
  fi

# Update the fetched Lua test dependencies to their latest versions
bootstrap-update:
  rm -rf "{{tests_dir}}"
  just bootstrap

# Run the Lua unit tests (optionally a single spec file)
test file="": bootstrap
  #!/usr/bin/env bash
  set -euo pipefail
  if [ -n "{{file}}" ]; then
    {{nvim_test}} -c "PlenaryBustedFile {{file}}"
  else
    {{nvim_test}} -c "PlenaryBustedDirectory test/ { minimal_init = 'test/minimal_init.lua', sequential = true, timeout = 120000 }"
  fi

# Run the Scala runner's unit tests
test-scala:
  cd scala && scala-cli test . --suppress-outdated-dependency-warning

# Run the end-to-end tests against real Scala projects (needs the JVM toolchain from the Nix shell)
e2e: bootstrap
  {{nvim_test}} -c "PlenaryBustedFile test/e2e/e2e.lua"

# Build a JVM assembly of the runner, for development (see `runner_command` in the README)
build-runner-jar:
  cd scala && scala-cli --power package . --assembly --preamble=false -o ../.tests/scala-runner.jar -f --suppress-outdated-dependency-warning

# Build the native runner binary (bin/scala-runner) in Docker
build-runner-native:
  #!/usr/bin/env bash
  set -euo pipefail
  docker build -t scala-test-runner -f scala/Dockerfile scala
  container_id=$(docker create scala-test-runner:latest)
  trap 'docker rm "$container_id" > /dev/null' EXIT
  docker cp "$container_id:/bin/app" ./bin/scala-runner
