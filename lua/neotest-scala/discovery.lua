local lib = require("neotest.lib")
local treesitter = require("neotest-scala.treesitter")
local types = require("neotest-scala.types")

local M = {}

-- Test classes are namespaces, `suite`/`describe` blocks are namespaces nested inside them and
-- `test`/`it` (and ScalaTest's `ignore`) calls are tests. A test's name may be followed by modifiers, like munit's
-- `test("name".only)` or `test("name".tag(Slow))`.
M.query = [[
  (class_definition
    name: (identifier) @class.name
    extend: (extends_clause)) @class.definition

  (object_definition
    name: (identifier) @class.name
    extend: (extends_clause)) @class.definition

  (call_expression
    function: (call_expression
      function: (identifier) @_func (#any-of? @_func "suite" "describe")
      arguments: (arguments . (string) @suite.name))) @suite.definition

  (call_expression
    function: (call_expression
      function: (identifier) @_func (#any-of? @_func "test" "it" "ignore")
      arguments: (arguments . [
        (string) @test.name
        (field_expression value: (string) @test.name)
        (call_expression function: (field_expression value: (string) @test.name))
      ]))) @test.definition
]]

---Builds a position from a query match. Test classes and suites are both namespaces; `kind`
---tells them apart, and test classes also record their package.
---Referenced by name in `discover_positions` so neotest can parse files in a subprocess.
---@param file_path string
---@param source string
---@param captured_nodes table<string, TSNode>
---@return neotest.Position|nil
function M.build_position(file_path, source, captured_nodes)
    for _, kind in ipairs({ "class", "suite", "test" }) do
        local name_node = captured_nodes[kind .. ".name"]
        if name_node then
            local definition = captured_nodes[kind .. ".definition"]
            local name = vim.treesitter.get_node_text(name_node, source)
            local position = {
                type = kind == "test" and "test" or "namespace",
                kind = kind,
                path = file_path,
                name = kind == "class" and name or treesitter.unquote(name),
                range = { definition:range() },
            }
            if kind == "class" then
                position.package = treesitter.package_of(definition, source)
            end
            return position
        end
    end
    return nil
end

---Gives each position the id the runner reports results with: the fully qualified name of its
---test class, then the names of any suites and the test itself separated by spaces, e.g.
---`foo.bar.StackSpec.A Stack when pushed is non-empty`.
---Referenced by name in `discover_positions` so neotest can parse files in a subprocess.
---@param position neotest.Position
---@param parents neotest.Position[]
---@return string
function M.position_id(position, parents)
    if position.type == "file" or position.type == "dir" then
        return position.path
    end
    if position.kind == "class" then
        return position.package and (position.package .. "." .. position.name) or position.name
    end
    local parent = parents[#parents]
    if not parent or parent.type == "file" then
        -- e.g. a suite in an object that doesn't extend anything, so isn't a test class
        return position.path .. "::" .. position.name
    end
    if parent.kind == "class" then
        return parent.id .. "." .. position.name
    end
    return parent.id .. " " .. position.name
end

---Remove namespaces without any tests, like helper classes that extend something.
---@param list table a tree in `neotest.Tree:to_list()` form
---@return table|nil
local function prune_empty_namespaces(list)
    local pruned = { list[1] }
    for i = 2, #list do
        local child = prune_empty_namespaces(list[i])
        if child then
            table.insert(pruned, child)
        end
    end
    local position = list[1]
    if position.type == "namespace" and #pruned == 1 then
        return nil
    end
    return pruned
end

---@async
---@param path string
---@return neotest.Tree|nil
function M.discover_positions(path)
    local tree = lib.treesitter.parse_positions(path, M.query, {
        nested_tests = true,
        require_namespaces = true,
        build_position = 'require("neotest-scala.discovery").build_position',
        position_id = 'require("neotest-scala.discovery").position_id',
    })
    return require("neotest.types").Tree.from_list(prune_empty_namespaces(tree:to_list()), function(position)
        return position.id
    end)
end

-- The base types that identify each framework's test classes, checked in order.
local framework_patterns = {
    { framework = types.TEST_FRAMEWORKS.ZIO_TEST, patterns = { "^ZIOSpec", "^DefaultRunnableSpec$" } },
    { framework = types.TEST_FRAMEWORKS.SCALATEST, patterns = { "^Any%u%l+Spec$", "^Any%u%l+Suite$", "^AsyncFunS" } },
    {
        framework = types.TEST_FRAMEWORKS.MUNIT,
        patterns = { "^FunSuite$", "^CatsEffectSuite$", "^ScalaCheckSuite$", "^ZSuite$", "^Suite$" },
    },
}

local extends_query = [[
  (extends_clause type: [
    (type_identifier) @type
    (stable_type_identifier) @type
    (generic_type type: [(type_identifier) (stable_type_identifier)] @type)
  ])
]]

---Detect the test framework used by a Scala file from the types its classes extend.
---@async
---@param content string
---@return neotestscala.TestFramework|nil
function M.detect_framework(content)
    local extended = {}
    for captures in treesitter.iter_matches(extends_query, content) do
        local name = vim.treesitter.get_node_text(captures.type, content)
        -- `munit.FunSuite` -> `FunSuite`
        table.insert(extended, name:match("([%w_]+)$"))
    end

    -- ScalaTest 3.0 had a `FunSuite` too
    if content:find("import%s+org%.scalatest") and not content:find("import%s+munit") then
        for _, name in ipairs(extended) do
            if name:match("Spec$") or name:match("Suite$") then
                return types.TEST_FRAMEWORKS.SCALATEST
            end
        end
    end

    for _, entry in ipairs(framework_patterns) do
        for _, name in ipairs(extended) do
            for _, pattern in ipairs(entry.patterns) do
                if name:match(pattern) then
                    return entry.framework
                end
            end
        end
    end
    return nil
end

return M
