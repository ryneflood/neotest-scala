local lib = require("neotest.lib")

local M = {}

local test_dir = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h")

---@param relative_path string
---@return string
function M.resource(relative_path)
    return test_dir .. "/resources/" .. relative_path
end

---Create a directory tree of files, given as a table of relative path -> content.
---@param files table<string, string>
---@return string the root directory
function M.make_project(files)
    if vim.in_fast_event() then
        require("nio").scheduler()
    end
    local root = vim.fn.tempname()
    for path, content in pairs(files) do
        local full_path = root .. "/" .. path
        vim.fn.mkdir(vim.fs.dirname(full_path), "p")
        local file = assert(io.open(full_path, "w"))
        file:write(content)
        file:close()
    end
    return vim.uv.fs_realpath(root)
end

---Write Scala source to a temporary test file.
---@param content string
---@param name? string
---@return string
function M.write_scala(content, name)
    if vim.in_fast_event() then
        require("nio").scheduler()
    end
    local dir = vim.fn.tempname()
    vim.fn.mkdir(dir, "p")
    local path = dir .. "/" .. (name or "FooSpec.scala")
    lib.files.write(path, content)
    return path
end

---@param tree neotest.Tree
---@return string[]
function M.ids(tree)
    local ids = {}
    for _, node in tree:iter_nodes() do
        table.insert(ids, node:data().id)
    end
    return ids
end

---@param tree neotest.Tree
---@param id string
---@return neotest.Tree
function M.node(tree, id)
    local node = tree:get_key(id)
    assert(node, ("no position %q in:\n%s"):format(id, table.concat(M.ids(tree), "\n")))
    return node
end

---A directory tree containing the given file trees, like neotest builds.
---@param dir string
---@param file_trees neotest.Tree[]
---@return neotest.Tree
function M.dir_tree(dir, file_trees)
    local list = { { type = "dir", path = dir, name = vim.fs.basename(dir), id = dir } }
    for _, tree in ipairs(file_trees) do
        table.insert(list, tree:to_list())
    end
    return require("neotest.types").Tree.from_list(list, function(position)
        return position.id
    end)
end

return M
