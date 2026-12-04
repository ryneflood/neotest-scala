-- Test environment: the plugin itself plus the dependencies fetched into .tests/ by `just bootstrap`.
local root = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h")
local tests_dir = root .. "/.tests"

vim.opt.rtp:prepend(root)
for _, dep in ipairs({ "plenary.nvim", "nvim-nio", "neotest" }) do
    vim.opt.rtp:append(tests_dir .. "/" .. dep)
end
-- holds parser/scala.so
vim.opt.rtp:append(tests_dir .. "/site")

vim.opt.swapfile = false
vim.cmd("runtime plugin/plenary.vim")

-- lets specs `require("helpers")`
package.path = root .. "/test/?.lua;" .. package.path
