local lib = require("neotest.lib")
local discovery = require("neotest-scala.discovery")

local M = {}

---What to run for (part of) a single file.
---@class neotestscala.RunTarget
---@field kind "dir"|"file"|"namespace"|"test"
---@field file string
---@field framework neotestscala.TestFramework|nil
---@field suites string[] fully qualified names of the test classes to run
---@field test_path string|nil names of the suites and the test below the test class, separated by spaces
---@field test_name string|nil name of the single test or suite being run

---@param tree neotest.Tree
---@return neotest.Tree|nil
local function class_ancestor(tree)
    local node = tree
    while node do
        if node:data().kind == "class" then
            return node
        end
        node = node:parent()
    end
    return nil
end

---@param tree neotest.Tree
---@return string[]
local function classes_in(tree)
    local classes = {}
    for _, node in tree:iter_nodes() do
        if node:data().kind == "class" then
            table.insert(classes, node:data().id)
        end
    end
    return classes
end

---@async
---@param file string
---@return neotestscala.TestFramework|nil
local function detect_framework(file)
    local ok, content = pcall(lib.files.read, file)
    if not ok then
        return nil
    end
    return discovery.detect_framework(content)
end

---Build the run targets for a position: one per file for directories.
---@async
---@param tree neotest.Tree
---@return neotestscala.RunTarget[]
function M.from_tree(tree)
    local position = tree:data()

    if position.type == "dir" then
        local targets = {}
        for _, node in tree:iter_nodes() do
            if node:data().type == "file" then
                local suites = classes_in(node)
                if #suites > 0 then
                    table.insert(targets, {
                        kind = "dir",
                        file = node:data().path,
                        framework = detect_framework(node:data().path),
                        suites = suites,
                    })
                end
            end
        end
        return targets
    end

    local target = {
        kind = position.type,
        file = position.path,
        framework = detect_framework(position.path),
    }

    if position.type == "file" then
        target.suites = classes_in(tree)
    elseif position.kind == "class" then
        target.suites = { position.id }
    else
        local class = class_ancestor(tree)
        if not class then
            return {}
        end
        target.suites = { class:data().id }
        target.test_path = position.id:sub(#class:data().id + 2)
        target.test_name = position.name
    end

    if #target.suites == 0 then
        return {}
    end
    return { target }
end

return M
