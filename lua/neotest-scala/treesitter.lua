local nio = require("nio")

local M = {}

---Tree-sitter calls aren't allowed in a fast event context (e.g. right after an async file read),
---so yield back to the main loop first when needed.
local function ensure_main_loop()
    if vim.in_fast_event() then
        nio.scheduler()
    end
end

---Parse a string of Scala source code.
---@param content string
---@return TSNode
function M.parse(content)
    ensure_main_loop()
    local parser = vim.treesitter.get_string_parser(content, "scala", { injections = { scala = "" } })
    return parser:parse()[1]:root()
end

---Iterate over the matches of a query, yielding a table of capture name -> node for each match.
---Since Neovim 0.11 a capture can hold several nodes; the last one is used, like neotest does.
---@param query_string string
---@param content string
---@return fun(): table<string, TSNode>|nil
function M.iter_matches(query_string, content)
    local root = M.parse(content)
    local query = vim.treesitter.query.parse("scala", query_string)
    local iter = query:iter_matches(root, content)

    return function()
        local _, match = iter()
        if not match then
            return nil
        end
        local captures = {}
        for id, nodes in pairs(match) do
            captures[query.captures[id]] = type(nodes) == "table" and nodes[#nodes] or nodes
        end
        return captures
    end
end

---Get the package a node belongs to, joining chained (`package a` / `package b`) and nested
---(`package a { ... }`) package clauses.
---@param node TSNode
---@param source string
---@return string|nil
function M.package_of(node, source)
    local packages = {}

    -- top-level package clauses come before the definitions in the compilation unit
    local root = node:tree():root()
    for child in root:iter_children() do
        if child:type() == "package_clause" then
            local name = child:field("name")[1]
            if name and child:named_child_count() == 1 then
                table.insert(packages, vim.treesitter.get_node_text(name, source))
            end
        end
    end

    -- package clauses with a body (`package a { ... }`) enclose the node
    local nested = {}
    local parent = node:parent()
    while parent do
        if parent:type() == "package_clause" then
            local name = parent:field("name")[1]
            if name then
                table.insert(nested, 1, vim.treesitter.get_node_text(name, source))
            end
        end
        parent = parent:parent()
    end
    vim.list_extend(packages, nested)

    if #packages == 0 then
        return nil
    end
    return table.concat(packages, ".")
end

---Get the package of a Scala file's contents, if any.
---@param content string
---@return string|nil
function M.get_package_name(content)
    local root = M.parse(content)
    for child in root:iter_children() do
        if child:type() ~= "comment" and child:type() ~= "block_comment" then
            return M.package_of(child, content)
        end
    end
    return nil
end

---Strip the quotes from a Scala string literal (`"a"`, `"""a"""`).
---@param literal string
---@return string
function M.unquote(literal)
    local unquoted = literal:match('^"""(.*)"""$') or literal:match('^"(.*)"$') or literal
    return unquoted
end

return M
